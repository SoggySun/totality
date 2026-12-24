"""A solar corona: brightness falls off with distance, and streamers follow the angle, as in eclipse photographs."""
import numpy as np
from PIL import Image
N=1024; rng=np.random.default_rng(7)
y,x=np.mgrid[0:N,0:N].astype(float)+.5; cx,cy=512,512; R=262.
dx,dy=x-cx,y-cy; r=np.hypot(dx,dy)/R; t=np.arctan2(dy,dx)
def waves(lo,hi,n):  # smooth noise around the circle
    k=rng.integers(lo,hi,n); p=rng.uniform(0,2*np.pi,n); a=rng.uniform(.4,1,n)
    curl=.10*(r-1)  # streamers bend slightly on the way out
    return sum(a[i]*np.cos(k[i]*(t+curl)+p[i]) for i in range(n))/np.sqrt((a**2).sum()/2)
big=np.exp(.55*waves(2,6,5)); fine=1+.20*waves(18,60,14)*np.clip((r-1)*3,0,1); hair=1+.10*waves(90,190,16)*np.clip((r-1)*4,0,1)
d=np.clip(r-1,0,None)
inner=1.25*np.exp(-d/.055); outer=.80*np.exp(-d/(.30*big))*np.clip(fine*hair,.1,None)
lum=(inner+outer)*(r>.96)
m=np.clip(d/.95,0,1)[...,None]
stops=np.array([[255,250,232],[255,214,140],[255,140,86],[196,74,170],[96,58,220]],float); pos=np.array([0,.10,.32,.62,1.])
col=np.stack([np.interp(m[...,0],pos,stops[:,c]) for c in range(3)],-1)
a=1-np.exp(-1.7*lum)
Image.fromarray(np.dstack([col,a*255]).clip(0,255).astype("uint8"),"RGBA").save("corona.png")
# the diamond: last bead of sunlight, 45 degrees up right
fx,fy=cx+R*np.cos(-np.pi/4)*1.005,cy+R*np.sin(-np.pi/4)*1.005
ex,ey=x-fx,y-fy; q=np.hypot(ex,ey); u,v=(ex-ey)/2**.5,(ex+ey)/2**.5
f=1.6*np.exp(-(q/30)**2)+.75*np.exp(-q/62)+.9*np.exp(-np.abs(v)/2.6)*np.exp(-np.abs(u)/75)+.55*np.exp(-np.abs(u)/2.2)*np.exp(-np.abs(v)/50)
arc=np.exp(-((r-1.004)/.012)**2)*np.exp(-((t+np.pi/4)/.62)**2)*1.5
g=1-np.exp(-1.8*(f+arc)); w=np.clip(q/170,0,1)[...,None]; c2=(1-w)*np.array([255,254,248])+w*np.array([255,206,128])
Image.fromarray(np.dstack([c2,g*255]).clip(0,255).astype("uint8"),"RGBA").save("flare.png")
