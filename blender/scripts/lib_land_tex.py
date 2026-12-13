"""Autumn valley procedural textures, generated in Blender's Python."""
from pathlib import Path
import numpy as np
import struct,zlib,random,math
from math import sin,cos,pi
OUT=Path(__file__).resolve().parents[2]/'assets'/'textures'
OUT.mkdir(exist_ok=True,parents=True)
def write(name,img):
    a=img[::-1].clip(0,255).astype('uint8')
    def part(tag,b):
        return struct.pack('>I',len(b))+tag+b+struct.pack('>I',zlib.crc32(tag+b))
    h,w,c=a.shape
    ih=struct.pack('>IIBBBBB',w,h,8,2 if c==3 else 6,0,0,0)
    data=b''.join(b'\0'+row.tobytes() for row in a)
    (OUT/('l_'+name+'.png')).write_bytes(b'\x89PNG\r\n\x1a\n'+part(b'IHDR',ih)+part(b'IDAT',zlib.compress(data,3))+part(b'IEND',b''))
def unit(x):
    return x.clip(0,1)
grid=np.random.default_rng(42).uniform(-1,1,(1024,1024)).astype('f')
def noise(x,y,scale,sy=None):
    xf=x/scale+5000+scale*33
    yf=y/(sy or scale)+5000
    i,j=xf.astype('i'),yf.astype('i')
    x=xf-i.astype('f')
    y=yf-j.astype('f')
    x=x*x*(3-2*x)
    y=y*y*(3-2*y)
    i,j=i%1023,j%1023
    return (grid[j,i]*(1-x)+grid[j,i+1]*x)*(1-y)+(grid[j+1,i]*(1-x)+grid[j+1,i+1]*x)*y
def ground():
    n=3072
    coords=np.linspace(-80,80,n,dtype='f')
    diffuse=np.empty((n,n,3),'uint8')
    height=np.empty((n,n),'f')
    rng=np.random.default_rng(33)
    for start in range(0,n,128):
        x,y=coords[None,:],coords[start:start+128,None]
        large=noise(x,y,12)
        medium=noise(x,y,3)
        low=noise(x,y,1.3)
        clod=noise(x,y,.44)
        grain=noise(x,y,.14)
        fine=rng.normal(size=grain.shape).astype('f')
        edge=medium*.38+large*.44+low*.37+clod*.26+grain*.19+fine*.09
        def lane(u,v,p):
            d=u-p*(u/p).round().clip(-2,2)
            offset=.54*np.sin(.16*v+u*.036)+.33*np.cos(v*.31-u*.052)+.042*np.sin(v*1.1)
            r=np.abs(d+offset+edge*.06)
            tread=np.abs(r-1.42-.13*np.cos(v*.33))
            trace=unit(1.44-tread*2.45)
            grooves=unit(1.25-np.abs(tread-.41)*11)
            stripe=unit(1-np.abs(r-2.9)*3)
            return np.abs(d),trace,grooves,stripe
        a,tx,gx,sx=lane(x,y,24)
        b,ty,gy,sy=lane(y,x,26)
        square=np.hypot(x,y)
        d=np.minimum(np.minimum(a,b),square-9.5)
        road=unit((4.48-d+edge)*1.3+.38)*unit((80-np.maximum(np.abs(x),np.abs(y)))*.5)
        tracks=np.maximum(tx,ty)*(.82+.24*medium+.2*grain)
        groove=np.maximum(gx,gy)*(.85+.35*large)
        alt=np.maximum(sx,sy)*(.48+.43*low)
        dirt=unit(1.5-np.minimum(a,b)+edge)*unit((square-12)/3)
        light=(large*9+medium*9+low*10+clod*11+grain*14+fine*12)
        stones=unit((grain+.35*fine-.62)*2.5)
        dark=unit((clod+.57*grain+.4*fine-.38)*2)
        depth=(17*tracks+groove*6+alt*3)*road-.22*light-2*stones
        height[start:start+128]=-.79*depth+grain*2+stones
        for c,(m,r,l) in enumerate([(124,152,25),(123,119,9),(57,88,-2)]):
            grass=m+light*1.42+large*l+21*clod+12*low-9*dark
            earth=r+light*.92+stones*33-dark*14+tracks*42-groove*43+alt*21-dirt*(21 if c!=1 else 14)
            diffuse[start:start+128,:,c]=(grass+(earth-grass)*road).clip(8,250)
    del fine
    ny,nx=np.gradient(height)
    diffuse=np.clip(diffuse.astype('f')+(nx*.94+ny*.55)[:,:,None],3,255).astype('uint8')
    write('roads',diffuse)
    nz=np.sqrt(1+(.043*nx)**2+(.043*ny)**2)
    normal=np.stack([-.043*nx/nz,-.043*ny/nz,1/nz],axis=-1)*127+128
    write('ruts',normal.astype('uint8'))
    a=np.linspace(0,30,512,dtype='f')
    x,y=a[None,:],a[:,None]
    t=noise(x,y,2)*.3+noise(x,y,.45)*.4+noise(x,y,.14)*.37+rng.normal(0,.15,(512,512))
    write('hills',np.stack([161+68*t,145+48*t,89+40*t],axis=-1))
    t=noise(x,y,2,12)*.5+noise(x,y,.45,8)*.5+noise(x,y,.17,3)*.65+rng.normal(0,.17,(512,512))
    write('bark',np.stack([90+54*t,68+42*t,45+36*t],axis=-1))
