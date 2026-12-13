"""Rebuild the Valley vehicle collection with Blender 5.2."""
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
S,D,B,A,C,G,W,L,R,H,T,F=range(12)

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
    # Broad patches under fine chipped enamel. Periodic noise avoids seams.
    cam=noise(3)*.65+noise(6)*.52+noise(14)*.23+noise(47)*.073
    colors=np.array([[.068,.078,.054],[.176,.192,.117],[.245,.212,.142]])
    steel=colors[(cam>-.55).astype(int)+(cam>.62).astype(int)]
    steel=steel*(.78+metal[...,None]*.24)
    steel=steel*(1.-chips[...,None]*.6)+np.array([.15,.079,.041])*rust[...,None]*.32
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
        norm.inputs[0].default_value=.27
        norm.location=(-340,-20)
        bump_src=nodes.new('ShaderNodeTexImage')
        bump_src.image=bump
        bump_src.location=(-720,-20)
        link(bump_src.outputs[0],norm.inputs[1])
        link(norm.outputs[0],params['Normal'])
    materials.append(m)
material('FieldPaint','797d61',.18,.69,tex=iron)
material('Charcoal','202120',.12,.8)
material('Fasteners','585746',.55,.55,tex=paint)
material('Alloy','807767',.45,.58,tex=paint)
material('TeamPaint','449da7',.1,.71,tex=paint)
material('Glass','253638',.52,.23)
material('Marking','e0d9ba',.08,.71,tex=paint)
material('Lamp','ffe7bb',.2,.27,.68)
material('TailLight','b52716',.18,.23,.36)
material('Canvas','786446',.03,.86,tex=paint)
material('Tread','514d43',.44,.69,tex=paint)
material('DarkMetal','373b36',.62,.49,tex=paint)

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

def stowage(x,y,z,length):
    box((x,y,z),(.46,length,.27),S,.04)
    box((x,y,z+.135),(.482,length+.016,.055),B,.017)
    for d in (-1,1):
        box((x,y+d*length*.31,z),(.49,.048,.329),F,.008)
        box((x,y+d*length*.31,z+.172),(.13,.066,.027),A)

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
    for x,w,m,z in [(0,1.56,D,0),(0,1.51,S,.034),(-.577,.108,C,.058),(.577,.108,C,.058)]:
        box(mid+V((x,-z*sin(slope),z*cos(slope))),(w,vector.length,.066),m,.019,(slope,0,0))
    for t in [.14,.85]:
        for x in (-.69,-.32,.32,.69):
            bolt(start+t*vector+V((x,-.078*sin(slope),.078*cos(slope))),(slope,0,0))
    box((0,-half+.79,h+.062),(.527,.217,.16),S,.038)
    box((0,-half+.671,h+.084),(.36,.03,.067),G)
    for d in (-1,1):
        box((0,d*(half-.051),.575),(1.607,.194,.36),S,.043)
        for s in (-1,1):
            tube(path(s,.698,d*(half+.13),.53),.029,B)
            box((.698*s,d*(half+.056),.671),(.131,.21,.115),T,.018)
    box((0,half-.061,.968),(1.14,.197,.604),A,.052)
    box((0,half+.051,.968),(1.,.049,.493),D,.016)
    for s in (-1,1):
        for t in (-1,1): bolt((s*.519,half+.042,.968+.232*t),Y)
    box((0,half-.51,h+.036),(.446,.753,.079),S,.029)
    for i in range(2):
        for s in (-1,1):
            box((.079*s,half-.435+i*.141,h+.077),(.207,.045,.02),A,r=(0,0,s*.60))
    for j in range(5):
        z=.784+j*.093
        box((0,half+.078,z),(.954,.068,.039),B,r=(-.41,0,0))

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
        modules=[(0,half*2,[5,6,7][k])]
        for cy,length,num in modules:
            treads(root,x,cy,length,tw,num,s)
            # Folded mudguards.
            for d in (-1,1):
                box((x,cy+d*length*.46,.964),(tw+.111,.51,.073),S,.019,(-.47*d,0,0))

            box((x,cy,1.084),(tw+.13,length-.613,.13),S,.036)
            for i in range(3):
                y=cy+(i-1)*(length-.60)/3
                box((x,y,1.162),(tw+.122,(length-.60)/3-.017,.086),S,.025)

                for t in (-1,1): bolt((x+t*tw*.475,y,1.212))
            outer=tx+tw/2+.033
            if k:
                count=5 if k==1 else 7
                span=(length-.4)/count
                for i in range(count):
                    y=(i-(count-1)*.5)*span
                    height=.46 if k==1 else (.76 if 0<i<count-1 else .59)
                    box((s*outer,y,1.19-height*.5),(.112,span-.016,height),S,.022)
                    if i==1: stripe(((outer+.058)*s,y,.967),s*P,.016,.14,.376,C)
                    for t in (-1,1): bolt(((outer+.057)*s,y+t*span*.359,1.112),X)
            else:
                for i in range(4):
                    box((outer*s,-1.47+.98*i,1.05),(.083,.935,.19),S,.016)
                    bolt(((outer+.045)*s,-1.47+.98*i,1.075),X)
        gear_roll(x,1.37,1.39)
        stowage(x,.241,1.359,.87)
        if k!=0: stowage(x,-.71,1.359,.934)
        else:
            for j in range(3): box((x,-.38-j*.25,1.256),(.478,.216,.074),T,.015)
    obj('Hull',batch.mesh('Hull'),root)

