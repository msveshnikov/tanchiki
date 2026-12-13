"""Generate all architecture, exports and preview for Amber Valley."""
import bpy, sys, os, random, math
from math import sin, cos, pi, tau, atan2, ceil, sqrt
from mathutils import Vector as V, Matrix
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'blender/scripts'))
from lib_village_tex import generate
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version=0
scene=bpy.context.scene
random.seed(4096)
r=random.uniform
texdir=ROOT/'assets/textures'
mat=bpy.data.materials.new('VA_Orchard')
mat.use_nodes=True
nodes=mat.node_tree.nodes
link=mat.node_tree.links.new
shader=nodes.get('Principled BSDF')
shader.inputs['Roughness'].default_value=.82
if '--existing-textures' in sys.argv:
    albedo=bpy.data.images.load(str(texdir/'v_valley.png'))
    normal=bpy.data.images.load(str(texdir/'v_relief.png'))
    normal.colorspace_settings.name='Non-Color'
else:
    albedo,normal=generate(texdir)
for i,img in enumerate([albedo,normal]):
    node=nodes.new("ShaderNodeTexImage")
    node.image=img
    node.location=(-680,340-340*i)
    if i==0:
        link(node.outputs[0],shader.inputs['Base Color'])
    else:
        bump=nodes.new('ShaderNodeNormalMap')
        bump.location=(-300,-90)
        bump.inputs['Strength'].default_value=.78
        link(node.outputs[0],bump.inputs['Color'])
        link(bump.outputs[0],shader.inputs['Normal'])

X,Y,Z=V((1,0,0)),V((0,1,0)),V((0,0,1))
I=Matrix.Identity(3)
def rot(a): return Matrix.Rotation(a,3,'Z')
def frame(origin=(0,0,0),a=0):
    global O,R
    O=V(origin)
    R=rot(a)
def start(name):
    global coll,asset,parts
    frame()
    asset=name
    coll=bpy.data.collections.new(name)
    scene.collection.children.link(coll)
    parts=[]
def begin():
    global vertices,polys,texcoords
    vertices=[]; polys=[]; texcoords=[]
def finish(name,pivot=(0,0,0)):
    mesh=bpy.data.meshes.new(asset+'_'+name)
    off=V(pivot)
    mesh.from_pydata([p-off for p in vertices],[],polys)
    mesh.update()
    uv=mesh.uv_layers.new(name='UVMap')
    uv.data.foreach_set("uv",texcoords)
    mesh.materials.append(mat)
    ob=bpy.data.objects.new('ANIM_Sails' if name=='Sails' else 'INT_'+asset+'_'+name,mesh)
    ob.location=off
    coll.objects.link(ob)
    parts.append(ob)

