"""Builds the Wanted City suv in Blender (4.2 or newer).
How to use: open Blender > Scripting tab > Open > this file > Run Script (the play button).
It makes a new scene, shows the car part by part, and saves suv.glb in a WantedCity_Cars folder in your user folder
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
_sc=D.scenes.new('Wanted City Suv')
if C.window: C.window.scene=_sc
def mat(n,c,metal=0,rough=.5,coat=0,emit=None,es=0):
    m=D.materials.new(n); m.use_nodes=True; b=next(x for x in m.node_tree.nodes if x.type=='BSDF_PRINCIPLED')
    b.inputs['Base Color'].default_value=(*c,1); b.inputs['Metallic'].default_value=metal; b.inputs['Roughness'].default_value=rough
    b.inputs['Coat Weight'].default_value=coat; b.inputs['Coat Roughness'].default_value=.04
    if emit: b.inputs['Emission Color'].default_value=(*emit,1); b.inputs['Emission Strength'].default_value=es
    m.diffuse_color=(*c,1); return m
M={ 'Paint':mat('Paint',(.03,.10,.06),.45,.25,1),'White':mat('White',(.82,.83,.85),.1,.25,1),'Blue':mat('Blue',(.02,.07,.35),.2,.3),'Gold':mat('Gold',(.75,.5,.12),.9,.3),'Ink':mat('Ink',(.015,.025,.09),0,.4),'LensRed':mat('LensRed',(.22,.008,.008),.1,.12),'LensBlue':mat('LensBlue',(.008,.02,.25),.1,.12),'SirenRed':mat('SirenRed',(1,.05,.04),0,.3,0,(1,.03,.02),6),'SirenBlue':mat('SirenBlue',(.05,.15,1),0,.3,0,(.03,.12,1),6),'Glass':mat('Glass',(.012,.016,.02),.3,.04,1),'Trim':mat('Trim',(.012,.012,.013),0,.55),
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

HL=2.32; CX=.55; WY=1.45; WR=.381; AR=.445; WX=.845; LIP0=-.10
W=pchip([(0,.74),(.008,.825),(.022,.875),(.05,.925),(.1,.955),(.2,.975),(.5,.98),(.85,.98),(.94,.955),(.975,.92),(.99,.88),(1,.81)])
ZT=pchip([(0,.90),(.008,.95),(.022,.985),(.05,1.01),(.12,1.045),(.22,1.075),(.29,1.095),(.6,1.10),(.9,1.12),(.96,1.12),(.985,1.10),(1,1.04)])
ZS=pchip([(0,.84),(.008,.89),(.022,.925),(.05,.95),(.12,.985),(.25,1.005),(.5,1.015),(.9,1.045),(.97,1.035),(.99,1.0),(1,.95)])
ZB=pchip([(0,.42),(.01,.37),(.04,.335),(.15,.32),(.85,.33),(.95,.36),(.99,.42),(1,.48)])
CZ0,CZ1=1.0,1.745; SP0,SP1=-1.55,.10; AP,CP=.12,.10
def SHAPE(t):
    yf=1.16+(.42-1.16)*(t**.92); yr=-2.24+(-1.98+2.24)*(t**1.2); w=.895+(.715-.895)*(t**1.35); bow=.14-.04*t; br=.07
    yc=yr+br+CP; return yf,yr,w,bow,br,[(-.10,-.17),(-1.06,-1.14)],yc+.10
LIP0=-.16 if 'LIP0' not in globals() else LIP0
# ---------- lower body
S2Y=lambda s: HL-2*HL*s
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
cut=[]
for y in(WY,-WY):
    for sx in(1,-1):
        bm=bmesh.new(); bmesh.ops.create_cone(bm,cap_ends=True,segments=40,radius1=AR,radius2=AR,depth=.5,matrix=Matrix.Translation((sx*(CX+.25),y,WR+.005))@Matrix.Rotation(math.pi/2,4,'Y'))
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
def rbox(name,size,loc,mt,bev=.01,rot=None,seg=2):
    bm=bmesh.new(); bmesh.ops.create_cube(bm,size=1); bmesh.ops.scale(bm,vec=size,verts=bm.verts); bmesh.ops.bevel(bm,geom=bm.edges[:],offset=bev,segments=1 if name!='fin' else seg,affect='EDGES',profile=.5)
    T=Matrix.Translation(loc)@(rot or Matrix()); bm.transform(T); me=D.meshes.new(name); bm.to_mesh(me); bm.free(); me.materials.append(M[mt]); o=D.objects.new(name,me); C.collection.objects.link(o)
    for p in me.polygons: p.use_smooth=True
    parts.append(o); return o

def lips(mt,wide,out_):
    for sx in(1,-1):
        a=[(WR+.005+math.sin(t)*(AR+.014),math.cos(t)*(AR+.014)) for t in np.linspace(LIP0,math.pi-LIP0,30)]
        for wy in(WY,-WY):
            pts=side(sx,[(wy+c,z) for z,c in a]); vv=[];ff=[]
            for i,(p,nn) in enumerate(pts):
                cen=Vector((p.x,wy,WR+.005)); rd=(p-cen); rd.x=0; rd.normalize()
                for dr,dx in((wide,-.003),(wide*.75,out_),(-.004,out_*1.35),(-.015,out_*.5),(-.016,-.03)): vv.append(p+rd*dr+Vector((sx*dx,0,0)))
            for i in range(len(pts)-1):
                for k in range(4): ff.append((i*5+k,i*5+k+1,(i+1)*5+k+1,(i+1)*5+k))
            o=obj('lip',vv,ff,[mt],merge=0)
            if sum(p.normal.x*sx for p in o.data.polygons)<0: o.data.flip_normals()
            parts.append(o)
L=lambda a,b:(lambda x:a[1]+(b[1]-a[1])*(abs(x)-a[0])/(b[0]-a[0]))
def sidepatch(name,sx,z0,z1,fy,ry,mt,off,nz=6,ny=14):
    v=[];f=[]
    for i in range(nz+1):
        z=z0+(z1-z0)*i/nz
        for k in range(ny+1):
            y=fy(z)+(ry(z)-fy(z))*k/ny; l,nn=hit((sx*1.6,y,z),(-sx,0,0)); v.append(l+nn*off if l else Vector((sx*W(.5),y,z)))
    for i in range(nz):
        for k in range(ny): a=i*(ny+1)+k; f.append((a,a+1,a+ny+2,a+ny+1))
    o=obj(name,v,f,[mt],merge=0)
    if sum(p.normal.x*sx for p in o.data.polygons)<0: o.data.flip_normals()
    parts.append(o)
def lens(sx,x,z,r,mt='Headlight',sy=1):
    l,nn=hit((sx*x,sy*3,z),(0,-sy,0)); nn=(nn+Vector((0,2*sy,0))).normalized(); q=nn.to_track_quat('Z','Y').to_matrix().to_4x4()
    bm=bmesh.new(); bmesh.ops.create_uvsphere(bm,u_segments=12,v_segments=6,radius=r,matrix=Matrix.Translation(l)@q@Matrix.Diagonal((1.2,.85,.5,1)))
    me=D.meshes.new('lens'); bm.to_mesh(me); bm.free(); me.materials.append(M[mt]); o=D.objects.new('lens',me); C.collection.objects.link(o); parts.append(o)
def mirror(sx,x,y,z,k=1):
    bm=bmesh.new(); bmesh.ops.create_uvsphere(bm,u_segments=14,v_segments=8,radius=1)
    for q in bm.verts:
        q.co=Vector((math.copysign(abs(q.co.x)**.65,q.co.x)*.105*k,math.copysign(abs(q.co.y)**.8,q.co.y)*.075*k,math.copysign(abs(q.co.z)**.65,q.co.z)*.068*k))
        if q.co.y<-.028*k: q.co.y=-.028*k
    bm.transform(Matrix.Translation((sx*x,y,z))); me=D.meshes.new('mirror'); bm.to_mesh(me); bm.free(); me.materials.append(M['Paint']); me.materials.append(M['Glass'])
    for p in me.polygons: p.material_index=1 if p.normal.y<-.95 else 0
    o=D.objects.new('mirror',me); C.collection.objects.link(o); parts.append(o)
def wipers(z):
    for x0,x1 in((-.40,.08),(.10,.56)):
        vv=[]
        for q in np.linspace(0,1,8):
            l,nn,i,d=cab.ray_cast(Vector((x0+(x1-x0)*q,3,z+.03*q)),Vector((0,-1,0)))
            if l: vv.append((l,nn))
        if len(vv)>2: ribbon('wiper',vv,.014,.012,'Trim')
def belt(x,y0,y1,mt='Chrome',up=.012):
    for sx in(1,-1):
        pts=[]
        for y in np.linspace(y0,y1,30):
            a,nn=hit((sx*(x-.008),y,3),(0,0,-1))
            if a: pts.append((Vector((sx*(x+.002),y,a.z+up)),Vector((sx,0,.15)).normalized()))
        ribbon('belt',pts,.018,.004,mt)
def cyl(p0,p1,r,mt,segs=12,r2=None):
    p0,p1=Vector(p0),Vector(p1); d=p1-p0; bm=bmesh.new(); bmesh.ops.create_cone(bm,cap_ends=True,segments=segs,radius1=r,radius2=r if r2 is None else r2,depth=d.length,matrix=Matrix.Translation((p0+p1)/2)@d.to_track_quat('Z','Y').to_matrix().to_4x4())
    me=D.meshes.new('cyl'); bm.to_mesh(me); bm.free(); me.materials.append(M[mt]); o=D.objects.new('cyl',me); C.collection.objects.link(o); parts.append(o); return o

GW,GO=.008,.0012
lips('Trim',.050,.014)
RYE=lambda z:-WY+AR+.06
for sx in(1,-1):
    ribbon('gap',side(sx,seg([(.84,1.03),(.88,.75),(.84,.50),(-.10,.50),(-.135,.54),(-.135,1.04)])),GW,GO,'Grille')
    ribbon('gap',side(sx,seg([(-.135,.54),(-.17,.50),(-.88,.50),(-.95,.62),(-1.06,.82),(-1.10,1.05)])),GW,GO,'Grille')
    ribbon('gap',top([(sx*(.76-.05*((y-1.05)/1.15)),y) for y in np.linspace(2.24,1.10,24)]),GW,GO,'Grille')
    sidepatch('cladding',sx,.345,.47,lambda z:WY-math.sqrt(max((AR+.045)**2-(z-WR-.005)**2,0)),lambda z:-WY+math.sqrt(max((AR+.045)**2-(z-WR-.005)**2,0)),'Trim',.010,4,24)
    xs=[sx*x for x in np.linspace(.46,.885,18)]
    patch('hl_bezel',1,xs,L((.46,.765),(.885,.785)),L((.46,.885),(.885,.915)),.004,'Grille')
    patch('hl_drl',1,[sx*x for x in np.linspace(.47,.875,18)],lambda x:L((.46,.885),(.885,.915))(x)-.020,lambda x:L((.46,.885),(.885,.915))(x)-.006,.009,'Headlight',1)
    patch('hl_drl',1,[sx*x for x in np.linspace(.47,.49,3)],lambda x:.775,lambda x:.875,.009,'Headlight',2)
    for cx in(.575,.70): lens(sx,cx,.825,.034)
    patch('amber',1,[sx*x for x in np.linspace(.80,.87,5)],lambda x:.80,lambda x:.86,.008,'Amber',1)
    patch('fog',1,[sx*x for x in np.linspace(.58,.80,9)],lambda x:.55,lambda x:.64,.004,'Grille',2); lens(sx,.69,.595,.028)
    patch('tl',-1,[sx*x for x in np.linspace(.66,.925,12)],L((.66,.80),(.925,.76)),L((.66,.96),(.925,1.0)),.007,'Taillight',5)
    patch('tl_in',-1,[sx*x for x in np.linspace(.68,.90,10)],lambda x:.868,lambda x:.892,.012,'Plate',1)
    patch('refl',-1,[sx*x for x in np.linspace(.60,.80,6)],lambda x:.565,lambda x:.585,.012,'Taillight',1)
    for y,z in((.03,.93),(-.96,.95)):
        l,nn=hit((sx*1.6,y,z),(-sx,0,0)); rbox('handle',(.024,.18,.026),l+Vector((sx*.013,0,0)),'Trim',.008)
    rbox('m_arm',(.15,.06,.025),(sx*.95,.78,1.10),'Trim',.006); mirror(sx,1.06,.78,1.165,1.22)
    cyl((sx*.50,-2.29,.42),(sx*.50,-2.40,.42),.036,'Chrome',16)
    # roof rails and side steps
    cyl((sx*.60,.10,1.835),(sx*.60,-1.72,1.835),.016,'Chrome',10)
    for y in(.10,-.80,-1.72): rbox('foot',(.035,.09,.07),(sx*.60,y,1.80),'Trim',.008)
    rbox('step',(.11,1.72,.035),(sx*.97,0,.335),'Trim',.012)
xs=np.linspace(-.43,.43,19)
patch('grille',1,xs,lambda x:.64,lambda x:.875,.003,'Grille',5)
for k in range(4): patch('bar',1,xs*.97,lambda x,k=k:.668+k*.052,lambda x,k=k:.684+k*.052,.013,'Chrome',1)
patch('frame',1,xs*1.02,lambda x:.872,lambda x:.890,.014,'Chrome',1); patch('frame',1,xs*1.02,lambda x:.628,lambda x:.643,.014,'Chrome',1)
patch('bumper',1,np.linspace(-.80,.80,21),lambda x:.435,lambda x:.535,.008,'Trim',3)
patch('skid',1,np.linspace(-.42,.42,13),lambda x:.425,lambda x:.485,.016,'Rim',2)
patch('bumper',-1,np.linspace(-.82,.82,21),lambda x:.49,lambda x:.62,.010,'Trim',3)
patch('skid',-1,np.linspace(-.36,.36,13),lambda x:.485,lambda x:.535,.018,'Rim',2)
ribbon('gap',[q for q in (hit((x,-3,.665),(0,1,0)) for x in np.linspace(-.70,.70,18)) if q[0]],GW,GO,'Grille')
patch('chrome',-1,np.linspace(-.40,.40,13),lambda x:.925,lambda x:.948,.012,'Chrome',1)
l,_=hit((0,-3,.81),(0,1,0)); rbox('plate',(.50,.012,.115),l+Vector((0,-.008,0)),'Plate',.003)
l,_=hit((0,3,.55),(0,-1,0)); rbox('plate',(.50,.012,.11),l+Vector((0,.014,.0)),'Plate',.003)
# ---------- greenhouse
def plan(z,t):
    yf,yr,w,bow,br,pil,yq=SHAPE(t)
    P=[];T=[]
    for q in np.linspace(0,.88,9): P.append((w*q,yf-bow*q**2)); T.append('F')
    ya=yf-bow-AP; yc=yr+br+CP; e=yf-bow*.88**2
    for q,u in((.945,.28),(.985,.62)): P.append((w*q,e+(ya-e)*u)); T.append('A')
    st=[ya]+[q for p in pil for q in p]+[yq]     # window, pillar, window ...
    for i in range(0,len(st),2):
        for k in range(5): P.append((w*(1-.006*(i>0)*k/4),st[i]+(st[i+1]-st[i])*k/4)); T.append('S%d'%(i//2+1))
    P.append((w*.988,yc)); T.append('C')
    e=yr+br*.88**2
    for q,u in((.955,.40),(.91,.75)): P.append((w*q*.985,yc+(e-yc)*u)); T.append('C')
    for q in np.linspace(.86,0,9): P.append((w*q,yr+br*q**2)); T.append('R')
    return P,T
zs=lambda t:CZ0+(CZ1-CZ0)*t
ts=[0,.12,.28,.46,.64,.80,.90,.96,1.0]; rows=[]; tags=None
for t in ts: P,T=plan(zs(t),t); rows.append([(x,y,zs(t)) for x,y in P]); tags=T
P1,_=plan(0,1.0)
for k,dz in((.07,.018),(.18,.033),(.36,.044),(.62,.051),(1.0,.054)):
    rows.append([(x*(1-k),y+(min(max(y,SP0),SP1)-y)*k,CZ1+dz) for x,y in P1])
m=len(tags); v=[];f=[];fm=[]
for r in rows: v+=r+[(-x,y,z) for x,y,z in r[-2:0:-1]]
MM=2*m-2
def tagof(j): 
    j2=j if j<m-1 else MM-1-j
    return tags[j2],tags[j2+1]
for i in range(len(rows)-1):
    for j in range(MM):
        a,b=tagof(j); win= i>=0 and i<6 and a==b and a[0] in 'FRS' 
        if a!=b and a[0]=='S' and b[0]=='S' and i<6: win=2
        f.append((i*MM+j,i*MM+(j+1)%MM,(i+1)*MM+(j+1)%MM,(i+1)*MM+j)); fm.append(1 if win==True else 2 if win==2 else 0)
g=obj('Cabin',v,f,['Paint','Glass','Trim'],fm,merge=1e-5); recalc(g)
if sum(p.normal.z for p in g.data.polygons if p.center.z>CZ1)<0: g.data.flip_normals()
shell=g.copy(); shell.data=g.data.copy(); C.collection.objects.link(shell); shell.name='Shell'
for o,keep in((g,(1,2)),(shell,(0,))):
    bm=bmesh.new(); bm.from_mesh(o.data); bmesh.ops.delete(bm,geom=[q for q in bm.faces if q.material_index not in keep],context='FACES'); bm.to_mesh(o.data); bm.free()
mo=shell.modifiers.new('s','SOLIDIFY'); mo.thickness=.012; mo.offset=.6; mo.material_offset_rim=2; mo.use_even_offset=True; apply(shell)
parts+=[g,shell]
cab=BVHTree.FromPolygons([x.co.copy() for x in g.data.vertices],[tuple(p.vertices) for p in g.data.polygons])

belt(.892,.78,-1.98); wipers(1.14)
rbox('spoiler',(1.10,.22,.028),(0,-2.00,1.776),'Paint',.012,Matrix.Rotation(math.radians(6),4,'X')); rbox('brake3',(.36,.012,.018),(0,-2.146,1.758),'Taillight',.004)
rbox('antenna',(.035,.16,.055),(0,-1.60,1.815),'Paint',.014)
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
RR=0.268; w=.112; R_=WR
tyre=lathe([(-w*.80,RR),(-w*.98,RR+.018),(-w*1.04,(RR+R_)/2),(-w*.96,R_-.018),(-w*.78,R_-.003),(-w*.36,R_),(-w*.34,R_-.006),(-w*.28,R_-.006),(-w*.26,R_),(w*.26,R_),(w*.28,R_-.006),(w*.34,R_-.006),(w*.36,R_),(w*.78,R_-.003),(w*.96,R_-.018),(w*1.04,(RR+R_)/2),(w*.98,RR+.018),(w*.80,RR)],36,'Rubber','tyre'); recalc(tyre)
rim=lathe([(-.085,RR+.003),(.096,RR+.005),(.104,RR-.001),(.100,RR-.013),(.080,RR-.019),(.02,RR-.029),(-.06,RR-.029)],32,'Rim','rim'); recalc(rim)
disc=lathe([(-.005,.0),(-.005,RR*.70),(.010,RR*.70),(.010,.0)],24,'Chrome','disc'); recalc(disc)
back=lathe([(-.065,.0),(-.065,RR-.025)],24,'Trim','back'); hub=lathe([(.03,.052),(.074,.045),(.082,.032),(.084,.0)],16,'Rim','hub'); recalc(hub)
wp=[tyre,rim,disc,back,hub]
sp_v=[];sp_f=[]
for s in range(6):
    for d in(-1,1):
        a=2*math.pi*s/6+d*0.15; a0=2*math.pi*s/6+d*0.15*.55; ca=[]
        for r,ang,hw_,x1,x0 in((.032,a0,.016,.076,.04),(RR*.55,(a+a0)/2,.0115,.080,.045),(RR-.02,a,.014,.092,.05)):
            t=Vector((0,-math.sin(ang),math.cos(ang))); c=Vector((0,math.cos(ang),math.sin(ang)))*r
            ca.append([c+t*hw_+Vector((x0,0,0)),c+t*hw_*.75+Vector((x1,0,0)),c-t*hw_*.75+Vector((x1,0,0)),c-t*hw_+Vector((x0,0,0))])
        b=len(sp_v); sp_v+=sum(ca,[])
        for i in range(2):
            for j in range(3): sp_f.append((b+i*4+j,b+i*4+j+1,b+i*4+j+5,b+i*4+j+4))
spk=obj('spokes',sp_v,sp_f,['Rim'],smooth=False,merge=0); recalc(spk)
if sum(p.normal.x*p.area for p in spk.data.polygons)<0: spk.data.flip_normals()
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
            for o in wp: c=o.copy(); c.data=o.data.copy(); c.location=(sx*WX,y,WR); c.rotation_euler=(0,0,0 if sx>0 else math.pi); c.name='show_wheel'; col.objects.link(c); c.hide_set(True); grp.append(c)
            order.append(grp)
    return col,order
if LIVE: show_col,show_order=copies()
B=join(parts,'Body'); Wm=join(wp,'Wheel_FR')
tri=lambda o:sum(len(p.vertices)-2 for p in o.data.polygons)
wh=[]
for nme,sx,y in(('Wheel_FR',1,WY),('Wheel_FL',-1,WY),('Wheel_RR',1,-WY),('Wheel_RL',-1,-WY)):
    o=Wm if nme=='Wheel_FR' else D.objects.new(nme,Wm.data)
    if o is not Wm: C.collection.objects.link(o)
    o.name=nme; o.location=(sx*WX,y,WR); o.rotation_euler=(0,0,0 if sx>0 else math.pi); wh.append(o)
print('TRIS body',tri(B),'wheel',tri(Wm),'total',tri(B)+4*tri(Wm)); bb=[B.matrix_world@Vector(c) for c in B.bound_box]; print('BOUNDS',[(round(min(c[i] for c in bb),3),round(max(c[i] for c in bb),3)) for i in range(3)])
import os
out=os.path.dirname(D.filepath) if D.filepath else os.path.join(os.path.expanduser('~'),'WantedCity_Cars'); os.makedirs(out,exist_ok=True)
glb=os.path.join(out,'suv.glb')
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
        if st['t']>done+330: return None
        return .04
    bpy.app.timers.register(step,first_interval=1.0)
for win in (C.window_manager.windows if C.window_manager else []):
    for ar in win.screen.areas:
        if ar.type=='VIEW_3D': ar.spaces[0].shading.type='MATERIAL'