def hatch(x,y,z,r,raised):
    lift=.135 if raised else .038
    cyl((x,y,z+.011),r+.028,.056,F,24)
    cyl((x,y,z+lift*.5+.03),r,lift,S,24,I,.012)
    if raised:
        for i in range(10):
            a=tau*i/10
            box((x+cos(a)*r,y+sin(a)*r,z+.106),(.029,.121,.07),G,.008,(0,0,a))
    top=z+lift+.055
    cyl((x,y,top),r+.008,.058,S,24,I,.012)
    for d in [-1,1]:
        box((x+.094*d,y+r,top),(.102,.132,.068),B,.01)
    tube([(x-.073,y-.08,top),(x-.073,y-.08,top+.077),(x+.073,y-.08,top+.077),(x+.073,y-.08,top)],.016,F)

def shell(k):
    z=[.56,.756,.89][k]
    w=[.95,1.14,1.31][k]
    if k==1:
        # Rounded cast silhouette with a flat roof.
        rings=[]
        for h,a in [(0,.9),(.072,.985),(.224,1),(.411,.98),(.56,.91),(.698,.80),(z,.672)]:
            rings.append([(w*a*cos(i*tau/32),1.205*a*sin(i*tau/32)+.081,h) for i in range(32)])
        batch.loft(I,rings,S,smooth=True)
    else:
        cut=.364 if k==0 else .474
        batch.loft(I,[ring(w*.88,.992,.02,cut,.072),ring(w,1.17,.23,cut,.098),
                      ring(w*.956,1.102,z*.67,cut,.17),ring(w*.78,.914,z,.23,.263)],S)
        if k==2:
            for s in (-1,1):
                for i in range(3):
                    box((s*1.228,-.462+.456*i,.49),(.189,.442,.46),S,.033,(0,-s*.19,0))
                    bolt((s*1.33,-.46+.456*i,.466),X)
    hatch(-.331,.213,z,.266 if k==0 else .312,True)
    hatch(.347,.085,z,.228 if k==0 else .255,False)
    for s in (-1,1):
        # Rails and muted team tabs.
        ex=w+.06
        tube([(s*(w-.065),-.466,.32),(s*ex,-.466,.32),(s*ex,.476,.32),(s*(w-.065),.476,.32)],.019,F)
        box((ex*s,.072,.287),(.028,.471,.272),C,.007)
        for t in [-1,1]:
            box((s*(ex+.016),.072+.151*t,.288),(.014,.047,.227),W)
        box((s*.733,-.644,.254),(.196,.24,.225),S,.026)
        for i in range(2):
            bolt((s*(.663+i*.072),-.774,.263),Y)
    # Back basket, rolled canvas, straps and high-contrast fleet number.
    rear=1.28 if k==1 else 1.318
    box((0,rear,.262),(w*1.63,.402,.36),S,.045)
    box((0,rear+.199,.274),(w*1.53,.042,.28),F,.013)
    box((0,rear+.23,.274),(.72,.035,.275),C,.009)
    for i,bits in enumerate([['1111110','1101101'],['0110000','1111001'],['1111001','0110011']][k]):
        x=i*.179-.09
        for bit,(dx,dz,b,h) in zip(bits,[(0,.098,.101,.021),(.051,.049,.021,.096),(.051,-.049,.021,.096),(0,-.098,.101,.021),(-.051,-.049,.021,.096),(-.051,.049,.021,.096),(0,0,.101,.021)]):
            if bit=='1': box((-x-dx,rear+.253,.276+dz),(b,.01,h),W)
    cyl((0,rear,.547),.133,w*1.41,H,16,X,.024)
    for s in [-1,1]:
        cyl((s*w*.49,rear,.547),.14,.064,D,16,X)
        for t in [-1,1]:
            box((s*w*.687,rear+t*.175,.398),(.037,.042,.51),B)
        for h in [.446,.617]: box((0,rear+s*.175,h),(w*1.4,.032,.031),B)
    base=V((w*.69,.744,z*.71))
    cyl(base,.061,.253,F,12)
    pipe(base,base+V((.097,.267,1.21+.182*k)),.011,D,6)

