"""Turns the open city into a fast version: thousands of small objects become a few big ones. The look stays the same."""
import bpy,time,math
import numpy as np
C=bpy.context; D=bpy.data; s=D.scenes['Wanted City']; T0=time.time()
def get(me):
    nv,nl,np_=len(me.vertices),len(me.loops),len(me.polygons); v=np.empty(nv*3,np.float32); me.vertices.foreach_get('co',v); l=np.empty(nl,np.int32); me.loops.foreach_get('vertex_index',l); st=np.empty(np_,np.int32); me.polygons.foreach_get('loop_start',st); mi=np.empty(np_,np.int32); me.polygons.foreach_get('material_index',mi); sm=np.empty(np_,bool); me.polygons.foreach_get('use_smooth',sm); uv=np.zeros(nl*2,np.float32)
    if me.uv_layers: me.uv_layers[0].data.foreach_get('uv',uv)
    return v.reshape(-1,3),l,st,mi,sm,uv,[m.name for m in me.materials]
keep=('Land','Hills','Sea and river','Roads','Street lights','Crossings','Street furniture','Shop signs','Car'); CA={}; G={}; used=set(); dg=C.evaluated_depsgraph_get(); n0=0
for i in dg.object_instances:
    o=i.object.original
    if o.type!='MESH': continue
    if not i.is_instance and (o.name.startswith(keep) or o.instance_type=='FACES'): continue
    if not i.is_instance and o.parent and o.parent.instance_type=='FACES': continue
    me=o.data; n0+=1
    if me.name not in CA: CA[me.name]=get(me)
    M4=np.array(i.matrix_world); root=(i.parent if i.is_instance else o.parent) if (not i.is_instance) else None; p=np.array(o.parent.matrix_world.translation) if (not i.is_instance and o.parent) else M4[:3,3]
    tree=i.is_instance; far=tree and (abs(p[0])>300 or p[1]>275); key=('Hill forest' if far else 'Trees' if tree else 'Buildings',int(p[0]//(500 if far else 150)),int(p[1]//(500 if far else 150))); G.setdefault(key,[]).append((me.name,M4)); used.add(o)
    if tree: used.add(o.parent)
col=D.collections.new('Fast city'); s.collection.children.link(col)
for key,items in sorted(G.items()):
    mats=[]; lut={}; V=[];L=[];S=[];MI=[];SM=[];UV=[]; nv=nl=0
    for nm,m in items:
        v,l,st,mi,sm,uv,ms=CA[nm]
        for x in ms:
            if x not in lut: lut[x]=len(mats); mats.append(x)
        V.append((v@m[:3,:3].T+m[:3,3]).astype(np.float32)); L.append(l+nv); S.append(st+nl); MI.append(np.array([lut[x] for x in ms],np.int32)[mi]); SM.append(sm); UV.append(uv); nv+=len(v); nl+=len(l)
    me=D.meshes.new(key[0]); me.vertices.add(nv); me.vertices.foreach_set('co',np.concatenate(V).ravel()); me.loops.add(nl); me.loops.foreach_set('vertex_index',np.concatenate(L)); S=np.concatenate(S); me.polygons.add(len(S)); me.polygons.foreach_set('loop_start',S)
    for x in mats: me.materials.append(D.materials[x])
    me.polygons.foreach_set('material_index',np.concatenate(MI)); me.polygons.foreach_set('use_smooth',np.concatenate(SM)); me.uv_layers.new(name='UVMap').data.foreach_set('uv',np.concatenate(UV)); me.update(calc_edges=True); o=D.objects.new(key[0],me); col.objects.link(o)
par={o.parent for o in used if o.parent}|used
for o in list(par): D.objects.remove(o)
D.orphans_purge(do_recursive=True)
s.eevee.use_raytracing=False
print('FAST',n0,'pieces ->',len(s.objects),'objects',round(time.time()-T0,1),'s')
