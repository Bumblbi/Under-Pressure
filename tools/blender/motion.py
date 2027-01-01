"""Tag moving hardware in UV.y, preserving mesh batching and using the model for targeting."""
import numpy as np,json
from math import atan2
from parts import parts
keys={}
def register(key,kind,title,xyz,angle=0):
    assert key not in keys,key
    ident=len(keys)+1
    keys[key]=[ident,kind,title,*[round(float(x),5) for x in xyz],round(angle,6)]
    return ident
def tags(o,me,pos):
    key=o.get('control_id','')
    desk=o.name.startswith('S07R • Приборы КТ–') and o.name[-2:] in ['01','02','04','06']
    reactor=o.name in ['S07R • Контур 1','S07R • Контур 2']
    knob=o.name.startswith('S08 • Пульт • приборный блок и доступ') and o.location.z<2
    station=key.partition('.')[0]
    if not (desk or reactor or knob or station in ['KT01','KT02','KT04','KT06','GL1','GL2']):return
    ids=np.zeros(len(me.vertices),dtype=int)
    x,y,z=o.location
    if key:
        name=key.split('.')[1]
        kind=o.get('kind','lamp' if name=='lamp' else 'button')
        if kind=='dial': return
        label=o.get('label',{'call':'ВЫЗОВ','cancel':'ОТБОЙ','lamp':'ПРИНЯТ'}.get(name,''))
        idx=register(key,kind,label,(x,z,-y))
        if key.startswith('GL'): ids[:]=idx
        else:
            assert len(me.vertices)==len(o.data.vertices),o.name
            for g,m,c,d in parts(o):
                if kind=='lamp':
                    take=d.x<.05
                elif kind=='toggle':take=c.z-z>.08
                elif kind=='stop':take=m=='61'
                else: take=c.z-z>.061
                if take:ids[g]=idx
        assert ids.any(),key
    elif knob:
        # White index stripes are part of the old combined desk mesh.
        for sign,prefix,labels in [(-1,'KT01',[('feed','ПОДАЧА'),('speed','ОБОРОТЫ')]),(1,'KT02',[('cold','ХОЛОД'),('rate','ВЫПУСК')])]:
            for (name,title),h in zip(labels,[1.516,1.258]):
                p=np.array([4.74*sign+.837,h,1.853])
                mask=(np.abs(pos-p)<[.054,.054,.003]).all(axis=1)
                if mask.any():
                    center=pos[mask].mean(axis=0)-p
                    ids[mask]=register(prefix+'.'+name,'dial',title,p,atan2(center[0],center[1]))
    else:
        suffix=o.name[-2:] if desk else '0'+o.name[-1]
        p=(x+.409,z+1.42,1.878-y) if desk else (x,2.62,.832)
        assert len(me.vertices)==len(o.data.vertices)
        for g,m,c,d in parts(o):
            if m=='61' and len(g)==8 and abs(c.y+p[2])<.001:
                ids[g]=register(('KT' if desk else 'R')+suffix,'needle','',p,atan2(c.x-p[0],c.z-p[1]))
        assert ids.any(),o.name
    return ids
def save(out):
    print('MOVING',len(keys),' '.join(keys))
    assert len(keys)==38
    (out/'game/bindings.gd').write_text('extends RefCounted\n# Generated from the factory. id, type, caption, pivot XYZ, initial angle.\nconst KEYS := {\n'+''.join('\t"'+k+'": '+json.dumps(v,ensure_ascii=False)+',\n' for k,v in sorted(keys.items()))+'}\n',encoding='utf8')
