"""Blender -b --factory-startup -P blender/scripts/build_landscape.py [-- --reuse --no-render]."""
from pathlib import Path
import sys, random, json, math
from math import sin,cos,pi,hypot
import bpy
import numpy as np
from mathutils import Vector as V, noise
sys.path.insert(0,str(Path(__file__).parent))
import lib_land_tex as tex

root=Path(__file__).resolve().parents[2]
props=root/'assets'/'props'
props.mkdir(exist_ok=True,parents=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc=bpy.context.scene
sc.render.engine='CYCLES'
sc.cycles.samples=4
sc.cycles.max_bounces=2
sc.cycles.transparent_max_bounces=19
sc.cycles.use_denoising=True
sc.render.resolution_percentage=100
sc.render.resolution_x=1024
sc.render.resolution_y=576
sc.render.image_settings.file_format='PNG'
sc.render.image_settings.color_mode='RGB'
sc.view_settings.view_transform='AgX'
sc.view_settings.look='AgX - Medium High Contrast'
random.seed(167)
rand=random.uniform
chance=random.random
tau=pi*2
if '--reuse' not in sys.argv:
    tex.ground()
tex.atlas()

def mat(name,texture=None,mask=False,norm=False):
    m=bpy.data.materials.new('Valley_'+name)
    m.use_nodes=True
    nodes=m.node_tree.nodes
    def connect(src,so,dest,di):
        m.node_tree.links.new(src.outputs[so],dest.inputs[di])
    p=nodes.get('Principled BSDF')
    p.inputs['Roughness'].default_value=.89
    if not norm:
        attr=nodes.new('ShaderNodeVertexColor')
        attr.layer_name='Color'
        attr.location=(-950,370)
        connect(attr,'Color',p,'Base Color')
    def img(n,x,y):
        t=nodes.new('ShaderNodeTexImage')
        t.image=bpy.data.images.load(str(tex.OUT/('l_'+n+'.png')),check_existing=True)
        t.location=(x,y)
        return t
    if texture:
        al=img(texture,-950,40)
        if norm:
            connect(al,'Color',p,'Base Color')
            nm=img('ruts',-950,-310)
            nm.image.colorspace_settings.name='Non-Color'
            nn=nodes.new('ShaderNodeNormalMap')
            nn.location=(-465,-300)
            connect(nm,'Color',nn,'Color')
            connect(nn,'Normal',p,'Normal')
        else:
            mix=nodes.new('ShaderNodeMixRGB')
            mix.location=(-490,220)
            mix.blend_type='MULTIPLY'
            mix.inputs[0].default_value=1
            connect(attr,'Color',mix,1)
            connect(al,'Color',mix,2)
            connect(mix,0,p,'Base Color')
        if mask:
            connect(al,'Alpha',p,'Alpha')
    m.use_backface_culling=not mask
    return m

foliage=mat('Canopy','canopy',True)
trunk=mat('Bark','bark')
paint=mat('Earth')
road=mat('Roads','roads',norm=True)
field=mat('Meadow','hills')
def col(r,g,b):
    return min(r,1.),min(g,1.),min(b,1.)
def tint(c,q):
    return tuple(min(1,v*q) for v in c)
def direction(a):
    return V((cos(a),sin(a),0))
up=V((0,0,1))
class Mesh:
    def __init__(self):
        self.p=[]
        self.f=[]
        self.uv=[]
        self.c=[]
    def point(self,p,uv=(0,0),c=(1,1,1)):
        i=len(self.p)
        self.p.append(tuple(p))
        self.uv.append(uv)
        self.c.append((*c,1.))
        return i
    def card(self,p,a,w,h,i,c,lean=0,twist=0):
        edge=direction(a)*(w*.5)
        rise=up*(h*cos(lean))+direction(a+pi*.5)*(h*sin(lean))
        along=direction(a+twist)*(w*.5)
        u,v=(i%2)*.5,(i//2)*.5
        j=self.point(p-edge,(u+.001,v+.001),tint(c,.6))
        self.point(p+edge,(u+.499,v+.001),tint(c,.6))
        self.point(p+rise+along,(u+.499,v+.499),c)
        self.point(p+rise-along,(u+.001,v+.499),c)
        self.f.append((j,j+1,j+2,j+3))
    def limb(self,p,q,r,R,sides=7,c=(1.,1.,1.)):
        axis=(q-p).normalized()
        a=axis.orthogonal().normalized()
        b=axis.cross(a)
        n=len(self.p)
        for k in range(sides+1):
            t=tau*k/sides
            d=a*cos(t)+b*sin(t)
            u=k/sides
            self.point(p+d*r,(u,0),tint(c,.75))
            self.point(q+d*R,(u,(q-p).length*.65),c)
            j=n+k*2
            if k<sides:self.f.append((j,j+2,j+3,j+1))
        self.f.append(tuple(n+2*k+1 for k in range(sides)))
    def build(self,name,m,smooth=False):
        if not self.p:return
        me=bpy.data.meshes.new(name)
        me.from_pydata(self.p,[],self.f)
        me.materials.append(m)
        me.update()
        if smooth:me.polygons.foreach_set('use_smooth',np.ones(len(self.f),dtype=bool))
        if m!=paint:
            uv=me.uv_layers.new(name='UVMap')
            ids=np.empty(len(me.loops),dtype='i')
            me.loops.foreach_get('vertex_index',ids)
            uv.data.foreach_set('uv',np.asarray(self.uv,dtype='f')[ids].ravel())
        if m!=road:
            a=me.color_attributes.new(name='Color',domain='POINT',type='BYTE_COLOR')
            a.data.foreach_set('color',np.asarray(self.c,dtype='f').ravel())
        ob=bpy.data.objects.new(name,me)
        collection.objects.link(ob)
        return ob

def begin(name):
    global collection
    collection=bpy.data.collections.new(name)
    sc.collection.children.link(collection)
def export(name):
    path=props/(name+'.gltf')
    bpy.ops.object.select_all(action='DESELECT')
    bpy.context.view_layer.update()
    for obj in collection.objects:
        obj.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(path),use_selection=True,export_format='GLTF_SEPARATE',
        export_keep_originals=True,export_texture_dir='../textures',export_vertex_color='ACTIVE',
        export_animations=False,export_lights=False,export_cameras=False)
    data=json.loads(path.read_text(encoding='utf8'))
    for m in data['materials']:
        if m['name']=='Valley_Canopy':
            m.update(alphaMode='MASK',doubleSided=True,alphaCutoff=.35)
    path.write_text(json.dumps(data,indent=2),encoding='utf8')
    print('EXPORTED',name,[i['uri'] for i in data['images']],flush=True)
def orchard(name):
    begin(name)
    wood=Mesh()
    leaves=Mesh()
    fruits=Mesh()
    O=V((0,0,0))
    def sprig(p,angle,L,h,c):
        for j in range(4):
            a=angle+rand(-.8,.8)
            leaves.card(p, a-pi*.5+j*.24,L*rand(.66,1.08),L,2,
                tint(c,rand(.65,1.2)),h+rand(-.52,.62),rand(-.6,.6))
    if name=='apple':
        knot=V((.15,-.11,1.69))
        step=V((-.13,.06,.47))
        wood.limb(O-up*.12,step,.45,.28,10)
        wood.limb(step-up*.12,knot,.31,.25,10)
        for i in range(7):
            a=i*tau/7
            wood.limb(step,direction(a)*rand(.48,1.02)-up*.06,.17,.052,6)
        for i in range(10):
            a=i*2.39
            angle=direction(a)
            center=knot+angle*rand(.65,1.22)*(1-i*.069)+up*(.46+i*.24)
            wood.limb(knot-up*.27,center,.16,.11,8)
            for k in range(4):
                an=a+rand(-1.5,1.5)
                tip=center+direction(an)*rand(.42,1.02)+up*rand(.23,1.12)
                wood.limb(center-up*.09,tip,.086,.029,5)
                c=random.choice([(.65,.75,.22),(.47,.59,.19),(.73,.58,.12),(.85,.38,.07),(.44,.67,.22)])
                for j in range(3):
                    sprig(tip,an+j*1.6,rand(.92,1.52),rand(.07,1.25),c)
                if i<8:
                    fp=tip+direction(an)*.46-up*.1
                    wood.limb(tip,fp,.025,.016,4)
                    for j in range(2):
                        v=fp+direction(j*pi)*.085-up*.07
                        fc=random.choice([(.62,.061,.012),(.74,.159,.024),(.73,.026,.008)])
                        fruits.limb(v-up*.075,v,.033,.088,6,tint(fc,.65))
                        fruits.limb(v,v+up*.083,.088,.048,6,fc)
    elif name=='poplar':
        wood.limb(O-up*.15,up*10.4,.28,.05,9)
        for i in range(89):
            a=i*2.4
            z=1.54+.088*i
            tip=direction(a)*rand(.27,.75)*(1-(z/12)**2)+up*(z+.61)
            wood.limb(up*z,tip,.053,.025,5)
            c=random.choice([(1,.65,.085),(1,.42,.03),(.9,.53,.024),(.74,.72,.16)])
            sprig(tip,a,rand(1.09,1.86),.31,c)
    else:
        for i in range(25):
            a=i*2.4
            tip=direction(a)*rand(.13,.74)+up*rand(.17,.61)
            wood.limb(O,tip,.038,.015,4)
            c=random.choice([(.33,.51,.13),(.65,.43,.09),(.67,.54,.11),(.26,.51,.16)])
            sprig(tip,a,rand(.56,1.03),.65,c)
    wood.build(name+'_bark',trunk,True)
    leaves.build(name+'_foliage',foliage)
    fruits.build('fruit',paint,True)
    export(name)
    for ob in collection.objects:ob.hide_render=True

def relief(x,y):
    d=max(0.,max(abs(x),abs(y))-80)
    if d<=0:return 0.
    n=noise.noise_vector((x*.012,y*.012,.4))[0]
    fine=noise.noise_vector((x*.046,y*.046,.42))[0]
    return (d*(.145+.056*sin(x*.016-y*.018))+(n*max(6,d*.115)+fine*3.1)*min(1,d/25)
        +d*.055*sin(x*.048+y*.029)+2.4*sin(.08*d)*min(1,d/25))
def landscape():
    begin('landscape')
    plane=Mesh()
    for x,y in [(-80,-80),(80,-80),(80,80),(-80,80)]:
        plane.point((x,y,0),((x+80)/160,(y+80)/160))
    plane.f=[(0,1,2,3)]
    plane.build('Orchard_roads',road)
    hills=Mesh()
    n=72
    for ring in range(72):
        r=80+ring*2.5+.044*ring*ring
        for k in range(4*n):
            t=k%n*2/n-1
            x,y=[(t,-1),(1,t),(-t,1),(-1,-t)][k//n]
            x,y=x*r,y*r
            z=relief(x,y)
            q=min(1.,(r-80)/195)
            tone=noise.noise_vector((x*.021,y*.021,.6))[0]
            c=col(.75-.45*q+.23*tone,.78-.28*q+.1*tone,.56+.42*q-.1*tone)
            i=hills.point((x,y,z),(x*.055,y*.055),c)
            if ring:
                j=ring*4*n+(k+1)%(4*n)
                hills.f.append((i-4*n,i,j,j-4*n))
    hills.build('Bohemian_ridges',field,True)
    for sector in range(8):
        forest=Mesh()
        for i in range(895):
            a=(sector+chance())*pi*.25
            r=(83+chance()**1.25*307)/max(abs(cos(a)),abs(sin(a)))
            x,y=cos(a)*r,sin(a)*r
            z=relief(x,y)
            p=V((x,y,z-1.42))
            h=rand(7,17)*(1 if r>130 else .68)
            if sin(x*.08)+cos(y*.21)>.88 and chance()<.84: continue
            c=random.choice([(.4,.55,.43),(.52,.63,.54),(.71,.75,.6),(.98,.59,.18),(1,.41,.11)])
            width=h*rand(.52,.96)
            if chance()<.27:
                c=random.choice([(.73,.41,.13),(.81,.23,.041),(.58,.68,.21)])
                forest.card(p,a+pi*.5,width*1.12,h,2,c)
                continue
            forest.card(p,a+pi*.5,width,h,3,c)
            if r<157:
                forest.card(p,a,width,h,3,c)
        forest.build('Forest_%02d'%sector,foliage)
    for gx in range(-2,2):
        for gy in range(-2,2):
            verge=Mesh()
            gravel=Mesh()
            for i in range(1550):
                x=(gx+chance())*40
                y=(gy+chance())*40
                d=min(abs(x-24*min(2,max(-2,round(x/24)))),abs(y-26*min(2,max(-2,round(y/26)))),hypot(x,y)-9.5)
                if d>4+rand(-.75,.65):
                    h=rand(.2,.62)*(1 if d>4.65 else .56)
                    a=tau*chance()
                    p=V((x,y,-.022))
                    c=random.choice([(.77,.85,.58),(.61,.8,.44),(.92,.73,.41),(.68,.72,.5)])
                    for k in range(2):
                        verge.card(p,a+k*pi/2,h*2.42,h,0,c,rand(-.29,.29))
                    if chance()<.094 and d>4.49:
                        verge.card(p,a+.88,h*1.32,h*1.09,1,(1.,1.,1.))
                elif chance()<.36:
                    p=V((x,y,-.005))
                    r=rand(.036,.16)
                    c=random.choice([(.27,.2,.13),(.54,.44,.32),(.16,.12,.08),(.24,.205,.17)])
                    j=gravel.point(p+up*r*rand(.28,.7),c=c)
                    for k in range(4):
                        gravel.point(p+direction(k*pi*.5+x)*r*rand(.68,1.24),c=tint(c,.46))
                        gravel.f.append((j,j+1+k,j+1+(k+1)%4))
                if 2.8<d<5.7 and chance()<.24:
                    for leaf in range(3):
                        p=V((x+rand(-.52,.52),y+rand(-.52,.52),.011))
                        d1=direction(rand(0,tau))*rand(.05,.13)
                        d2=d1.cross(up)*.47
                        c=random.choice([(.57,.24,.046),(.87,.41,.018),(.53,.095,.017),(.62,.47,.12)])
                        j=gravel.point(p+d1+up*.024,c=c)
                        gravel.point(p-d2,c=tint(c,.61))
                        gravel.point(p-d1,c=tint(c,.8))
                        gravel.point(p+d2,c=c)
                        gravel.f.append((j,j+1,j+2,j+3))
            verge.build('Flowers_%d_%d'%(gx+2,gy+2),foliage)
            gravel.build('Gravel_%d_%d'%(gx+2,gy+2),paint)
    export('landscape')
def preview():
    sc.world=bpy.data.worlds.new('Daylight')
    sc.world.use_nodes=True
    bg=sc.world.node_tree.nodes.get('Background')
    bg.inputs['Color'].default_value=(.51,.72,1.,1.)
    bg.inputs['Strength'].default_value=.68
    ld=bpy.data.lights.new('Sun','SUN')
    ld.energy=4
    ld.color=(1.,.8,.55)
    ld.angle=.08
    sun=bpy.data.objects.new('Sun',ld)
    sc.collection.objects.link(sun)
    sun.rotation_euler=(.85,.47,.35)
    cam=bpy.data.cameras.new('Valley_cam')
    cam.clip_end=800
    cam.lens=30
    ob=bpy.data.objects.new('Valley_cam',cam)
    sc.collection.objects.link(ob)
    sc.camera=ob
    ob.location=(.8,-47,3.8)
    ob.rotation_euler=(V((-.6,-28,2.1))-ob.location).to_track_quat('-Z','Y').to_euler()
    for name,x,y in [('apple',-6,-37),('bush',5,-38),('poplar',6,-31),('apple',9,-28),('bush',-6,-40),('poplar',-8,-21)]:
        for src in list(bpy.data.collections[name].objects):
            obj=src.copy()
            obj.hide_render=False
            sc.collection.objects.link(obj)
            obj.location=(x,y,0)
    sc.render.filepath=str(root/'renders'/'landscape.png')
    bpy.ops.render.render(write_still=True)

for name in ['apple','poplar','bush']:orchard(name)
landscape()
bpy.context.preferences.filepaths.save_version=0
bpy.context.preferences.filepaths.file_preview_type='NONE'
bpy.ops.wm.save_as_mainfile(filepath=str(root/'blender'/'landscape.blend'),compress=True,relative_remap=True)
if '--no-render' not in sys.argv:preview()
print('LANDSCAPE DONE')

