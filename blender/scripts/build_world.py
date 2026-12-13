"""Run via Blender in background. Repeat with -- --assemble after the libraries are built."""
import bpy, json, math, sys, random
from pathlib import Path
base=Path(__file__).resolve().parents[2]
levels=base/'assets/levels'
r=random.Random(938)
bpy.ops.wm.read_factory_settings(use_empty=True)
items=[]
markers=[]
sizes={'mill':(10,10,165),'cottage':(10,8,105),'manor':(10,8,140),'barn':(10,8,85),
       'wall':(5,.55,45),'fence':(5,.42,14),'hay':(1.7,1.7,18),'barrel':(1,1,10),'crate':(1.3,1.3,12),
       'apple':(1,1,25),'poplar':(.7,.7,24),'bush':(1.6,1.6,5),'landscape':(0,0,0)}
def path(k):
    return 'res://assets/'+('props' if k in ['apple','bush','poplar','landscape'] else 'architecture')+'/'+k+'.gltf'
def put(k,x,z,yaw=0,s=1):
    w,d,h=sizes[k]
    items.append(dict(asset=k,path=path(k),pos=[round(x,3),0,round(z,3)],yaw=round(yaw,3),scale=round(s,3),size=[w*s,d*s],hp=h))
def tree(x,z,kind=None):put(kind or r.choice(['apple','poplar']),x,z,r.uniform(-3,3),r.uniform(.82,1.24))
put('landscape',0,0)
put('mill',-8,-7,0,1.15)
for i,x in enumerate(range(-60,61,24)):
    for j,z in enumerate(range(-39,40,26)):
        a=1 if (i+j)%2 else -1
        b=r.choice([-1,1])
        if (x,z)==(-12,-13):
            tree(-17,-18,'poplar')
            tree(-14,-18,'poplar')
            put('barrel',-14,-9)
            continue
        if (x,z) in [(12,13),(-36,13),(36,-13),(-60,-39),(60,39)]:
            for u in (-4,3):
                for v in (-4,4):tree(x+u+r.random(),z+v,'apple')
            put('hay',x,z)
        else:
            k=r.choice(['cottage','barn','manor','cottage'])
            if x==-12 and z==39:k='cottage'
            if x==12 and z==39:k='manor'
            put(k,x+r.uniform(-.75,.75),z+b*r.uniform(0,1.4),r.choice([0,math.pi,math.pi/2,-math.pi/2])+r.uniform(-.075,.075),r.uniform(.9,1.06))
            tree(x+a*6.6,z-b*5.7)
            put(r.choice(['crate','barrel','hay']),x-a*5.7,z+b*4.9,r.random())
            put('barrel',x-a*4,z+b*5.9)
        k=r.choice(['wall','fence','fence'])
        for u in [-2.5,2.5]:put(k,x+u,z-b*7.7)
        if i%2:put('fence',x-6.75,z,math.pi/2)
        tree(x+a*6.9,z+b*6.75,'bush')
        tree(x+a*5,z+b*7,'bush')
for a in [-1,1]:
    for c in range(-60,61,24):
        tree(c,62*a)
        put(r.choice(['barn','cottage','manor']),c,69*a,math.pi if a>0 else 0)
    for c in range(-72,73,6):
        tree(c+r.random(),a*r.uniform(75,84))
        tree(a*r.uniform(74,81),c+r.random())
    for x,z in [(0,28),(24,17),(-48,9),(48,41),(-24,37)]:
        put('wall',a*(x+1.5),a*z)
        put('crate',a*(x-1.6),a*(z-.6),.2)
    for x,z in [(24,5),(-48,33),(48,21),(-24,14)]:
        put('hay',a*(x+1),a*z)
        put('barrel',a*(x+2.6),a*z)
        put('fence',a*x,a*(z+1.4))
for x,z in [(5,-6),(8,-6),(-6,6),(-9,6)]:
    put('crate',x,z,.17)
    put('barrel',x+.6,z+1.4)
for t in range(2):
    for i,x in enumerate([0,-24,24,-48,48]):
        markers.append(dict(kind='spawn',pos=[x,0,(1-2*t)*(54-abs(x)/12)],yaw=math.pi*(1-t)))
layout={'instances':items,'markers':markers,'map':{'rect':[-72,-72,144,144]},'lighting':{'sun':[-32,-48,0],'energy':2.2,'fog':.0027}}
(levels/'valley_layout.json').write_text(json.dumps(layout,indent=1))
if '--assemble' in sys.argv:
    libs={}
    for k in sizes:
        bpy.ops.object.select_all(action='DESELECT')
        bpy.ops.import_scene.gltf(filepath=str(base/path(k)[6:]))
        col=bpy.data.collections.new(k)
        for obj in list(bpy.context.selected_objects):
            for old in list(obj.users_collection):old.objects.unlink(obj)
            col.objects.link(obj)
        libs[k]=col
    for it in items:
        k=it['asset']
        o=bpy.data.objects.new('INT_'+k,None)
        bpy.context.scene.collection.objects.link(o)
        o.instance_type='COLLECTION'
        o.instance_collection=libs[k]
        o.location=(it['pos'][0],-it['pos'][2],0)
        o.rotation_euler.z=it['yaw']
        o.scale=[it['scale']]*3
    for i,it in enumerate(markers):
        bpy.ops.object.empty_add(type='SINGLE_ARROW',location=(it['pos'][0],-it['pos'][2],0))
        bpy.context.object.name='MARK_spawn_%02d'%i
        bpy.context.object.rotation_euler=(math.pi/2,0,it['yaw'])
    bpy.ops.object.light_add(type='SUN',location=(12,-30,42),rotation=(.8,-.4,0))
    bpy.context.object.data.energy=3
    bpy.ops.object.camera_add(location=(0,0,220))
    cam=bpy.context.object
    cam.data.type='ORTHO'
    cam.data.ortho_scale=160
    cam.data.clip_end=800
    sc=bpy.context.scene
    sc.camera=cam
    sc.render.engine='BLENDER_WORKBENCH'
    sc.display.shading.color_type='TEXTURE'
    sc.display.shading.show_shadows=True
    sc.render.resolution_x=sc.render.resolution_y=1000
    sc.render.resolution_percentage=100
    sc.render.filepath=str(base/'renders/plan.png')
    bpy.ops.wm.save_as_mainfile(filepath=str(base/'blender/valley.blend'))
    bpy.ops.render.render(write_still=True)
print('LAYOUT',len(items))

