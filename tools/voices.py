"""Regenerate the family checklist and any missing offline speech with FFmpeg Flite."""
from pathlib import Path
import json,hashlib,csv,tempfile,subprocess,concurrent.futures,os
os.chdir(Path(__file__).resolve().parents[1])
entries={}
def add(role,text):
 entries[hashlib.md5(text.encode()).hexdigest()+'.mp3']=(role,text)
for kid in ['Ezra','Liam','Captain']:
 for line in [f'Free drive! {kid}, pick any vehicle and explore the town!',f'Roll out, {kid}! Follow the arrow to the yellow circle!',f'Have fun, {kid}! Touch the grass or road to drive.',f'Great work, {kid}!',f'Choose a vehicle to paint, {kid}!',f'Nice pickup, {kid}! Follow the bars to the jail.',f'Welcome, {kid}!']:
  add('system',line)
 for s in json.load(open('data/scenarios.json'))['scenarios']:
  t=s['vehicle_type']
  name={'helicopter':'Airlift','fire_helicopter':'Fire Chopper','police_helicopter':'Police Chopper','medevac_helicopter':'Med Chopper','sar_helicopter':'Rescue Chopper','skycrane_helicopter':'Skycrane'}.get(t,t.replace('_',' ').title())
  add('dispatch',f'Calling {kid}! '+s['dispatch_script'])
  add('wrong_vehicle',s['wrong_vehicle_hint']+' Try the '+name+'!')
  add('celebration',f'You did it, {kid}! '+s['celebration_line'])
  prompt=s['action_prompt'].replace('TAP ','HOLD ')
  add('action_prompt',prompt.lower())
  add('action_prompt',prompt.replace('HOLD TO ','Tap the bright circles to ').lower())
with open('tools/family_voice_checklist.csv','w') as f:
 w=csv.writer(f);w.writerow(['file','role','text'])
 for k,(r,t) in entries.items():w.writerow([k,r,t])
def gen(k):
 p=Path('voice')/k
 if p.exists():return
 with tempfile.NamedTemporaryFile(mode='w') as f:
  f.write(entries[k][1].replace('&',' and '));f.flush()
  subprocess.run(['ffmpeg','-loglevel','error','-y','-f','lavfi','-i','flite=textfile='+f.name+':voice=slt','-b:a','48k',str(p)],check=True)
with concurrent.futures.ThreadPoolExecutor(4) as pool:list(pool.map(gen,entries))
print(len(entries))
