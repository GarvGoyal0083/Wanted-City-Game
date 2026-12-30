"""The whole of Wanted City in Blender, built from the game's own map (city_map.json).
Run it in Blender (4.2 or newer). Four drawn cursors build one part of the city each."""
import bpy, math, random, time, os, json, traceback
import numpy as np
from mathutils import Vector, Matrix, Euler
C=bpy.context; D=bpy.data; R=random.Random(11); T0=time.time()
HERE=globals().get('HERE') or os.path.join(os.path.expanduser('~'),'OneDrive','Documents','wanted-city-project','blender')
MAP=json.load(open(os.path.join(HERE,'city_map.json')))
sc=D.scenes.new('Wanted City')
if C.window: C.window.scene=sc
CREWS=[('Downtown','Downtown crew',(.16,.55,1)),('Old Town','Old Town crew',(1,.32,.22)),('Suburbs','Suburbs crew',(.22,.85,.42)),('Docks and Beach','Docks and Beach crew',(1,.72,.10))]
COL={}
for n in [c[0] for c in CREWS]+['Land']: COL[n]=D.collections.new(n); sc.collection.children.link(COL[n])
KIT=D.collections.new('Kit')           # shared models, not shown on their own
M={}
def mat(n,c,metal=0,rough=.6,emit=0,coat=0):
    m=D.materials.new(n); m.use_nodes=True; b=next(x for x in m.node_tree.nodes if x.type=='BSDF_PRINCIPLED')
    b.inputs['Base Color'].default_value=(*c,1); b.inputs['Metallic'].default_value=metal; b.inputs['Roughness'].default_value=rough; b.inputs['Coat Weight'].default_value=coat
    if emit: b.inputs['Emission Color'].default_value=(*c,1); b.inputs['Emission Strength'].default_value=emit
    m.diffuse_color=(*c,1); M[n]=m; return m,b
TEXDIR=globals().get('TEX') or os.path.join(os.path.expanduser('~'),'OneDrive','Documents','wanted-city-project','textures')
def img(t,n,data=False):
    p=os.path.join(TEXDIR,n)
    if not os.path.exists(p): return None
    x=t.nodes.new('ShaderNodeTexImage'); x.image=D.images.load(p,check_existing=True)
    if data: x.image.colorspace_settings.name='Non-Color'
    return x
def node(t,k,**kw):
    n=t.nodes.new('ShaderNode'+k)
    for a,v in kw.items(): setattr(n,a,v)
    return n
def mixc(t,fac,a,b,mode='MIX'):
    n=node(t,'Mix',data_type='RGBA',blend_type=mode); i=n.inputs; F=i[0]; A=i[6]; B=i[7]
    for sock,v in((F,fac),(A,a),(B,b)):
        if hasattr(v,'links') or hasattr(v,'is_output'): t.links.new(v,sock)
        else: sock.default_value=v
    return n.outputs[2]
def ramp(t,src,p0,p1,c0=(0,0,0,1),c1=(1,1,1,1)):
    n=node(t,'ValToRGB'); e=n.color_ramp.elements; e[0].position=p0; e[1].position=p1; e[0].color=c0; e[1].color=c1; t.links.new(src,n.inputs[0]); return n.outputs[0]
def noise(t,scale,stretch=(1,1,1),detail=5,co='Object'):
    c=node(t,'TexCoord'); m=node(t,'Mapping'); m.inputs['Scale'].default_value=stretch; n=node(t,'TexNoise'); n.inputs['Scale'].default_value=scale; n.inputs['Detail'].default_value=detail
    t.links.new(c.outputs[co],m.inputs[0]); t.links.new(m.outputs[0],n.inputs['Vector']); return n.outputs[0]
def pbr(n,tex,per_m,tint=(1,1,1),dirt=.45,bump=1.0,rough=1.0,wet=0,second=None):
    """photo texture from the game's folder, with colour variation, dirt streaks and (for roads) wet patches"""
    m,b=mat(n,(.5*tint[0],.5*tint[1],.5*tint[2]),0,.8); t=m.node_tree; L=t.links.new
    d=img(t,tex+'_diff.jpg')
    if d is None: return
    uv=node(t,'TexCoord'); mp=node(t,'Mapping'); mp.inputs['Scale'].default_value=(per_m,per_m,per_m); L(uv.outputs['UV'],mp.inputs[0]); L(mp.outputs[0],d.inputs[0]); col=d.outputs[0]
    ro=img(t,tex+'_rough.jpg',True); no=img(t,tex+'_nor.jpg',True)
    if second:
        d2=img(t,second+'_diff.jpg'); L(mp.outputs[0],d2.inputs[0]); col=mixc(t,ramp(t,noise(t,.16,co='UV'),.50,.60),col,d2.outputs[0])
    col=mixc(t,1.0,col,(*tint,1),'MULTIPLY')
    col=mixc(t,.5,col,ramp(t,noise(t,.35),.3,.7,(.62,.60,.57,1),(1.12,1.1,1.06,1)),'MULTIPLY')
    if dirt: col=mixc(t,dirt,col,ramp(t,noise(t,1.6,(1.6,1.6,.16)),.38,.62,(.36,.33,.29,1),(1,1,1,1)),'MULTIPLY')
    L(col,b.inputs['Base Color'])
    if ro:
        L(mp.outputs[0],ro.inputs[0]); v=ro.outputs[0]
        if wet: v=mixc(t,ramp(t,noise(t,.22,co='UV'),.56,.66),v,(.06,.06,.06,1))
        L(v,b.inputs['Roughness'])
    if no:
        L(mp.outputs[0],no.inputs[0]); nm=node(t,'NormalMap'); nm.inputs['Strength'].default_value=bump; L(no.outputs[0],nm.inputs['Color']); L(nm.outputs[0],b.inputs['Normal'])
pbr('Brick','red_brick_03',.42,(1.35,1.02,.92),.35,1.3); pbr('Plaster','painted_plaster_wall',.40,(1.12,1.02,.84),.42); pbr('Concrete','brushed_concrete',.30,(.95,.94,.92),.45); pbr('Stone','concrete_wall_008',.55,(1.18,1.10,.96),.55)
pbr('Pavement','concrete_pavement',.42,(.98,.95,.90),.35); pbr('Asphalt','asphalt_02',.28,(.72,.72,.74),0,1.2,1,1,'road_damaged'); pbr('Bark','bark_platanus',.9,(.9,.85,.8),0,1.5); pbr('Side','white_stucco',.4,(.90,.86,.80),.6)
def worn(n,c,rough,metal=0,c2=None,scale=3,amt=.5,coat=0):
    m,b=mat(n,c,metal,rough,0,coat); t=m.node_tree; k=c2 or tuple(x*.45 for x in c); nz=noise(t,scale); t.links.new(mixc(t,ramp(t,nz,.45,.68),(*c,1),(*[c[i]*(1-amt)+k[i]*amt for i in range(3)],1)),b.inputs['Base Color']); t.links.new(ramp(t,nz,.35,.7,(rough*.7,)*3+(1,),(min(1,rough*1.35),)*3+(1,)),b.inputs['Roughness'])
worn('Wood',(.20,.095,.040),.55,0,(.09,.045,.02),2.2,.9); worn('Steel',(.42,.44,.47),.34,.9,(.22,.22,.22),1.2,.5); worn('Dark',(.022,.024,.027),.42,.35,(.06,.05,.04),2,.5); worn('White',(.66,.64,.60),.5,0,(.36,.33,.29),1.4,.6)
worn('Red',(.42,.028,.024),.5,0,None,1.5,.6); worn('Green',(.022,.13,.075),.42,0,None,1.5,.5); worn('Yellow',(.72,.42,.03),.45,0,None,2,.4); worn('AwnRed',(.50,.05,.045),.85,0,None,1,.5); worn('AwnGreen',(.03,.21,.12),.85,0,None,1,.5); worn('AwnWhite',(.70,.67,.60),.85,0,(.45,.41,.35),1,.6)
for q,cc in(('Line',(.62,.61,.57)),('LineY',(.66,.40,.05))): worn(q,cc,.75,0,(.085,.083,.08),2.6,1.0)
mat('RoomDark',(.045,.042,.040),0,.9); mat('WallWarm',(.75,.52,.30),0,.8,.32); mat('WallCool',(.62,.70,.74),0,.8,.30); mat('FloorWood',(.20,.11,.055),0,.4); mat('LightStrip',(1,.86,.64),0,.4,5); mat('OfficeLight',(.92,.96,1),0,.4,2.6)
for i,c in enumerate(((.62,.06,.05),(.08,.28,.55),(.75,.50,.06),(.10,.40,.16),(.72,.70,.64),(.35,.10,.32),(.80,.27,.05),(.04,.16,.20))): mat('P%d'%i,c,0,.5)
for i,c in enumerate(((.62,.58,.50),(.50,.33,.22),(.25,.32,.38),(.70,.66,.60))): mat('Curtain%d'%i,c,0,.95)
def glass(n,tint,refl,wave):
    """see-through glass with sky reflections; slightly uneven, like real panes"""
    m=D.materials.new(n); m.use_nodes=True; t=m.node_tree; t.nodes.clear(); o=node(t,'OutputMaterial'); mx=node(t,'MixShader'); tr=node(t,'BsdfTransparent'); gl=node(t,'BsdfGlossy') if hasattr(bpy.types,'ShaderNodeBsdfGlossy') else node(t,'BsdfAnisotropic'); fr=node(t,'Fresnel'); tr.inputs[0].default_value=(*tint,1); gl.inputs['Color'].default_value=(.95,.97,1,1); gl.inputs['Roughness'].default_value=.015; fr.inputs['IOR'].default_value=refl
    bu=node(t,'Bump'); bu.inputs['Strength'].default_value=wave; bu.inputs['Distance'].default_value=.05; t.links.new(noise(t,.55,detail=1),bu.inputs['Height']); t.links.new(bu.outputs[0],gl.inputs['Normal'])
    t.links.new(fr.outputs[0],mx.inputs[0]); t.links.new(tr.outputs[0],mx.inputs[1]); t.links.new(gl.outputs[0],mx.inputs[2]); t.links.new(mx.outputs[0],o.inputs[0]); m.diffuse_color=(*tint,1); M[n]=m
    try: m.surface_render_method='BLENDED'; m.use_transparent_shadow=True
    except Exception: pass
glass('Pane',(.80,.84,.83),1.55,.10); glass('GlassBlue',(.20,.31,.36),2.5,.16); glass('GlassBlue2',(.28,.40,.44),2.3,.16); glass('ShopPane',(.93,.95,.94),1.36,.04)
mat('GlassDark',(.012,.016,.02),.5,.07,0,.6); mat('Spandrel',(.018,.035,.045),.7,.12,0,.8)
mat('NeonPink',(1,.09,.38),0,.3,7); mat('NeonBlue',(.1,.55,1),0,.3,6); mat('Lamp',(1,.78,.45),0,.3,6); mat('GreenLight',(.05,1,.3),0,.3,6)
def leafmat():
    m,b=mat('Leaf',(.07,.15,.025),0,.55); t=m.node_tree; nz=noise(t,1.3); t.links.new(ramp(t,nz,.3,.72,(.030,.075,.012,1),(.16,.25,.045,1)),b.inputs['Base Color'])
    for k in('Subsurface Weight',): 
        if k in b.inputs: b.inputs[k].default_value=0
    m.use_backface_culling=False
