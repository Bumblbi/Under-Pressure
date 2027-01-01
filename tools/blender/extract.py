"""Extract evaluated Blender meshes in metres. Factory interior, glass passage, warehouse and shipping hall."""
from pathlib import Path
from collections import defaultdict
import bpy as b, numpy as np, struct,json
from mathutils import Vector
import sys
here = Path(__file__).resolve().parent
sys.path.insert(0, str(here))
out = here.parents[1] / 'artifacts' / 'factory'
(out / 'game').mkdir(parents=True, exist_ok=True)
from motion import tags,save
scene=b.context.scene
d=b.context.evaluated_depsgraph_get()
surfaces=defaultdict(list)
triangles=[]
palette={}
def attr(data,name,dtype,components):
    a=np.empty(len(data)*components,dtype=dtype)
    data.foreach_get(name,a)
    return a.reshape(-1,components) if components>1 else a
def transform(o,me):
    v=attr(me.vertices,'co',np.float32,3)
    mat=np.array(o.matrix_world,dtype=np.float32)
    pos=v@mat[:3,:3].T+mat[:3,3]
    return pos[:,[0,2,1]]*[1.,1.,-1.]
def material(m):
    if m.name in palette:return
    num=int(m.name[:2]) if m.name[:2].isdigit() else 0
    p=next((k for k in m.node_tree.nodes if k.type=='BSDF_PRINCIPLED'),None) if m.node_tree else None
    r=float(p.inputs['Roughness'].default_value) if p else .5
    metal=float(p.inputs['Metallic'].default_value) if p else .0
    energy=float(p.inputs['Emission Strength'].default_value) if p else .0
    if p and p.inputs['Roughness'].is_linked:
        g=p.inputs['Roughness'].links[0].from_node
        if g.type=='MAP_RANGE':r=sum(float(g.inputs[t].default_value) for t in (3,4))/2
    palette[m.name]=dict(id=num,base=[float(a) for a in m.diffuse_color[:3]],rough=r,metal=metal,emit=energy)
def collision(o):
    if o.name.startswith(('Печать','Безопасные проходы','Пороги','Сливные решётки','Цементные швы','Плиты • модуль','Разметка грузов','Швы на галерее','Швы в пристройках')):return
    me=o.data
    t=attr(me.loop_triangles,'vertices',np.int32,3)
    v=transform(o,me)[t]
    xyz=v.mean(axis=1)
    pick=(xyz[:,0]>-44.3)&(xyz[:,0]<40.3)&(xyz[:,1]<8.5)&(xyz[:,1]>0.025)&(xyz[:,2]<16.48)&(xyz[:,2]>-16.5)
    if o.name.startswith('Лестница'):
        # Replace both treads and sloping railings with continuous shapes.
        # The landing, platform and bridge retain their own mesh collision.
        tread=(np.abs(np.abs(xyz[:,0])-10.48)<1.29)&(xyz[:,2]>-2.981)
        pick &= ~tread
    cross=np.cross(v[:,1]-v[:,0],v[:,2]-v[:,0])
    pick &= np.linalg.norm(cross,axis=1)>.0009
    if pick.any():triangles.append(v[pick])
