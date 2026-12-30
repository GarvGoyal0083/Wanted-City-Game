"""Builds the Wanted City police car in Blender (4.2 or newer).
How to use: open Blender > Scripting tab > Open > this file > Run Script (the play button).
It makes a new scene, shows the car part by part, and saves police.glb in a WantedCity_Cars folder in your user folder
(or next to your .blend file, if you have saved it).
Easy things to change: W = width, ZT = hood and boot height, plan() = roof shape, M = colours."""
import bpy, bmesh, math, numpy as np, sys
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree
C=bpy.context; D=bpy.data
# work in a new scene, so anything already open in Blender is left alone
for _n in ['Paint','Glass','Trim','Chrome','Grille','Headlight','Taillight','Amber','Plate','Rubber','Rim','RimDark','White','Blue','Gold','LensRed','LensBlue','SirenRed','SirenBlue','Ink']:
    if _n in D.materials: D.materials[_n].name=_n+'_old'
for _n in ['Body','Wheel_FR','Wheel_FL','Wheel_RR','Wheel_RL','SirenA','SirenB']:
    if _n in D.objects: D.objects[_n].name=_n+'_old'
    if _n in D.meshes: D.meshes[_n].name=_n+'_old'
_sc=D.scenes.new('Wanted City Police')
if C.window: C.window.scene=_sc
def mat(n,c,metal=0,rough=.5,coat=0,emit=None,es=0):
    m=D.materials.new(n); m.use_nodes=True; b=next(x for x in m.node_tree.nodes if x.type=='BSDF_PRINCIPLED')
    b.inputs['Base Color'].default_value=(*c,1); b.inputs['Metallic'].default_value=metal; b.inputs['Roughness'].default_value=rough
    b.inputs['Coat Weight'].default_value=coat; b.inputs['Coat Roughness'].default_value=.04
    if emit: b.inputs['Emission Color'].default_value=(*emit,1); b.inputs['Emission Strength'].default_value=es
    m.diffuse_color=(*c,1); return m
M={ 'Paint':mat('Paint',(.012,.014,.022),.45,.25,1),'White':mat('White',(.82,.83,.85),.1,.25,1),'Blue':mat('Blue',(.02,.07,.35),.2,.3),'Gold':mat('Gold',(.75,.5,.12),.9,.3),'Ink':mat('Ink',(.015,.025,.09),0,.4),'LensRed':mat('LensRed',(.22,.008,.008),.1,.12),'LensBlue':mat('LensBlue',(.008,.02,.25),.1,.12),'SirenRed':mat('SirenRed',(1,.05,.04),0,.3,0,(1,.03,.02),6),'SirenBlue':mat('SirenBlue',(.05,.15,1),0,.3,0,(.03,.12,1),6),'Glass':mat('Glass',(.012,.016,.02),.3,.04,1),'Trim':mat('Trim',(.012,.012,.013),0,.55),
 'Chrome':mat('Chrome',(.75,.76,.78),1,.14),'Grille':mat('Grille',(.006,.006,.007),.2,.4),'Headlight':mat('Headlight',(.95,.95,.92),.2,.1,0,(1,.95,.85),1.2),
 'Taillight':mat('Taillight',(.5,.01,.01),0,.15,1,(1,.04,.02),.5),'Amber':mat('Amber',(.9,.35,.03),0,.2),'Plate':mat('Plate',(.85,.85,.8),0,.5),
 'Rubber':mat('Rubber',(.016,.016,.017),0,.85),'Rim':mat('Rim',(.62,.63,.65),.95,.25),'RimDark':mat('RimDark',(.05,.05,.055),.7,.4)}
def pchip(keys):
    k=np.array(keys,float); x,y=k[:,0],k[:,1]; h=np.diff(x); d=np.diff(y)/h; m=np.zeros_like(y); m[0],m[-1]=d[0],d[-1]
    for i in range(1,len(x)-1):
        if d[i-1]*d[i]>0: w1=2*h[i]+h[i-1]; w2=h[i]+2*h[i-1]; m[i]=(w1+w2)/(w1/d[i-1]+w2/d[i])
    def f(s):
        i=min(max(np.searchsorted(x,s)-1,0),len(h)-1); t=(s-x[i])/h[i]
        return (2*t**3-3*t*t+1)*y[i]+(t**3-2*t*t+t)*h[i]*m[i]+(-2*t**3+3*t*t)*y[i+1]+(t**3-t*t)*h[i]*m[i+1]
    return f
def catmull(P,ns):
    P=[np.array(p,float) for p in P]; Q=[2*P[0]-P[1]]+P+[2*P[-1]-P[-2]]; out=[]
    for i,n in enumerate(ns):
        p0,p1,p2,p3=Q[i:i+4]; t0=0; t1=t0+np.linalg.norm(p1-p0)**.5; t2=t1+np.linalg.norm(p2-p1)**.5; t3=t2+np.linalg.norm(p3-p2)**.5
        for j in range(n):
            t=t1+(t2-t1)*j/n; A1=(t1-t)/(t1-t0)*p0+(t-t0)/(t1-t0)*p1; A2=(t2-t)/(t2-t1)*p1+(t-t1)/(t2-t1)*p2; A3=(t3-t)/(t3-t2)*p2+(t-t2)/(t3-t2)*p3
            B1=(t2-t)/(t2-t0)*A1+(t-t0)/(t2-t0)*A2; B2=(t3-t)/(t3-t1)*A2+(t-t1)/(t3-t1)*A3; out.append((t2-t)/(t2-t1)*B1+(t-t1)/(t2-t1)*B2)
    out.append(P[-1]); return out
