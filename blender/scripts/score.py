"""Original procedural score and effects, uses Blender's bundled Python and NumPy."""
import numpy as np, wave
from pathlib import Path
root=Path(__file__).resolve().parents[2]/'assets/audio'
sr=24000
rng=np.random.default_rng(128)
def time(d):return np.arange(int(sr*d))/sr
def noise(t,n=1):
    y=rng.normal(size=len(t))
    return np.convolve(y,np.ones(n)/np.sqrt(n),'same')
def write(name,s):
    s=np.tanh(s)
    with wave.open(str(root/(name+'.wav')),'wb') as f:
        f.setparams((1,2,sr,0,'NONE',''))
        f.writeframes((s*30000/max(.01,max(abs(s)))).astype('<i2').tobytes())
tau=np.pi*2
def tone(t,h):return np.sin(tau*h*t)
t=time(1.7)
write('pulse',(1-np.exp(-500*t))*(1.9*tone(t,41+115*np.exp(-t*18))*np.exp(-7*t)+noise(t,12)*np.exp(-9*t)*.65+.54*tone(t,290+820*np.exp(-t*16))*np.exp(-12*t)+noise(t)*np.exp(-38*t)*.36))
write('break',(noise(t,24)*1.6+noise(t,2)*.3)*np.exp(-3.9*t)+noise(t,4)*np.maximum(0,tone(t,17))**6*np.exp(-3*t)*.6)
write('burst',(tone(t,32+64*np.exp(-t*9))*1.6+noise(t,44)*1.5+noise(t,5)*.51)*np.exp(-2.8*t)+noise(t)*np.exp(-18*t))
write('hit',(.6*tone(t,820)+tone(t,531)+.65*tone(t,1210))*np.exp(-13*t)+noise(t,2)*np.exp(-21*t))
write('select',(tone(t,550)+tone(t,825))*np.exp(-24*t))
t=time(2)
write('drive',tone(t,44+.1*tone(t,1))*.44+tone(t,88)*.29+(.26*noise(t,48)+.17*noise(t,3))*(.6+.4*tone(t,22)))
for name,notes in [('won',[55,62,67,71,74,79]),('lost',[62,60,55,50])]:
    t=time(3.2)
    s=t*0
    for j,k in enumerate(notes):
        u=np.maximum(0,t-j*.17)
        s+=tone(u,440*2**((k-69)/12))*np.exp(-2*u)*.43
    write(name,s)
beat=.625
length=beat*64
t=time(length)
mix=t*0
def play(i,key,duration,amp,voice):
    u=time(duration)
    h=440*2**((key-69)/12)
    if voice=='str':
        y=sum(tone(u,h*(j+.002*tone(u,4.7))) / j**1.5 for j in [1,2,3,4])+tone(u,h*.997)
        y*=np.minimum(1,u*2)*np.minimum(1,(duration-u)*1.9)
    elif voice=='bell':
        y=(tone(u,h)+.36*tone(u,2.003*h)+.14*tone(u,3.98*h))*np.exp(-2.8*u)*np.minimum(1,u*175)
    elif voice=='drum':
        y=(tone(u,52+62*np.exp(-u*30))+.4*noise(u,9))*np.exp(-8*u)
    else:
        y=(noise(u,2)*.28+noise(u,24)*.46+tone(u,155)*.3)*np.exp(-14*u)
    idx=(int(sr*i*beat)+np.arange(len(u)))%len(t)
    mix[idx]+=y*amp*np.minimum(1,(duration-u)*12)
for bar,chord in enumerate([(38,53,57,64),(34,53,58,62),(41,53,57,60),(36,52,55,62),(38,53,57,64),(34,50,53,60),(31,50,55,58),(33,52,57,61)]*2):
    b=bar*4
    for j,k in enumerate(chord):play(b-.32,k,3.22,.13 if not j else .062,'str')
    for j,n in enumerate([1,2,3,2,1,3,2,3]):
        play(b+j*.5,chord[n]+(12 if j in (3,6) else 0),1.6,.105 if j%2==0 else .06,'bell')
    for j in ([0,1.5,2,3.5] if bar>=8 else [0,2]):play(b+j,0,.7,.42 if j==0 else .28,'drum')
    for j in ([1,2.75,3,3.75] if bar>=8 else [3]):play(b+j,0,.43,.21 if int(j)==j else .08,'snare')
    for j,k in enumerate([[69,72,76],[74,72,69],[72,69,67],[64,67,72],[69,74,76],[77,76,72],[70,69,67],[64,61,69]][bar%8]):
        play(b+[0,1.5,2.5][j],k,2.4,.15,'bell')
for delay,vol in [(.313,.18),(.483,.12),(.857,.06)]:mix+=np.roll(mix,int(delay*sr))*vol
write('valley',mix)

