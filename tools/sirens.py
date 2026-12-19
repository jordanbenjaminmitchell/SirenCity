import numpy as np, wave
from scipy.signal import butter,sosfilt
F=32000
rng=np.random.default_rng(21)
pi=np.pi
def start(seconds):
 global t,x
 t=np.arange(round(F*seconds))/F
 x=t/seconds
def osc(f):
 f=np.full_like(t,f) if np.isscalar(f) else f
 a=np.cumsum(f)/F
 return 2*pi*(a+(round(a[-1])-a[-1])*x)
def wind(a,b):
 return sosfilt(butter(3,[a,b],fs=F,btype='bandpass',output='sos'),rng.normal(size=len(t)))
def save(key,v):
 v=v-np.mean(v)
 v=v+np.roll(v,303)*.089+np.roll(v,1264)*.075+np.roll(v,2877)*.043
 v=np.tanh(v*.34/np.std(v))
 v*=min(.236/np.std(v),.78/np.max(abs(v)))
 assert np.max(abs(v))<.81 and abs(v[0]-v[-1])<.23
 with wave.open('audio/sirens/'+key+'.wav','wb') as w:
  w.setparams((1,2,F,0,'NONE','NONE'));w.writeframes((32767*v).astype('<i2').tobytes())
def sweep(period,lo,hi,shape=1,ratio=.48):
 p=np.mod(t/period,1)
 a=np.where(p<ratio,p/ratio,(1-p)/(1-ratio))
 return lo+(hi-lo)*(.5-.5*np.cos(pi*a))**shape
def driver(f,d=.8):
 ph=osc(f)
 return np.sin(ph)+d*(.16*np.sin(2*ph+.3)+.29*np.sin(3*ph+.9)+.085*np.sin(5*ph)+.045*np.sin(7*ph))
def gate(u,w,edge=.015):
 return np.clip(u/edge,0,1)*np.clip((w-u)/edge,0,1)
start(7.8)
f=sweep(7.8,235,1010,.65,.38)
a=osc(f)
q=sum(np.sin(k*a+.17*k*k)*amp for k,amp in enumerate([0,1,.49,.26,.17,.09,.07,.03]))
save('fire_truck0',(.19+.83*f/1010)*(q*(1+.092*np.sin(osc(f/12)))+.075*wind(640,4900))+.095*np.sin(osc(f/2)))
start(4.5)
save('fire_truck1',driver(sweep(4.5,450,1340,.86,.42))+.31*driver(sweep(4.5,325,997,.78,.41)))
start(3.6)
u=t%3.6
g=gate(u,.51,.028)+gate(u-.72,1.16,.03)
save('fire_truck2',.46*driver(sweep(3.6,520,1320)) + g*(driver(165,1.7)+.72*driver(218,1.9)+.19*wind(250,3600)))
for i,(period,lo,hi,dur) in enumerate([(4.8,615,1520,4.8),(.36,650,1630,2.88),(.078,690,1560,1.56)]):
 start(dur)
 f=sweep(period,lo,hi,.92,.47)
 save('police_car'+str(i),driver(f,1.12)+.035*driver(f*.5))
start(3.6)
a=np.tanh(28*np.sin(8*pi*x))
save('ambulance0',driver(666+111*a,.68)*(.85+.15*abs(a)))
start(3.2)
save('ambulance1',driver(sweep(3.2,555,1390,.67,.37),.64)+.25*driver(sweep(3.2,566,1420,.67,.37),.58))
start(2.4)
save('ambulance2',driver(sweep(.24,560,1360,.78,.32),.75)*(1+.14*np.cos(8*pi*x)))
for j,key in enumerate(['tow_truck','excavator','bulldozer','dump_truck','crane']):
 p=[1.1,.87,1.23,.97,.76][j]
 start(4*p)
 u=t%p
 f=[885,1050,792,974,1130][j]
 g=gate(u,.39*p)
 save(key+'0',g*driver(f+.018*f*np.exp(-u/.022),.58)+.025*np.sin(osc(96+j*7)))
 start(p*4)
 n=wind(680+j*70,2950+j*110)
 save(key+'1',n*gate(t%p,p*.44,.04)+.043*driver(f*.83)*gate(t%p,p*.44))
 start(p*4)
 u=t%(p*2)
 g=gate(u,p*.23)+gate(u-.36*p,p*.25)
 save(key+'2',g*(driver(f*.67)+.27*driver(f*.335,.8)))