def obj(name,v,f,mats,fm=None,smooth=True,merge=1e-5):
    me=D.meshes.new(name); me.from_pydata([tuple(map(float,p)) for p in v],[],f)
    for m in mats: me.materials.append(M[m])
    if fm is not None: me.polygons.foreach_set('material_index',fm)
    bm=bmesh.new(); bm.from_mesh(me)
    if merge: bmesh.ops.remove_doubles(bm,verts=bm.verts,dist=merge)
    bmesh.ops.dissolve_degenerate(bm,dist=1e-6,edges=bm.edges)
    for q in bm.faces: q.smooth=smooth
    bm.to_mesh(me); bm.free(); o=D.objects.new(name,me); C.collection.objects.link(o); return o
def recalc(o):
    bm=bmesh.new(); bm.from_mesh(o.data); bmesh.ops.recalc_face_normals(bm,faces=bm.faces); bm.to_mesh(o.data); bm.free()
def apply(o):
    dg=C.evaluated_depsgraph_get(); me=D.meshes.new_from_object(o.evaluated_get(dg),preserve_all_data_layers=True,depsgraph=dg); o.modifiers.clear(); o.data=me; return o
# ---------- lower body
HL=2.25; S2Y=lambda s: HL-2*HL*s
W=pchip([(0,.60),(.008,.70),(.022,.775),(.05,.84),(.1,.885),(.2,.915),(.5,.92),(.8,.92),(.9,.9),(.955,.86),(.98,.81),(.992,.75),(1,.67)])
ZT=pchip([(0,.60),(.008,.655),(.022,.70),(.05,.75),(.12,.81),(.22,.875),(.32,.925),(.6,.95),(.82,.975),(.92,.995),(.97,1.0),(.985,.975),(.993,.935),(1,.87)])
ZS=pchip([(0,.55),(.008,.60),(.022,.645),(.05,.69),(.12,.755),(.25,.82),(.45,.86),(.7,.895),(.88,.92),(.96,.915),(.985,.895),(1,.81)])
ZB=pchip([(0,.30),(.01,.26),(.04,.22),(.15,.19),(.85,.20),(.95,.25),(.99,.31),(1,.36)])
NS=[1,2,2,2,3,3,3,3,3]
def section(s):
    w,zt,zs,zb=W(s),ZT(s),ZS(s),ZB(s); h=zs-zb
    return catmull([(0,zb),(.80*w,zb),(.965*w,zb+.11*h),(1.0*w,zb+.33*h),(.988*w,zb+.60*h),(1.0*w,zb+.82*h),(.965*w,zs-.012),(.82*w,zs+(zt-zs)*.52),(.45*w,zs+(zt-zs)*.88),(0,zt)],NS)
ss=sorted(set([round(x,5) for x in list(np.linspace(0,.03,6))+list(np.linspace(.03,.12,5))+list(np.linspace(.12,.88,30))+list(np.linspace(.88,.97,5))+list(np.linspace(.97,1,6))]))
R=[section(s) for s in ss]; n=len(R[0]); v=[];f=[]
ring=lambda i:[(p[0],S2Y(ss[i]),p[1]) for p in R[i]]+[(-p[0],S2Y(ss[i]),p[1]) for p in R[i][-2:0:-1]]
N=2*n-2
for i in range(len(ss)): v+=ring(i)
for i in range(len(ss)-1):
    for j in range(N): f.append((i*N+j,i*N+(j+1)%N,(i+1)*N+(j+1)%N,(i+1)*N+j))
for end,sg,bul in((0,1,.055),(len(ss)-1,-1,.05)):     # nose / tail caps
    b=len(v); K=11; rows=R[end]; y=S2Y(ss[end]); z0,z1=rows[0][1],rows[-1][1]
    for p in rows:
        e=math.sin(math.pi*min(max((p[1]-z0)/(z1-z0),0),1))**.6
        for k in range(K): q=-1+2*k/(K-1); v.append((p[0]*q,y+sg*bul*(1-abs(q)**2.4)*e,p[1]))
    for r in range(len(rows)-1):
        for k in range(K-1): f.append((b+r*K+k,b+r*K+k+1,b+(r+1)*K+k+1,b+(r+1)*K+k))
body=obj('Body',v,f,['Paint','Trim'],merge=1e-4); recalc(body)
for p in body.data.polygons:
    if p.normal.z<-.75: p.material_index=1
ref=body.copy(); ref.data=body.data.copy(); ref.name='ref'; C.collection.objects.link(ref)
bvh=BVHTree.FromPolygons([x.co.copy() for x in body.data.vertices],[tuple(p.vertices) for p in body.data.polygons])
AR=.405; WY=1.4; WR=.34
cut=[]
for y in(WY,-WY):
    for sx in(1,-1):
        bm=bmesh.new(); bmesh.ops.create_cone(bm,cap_ends=True,segments=40,radius1=AR,radius2=AR,depth=.5,matrix=Matrix.Translation((sx*.80,y,WR+.005))@Matrix.Rotation(math.pi/2,4,'Y'))
        me=D.meshes.new('c'); bm.to_mesh(me); bm.free(); me.materials.append(M['Paint']); me.materials.append(M['Trim']); me.polygons.foreach_set('material_index',[1]*len(me.polygons)); o=D.objects.new('cut',me); C.collection.objects.link(o); cut.append(o)
