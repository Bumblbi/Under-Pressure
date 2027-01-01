"""Identify disconnected pieces of a logistics prop by material and world bounds."""
from mathutils import Vector
def parts(o):
    me=o.data
    root=list(range(len(me.vertices)))
    def find(k):
        while root[k]!=k:
            root[k]=root[root[k]];k=root[k]
        return k
    for e in me.edges:
        a,b=e.vertices
        root[find(a)]=find(b)
    groups={}
    for v in me.vertices:
        groups.setdefault(find(v.index),[]).append(v.index)
    mats={find(f.vertices[0]):me.materials[f.material_index].name[:2] for f in me.polygons}
    for r,group in groups.items():
        pts=[o.matrix_world@me.vertices[i].co for i in group]
        lo=Vector(tuple(map(min,zip(*pts))))
        hi=Vector(tuple(map(max,zip(*pts))))
        yield group,mats.get(r,''),(lo+hi)*.5,hi-lo