leafmat(); mat('DryLeaf',(.32,.17,.045),0,.8)
def farmat(n,wall,glassc,lit,bw,bh):
    """windows for the buildings in the distance"""
    m,b=mat(n,wall,0,.8); t=m.node_tree; L=t.links.new; c=node(t,'TexCoord'); sp=node(t,'SeparateXYZ'); L(c.outputs['UV'],sp.inputs[0]); oi=node(t,'ObjectInfo')
    def M2(op,a,bv=None):
        n_=node(t,'Math',operation=op)
        for i,v in enumerate((a,bv)):
            if v is None: continue
            if isinstance(v,(int,float)): n_.inputs[i].default_value=v
            else: L(v,n_.inputs[i])
        return n_.outputs[0]
    u=M2('DIVIDE',sp.outputs[0],bw); w=M2('DIVIDE',sp.outputs[1],bh); fu=M2('FRACT',M2('ADD',u,100)); fw=M2('FRACT',w)
    msk=M2('MULTIPLY',M2('MULTIPLY',M2('GREATER_THAN',fu,.20),M2('LESS_THAN',fu,.80)),M2('MULTIPLY',M2('GREATER_THAN',fw,.28),M2('LESS_THAN',fw,.80)))
    cb=node(t,'CombineXYZ'); L(M2('FLOOR',M2('ADD',u,100)),cb.inputs[0]); L(M2('FLOOR',w),cb.inputs[1]); L(oi.outputs['Random'],cb.inputs[2]); wn=node(t,'TexWhiteNoise'); L(cb.outputs[0],wn.inputs['Vector']); on=M2('MULTIPLY',M2('LESS_THAN',wn.outputs['Value'],lit),msk)
    wl=mixc(t,.6,(*wall,1),ramp(t,noise(t,.12,(1,1,.2)),.3,.7,(.5,.48,.45,1),(1.1,1.1,1.08,1)),'MULTIPLY'); L(mixc(t,msk,wl,(*glassc,1)),b.inputs['Base Color']); L(mixc(t,msk,(.85,)*3+(1,),(.12,)*3+(1,)),b.inputs['Roughness']); L(mixc(t,on,(0,0,0,1),(1,.66,.32,1)),b.inputs['Emission Color']); b.inputs['Emission Strength'].default_value=.9
farmat('Far0',(.36,.25,.19),(.03,.045,.06),.16,2.6,3.2); farmat('Far1',(.50,.46,.39),(.035,.05,.065),.14,3.0,3.3); farmat('Far2',(.20,.25,.29),(.05,.09,.12),.22,1.7,3.3); farmat('Far3',(.42,.40,.38),(.03,.04,.05),.12,2.2,3.1)

pbr('Brick2','red_brick_03',.72,(1.05,.70,.58),.45,1.2); pbr('Stucco','white_stucco',.40,(1.05,1.0,.92),.5); pbr('Cream','yellow_plaster',.40,(1.0,.94,.84),.5); pbr('Terra','painted_plaster_wall',.40,(1.10,.72,.52),.45); pbr('Modern','brushed_concrete',.28,(1.05,1.04,1.02),.4)
pbr('Clay','clay_roof_tiles_02',.45,(1.1,.95,.9),.3); pbr('Slate','grey_roof_tiles',.45,(.9,.9,.95),.3); pbr('Grass','leafy_grass',.30,(.80,.92,.62),0,1.0); pbr('Sand','white_stucco',.12,(1.10,.92,.66),0,.5); pbr('Deck','bark_platanus',.6,(1.15,1.0,.85),.2); pbr('Hill','leafy_grass',.10,(.62,.74,.46),0,1.0)
worn('Corrugated',(.34,.40,.43),.5,.5,(.30,.17,.10),.6,.8); worn('Corrugated2',(.48,.30,.22),.55,.3,(.22,.12,.07),.6,.8); worn('Picket',(.78,.77,.73),.6,0,(.5,.47,.40),1,.5)
for i,c in enumerate(((.50,.06,.04),(.05,.17,.34),(.62,.33,.04),(.07,.26,.15),(.55,.55,.52),(.30,.10,.06))): worn('Box%d'%i,c,.5,.3,(.20,.11,.07),.9,.7)
def water():
    m,b=mat('Water',(.012,.055,.065),0,.07); t=m.node_tree; L=t.links.new; a=noise(t,.10,detail=8); bu=node(t,'Bump'); bu.inputs['Strength'].default_value=.22; bu.inputs['Distance'].default_value=1.2; L(a,bu.inputs['Height']); L(bu.outputs[0],b.inputs['Normal']); b.inputs['IOR'].default_value=1.33
water(); pbr('Brick','red_brick_03',.72,(1.35,1.02,.92),.35,1.2); mat('WallWarm',(.80,.55,.32),0,.8,1.0); mat('WallCool',(.66,.74,.78),0,.8,.8); mat('GlassBlue',(.085,.19,.27),.82,.07,0,.4); mat('GlassBlue2',(.16,.25,.30),.80,.09,0,.4); mat('GlassGreen',(.07,.20,.18),.80,.08,0,.4); pbr('Hill','leafy_grass',.06,(.36,.50,.24),0,1.0); mat('ShopLit',(1,.84,.60),0,.4,1.1)
# only the front face of a pane reflects; the back face used to act like a mirror and hid the shop inside
def clear_glass():
    for m in D.materials:
        t=m.node_tree
        if not t or t.nodes.get('Front only'): continue
        fr=next((n for n in t.nodes if n.type=='FRESNEL'),None); mx=next((n for n in t.nodes if n.type=='MIX_SHADER'),None)
        if not fr or not mx or not any(n.type=='BSDF_TRANSPARENT' for n in t.nodes): continue
        ge=t.nodes.new('ShaderNodeNewGeometry'); q=t.nodes.new('ShaderNodeMath'); q.name='Front only'; q.operation='SUBTRACT'; q.use_clamp=True; t.links.new(fr.outputs[0],q.inputs[0]); t.links.new(ge.outputs['Backfacing'],q.inputs[1]); t.links.new(q.outputs[0],mx.inputs[0])