for o in cut:
    m=body.modifiers.new('b','BOOLEAN'); m.operation='DIFFERENCE'; m.solver='EXACT'; m.object=o
apply(body)
for o in cut: D.objects.remove(o)
# restore smooth normals from the uncut shape
me=body.data; bvn=[x.normal.copy() for x in ref.data.vertices]; rp=ref.data.polygons
from mathutils.interpolate import poly_3d_calc
nl=[None]*len(me.loops)
for p in me.polygons:
    for li in p.loop_indices:
        co=me.vertices[me.loops[li].vertex_index].co; loc,no,ix,di=bvh.find_nearest(co)
        if di is not None and di<.002 and p.material_index==0:
            q=rp[ix]; wt=poly_3d_calc([ref.data.vertices[k].co for k in q.vertices],loc); nn=sum((bvn[k]*a for k,a in zip(q.vertices,wt)),Vector()).normalized(); nl[li]=nn
        else: nl[li]=p.normal.copy()
    p.use_smooth=True
me.normals_split_custom_set(nl)
parts=[body]
def hit(o,d):
    l,nn,i,dd=bvh.ray_cast(Vector(o),Vector(d)); return (l,nn) if l else (None,None)
def ribbon(name,pts,wid,off,mt,closed=False):
    """pts: list of (surface point, normal); flat strip lying on the body"""
    v=[];f=[]; m=len(pts)
    for i,(p,nn) in enumerate(pts):
        a=pts[(i-1)%m if closed else max(i-1,0)][0]; b=pts[(i+1)%m if closed else min(i+1,m-1)][0]; t=(b-a).normalized(); sd=nn.cross(t).normalized()
        v+=[p+sd*wid/2+nn*off,p-sd*wid/2+nn*off]
    for i in range(m if closed else m-1): j=(i+1)%m; f.append((2*i,2*i+1,2*j+1,2*j))
    o=obj(name,v,f,[mt],merge=0); 
    if sum((p.normal.dot(pts[min(p.index,m-1)][1]) for p in o.data.polygons))<0: o.data.flip_normals()
    parts.append(o); return o
def side(sx,yz): 
    r=[]
    for y,z in yz:
        l,nn=hit((sx*1.6,y,z),(-sx,0,0))
        if l: r.append((l,nn))
    return r
def top(xy):
    r=[]
    for x,y in xy:
        l,nn=hit((x,y,2),(0,0,-1))
        if l: r.append((l,nn))
    return r
def seg(pts,step=.05):
    o=[]
    for a,b in zip(pts,pts[1:]):
        k=max(1,int(math.dist(a,b)/step)); o+=[tuple(np.array(a)+(np.array(b)-np.array(a))*i/k) for i in range(k)]
    return o+[pts[-1]]
GW,GO=.007,.0065
for sx in(1,-1):
    ribbon('gap',side(sx,seg([(.80,.90),(.84,.60),(.80,.30),(.74,.275),(-.14,.275),(-.18,.32),(-.18,.90)])),GW,GO,'Grille')
    ribbon('gap',side(sx,seg([(-.18,.32),(-.22,.275),(-.80,.275),(-.90,.36),(-1.0,.50),(-1.1,.68),(-1.12,.91)])),GW,GO,'Grille')
    ribbon('gap',top([(sx*(.70-.04*((y-1.0)/1.1)),y) for y in np.linspace(2.12,.98,26)]),GW,GO,'Grille')
    ribbon('gap',top([(sx*.68,y) for y in np.linspace(-1.62,-2.16,14)]),GW,GO,'Grille')
    # wheel arch lips
    a=[(WR+.005+math.sin(t)*(AR+.014),math.cos(t)*(AR+.014)) for t in np.linspace(-.16,math.pi+.16,28)]
    for wy in(WY,-WY):
        pts=side(sx,[(wy+c,z) for z,c in a]); vv=[];ff=[]
        for i,(p,nn) in enumerate(pts):
            cen=Vector((p.x,wy,WR+.005)); rd=(p-cen); rd.x=0; rd.normalize()
            for dr,dx in((.022,-.002),(.012,.007),(-.004,.010),(-.015,.004),(-.016,-.03)): vv.append(p+rd*dr+Vector((sx*dx,0,0)))
        for i in range(len(pts)-1):
            for k in range(4): ff.append((i*5+k,i*5+k+1,(i+1)*5+k+1,(i+1)*5+k))
        o=obj('lip',vv,ff,['Paint'],merge=0)
        if sum(p.normal.x*sx for p in o.data.polygons)<0: o.data.flip_normals()
        parts.append(o)
def patch(name,side_y,xs,lo,hi,off,mt,nz=4):
    """surface patch seen from the front (+1) or back (-1), hugging the body"""
    v=[];f=[];mm=len(xs)
    for x in xs:
        for k in range(nz+1):
            z=lo(x)+(hi(x)-lo(x))*k/nz; l,nn=hit((x,side_y*3,z),(0,-side_y,0))
            if l is None: l,nn=Vector((x,side_y*2.2,z)),Vector((0,side_y,0))
            v.append(l+nn*off)
    for i in range(mm-1):
        for k in range(nz): a=i*(nz+1)+k; f.append((a,a+1,a+nz+2,a+nz+1))
    o=obj(name,v,f,[mt],merge=0)
    if sum(p.normal.y*side_y for p in o.data.polygons)<0: o.data.flip_normals()
    m=o.modifiers.new('s','SOLIDIFY'); m.thickness=.012; m.offset=-1; apply(o); parts.append(o); return o
