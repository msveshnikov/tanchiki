"""Procedural village atlas. Run from build_village.py in Blender."""
import bpy
import numpy as np

def generate(folder):
    n = 512
    rng = np.random.default_rng(3829)
    y,x = np.mgrid[0:n,0:n].astype('f') / n

    def noise(u,v=None):
        v=v or u
        d=rng.standard_normal((v,u)).astype('f')
        a=x*u; b=y*v
        i=a.astype('i'); j=b.astype('i')
        a-=i; b-=j
        a=a*a*(3-2*a); b=b*b*(3-2*b)
        p=d[j,i]*(1-a)+d[j,(i+1)%u]*a
        q=d[(j+1)%v,i]*(1-a)+d[(j+1)%v,(i+1)%u]*a
        return p*(1-b)+q*b
    def rep(a):
        return a%1
    def edge(a):
        return np.minimum(rep(a),1-rep(a))
    def clamp(a):
        return np.clip(a,0,1)
    def const(a):
        return np.broadcast_to(a,x.shape)
    def smooth(a):
        return (a+sum(np.roll(a,s,axis) for s in (-1,1) for axis in (0,1)))/5
    def cells(a,b):
        return rng.random((64,64)).astype('f')[np.floor(a).astype('i')%64,np.floor(b).astype('i')%64]-.5
    def mix(a,b,h):
        return np.array(a,'f')+(np.array(b,'f')-np.array(a,'f'))*h[:,:,None]
    diffuse=np.ones((4*n,4*n,4),'f')
    normal=diffuse.copy()
    grain=noise(n)
    grit=(noise(190)*.8+grain*.8+noise(360)*.55)
    cloud=noise(5)+noise(11)*.65+noise(28)*.46+noise(57)*.32+noise(110)*.22
    def put(k,color,lum,h):
        i,j=divmod(k,4)
        sl=np.s_[i*n:(i+1)*n,j*n:(j+1)*n,:3]
        # Byte-backed Blender images take sRGB values directly.
        diffuse[sl]=clamp(color*lum[...,None]/255)
        h=smooth(h)
        m=np.stack([np.roll(h,1,1)-np.roll(h,-1,1),np.roll(h,1,0)-np.roll(h,-1,0),np.ones_like(x)],2)
        normal[sl]=m/np.linalg.norm(m,axis=2,keepdims=True)*.5+.5
    # Weathered lime render, dark washed base, exposed substrate.
    for i,c in enumerate(([224,190,135],[241,230,205])):
        wear=clamp(1.7*cloud+.3*grit-2.95+np.exp(-y*15)*3)
        s=clamp(cloud*.26+noise(48,6)*.092)*.3
        put(i,mix(c,[122,93,65],wear),.98-s+.063*grit-.28*np.exp(-y*11),.16*grit-wear*1.1+cloud*.2)
    a=9*x+.04*cloud+.016*grit; b=13*y+.065*cloud+.024*grit
    a+=np.floor(b)*.47
    a+=cells(a//2,b)*.24
    f=clamp((np.minimum(edge(a),edge(b))-.022)*9+grit*.052)
    put(2,mix([88,77,64],[173,155,128],f),.95+.09*grit+.065*cloud+cells(a,b)*.34,2.4*f+.27*grit+.2*cloud)
    # Overlapping curved terracotta scales.
    b=y*14+.02*noise(17)
    a=x*24+np.floor(b)*.5
    b+=.21*(abs(rep(a)-.5)*2)**2
    a=x*24+np.floor(b)*.5
    h=rep(b)
    r=np.sin(rep(a)*np.pi)
    seam=clamp(1-edge(a)*15)*.27+clamp(h*7-6)*.55
    put(3,mix([132,67,48],[184,96,60],clamp(.65+.25*cloud)),.99-seam+.075*grit+.36*cells(a,b)-.14*r,2.5*(1-h)-.63*r-seam+.09*grit)
    # Wood grain runs vertically, including longitudinal cracks and cut seams.
    u=x+.005*noise(7,3)+.00085*noise(68,8)+.002*noise(18,9)
    knots=np.sin(3.14*(u*153+noise(8)*1.6))
    rings=noise(175,4)*.06+noise(350,16)*.09+.05*knots+.092*noise(69,5)
    splits=clamp((noise(197,4)-1.4)*1.4)
    for k,c in enumerate(([166,112,65],[98,66,46],[70,118,113],[148,112,82])):
        count=[1,1,6,16][k]
        e=edge(x*count+.004*noise(118,17))
        seam=clamp(1-e*23)
        varnish=clamp(noise(13,7)+.4*grit+splits+.25*cloud-1.6+seam*.9)
        put(4+k,mix(c,[178,147,99],varnish),1.+.054*grit+.065*cloud+rings-.42*splits-.58*seam+cells(x*count,const(1))*.25,.9*rings-.55*splits-.12*grit-1.6*seam)
    put(8,mix([48,46,43],[127,82,56],clamp(.43*cloud+.25*grit)),1+.082*grit,.13*grit)
    put(9,mix([22,24,24],[98,126,133],clamp(y*.96+.04*cloud)),.66+.48*y+.05*grit,.01*grit)
    straw=noise(457,10)*.13+noise(199,9)*.14+noise(64,5)*.11+.074*grit
    put(10,[194,145,67],1+straw,straw*1.6)
    put(11,[225,202,163],.95+.07*cloud+.04*grit+.05*np.sin(x*63),.07*grit)
    put(12,[89,112,40],1+.34*cloud+.17*grit,.32*grit)
    put(13,[215,52,29],1+.21*cloud,.15*grit)
    put(14,[232,212,176],.93+.055*cloud+.065*grit,.13*grit)
    put(15,[108,122,126],.93+.075*cloud+.08*grit,.12*grit)
    out=[]
    for name,pixels in [('v_valley',diffuse),('v_relief',normal)]:
        path=folder/(name+'.png')
        img=bpy.data.images.new(name,n*4,n*4,alpha=False)
        if name=='v_relief':
            img.colorspace_settings.name='Non-Color'
        img.pixels.foreach_set(pixels.ravel())
        img.filepath_raw=str(path)
        img.file_format='PNG'
        img.save()
        bpy.data.images.remove(img)
        im=bpy.data.images.load(str(path))
        if name=='v_relief':
            im.colorspace_settings.name='Non-Color'
        out.append(im)
    return out