def face(t,ps,w=1,h=1,swap=False,fit=False):
    # All UV islands padded in one atlas to minimize material switches.
    i=len(vertices)
    vertices.extend(O+R@V(p) for p in ps)
    polys.append(tuple(range(i,i+len(ps))))
    if swap: w,h=h,w
    a,b={2:(4.4,3.8),3:(5.5,4.8),4:(.5,2.4),5:(.48,2.8),6:(1.1,1.8),7:(3.3,3.7),10:(1.1,1.2)}.get(t,(2.5,2.5))
    u,v=(1.,1.) if fit or t in (0,1,9) else (min(1,w/a),min(1,h/b))
    j=r(0,1-u); k=r(0,1-v)
    for x,y in ([(0,0),(1,0),(.5,1)] if len(ps)==3 else [(0,0),(1,0),(1,1),(0,1)]):
        if swap:x,y=y,x
        texcoords.extend(((t%4+.008+.984*(j+u*x))*.25,(t//4+.008+.984*(k+v*y))*.25))
def box(c,s,t,M=I,fit=False):
    c=V(c)
    axes=[(M@u)*d*.5 for u,d in zip((X,Y,Z),s)]
    for i in range(3):
        j,k=[(1,2),(2,0),(0,1)][i]
        for sign in (-1,1):
            p=c+axes[i]*sign
            b,d=axes[j]*sign,axes[k]
            if i==1:
                b,d=-d*sign,b*sign
                j1,k1=k,j
            else:
                j1,k1=j,k
            face(t,[p-b-d,p+b-d,p+b+d,p-b+d],s[j1],s[k1],t in (4,5,6,7,10) and s[j1]>s[k1] and t!=7,fit)
def beam(a,b,w,t,depth=None):
    a=V(a); b=V(b)
    v=b-a
    box((a+b)*.5,(w,depth or w,v.length),t,v.to_track_quat('Z','Y').to_matrix())
def tube(c,rad,h,t,n=12,top=None,M=I,cap=True,a=0):
    if top==None: top=rad
    c=V(c)
    p=c-(M@Z)*h*.5; q=c+(M@Z)*h*.5
    ds=[M@V((cos(a+tau*i/n),sin(a+tau*i/n),0)) for i in range(n)]
    for i,b in enumerate(ds):
        d=ds[(i+1)%n]
        face(t,[p+b*rad,p+d*rad,q+d*top,q+b*top],tau*rad/n,h)
        if cap:
            face(t,[p,p+d*rad,p+b*rad],rad,rad)
            face(t,[q,q+b*top,q+d*top],top,top)
def pole(a,b,w,t,n=8):
    a,b=V(a),V(b); v=b-a
    tube((a+b)*.5,w,v.length,t,n,M=v.to_track_quat('Z','Y').to_matrix())

def flower(x,y,z):
    for i in range(15):
        a,b,d=x+r(-.55,.55),y+r(-.12,.12),z+r(0,.22)
        tilt=rot(r(0,4))@Matrix.Rotation(r(-.85,.85),3,'X')
        tube((a,b,d),.081,.19,12,5,.164,tilt)
        tube((a,b-.06,d+.09),.059,.087,13,5,.036,tilt)
def window(x,z,shutters=True,pot=False,trim=14):
    # Shadowed glazing, timber sash, inset shutters, garden box.
    box((x,-.045,z),(1.36,.1,1.70),trim)
    box((x,-.105,z),(1.14,.09,1.51),5)
    box((x,-.159,z),(1.0,.03,1.38),9)
    box((x,-.178,z),(.054,.045,1.45),4)
    for h in [-.24,.24]:
        box((x,-.178,z+h),(1.06,.042,.046),4)
    for h in [-.86,.86]:
        box((x,-.136,z+h),(1.53,.29,.12),trim)
    if shutters:
        for i in [-1,1]:
            a=x+i*.918
            box((a,-.141,z),(.55,.114,1.54),6,fit=True)
            for h in [-.5,.5]:
                box((a,-.22,z+h),(.56,.05,.077),5)
            beam((a+.18,-.21,z-.47),(a-.18,-.21,z+.47),.062,6)
    if pot:
        box((x,-.29,z-.69),(1.28,.33,.23),4)
        flower(x,-.34,z-.53)
def door(x,barn):
    w,h=(4.6,3.95) if barn else (1.64,2.47)
    box((x,-.105,h/2),(w+.4,.24,h+.12),5 if barn else 14)
    box((x,-.235,h/2),(w+.08,.08,h+.03),8)
    for i in [-1,1]:
        a=x+i*w*.25
        box((a,-.29,h/2),(w*.5-.028,.07,h),7)
        for z in [.29,h-.34]:
            box((a,-.35,z),(w*.50,.12,.17),5)
        beam((a+.212*w*i,-.37,.35),(a-.212*w*i,-.37,h-.4),.15 if barn else .095,5)
        box((x+.116*i,-.418,1.16),(.092,.095,.34),8)
    if not barn:
        # Iron and glass porch lamp
        box((1.36,-.23,2.13),(.092,.48,.092),8)
        tube((1.36,-.41,1.92),.137,.35,11,6,.189)
        tube((1.36,-.41,2.12),.23,.14,8,6,.057)
        tube((1.36,-.41,1.73),.15,.095,8,6)
        for j in range(6):
            a=tau*j/6
            beam((1.36+.14*cos(a),-.41+.14*sin(a),1.75),(1.36+.19*cos(a),-.41+.19*sin(a),2.08),.025,8)
        for i in range(2):
            box((x,-.6+i*.16,.07+.15*i),(2.28-i*.25,1.1-.3*i,.16),2)
        box((x,-.66,2.85),(2.62,1.4,.15),3,Matrix.Rotation(.26,3,'X'))
        for i in [-1,1]:
            beam((x+i,-.13,1.89),(x+i,-1.03,2.69),.109,5)
def balcony(z):
    box((0,-.8,z),(4.1,1.56,.18),14)
    for i in [-1,1]:
        beam((i*1.5,-.05,z-1.04),(i*1.5,-1.42,z-.13),.154,5)
        box((i*1.96,-.85,z+.95),(.09,1.48,.085),5)
        for a in range(6):
            box((i*1.96,-.19-.26*a,z+.48),(.055,.055,.92),8)
    for i in range(-9,10):
        box((i*.217,-1.55,z+.48),(.041,.06,.94),8)
    box((0,-1.55,z+.96),(4.05,.118,.10),5)
def house(name):
    start(name)
    barn=name=='barn'
    manor=name=='manor'
    h=6.9 if manor else (4.57 if barn else 3.64)
    g=3.10 if manor else 2.90
    style=7 if barn else (1 if manor else 0)
    begin()
    box((0,0,.39),(10.12,8.12,.85),2)
    box((0,0,.82),(10.16,8.16,.11),5 if barn else 14)
    finish('Foot', (0,0,.42))
    for side,(center,a,width) in enumerate([((0,-4,0),0,10),((0,4,0),pi,10),((-5,0,0),-pi/2,8),((5,0,0),pi/2,8)]):
        frame(center,a)
        begin()
        if barn:
            for j in range(3):
                box(((j-1)*width/3,.12,(h+.84)/2),(width/3,.24,h-.84),style)
        else:
            box((0,.12,(h+.84)/2),(width,.24,h-.84),style)
        box((0,-.05,h-.232),(width+.21,.28,.25),5 if not manor else 14)
        for sign in [-1,1]:
            x=sign*(width/2-.107)
            box((x,-.048,(h-.105)/2),(.235,.213,h-.105),5 if not manor else 14)
            if manor:
                for j in range(10):
                    box((x,-.153,.98+.56*j),(.46 if j%2 else .32,.13,.31),14)
        if not side: door(0,barn)
        if barn:
            for i in [-1,1]:
                x=(2.65 if not side else .16)*i
                box((x,-.09,2.38),(.23,.24,4.3),5)
                beam((x,-.112,1.04),(i*(width/2-.16),-.112,h-.26),.17,5)
                if side:
                    beam((x,-.11,h-.25),(i*(width/2-.16),-.11,1.),.14,5)
        else:
            for i in [-1,1]:
                x=(3.13 if width==10 else 1.96)*i
                window(x,1.91,True,side==0 or (side==2 and i==1),14 if manor else 5)
                if manor:window(x,5.08,True,side==3)
            if manor:
                box((0,-.079,3.42),(width+.26,.25,.20),14)
                if width==10:window(0,5.08,False)
                if not side:balcony(3.54)
            if side==1: window(0,1.91,False,True)
        if width==8:
            face(7 if not manor else 1,[(-4,0,h-.05),(4,0,h-.05),(0,0,h+g)],8,g,fit=True)
            for sign in [-1,1]:
                beam((sign*4.25,-.18,h-.22),(0,-.18,h+g),.21,5)
            if manor:
                window(0,h+1.11,False)
            else:
                box((0,-.1,h+.94),(1.49,.18,1.38),5)
                box((0,-.21,h+.94),(1.21,.08,1.14),9)
                box((0,-.259,h+.94),(.092,.07,1.16),4)
        finish('Wall'+str(side), V(center)+Z*h/2)
    frame()
    for i in [-1,1]:
        begin()
        angle=-i*atan2(g,4)
        M=Matrix.Rotation(angle,3,'X')
        d=sqrt(4.54**2+(4.54*g/4)**2)
        z=h+g
        # roof tiles laid from ridge toward fascia
        for j in range(2):
            x=(j-.5)*5.51
            p=V((x,0,z))+M@V((0,i*d*.5,0))
            box(p,(5.51,d,.19),5,M)
            A=M@rot(pi if i==1 else 0)
            face(3,[p+A@V((a*2.755,b*d*.5,.10)) for a,b in [(-1,-1),(1,-1),(1,1),(-1,1)]],5.51,d,fit=True)
        for x in [-5.47,5.47]:
            beam((x,0,z),(x,i*4.56,h-.56*g/4),.22,5)
        for j in range(17):
            x=-5.15+j*.64
            beam((x,i*3.94,h-.1),(x,i*4.58,h-.6),.136,5)
        pole((-5.52,i*4.56,h-.51),(5.52,i*4.56,h-.51),.093,8)
        if i==1:
            for j in range(20):
                x=-5.5+j*.55
                pole((x,0,z+.065),(x+.54,0,z+.065),.17,3)
        if not barn and (manor or i<0):
            x=-i*3.04; y=i
            box((x,y,z-.13),(.76,.82,3.65),1)
            for v,w,t in [(1.37,.87,2),(1.64,.98,3),(1.77,.66,8)]:
                box((x,y,z+v),(w,w,.16),t)
        # Clad roof dormer and a projecting timber sill.
        if manor or (i<0 and not barn):
            x=i*1.72; y=i*3.12
            center=V((x,y,h+1.36))
            frame(center,0 if i<0 else pi)
            box((0,.93,-.175),(1.64,1.86,1.64),7)
            face(7,[(-.82,0,.64),(.82,0,.64),(0,0,1.2)],1.64,.56)
            box((0,-.045,0),(1.22,.16,1.16),5)
            box((0,-.137,0),(.988,.06,.862),9)
            box((0,-.185,0),(.064,.061,.9),14)
            box((0,-.179,0),(.982,.07,.06),14)
            box((0,-.127,-.51),(1.40,.27,.12),4)
            for k in (-1,1):
                box((k*.489,1.,.876),(1.26,2.58,.13),3,Matrix.Rotation(k*.585,3,'Y'))
                beam((k*1.04,-.31,.545),(0,-.31,1.24),.135,5)
            frame()
        finish('Roof'+str(i+1),(0,i*2.27,h+g*.5))
    export()

def mill():
    start('mill')
    begin()
    tube((0,0,1.52),5.0,3.04,2,16,4.35,a=pi/16)
    tube((0,0,3.05),4.54,.21,14,16,a=pi/16)
    box((0,-4.76,1.05),(1.85,.49,2.1),5)
    box((0,-5.015,1.06),(1.56,.078,2.14),6)
    for i in range(13):
        a=pi*i/12
        box((1.02*cos(a),-4.77,2.1+1.02*sin(a)),(.25,.55,.44),2,Matrix.Rotation(pi/2-a,3,'Y'))
    for i in (-1,1):
        for j in range(5):
            box((i*1.03,-4.87, .21+j*.42),(.41,.44,.407),2)
        box((i*.43,-5.12,1.09),(.81,.125,.11),8)
    for j in range(24):
        a=tau*j/24
        x=4.27*cos(a); y=4.27*sin(a)
        box((x,y,3.73),(.15,.16,1.12),4,rot(a))
    for z in [3.59,4.18]:
        for i in range(24):
            a=tau*i/24
            b=tau*(i+1)/24
            beam((4.27*cos(a),4.27*sin(a),z),(4.27*cos(b),4.27*sin(b),z),.118,4)
    finish('Foot',(0,0,1.6))
    begin()
    tube((0,0,4.3),2.71,2.42,1,12,2.35,a=pi/12)
    for j in range(12):
        a=tau*j/12+pi/12
        beam((2.72*cos(a),2.72*sin(a),3.12),(2.43*cos(a),2.43*sin(a),5.76),.2,5)
        beam((2.68*cos(a),2.68*sin(a),3.73),(3.33*cos(a),3.33*sin(a),5.52),.15,5)
    tube((0,0,5.45),3.42,.27,5,12,a=pi/12)
    finish('Collar',(0,0,4.6))
    begin()
    for j in range(3):
        tube((0,0,6.84+2.55*j),3.32-j*.31,2.55,7,12,3.01-j*.31,cap=False,a=pi/12)
        tube((0,0,5.61+2.55*j),3.41-j*.31,.143,5,12,a=pi/12)
    for j in range(12):
        a=tau*j/12+pi/12
        beam((3.37*cos(a),3.37*sin(a),5.43),(2.40*cos(a),2.40*sin(a),13.3),.172,5)
    for j in range(4):
        a=pi*j/2
        frame((0,0,0),a)
        box((0,-3.04,7.29),(1.05,.286,1.43),5)
        box((0,-3.212,7.29),(.74,.085,1.18),9)
        box((0,-3.30,7.29),(.077,.085,1.18),4)
        box((0,-3.29,7.29),(.74,.097,.083),4)
    frame()
    finish('Tower',(0,0,9.5))
    begin()
    tube((0,0,13.2),2.85,.29,5,12,a=pi/12)
    # Segmented cone gives concentric rows of tiles.
    for j in range(8):
        tube((0,0,13.50+j*.325),2.96-.34*j,.328,3,16,2.57-.34*j,cap=False)
    tube((0,0,16.09),.31,1.,8,12,.04)
    tube((0,0,16.68),.139,.29,4,8)
    pole((0,-1.62,12.31),(0,-5.22,12.31),.48,5,12)
    finish('Cap',(0,0,14.4))
    begin()
    pivot=V((0,-5.08,12.31))
    for j in range(4):
        M=Matrix.Rotation(pi/4+pi*j/2,3,'Y')
        def plank(x,y,z,w,d,h,t):
            box(pivot+M@V((x,y,z)),(w,d,h),t,M)
        plank(.0,0,4.75,.28,.31,9.59,5)
        plank(-1.36,-.09,5.84,.104,.11,7.28,5)
        plank(.55,-.09,5.84,.092,.1,7.28,5)
        plank(-.693,.033,6.06,1.21,.051,6.58,11)
        for k in range(15):
            plank(-.412,-.178,2.26+k*.51,2.26,.092,.071,4)
        for h in [1.01,1.42,1.83]:
            plank(0,0,h,.345,.36,.117,8)
    pole(pivot+Y*.42,pivot-Y*.51,.69,8,12)
    pole(pivot-Y*.46,pivot-Y*.64,.42,4,12)
    finish('Sails',pivot)
    export()

def props():
    start('wall')
    begin()
    box((0,0,.62),(4.97,.47,1.27),2)
    for i in range(12):
        x=-2.285+i*.415
        box((x,0,1.34+r(-.026,.028)),(.40,.534,r(.18,.235)),2,rot(r(-.045,.045)))
    for i in [-1,1]:
        box((2.225*i,0,.77),(.51,.55,1.56),2)
        box((2.225*i,0,1.58),(.53,.58,.14),14)
    finish('Masonry',(0,0,.79))
    export()
    start('fence')
    begin()
    for i in [-1,0,1]:
        tube((2.35*i,0,.61),.153,1.31+r(0,.117),5,7,.114)
        for z in [.38,.96]:
            box((2.35*i,-.153,z),(.105,.156,.105),8)
    for i in [-1,1]:
        for z in [.38,.96]:
            pole((0,-.102,z),(i*2.445,-.138,z+r(-.053,.053)),.089,4,7)
    finish('Rails',(0,0,.62))
    export()
    start('barrel')
    begin()
    for i in range(4):
        tube((0,0,.16+.32*i),.465+.09*sin(i*pi/4),.32,7,14,.465+.09*sin((i+1)*pi/4),I,False)
    for z in [.081,.39,.87,1.21]:
        tube((0,0,z),.487+.082*sin(z*pi/1.28),.082,8,14,cap=False)
    tube((0,0,1.218),.459,.065,7,14)
    tube((.195,.111,1.271),.056,.058,5,8)
    finish('Cask',(0,0,.64))
    export()
    start('crate')
    begin()
    box((0,0,.63),(1.21,1.21,1.24),7)
    for i in range(4):
        frame((0,0,0),i*pi/2)
        for z in [.09,1.16]:
            box((0,-.627,z),(1.30,.123,.16),4)
        box((.551,-.634,.61),(.148,.14,1.21),4)
        beam((-.48,-.64,.18),(.48,-.64,1.074),.136,4)
        for z in [.09,1.16]:
            for a in [-.537,.537]:box((a,-.699,z),(.053,.038,.053),8)
    finish('Wood',(0,0,.62))
    export()
    start('hay')
    begin()
    # Broad soft bevels and binding cords.
    for i in range(3):
        box((0,0,.15+.30*i),(1.76+r(-.037,.04),1.064+r(-.021,.021),.303),10)
    for x in [-.524,.524]:
        box((x,0,.45),(.047,1.109,.913),5)
    for i in range(38):
        x=r(-.83,.83); y=r(-.503,.503)
        beam((x,y,.876),(x+r(-.084,.084),y+r(-.086,.086),.95),.024,10)
    finish('Bale',(0,0,.45))
    export()

arrangement={'cottage':(-7.3,-4,0),'manor':(5,1,0),'barn':(17,4,0),'mill':(-11,10,0),'fence':(-6,-11,0),'wall':(1,-8,0),'barrel':(-1,-10,0),'crate':(3,-11,0),'hay':(5,-11,0)}
def export():
    for ob in scene.objects:ob.select_set(False)
    for ob in parts:ob.select_set(True)
    bpy.context.view_layer.objects.active=parts[0]
    bpy.ops.export_scene.gltf(filepath=str(ROOT/'assets/architecture'/(asset+'.gltf')),export_format='GLTF_SEPARATE',export_texture_dir='../textures',export_keep_originals=True,use_selection=True,export_yup=True,export_animations=False,export_cameras=False,export_lights=False,export_tangents=True)
    for ob in parts:
        ob.location+=V(arrangement[asset])
    print("SAVED",asset,len(parts),sum(len(ob.data.polygons) for ob in parts),flush=True)

for name in ['cottage','manor','barn']:
    house(name)
mill()
props()
# Staging for the source library and previews.
world=bpy.data.worlds.new("Golden hour")
scene.world=world
world.use_nodes=True
world.node_tree.nodes['Background'].inputs[0].default_value=(.51,.64,.84,1)
world.node_tree.nodes['Background'].inputs[1].default_value=.68
bpy.ops.object.light_add(type='SUN',location=(0,0,50))
sun=bpy.context.object
sun.rotation_euler=(.81,-.56,-.39)
sun.data.energy=4
sun.data.angle=.13
sun.data.color=(1,.837,.65)
bpy.ops.object.camera_add(location=(26,-52,23))
cam=bpy.context.object
scene.camera=cam
def aim(p,t,lens):
    cam.location=p
    cam.rotation_euler=(V(t)-V(p)).to_track_quat('-Z','Y').to_euler()
    cam.data.lens=lens
aim((23,-54,23),(1,1,8.48),39)
scene.render.engine='CYCLES'
scene.cycles.samples=3
scene.cycles.max_bounces=2
scene.cycles.use_denoising=True
scene.render.resolution_percentage=100
scene.render.resolution_x=1280
scene.render.resolution_y=768
scene.view_settings.view_transform='AgX'
scene.view_settings.look='AgX - Medium High Contrast'
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/'blender/village.blend'),compress=True)
if '--no-render' not in sys.argv:
    bpy.ops.mesh.primitive_plane_add(size=200,location=(0,0,-.016))
    ground=bpy.data.materials.new('StudioFloor')
    ground.diffuse_color=(.264,.216,.149,1)
    bpy.context.object.data.materials.append(ground)
    for name in ('village','village_detail'):
        if name=='village_detail':
            aim((3,-21,4.6),(-6.48,-7.2,3.03),35)
        scene.render.filepath=str(ROOT/'renders'/(name+'.png'))
        bpy.ops.render.render(write_still=True)
print('VILLAGE DONE',flush=True)