L=lambda a,b:(lambda x:a[1]+(b[1]-a[1])*(abs(x)-a[0])/(b[0]-a[0]))
for sx in(1,-1):
    xs=[sx*x for x in np.linspace(.40,.845,18)]
    patch('hl_bezel',1,xs,L((.40,.555),(.845,.60)),L((.40,.60),(.845,.695)),.004,'Grille')
    patch('hl_drl',1,[sx*x for x in np.linspace(.41,.835,18)],lambda x:L((.40,.60),(.845,.695))(x)-.017,lambda x:L((.40,.60),(.845,.695))(x)-.005,.008,'Headlight',1)
    for cx in(.52,.63,.735):
        zc=(L((.40,.555),(.845,.60))(cx)+L((.40,.60),(.845,.695))(cx))/2-.008; l,nn=hit((sx*cx,3,zc),(0,-1,0)); nn=(nn+Vector((0,2,0))).normalized()
        q=nn.to_track_quat('Z','Y').to_matrix().to_4x4(); bm=bmesh.new(); bmesh.ops.create_uvsphere(bm,u_segments=10,v_segments=6,radius=.021,matrix=Matrix.Translation(l+nn*.0)@q@Matrix.Diagonal((1.25,.85,.5,1)))
        me=D.meshes.new('lens'); bm.to_mesh(me); bm.free(); me.materials.append(M['Headlight']); o=D.objects.new('lens',me); [setattr(p,'use_smooth',True) for p in me.polygons]; C.collection.objects.link(o); parts.append(o)
    patch('amber',1,[sx*x for x in np.linspace(.60,.80,8)],lambda x:.365,lambda x:.378,.006,'Amber',1)
    patch('vent',1,[sx*x for x in np.linspace(.56,.80,9)],L((.56,.33),(.80,.35)),L((.56,.40),(.80,.45)),.003,'Grille',3)
    patch('tl',-1,[sx*x for x in np.linspace(.34,.865,20)],L((.34,.765),(.865,.735)),L((.34,.825),(.865,.865)),.006,'Taillight')
    patch('tl_in',-1,[sx*x for x in np.linspace(.36,.84,18)],lambda x:L((.34,.765),(.865,.735))(x)+.022,lambda x:L((.34,.765),(.865,.735))(x)+.030,.010,'Chrome',1)
    patch('rev',-1,[sx*x for x in np.linspace(.35,.45,4)],lambda x:.772,lambda x:.79,.010,'Plate',1)
    patch('refl',-1,[sx*x for x in np.linspace(.56,.76,8)],lambda x:.43,lambda x:.45,.006,'Taillight',1)
xs=np.linspace(-.36,.36,17)
gl=lambda x:.425+.02*(x/.36)**2; gh=lambda x:.585-.012*(x/.36)**2
patch('grille',1,xs,gl,gh,.003,'Grille')
for k in range(5): patch('bar',1,xs*.96,lambda x,k=k:gl(x)+(gh(x)-gl(x))*(.10+.18*k)-.004+.01,lambda x,k=k:gl(x)+(gh(x)-gl(x))*(.10+.18*k)+.004+.01,.012,'RimDark',1)
for a,b in((lambda x:gh(x)-.002,lambda x:gh(x)+.012),(lambda x:gl(x)-.010,lambda x:gl(x)+.002)): patch('chrome',1,xs*1.03,a,b,.013,'Chrome',1)
patch('intake',1,np.linspace(-.50,.50,15),lambda x:.325,lambda x:.385,.003,'Trim',2)
patch('tl_bar',-1,np.linspace(-.35,.35,15),lambda x:.782,lambda x:.808,.005,'Taillight',1)
patch('r_diff',-1,np.linspace(-.64,.64,17),lambda x:.375,lambda x:.425,.004,'Trim',2)
ribbon('gap',[q for q in (hit((x,-3,.70),(0,1,0)) for x in np.linspace(-.60,.60,16)) if q[0]],GW,GO,'Grille')
def rbox(name,size,loc,mt,bev=.01,rot=None,seg=2):
    bm=bmesh.new(); bmesh.ops.create_cube(bm,size=1); bmesh.ops.scale(bm,vec=size,verts=bm.verts); bmesh.ops.bevel(bm,geom=bm.edges[:],offset=bev,segments=1 if name!='fin' else seg,affect='EDGES',profile=.5)
    T=Matrix.Translation(loc)@(rot or Matrix()); bm.transform(T); me=D.meshes.new(name); bm.to_mesh(me); bm.free(); me.materials.append(M[mt]); o=D.objects.new(name,me); C.collection.objects.link(o)
    for p in me.polygons: p.use_smooth=True
    parts.append(o); return o
