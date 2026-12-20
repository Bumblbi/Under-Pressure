"""Blender background authoring. Helpers take Godot coordinates in metres."""
import bpy, math, random
from mathutils import Vector, Matrix
from pathlib import Path
from math import sin, cos, pi, tau
root = Path(__file__).resolve().parents[1]
out = root / 'models'
out.mkdir(exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version = 0
scene = bpy.context.scene
scene.unit_settings.system = 'METRIC'
random.seed(7)
materials = []
for name, color in zip("Graphite Verdigris Brass Enamel Oxide Steel Signal Glass Lamp Rubber".split(),
                      "203441 147e81 eca533 e4d7b4 c44e30 80989b 73ffd8 235366 fff3ca 101f26".split()):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    p = mat.node_tree.nodes.get("Principled BSDF")
    rgb = tuple((v/255)**2.2 for v in bytes.fromhex(color)) + (1,)
    mat.diffuse_color = rgb
    p.inputs['Base Color'].default_value = rgb
    p.inputs['Metallic'].default_value = .58 if name in ('Steel','Graphite') else .14
    p.inputs['Roughness'].default_value = .49
    if name in ('Lamp','Signal'):
        p.inputs['Emission Color'].default_value = rgb
        p.inputs['Emission Strength'].default_value = 1.6
    materials.append(mat)
verts, faces, colors, library = [], [], [], []

def piece(points, polys, material):
    k = len(verts)
    verts.extend((x,-z,y) for x,y,z in points)
    for poly in polys:
        faces.append(tuple(k+i for i in poly))
        colors.append(material)

def box(x,y,z,w,h,d,m,a=0,axis='Z'):
    rot = Matrix.Rotation(a,3,axis)
    pts = [Vector((x,y,z))+rot@Vector((i*w/2,j*h/2,k*d/2))
           for k in (-1,1) for i,j in [(-1,-1),(1,-1),(1,1),(-1,1)]]
    piece(pts, [(3,2,1,0),(4,5,6,7)]+[(i,(i+1)%4,(i+1)%4+4,i+4) for i in range(4)],m)

def cyl(x,y,z,r,d,m,axis='Y',n=16):
    rot = Matrix.Rotation({'X':pi/2,'Y':-pi/2,'Z':0}[axis],3,'X' if axis=='Y' else 'Y')
    pts = [Vector((x,y,z))+rot@Vector((r*cos(tau*i/n),r*sin(tau*i/n),k*d/2))
           for k in (-1,1) for i in range(n)]
    piece(pts,[list(reversed(range(n))),list(range(n,n*2))]+
          [(i,(i+1)%n,n+(i+1)%n,n+i) for i in range(n)],m)

def ring(x,y,z,r,t,m,n=24,count=None):
    for i in range(count or n):
        a=tau*(i+.5)/n
        box(x+r*cos(a),y+r*sin(a),z,t,2*r*math.tan(pi/n)+.001,t,m,a)

def wear(x,y,z,w,h,count=13):
    for i in range(count):
        box(x+random.uniform(-.42,.42)*w,y+random.uniform(-.44,.44)*h,z,
            w*random.uniform(.008,.045),.006,.003,5 if i%2 else 0,random.uniform(-.35,.35))

def save(name,bevel=.009):
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata(verts,[],faces)
    mesh.update()
    used=sorted(set(colors))
    for m in used: mesh.materials.append(materials[m])
    for f,m in zip(mesh.polygons,colors): f.material_index=used.index(m)
    obj=bpy.data.objects.new(name,mesh)
    scene.collection.objects.link(obj)
    bpy.context.view_layer.objects.active=obj
    obj.select_set(True)
    mod=obj.modifiers.new("Rolled edges",'BEVEL')
    mod.width=bevel
    mod.segments=1
    mod.material=-1
    bpy.ops.export_scene.gltf(filepath=str(out/(name+'.glb')),use_selection=True,
        export_format='GLB',export_apply=True,export_animations=False,export_yup=True)
    obj.select_set(False)
    library.append(obj)
    verts.clear(); faces.clear(); colors.clear()

def pipe(length,r,axis='X'):
    cyl(0,0,0,r,length,1,axis)
    for side in (-1,1):
        for delta,scale,m in [(.09,1.1,2),(.045,1.36,5),(.012,1.21,0)]:
            p=[0,0,0]; p['XYZ'.index(axis)]=side*(length/2-delta*r*4)
            cyl(*p,r*scale,.18*r,m,axis)
pipe(2,.19)
save('straight')
pipe(1.6,.19)
cyl(0,.35,0,.19,.7,1)
cyl(0,.67,0,.26,.06,5)
save('tee')
for i in range(10):
    t=(i+.5)*pi/20
    # Curved centre line from (0,0) to (0.7,0.7)
    a=Vector((.7-.7*cos(t),.7*sin(t),0))
    k=len(verts)
    cyl(*a,.19,.142,1)
    for j in range(k,len(verts)):
        v=Vector(verts[j]); c=Vector((a.x,0,a.y))
        verts[j]=c+Matrix.Rotation(t,3,'Y')@(v-c)
cyl(0,0,0,.25,.07,5)
cyl(.7,.7,0,.25,.07,5,'X')
save('elbow')
for color,name in [(4,'valve'),(2,'regulator')]:
    ring(0,0,0,.203,.037,color)
    for i in range(3): box(0,0,0,.033,.41,.026,color,i*pi/3)
    cyl(0,0,0,.062,.07,0,'Z',12)
    cyl(0,0,.04,.034,.028,5,'Z',6)
    box(0,.203,.022,.035,.038,.012,3)
    save(name,.003)
cyl(0,0,0,.19,.07,0,'Z',32)
cyl(0,0,.036,.171,.01,3,'Z',32)
for i in range(13):
    t=(6-i)*pi/9
    box(-.143*sin(t),.143*cos(t),.044,.009,.023 if i%2==0 else .013,.005,4 if i>9 else 0,t)
save('gauge',.002)
box(0,.053,0,.012,.175,.006,4)
cyl(0,0,.005,.019,.01,0,'Z')
save('needle',.001)
for name in ['tank','filter']:
    cyl(0,.17,0,.76,.34,0,n=24)
    cyl(0,1.73,0,.661,2.79,7 if name=='tank' else 2,n=24)
    for y in [.38,2.72,3.15]:
        cyl(0,y,0,.738,.14,5,n=24)
        cyl(0,y,0,.745,.065,0,n=24)
        for i in range(12):
            t=tau*i/12
            cyl(.699*cos(t),y+.08,.699*sin(t),.029,.045,2,n=6)
    cyl(0,2.94,0,.696,.3,1 if name=='tank' else 2,n=24)
    if name=='filter':
        for i in range(22):
            t=tau*i/22
            cyl(.663*cos(t),1.53,.663*sin(t),.034,2.21,4,n=8)
        for y in [1,2.3]: cyl(0,y,0,.71,.075,3,n=24)
    save(name)
# Split pump casting with removable rotor
box(0,.17,0,2.34,.34,2.66,0)
box(0,.35,0,2.27,.05,2.61,2)
for i in [-1,1]: box(.54*i,.56,0,.31,.52,1.85,5)
cyl(0,1.36,0,.91,1.87,1,'Z',24)
for z in [-.94,.72,.95]:
    cyl(0,1.36,z,.982,.12,0,'Z',24)
    cyl(0,1.36,z,.994,.044,2,'Z',24)
cyl(0,1.36,1.04,.862,.14,1,'Z',24)
cyl(0,1.36,1.12,.62,.06,9,'Z',24)
for i in range(16):
    t=tau*i/16
    cyl(.774*cos(t),1.36+.774*sin(t),1.13,.052,.09,5,'Z',6)
    box(.91*cos(t),1.36+.91*sin(t),0,.085,.081,1.33,1,t)
cyl(0,2.27,0,.39,.62,1)
cyl(0,2.52,0,.49,.11,5)
save('pump',.018)
for i in range(8):
    t=tau*i/8
    box(.34*cos(t),.34*sin(t),0,.408,.12,.046,5,t+.32)
cyl(0,0,.04,.16,.124,2,'Z',8)
save('rotor')
# Architectural kit
box(0,-.071,0,1.999,.14,1.999,5)
box(0,-.011,0,1.96,.022,1.96,3)
for i in [-1,1]:
    for j in [-1,1]: cyl(i*.91,0,j*.91,.026,.004,0,n=8)
save('floor',.003)
box(0,2,0,2,4,.17,3)
for side in [-1,1]:
    box(0,.63,.094*side,2,1.26,.03,1)
    box(0,1.3,.1*side,2,.08,.04,2)
    box(0,.09,.11*side,2,.18,.05,0)
    box(-.96,2,.102*side,.07,4,.06,5)
    wear(0,.7,.111*side,2,1.2)
save('wall')
box(0,.08,0,2,.16,2,0)
for i in range(5): box(0,-.035,-.8+i*.4,2,.07,.07,5)
save('ceiling')
box(0,0,0,2,.14,.45,0)
box(0,-.09,0,1.88,.08,.37,8)
for i in [-1,1]: box(.86*i,-.09,0,.055,.12,.42,2)
save('fixture')
# 36 risers of 20 cm, total going 10 m
for i in range(36):
    z=-(i+.5)*10/36
    y=(i+1)*.2
    # Separate riser, tread and brass nose. Only the tread reaches the walking plane.
    run=10/36
    box(0,y-.123,z,2.93,.154,run-.004,0)
    box(0,y-.025,z-.022,2.95,.05,run-.044,5)
    box(0,y-.028,z+run/2-.021,2.95,.056,.042,2)
    if i%3==0:
        for x in [-1.4,1.4]: cyl(x,y+.465,z,.036,1,2,n=8)
for x in [-1.4,1.4]:
    for h in [.56,1.06]: box(x,3.6+h,-5,.08,.08,12.32,2,math.atan(.72),'X')
save('stairs')
for name in ['rack','bench','desk']:
    h=2.4 if name=='rack' else .94
    for x in [-.94,.94]:
        for z in [-.35,.35]: box(x,h/2,z,.088,h,.088,1)
    for y in ([.14,.86,1.58,2.32] if name=='rack' else [.17,.9]):
        box(0,y,0,2,.08,.82,5)
        box(0,y,.411,2,.061,.014,2)
        wear(0,y,.419,2,.06,7)
    if name=='desk':
        box(0,1.28,-.12,1.76,.7,.42,1)
        for x in [-.42,.42]:
            box(x,1.3,.103,.75,.49,.05,9)
            for i in range(5): cyl(x-.23+i*.11,.96,.29,.035,.04,4 if i==0 else 0,n=8)
    save(name)
for name in ['switchboard','locker']:
    box(0,1.1,0,1.16,2.2,.6,0)
    for x in [-.28,.28]:
        box(x,1.13,.31,.54,2.02,.06,1 if name=='locker' else 3)
        for i in range(6): box(x,1.96-.055*i,.35,.32,.022,.03,0)
        box(x+.142,1.05,.37,.06,.24,.086,2)
        wear(x,.68,.342,.5,.9)
        if name=='switchboard':
            for i in range(3): cyl(x-.14+.14*i,1.45,.36,.043,.055,[4,2,7][i],'Z')
            box(x,.65,.353,.36,.36,.018,2,pi/4)
            box(x,.65,.37,.055,.26,.02,0,-.45)
    save(name)
box(0,0,0,1.58,2.38,.16,1)
for side in [-1,1]:
    box(0,.485,.09*side,1.12,.64,.04,9)
    for j in range(4): box(0,.27+j*.14,.12*side,.98,.038,.06,5)
    box(-.56,-.1,.12*side,.085,.45,.12,2)
    box(0,-.92,.09*side,1.55,.11,.015,2)
    wear(0,-.5,.081*side,1.5,.7)
save('door')
box(0,.25,0,.72,.5,.58,1)
for y in [.08,.44]: box(0,y,0,.75,.066,.61,0)
for x in [-.244,.244]: box(x,.26,0,.061,.51,.61,2)
wear(0,.26,.292,.72,.5)
save('crate')
cyl(0,.42,0,.32,.84,4)
for y in [.045,.65,.82]: cyl(0,y,0,.34,.06,0)
cyl(0,.35,0,.325,.125,3)
save('drum')
# Portable kit centred on rigid bodies
pipe(.53,.086)
save('pipe',.003)
for y,r,d,m in [(0,.142,.32,2),(-.176,.154,.07,0),(.13,.16,.065,0)]:
    cyl(0,y,0,r,d,m)
for x in [-.091,.091]: box(x,.18,0,.031,.081,.034,0)
box(0,.207,0,.21,.03,.035,0)
for i in range(10):
    t=tau*i/10
    box(.14*cos(t),-.07,.14*sin(t),.02,.1,.017,0,-t,'Y')
save('drain',.003)
for name,parts in dict(driver=[(-.132,.057,.19,2),(.08,.013,.24,5),(-.055,.058,.027,0)],
    fuse=[(0,.045,.27,3),(-.11,.056,.06,2),(.11,.056,.06,2),(0,.049,.036,4)],
    lamp=[(0,.062,.36,0),(-.117,.067,.135,2),(.145,.082,.1,5),(.2,.07,.02,8)]).items():
    for x,r,d,m in parts: cyl(x,0,0,r,d,m,'X')
    if name=='driver': box(.207,0,0,.046,.006,.035,5)
    save(name,.002)
box(-.042,0,0,.36,.043,.058,5)
box(-.118,0,0,.22,.05,.067,4)
for i in [-1,1]: box(.153,0,i*.056,.139,.054,.044,5,-.22*i,'Y')
box(.105,0,0,.07,.055,.12,5)
save('wrench',.005)
ring(0,0,0,.095,.03,2)
box(.11,0,0,.065,.088,.048,0)
cyl(.12,0,0,.017,.127,5)
save('clamp',.002)
# Clerestory, extraction fan and relief sign for the service corridors.
box(0,0,0,3.54,1.63,.105,0)
for i in range(5):
    for j in range(2):
        box((i-2)*.69,(j-.5)*.753,.064,.63,.684,.043,7 if (i+j)%4==0 else 8)
box(0,-.8,.07,3.62,.1,.24,5)
save('skylight')
box(0,0,0,1.28,1.28,.11,1)
cyl(0,0,.1,.567,.115,9,'Z',24)
for i in range(6):
    t=i*tau/6
    box(.32*cos(t),.32*sin(t),.168,.39,.148,.019,5,t+.46)
cyl(0,0,.18,.144,.09,2,'Z')
for i in range(-5,6): box(0,.1*i,.236,1.165,.025,.042,0)
for x in [-.58,.58]: box(x,0,.22,.055,1.16,.11,2)
save('vent')
box(0,0,0,1.45,1.89,.058,0)
box(0,0,.03,1.38,1.82,.017,3)
box(0,0,.042,1.29,1.72,.012,1)
cyl(0,.26,.061,.47,.02,2,'Z',32)
for i in range(5):
    t=i*tau/5
    box(.24*cos(t),.26+.24*sin(t),.086,.362,.105,.017,0,t+.5)
cyl(0,.26,.1,.124,.023,3,'Z')
for i in range(3): box(0,-.34-i*.15,.063,1.04-.14*i,.061,.012,3)
wear(0,0,.111,1.24,1.6,18)
save('badge')
for i, obj in enumerate(library):
    obj.location=(6*(i%6),14*(i//6),0)
bpy.ops.wm.save_as_mainfile(filepath=str(root/'art'/'Station07.blend'),compress=True)
print("STATION MODULES",len(library))
