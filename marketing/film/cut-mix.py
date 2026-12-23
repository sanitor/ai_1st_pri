"""Edit the score, office entrance, desktop foley and isolated completion chime."""
import wave
import numpy as np
from pathlib import Path

OUT=Path(__file__).resolve().parents[2]/'dist/slow'
RATE=48000
def read(seconds):
    with wave.open(str(next((OUT/'sound').glob(f'music-{seconds}s-*.wav')))) as f:
        assert (f.getnchannels(), f.getframerate(), f.getsampwidth())==(2,RATE,2)
        return np.frombuffer(f.readframes(f.getnframes()),'<i2').astype(float).reshape(-1,2)/32768

music,fx,bell=map(read,[45,25,3])
mix=np.zeros((60*RATE,2))
def score(start,offset,x,levels):
    length=round(x[-1]*RATE)
    mix[start*RATE:start*RATE+length]+=music[offset*RATE:offset*RATE+length]*np.interp(np.arange(length)/RATE,x,levels)[:,None]
score(6,0,[0,3,7,13.45,13.65,15,20,23,24],[.9,.82,.56,.45,0,1.3,1.2,1,0])
score(29,23,[0,1,4,10,14,15.9,16],[0,.62,.68,.53,.52,.11,0])
score(44,29,[0,1,3,6,11,13,14.9,16],[0,.23,.42,.55,.56,.51,.22,0])

def cut(start,a,b,peak,speed=1,track=fx,fade=.012):
    clip=track[int(a*RATE):int(b*RATE)]
    clip=np.stack([np.interp(np.arange(0,len(clip),speed),np.arange(len(clip)),v) for v in clip.T],axis=1)
    clip=clip*(peak/np.max(np.abs(clip)))
    f=min(len(clip)//3,int(RATE*fade))
    clip[:f]*=np.linspace(0,1,f)[:,None]
    clip[-f:]*=np.linspace(1,0,f)[:,None]
    n=round(start*RATE)
    mix[n:n+len(clip)]+=clip

office=read(8)
cut(0,0,1.68,.56,track=office)
cut(1.5,1.68,6.45,.41,track=office,fade=.1)
cut(6,0,6.9,.43,1.05,fade=.07)
cut(12.7,3.1,5,.3,1.18)
cut(15.35,2.4,5.3,.23,1.35)
for at,speed in [(2,.52),(2.58,.48),(3.16,.59),(3.74,.43),(8.38,.49),(8.73,.52),(8.97,.58)]:
    cut(at+6,7.49,8,.18,speed)
cut(15.19,10.23,11,.41,.86)
for at in [19.45,19.66,26.4,27.53,29.12,29.82,30.4,30.89,31.72,32.05,32.33,32.57,32.77,32.94,35.96,37.95,39.55,40.75,41.32,41.84,50.28,52.26,56.13,56.95]:
    cut(at-.025,12.1,12.30,.27 if at<20 else .16,1.24 if 31<at<33 else 1)
for at in [20.5,23.7,34.6,39,52.8]:
    cut(at,14,18.6,.115,fade=.12)
cut(45.01,.11,.96,.52,.205,bell,.002)
cut(54.15,21,22.25,.055,fade=.1)
mix*=.83/abs(mix).max()
with wave.open(str(OUT.parent/'film-v3/mix.wav'),'wb') as f:
    f.setparams((2,2,RATE,0,'NONE','NONE'))
    f.writeframes((mix*32767).astype('<i2').tobytes())