l,_=hit((0,-3,.60),(0,1,0)); rbox('plate',(.50,.012,.115),l+Vector((0,-.008,0)),'Plate',.003)
l,_=hit((0,3,.36),(0,-1,0)); rbox('plate',(.50,.012,.11),l+Vector((0,.010,.0)),'Plate',.003)
for sx in(1,-1):
    for y,z in((.02,.775),(-.93,.80)):
        l,nn=hit((sx*1.6,y,z),(-sx,0,0)); rbox('handle',(.022,.17,.022),l+Vector((sx*.012,0,0)),'Chrome',.008)
    rbox('m_arm',(.12,.05,.02),(sx*.885,.60,.935),'Trim',.006)
    bm=bmesh.new(); bmesh.ops.create_uvsphere(bm,u_segments=14,v_segments=8,radius=1); 
    for q in bm.verts:
        q.co=Vector((math.copysign(abs(q.co.x)**.65,q.co.x)*.105,math.copysign(abs(q.co.y)**.8,q.co.y)*.075,math.copysign(abs(q.co.z)**.65,q.co.z)*.068))
        if q.co.y<-.028: q.co.y=-.028
    bm.transform(Matrix.Translation((sx*1.0,.60,.985))); me=D.meshes.new('mirror'); bm.to_mesh(me); bm.free(); me.materials.append(M['Paint']); me.materials.append(M['Glass'])
    for p in me.polygons: p.use_smooth=True; p.material_index=1 if p.normal.y<-.95 else 0
    o=D.objects.new('mirror',me); C.collection.objects.link(o); parts.append(o)
    for dx in(0,):
        bm=bmesh.new(); bmesh.ops.create_cone(bm,cap_ends=True,segments=16,radius1=.034,radius2=.034,depth=.12,matrix=Matrix.Translation((sx*.50,-2.235,.335))@Matrix.Rotation(math.pi/2,4,'X')); me=D.meshes.new('ex'); bm.to_mesh(me); bm.free(); me.materials.append(M['Chrome']); o=D.objects.new('ex',me); C.collection.objects.link(o); parts.append(o)
    rbox('skirt',(.05,1.92,.07),(sx*.865,0,.215),'Trim',.015)
# ---------- greenhouse
def plan(z,t):
    yf=1.04+(.30-1.04)*(t**.94); yr=-1.74+(-1.02+1.74)*(t**.97); w=.835+(.60-.835)*(t**1.25); bow=.15-.05*t; br=.11-.04*t
    P=[];T=[]
    for q in np.linspace(0,.88,9): P.append((w*q,yf-bow*q**2)); T.append('F')
    ya=yf-bow-.12; yc=yr+br+.15; e=yf-bow*.88**2
    for q,u in((.945,.28),(.985,.62)): P.append((w*q,e+(ya-e)*u)); T.append('A')
    b1,b2=-.145,-.215; yq=yc+(.20-.06*t)*(1-.35*t)
    for k in range(5): P.append((w,ya+(b1-ya)*k/4)); T.append('S1')
    for k in range(5): P.append((w*(1-.006*k/4),b2+(yq-b2)*k/4)); T.append('S2')
    P.append((w*.988,yc)); T.append('C')
    e=yr+br*.88**2
    for q,u in((.955,.40),(.91,.75)): P.append((w*q*.985,yc+(e-yc)*u)); T.append('C')
    for q in np.linspace(.86,0,9): P.append((w*q,yr+br*q**2)); T.append('R')
    return P,T
zs=lambda t:.86+(1.385-.86)*t
ts=[0,.12,.28,.46,.64,.80,.90,.96,1.0]; rows=[]; tags=None
for t in ts: P,T=plan(zs(t),t); rows.append([(x,y,zs(t)) for x,y in P]); tags=T
P1,_=plan(0,1.0)
for k,dz in((.07,.018),(.18,.033),(.36,.044),(.62,.051),(1.0,.054)):
    rows.append([(x*(1-k),y+(min(max(y,-.75),.06)-y)*k,1.385+dz) for x,y in P1])
m=len(tags); v=[];f=[];fm=[]
for r in rows: v+=r+[(-x,y,z) for x,y,z in r[-2:0:-1]]
MM=2*m-2
def tagof(j): 
    j2=j if j<m-1 else MM-1-j
    return tags[j2],tags[j2+1]
for i in range(len(rows)-1):
    for j in range(MM):
        a,b=tagof(j); win= i>=0 and i<6 and a==b and a in('F','R','S1','S2') 
        if a!=b and {a,b}=={'S1','S2'} and i<6: win=2
        f.append((i*MM+j,i*MM+(j+1)%MM,(i+1)*MM+(j+1)%MM,(i+1)*MM+j)); fm.append(1 if win==True else 2 if win==2 else 0)
g=obj('Cabin',v,f,['Paint','Glass','Trim'],fm,merge=1e-5); recalc(g)
if sum(p.normal.z for p in g.data.polygons if p.center.z>1.4)<0: g.data.flip_normals()
shell=g.copy(); shell.data=g.data.copy(); C.collection.objects.link(shell); shell.name='Shell'
for o,keep in((g,(1,2)),(shell,(0,))):
    bm=bmesh.new(); bm.from_mesh(o.data); bmesh.ops.delete(bm,geom=[q for q in bm.faces if q.material_index not in keep],context='FACES'); bm.to_mesh(o.data); bm.free()
mo=shell.modifiers.new('s','SOLIDIFY'); mo.thickness=.012; mo.offset=.6; mo.material_offset_rim=2; mo.use_even_offset=True; apply(shell)
parts+=[g,shell]
rbox('fin',(.03,.15,.05),(0,-.80,1.438),'Paint',.012)
# chrome line under side windows + window wipers
cab=BVHTree.FromPolygons([x.co.copy() for x in g.data.vertices],[tuple(p.vertices) for p in g.data.polygons])
for sx in(1,-1):
    pts=[]
    for y in np.linspace(.66,-1.18,30):
        a,nn=hit((sx*(.83-.0*y),y,2),(0,0,-1))
        if a: pts.append((Vector((sx*.838,y,a.z+.012)),Vector((sx,0,.15)).normalized()))
    ribbon('belt',pts,.020,.004,'Chrome')