for o in scene.objects:
    if o.type!='MESH': continue
    if o.get('proxy05') or o.get('proxy06') or o.get('proxy07') or o.get('proxy08') or o.get('proxy09') or o.get('proxy10'):
        collision(o)
        continue
    if o.hide_render: continue
    pts=np.array([o.matrix_world@Vector(p) for p in o.bound_box])
    x,y,z=pts.min(axis=0);X,Y,Z=pts.max(axis=0)
    far=o.users_collection[0].name.startswith('30 ')
    if not far and (x>44.35 or X< -45.35 or y>22.5 or Y< -30):continue
    focus=X>=-12.14 and x<=12.14 and Y>=-16.18 and y<=10.2
    interior=not far and X>=-44.3 and x<=40.3 and Y>=-16.21 and y<=16.21
    if interior and not (o.get("detail05") or o.get("detail06") or o.get("detail07") or o.get("detail08") or o.get("detail09") or o.get("detail10")):collision(o)
    zone=0 if focus else (1 if X<=0 else 2)
    if far:zone=3
    # Limit the bounding boxes of the heavy room furnishings so the
    # renderer can cull whole rooms facing away from the visitor.
    elif interior:
        if X <= -22.18:zone=4
        elif x >= 22.16:zone=5
        elif z>=4.47 and y>=4.8:
            if X<=-12.:zone=6
            elif x>=12.:zone=7
            elif y>=9.8:zone=8
    # Keep bevels and split normals anywhere the player can walk.
    me=o.evaluated_get(d).data if interior else o.data
    if not len(me.polygons):continue
    pos=transform(o,me)
    motion=tags(o,me,pos)
    loops=attr(me.loop_triangles,'loops',np.int32,3)
    vi=attr(me.loops,'vertex_index',np.int32,1)
    ns=attr(me.corner_normals,'vector',np.float32,3)
    ns=ns@np.linalg.inv(np.array(o.matrix_world.to_3x3()))
    ns/=np.maximum(np.linalg.norm(ns,axis=1,keepdims=True),.000001)
    ns=ns[:,[0,2,1]]*[1.,1.,-1.]
    mats=attr(me.loop_triangles,'material_index',np.int32,1)
    for k in np.unique(mats):
        m=me.materials[k]
        material(m)
        ids=loops[mats==k,::-1].ravel()
        xyzn=np.column_stack([pos[vi[ids]],ns[ids]]).astype('<f4')
        if palette[m.name]['id'] in (80,81,82,83,84,85,86,87,88,89,90):
            uv=attr(me.uv_layers.active.data,'uv',np.float32,2)[ids]
            uv[:,1]=1.-uv[:,1]  # Blender UV origin bottom left, Godot top left
            assert np.isfinite(uv).all() and uv.min()>=0 and uv.max()<=1
            xyzn=np.column_stack([xyzn,uv]).astype('<f4')
        # One hardware draw per zone. The 15 untextured finishes share the same shader.
        slot=palette[m.name]['id']-60
        moves=motion[vi[ids]] if motion is not None else None
        if moves is not None and moves.any() and slot==-51:
            mask=moves!=0
            assert np.all(mask.reshape(-1,3)==mask[::3,None])
            surfaces[zone,'75  S12 • Фурнитура'].append(np.column_stack([xyzn[mask],np.full(mask.sum(),6),moves[mask]]).astype('<f4'))
            xyzn=xyzn[~mask]
            if not len(xyzn):continue
        if 0<=slot<15:
            ids=np.zeros((len(xyzn),2),dtype='<f4')
            ids[:,0]=slot
            if moves is not None: ids[:,1]=moves
            surfaces[zone,'75  S12 • Фурнитура'].append(np.column_stack([xyzn,ids]))
        else:
            surfaces[zone,m.name].append(xyzn)
save(out)
hardware=sorted((s for s in palette.values() if 60<=s['id']<75),key=lambda s:s['id'])
assert [s['id'] for s in hardware]==list(range(60,75))
palette['75  S12 • Фурнитура']=dict(id=75,base=[1,1,1],rough=.4,metal=0.,emit=0.,coatings=hardware)
# The guard top follows the visible handrail. Use vertical end caps so it
# stops at the posts, leaving the space underneath the flights accessible.
def guard(center):
    outline = [(6.92,1.264),(-3.05,5.636),(-3.05,4.38),(6.92,0.)]
    points = np.array([(center+dx,h,z) for dx in (-.053,.053) for z,h in outline])
    quads = [(0,1,2,3),(7,6,5,4)] + [(i,i+4,(i+1)%4+4,(i+1)%4) for i in range(4)]
    for a,b,c,d in quads:
        triangles.append(points[[[a,b,c],[a,c,d]]])

for side in (-1,1):
    for x in (9.31,11.65):
        guard(side*x)
# Floor plane flush with visual tiles.
def floor_rect(x0,x1,z0,z1):
    triangles.append(np.array([[[x0,0,z0],[x0,0,z1],[x1,0,z1]],[[x0,0,z0],[x1,0,z1],[x1,0,z0]]]))
floor_rect(-22,22,-16,16)
floor_rect(-30,-22,8.25,12.75)
floor_rect(-44,-30,-3,15)
floor_rect(22,40,-4.47,13.47)
np.concatenate(triangles).astype('<f4').tofile(out/'collider.bin')
info=[]
ntris=0
with (out/'model.bin').open('wb') as f:
    for (zone,key),parts in surfaces.items():
        data=np.concatenate(parts)
        data[data==0.0]=0
        # Avoid splitting vertices on roundoff-sized normal differences.
        keys=data.copy()
        keys[:,3:]=keys[:,3:].round(5)
        _,ix,ind=np.unique(keys.view('V%d'%keys.strides[0]).reshape(-1),return_index=True,return_inverse=True)
        data[ix,:3].copy().tofile(f)
        data[ix,3:6].copy().tofile(f)
        uv=data.shape[1]==8
        if uv:data[ix,6:].copy().tofile(f)
        ind.astype('<i4').tofile(f)
        ntris+=len(data)//3
        info.append(dict(zone=zone,key=key,points=len(ix),indices=len(ind),uv=uv,**palette[key]))
(out/'model.json').write_text(json.dumps(info,ensure_ascii=False),encoding='utf8')
print('DRAW',len(info),'TRIS',ntris,'COLLISION',sum(len(t) for t in triangles))