def silhouette(parent,k):
    # Decorative single forward silhouette on each fictional game model.
    z=[.289,.392,.447][k]
    length=[3.78,4.24,4.65][k]
    radius=[.09,.113,.132][k]
    box((0,-.921,z),(.693,.65,.502),S,.102)
    cyl((0,-1.186,z),.239,.31,F,20,Y,.031)
    lathe((0,0,z),[(1.18,.209),(1.376,.204),(1.594,radius*1.29),
                    (2.16,radius*1.11),(length-.09,radius),(length,radius)],S,24,Y)
    for y,r,l in [(1.47,.202,.09),(2.09,radius*1.18,.06),(length-.089,radius*1.095,.181)]:
        cyl((0,-y,z),r,l,F,20,Y,.008)
    cyl((0,-length-.004,z),radius*.814,.011,D,24,Y)
    if k==2:
        cyl((0,-2.564,z),radius*1.315,.52,S,24,Y,.039)
    obj('MARK_Muzzle',None,parent,(0,-length-.035,z))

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
    shell(k)
    silhouette(turret,k)
    obj('Top',batch.mesh('Top'),turret)
    bpy.ops.object.select_all(action='DESELECT')
    bpy.context.view_layer.update()
    for ob in col.objects: ob.select_set(True)
    bpy.context.view_layer.objects.active=root
    dest=OUT/(name+'.gltf')
    bpy.ops.export_scene.gltf(filepath=str(dest),export_format='GLTF_SEPARATE',
        export_keep_originals=True,use_selection=True,export_yup=True,export_animations=False,
        export_tangents=True,export_cameras=False,export_lights=False)
    doc=json.loads(dest.read_text(encoding='utf8'))
    for img in doc['images']:
        img['uri']='../textures/'+Path(img['uri']).name
        assert (OUT/img['uri']).is_file()
    # Retain exact node names independent of Blender's global object numbering.
    for node in doc['nodes']:
        node['name']=node['name'].replace('.','_')
    for m in doc['materials']:
        finish=next(mat for mat in materials if mat.name==m['name'])
        if m['name']!='FieldPaint':
            m['pbrMetallicRoughness']['baseColorFactor']=list(finish.diffuse_color)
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
    aim=V((0,-.62,1.4))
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