for x0,x1 in((-.42,.10),(.12,.62)):
    vv=[]
    for q in np.linspace(0,1,8):
        x=x0+(x1-x0)*q; l,nn,i,d=cab.ray_cast(Vector((x,3,.965+.035*q)),Vector((0,-1,0)))
        if l: vv.append((l,nn))
    if len(vv)>2: ribbon('wiper',vv,.014,.012,'Trim')

# ---------- police parts
def near(keys,z):
    z=min(max(z,keys[0][0]),keys[-1][0])
    for (z0,y0),(z1,y1) in zip(keys,keys[1:]):
        if z<=z1: return y0+(y1-y0)*(z-z0)/(z1-z0)
    return keys[-1][1]
FE=[(.285,.765),(.30,.79),(.60,.83),(.90,.79)]; RE=[(.285,-.79),(.36,-.89),(.50,-.99),(.68,-1.09),(.90,-1.11)]
def door(sx,z0,z1,mt,off,nz,ny=26):
    v=[];f=[]
    for i in range(nz+1):
        z=z0+(z1-z0)*i/nz
        for k in range(ny+1):
            y=near(FE,z)+(near(RE,z)-near(FE,z))*k/ny; l,nn=hit((sx*1.6,y,z),(-sx,0,0)); v.append(l+nn*off)
    for i in range(nz):
        for k in range(ny): a=i*(ny+1)+k; f.append((a,a+1,a+ny+2,a+ny+1))
    o=obj('livery',v,f,[mt],merge=0)
    if sum(p.normal.x*sx for p in o.data.polygons)<0: o.data.flip_normals()
    parts.append(o)
def decal(txt,size,mt,place,caster,off=.0065):
    cu=D.curves.new('t','FONT'); cu.body=txt; cu.size=size; cu.align_x='CENTER'; cu.align_y='CENTER'; cu.resolution_u=3; cu.offset=size*.012
    t=D.objects.new('t',cu); C.collection.objects.link(t); me=D.meshes.new_from_object(t.evaluated_get(C.evaluated_depsgraph_get())); D.objects.remove(t)
    bm=bmesh.new(); bm.from_mesh(me); bmesh.ops.triangulate(bm,faces=bm.faces)
    for _ in range(3):
        le=[e for e in bm.edges if e.calc_length()>size*.22]
        if not le: break
        bmesh.ops.subdivide_edges(bm,edges=le,cuts=1); bmesh.ops.triangulate(bm,faces=bm.faces)
    bm.to_mesh(me); bm.free()
    vs=[]; nr=Vector()
    for q in me.vertices:
        o_,d_=place(q.co.x,q.co.y); l,nn=caster(o_,d_)
        if l is None: l,nn=Vector(o_)+Vector(d_),-Vector(d_)
        vs.append(l+nn*off); nr+=nn
    o=obj('decal',vs,[tuple(p.vertices) for p in me.polygons],[mt],smooth=False,merge=0)
    if sum(p.normal.dot(nr)*p.area for p in o.data.polygons)<0: o.data.flip_normals()
    parts.append(o)
body_hit=lambda o,d: hit(o,d)
shell_b=BVHTree.FromPolygons([x.co.copy() for x in shell.data.vertices],[tuple(p.vertices) for p in shell.data.polygons])
def roof_hit(o,d): l,nn,i,q=shell_b.ray_cast(Vector(o),Vector(d)); return (l,nn) if l else (None,None)
shell.data.materials.append(M['White']); wi=len(shell.data.materials)-1
for p in shell.data.polygons:
    if p.center.z>1.372 and p.material_index==0: p.material_index=wi
for sx in(1,-1):
    door(sx,.285,.886,'White',.004,20,34)
    door(sx,.445,.475,'Blue',.0055,2,34); door(sx,.485,.493,'Gold',.0055,1,34)
    decal('PVPD',.27,'Ink',lambda x,y,sx=sx:((sx*1.6,.12+sx*x*1.05-.20,.66+y),(-sx,0,0)),body_hit)
    decal('27',.10,'White',lambda x,y,sx=sx:((sx*1.6,-1.97+sx*x,.70+y),(-sx,0,0)),body_hit)
    # star badge on the front door
    v=[];cy,cz=.60,.67; n_=7
    ring=[(0,0)]+[((.085 if k%2==0 else .045)*math.sin(math.pi*k/n_),(.085 if k%2==0 else .045)*math.cos(math.pi*k/n_)) for k in range(2*n_)]
    for a,b in ring: l,nn=hit((sx*1.6,cy+a,cz+b),(-sx,0,0)); v.append(l+nn*(.013 if (a,b)==(0,0) else .0075))
    o=obj('badge',v,[(0,1+k,1+(k+1)%(2*n_)) for k in range(2*n_)],['Gold'],smooth=False,merge=0)
    if sum(p.normal.x*sx for p in o.data.polygons)<0: o.data.flip_normals()
    parts.append(o)
decal('POLICE',.135,'White',lambda x,y:((x,-3,.665+y),(0,1,0)),body_hit) if False else None
decal('27',.42,'Ink',lambda x,y:((x,-.66+y,2.2),(0,0,-1)),roof_hit)
def cyl(p0,p1,r,mt,segs=12,r2=None):
    p0,p1=Vector(p0),Vector(p1); d=p1-p0; bm=bmesh.new(); bmesh.ops.create_cone(bm,cap_ends=True,segments=segs,radius1=r,radius2=r if r2 is None else r2,depth=d.length,matrix=Matrix.Translation((p0+p1)/2)@d.to_track_quat('Z','Y').to_matrix().to_4x4())
    me=D.meshes.new('cyl'); bm.to_mesh(me); bm.free(); me.materials.append(M[mt]); o=D.objects.new('cyl',me); C.collection.objects.link(o); parts.append(o); return o
