"""Rebuild the crystal cup vehicle collection with Blender 5.2."""
from pathlib import Path
from math import sin, cos, tau, pi, atan2, hypot
import bpy, bmesh, sys, json, numpy as np
from mathutils import Vector as V, Euler

ROOT=Path(__file__).resolve().parents[2]
OUT=ROOT/'assets/characters'
TEX=ROOT/'assets/textures'
for path in [OUT,TEX,ROOT/'renders']:
    path.mkdir(exist_ok=True,parents=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version=0
bpy.context.preferences.filepaths.file_preview_type='NONE'
scene=bpy.context.scene
P=pi/2
Y=(P,0,0)
X=(0,P,0)
I=(0,0,0)
S,D,B,A,C,G,W,L,R,H,T=range(11)

def image(name, pixels, normal=False):
    n=pixels.shape[0]
    data=bpy.data.images.new('t_'+name,n,n,alpha=False)
    if normal:
        data.colorspace_settings.name='Non-Color'
    rgba=np.ones((n,n,4),np.float32)
    rgba[:,:,:3]=np.clip(pixels,0,1)
    data.pixels.foreach_set(rgba.ravel())
    data.filepath_raw=str(TEX/('t_'+name+'.png'))
    data.file_format='PNG'
    data.save()
    return data

def painted():
    rng=np.random.default_rng(1284)
    n=1024
    def noise(k):
        x=np.arange(n)*k/n
        i=x.astype(int)
        j=(i+1)%k
        a=x-i
        a=a*a*(3-2*a)
        m=rng.normal(size=(k,k))
        u=m[:,i]*(1-a)+m[:,j]*a
        return (u[i].T*(1-a)+u[j].T*a).T
    cloud=noise(6)*.3+noise(24)*.27+noise(85)*.26+noise(240)*.17
    grain=noise(1024)
    defects=noise(72)+noise(285)*.83+grain*.36
    chips=np.clip((defects-2.23)*3,0,1)
    scuff=np.zeros_like(grain)
    for _ in range(670):
        x,y=rng.integers(0,n,2)
        length=int(min(157,rng.exponential(15)+1))
        ang=rng.normal()*.65
        t=np.arange(length)
        scuff[(y+t*sin(ang)).astype(int)%n,(x+t*cos(ang)).astype(int)%n]=rng.random()*(1-t/length)
    metal=np.maximum(0,(1+cloud*.5+grain*.1)*(1-.73*chips)+scuff*3)
    rust=np.clip((defects+cloud*1.7-1.6)*.83,0,1)
    steel=(np.array([.088,.106,.124])*metal[...,None]*(1-rust[...,None])
          +np.array([.326,.145,.061])*rust[...,None]*(metal[...,None]**1.5))
    paints=np.clip(.75*metal+rust*.15,0,1)[...,None]
    height=grain*.13+cloud*.43-chips-scuff*.8
    normal=np.dstack([.24*(height-np.roll(height,1,1)),.24*(height-np.roll(height,1,0)),np.ones_like(height)])
    normal/=np.linalg.norm(normal,axis=2,keepdims=True)
    return image('forged',steel),image('enamel',paints),image('pitting',.5+.5*normal,True)

iron,paint,bump=painted()
materials=[]
def rgb(s):
    return tuple(((int(s[i:i+2],16)/255+.055)/1.055)**2.4 for i in [0,2,4])+(1,)

def material(name,color,met=.45,rough=.52,glow=0,tex=None):
    m=bpy.data.materials.new(name)
    m.use_nodes=True
    m.use_backface_culling=True
    cc=rgb(color)
    m.diffuse_color=cc
    nodes=m.node_tree.nodes
    link=m.node_tree.links.new
    node=next(n for n in nodes if n.type=='BSDF_PRINCIPLED')
    params=node.inputs
    params['Metallic'].default_value=met
    params['Roughness'].default_value=rough
    params['Base Color'].default_value=cc
    if glow:
        params['Emission Color'].default_value=cc
        params['Emission Strength'].default_value=glow
    if tex:
        src=nodes.new('ShaderNodeTexImage')
        src.image=tex
        src.location=(-720,440)
        if tex==paint:
            mix=nodes.new('ShaderNodeMixRGB')
            mix.blend_type='MULTIPLY'
            mix.inputs[0].default_value=1
            mix.inputs[2].default_value=cc
            mix.location=(-360,440)
            link(src.outputs[0],mix.inputs[1])
            link(mix.outputs[0],params['Base Color'])
        else:
            link(src.outputs[0],params['Base Color'])
        norm=nodes.new('ShaderNodeNormalMap')
        norm.inputs[0].default_value=.47
        norm.location=(-340,-20)
        bump_src=nodes.new('ShaderNodeTexImage')
        bump_src.image=bump
        bump_src.location=(-720,-20)
        link(bump_src.outputs[0],norm.inputs[1])
        link(norm.outputs[0],params['Normal'])
    materials.append(m)
material('WornSteel','51565c',.48,.5,tex=iron)
material('Charcoal','262329',.29,.75)
material('Brass','c68b51',.68,.37,tex=paint)
material('Alloy','a69a87',.6,.47,tex=paint)
material('TeamPaint','069da7',.36,.41,tex=paint)
material('TeamGlow','18eeff',.22,.19,2.)
material('Saffron','ffb62e',.12,.53,tex=paint)
material('Lamp','ffe89e',.1,.22,3.)
material('TailLight','ff3712',.1,.21,2.4)
material('Leather','875638',.08,.7,tex=paint)
material('Tread','645950',.53,.61,tex=paint)

def obj(name,data=None,parent=None,pos=I):
    o=bpy.data.objects.new(name,data)
    col.objects.link(o)
    o.parent=parent
    o.location=pos
    if data is None: o.empty_display_size=.18
    return o

class Batch:
    def __init__(self):
        self.pts=[]
        self.faces=[]
        self.ids=[]
        self.smooth=[]

    def loft(self,center,rings,mat,rot=I,smooth=False,edge=None):
        index=len(self.pts)
        n=len(rings[0])
        base=V(center)
        matrix=Euler(rot).to_matrix() if isinstance(rot,tuple) else rot
        for ring in rings:
            self.pts.extend(base+matrix@V(p) for p in ring)
        def face(ids,material,shade=False):
            self.faces.append(ids)
            self.ids.append(material)
            self.smooth.append(shade)
        face(tuple(range(index,index+n))[::-1],mat)
        for j in range(len(rings)-1):
            for i in range(n):
                a,b=index+i,index+(i+1)%n
                face((a,b,b+n,a+n),edge if edge!=None and j!=1 else mat,smooth)
            index+=n
        face(tuple(range(index,index+n)),mat)

    def mesh(self, name):
        me=bpy.data.meshes.new(name)
        me.from_pydata(self.pts,[],self.faces)
        slots=sorted(set(self.ids))
        for k in slots: me.materials.append(materials[k])
        me.polygons.foreach_set('material_index',np.array([slots.index(i) for i in self.ids],np.int32))
        me.polygons.foreach_set('use_smooth',np.array(self.smooth,dtype=bool))
        me.update()
        # World-space box projection keeps cast iron grain isotropic.
        normals=np.empty((len(self.faces),3),np.float32)
        me.polygons.foreach_get('normal',normals.ravel())
        axes=np.repeat(np.abs(normals).argmax(axis=1),[len(f) for f in self.faces])
        coords=np.array(self.pts)[np.concatenate(self.faces)]
        uv=np.column_stack([np.where(axes==0,coords[:,1],coords[:,0]),np.where(axes==2,coords[:,1],coords[:,2])])/2.72
        me.uv_layers.new().data.foreach_set('uv',np.asarray(uv,np.float32).ravel())
        me.update()
        # Tangent-space normal export requires no faces larger than quads.
        bm=bmesh.new()
        bm.from_mesh(me)
        bmesh.ops.triangulate(bm,faces=[f for f in bm.faces if len(f.verts)>4])
        bm.to_mesh(me)
        bm.free()
        me.update()
        print(name,len(me.vertices),'vertices,',sum(len(f)-2 for f in self.faces),'triangles')
        return me

def ring(x,y,z,c,dy=0):
    return [(u,v+dy,z) for u,v in ((-x+c,-y),(x-c,-y),(x,-y+c),(x,y-c),(x-c,y),(-x+c,y),(-x,y-c),(-x,-y+c))]

def box(p,d,m=S,b=0,r=I,e=None):
    x,y,z=[q*.5 for q in d]
    if b:
        b=min(b,min(x,y,z)*.78)
        rings=[ring(x-a,y-a,h,max(.001,b-a*.75)) for h,a in ((-z,b),(-z+b,0),(z-b,0),(z,b))]
    else:
        rings=[[(-x,-y,h),(x,-y,h),(x,y,h),(-x,y,h)] for h in (-z,z)]
    batch.loft(p,rings,m,r,edge=e)

def lathe(p,profile,m=S,n=16,r=I,smooth=True):
    batch.loft(p,[[(cos(tau*i/n)*a,sin(tau*i/n)*a,h) for i in range(n)] for h,a in profile],m,r,smooth)

def cyl(p,a,l,m=S,n=12,r=I,b=0):
    h=l/2
    profile=[(-h,a-b),(-h+b,a),(h-b,a),(h,a-b)] if b else [(-h,a),(h,a)]
    lathe(p,profile,m,n,r,n>8)

def pipe(a,b,d,m=B,n=8):
    v=V(b)-V(a)
    cyl(V(a)+v*.5,d,v.length,m,n,v.to_track_quat('Z','Y').to_matrix())

def tube(pts,d,m):
    for a,b in zip(pts,pts[1:]): pipe(a,b,d,m)

def path(s,x,y,z):
    return [(s*(x+.115*cos(i*tau/12)),y,z+.135*sin(i*tau/12)) for i in range(13)]

def plate(p,xy,depth,m,r=I):
    # XY silhouette extruded in local Z, with winding corrected for mirrored faces.
    if sum(u*y-v*x for (u,v),(x,y) in zip(xy,xy[1:]+xy[:1]))<0: xy=xy[::-1]
    batch.loft(p,[[(x,y,h) for x,y in xy] for h in (-depth/2,depth/2)],m,r)

def bolt(p,r=I,a=.033):
    cyl(p,a,.034,B,6,r)

def wheels(parent,x,y,len_,width,count,side):
    global batch
    original=batch
    radius=.45
    sep=(len_-2*radius)/(count-1)
    rad=min(.388,.49*sep)
    batch=Batch()
    cyl(I,rad,width*.83,D,16,X)
    cyl((side*width*.395,0,0),rad*.885,.088,T,16,X,.014)
    cyl((side*width*.47,0,0),rad*.365,.056,T,10,X)
    for j in range(6):
        ang=tau*j/6
        box((side*width*.452,rad*.533*cos(ang),rad*.533*sin(ang)),(.034,rad*.52,.06),T,r=(ang,0,0))
    wheel=batch.mesh('Hub')
    batch=original
    for i in range(count):
        obj('Wheel',wheel,parent,(x,y+(i-(count-1)/2)*sep,.49))

def treads(parent,x,y,length,width,n,side):
    wheels(parent,x,y,length,width,n,side)
    span=length-.9
    count=int(span/.20)
    def shoe(c,ang,d):
        box(c,(width,d*.96,.097),T,r=(ang,0,0))
        box((x,c[1]+.063*sin(ang),c[2]-.063*cos(ang)),(width*.96,.049,.034),A,r=(ang,0,0))
        if abs(sin(ang))>.1:
            for dx in [-width*.35,width*.35]:
                box((x+dx,c[1]+.053*sin(ang),c[2]-.053*cos(ang)),(.055,d*.76,.019),D,r=(ang,0,0))
    for i in range(count):
        u=y+span*((i+.5)/count-.5)
        shoe((x,u,.08),0,span/count)
        if abs(u-y)>span*.32:
            shoe((x,u,.90),pi,span/count)
    for s in [-1,1]:
        for i in range(7):
            ang=s*(i+.5)*pi/7
            shoe((x,y+s*span/2+.41*sin(ang),.49-.41*cos(ang)),ang,.188)
    box((x,y,.84),(width*.94,span,.23),D)

def gear_roll(x,y,h):
    cyl((x,y,h),.175,.83,H,14,Y,.025)
    cyl((x,y+.42,h),.12,.025,D,14,Y)
    cyl((x,y+.437,h),.086,.02,H,14,Y)
    cyl((x,y+.452,h),.04,.02,D,10,Y)
    for s in (-1,1):
        cyl((x,y+.26*s,h),.185,.06,D,14,Y)
        box((x,y+.26*s,h+.184),(.098,.083,.027),B)
    box((x,y,h-.133),(.355,.895,.115),D,.035)

def lantern(x,y,h):
    cyl((x,y,h+.12),.129,.25,G)
    for z in [.02,.24]:
        cyl((x,y,h+z),.16,.057,B)
    for s in (-1,1):
        for d in (-1,1):
            cyl((x+.10*s,y+.10*d,h+.13),.016,.22,A,6)
    cyl((x,y,h+.295),.073,.065,S)

def fin(x,y,z,s,scale):
    r=(P,0,s*P)
    def layer(dx,verts,depth,m):
        plate((s*(x+dx),y,z),[(s*a*scale,b*scale) for a,b in verts],depth,m,r)
    layer(0,[(-1,0),(-.21,.355),(.51,.61),(1.2,.72),(.855,.445),(.48,.025),(-.11,-.05)],.10,B)
    layer(0,[(-.86,.02),(-.21,.335),(.51,.58),(1.07,.675),(.834,.445),(.45,.055),(-.11,-.03)],.12,S)
    for i in range(4):
        a=.158*i-.04
        layer(.065,[(a,.105),(a+.07,.11),(a+.293,.35+i*.032),(a+.214,.343+i*.032)],.023,G)
    layer(.065,[(-.68,.074),(-.19,.286),(.455,.51),(.72,.545),(-.15,.222)],.017,C)
    for a,b in [(-.29,.073),(.69,.46)]:
        bolt((s*(x+.066),y+scale*a,z+scale*b),X)

def stripe(p,angle,depth,width,height,m=W):
    # In-plane parallelogram within an armor panel.
    skew=height*.33
    plate(p,[(-width/2-skew,-height/2),(width/2-skew,-height/2),(width/2+skew,height/2),(-width/2+skew,height/2)],depth,m,(P,0,angle))

def body(root,k,h):
    global batch
    batch=Batch()
    half=[2.19,2.29,2.56][k]
    tx=[1.265,1.365,1.49][k]
    tw=[.665,.73,.75][k]
    batch.loft(I,[ring(.85,half-.39,.28,.18),ring(1.116,half,.70,.18),ring(1.059,half-.555,h,.179,.278)],S)
    box((0,.337,h-.078),(2.28,half*2-.987,.155),S,.056)
    # Front glacis, inset slots and worn band.
    start=V((0,-half-.018,.689))
    end=V((0,-half+.81,h+.017))
    vector=end-start
    slope=atan2(vector.z,vector.y)
    mid=(start+end)/2
    for x,w,m,z in [(0,1.45,D,0),(0,1.33,S,.034),(0,.66,C,.055),(-.577,.108,A,.058),(.577,.108,A,.058)]:
        box(mid+V((x,-z*sin(slope),z*cos(slope))),(w,vector.length,.066),m,.019,(slope,0,0))
    for j in range(5):
        t=.19+j*.15
        center=start+t*vector
        box(center+V((0,-.089*sin(slope),.089*cos(slope))),(.40,.093,.027),D,r=(slope,0,0))
        box(center+V((0,-.099*sin(slope),.099*cos(slope))),(.29,.048,.023),G,r=(slope,0,0))
        for s in (-1,1):
            bolt(center+V((.443*s,-.073*sin(slope),.073*cos(slope))),(slope,0,0))
    for d in (-1,1):
        box((0,d*(half-.051),.575),(1.607,.194,.36),S,.043)
        for s in (-1,1):
            tube(path(s,.698,d*(half+.13),.53),.029,B)
            box((.698*s,d*(half+.056),.671),(.131,.21,.115),T,.018)
        if k==1:
            for j in range(4):
                stripe((-.45+j*.30,d*(half+.052),.575),0,.017,.15,.315)
    box((0,half-.061,.968),(1.14,.197,.604),A,.052)
    box((0,half+.051,.968),(1.,.049,.493),D,.016)
    for s in (-1,1):
        for t in (-1,1): bolt((s*.519,half+.042,.968+.232*t),Y)
    box((0,half-.51,h+.036),(.446,.753,.079),C,.029)
    for i in range(2):
        for s in (-1,1):
            box((.079*s,half-.435+i*.141,h+.077),(.207,.045,.02),A,r=(0,0,s*.60))
    for j in range(5):
        z=.784+j*.093
        box((0,half+.078,z),(.954,.068,.039),B,r=(-.41,0,0))
        if k==0: box((0,half+.062,z+.04),(.89,.016,.045),G)
    for s in (-1,1):
        x=tx*s
        # Tail lights, front lamps and deck ventilation.
        for d in (-1,1):
            cx=.881*s
            cy=(half-.135)*d
            box((cx,cy-d*.199,.935),(.335,.611,.293),S,.043)
            box((cx,cy,.945),(.316,.26,.293),S,.042)
            cyl((cx,cy+.15*d,.945),.138,.108,B,12,Y,.016)
            cyl((cx,cy+.211*d,.945),.097,.03,L if d<0 else R,12,Y)
            if d<0:
                for t in [-1,1]:
                    box((cx+.035*t,cy-.232,.945),(.013,.029,.207),D)
        box((s*.65,half-.549,h+.014),(.65,.705,.05),D,.024)
        for j in range(8):
            box((s*.65,half-.849+j*.087,h+.047),(.60,.043,.058),T,r=(.32,0,0))
        for t in (-1,1): box((s*.65+.299*t,half-.549,h+.077),(.032,.72,.034),B)
        if k==2:
            modules=[(-1.442,2.22,3),(1.442,2.22,3)]
            box((x*.92,0,.81),(tw,.87,.53),S,.08)
            for i in range(5):
                box((x*1.168,-.221+.11*i,.81),(.08,.063,.364),T,r=(-.17,0,0))
        else:
            modules=[(0,half*2,5)]
        for cy,length,num in modules:
            treads(root,x,cy,length,tw,num,s)
            # Folded mudguards.
            for d in (-1,1):
                box((x,cy+d*length*.46,.964),(tw+.111,.51,.073),S,.019,(-.47*d,0,0))
                box((x,cy+d*length*.46,.996),(tw*.5,.485,.033),C,r=(-.47*d,0,0))
            box((x,cy,1.084),(tw+.13,length-.613,.13),S,.036)
            for i in range(3):
                y=cy+(i-1)*(length-.60)/3
                box((x,y,1.162),(tw+.122,(length-.60)/3-.017,.086),S,.025)
                box((x,y,1.207),(tw*.465,(length-.60)/3-.024,.018),C)
                for t in (-1,1): bolt((x+t*tw*.475,y,1.212))
            outer=tx+tw/2+.033
            if k==2:
                for thick,frac,m in [(.103,1,B),(.121,.936,S)]:
                    a=(length*.50-.096)*frac
                    plate((outer*s,cy,.69),[(-a,0),(-a*.73,.334*frac),(a*.73,.334*frac),(a,.0),(a*.695,-.269*frac),(-a*.695,-.269*frac)],thick,m,(P,0,s*P))
                for d in (-1,1):
                    stripe(((outer+.064)*s,cy+.344*d,.704),d*P,.02,.205,.512,C)
                    for z in [.528,.904]: bolt(((outer+.073)*s,cy+.593*d,z),X)
            elif k==1:
                for i in range(5):
                    y=-1.60+i*.8
                    box((s*outer,y,1.011),(.112,.784,.455),S,.03)
                    if i<2:
                        for d in (-1,1):
                            stripe(((outer+.058)*s,y+d*.17,1.011),s*P,.02,.155,.39)
                    elif i==3: stripe(((outer+.058)*s,y,1.011),s*P,.02,.266,.39,C)
                    for t in (-1,1): bolt(((outer+.057)*s,y+t*.322,1.14),X)
            else:
                fin(outer,1.018,.723,s,1.156)
        gear_roll(x,1.32 if k!=2 else 1.10,1.374)
        lantern(x,.491 if k!=2 else 1.884,1.233)
        if k!=0:
            cyl((x,-.306,1.245),.106,.565,T,12,Y)
            for d in (-1,1): cyl((x,-.306+d*.25,1.245),.113,.048,B,12,Y)
    obj('Hull',batch.mesh('Hull'),root)

def crown(z,radius):
    cyl((0,0,z),radius,.128,D,24)
    cyl((0,0,z+.086),radius*.914,.056,B,24)
    cyl((0,0,z+.136),radius*.752,.088,S,16)
    for i in range(12):
        t=tau*i/12
        box((cos(t)*radius,sin(t)*radius,z),(.025,.079,.075),G,r=(0,0,t))
    # Faceted crystal within three gilded talons.
    for a in range(4):
        t=tau*(a+.5)/4
        vec=V((cos(t),sin(t),0))
        p=V((0,0,z+.141))
        for u,v,h,g,d in [(.226,.323,0,.174,.031),(.323,.301,.174,.298,.022),(.301,.212,.298,.388,.016)]:
            pipe(p+vec*u+V((0,0,h)),p+vec*v+V((0,0,g)),d,B)
    lathe((0,0,z+.156),[(0,.116),(.169,.192),(.541,.002)],G,7,I,False)
    for i in range(7):
        a=tau*i/7
        pipe((cos(a)*.192,sin(a)*.192,z+.325),(0,0,z+.7),.009,A,5)

def dome(k,z):
    w=[.947,1.088][k]
    lathe(I,[(.039,w*.98),(.125,w),(.399*z,.947*w),(.732*z,.802*w),(.935*z,.582*w),(z,.365*w)],S,32)
    cyl((0,0,.111),w+.025,.081,B,32)
    for j in range(18):
        t=tau*j/18
        bolt((cos(t)*w,sin(t)*w,.177),Euler((0,P,t)).to_matrix(),.044)
    for s in (-1,1):
        # Curved armored ribs across the shell.
        for theta in [-.964,.76,1.79]:
            arm=[(s*cos(theta)*a*w,sin(theta)*a*w,z*b) for a,b in [(.985,.203),(.954,.404),(.81,.727),(.592,.939),(.39,1)]]
            tube(arm,.044,A)
        if k==0:
            fin(.86,.814,.287,s,.89)
        else:
            nr=Euler((0,s*1.13,0)).to_matrix()
            for a,x,y,m in [(.216,.927,.53,D),(.172,.975,.556,B),(.119,1.,.566,G)]:
                cyl((s*x,0,y),a,.091,m,16,nr)
            cyl((s*.644,.881,.391),.173,.826,W,14,X,.02)
            for d in [-1,1]:
                cyl((s*.644+d*.277,.881,.391),.19,.065,D,14,X)
            cyl((s*1.061,.881,.391),.136,.032,B,14,X)
            cyl((s*1.08,.881,.391),.094,.019,S,14,X)
        tube([(s*.39,-.95,.257),(s*.738,-.733,.24),(s*w,-.127,.277),(s*w,.299,.32),(s*.60,.884,.417)],.043,H)
    box((0,.936,.325),(1.046,.28,.352),S,.073)
    for i in range(7):
        box(((i-3)*.125,1.076,.326),(.065,.024,.195),C if i%2 else G)
    crown(z,.433)

def stepped(z):
    batch.loft(I,[ring(1.1,1.05,.01,.259),ring(1.057,.94,.41,.22,.059),ring(.814,.806,.565,.182,.123),ring(.571,.527,z,.098,.147)],S)
    cyl((0,0,.084),1.171,.094,B,12)
    for s in (-1,1):
        for y in [-.45,.535]:
            tube([(s*1.058,y,.214),(s*.858,y,.577),(s*.61,y,z+.021)],.072,A)
        for j in range(2):
            box((s*.747,.121+(j-.5)*.24,.947),(.107,.205,.87),B,.017,(0,-s*.304,0))
            box((s*.797,.121+(j-.5)*.24,.967),(.066,.121,.769),G,.012,(0,-s*.304,0))
        box((s*.245,.855,.893),(.224,.105,.961),C,.018,(.331,0,0))
        box((s*.245,.909,.893),(.125,.063,.849),G,.012,(.331,0,0))
        for j in range(5): bolt((s*1.082,(j-2)*.24,.302),X,.046)
    box((0,.121,z),(.997,1.04,.146),S,.044)
    crown(z+.071,.464)

def flare(x,y,z,radius,length):
    lathe((x,y,z),[(-.21,radius*.5),(0,radius),(length,.001)],G,8,Y,False)
    for i in range(0,8,2):
        a=tau*i/8
        pipe((x+radius*cos(a),y,z+radius*sin(a)),(x,y-length,z),.008,A,5)

def projector(parent,k):
    z=[.458,.504,.788][k]
    if k==0:
        cyl((0,-1.071,z),.329,.988,S,16,Y,.034)
        for i in range(3):
            cyl((0,-1.11-i*.169,z),.359,.06,B,16,Y)
        cyl((0,-1.351,z),.342,.057,G,18,Y)
        for i in range(12):
            a=tau*i/12
            bolt((.286*cos(a),-1.566,z+.286*sin(a)),Y)
        for x in (-.166,.166):
            cyl((x,-2.16,z),.143,1.237,C,10,Y)
            for s in (-1,1):
                box((x,-2.136,z+s*.124),(.169,1.154,.076),A,.019)
                for j in range(4): bolt((x,-2.509+.246*j,z+s*.166),I,.024)
            for y in [-1.76,-2.71]: cyl((x,y,z),.175,.113,B,10,Y,.015)
            flare(x,-2.90,z,.129,.791)
    if k==1:
        cyl((0,-1.762,z),.218,1.792,C,16,Y,.025)
        for i in range(5): cyl((0,-1.06-i*.351,z),.249,.097,B,16,Y,.017)
        lathe((0,-2.45,z),[(0,.287),(.20,.488),(.61,.488),(.63,.424)],S,24,Y)
        cyl((0,-2.871,z),.50,.258,G,24,Y)
        for y in [-2.696,-3.04]:
            cyl((0,y,z),.551,.132,B,24,Y,.018)
        cyl((0,-3.11,z),.426,.032,G,24,Y)
        cyl((0,-3.13,z),.371,.038,D,24,Y)
        cyl((0,-3.15,z),.284,.046,A,24,Y)
        for i in range(10):
            a=tau*i/10
            x,zz=.519*cos(a),z+.519*sin(a)
            box((x,-2.886,zz),(.075,.506,.122),S,.013,(0,-a,0))
            bolt((x,-3.142,zz),Y)
        flare(0,-3.207,z,.243,.527)
    if k==2:
        for x in [-.381,.381]:
            box((x,-1.993,z),(.698,2.38,.615),S,.094)
            for j in range(5):
                box((x,-1.037-.149*j,z),(.742,.075,.675),B,.017)
            box((x,-2.594,z),(.731,.94,.403),C,.029)
            box((x,-3.147,z),(.65,.142,.555),D,.032)
            box((x,-3.229,z),(.51,.058,.427),G,.036)
            for s in [-1,1]:
                for t in [-1,1]:
                    box((x+.291*s,-2.501,z+.249*t),(.121,1.799,.133),A,.031)
                    box((x+.291*s,-3.327,z+.249*t),(.166,.227,.162),B,.029)
                    bolt((x+.291*s,-3.448,z+.249*t),Y)
                for j in range(4):
                    bolt((x+.292*s,-1.872-.34*j,z+.317))
            flare(x,-3.379,z,.182,.453)
    obj('MARK_Muzzle',None,parent,(0,-[3.714,3.763,3.854][k],z))

def build(k,name):
    global col,batch
    col=bpy.data.collections.new(name)
    scene.collection.children.link(col)
    root=obj(name)
    h=[1.221,1.331,1.438][k]
    body(root,k,h)
    batch=Batch()
    turret=obj('Turret',None,root,(0,.158,h))
    cyl(I,[1.001,1.132,1.162][k],.126,D,24)
    if k<2: dome(k,[.729,.932][k])
    else: stepped(1.34)
    projector(turret,k)
    obj('Crown',batch.mesh('Crown'),turret)
    bpy.ops.object.select_all(action='DESELECT')
    bpy.context.view_layer.update()
    for ob in col.objects: ob.select_set(True)
    bpy.context.view_layer.objects.active=root
    dest=OUT/(name+'.gltf')
    bpy.ops.export_scene.gltf(filepath=str(dest),export_format='GLTF_SEPARATE',
        export_texture_dir='../textures',use_selection=True,export_yup=True,export_animations=False,
        export_tangents=True,export_cameras=False,export_lights=False)
    doc=json.loads(dest.read_text(encoding='utf8'))
    # Retain exact node names independent of Blender's global object numbering.
    for node in doc['nodes']:
        node['name']=node['name'].replace('.','_')
    for m in doc['materials']:
        if m['name']=='TeamPaint':
            m['pbrMetallicRoughness']['baseColorFactor']=list(rgb('069da7'))
    dest.write_text(json.dumps(doc,ensure_ascii=False,indent=2),encoding='utf8')
    for ob in col.objects:
        if ob!=root: ob.name=name+'_'+ob.name
    return root

names=['swift','bumblebee','monolith']
options=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
selected=options[options.index('--only')+1].split(',') if '--only' in options else names
roots=[build(i,n) for i,n in enumerate(names) if n in selected]
col=scene.collection
world=bpy.data.worlds.new('Studio')
scene.world=world
world.use_nodes=True
world.node_tree.nodes.get('Background').inputs[0].default_value=(.51,.59,.72,1)
world.node_tree.nodes.get('Background').inputs[1].default_value=.57
mat=bpy.data.materials.new('Slate')
mat.diffuse_color=(.151,.13,.122,1)
ground=bpy.data.meshes.new('Studio floor')
ground.from_pydata([(-100,-100,0),(100,-100,0),(100,100,0),(-100,100,0)],[],[(0,1,2,3)])
ground.materials.append(mat)
obj('Ground',ground)
for i,(pos,energy,color) in enumerate([((-5,-6,9),1915,(1,.80,.61)),((2,6,6),2355,(1,.735,.468)),((4,-3,6),1682,(.66,.814,1))]):
    light=bpy.data.lights.new('Softbox','AREA')
    light.energy=energy
    light.size=6.4
    light.color=color
    obj('Lamp',light,None,pos).rotation_euler=(-V(pos)).to_track_quat('-Z','Y').to_euler()
cam=obj('Camera',bpy.data.cameras.new('StudioCamera'))
cam.data.type='ORTHO'
cam.data.ortho_scale=7.25*len(roots)
scene.camera=cam
scene.render.engine='CYCLES'
scene.cycles.samples=4
scene.cycles.max_bounces=3
scene.cycles.use_denoising=True
scene.render.resolution_percentage=88
scene.render.resolution_x=672*len(roots)
scene.render.resolution_y=492
scene.view_settings.look='AgX - Medium High Contrast'
def pose(back):
    aim=V((0,-.322,1.46))
    eye=V((8,13,6 if back else 4.9)) if back else V((9,-13,4.9))
    cam.location=eye+aim
    cam.rotation_euler=(-eye).to_track_quat('-Z','Y').to_euler()
    right=cam.rotation_euler.to_matrix()@V((1,0,0))
    for j,o in enumerate(roots):
        o.location=right*(j-(len(roots)-1)/2)*6.67
    bpy.context.view_layer.update()
    scene.render.filepath=str(ROOT/'renders'/('vehicles_rear.png' if back else 'vehicles_front.png'))
pose(False)
if selected==names:
    for img in (iron,paint,bump):
        img.filepath='//../assets/textures/'+img.name+'.png'
    bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/'blender/vehicles.blend'),compress=True)
if '--no-render' not in options:
    for back in (False,True):
        pose(back)
        bpy.ops.render.render(write_still=True)
print('VEHICLES DONE')


