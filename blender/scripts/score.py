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
write('break',(noise(t,24)*1.6+noise(t,2)*.3)*np.exp(-3.9*t)+noise(t,4)*np.maximum(0,tone(t,17))**6*np.exp(-3*t)*.6)
def band(t,lo,hi):
    f=np.fft.rfftfreq(len(t),1/sr)
    filt=(1-np.exp(-(f/lo)**4))*np.exp(-(f/hi)**2)
    a=np.fft.irfft(np.fft.rfft(noise(t))*filt,n=len(t))
    return a/a.std()
def shift(a,delay):
    j=int(delay*sr)
    return np.pad(a,(j,0))[:len(a)]
def impact(t,f):
    return sum(tone(t,f*r)*np.exp(-t*d)*a for r,d,a in [(1,23,.64),(1.72,33,.38),(3.48,18,.17),(6.13,29,.13),(10.4,11,.05)])+band(t,360,7600)*np.exp(-t*82)*.66
write('hit',impact(t,175)+shift(impact(t,210),.047)*.42+band(t,70,480)*np.exp(-t*10)*.64)
for i,name in enumerate(['shot0','shot1','shot2','burst','distant']):
    x=time([1.54,1.88,2.14,2.83,2.28][i])
    k=[1.28,1,.81,.65,.76][i]
    bass=np.sin(tau*(52*k*x+1.6*(1-np.exp(-x*72))))*np.exp(-x*9*k)
    thump=(.91*band(x,45,165*k)+.47*band(x,150,510*k))*np.exp(-x*8*k)
    crack=(band(x,330,6400*k)*.78+band(x,600,2100)*.35)*np.exp(-x*38*k)
    if i==4: crack*=.075
    rumble=(band(x,32,220)*.33+band(x,150,850)*.12)*np.exp(-x*3.4*k)
    s=1.38*bass+thump+crack+rumble
    for d,v in [(.073,.29),(.163,.19),(.249,.105),(.392,.078),(.566,.046)]:
        s+=shift(thump+crack*.49,d/k)*v
    if i<3:
        s+=shift(impact(x,145*k),.188/k)*.56+shift(impact(x,205*k),.323/k)*.32
    if i==3: s+=shift(thump+crack,.26)*.65+shift(impact(x,110),.48)*.55
    write(name,s*(1-np.exp(-3200*x))*np.minimum(1,(x[-1]-x)*8))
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