# push bar
for sx in(1,-1):
    cyl((sx*.27,2.385,.30),(sx*.27,2.385,.665),.024,'Trim'); cyl((sx*.27,2.385,.36),(sx*.27,2.22,.36),.02,'Trim',8); cyl((sx*.27,2.385,.60),(sx*.27,2.18,.60),.02,'Trim',8)
    cyl((sx*.27,2.385,.635),(sx*.60,2.32,.60),.017,'Trim',10); cyl((sx*.27,2.385,.335),(sx*.60,2.32,.36),.017,'Trim',10); cyl((sx*.60,2.32,.60),(sx*.60,2.32,.36),.017,'Trim',10)
    # spotlights
    cyl((sx*.80,.80,.95),(sx*.86,.84,1.045),.012,'Trim',8); cyl((sx*.865,.79,1.06),(sx*.865,.90,1.06),.048,'Chrome',16,.055); cyl((sx*.865,.90,1.06),(sx*.865,.906,1.06),.047,'Headlight',16)
for z in(.40,.56): cyl((-.27,2.385,z),(.27,2.385,z),.018,'Trim',10)
for x in(-.38,.38):
    l,_=hit((x,-1.95,2),(0,0,-1)); cyl(l,l+Vector((0,-.10,.46)),.005,'Trim',6)
# light bar
LB=(0,-.16); rz=1.437
rbox('bar',(1.14,.27,.035),(0,LB[1],rz+.035),'Trim',.012)
for sx in(1,-1): rbox('foot',(.10,.16,.05),(sx*.46,LB[1],rz+.005),'Trim',.01)
rbox('mid',(.16,.25,.075),(0,LB[1],rz+.088),'Trim',.012)
SI={1:[],-1:[]}
for sx,c in((-1,'Red'),(1,'Blue')):
    rbox('lens',(.46,.25,.075),(sx*.325,LB[1],rz+.088),'Lens'+c,.02)
    n0=len(parts)
    rbox('s',(.472,.262,.06),(sx*.325,LB[1],rz+.089),'Siren'+c,.02)
    rbox('s',(.11,.012,.022),(sx*.12,2.335,.505),'Siren'+c,.004)
    rbox('s',(.16,.014,.022),(sx*.42,-2.325,.715),'Siren'+c,.004)
    SI[sx]=parts[n0:]; del parts[n0:]
    rbox('u',(.10,.012,.018),(sx*.12,2.325,.505),'Lens'+c,.004); rbox('u',(.15,.014,.018),(sx*.42,-2.318,.715),'Lens'+c,.004)
D.objects.remove(ref)
# ---------- wheel
def lathe(prof,segs,mt,name):
    v=[];f=[];k=len(prof)
    for i in range(segs):
        a=2*math.pi*i/segs
        for x,r in prof: v.append((x,math.cos(a)*r,math.sin(a)*r))
    for i in range(segs):
        for j in range(k-1): f.append((i*k+j,i*k+j+1,((i+1)%segs)*k+j+1,((i+1)%segs)*k+j))
    return obj(name,v,f,[mt],merge=1e-5)
wp=[]
R_=.34; w=.112
tyre=lathe([(-w*.80,.225),(-w*.98,.245),(-w*1.04,.285),(-w*.96,.322),(-w*.78,.337),(-w*.36,R_),(-w*.34,R_-.006),(-w*.28,R_-.006),(-w*.26,R_),(w*.26,R_),(w*.28,R_-.006),(w*.34,R_-.006),(w*.36,R_),(w*.78,.337),(w*.96,.322),(w*1.04,.285),(w*.98,.245),(w*.80,.225)],36,'Rubber','tyre'); recalc(tyre)
rim=lathe([(-.085,.228),(.096,.230),(.104,.224),(.100,.212),(.080,.206),(.02,.196),(-.06,.196)],32,'Rim','rim'); recalc(rim)
disc=lathe([(-.005,.0),(-.005,.155),(.010,.155),(.010,.0)],24,'RimDark','disc'); recalc(disc)
back=lathe([(-.065,.0),(-.065,.2)],24,'Trim','back'); hub=lathe([(.03,.058),(.074,.050),(.082,.036),(.084,.0)],16,'Rim','hub'); recalc(hub)
wp=[tyre,rim,disc,back,hub]
spk=lathe([(.060,.0),(.062,.060),(.050,.085),(.072,.130),(.074,.165),(.050,.190),(.046,.206)],32,'Trim','steel')
for k in range(10):
    t=2*math.pi*k/10; c=Vector((.0735,math.cos(t)*.148,math.sin(t)*.148)); bm=bmesh.new(); bmesh.ops.create_circle(bm,cap_ends=True,segments=10,radius=.017,matrix=Matrix.Translation(c)@Matrix.Rotation(math.pi/2,4,'Y')); me=D.meshes.new('h'); bm.to_mesh(me); bm.free(); me.materials.append(M['Grille']); o=D.objects.new('h',me); C.collection.objects.link(o); recalc(o)
    if o.data.polygons[0].normal.x<0: o.data.flip_normals()
    wp.append(o)