def atlas():
    random.seed(52)
    rand=random.uniform
    q=512
    a=np.zeros((q*2,q*2,4),'f')
    def stroke(x,y,ang,L,r,col,kind=0):
        c,s=cos(ang),sin(ang)
        u,v=x+c*L,y+s*L
        i,j=max(3,int(min(x,u)-r-1)),max(3,int(min(y,v)-r-1))
        w,h=min(q-3,int(max(x,u)+r+2)),min(q-3,int(max(y,v)+r+2))
        if i>=w or j>=h: return u,v
        xx,yy=np.arange(i,w)[None,:]-x,np.arange(j,h)[:,None]-y
        t=(xx*c+yy*s)/L
        d=(-xx*s+yy*c)/r
        if kind==1:
            mask=(1-(2*t-1)**2)>d*d
            tint=.88+.16*(d>0)+.20*(abs(d)<.09)+.15*t
        elif kind==2:
            mask=(t>=0)&(abs(d)<1-t)
            tint=.52+t*.64+.07*(d>0)
        else:
            mask=(t>=0)&(t<=1)&(abs(d)<1)
            tint=np.ones_like(t)
        crop=tile[j:h,i:w]
        crop[mask,:3]=np.array(col)*tint[mask,None]
        crop[mask,3]=255
        return u,v
    for index in range(4):
        ix,iy=(index%2)*q,(index//2)*q
        tile=a[iy:iy+q,ix:ix+q]
        if index==0:
            for i in range(245):
                x=rand(10,502)
                L=rand(65,400)*(1-abs(x-256)*.001)
                col=np.array([181,166,77])*rand(.53,1.35)
                angle=pi*.5+rand(-.43,.43)
                stroke(x,rand(-8,24),angle,L,rand(1.2,6.1),col,2)
        elif index==1:
            for i in range(37):
                x=rand(0,512)
                angle=pi*.5+rand(-.28,.28)
                col=np.array([106,131,45])*rand(.6,1.28)
                L=rand(125,451)
                for side in (-1,1):
                    for j in range(3):
                        h=rand(2,L*.77)
                        stroke(x+h*cos(angle),h*sin(angle),angle+side*rand(.43,1.29),rand(35,81),rand(3,10),col,1)
                x,y=stroke(x,1,angle,L,1.9,col)
                flower=random.choice([(255,219,92),(245,241,199),(255,174,55),(188,150,240)])
                for j in range(7):
                    stroke(x,y,j*2*pi/7,rand(12,21),5,flower,1)
                stroke(x-7,y,0,14,7,(139,84,29),1)
        elif index==2:
            def twig(x,y,angle,length,level):
                u,v=stroke(x,y,angle,length,2*level+.8,(101,65,41))
                if level:
                    for side in (-1,1):
                        for i in range(2):
                            t=rand(.24,.56) if i==0 else rand(.7,1.0)
                            twig(x+(u-x)*t,y+(v-y)*t,angle+side*rand(.24,1.09),length*rand(.52,.76),level-1)
                if level<=1:
                    for side in (-1,1):
                        for i in range(4):
                            t=rand(.1,1.02)
                            col=np.array([202,205,127])*rand(.53,1.23)+np.array([rand(-16,20),0,0])
                            stroke(x+(u-x)*t,y+(v-y)*t,angle+side*rand(.21,1.9),rand(20,46),rand(6,15),col,1)
            twig(256,0,1.57,182,3)
        else:
            stroke(256,0,pi/2,491,8,(91,65,48))
            for j in range(180):
                y=rand(73,487)
                side=random.choice([-1,1])
                ang=rand(-.55,.46)
                if side<0:ang=pi-ang
                L=(503-y)*rand(.16,.55)
                tint=rand(.42,1.14)*(.71+y*.00072)
                stroke(256,y,ang,L,6,(78,78,43))
                for k in range(22):
                    t=rand(.06,1)
                    stroke(256+L*cos(ang)*t,y+L*sin(ang)*t,ang+rand(-1.1,.95),rand(15,54),rand(4,17),np.array([119,142,88])*tint*rand(.73,1.2),1)
    # Pad the RGB into transparent pixels to keep distant mip levels saturated.
    valid=a[...,3]>0
    for k in range(10):
        for axis,offset in [(0,1),(1,1),(0,-1),(1,-1)]:
            use=~valid & np.roll(valid,offset,axis)
            a[use,:3]=np.roll(a[:,:,:3],offset,axis)[use]
            valid|=use
    write('canopy',a)
if __name__=='__main__':
    ground()
    atlas()
