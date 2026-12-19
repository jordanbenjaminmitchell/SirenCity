"""Render offline family lines with python tools/voices.py /path/to/en_US-lessac-medium.onnx"""
from pathlib import Path
import json,hashlib,csv,os,sys,multiprocessing
os.chdir(Path(__file__).resolve().parents[1])
entries={}
def add(role,text):
 entries[hashlib.md5(text.encode()).hexdigest()+'.mp3']=(role,text)
for task in ['Drag the ladder along the dotted line.', 'Sweep the water over every splash target.', 'Copy the pictures from left to right.', 'Guide the parade along the winding road.', 'Drag each supply to its matching picture.', 'Drag the bandages onto the sore spots.', 'Pull the hook to the car and tow it back.', 'Push the rocks into the yellow bin.', 'Scoop down, then lift the bucket up.', 'Slide up to tip the load, then slide down.', 'Drag the spotlight to find the hidden stars.', 'Lift the hook up, across and down.', 'Lower the basket and pull it back up.', 'Tap the floating bubbles to pop them!', 'Rub back and forth to make it sparkle!', 'Tap the big glowing button to power up!', 'Tap the glowing circles in order: 1, 2, 3, 4!', 'Tap the falling treats to catch them!', 'Spin the big wheel around and around!', 'Tap the green light to wave everyone across!', 'Tap two matching pictures!']:add('action_prompt',task.lower())
for kid in ['Ezra','Liam','Captain']:
 for line in [f'Roll out, {kid}! Your rescue team is right behind you!',f'Patient on board, {kid}! Follow the cross to the hospital.',f'You made it, {kid}! The doctors will take care of them.',f'Nice driving, {kid}! You made it to the jail.',f'Free drive! {kid}, pick any vehicle and explore the town!',f'Roll out, {kid}! Follow the arrow to the yellow circle!',f'Have fun, {kid}! Touch the grass or road to drive.',f'Great work, {kid}!',f'Choose a vehicle to paint, {kid}!',f'Nice pickup, {kid}! Follow the bars to the jail.',f'Welcome, {kid}!']:
  add('system',line)
 for s in json.load(open('data/scenarios.json'))['scenarios']:
  t=s['vehicle_type']
  name={'helicopter':'Airlift','fire_helicopter':'Fire Chopper','police_helicopter':'Police Chopper','medevac_helicopter':'Med Chopper','sar_helicopter':'Rescue Chopper','skycrane_helicopter':'Skycrane'}.get(t,t.replace('_',' ').title())
  add('dispatch',f'Calling {kid}! '+s['dispatch_script'])
  add('wrong_vehicle',s['wrong_vehicle_hint']+' Try the '+name+'!')
  add('celebration',f'You did it, {kid}! '+s['celebration_line'])
  prompt=s['action_prompt'].replace('TAP ','HOLD ')
  add('action_prompt',prompt.lower())
with open('tools/family_voice_checklist.csv','w') as f:
 w=csv.writer(f,lineterminator=chr(10));w.writerow(['file','role','text'])
 for k,(r,t) in entries.items():w.writerow([k,r,t])
def setup(model):
 global voice,config
 import onnxruntime as ort
 from piper_tts import PiperVoice,SynthesisConfig
 options=ort.SessionOptions()
 options.intra_op_num_threads=1
 options.inter_op_num_threads=1
 factory=ort.SessionOptions
 try:
  ort.SessionOptions=lambda:options
  voice=PiperVoice.load(model)
 finally:
  ort.SessionOptions=factory
 config=SynthesisConfig(length_scale=1.01,noise_scale=.55,noise_w_scale=.65)

def gen(k):
 import lameenc
 if os.getenv('MISSING_ONLY') and (Path('voice')/k).exists():return
 line=entries[k][1].replace('&',' and ')
 pcm=bytes(4410).join(c.audio_int16_bytes for c in voice.synthesize(line,syn_config=config))
 assert len(pcm)>4400,line
 enc=lameenc.Encoder()
 enc.set_bit_rate(64)
 enc.set_in_sample_rate(22050)
 enc.set_channels(1)
 enc.set_quality(2)
 (Path('voice')/k).write_bytes(enc.encode(pcm+bytes(2206))+enc.flush())

if __name__=='__main__':
 Path('voice').mkdir(exist_ok=True)
 with multiprocessing.get_context('fork').Pool(6,setup,(sys.argv[1],)) as pool:
  for i,_ in enumerate(pool.imap_unordered(gen,entries),1):
   if i%50==0:print(i,flush=True)
 print(len(entries))