clear_glass()
# ------------------------------------------------ fast mesh builder (all numbers, no operators)
class Geo:
    def __init__(s): s.bx=[]; s.V=[]; s.F=[]; s.MI=[]; s.UV=[]; s.SM=[]; s.n=0; s.mats=[]
    def mi(s,m):
        if m not in s.mats: s.mats.append(m)
        return s.mats.index(m)
    def box(s,x,y,z,sx,sy,sz,m): s.bx.append((x,y,z+sz/2,sx/2,sy/2,sz/2,s.mi(m)))
    def quads(s,v,f,m,uv=None,smooth=False):
        v=np.asarray(v,np.float32).reshape(-1,3); f=np.asarray(f,np.int32).reshape(-1,4)
        if uv is None:
            q=v[f]; nn=np.abs(np.cross(q[:,2]-q[:,0],q[:,3]-q[:,1])); ax=nn.argmax(1); uv=np.empty((len(f),4,2),np.float32)
            for a,(i,j) in enumerate(((1,2),(0,2),(0,1))): k=ax==a; uv[k,:,0]=q[k][:,:,i]; uv[k,:,1]=q[k][:,:,j]
        s.V.append(v); s.F.append(f+s.n); s.MI.append(np.full(len(f),s.mi(m),np.int32)); s.UV.append(np.asarray(uv,np.float32).reshape(-1,2)); s.SM.append(np.full(len(f),smooth)); s.n+=len(v)
    def cyl(s,p0,p1,r0,r1,m,n=8,cap=True):
        p0=np.array(p0,float); p1=np.array(p1,float); d=p1-p0; d/=np.linalg.norm(d); a=np.cross(d,(0,0,1) if abs(d[2])<.9 else (1,0,0)); a/=np.linalg.norm(a); b=np.cross(d,a); t=np.arange(n)*2*math.pi/n; c=np.outer(np.cos(t),a)+np.outer(np.sin(t),b)
        s.quads(np.vstack([p0+c*r0,p1+c*r1]),[(i,n+i,n+(i+1)%n,(i+1)%n) for i in range(n)],m,None,True)
        if cap and n%2==0:
            for p,r,o in((p0,r0,1),(p1,r1,0)): v=p+c*r; q=[(0,2*i+1,2*i+2,2*i+3) if o==0 else (0,2*i+3,2*i+2,2*i+1) for i in range((n-2)//2)]; s.quads(v,q,m)
    def gable(s,w,d,h,z,m,wall,over=.35):
        a,b=w/2+over,d/2+over; e=h*over/(d/2) if d else 0
        for dz,k in((0,m),):
            s.quads([(-a,-b,z-e),(a,-b,z-e),(a,0,z+h),(-a,0,z+h),(a,b,z-e),(-a,b,z-e)],[(0,1,2,3),(4,5,3,2)],k,[[(0,0),(2*a,0),(2*a,math.hypot(b,h)),(0,math.hypot(b,h))]]*2)
            s.quads([(-a,-b,z-e-.14),(a,-b,z-e-.14),(a,0,z+h-.14),(-a,0,z+h-.14),(a,b,z-e-.14),(-a,b,z-e-.14)],[(3,2,1,0),(2,3,5,4)],'White')
            s.quads([(-a,-b,z-e-.14),(a,-b,z-e-.14),(a,-b,z-e),(-a,-b,z-e),(a,b,z-e-.14),(-a,b,z-e-.14),(-a,b,z-e),(a,b,z-e)],[(0,1,2,3),(4,5,6,7)],'White')
            for x in(-a,a): s.quads([(x,-b,z-e-.14),(x,0,z+h-.14),(x,0,z+h),(x,-b,z-e),(x,b,z-e-.14),(x,b,z-e)],[(0,1,2,3),(1,4,5,2)],'White')
        for x in(-w/2,w/2): s.quads([(x,-d/2,z),(x,d/2,z),(x,0,z+h-.1),(x,0,z+h-.1)],[(0,1,2,3)],wall)
    def leaves(s,c,r,n,size,m,seed):
        g=np.random.default_rng(seed); d=g.normal(size=(n,3)); d/=np.linalg.norm(d,axis=1)[:,None]; p=np.array(c)+d*np.array(r)*(g.random((n,1))**.38)
        a=d*.7+np.column_stack([g.uniform(-1,1,n),g.uniform(-1,1,n),g.uniform(-.2,1.1,n)]); a/=np.linalg.norm(a,axis=1)[:,None]; u=np.cross(a,g.normal(size=(n,3))); u/=np.linalg.norm(u,axis=1)[:,None]; w=np.cross(a,u); k=(size*g.uniform(.65,1.25,n))[:,None]
        v=np.stack([p-u*k,p+w*k*.42+a*k*.12,p+u*k,p-w*k*.42+a*k*.12],1).reshape(-1,3); s.quads(v,np.arange(4*n).reshape(-1,4),m,np.tile(((0,0),(1,0),(1,1),(0,1)),(n,1)),True)
    def arrays(s):
        if s.bx:
            b=np.array(s.bx,np.float32); c=b[:,:3]; h=b[:,3:6]; mi=b[:,6].astype(np.int32); sg=np.array([(-1,-1,-1),(1,-1,-1),(1,1,-1),(-1,1,-1),(-1,-1,1),(1,-1,1),(1,1,1),(-1,1,1)],np.float32)
            v=(c[:,None]+h[:,None]*sg[None]).reshape(-1,3); f=np.array([(0,3,2,1),(4,5,6,7),(0,1,5,4),(2,3,7,6),(1,2,6,5),(3,0,4,7)]); ff=(np.arange(len(b))[:,None,None]*8+f[None]); q=v[ff]
            uv=np.empty((len(b),6,4,2),np.float32)
            for i,(a1,a2) in enumerate(((0,1),(0,1),(0,2),(0,2),(1,2),(1,2))): uv[:,i,:,0]=q[:,i,:,a1]; uv[:,i,:,1]=q[:,i,:,a2]
            s.V.append(v); s.F.append(ff.reshape(-1,4)+s.n); s.MI.append(np.repeat(mi,6)); s.UV.append(uv.reshape(-1,2)); s.SM.append(np.zeros(len(b)*6,bool)); s.n+=len(v); s.bx=[]
        return np.concatenate(s.V),np.concatenate(s.F),np.concatenate(s.MI),np.concatenate(s.UV),np.concatenate(s.SM)
    def mesh(s,name): return tomesh(name,*s.arrays(),s.mats)
def tomesh(name,v,f,mi,uv,sm,mats):
    me=D.meshes.new(name); me.vertices.add(len(v)); me.vertices.foreach_set('co',v.astype(np.float32).ravel()); me.loops.add(f.size); me.loops.foreach_set('vertex_index',f.astype(np.int32).ravel()); me.polygons.add(len(f)); me.polygons.foreach_set('loop_start',np.arange(0,f.size,4,dtype=np.int32))
    for m in mats: me.materials.append(M[m])
    me.polygons.foreach_set('material_index',mi.astype(np.int32)); me.polygons.foreach_set('use_smooth',sm); u=me.uv_layers.new(name='UVMap'); u.data.foreach_set('uv',uv.astype(np.float32).ravel()); me.update(calc_edges=True); return me
# ------------------------------------------------ districts (same rules as the game)
def river(gz): return 62+14*math.sin(gz/70)
def district(x,y):
    z=-y
    if abs(x-river(z))<22 and z<125: return 5
    if x>88: return 2 if z>66 else 1
    if z>118: return 3
    if x>-108 and z>-112: return 0
    return 4
CREW_OF={0:'Downtown',5:'Downtown',1:'Old Town',4:'Suburbs',2:'Docks and Beach',3:'Docks and Beach'}
JOBS={c[0]:[] for c in CREWS}
def job(crew,o,loc,kind): JOBS[crew].append((o,Vector(loc),kind))
# ------------------------------------------------ building parts
def bay(g,x,y,f,h,m,w,lit,trim='Stone',ac=False):
    o=-1 if f in(0,2) else 1
    def b(u,d,z,su,sd,sz,mm): g.box(x+u,y+d*o,z,su,sd,sz,mm) if f<2 else g.box(x+d*o,y+u,z,sd,su,sz,mm)
    ww=min(1.5,w*.56); wh=1.75; z=.85
    for s in(-1,1): b(s*(w/2+ww/2)/2,0,0,(w-ww)/2,.34,h,m)
    b(0,0,0,ww,.34,z,m); b(0,0,z+wh,ww,.34,h-z-wh,m); b(0,-.07,z,ww,.02,wh,'Pane'); b(0,-.55,z-.2,w-.05,.04,wh+.4,'WallWarm' if lit else 'RoomDark')
    for s in(-1,1): b(s*(ww/2-.04),-.02,z,.08,.12,wh,'White')
    b(0,-.02,z+wh*.5-.03,ww,.12,.07,'White'); b(0,-.02,z+wh-.07,ww,.12,.07,'White'); b(0,.10,z-.12,ww+.34,.40,.12,trim); b(0,.05,z+wh,ww+.34,.36,.2,trim)
    q=R.random(); cu='Curtain%d'%R.randrange(4)
    if q<.6:
        for s in(-1,1): cw=R.uniform(.16,.5); b(s*(ww/2-.02-cw/2),-.17,z+.02,cw,.05,wh-.04,cu)
    elif q<.82: k=R.uniform(.4,1.3); b(0,-.15,z+wh-k,ww-.1,.02,k,'Curtain3')
    if ac: b(0,.25,z-.02,.76,.52,.44,'White'); b(0,.52,z+.04,.62,.02,.32,'Dark')
def walls(g,w,d,h,m,trim='Stone',z0=None,skip=()):
    nx=max(1,round(w/3.1)); ny=max(1,round((d-.7)/3.1)); wx=w/nx; wy=(d-.68)/ny
    g.box(0,0,0,max(w-1.5,.3),max(d-1.5,.3),h,'RoomDark')
    for k in range(nx):
        for f,y in((0,-d/2+.17),(1,d/2-.17)):
            if f not in skip: bay(g,-w/2+wx*(k+.5),y,f,h,m,wx,R.random()<.28,trim,R.random()<.08)
    for k in range(ny):
        for f,x in((2,-w/2+.17),(3,w/2-.17)):
            if f not in skip: bay(g,x,-d/2+.34+wy*(k+.5),f,h,m,wy,R.random()<.25,trim,R.random()<.10)
    g.box(0,0,h-.10,w+.08,d+.08,.10,trim); return nx,wx
def balcony(g,x,y,w=2.6):
    g.box(x,y-.6,-.05,w,1.2,.16,'Concrete'); g.box(x,y-1.16,1.0,w,.06,.06,'Dark')
    for k in range(11): g.box(x-w/2+.05+k*(w-.1)/10,y-1.16,.1,.03,.03,.9,'Dark')
    for s in(-1,1): g.box(x+s*(w/2-.03),y-.6,1.0,.06,1.2,.06,'Dark'); g.box(x+s*(w/2-.03),y-.45,.1,.03,.03,.9,'Dark'); g.box(x+s*(w/2-.03),y-.8,.1,.03,.03,.9,'Dark')
    if R.random()<.6: g.box(x-.7,y-.95,.11,.5,.26,.26,'Wood'); g.leaves((x-.7,y-.95,.5),(.34,.18,.2),50,.10,'Leaf',R.randrange(9999))
def fire_escape(g,x,y):
    g.box(x,y-.58,.05,2.8,1.05,.05,'Dark'); g.box(x,y-1.08,1.0,2.8,.05,.05,'Dark'); g.box(x,y-1.08,.55,2.8,.04,.04,'Dark')
    for k in range(6): g.box(x-1.38+k*.552,y-1.08,.05,.04,.04,1.0,'Dark')
    for k in range(9): g.box(x-1.0+k*.25,y-.72,.0-.34*(8-k)-.1,.25,.55,.04,'Dark')
SHOPC=['Green','Red','Dark','Wood','P1','P5','P7','White']
def shop(g,w,d,h,m,awn=True,market=False):
    """ground floor with shop windows you can look into; front is -Y"""
    n=max(1,round(w/3.6)); s=w/n; y=-d/2; c=R.choice(SHOPC); door=n//2
    g.box(0,d*.2,0,w-.6,d*.6-.4,h,'RoomDark'); g.box(0,y+1.6,0,w-.4,2.9,.05,'FloorWood'); g.box(0,y+1.6,h-.75,w-.4,2.9,.06,'White'); wall='WallCool' if R.random()<.35 else 'WallWarm'; g.box(0,y+d*.5-d*.3+.15-.1 if d<9 else y+3.0,0,w-.5,.08,h-.7,wall); yb=(y+d*.5-d*.3 if d<9 else y+2.95)
    for k in range(n+1): g.box(-w/2+.2+k*(w-.4)/n,y+.2,0,.4,.42,h,'Stone' if m!='Stone' else 'White')
    for k in range(n):
        x=-w/2+s*(k+.5)
        if k==door: g.box(x,y+.22,0,s-.4,.02,h-.75,'ShopPane'); g.box(x,y+.2,0,.07,.1,h-.75,c); g.box(x-.16,y+.12,1.0,.04,.07,.6,'Steel'); g.box(x+.16,y+.12,1.0,.04,.07,.6,'Steel')
        else: g.box(x,y+.22,.55,s-.4,.02,h-1.3,'ShopPane'); g.box(x,y+.2,0,s-.4,.2,.55,c); g.box(x,y+.2,.55,.06,.1,h-1.3,c)
        g.box(x,y+1.5,h-.83,s*.5,.16,.05,'LightStrip')
        for lv in range(4):                                   # shelves with products
            g.box(x,yb-.25,.35+lv*.5,s*.8,.3,.03,'Wood'); u=-s*.38
            while u<s*.36: q=R.uniform(.10,.30); g.box(x+u+q/2,yb-.28,.38+lv*.5,q*.9,.2,R.uniform(.18,.36),'P%d'%R.randrange(8)); u+=q+(.0 if R.random()<.8 else .2)
    g.box(0,y+.12,h-.75,w-.1,.42,.75,c)                       # sign band
    for sx in(-1,1): g.box(sx*(w/2-.34),y+1.75,.05,.04,2.9,h-.8,wall)
    for f,x in((2,-w/2+.15),(3,w/2-.15)): g.box(x,.2,0,.3,d-.4,h,m)
    g.box(0,d/2-.15,0,w,.3,h,m); g.box(0,0,h,w+.16,d+.16,.14,'Stone')
    if awn and R.random()<.6:
        a=R.choice(['AwnRed','AwnGreen','P1','P6']); k=int((w-.6)/.4); x0=-k*.2
        for i in range(k): q=[(x0+i*.4,y-.0,h-.8),(x0+i*.4+.4,y-.0,h-.8),(x0+i*.4+.4,y-1.35,h-1.2),(x0+i*.4,y-1.35,h-1.2)]; mm=a if i%2 else 'AwnWhite'; g.quads(q,[(0,3,2,1),(0,1,2,3)],mm); g.box(x0+i*.4+.2,y-1.35,h-1.42,.4,.03,.22,mm)
def roof_flat(g,w,d,m,trim='Stone',big=False):
    g.box(0,0,0,w+.5,d+.5,.22,trim); g.box(0,0,.22,w+.8,d+.8,.18,trim)
    for a in((0,-d/2,w+.2,.3),(0,d/2,w+.2,.3),(-w/2,0,.3,d),(w/2,0,.3,d)): g.box(a[0],a[1],.4,a[2],a[3],.7,m)
    g.box(0,0,.40,w-.2,d-.2,.04,'Concrete')
    for i in range(R.randint(1,3)): x,y=R.uniform(-w/3,w/3),R.uniform(-d/3,d/3); q=R.uniform(1.1,1.9); g.box(x,y,.44,q,q*.8,1.0,'Steel'); g.cyl((x,y,1.44),(x,y,1.52),q*.28,q*.28,'Dark',12)
    x=R.uniform(-w/4,w/4); g.box(x,d/4,.44,min(2.4,w*.3),min(2.6,d*.3),2.2,m)
    for i in range(3): x,y=R.uniform(-w/2.6,w/2.6),R.uniform(-d/2.6,d/2.6); g.cyl((x,y,.4),(x,y,R.uniform(1.0,1.8)),.08,.08,'Steel',6)
def curtain(g,w,d,h,gl,fin):
    g.box(0,0,0,w-6 if w>9 else w*.4,d-6 if d>9 else d*.4,h,'WallCool'); g.box(0,0,0,w-.3,d-.3,.2,'RoomDark'); g.box(0,0,h-.3,w-.3,d-.3,.3,'RoomDark')
    for side in range(4):
        L_=w if side<2 else d; n=max(3,round(L_/1.5)); s=L_/n; o=(d if side<2 else w)/2-.05; sg=-1 if side in(0,2) else 1
        def b(u,off,z,su,sd,sz,mm): g.box(u,sg*(o+off),z,su,sd,sz,mm) if side<2 else g.box(sg*(o+off),u,z,sd,su,sz,mm)
        for k in range(n):
            u=-L_/2+s*(k+.5); b(u,0,0,s-.06,.1,.6,'Spandrel'); b(u,0,.66,s-.06,.03,h-.72,gl)
            if R.random()<.28: q=R.uniform(.5,1.8); b(u,-.18,h-.3-q,s-.1,.03,q,'Curtain3')
            if k%2==0 and R.random()<.55: b(u+s/2,-1.4,h-.34,s*1.1,.2,.05,'OfficeLight')
        for k in range(0,n+1,fin): b(-L_/2+s*k,.10,0,.09,.30,h,'Steel')
    g.box(0,0,.58,w+.04,d+.04,.10,'Steel')
CACHE={}
def cached(key,fn):
    if key not in CACHE: g=Geo(); fn(g); CACHE[key]=g.mesh(' '.join(str(k) for k in key))
    return CACHE[key]
def building(name,crew,x,y,z,yaw,parts):
    e=D.objects.new(name,None); e.empty_display_size=.01; COL[crew].objects.link(e); e.location=(x,y,z); e.rotation_euler=(0,0,yaw)
    for me,pz in parts: o=D.objects.new(me.name,me); COL[crew].objects.link(o); o.parent=e; o.location=(0,0,pz)
    return e
q5=lambda v:round(v*2)/2
def apartment(w,d,fl,street,old):
    m=R.choice(['Stucco','Cream','Plaster','Terra','Brick','Cream','Stucco'] if old else ['Brick','Brick2','Plaster','Modern','Brick','Cream']); w=round(w,1); d=q5(d)-.1; trim='White' if m in('Terra','Cream') else 'Stone'; p=[]; z=0
    if street: g=Geo(); shop(g,w,d,4.0,m); p.append((g.mesh('Shop front'),0)); z=4.14; fl-=1
    nx=max(1,round(w/3.1)); wx=w/nx; fe=(not old) and fl>=3 and R.random()<.5
    for v in range(fl):
        def fn(g,v=v%2):
            walls(g,w,d,3.2,m,trim)
            for k in range(nx):
                if (k+v)%2==0 and not(fe and k==nx-1): balcony(g,-w/2+wx*(k+.5),-d/2,min(2.6,wx-.3))
            if fe: fire_escape(g,w/2-wx/2,-d/2)
        p.append((cached(('Floor',w,d,m,v%2,fe),fn),z)); z+=3.2
    g=Geo()
    if fl<=4 and (old or R.random()<.25): rh=min(max(d*.28,1.8),3.4); g.box(0,0,0,w+.3,d+.3,.15,trim); g.gable(w,d,rh,.15,R.choice(['Clay','Clay','Slate']),m); g.box(w*.25,d*.18,rh*.3,.6,.6,rh*.9+.6,'Brick2')
    else: roof_flat(g,w,d,m,trim)
    p.append((g.mesh('Roof'),z)); return p
def tower(w,d,x,y):
    core=max(0,1-math.hypot(x+40,y+10)/150); n=int(R.uniform(6,10)+R.uniform(3,14)*core); w=q5(w); d=q5(d); gl=R.choice(['GlassBlue','GlassBlue2','GlassGreen','GlassBlue']); fin=R.choice([1,2,2]); p=[]
    g=Geo(); g.box(0,0,0,w,d,.3,'Stone'); shop(g,w,d,5.2,'Stone',False); g.box(0,0,5.34,w+.3,d+.3,.5,'Stone'); p.append((g.mesh('Lobby'),0)); z=5.84
    for k in range(n): v=k%3; p.append((cached(('Glass',w,d,gl,fin,v),lambda g:curtain(g,w-.8,d-.8,3.4,gl,fin)),z)); z+=3.4
    if n>15 and w>8:
        g=Geo(); g.box(0,0,0,w-.4,d-.4,.4,'Steel'); p.append((g.mesh('Step'),z)); z+=.4; w2,d2=w*.66,d*.66
        for k in range(int(n*.28)): p.append((cached(('Glass top',w,d,gl,fin,k%2),lambda g:curtain(g,w2,d2,3.4,gl,fin)),z)); z+=3.4
        w,d=w2,d2
    g=Geo(); g.box(0,0,0,w-.6,d-.6,.4,'Steel'); g.box(0,-d/2+.4,.4,w-.9,.12,1.9,gl); g.box(0,d/2-.4,.4,w-.9,.12,1.9,gl); g.box(-w/2+.4,0,.4,.12,d-.9,1.9,gl); g.box(w/2-.4,0,.4,.12,d-.9,1.9,gl); g.box(0,-d/2+.32,2.2,w-.7,.1,.14,R.choice(['NeonBlue','NeonPink','Lamp'])); g.box(0,0,.4,w*.45,d*.4,2.6,'Steel'); g.cyl((w*.15,0,3),(w*.15,0,3+R.uniform(5,11)),.14,.04,'Steel',6); p.append((g.mesh('Crown'),z)); return p
def house(w,d,h):
    m=R.choice(['Stucco','Cream','Brick','Plaster','Terra','Modern']); g=Geo(); fl=2 if h>5 else 1; w=round(w,1); d=round(d,1); g.box(0,0,-.6,w+.2,d+.2,.75,'Stone')
    parts=[(g.mesh('Footing'),0)]
    for k in range(fl): parts.append((cached(('House floor',q5(w),q5(d),m,k,R.randrange(2)),lambda g:walls(g,q5(w),q5(d),3.1,m,'White')),.15+k*3.1))
    g=Geo(); w,d=q5(w),q5(d); g.gable(w,d,2.3,0,R.choice(['Clay','Slate','Slate','Clay']),m,.55); g.box(w*.28,d*.15,.6,.7,.7,2.5,'Brick2'); parts.append((g.mesh('House roof'),.15+fl*3.1))
    g=Geo(); g.box(0,-d/2-.85,0,3.0,1.7,.15,'Concrete'); g.box(0,-d/2-.02,.15,1.15,.12,2.2,'White'); g.box(0,-d/2-.07,.2,.95,.08,2.05,R.choice(['Red','Green','Wood','P1'])); g.box(0,-d/2-.85,2.6,3.2,1.9,.14,'White')
    for s in(-1,1): g.box(s*1.4,-d/2-1.6,.15,.13,.13,2.45,'White')
    g.box(.75,-d/2-.1,1.9,.12,.12,.22,'Lamp'); parts.append((g.mesh('Porch'),0)); return parts
def garage(w,d,h): 
    def fn(g): g.box(0,0,-.5,w,d,h+.5,'Stucco'); g.gable(w,d,1.0,h,'Slate','Stucco',.25)
    return [(cached(('Garage',q5(w),q5(d)),fn),0)]
def warehouse(w,d,h):
    g=Geo(); m=R.choice(['Corrugated','Corrugated2','Corrugated']); g.box(0,0,-.5,w,d,1.6,'Concrete'); g.box(0,0,1.1,w-.1,d-.1,h-1.1,m); n=int(w/1.0)
    for k in range(n+1):
        for s in(-1,1): g.box(-w/2+k*w/n,s*(d/2),1.1,.12,.10,h-1.1,m)
    for k in range(int(d)+1):
        for s in(-1,1): g.box(s*(w/2),-d/2+k*d/int(d),1.1,.10,.12,h-1.1,m)
    g.gable(w,d,d*.13,h,'Corrugated',m,.4)
    for x in(-w*.27,w*.27):
        g.box(x,-d/2-.1,0,5.2,.2,5.0,'Dark')
        for k in range(12): g.box(x,-d/2-.21,.1+k*.4,4.9,.06,.34,'Steel')
        g.box(x,-d/2-.7,5.2,5.6,1.2,.14,'Steel'); g.box(x,-d/2-.5,5.6,.4,.5,.18,'Lamp')
    for k in range(int(w/4)): g.box(-w/2+2+k*4,-d/2-.06,h-1.7,2.6,.1,.9,'GlassDark')
    return [(g.mesh('Warehouse'),0)]
def beach(w,d,h):
    g=Geo(); m=R.choice(['Stucco','Cream','Terra','White']); shop(g,w,d,3.9,m); p=[(g.mesh('Beach shop'),0)]; z=4.04
    if h>5: p.append((cached(('Beach floor',q5(w),q5(d),m),lambda g:(walls(g,w,d,3.1,m,'White'),[balcony(g,x,-d/2,2.6) for x in(-w*.25,w*.25)])),z)); z+=3.1
    g=Geo(); roof_flat(g,w,d,m,'White'); p.append((g.mesh('Beach roof'),z)); return p
def civic(w,d,h,i):
    """bank, police station, hospital and the mission buildings"""
    p=[]
    if i==0:
        g=Geo(); g.box(0,-.6,0,w+1,d+2.4,.6,'Stone'); g.box(0,.6,.6,w-.6,d-2.0,9.4,'RoomDark'); walls_=Geo()
        for k in range(6): x=-w/2+1+k*(w-2)/5; g.cyl((x,-d/2,.6),(x,-d/2,8.2),.55,.48,'Stone',18); g.box(x,-d/2,.6,1.4,1.4,.35,'Stone'); g.box(x,-d/2,8.1,1.35,1.35,.35,'Stone')
        g.box(0,-d/2+1.9,.6,w-1.4,.4,7.9,'Stone')
        for k in range(5): x=-w/2+1+(k+.5)*(w-2)/5; g.box(x,-d/2+1.66,1.0 if k!=2 else .6,1.9,.05,5.4,'ShopLit' if k!=2 else 'GlassDark'); g.box(x,-d/2+1.6,6.3,2.2,.3,.3,'White')
        for s in(-1,1): g.box(s*(w/2-.2),.8,.6,.4,d-2,7.9,'Stone')
        g.box(0,d/2-.2,.6,w,.4,7.9,'Stone'); g.box(0,-.3,8.45,w+.8,d+1.4,1.7,'Stone'); g.box(0,-.3,10.15,w+1.4,d+2.0,.35,'Stone'); g.gable(w+.6,d+1.2,2.6,10.5,'Slate','Stone',.3); return [(g.mesh('Bank'),0)]
    m={1:'Modern',2:'White',3:'Brick2',4:'Corrugated2',5:'Brick',6:'Cream'}.get(i,'Stucco'); n=max(1,round(h/3.6)); g=Geo()
    if i in(3,4):
        g.box(0,0,0,w,d,h,m); 
        for x in(-w*.25,w*.25): 
            g.box(x,-d/2-.06,0,w*.36,.14,4.2,'Dark')
            for k in range(10): g.box(x,-d/2-.14,.1+k*.41,w*.34,.05,.35,'Steel')
        g.box(0,-d/2-.1,4.5,w,.3,1.3,'Dark'); p=[(g.mesh('Workshop'),0)]; g=Geo(); roof_flat(g,w,d,m); return p+[(g.mesh('Roof'),h)]
    if i==6: return house(w,d,h)
    shop(g,w,d,4.2,m,False); p.append((g.mesh('Entrance'),0)); z=4.34
    for k in range(n-1): p.append((cached(('Civic',i,k%2),lambda g:walls(g,w,d,3.5,m,'White')),z)); z+=3.5
    g=Geo(); roof_flat(g,w,d,m,'White'); p.append((g.mesh('Roof'),z)); return p
RS=[]
for kind,w,sw,ta,tb,br,pts,nm in MAP['r']:
    Q=np.array(pts)
    for a,b in zip(Q,Q[1:]):
        n=max(1,int(np.linalg.norm(b-a)/2))
        for i in range(n): q=a+(b-a)*i/n; RS.append((q[0],q[1],w/2+sw+.3))
RS=np.array(RS); FP=[]
def foot(x,y,yaw,w,d,n=5): u,v=np.meshgrid(np.linspace(-w/2,w/2,n),np.linspace(-d/2,d/2,n)); c,s_=math.cos(yaw),math.sin(yaw); return np.column_stack([x+(u*c-v*s_).ravel(),y+(u*s_+v*c).ravel()])
for k,x,y,z,yaw,w,d,h,st_,old in MAP['b']: FP.append(foot(x,y,yaw,w+1,d+1))
BP=np.concatenate(FP); extra=[]
for kind,w,sw,ta,tb,br,pts,nm in MAP['r']:
    if kind in('highway','alley') or any(br): continue
    Q=np.array(pts); S_=np.concatenate([[0],np.cumsum(np.linalg.norm(np.diff(Q[:,:2],axis=0),axis=1))]); t=8
    while t<S_[-1]-8:
        p=np.array([np.interp(t,S_,Q[:,i]) for i in range(3)]); q=np.array([np.interp(t+.5,S_,Q[:,i]) for i in range(3)]); dr=(q-p)[:2]; dr/=max(np.linalg.norm(dr),1e-6); t+=3
        for s_ in(-1,1):
            nn=np.array((dr[1],-dr[0]))*s_; W_,D_=R.choice(((16,13),(12,12),(20,14),(9,11)) if abs(p[0]+30)<75 else ((8,10),(12,11)))
            c=p[:2]+nn*(w/2+sw+1+D_/2); dd=district(c[0],c[1])
            if dd not in(0,1) or (-44<c[0]<22 and 56<-c[1]<114): continue
            yaw=math.atan2(-nn[0],nn[1]); F_=foot(c[0],c[1],yaw,W_,D_)
            if ((F_[:,None]-BP[None])**2).sum(-1).min()<3.4 or ((((F_[:,None]-RS[None,:,:2])**2).sum(-1))<RS[None,:,2]**2).any(): continue
            core=max(0,1-math.hypot(c[0]+40,c[1]+10)/110); tw=dd==0 and core>.35 and R.random()<.55 and W_>=12
            extra.append(['tower' if tw else 'apt',float(c[0]),float(c[1]),float(p[2])-.02,yaw,W_,D_,(R.randint(4,8) if dd==0 else R.randint(2,4))*3.2,1,int(dd==1)]); BP=np.concatenate([BP,foot(c[0],c[1],yaw,W_+1,D_+1)])
print('EXTRA BUILDINGS',len(extra)); MAP['b']+=extra
tall=[]; ci=0; TOPS=[]
for k,x,y,z,yaw,w,d,h,st_,old in MAP['b']:
    dd=district(x,y); crew=CREW_OF[dd]
    if k=='tower': p=tower(w,d,x,y); n='Tower'; tall.append((x,y))
    elif k=='apt': p=apartment(w,d,max(1,round(h/3.2)),st_,old); n='Apartments' if not old else 'Old Town house'
    elif k=='house': p=house(w,d,h); n='House'
    elif abs(w-3.2)<.05: p=garage(w,d,h); n='Garage'
    elif ci<7: p=civic(w,d,h,ci); n=['Bank','Police station','Hospital',"Rosa's Garage",'Spray Shack','Bullseye Arms','Safehouse'][ci]; ci+=1
    elif w>15: p=warehouse(w,d,h); n='Warehouse'
    else: p=beach(w,d,h); n='Beach shop'
    e=building(n,crew,x,y,z,yaw,p); JOBS[crew].append((e,Vector((x,y,z)),'drop'))
# ------------------------------------------------ land, sea and hills
H=np.array(MAP['h'],np.float32); x0,z0,st4=MAP['h0']; nz,nx_=H.shape; gx=x0+np.arange(nx_)*st4; gz=z0+np.arange(nz)*st4
rp=[]
for kind,w,sw,ta,tb,br,pts,nm in MAP['r']:
    P_=np.array(pts); 
    for a,b in zip(P_,P_[1:]):
        n=max(1,int(np.linalg.norm(b-a)/2)); 
        for i in range(n): q=a+(b-a)*i/n; rp.append((q[0],q[1],q[2],w/2+sw+2.2))
rp=np.array(rp,np.float32); XX,ZZ=np.meshgrid(gx,gz); V=np.stack([XX,-ZZ,H],-1).reshape(-1,3).astype(np.float32); br_=[any(r[5]) for r in MAP['r']]
low=np.zeros(len(V),bool)
for i in range(0,len(rp),400):
    s_=rp[i:i+400]; dx=V[:,None,0]-s_[None,:,0]; dy=V[:,None,1]-s_[None,:,1]; low|=((dx*dx+dy*dy)<s_[None,:,3]**2).any(1)
V[low,2]-=.16
idx=np.arange(nz*nx_).reshape(nz,nx_); F=np.stack([idx[1:,:-1],idx[1:,1:],idx[:-1,1:],idx[:-1,:-1]],-1).reshape(-1,4); cen=V[F].mean(1); g=Geo(); names=['Pavement','Grass','Sand','Concrete','Hill']; [g.mi(n) for n in names]
def ground(c):
    d_=district(c[0],c[1]); 
    if c[2]<-.4: return 2
    if d_==3: return 2 if -c[1]>151 else 0
    if d_==2: return 3
    if d_==5: return 1
    if d_==4: return 4 if c[2]>2.2 else 1
    return 0
mi=np.array([ground(c) for c in cen],np.int32); uv=V[F][:,:,:2].reshape(-1,2); land=D.objects.new('Land',tomesh('Land',V,F,mi,uv,np.ones(len(F),bool),names)); COL['Land'].objects.link(land)
# hills around the city, sea to the south
OUT={}
def outer():
    s_=40; xs=np.arange(-1600,1601,s_); ys=np.arange(-560,1601,s_); X,Y=np.meshgrid(xs,ys); dx=np.maximum(np.abs(X)-296,0); dy=np.maximum(Y-268,0); dd=np.hypot(dx,dy); hh=(np.sin(X*.0061+1)*np.cos(Y*.0053)+np.sin(X*.013+Y*.009)*.5+np.sin(X*.027-Y*.021)*.22+1.15); k=np.clip(dd/420,0,1)**1.3; Z=hh*62*k+np.clip(dd/40,0,1)*1.0
    sea=np.clip((-Y-150)/90,0,1); Z=Z*(1-sea)-14*sea; i_=(np.abs(X)<300)&(Y<272); Z[i_&(Y>-200)]=-.7; Z[(np.abs(X)<250)&(Y<230)&(Y>-268)]=-9; OUT['Z']=Z; OUT['xs']=xs; OUT['ys']=ys
    v=np.stack([X,Y,Z],-1).reshape(-1,3); a,b=X.shape; i=np.arange(a*b).reshape(a,b); f=np.stack([i[:-1,:-1],i[:-1,1:],i[1:,1:],i[1:,:-1]],-1).reshape(-1,4); o=D.objects.new('Hills',tomesh('Hills',v.astype(np.float32),f,np.zeros(len(f)),v[f][:,:,:2].reshape(-1,2),np.ones(len(f),bool),['Hill'])); COL['Land'].objects.link(o)
outer(); g=Geo(); g.quads([(-4000,-4000,-1.2),(4000,-4000,-1.2),(4000,600,-1.2),(-4000,600,-1.2)],[(0,1,2,3)],'Water'); o=D.objects.new('Sea and river',g.mesh('Sea')); COL['Land'].objects.link(o)
# ------------------------------------------------ roads
RG={c[0]:Geo() for c in CREWS}; LANES=[]
def strip(g,P_,S,o0,o1,up,m,k=0):
    """flat ribbon along the road between two side offsets"""
    d=np.gradient(P_[:,:2],axis=0); d/=np.maximum(np.linalg.norm(d,axis=1),1e-6)[:,None]; r=np.stack([d[:,1],-d[:,0]],1); a=np.column_stack([P_[:,:2]+r*o0,P_[:,2]+up]); b=np.column_stack([P_[:,:2]+r*o1,P_[:,2]+up]); n=len(P_); v=np.vstack([a,b]); f=[(i,n+i,n+i+1,i+1) for i in range(n-1)]; u=[((o0,S[i]),(o1,S[i]),(o1,S[i+1]),(o0,S[i+1])) for i in range(n-1)]; g.quads(v,f,m,u)
def face(g,P_,S,o,z0_,z1_,m,flip):
    d=np.gradient(P_[:,:2],axis=0); d/=np.maximum(np.linalg.norm(d,axis=1),1e-6)[:,None]; r=np.stack([d[:,1],-d[:,0]],1); q=P_[:,:2]+r*o; n=len(P_); v=np.vstack([np.column_stack([q,P_[:,2]+z0_]),np.column_stack([q,P_[:,2]+z1_])]); f=[(i,i+1,n+i+1,n+i) if not flip else (i+1,i,n+i,n+i+1) for i in range(n-1)]; u=[((S[i],0),(S[i+1],0),(S[i+1],z1_-z0_),(S[i],z1_-z0_)) for i in range(n-1)]; g.quads(v,f,m,u)
def cutp(P_,S,a,b):
    if b-a<.5: return None,None
    s_=np.unique(np.concatenate([[a],S[(S>a+.05)&(S<b-.05)],[b]])); return np.column_stack([np.interp(s_,S,P_[:,i]) for i in range(3)]),s_
for ri,(kind,w,sw,ta,tb,br,pts,nm) in enumerate(MAP['r']):
    P_=np.array(pts,float); S=np.concatenate([[0],np.cumsum(np.linalg.norm(np.diff(P_[:,:2],axis=0),axis=1))]); L_=S[-1]; mid=P_[len(P_)//2]; g=RG[CREW_OF[district(mid[0],mid[1])]]; e=ri*.00025; strip(g,P_,S,-w/2,w/2,e,'Asphalt')
    for q in(P_[0],P_[-1]):                                    # fill the corners of junctions
        n=12; r=w/2; v=[(q[0]+math.cos(2*math.pi*i/n)*r,q[1]+math.sin(2*math.pi*i/n)*r,q[2]+e-.0001) for i in range(n)]; g.quads(v,[(0,2*i+1,2*i+2,2*i+3) for i in range((n-2)//2)],'Asphalt')
    A,SA=cutp(P_,S,max(ta,0),L_-max(tb,0))
    if A is None: continue
    if sw>0:
        for s in(-1,1):
            strip(g,A,SA,*((w/2,w/2+sw) if s>0 else (-w/2-sw,-w/2)),.115+e,'Pavement'); strip(g,A,SA,*((w/2-.02,w/2+.2) if s>0 else (-w/2-.2,-w/2+.02)),.122+e,'Stone'); face(g,A,SA,s*(w/2-.02),-.05,.122+e,'Stone',s<0); face(g,A,SA,s*(w/2+sw),-.6,.12,'Stone',s>0)
    if kind!='alley':
        t=SA[0]+1.5
        while t<SA[-1]-3:                                      # dashed centre line
            Q,SQ=cutp(P_,S,t,min(t+2.2,SA[-1])); t+=6
            if Q is not None: strip(g,Q,SQ,-.07,.07,e+.005,'LineY' if kind!='highway' else 'Line')
        if kind in('highway','avenue'):
            for s in(-1,1): strip(g,A,SA,s*(w/2-.45)-.06,s*(w/2-.45)+.06,e+.004,'Line')
    for i in range(len(br)-1 if len(br)<=len(P_) else len(P_)-1):                                       # bridges
        if br[i] and i+1<len(P_):
            Q=P_[i:i+2]; SQ=S[i:i+2]
            for s in(-1,1): o=s*(w/2+sw+.15); face(g,Q,SQ,o,-1.1,1.0,'Concrete',s>0); face(g,Q,SQ,o-s*.25,.0,1.0,'Concrete',s<0); strip(g,Q,SQ,min(o,o-s*.25),max(o,o-s*.25),1.0,'Stone')
            strip(g,Q[::-1],SQ,-(w/2+sw+.15),(w/2+sw+.15),-1.1,'Concrete')
            if i%4==0: g.cyl((Q[0][0],Q[0][1],-5),(Q[0][0],Q[0][1],Q[0][2]-1.1),1.0,1.0,'Concrete',12)
    LANES.append((kind,w,P_,S,ta,tb))
for k,g in RG.items():
    if g.V: o=D.objects.new('Roads '+k,g.mesh('Roads '+k)); COL[k].objects.link(o); JOBS[k].insert(0,(o,Vector((0,0,0)),'rise'))
# ------------------------------------------------ small things: one merged mesh per kind of area
def P_(fn): g=Geo(); fn(g); return g
def lampc(g):
    g.cyl((0,0,0),(0,0,5.8),.14,.09,'Dark',8)
    for k in range(5): a,b=k/5*math.pi/2,(k+1)/5*math.pi/2; f=lambda a:(0,-(1.4-math.cos(a)*1.4),5.8+math.sin(a)*1.4); g.cyl(f(a),f(b),.08,.08,'Dark',7,False)
    g.box(0,-1.95,7.1,.4,.8,.12,'Dark')
def bench_(g):
    for y in(-.18,-.05,.08): g.box(0,y,.36,1.5,.10,.04,'Wood')
    for k in range(3): g.box(0,.2,.5+.12*k,1.5,.04,.09,'Wood')
    for x in(-.62,.62): g.box(x,.02,0,.06,.42,.37,'Dark'); g.box(x,.22,.36,.05,.05,.45,'Dark')
def umb(g):
    for i in range(8): a,b=i*math.pi/4,(i+1)*math.pi/4; g.quads([(math.cos(a)*1.3,math.sin(a)*1.3,-.25),(math.cos(b)*1.3,math.sin(b)*1.3,-.25),(0,0,.25),(0,0,.25)],[(0,1,2,3),(3,2,1,0)],['AwnRed','AwnWhite'][i%2])
def cont(m):
    def f(g):
        g.box(0,0,-1.3,6.1,2.44,2.6,m)
        for k in range(20): 
            for s in(-1,1): g.box(-2.9+k*.305,s*1.23,-1.2,.12,.06,2.4,m)
    return f
def hydr(g): g.cyl((0,0,0),(0,0,.62),.14,.12,'Red',10); g.cyl((0,0,.62),(0,0,.76),.13,.03,'Red',10); g.cyl((-.21,0,.42),(.21,0,.42),.06,.06,'Yellow',8)
bx=lambda sx,sy,sz,m:(lambda g:g.box(0,0,-sz/2,sx,sy,sz,m)); cy=lambda r1,r0,h,m,n=8:(lambda g:g.cyl((0,0,-h/2),(0,0,h/2),r0,r1,m,n))
def head(g): g.box(0,0,-.575,.4,.3,1.15,'Dark'); g.box(0,-.17,.5,.42,.2,.04,'Dark')
PROP={'lamp_curved':lampc,'lamp_pole':cy(.09,.14,7.2,'Dark'),'lamp_arm':bx(.12,2,.12,'Dark'),'lamp_bulb':bx(.45,.8,.15,'Lamp'),'signal_pole':cy(.11,.15,5.5,'Dark'),'signal_arm':bx(.12,1,.12,'Dark'),'signal_head':head,'g0_green':bx(.2,.05,.2,'GreenLight'),'g1_red':bx(.2,.05,.2,'NeonPink'),'sign_pole':cy(.05,.05,2.5,'Steel',6),'street_blade':bx(1.9,.05,.28,'Green'),'zebra_worn':bx(.6,2.6,.012,'Line'),'stopline':bx(3.6,.4,.012,'Line'),'picket':bx(.09,.04,.9,'Picket'),'picket_rail':bx(1,.05,.07,'Picket'),'mailbox_post':bx(.08,.08,1.1,'Wood'),'mailbox':bx(.25,.5,.25,'P1'),'guard_rail':bx(.08,1,.3,'Steel'),'guard_post':bx(.1,.1,.8,'Steel'),'rail_post':bx(.08,.08,1,'White'),'pier_post':cy(.2,.2,6,'Deck'),'pole':cy(.11,.15,8.6,'Bark',8),'crossarm':bx(2,.12,.12,'Wood'),'garage_door':lambda g:[g.box(0,0,-1.1+k*.55,2.6,.07,.52,'White') for k in range(4)],'bin_hq':cy(.0001,.0001,.001,'Dark'),'bench_hq':bench_,'hydrant_hq':hydr,'tree_pit_edge':bx(1.7,.1,.06,'Stone'),'tree_pit':bx(1.5,1.5,.03,'RoomDark'),'umbrella':umb,'umbrella_pole':cy(.03,.03,2.2,'White',6),'towel':bx(.9,1.8,.03,'P6'),'bollard':cy(.25,.3,.7,'Dark'),'barrier':bx(2.4,.3,1,'P6'),'fence_post':bx(.08,.08,2,'Steel'),'fence_rail':bx(1,.06,.06,'Steel'),'water_tank':lambda g:(g.cyl((0,0,-1.3),(0,0,1.3),1.1,1.1,'Wood',16),g.cyl((0,0,1.3),(0,0,2.1),1.25,.08,'Dark',16)),'bench_seat':bx(1.8,.5,.08,'Deck'),'planter':lambda g:(g.box(0,0,0,1.2,.6,.55,'Wood'),g.leaves((0,0,.8),(.6,.35,.35),160,.12,'Leaf',3)),'hedge':lambda g:(g.box(0,0,-.5,.98,.7,.85,'RoomDark'),g.leaves((0,0,0),(.60,.50,.55),330,.09,'Leaf',5)),'tyre':cy(.35,.35,.22,'Dark',12),'manhole':lambda g:(g.cyl((0,0,0),(0,0,.02),.4,.4,'Dark',16),),'stop_sign':lambda g:(g.cyl((0,0,-.02),(0,0,.02),.4,.4,'Red',8),),'utility_box':lambda g:g.box(0,0,0,.7,.45,1.2,'Green'),'trashbag':lambda g:g.box(0,0,0,.01,.01,.01,'Dark')}
PROP['bin_hq']=lambda g:(g.cyl((0,0,0),(0,0,.85),.26,.30,'Steel',12),g.cyl((0,0,.85),(0,0,.95),.32,.12,'Steel',12))
CG=np.array(((1,0,0),(0,0,-1),(0,1,0)),float)                  # game axes to Blender axes
SMALL={c[0]:{} for c in CREWS}
def bake(key,rows,fn):
    g=P_(fn); v,f,mi,uv,sm=g.arrays(); T=np.array([r[:12] for r in rows],float); B=T[:,:9].reshape(-1,3,3).transpose(0,2,1); Mx=CG@B@CG.T; O=T[:,9:]@CG.T; cr=[CREW_OF[district(o[0],o[1])] for o in O]
    for c in set(cr):
        k=[i for i,q in enumerate(cr) if q==c]; n=len(k); vv=(np.einsum('nij,vj->nvi',Mx[k],v)+O[k][:,None]).reshape(-1,3); ff=(f[None]+(np.arange(n)*len(v))[:,None,None]).reshape(-1,4); SMALL[c].setdefault(key,[]).append((vv,ff,np.tile(mi,n),np.tile(uv,(n,1)),np.tile(sm,n),g.mats))
for key,rows in MAP['p'].items():
    if key=='container':
        for i in range(6): bake(key,rows[i::6],cont('Box%d'%i))
    elif key in PROP: bake(key,rows,PROP[key])
def merge(lst,name):
    mats=[]; V_=[];F_=[];MI_=[];U_=[];S_=[]; n=0
    for v,f,mi,uv,sm,mm in lst:
        lut=[]
        for m in mm:
            if m not in mats: mats.append(m)
            lut.append(mats.index(m))
        V_.append(v); F_.append(f+n); n+=len(v); MI_.append(np.array(lut)[mi]); U_.append(uv); S_.append(sm)
    return tomesh(name,np.concatenate(V_),np.concatenate(F_),np.concatenate(MI_),np.concatenate(U_),np.concatenate(S_),mats)
GROUPS=(('Street lights and signals',('lamp','signal','g0','g1','sign','street','stop_','pole','cross')),('Crossings and lines',('zebra','stopline','manhole')),('Street furniture and fences',('',)))
for c,dct in SMALL.items():
    left=dict(dct)
    for nm,pre in GROUPS:
        ks=[k for k in left if k.startswith(pre)]; lst=sum((left.pop(k) for k in ks),[])
        if lst: o=D.objects.new(nm,merge(lst,nm)); COL[c].objects.link(o); JOBS[c].append((o,Vector((0,0,0)),'rise'))
# ------------------------------------------------ trees: one model placed many times
def street_tree(seed):
    def f(g):
        r=np.random.default_rng(seed); g.cyl((0,0,0),(.08,0,2.4),.16,.10,'Bark',9,False)
        for k in range(6): g.cyl((.08,0,2.2),(r.uniform(-1.1,1.1),r.uniform(-1.1,1.1),r.uniform(3.4,4.5)),.06,.015,'Bark',5,False)
        for k in range(9): g.leaves((r.uniform(-1.05,1.05),r.uniform(-1.05,1.05),r.uniform(3.2,4.9)),(r.uniform(.8,1.2),r.uniform(.8,1.2),r.uniform(.6,.95)),210,.20,'Leaf',seed*50+k)
    return f
def hill_tree(seed):
    def f(g):
        r=np.random.default_rng(seed); g.cyl((0,0,0),(0,0,2.4),.18,.12,'Bark',5,False)
        for k in range(5): g.leaves((r.uniform(-.9,.9),r.uniform(-.9,.9),r.uniform(2.9,4.7)),(1.15,1.15,.85),15,.72,'Leaf',seed*70+k)
    return f
def palm(seed):
    def f(g):
        r=np.random.default_rng(seed); p=np.array((0,0,0.)); lean=r.uniform(-.5,.5,2)
        for k in range(8): q=np.array((lean[0]*(k+1)**2/22,lean[1]*(k+1)**2/22,(k+1)*1.35)); g.cyl(p,q,.22-.012*k,.21-.012*k,'Bark',8,False); p=q
        for i in range(17):
            a=i*2.4; el=r.uniform(-.1,.75); pv=p.copy(); dr=np.array((math.cos(a)*math.cos(el),math.sin(a)*math.cos(el),math.sin(el))); sd=np.array((-math.sin(a),math.cos(a),0))
            for s in range(6):
                q=pv+dr*.62; dr=dr+np.array((0,0,-.20)); dr/=np.linalg.norm(dr); w0,w1=.55*(1-abs(s-1.5)/6),.55*(1-abs(s-.5)/6) if s<5 else .05; dn=np.array((0,0,-.16))
                for e in(-1,1): g.quads([pv,pv+sd*e*w0+dn,q+sd*e*w1+dn,q],[(0,1,2,3)],'Leaf',None,True)
                pv=q
    return f
def scatter_trees(key,fn,crewname,seeds):
    rows=MAP['p'].get(key,[])
    if not rows: return
    T=np.array([r[:12] for r in rows],float); by={}
    for t in T: by.setdefault(CREW_OF[district(t[9],-t[11])],[]).append(t)
    me=P_(fn(seeds)).mesh(crewname)
    for c,ts in by.items():
        ts=np.array(ts); s=np.linalg.norm(ts[:,:3],axis=1); a=np.array([R.uniform(0,6.28) for _ in s]); O=np.column_stack([ts[:,9],-ts[:,11],ts[:,10]]); h=s/2; ca,sa=np.cos(a)*h,np.sin(a)*h; q=np.stack([np.column_stack([-ca+sa,-sa-ca]),np.column_stack([ca+sa,sa-ca]),np.column_stack([ca-sa,sa+ca]),np.column_stack([-ca-sa,-sa+ca])],1); v=np.concatenate([q+O[:,None,:2],np.repeat(O[:,None,2:],4,1)],-1).reshape(-1,3)
        pm=D.meshes.new(crewname+' places'); pm.from_pydata(v.tolist(),[],np.arange(len(v)).reshape(-1,4).tolist()); po=D.objects.new(crewname+'s',pm); COL[c].objects.link(po); po.instance_type='FACES'; po.use_instance_faces_scale=True; po.instance_faces_scale=1; po.show_instancer_for_viewport=False; po.show_instancer_for_render=False
        ch=D.objects.new(crewname,me); COL[c].objects.link(ch); ch.parent=po; JOBS[c].append((po,Vector((0,0,0)),'rise'))
for _ in range(5200):
    x=R.uniform(-900,900); y=R.uniform(-120,1000); 
    if (abs(x)<310 and y<285) or R.random()<max(0,math.hypot(max(abs(x)-300,0),max(y-270,0))-250)/700: continue
    i=min(int((x-OUT['xs'][0])/40),len(OUT['xs'])-2); j=min(int((y-OUT['ys'][0])/40),len(OUT['ys'])-2); u=(x-OUT['xs'][i])/40; v=(y-OUT['ys'][j])/40; Z=OUT['Z']; z=(Z[j,i]*(1-u)+Z[j,i+1]*u)*(1-v)+(Z[j+1,i]*(1-u)+Z[j+1,i+1]*u)*v
    if z<.6: continue
    q=R.uniform(1.0,1.9); MAP['p']['hill_tree%d'%R.randrange(3)].append([q,0,0,0,q,0,0,0,q,x,z-.3,-y,'ffffff'])
for i in range(3): scatter_trees('tree_hq%d'%i,street_tree,'Street tree',i+1); scatter_trees('hill_tree%d'%i,hill_tree,'Hill tree',i+1); scatter_trees('palm_hq%d'%i,palm,'Palm tree',i+1)
# ------------------------------------------------ signs with the real shop names
SG={c[0]:[] for c in CREWS}
def sign(txt,x,y,z,yaw,size,m):
    cu=D.curves.new('t','FONT'); cu.body=txt; cu.size=size; cu.extrude=.03; cu.resolution_u=2; cu.align_x='CENTER'; cu.align_y='CENTER'; o=D.objects.new('t',cu); sc.collection.objects.link(o); o.matrix_world=Matrix.Translation((x,y,z))@Matrix.Rotation(yaw,4,'Z')@Matrix.Rotation(math.pi/2,4,'X'); cu.materials.append(M[m]); SG[CREW_OF[district(x,y)]].append(o)
for t,x,y,z,yaw,size in MAP['l']:
    if abs(size-.768)<.02: sign(t,x+math.sin(yaw)*.02,y-math.cos(yaw)*.02,z-.72,yaw,.40,R.choice(['Lamp','White','NeonPink','NeonBlue','White','Lamp']))
    elif size>.9 and z<60: sign(t,x+math.sin(yaw)*.35,y-math.cos(yaw)*.35,z,yaw,size*.72,'Lamp' if size<1.4 else 'White')
for c,os_ in SG.items():
    if not os_: continue
    bpy.context.view_layer.update(); dg=C.evaluated_depsgraph_get(); lst=[]
    import bmesh
    bm=bmesh.new(); mats=[]
    for o in os_:
        me=D.meshes.new_from_object(o.evaluated_get(dg)); me.transform(o.matrix_world); k=o.data.materials[0].name
        if k not in mats: mats.append(k)
        me.polygons.foreach_set('material_index',[mats.index(k)]*len(me.polygons)); bm.from_mesh(me); D.meshes.remove(me)
    me=D.meshes.new('Signs'); bm.to_mesh(me); bm.free()
    for k in mats: me.materials.append(D.materials[k])
    o=D.objects.new('Shop signs',me); COL[c].objects.link(o); JOBS[c].append((o,Vector((0,0,0)),'rise'))
    for q in os_: cu=q.data; D.objects.remove(q); D.curves.remove(cu)
# ------------------------------------------------ traffic with our own cars
CARP=globals().get('CARS') or os.path.join(os.path.dirname(HERE),'models','cars'); kinds=[]
for f,cols in(('sedan.glb',((.45,.02,.025),(.55,.56,.58),(.03,.06,.16),(.02,.02,.022),(.62,.60,.54))),('suv.glb',((.03,.10,.06),(.70,.70,.68),(.03,.03,.035),(.16,.05,.03))),('sports.glb',((.62,.17,.01),(.65,.45,.02),(.02,.10,.35))),('police.glb',(None,))):
    fp=os.path.join(CARP,f)
    if not os.path.exists(fp): continue
    try:
        bf=set(D.objects); bpy.ops.import_scene.gltf(filepath=fp); new=[o for o in D.objects if o not in bf]; ms=[o for o in new if o.type=='MESH']; bpy.ops.object.select_all(action='DESELECT')
        for o in ms: o.select_set(True)
        C.view_layer.objects.active=ms[0]; bpy.ops.object.parent_clear(type='CLEAR_KEEP_TRANSFORM'); bpy.ops.object.make_single_user(object=True,obdata=True); bpy.ops.object.join(); o=C.view_layer.objects.active; bpy.ops.object.transform_apply(location=True,rotation=True,scale=True); md=o.modifiers.new('d','DECIMATE'); md.ratio=.34; dg=C.evaluated_depsgraph_get(); me=D.meshes.new_from_object(o.evaluated_get(dg))
        for x in new:
            try: D.objects.remove(x)
            except ReferenceError: pass
        for ci_,c in enumerate(cols):
            m2=me.copy(); m2.name=f[:-4]+' %d'%ci_
            if c:
                for i,mm in enumerate(m2.materials):
                    if mm and mm.name.split('.')[0]=='Paint':
                        n=mm.copy(); n.name='Paint '+m2.name; b=next(x for x in n.node_tree.nodes if x.type=='BSDF_PRINCIPLED'); b.inputs['Base Color'].default_value=(*c,1); m2.materials[i]=n
            kinds.append((m2,.5 if f=='police.glb' else 1))
    except Exception: traceback.print_exc()
if kinds:
    for kind,w,P2,S,ta,tb in LANES:
        if kind=='alley': continue
        t=ta+R.uniform(2,12)
        while t<S[-1]-tb-6:
            for s in(-1,1):
                if R.random()>.36: continue
                lane={'highway':[2.0,5.6],'avenue':[1.7,4.7],'road':[2.4],'street':[2.2]}[kind]; off=R.choice(lane); u=min(t+R.uniform(0,6),S[-1]-.2); p=np.array([np.interp(u,S,P2[:,i]) for i in range(3)]); q=np.array([np.interp(min(u+1,S[-1]),S,P2[:,i]) for i in range(3)]); d=q-p; L2=np.linalg.norm(d[:2])
                if L2<.1: continue
                d/=L2; d=d*s; r=(d[1],-d[0]); m2=R.choices([k[0] for k in kinds],[k[1] for k in kinds])[0]; x,y=p[0]+r[0]*off,p[1]+r[1]*off; o=D.objects.new('Car',m2); c=CREW_OF[district(x,y)]; COL[c].objects.link(o); o.location=(x,y,p[2]+.04); o.rotation_euler=(0,0,math.atan2(d[1],d[0])-math.pi/2); JOBS[c].append((o,Vector(o.location),'car'))
            t+=R.uniform(16,30)
bpy.ops.object.select_all(action='DESELECT')
# ------------------------------------------------ evening light and cameras
world=D.worlds.new('Evening sky'); sc.world=world; world.use_nodes=True; wt_=world.node_tree; bg=next(n for n in wt_.nodes if n.type=='BACKGROUND'); sky=wt_.nodes.new('ShaderNodeTexSky')
for k in('MULTIPLE_SCATTERING','NISHITA','SINGLE_SCATTERING'):
    try: sky.sky_type=k; break
    except Exception: pass
for a_,v_ in(('sun_disc',False),('sun_elevation',math.radians(15)),('sun_rotation',math.radians(235)),('altitude',60),('air_density',1.2),('aerosol_density',1.4),('dust_density',1.4),('ozone_density',1.2)):
    try: setattr(sky,a_,v_)
    except Exception: pass
wt_.links.new(sky.outputs[0],bg.inputs[0]); bg.inputs[1].default_value=.20
sl=D.lights.new('Evening sun','SUN'); sl.energy=4.4; sl.angle=math.radians(.6); sl.color=(1,.74,.48); so=D.objects.new('Evening sun',sl); sc.collection.objects.link(so); so.rotation_euler=(math.radians(62),0,math.radians(-52))
CAMS={'Skyline':((-215,-265,62),(-20,40,18),38),'Street':((14.2,-98,1.8),(20,60,16),26),'Old Town':((141.5,-66,1.8),(139,60,7),28),'From above':((240,-330,230),(-10,20,0),40)}
for n,(p,t,l) in CAMS.items():
    cd=D.cameras.new(n); o=D.objects.new(n,cd); sc.collection.objects.link(o); o.location=p; o.rotation_euler=(Vector(t)-Vector(p)).to_track_quat('-Z','Y').to_euler(); cd.lens=l; cd.clip_end=6000; cd.clip_start=.3
cam_o=sc.objects['Skyline']; sc.camera=cam_o; sc.view_settings.view_transform='AgX'
try: sc.view_settings.look='AgX - Medium High Contrast'
except Exception: pass
sc.view_settings.exposure=.7; sc.render.resolution_x=1920; sc.render.resolution_y=1080
for k_ in('BLENDER_EEVEE','BLENDER_EEVEE_NEXT'):
    try: sc.render.engine=k_; break
    except Exception: pass
for c in JOBS:                                                  # roads, then buildings from the middle out, then the rest
    js=JOBS[c]; ro=[j for j in js if j[0].name.startswith('Roads')]; bd=sorted([j for j in js if j[2]=='drop'],key=lambda j:(j[1]-Vector({'Downtown':(-40,-10,0),'Old Town':(150,60,0),'Suburbs':(-160,40,0),'Docks and Beach':(40,-120,0)}[c])).length); ri=[j for j in js if j[2]=='rise' and j not in ro]; ca=[j for j in js if j[2]=='car']; JOBS[c]=ro+ri[:2]+bd+ri[2:]+ca
def tris(o): return sum(1 for _ in ()) if o.type!='MESH' else len(o.data.polygons)*2
print('PIECES',{k:len(v) for k,v in JOBS.items()},'OBJECTS',len(sc.objects),'TRIS',sum(tris(o) for o in sc.objects),'UNIQUE',sum(len(m.polygons)*2 for m in D.meshes),'SECONDS',round(time.time()-T0,1))
# ------------------------------------------------ the crews
SPAN=75.0
def ease(t): return t*t*(3-2*t)
class Worker:
    def __init__(s,key,label,col):
        s.key=key; s.col=col; s.label=label; s.jobs=JOBS[key]; s.i=0; s.t=0; s.rng=random.Random(key); s.home=Vector({'Downtown':(-40,-10,90),'Old Town':(150,60,70),'Suburbs':(-160,40,70),'Docks and Beach':(60,-130,70)}[key]); s.pos=s.home.copy(); s.prev=s.pos.copy(); s.click=0; s.name=''
        wt=[{'drop':1,'rise':2.2,'car':.16}[j[2]]*(.4 if j[0].name.startswith('Garage') else 1) for j in s.jobs]; s.dur=[SPAN*w/sum(wt) for w in wt]
        for o,l,b in s.jobs:
            if b=='rise': o.location=(0,0,-260)
            else: o.scale=(.0001,)*3
        s.start()
    def start(s):
        if s.i<len(s.jobs):
            o,l,b=s.jobs[s.i]; s.prev=s.pos.copy(); s.tgt=l if b!='rise' else s.home*Vector((1,1,0)); s.src=s.tgt+Vector((s.rng.uniform(-45,45),s.rng.uniform(-70,-25),s.rng.uniform(45,80)))*(1 if b=='drop' else .35)
    def step(s,dt):
        s.click=max(0,s.click-dt*3.5)
        while dt>0:
            if s.i>=len(s.jobs): s.pos=s.pos.lerp(s.home,min(1,dt)); s.name='done'; return
            o,l,b=s.jobs[s.i]; need=(1-s.t)*s.dur[s.i]; s.name=o.name.split('.')[0]; u=min(dt,need); s.t+=u/s.dur[s.i]; dt-=u; t=s.t
            if b=='rise': s.pos=s.prev.lerp(s.tgt+Vector((0,0,16)),ease(min(1,t*2))); o.location=(0,0,-22*(1-ease(t)))
            elif t<.22: s.pos=s.prev.lerp(s.src,ease(t/.22))
            else:
                e=ease((t-.22)/.78); s.pos=s.src.lerp(l+Vector((0,0,3)),e); o.location=s.src.lerp(l,e); q=min(1,(t-.22)*4); o.scale=(q,q,q)
            if s.t>=.99999: o.location=l; o.scale=(1,1,1); s.click=1; s.i+=1; s.t=0; s.start()
workers=[Worker(*c) for c in CREWS]
def finish():
    for w in workers:
        for o,l,b in w.jobs: o.location=l; o.scale=(1,1,1)
st={'t0':None,'last':None,'el':0,'err':'','h':None}
def advance(dt):
    st['el']+=dt
    for w in workers: w.step(dt)
    return all(w.i>=len(w.jobs) for w in workers)
def draw():
    try:
        import gpu, blf
        from gpu_extras.batch import batch_for_shader
        from bpy_extras.view3d_utils import location_3d_to_region_2d
        rg=bpy.context.region; rv=bpy.context.region_data; u=bpy.context.preferences.system.ui_scale; sh=gpu.shader.from_builtin('UNIFORM_COLOR'); gpu.state.blend_set('ALPHA')
        def poly(vs,ix,c): b=batch_for_shader(sh,'TRIS',{'pos':vs},indices=ix); sh.bind(); sh.uniform_float('color',c); b.draw(sh)
        def rect(x,y,w,h,c): poly([(x,y),(x+w,y),(x+w,y+h),(x,y+h)],[(0,1,2),(0,2,3)],c)
        def arrow(x,y,s,c):
            p=[(0,0),(0,-17),(4.2,-13),(7,-19.5),(10,-18.2),(7.2,-11.8),(12.6,-11.8)]; ix=[(0,1,2),(0,2,5),(0,5,6),(2,3,4),(2,4,5)]
            for dx,dy,cc in((1.6,-1.6,(0,0,0,.35)),(-1,0,(1,1,1,1)),(1,0,(1,1,1,1)),(0,1.2,(1,1,1,1)),(0,-1.2,(1,1,1,1)),(0,0,c)): poly([(x+(a+dx)*s,y+(b+dy)*s) for a,b in p],ix,cc)
        for w in workers:
            q=location_3d_to_region_2d(rg,rv,w.pos)
            if q is None: continue
            x=min(max(q.x,20),rg.width-20); y=min(max(q.y,30),rg.height-20); c=(*w.col,1); s=1.9*u
            if w.click>0:
                rr=(1-w.click)*34*u+6; n=22; vs=[];ix=[]
                for i in range(n): a=2*math.pi*i/n; vs+=[(x+math.cos(a)*rr,y+math.sin(a)*rr),(x+math.cos(a)*(rr+3*u),y+math.sin(a)*(rr+3*u))]
                for i in range(n): a=2*i; b=(2*i+2)%(2*n); ix+=[(a,a+1,b),(a+1,b+1,b)]
                poly(vs,ix,(*w.col,w.click))
            arrow(x,y,s,c); tx=w.label+('' if w.name in('','done') else ':  '+w.name); blf.size(0,13*u); tw,th=blf.dimensions(0,tx)
            rect(x+16*s*.8,y-31*s*.8,tw+14*u,th+10*u,(w.col[0]*.75,w.col[1]*.75,w.col[2]*.75,.95)); blf.color(0,1,1,1,1); blf.position(0,x+16*s*.8+7*u,y-31*s*.8+5.5*u,0); blf.draw(0,tx)
        tot=sum(len(w.jobs) for w in workers); dn=sum(w.i for w in workers); bw=rg.width*.36; bx=(rg.width-bw)/2; by=26*u
        rect(bx-3,by-3,bw+6,14*u+6,(0,0,0,.6)); rect(bx,by,bw*dn/tot,14*u,(.16,.62,1,1)); blf.size(0,15*u); tx='Building Wanted City:  %d of %d pieces'%(dn,tot); tw,_=blf.dimensions(0,tx); blf.color(0,1,1,1,1); blf.position(0,(rg.width-tw)/2,by+22*u,0); blf.draw(0,tx); gpu.state.blend_set('NONE')
    except Exception: st['err']=traceback.format_exc()
def view():
    for win in C.window_manager.windows:
        for ar in win.screen.areas:
            if ar.type=='VIEW_3D': yield ar,ar.spaces[0]
def cam(el):
    k=min(el/(SPAN+1),1); ang=math.radians(-38+96*ease(k)); dist=640-250*ease(k); pit=math.radians(54+12*k)
    for ar,sp in view():
        r=sp.region_3d; r.view_perspective='PERSP'; r.view_location=(-6,-8+14*k,6); r.view_distance=dist; r.view_rotation=Euler((pit,0,ang)).to_quaternion(); ar.tag_redraw()
def fly(o,f,q0,p0):
    """glide from the current eye position to a camera"""
    e=ease(f); q1=o.matrix_world.to_quaternion(); q=q0.slerp(q1,e); p=p0.lerp(o.location,e); dd=20
    for ar,sp in view(): r=sp.region_3d; r.view_rotation=q; r.view_distance=dd; r.view_location=p-(q@Vector((0,0,dd))); sp.lens=50+(o.data.lens*1.9-50)*e; ar.tag_redraw()
def tick():
    try:
        now=time.perf_counter(); dt=min(now-(st['last'] or now),.25); st['last']=now
        if not st.get('fin'):
            if advance(dt): st['fin']=now; finish(); cam(SPAN+1); r=next(view())[1].region_3d; st['q']=r.view_rotation.copy(); st['p']=r.view_location+r.view_rotation@Vector((0,0,r.view_distance)); return .5
            cam(st['el']); return .016
        f=min((now-st['fin']-.5)/7,1)
        if f<1: fly(cam_o,max(f,0),st['q'],st['p']); advance(dt); return .016
        sc.render.preview_pixel_size='AUTO'
        for ar,sp in view(): sp.region_3d.view_perspective='CAMERA'; sp.overlay.show_overlays=False; sp.shading.type='RENDERED'; sp.region_3d.view_camera_zoom=29; sp.region_3d.view_camera_offset=(0,0); sp.show_region_toolbar=False; sp.show_gizmo=False
        if st['h']: bpy.types.SpaceView3D.draw_handler_remove(st['h'],'WINDOW'); st['h']=None
        if st['err']: D.texts.new('crew_error').write(st['err'])
        return None
    except Exception:
        st['err']=traceback.format_exc(); finish(); D.texts.new('crew_error').write(st['err'])
        if st['h']: bpy.types.SpaceView3D.draw_handler_remove(st['h'],'WINDOW'); st['h']=None
        return None
if not bpy.app.background and C.window:
    try: sc.render.preview_pixel_size='2'
    except Exception: pass
    for ar,sp in view():
        sp.shading.type='MATERIAL'; sp.shading.use_scene_lights=True; sp.shading.use_scene_world=True; sp.lens=50; sp.overlay.show_overlays=True; sp.clip_start=.5; sp.clip_end=6000
        for a_ in('show_floor','show_axis_x','show_axis_y','show_cursor','show_text','show_object_origins','show_extras','show_relationship_lines'): setattr(sp.overlay,a_,False)
    st['h']=bpy.types.SpaceView3D.draw_handler_add(draw,(),'WINDOW','POST_PIXEL'); bpy.app.timers.register(tick,first_interval=2.0)