cap=lathe([(.060,.066),(.082,.060),(.094,.040),(.098,.0)],20,'Chrome','cap'); wp.append(cap)
for o in(spk,cap):
    if sum(p.normal.x*p.area for p in o.data.polygons)<0: o.data.flip_normals()
    for p in o.data.polygons: p.use_smooth=True
wp.append(spk)
for o in wp[:3]+[hub]:
    for p in o.data.polygons: p.use_smooth=True
def join(os,name,angle=None):
    bpy.ops.object.select_all(action='DESELECT')
    for o in os: o.select_set(True)
    C.view_layer.objects.active=os[0]; bpy.ops.object.join(); o=C.view_layer.objects.active; o.name=name; o.data.name=name
    bpy.ops.object.material_slot_remove_unused(); return o
for o in parts:
    if o is body: continue
    C.view_layer.objects.active=o; bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.ops.object.shade_smooth_by_angle(angle=math.radians(38)); apply(o)
for o in wp[:5]:
    C.view_layer.objects.active=o; bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.ops.object.shade_smooth_by_angle(angle=math.radians(40)); apply(o)
import os
LIVE=not bpy.app.background and bool(C.window)
def copies():
    """separate display copies, so the build can be shown piece by piece"""
    col=D.collections.new('Build'); _sc.collection.children.link(col); order=[]
    cs=[('body',[body])]+[(n,[o for o in parts if o.name.split('.')[0]==n]) for n in dict.fromkeys(o.name.split('.')[0] for o in parts) if n!='Body']
    for n,os_ in cs:
        grp=[]
        for o in os_: c=o.copy(); c.data=o.data.copy(); c.name='show_'+n; col.objects.link(c); c.hide_set(True); grp.append(c)
        order.append(grp)
    for sx in(1,-1):
        for y in(WY,-WY):
            grp=[]
            for o in wp: c=o.copy(); c.data=o.data.copy(); c.location=(sx*.795,y,WR); c.rotation_euler=(0,0,0 if sx>0 else math.pi); c.name='show_wheel'; col.objects.link(c); c.hide_set(True); grp.append(c)
            order.append(grp)
    grp=[]
    for sx in(1,-1):
        for o in SI[sx]: c=o.copy(); c.data=o.data.copy(); c.name='show_siren'; col.objects.link(c); c.hide_set(True); grp.append(c)
    order.append(grp); return col,order
if LIVE: show_col,show_order=copies()
for o in SI[1]+SI[-1]:
    C.view_layer.objects.active=o; bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.ops.object.shade_smooth_by_angle(angle=math.radians(38)); apply(o)
B=join(parts,'Body'); Wm=join(wp,'Wheel_FR'); SA=join(SI[-1],'SirenA'); SB=join(SI[1],'SirenB')
tri=lambda o:sum(len(p.vertices)-2 for p in o.data.polygons)
wh=[]
for nme,sx,y in(('Wheel_FR',1,WY),('Wheel_FL',-1,WY),('Wheel_RR',1,-WY),('Wheel_RL',-1,-WY)):
    o=Wm if nme=='Wheel_FR' else D.objects.new(nme,Wm.data)
    if o is not Wm: C.collection.objects.link(o)
    o.name=nme; o.location=(sx*.795,y,WR); o.rotation_euler=(0,0,0 if sx>0 else math.pi); wh.append(o)
print('TRIS body',tri(B),'wheel',tri(Wm),'total',tri(B)+4*tri(Wm)); bb=[B.matrix_world@Vector(c) for c in B.bound_box]; print('BOUNDS',[(round(min(c[i] for c in bb),3),round(max(c[i] for c in bb),3)) for i in range(3)])
import os
out=os.path.dirname(D.filepath) if D.filepath else os.path.join(os.path.expanduser('~'),'WantedCity_Cars'); os.makedirs(out,exist_ok=True)
glb=os.path.join(out,'police.glb')
bpy.ops.export_scene.gltf(filepath=glb,export_format='GLB',export_yup=True,use_active_scene=True)
print('SAVED',glb)
if LIVE:
    real=[o for o in _sc.objects if not o.name.startswith('show_')]
    for o in real: o.hide_set(True)
    st={'i':0,'t':0}
    def view():
        for win in C.window_manager.windows:
            for ar in win.screen.areas:
                if ar.type=='VIEW_3D': yield ar,ar.spaces[0].region_3d
    from mathutils import Euler
    def step():
        st['t']+=1; ang=2.5+st['t']*.012
        for ar,r in view():
            r.view_perspective='PERSP'; r.view_location=(0,0,.62); r.view_distance=7.2; r.view_rotation=Euler((math.radians(72),0,ang)).to_quaternion(); ar.tag_redraw()
        if st['t']%9==0 and st['i']<len(show_order):
            for o in show_order[st['i']]: o.hide_set(False)
            st['i']+=1
        done=len(show_order)*9+20
        if st['t']==done:
            for o in real: o.hide_set(False)
            for o in list(show_col.objects): D.objects.remove(o)
            D.collections.remove(show_col)
        if st['t']>done:     # flash the siren
            on=(st['t']//6)%2==0; D.objects['SirenA'].hide_set(not on); D.objects['SirenB'].hide_set(on)
        if st['t']>done+500:
            D.objects['SirenA'].hide_set(False); D.objects['SirenB'].hide_set(False); return None
        return .04
    bpy.app.timers.register(step,first_interval=1.0)
for win in (C.window_manager.windows if C.window_manager else []):
    for ar in win.screen.areas:
        if ar.type=='VIEW_3D': ar.spaces[0].shading.type='MATERIAL'
