"""Wanted City street, realistic version: a glass tower, a brick apartment and a corner shop.
Run in Blender (4.2 or newer). Four drawn cursors carry the pieces into place.
Every building is its own collection, made of separate pieces you can move and edit."""
import bpy, bmesh, math, random, time, os, traceback
from mathutils import Vector, Matrix, Euler
C=bpy.context; D=bpy.data; R=random.Random(7)
sc=D.scenes.new('Wanted City Street Real')
if C.window: C.window.scene=sc
COL={}
for n in('Tower','Apartment','Shop','Street'): COL[n]=D.collections.new(n); sc.collection.children.link(COL[n])
# ------------------------------------------------ materials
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
# ------------------------------------------------ mesh helpers
def box(x,y,z,sx,sy,sz,m): return('b',x,y,z,sx,sy,sz,m)      # centre x,y and BOTTOM z
def cyl(p0,p1,r0,r1,m,n=10): return('c',p0,p1,r0,r1,m,n)
def leaves(x,y,z,rx,ry,rz,n,size,m): return('l',x,y,z,rx,ry,rz,n,size,m)
def ball(x,y,z,rx,ry,rz,m,s=2): return('s',x,y,z,rx,ry,rz,m,s)
def mesh(name,prims,bevel=0):
    bm=bmesh.new(); uv=bm.loops.layers.uv.new('UVMap'); mats=[]
    def mi(m):
        if m not in mats: mats.append(m)
        return mats.index(m)
    for p in prims:
        if p[0]=='l':
            _,x,y,z,rx,ry,rz,n,size,m=p; k=mi(m)
            for _i in range(n):
                d=Vector((R.gauss(0,1),R.gauss(0,1),R.gauss(0,1))).normalized(); q=R.random()**.38; c=Vector((x+d.x*rx*q,y+d.y*ry*q,z+d.z*rz*q))
                a=(d*.7+Vector((R.uniform(-1,1),R.uniform(-1,1),R.uniform(-.2,1.1)))).normalized(); u=a.orthogonal().normalized(); u.rotate(Matrix.Rotation(R.uniform(0,6.28),3,a)); w=a.cross(u); g=size*R.uniform(.65,1.25)
                f=bm.faces.new([bm.verts.new(c-u*g),bm.verts.new(c+w*g*.42+a*g*.12),bm.verts.new(c+u*g),bm.verts.new(c-w*g*.42+a*g*.12)]); f.material_index=k; f.smooth=True
            continue
        if p[0]=='b': _,x,y,z,sx,sy,sz,m=p; r=bmesh.ops.create_cube(bm,size=1,matrix=Matrix.Translation((x,y,z+sz/2))@Matrix.Diagonal((sx,sy,sz,1)))
        elif p[0]=='c':
            _,a,b,r0,r1,m,n=p; a,b=Vector(a),Vector(b); d=b-a; r=bmesh.ops.create_cone(bm,cap_ends=True,segments=n,radius1=r0,radius2=r1,depth=d.length,matrix=Matrix.Translation((a+b)/2)@d.to_track_quat('Z','Y').to_matrix().to_4x4())
        else:
            _,x,y,z,rx,ry,rz,m,s=p; r=bmesh.ops.create_icosphere(bm,subdivisions=s,radius=1,matrix=Matrix.Translation((x,y,z))@Matrix.Diagonal((rx,ry,rz,1)))
            for v in r['verts']: v.co+=Vector((R.uniform(-.13,.13)*rx,R.uniform(-.13,.13)*ry,R.uniform(-.13,.13)*rz))
        k=mi(m)
        fs={f for v in r['verts'] for f in v.link_faces}
        for f in fs: f.material_index=k; f.smooth=p[0]!='b' and len(f.verts)<5
    bm.normal_update()
    for f in bm.faces:
        a=[abs(q) for q in f.normal]
        for l in f.loops:
            c=l.vert.co; l[uv].uv=(c.x,c.z) if a[1]>=a[0] and a[1]>=a[2] else (c.y,c.z) if a[0]>=a[2] else (c.x,c.y)
    if bevel:
        ed=[e for e in bm.edges if len(e.link_faces)==2 and e.calc_face_angle(0)>1.2 and e.calc_length()>bevel*4]
        bmesh.ops.bevel(bm,geom=ed,offset=bevel,segments=1,affect='EDGES',clamp_overlap=True)
    me=D.meshes.new(name); bm.to_mesh(me); bm.free()
    for m in mats: me.materials.append(M[m])
    return me
JOBS={k:[] for k in COL}
def put(crew,name,me,loc=(0,0,0),rot=0,big=False):
    o=D.objects.new(name,me); COL[crew].objects.link(o); o.location=loc; o.rotation_euler=(0,0,rot); JOBS[crew].append((o,Vector(loc),big)); return o
def text(body,size,m,depth=.04,font_x='CENTER'):
    cu=D.curves.new('t','FONT'); cu.body=body; cu.size=size; cu.extrude=depth; cu.align_x=font_x; cu.align_y='CENTER'; t=D.objects.new('t',cu); sc.collection.objects.link(t)
    me=D.meshes.new_from_object(t.evaluated_get(C.evaluated_depsgraph_get())); D.objects.remove(t); me.transform(Matrix.Rotation(math.pi/2,4,'X')); me.materials.clear(); me.materials.append(M[m]); me.name='Sign '+body; return me
# ------------------------------------------------ glass tower: 16 x 16 m, 51 m high
TX=-20; W=16; H=3.2
def curtain(w,h,fins=True):
    p=[box(0,0,0,w-7,w-7,h,'WallCool'),box(0,0,0,w-.5,w-.5,.22,'RoomDark'),box(0,0,h-.35,w-.5,w-.5,.35,'RoomDark')]; n=10; s=(w-.3)/n
    for side in range(4):
        for k in range(5):                                   # ceiling lights, desks and inner walls
            u=-w/2+1.5+k*3; on=R.random()<.62
            for dd in(1.2,2.6):
                a=(u,-(w/2-dd)) if side==0 else (u,w/2-dd) if side==1 else (-(w/2-dd),u) if side==2 else (w/2-dd,u)
                if on: p.append(box(a[0],a[1],h-.39,1.6 if side<2 else .22,.22 if side<2 else 1.6,.05,'OfficeLight'))
            a=(u+.5,-(w/2-1.7)) if side==0 else (u+.5,w/2-1.7) if side==1 else (-(w/2-1.7),u+.5) if side==2 else (w/2-1.7,u+.5)
            p+=[box(a[0],a[1],.9,1.5 if side<2 else .7,.7 if side<2 else 1.5,.05,'Wood'),box(a[0],a[1],.95,.55 if side<2 else .06,.06 if side<2 else .55,.38,'Dark')]
            if k in(0,2):
                a=(u+1.5,-(w/2-2)) if side==0 else (u+1.5,w/2-2) if side==1 else (-(w/2-2),u+1.5) if side==2 else (w/2-2,u+1.5); p.append(box(a[0],a[1],.2,.1 if side<2 else 3,3 if side<2 else .1,h-.5,'Curtain3'))
        for k in range(n):
            u=-(w-.3)/2+s*(k+.5); g=R.choice(['GlassBlue','GlassBlue','GlassBlue2']); bl=R.random()
            for z,zh,mm in((.0,.62,'Spandrel'),(.70,h-.78,g)):
                a=(u,-(w/2-.2)) if side==0 else (u,w/2-.2) if side==1 else (-(w/2-.2),u) if side==2 else (w/2-.2,u)
                tk=.10 if mm=='Spandrel' else .03
                p.append(box(a[0],a[1],z,s-.07 if side<2 else tk,tk if side<2 else s-.07,zh,mm))
                if mm!='Spandrel' and bl<.34:                 # roller blinds, pulled down by different amounts
                    q=R.uniform(.5,1.7); e=.16; c=(a[0],a[1]+e) if side==0 else (a[0],a[1]-e) if side==1 else (a[0]+e,a[1]) if side==2 else (a[0]-e,a[1]); p.append(box(c[0],c[1],h-.35-q,s-.12 if side<2 else .03,.03 if side<2 else s-.12,q,'Curtain3'))
        if fins:
            for k in range(0,n+1,2):
                u=-(w-.3)/2+s*k; a=(u,-(w/2-.02)) if side==0 else (u,w/2-.02) if side==1 else (-(w/2-.02),u) if side==2 else (w/2-.02,u)
                p.append(box(a[0],a[1],0,.10 if side<2 else .34,.34 if side<2 else .10,h,'Steel'))
    p.append(box(0,0,.60,w-.14,w-.14,.12,'Steel')); return p
put('Tower','Tower base',mesh('Tower base',[box(0,0,0,W+1,W+1,.35,'Stone'),box(0,-W/2-1,0,7,1.4,.17,'Stone')]),(TX,0,.15),big=True)
lob=[box(0,2,0,W-5,W-7,6,'Stone'),box(0,0,0,W-1.6,W-1.6,.06,'Stone'),box(0,0,5.7,W-1.6,W-1.6,.3,'RoomDark'),box(0,-3.6,.06,4.2,.9,1.1,'Wood'),box(0,-2.6,2.2,3.4,.08,1.2,'WallWarm')]+[box(x,-5.4,5.62,.3,2.6,.08,'LightStrip') for x in(-5,-2.5,0,2.5,5)]
for side in range(4):
    for k in range(5):
        u=-W/2+1.6+k*3.2; a=(u,-W/2+.75) if side==0 else (u,W/2-.75) if side==1 else (-W/2+.75,u) if side==2 else (W/2-.75,u)
        lob.append(box(a[0],a[1],.1,3.0 if side<2 else .04,.04 if side<2 else 3.0,5.6,'ShopPane' if side==0 else 'GlassBlue2'))
for x in(-6.3,6.3): lob+=[cyl((x,-5.6,.06),(x,-5.6,.6),.28,.36,'White',14),leaves(x,-5.6,1.5,.55,.55,.8,260,.16,'Leaf')]
put('Tower','Lobby',mesh('Lobby',lob),(TX,0,.5),big=True)
colm=mesh('Column',[box(0,0,0,.9,.9,5.9,'Stone'),box(0,0,0,1.15,1.15,.4,'Stone'),box(0,0,5.55,1.15,1.15,.35,'Stone')],.03)
for x in(-7.4,-3.7,3.7,7.4): put('Tower','Column',colm,(TX+x,-7.4,.5))
put('Tower','Entrance roof',mesh('Entrance roof',[box(0,0,0,7.6,3.2,.22,'Steel'),box(0,-1.62,.02,7.6,.06,.18,'NeonBlue'),cyl((-3,-1.2,.2),(-3,1.5,1.7),.03,.03,'Steel',6),cyl((3,-1.2,.2),(3,1.5,1.7),.03,.03,'Steel',6)]),(TX,-9.2,4.2))
put('Tower','Doors',mesh('Doors',[box(x,0,0,.12,.16,3.1,'Steel') for x in(-1.65,0,1.65)]+[box(0,0,2.95,3.4,.16,.15,'Steel')]+[box(x,-.06,.1,1.45,.05,2.8,'ShopPane') for x in(-.8,.8)]+[box(x,-.16,1.0,.05,.08,1.0,'Steel') for x in(-.16,.16)]),(TX,-7.55,.5))
put('Tower','Podium top',mesh('Podium top',[box(0,0,0,W+.3,W+.3,.5,'Stone')]),(TX,0,6.4),big=True)
fl=[mesh('Glass floor %d'%i,curtain(15,H)) for i in range(3)]
for k in range(13): put('Tower','Floor %d'%(k+2),fl[k%3],(TX,0,6.9+k*H),big=True)
top=6.9+13*H
put('Tower','Crown',mesh('Crown',[box(0,0,0,15.1,15.1,.4,'Steel'),box(0,-7.3,.4,14.9,.25,2.2,'GlassBlue'),box(0,7.3,.4,14.9,.25,2.2,'GlassBlue'),box(-7.3,0,.4,.25,14.4,2.2,'GlassBlue'),box(7.3,0,.4,.25,14.4,2.2,'GlassBlue'),box(0,0,2.6,15.2,15.2,.06,'Dark'),box(0,-7.46,2.5,15.1,.08,.14,'NeonBlue')]),(TX,0,top),big=True)
put('Tower','Roof machine',mesh('Roof machine',[box(0,0,0,6,5,2.2,'Steel')]+[box(0,-2.52,.3+.3*i,5.4,.06,.14,'Dark') for i in range(6)]+[cyl((x,0,2.2),(x,0,2.7),.8,.8,'Dark',16) for x in(-1.6,1.6)]),(TX+1,1,top+2.6))
put('Tower','Antenna',mesh('Antenna',[cyl((0,0,0),(0,0,9),.16,.05,'Steel',8),ball(0,0,9,.18,.18,.18,'NeonPink',1),cyl((0,0,5),(0,.0,5.1),.5,.5,'White',12)]),(TX-4,-2,top+2.6))
put('Tower','Tower sign',text('VERANO ONE',1.9,'NeonBlue',.08),(TX,-7.62,top+1.5))
# ------------------------------------------------ brick apartment: 16 x 14 m, 6 floors
AX=0; AW=16; AD=14
def wall_bay(x,y,face,h,lit,m='Brick',w=3.2):
    """one window bay; face 0 = front, 1 = back, 2 = left, 3 = right"""
    out=-1 if face in(0,2) else 1; p=[]
    def b(u,d,z,su,sd,sz,mm): p.append(box(x+u,y+d*out,z,su,sd,sz,mm) if face<2 else box(x+d*out,y+u,z,sd,su,sz,mm))
    ww,wh,zs=1.5,1.75,.85
    for s in(-1,1): b(s*(w/2+ww/2)/2,0,0,(w-ww)/2,.36,h,m)
    b(0,0,0,ww,.36,zs,m); b(0,0,zs+wh,ww,.36,h-zs-wh,m)
    b(0,-.08,zs,ww,.02,wh,'Pane'); cu='Curtain%d'%R.randrange(4)
    b(0,-.62,zs-.25,w-.06,.05,wh+.5,'WallWarm' if lit else 'RoomDark'); b(0,-.40,zs+wh+.02,w-.06,.5,.03,'RoomDark')
    if lit: b(R.uniform(-.3,.3),-.45,zs+wh-.30,.26,.18,.18,'LightStrip')
    q=R.random()
    if q<.62:
        for s_ in(-1,1):
            cw=R.uniform(.16,.46)
            for j in range(4): b(s_*(ww/2-.02-cw*(j+.5)/4),-.17-.03*(j%2),zs+.02,cw/4+.01,.03,wh-.04,cu)
    elif q<.82: hq_=R.uniform(.4,1.3); b(0,-.16,zs+wh-hq_,ww-.1,.02,hq_,'Curtain3')
    if R.random()<.14 and face in(0,2,3): b(0,.26,zs-.02,.78,.56,.46,'White'); b(0,.55,zs+.04,.66,.02,.34,'Dark')
    for s in(-1,1): b(s*(ww/2-.04),-.03,zs,.08,.12,wh,'White')
    b(0,-.03,zs+wh*.5-.03,ww,.12,.07,'White'); b(0,-.03,zs+wh-.07,ww,.12,.07,'White'); b(0,-.03,zs,ww,.12,.06,'White'); b(0,-.03,zs,.05,.10,wh,'White')
    b(0,.10,zs-.12,ww+.36,.42,.12,'Stone'); b(0,.06,zs+wh,ww+.4,.40,.24,'Stone')
    return p
def apt_floor(w,d,h,m='Brick'):
    p=[box(0,0,0,w-1.75,d-1.75,h,'RoomDark'),box(0,0,0,w-.4,d-.4,.06,'RoomDark')]; nx=round(w/3.2); ny=int((d-.7)/3.2); wx=w/nx; wy=(d-.72)/ny
    for k in range(nx):
        for f,y in((0,-d/2+.18),(1,d/2-.18)): p+=wall_bay(-w/2+wx*(k+.5),y,f,h,R.random()<.28,m,wx)
    for k in range(ny):
        for f,x in((2,-w/2+.18),(3,w/2-.18)): p+=wall_bay(x,-d/2+.36+wy*(k+.5),f,h,R.random()<.28,m,wy)
    p.append(box(0,0,h-.10,w+.10,d+.10,.10,'Stone')); return p
def shop_in(x,w,y,dep,z,h,kind,flip=False):
    """a small shop interior behind a window; y = front, dep = depth"""
    wall='WallWarm' if kind!='market' else 'WallCool'
    p=[box(x,y+dep,z,w,.08,h,wall),box(x,y+dep/2,z,w,dep,.04,'FloorWood'),box(x,y+dep/2,z+h-.06,w,dep,.06,'White')]+[box(x+s_*(w/2-.02),y+dep/2,z,.05,dep,h,wall) for s_ in(-1,1)]+[box(x+k*w/3,y+dep*.45,z+h-.13,w/5,.16,.06,'LightStrip') for k in(-1,0,1)]
    if kind=='cafe':
        p+=[box(x,y+dep*.68,z,w*.8,.5,1.05,'Wood'),box(x,y+dep*.68,z+1.05,w*.84,.58,.05,'Stone')]+[cyl((x+k*w/3.4,y+dep*.4,z+h-.1),(x+k*w/3.4,y+dep*.4,z+h-.75),.01,.01,'Dark',5) for k in(-1,0,1)]+[ball(x+k*w/3.4,y+dep*.4,z+h-.82,.11,.11,.10,'LightStrip',1) for k in(-1,0,1)]
        p+=[box(x-w*.3+k*.32,y+dep-.12,z+1.5,.2,.1,R.uniform(.18,.34),'P%d'%R.randrange(8)) for k in range(int(w*.6/.32)+1)]
    else:
        for row,(yy,top) in enumerate(((y+dep-.25,2.1),(y+dep*.42,1.25))):
            for lv in range(int(top/.42)):
                p.append(box(x,yy,z+.12+lv*.42,w*.86,.30,.03,'Wood')); u=-w*.42
                while u<w*.40:
                    g=R.uniform(.05,.10) if kind=='books' else R.uniform(.12,.24); p.append(box(x+u+g/2,yy-.04,z+.15+lv*.42,g*.92,.2,R.uniform(.2,.33),'P%d'%R.randrange(8))); u+=g+(.0 if R.random()<.85 else .15)
    return p
put('Apartment','Apartment base',mesh('Apartment base',[box(0,0,0,AW+.4,AD+.4,.35,'Stone')]),(AX,0,.15),big=True)
g=[box(0,2.2,0,AW-.6,AD-5,3.6,'RoomDark'),box(0,0,3.6,AW+.2,AD+.2,.5,'Stone')]
for x in(-7.75,-4.0,-1.35,1.35,4.0,7.75): g.append(box(x,-AD/2+.25,0,.5,.5,3.6,'Stone'))
for x,w in((-5.87,3.2),(-2.67,2.1),(2.67,2.1),(5.87,3.2)): g+=shop_in(x,w,-AD/2+.45,2.9,.0,3.3,'cafe' if x<0 else 'books')+[box(x,-AD/2+.35,.55,w,.02,2.5,'ShopPane'),box(x,-AD/2+.3,0,w,.2,.55,'Wood'),box(x,-AD/2+.28,3.05,w,.2,.55,'Green'),box(x,-AD/2+.28,.55,.06,.12,2.5,'Dark')]
g+=[box(0,-AD/2+.42,0,2.2,.10,3.0,'Wood'),box(-.5,-AD/2+.27,.3,.8,.06,2.3,'GlassDark'),box(.5,-AD/2+.27,.3,.8,.06,2.3,'GlassDark'),box(0,-AD/2+.2,3.0,2.2,.5,.6,'Stone')]
for s in(-1,1): g+=[box(s*(AW/2-.15),0,0,.3,AD-.2,3.6,'Brick')]
g.append(box(0,AD/2-.15,0,AW-.2,.3,3.6,'Brick'))
put('Apartment','Ground floor',mesh('Ground floor',g),(AX,0,.5),big=True)
af=[mesh('Brick floor %d'%i,apt_floor(AW,AD,3.2)) for i in range(3)]
for k in range(5): put('Apartment','Brick floor %d'%(k+2),af[k%3],(AX,0,4.6+k*3.2),big=True)
atop=4.6+5*3.2
corn=[box(0,0,0,AW+.5,AD+.5,.25,'Stone'),box(0,0,.25,AW+.9,AD+.9,.22,'Stone'),box(0,-AD/2,.47,AW+.3,.35,.75,'Brick'),box(0,AD/2,.47,AW+.3,.35,.75,'Brick'),box(-AW/2,0,.47,.35,AD,.75,'Brick'),box(AW/2,0,.47,.35,AD,.75,'Brick'),box(0,-AD/2,1.22,AW+.5,.5,.12,'Stone')]
corn+=[box(-AW/2+.5+k*.75,-AD/2-.36,-.28,.22,.30,.30,'Stone') for k in range(21)]
put('Apartment','Cornice',mesh('Cornice',corn,.015),(AX,0,atop),big=True)
bal=[box(0,-.65,0,2.7,1.3,.16,'Concrete'),box(0,-1.27,1.05,2.7,.06,.06,'Dark')]+[box(-1.3+k*.2,-1.27,.16,.03,.03,.9,'Dark') for k in range(14)]
for s in(-1.32,1.32): bal+=[box(s,-.65,1.05,.06,1.3,.06,'Dark')]+[box(s,-.15-.22*k,.16,.03,.03,.9,'Dark') for k in range(6)]
bal+=[box(-.85,-1.05,.16,.5,.28,.26,'Wood'),leaves(-.85,-1.05,.55,.36,.2,.24,150,.085,'Leaf'),box(.6,-.5,.16,.42,.42,.42,'Wood')]
bal=mesh('Balcony',bal)
for k,x in((1,-6.4),(2,-6.4),(3,-6.4),(4,-6.4),(1,-3.2),(3,-3.2)): put('Apartment','Balcony',bal,(AX+x,-AD/2,4.6+k*3.2-.05))
fe=[box(0,-.6,0,3.0,1.1,.06,'Dark'),box(0,-1.13,.95,3.0,.05,.05,'Dark'),box(0,-1.13,.5,3.0,.04,.04,'Dark')]+[box(-1.48+.494*k,-1.13,0,.04,.04,1.0,'Dark') for k in range(7)]
for i in range(9): fe.append(box(-1.1+i*.27,-.75,-.05-.34*(8-i)-.1,.26,.6,.04,'Dark'))
fe+=[cyl((-1.2,-1.05,-2.9),(1.15,-1.05,.1),.03,.03,'Dark',6),cyl((-1.2,-.45,-2.9),(1.15,-.45,.1),.03,.03,'Dark',6)]
fe=mesh('Fire escape',fe)
for k in(1,2,3,4): put('Apartment','Fire escape',fe,(AX+4.8,-AD/2,4.6+k*3.2+.1))
tk=[cyl((0,0,2),(0,0,4.6),1.5,1.5,'Wood',18),cyl((0,0,4.6),(0,0,5.9),1.7,.08,'Dark',18)]+[box(x,y,0,.16,.16,2,'Dark') for x in(-1,1) for y in(-1,1)]+[cyl((0,0,2.3+.9*i),(0,0,2.38+.9*i),1.54,1.54,'Dark',18) for i in range(3)]
put('Apartment','Water tank',mesh('Water tank',tk),(AX-3.5,2.5,atop+.47))
ac=mesh('Air conditioner',[box(0,0,0,1.9,1.4,1.1,'Steel'),cyl((0,0,1.1),(0,0,1.2),.5,.5,'Dark',14),box(0,-.71,.2,1.5,.04,.7,'Dark')])
put('Apartment','Air conditioner',ac,(AX+3,2,atop+.47)); put('Apartment','Air conditioner',ac,(AX+5.6,-1,atop+.47))
put('Apartment','Cafe sign',text('CAFE ROSA',.42,'NeonPink',.03),(AX-5.87,-AD/2+.10,3.83)); put('Apartment','Shop sign',text('BOOKS',.42,'White',.03),(AX+5.87,-AD/2+.10,3.83))
def awning(w,c): return [box(-w/2+.2+.4*i,0,0,.4,1.5,.07,c if i%2==0 else 'AwnWhite') for i in range(int(w/.4))]+[box(-w/2+.2+.4*i,-.74,-.24,.4,.05,.26,c if i%2==0 else 'AwnWhite') for i in range(int(w/.4))]
for x,c in((-5.87,'AwnRed'),(5.87,'AwnGreen')): o=put('Apartment','Awning',mesh('Awning',awning(3.6,c)),(AX+x,-AD/2-.62,3.35)); o.rotation_euler=(math.radians(14),0,0)
# ------------------------------------------------ corner shop: 12 x 12 m, 2 floors
SX=17.5; SW=12
put('Shop','Shop base',mesh('Shop base',[box(0,0,0,SW+.4,SW+.4,.35,'Stone')]),(SX,0,.15),big=True)
s=[box(1.8,1.9,0,SW-4.6,SW-4.6,3.7,'RoomDark'),box(0,0,3.7,SW+.1,SW+.1,.35,'White')]
for k in range(4): s+=[box(-SW/2+.25+k*(SW-.5)/3,-SW/2+.25,0,.5,.5,3.7,'Plaster'),box(-SW/2+.25,-SW/2+.25+k*(SW-.5)/3,0,.5,.5,3.7,'Plaster')]
for k in range(3):
    u=-SW/2+.25+(k+.5)*(SW-.5)/3
    if k!=1 or True: s+=shop_in(u,3.4,-SW/2+.5,3.2,.0,3.3,'market')
    if k!=1: s+=[box(u,-SW/2+.35,.6,3.3,.02,2.6,'ShopPane'),box(u,-SW/2+.3,0,3.3,.2,.6,'Green'),box(u,-SW/2+.28,.6,.07,.12,2.6,'White')]
    else: s+=[box(u,-SW/2+.35,0,3.3,.02,3.2,'ShopPane'),box(u,-SW/2+.27,0,.07,.12,3.0,'White'),box(u-.25,-SW/2+.2,1,.05,.08,.6,'Steel'),box(u+.25,-SW/2+.2,1,.05,.08,.6,'Steel')]
    s+=[box(-SW/2+.35,u,.6,.02,3.3,2.6,'ShopPane'),box(-SW/2+1.6,u,0,.1,3.4,3.3,'WallCool'),box(-SW/2+.3,u,0,.2,3.3,.6,'Green'),box(-SW/2+.28,u,.6,.12,.07,2.6,'White')]
s+=[box(SW/2-.15,0,0,.3,SW,3.7,'Plaster'),box(0,SW/2-.15,0,SW,.3,3.7,'Plaster'),box(0,-SW/2+.25,3.2,SW,.4,.5,'Green'),box(-SW/2+.25,0,3.2,.4,SW,.5,'Green')]
put('Shop','Shop floor',mesh('Shop floor',s),(SX,0,.5),big=True)
put('Shop','Upper floor',mesh('Upper floor',apt_floor(SW,SW,3.3,'Plaster')),(SX,0,4.55),big=True)
put('Shop','Roof edge',mesh('Roof edge',[box(0,0,0,SW+.5,SW+.5,.25,'White'),box(0,-SW/2,.25,SW+.2,.3,.8,'Plaster'),box(0,SW/2,.25,SW+.2,.3,.8,'Plaster'),box(-SW/2,0,.25,.3,SW,.8,'Plaster'),box(SW/2,0,.25,.3,SW,.8,'Plaster'),box(0,0,1.05,SW+.4,SW+.4,.0+.08,'White')]),(SX,0,7.85),big=True)
for x,c in((-3.9,'AwnRed'),(3.9,'AwnRed')): o=put('Shop','Awning',mesh('Awning',awning(3.6,c)),(SX+x,-SW/2-.62,3.45)); o.rotation_euler=(math.radians(14),0,0)
put('Shop','Sign board',mesh('Sign board',[box(0,0,0,8.4,.25,1.7,'Dark'),box(0,-.14,.06,8.2,.04,.07,'NeonPink'),box(0,-.14,1.57,8.2,.04,.07,'NeonPink'),cyl((-3,.1,-.6),(-3,.1,0),.06,.06,'Steel',6),cyl((3,.1,-.6),(3,.1,0),.06,.06,'Steel',6)]),(SX,-SW/2-.1,9.5))
put('Shop','Market sign',text('VERANO MARKET',.84,'Lamp',.05),(SX,-SW/2-.30,10.36))
put('Shop','Air conditioner',ac,(SX+3,2,8.95)); put('Shop','Air conditioner',ac,(SX-2,3,8.95))
def crate(m,c): return mesh('Crate',[box(0,0,0,.95,.65,.30,'Wood')]+[ball(-.37+.15*(i%6),-.22+.14*(i//6),.34+R.uniform(-.02,.05),.078,.078,.074,c,1) for i in range(24)])
for x,c in((-5.1,'Red'),(-4.0,'Yellow'),(-2.9,'P3'),(2.9,'P6'),(4.0,'Red'),(5.1,'P3')): put('Shop','Fruit stand',crate('Wood',c),(SX+x,-SW/2-.62,.95))
put('Shop','Stand table',mesh('Stand table',[box(x,0,0,3.4,.8,.08,'Wood') for x in(-4,4)]+[box(x+d,0,-.60,.08,.6,.60,'Wood') for x in(-4,4) for d in(-1.5,1.5)]),(SX,-SW/2-.62,.87))
# ------------------------------------------------ street
put('Street','Road',mesh('Road',[box(0,0,0,66,11,.10,'Asphalt')]),(0,-19.5,-.05),big=True)
pv=mesh('Pavement',[box(x*2.2,y*2.2,0,2.16,2.16,.16,'Pavement') for x in range(5) for y in range(2)]+[box(4.4,1.1,-.02,11,4.4,.12,'Dark')])
for k in range(6): put('Street','Pavement',pv,(-31.9+k*11,-12.6,-.01),big=True)
put('Street','Ground',mesh('Ground',[box(0,0,0,66,19.5,.12,'Concrete')]),(0,-.5,.0),big=True)
put('Street','Far pavement',mesh('Far pavement',[box(0,0,0,66,3,.15,'Pavement')]),(0,-26.5,0),big=True)
kb=mesh('Kerb',[box(-16.5+.75+k*1.5,0,0,1.49,.28,.2,'Stone') for k in range(22)],.02)
for x in(-16.5,16.5): put('Street','Kerb',kb,(x,-13.9,0))
put('Street','Centre line',mesh('Centre line',[box(-31+k*4,0,0,2.2,.14,.012,'LineY') for k in range(16) if not 19<-31+k*4<31]),(0,-19.5,.05))
put('Street','Crossing',mesh('Crossing',[box(0,-4.5+k*1.0,0,3.4,.55,.012,'Line') for k in range(10)]),(26,-19.5,.052))
lp=mesh('Street lamp',[cyl((0,0,0),(0,0,.5),.16,.12,'Dark',10),cyl((0,0,.5),(0,0,6.4),.08,.06,'Dark',8),cyl((0,0,6.4),(0,-.7,7.0),.05,.05,'Dark',8),cyl((0,-.7,7.0),(0,-1.9,7.1),.05,.05,'Dark',8),box(0,-1.95,6.98,.34,.75,.12,'Dark'),box(0,-1.95,6.94,.26,.6,.05,'Lamp')])
for x in(-28,-12,8,24): put('Street','Street lamp',lp,(x,-13.3,.15))
def tree(i): return mesh('Tree %d'%i,[box(0,0,-.02,1.5,1.5,.05,'Dark'),cyl((0,0,0),(.1,0,2.6),.17,.11,'Bark',12),cyl((.1,0,2.4),(.7,.2,3.6),.08,.04,'Bark',7),cyl((.1,0,2.4),(-.6,-.1,3.7),.08,.04,'Bark',7)]+[leaves(R.uniform(-1.0,1.0),R.uniform(-1.0,1.0),R.uniform(3.5,5.1),R.uniform(.8,1.25),R.uniform(.8,1.25),R.uniform(.6,.95),520,.135,'Leaf') for _ in range(9)]+[cyl((.1,0,2.5),(R.uniform(-1.1,1.1),R.uniform(-1.1,1.1),R.uniform(3.8,4.8)),.045,.012,'Bark',5) for _ in range(7)])
tr=[tree(i) for i in range(3)]
for k,x in enumerate((-24,-16,-6,2.5,13)): put('Street','Tree',tr[k%3],(x,-12.6,.15),R.uniform(0,6))
bn=mesh('Bench',[box(0,y,.45,1.8,.11,.05,'Wood') for y in(-.2,-.06,.08)]+[box(0,.24,.62+.15*k,1.8,.04,.11,'Wood') for k in range(3)]+[box(x,.02,0,.07,.5,.46,'Dark') for x in(-.75,.75)]+[box(x,.26,.45,.06,.05,.55,'Dark') for x in(-.75,.75)])
for x in(-20,-2): put('Street','Bench',bn,(x,-11.4,.15),math.pi)
put('Street','Hydrant',mesh('Hydrant',[cyl((0,0,0),(0,0,.6),.14,.12,'Red',12),ball(0,0,.62,.14,.14,.13,'Red',2),cyl((-.22,0,.42),(.22,0,.42),.06,.06,'Yellow',8)]),(9.8,-13.2,.15))
tb=mesh('Cafe table',[cyl((0,0,.72),(0,0,.76),.38,.38,'White',16),cyl((0,0,0),(0,0,.72),.04,.04,'Dark',8)]+[box(x,0,.42,.38,.38,.04,'Red') for x in(-.75,.75)]+[box(x*1.22,0,.42,.04,.38,.45,'Red') for x in(-.75,.75)]+[box(x+a,b,0,.03,.03,.42,'Dark') for x in(-.75,.75) for a in(-.15,.15) for b in(-.15,.15)])
for x in(-7.2,-4.6): put('Street','Cafe table',tb,(x,-9.6,.15),.2)
tl=mesh('Traffic light',[cyl((0,0,0),(0,0,4.6),.09,.07,'Dark',10),box(0,-.12,3.5,.34,.28,1.05,'Dark'),ball(0,-.27,4.35,.11,.05,.11,'Red',2),ball(0,-.27,4.02,.11,.05,.11,'Yellow',2),ball(0,-.27,3.70,.11,.05,.11,'GreenLight',2)])
put('Street','Traffic light',tl,(23.6,-13.4,.15)); put('Street','Traffic light',tl,(28.5,-25.2,.15),math.pi)
put('Street','Bin',mesh('Bin',[cyl((0,0,0),(0,0,.95),.27,.30,'Green',14),cyl((0,0,.95),(0,0,1.08),.31,.2,'Dark',14)]),(11.2,-11.2,.15))
def scatter(n):
    q=[]
    for _ in range(n):
        x=R.uniform(-32,32); y=R.choice([R.uniform(-14.6,-14.1),R.uniform(-14.2,-9.4),R.uniform(-14.6,-14.0)]); q.append(leaves(x,y,.185 if y>-13.8 else .062,.05,.05,.004,1,R.uniform(.045,.08),R.choice(['DryLeaf','DryLeaf','Leaf'])))
    return q
put('Street','Fallen leaves',mesh('Fallen leaves',scatter(420)),(0,0,0))
mh=mesh('Manhole',[cyl((0,0,0),(0,0,.012),.42,.42,'Dark',28),cyl((0,0,.012),(0,0,.018),.34,.34,'Steel',28)])
for x,y in((-9,-18),(12,-21.5)): put('Street','Manhole',mh,(x,y,.05))
dr=mesh('Drain',[box(0,0,0,.9,.42,.012,'Dark')]+[box(-.38+k*.095,0,.012,.035,.36,.012,'Steel') for k in range(9)])
for x in(-21,5): put('Street','Drain',dr,(x,-14.3,.05))
pm=mesh('Parking meter',[cyl((0,0,0),(0,0,1.15),.035,.035,'Steel',10),box(0,0,1.12,.2,.14,.3,'Dark'),cyl((0,-.07,1.42),(0,.07,1.42),.10,.10,'Dark',16),box(0,-.075,1.24,.13,.01,.1,'P4')])
for x in(-18,-8.5,-1,6): put('Street','Parking meter',pm,(x,-13.45,.15))
put('Street','Bin bags',mesh('Bin bags',[ball(0,0,.26,.36,.32,.27,'Dark',3),ball(.5,.1,.22,.30,.30,.23,'Dark',3),ball(.2,.4,.25,.32,.3,.26,'Dark',3)]),(9.0,-7.9,.15))
put('Street','Menu board',mesh('Menu board',[box(0,-.18,0,.62,.04,1.0,'Wood'),box(0,-.205,.14,.5,.01,.76,'Dark')]+[box(0,-.212,.75-.12*k,.34,.004,.025,'P4') for k in range(5)]),(-3.2,-9.0,.15),.25)
pipe=mesh('Drain pipe',[cyl((0,0,0),(0,0,16.4),.06,.06,'Dark',8)]+[box(0,.04,1+k*3.2,.22,.12,.06,'Dark') for k in range(5)])
put('Apartment','Drain pipe',pipe,(AX+AW/2-.15,-AD/2-.08,4.2))
vents=mesh('Roof pipes',[cyl((x,y,0),(x,y,h),.12,.12,'Steel',10) for x,y,h in((0,0,1.1),(.7,.3,.8),(-.6,.5,1.4))]+[box(2.4,.4,0,1.5,1.1,2.1,'Side'),box(2.4,-.17,.1,.8,.04,1.8,'Dark')])
put('Apartment','Roof pipes',vents,(AX-1,-1.5,atop+.47))
# city in the distance
far=[]
put('Street','Road far',mesh('Road far',[box(0,0,0,190,11,.02,'Asphalt')]),(0,-19.5,.0)); put('Street','City ground',mesh('City ground',[box(0,0,0,360,300,.05,'Concrete')]),(0,30,-.08))
Rf=random.Random(3); x=-150
for row,(y,h0,h1) in enumerate(((24,14,30),(48,26,58),(80,40,95))):
    x=-150+row*7
    while x<150:
        w=Rf.uniform(13,24); d=Rf.uniform(14,20); h=Rf.uniform(h0,h1); k=Rf.randrange(4); pr=[box(0,0,0,w,d,h,'Far%d'%k),box(0,0,h,w+.4,d+.4,.8,'Stone'),box(w*.15,0,h+.8,w*.3,d*.3,2.4,'Side')]
        if h>50 and Rf.random()<.6: pr+=[box(0,0,h,w*.6,d*.6,h*.22,'Far2'),cyl((0,0,h*1.22),(0,0,h*1.22+8),.2,.05,'Steel',6)]
        far.append((mesh('Distant building',pr),(x+w/2,y+d/2+2,0))); x+=w+Rf.uniform(1,5)
for x,w,h,k in((-42,18,24,1),(-62,17,31,0),(-82,18,20,3),(34,17,27,0),(54,18,38,2),(75,20,22,1)): far.append((mesh('Distant building',[box(0,0,0,w,15,h,'Far%d'%k),box(0,0,h,w+.5,15.5,.9,'Stone'),box(0,-7.3,0,w-1,.8,3.4,'GlassDark'),box(0,-7.9,3.4,w-.6,1.2,.25,'Side')]),(x,0,.05)))
for x in range(-90,100,20): far.append((mesh('Distant building',[box(0,0,0,18,14,Rf.uniform(8,15),'Far%d'%Rf.randrange(4))]),(x+Rf.uniform(-1,1),-37,0)))
for i,(me,l) in enumerate(far): put('Street','City block',me,l)
# park the cars we already made
for q in(globals().get('CARS') or [os.path.join(os.path.expanduser('~'),'OneDrive','Documents','wanted-city-project','models','cars')]):
    for f,x,y,r in(('police.glb',-13,-16.0,math.pi/2),('sports.glb',2,-22.3,-math.pi/2),('sedan.glb',15,-16.0,math.pi/2)):
        fp=os.path.join(q,f)
        if not os.path.exists(fp): continue
        try:
            bf=set(D.objects); bpy.ops.import_scene.gltf(filepath=fp); new=[o for o in D.objects if o not in bf]
            e=D.objects.new(f[:-4].title()+' car',None); COL['Street'].objects.link(e); e.empty_display_size=.01
            for o in new:
                for c in list(o.users_collection): c.objects.unlink(o)
                COL['Street'].objects.link(o)
                if o.parent is None: o.parent=e
            e.location=(x,y,.05); e.rotation_euler=(0,0,r); JOBS['Street'].append((e,Vector(e.location),True))
        except Exception: traceback.print_exc()
bpy.ops.object.select_all(action='DESELECT')
print('PIECES',{k:len(v) for k,v in JOBS.items()},'TRIS',sum(sum(len(p.vertices)-2 for p in o.data.polygons) for o in sc.objects if o.type=='MESH'))
world=D.worlds.new('Evening sky'); sc.world=world; world.use_nodes=True; wt_=world.node_tree; bg=next(n for n in wt_.nodes if n.type=='BACKGROUND'); sky=wt_.nodes.new('ShaderNodeTexSky')
for k in('MULTIPLE_SCATTERING','NISHITA','SINGLE_SCATTERING'):
    try: sky.sky_type=k; break
    except Exception: pass
for a_,v_ in(('sun_disc',False),('sun_elevation',math.radians(14)),('sun_rotation',math.radians(240)),('altitude',60),('air_density',1.3),('aerosol_density',1.6),('dust_density',1.6),('ozone_density',1.2)):
    try: setattr(sky,a_,v_)
    except Exception: pass
wt_.links.new(sky.outputs[0],bg.inputs[0]); bg.inputs[1].default_value=.20
sl=D.lights.new('Evening sun','SUN'); sl.energy=4.2; sl.angle=math.radians(.6); sl.color=(1,.70,.42); so=D.objects.new('Evening sun',sl); sc.collection.objects.link(so)
def sun_at(el,az): so.rotation_euler=(math.radians(90-el),0,math.radians(az))
sun_at(23,-60)
for n_,p_,e_,c_ in(('Cafe light',(-5.9,-5.6,3.0),70,(1,.72,.42)),('Books light',(5.9,-5.6,3.0),70,(1,.74,.46)),('Market light',(17.5,-4.4,3.2),130,(1,.86,.66)),('Lobby light',(-20,-5.2,4.8),160,(1,.82,.6)),('Cafe glow',(-5.9,-8.3,2.6),30,(1,.6,.35)),('Market glow',(17.5,-7.6,2.8),45,(1,.75,.5))):
    q_=D.lights.new(n_,'POINT'); q_.energy=e_; q_.color=c_; q_.shadow_soft_size=.5; o_=D.objects.new(n_,q_); o_.location=p_; sc.collection.objects.link(o_)
cd=D.cameras.new('Street camera'); cam_o=D.objects.new('Street camera',cd); sc.collection.objects.link(cam_o); sc.camera=cam_o; cd.lens=23; cam_o.location=(27.5,-28.2,1.8); cam_o.rotation_euler=(Vector((0,-6,7.6))-cam_o.location).to_track_quat('-Z','Y').to_euler(); cd.clip_end=1500
sc.view_settings.view_transform='AgX'
try: sc.view_settings.look='AgX - Medium High Contrast'
except Exception: pass
sc.view_settings.exposure=.75; sc.render.resolution_x=1920; sc.render.resolution_y=1080
for k_ in('BLENDER_EEVEE','BLENDER_EEVEE_NEXT'):
    try: sc.render.engine=k_; break
    except Exception: pass
# ------------------------------------------------ the crew
CREW=[('Tower','Tower crew',(.16,.55,1)),('Apartment','Apartment crew',(1,.32,.22)),('Shop','Shop crew',(1,.72,.10)),('Street','Street crew',(.22,.85,.42))]
SPAN=55.0      # seconds the whole build takes
def ease(t): return t*t*(3-2*t)
class Worker:
    def __init__(s,key,label,col):
        s.col=col; s.label=label; s.jobs=JOBS[key]; s.i=0; s.t=0; s.rng=random.Random(key); s.home=Vector((sum(j[1].x for j in s.jobs)/len(s.jobs),-30,3)); s.pos=s.home.copy(); s.prev=s.pos.copy(); s.click=0; s.name=''
        wt=[.13 if j[0].name.startswith('City block') else 1.25 if j[2] else .85 for j in s.jobs]; s.dur=[SPAN*w/sum(wt) for w in wt]
        s.dur=s.dur if s.dur else []
        for o,l,b in s.jobs: o['rot']=list(o.rotation_euler); o.scale=(.0001,)*3
        s.start()
    def start(s):
        if s.i<len(s.jobs): _,l,_=s.jobs[s.i]; s.src=Vector((l.x+s.rng.uniform(-7,7),-29+s.rng.uniform(-3,2),s.rng.uniform(1,7)+l.z*.35)); s.prev=s.pos.copy()
    def step(s,dt):
        s.click=max(0,s.click-dt*3)
        if s.i>=len(s.jobs): s.pos=s.pos.lerp(s.home,min(1,dt*1.5)); s.name='done'; return
        o,l,b=s.jobs[s.i]; s.t+=dt/s.dur[s.i]; t=s.t; s.name=o.name.split('.')[0]; r=Euler(o['rot'])
        if t<.26: s.pos=s.prev.lerp(s.src,ease(t/.26))                              # go and fetch it
        elif t<.88:                                                                  # carry it
            k=(t-.26)/.62; e=ease(k); p=s.src.lerp(l+Vector((0,0,1.2)),e); p.z+=math.sin(k*math.pi)*3.0; s.pos=p; o.location=p
            q=min(1,k*3.2); o.scale=(q,q,q); w=(1-e)*.35; o.rotation_euler=(r.x+w*.4,r.y+w*.3,r.z+w*1.6)
        elif t<1:                                                                    # drop it
            k=(t-.88)/.12; o.location=l+Vector((0,0,1.2*(1-k*k))); o.scale=(1,1,1); o.rotation_euler=r; s.pos=o.location.copy()
        else:
            o.location=l; o.scale=(1,1,1); o.rotation_euler=r; s.click=1; s.i+=1; s.t=0; s.start()
workers=[Worker(*c) for c in CREW]
def finish():
    for w in workers:
        for o,l,b in w.jobs: o.location=l; o.scale=(1,1,1); o.rotation_euler=o['rot'] if 'rot' in o else o.rotation_euler
    for o in sc.objects:
        if 'rot' in o: del o['rot']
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
def cam(el,done):
    k=min(el/(SPAN+1),1); ang=math.radians(-34+62*ease(k)); dist=84-18*math.sin(k*math.pi)+14*k; z=13+11*k
    for ar,sp in view():
        r=sp.region_3d; r.view_perspective='PERSP'; r.view_location=(-2,-6,z); r.view_distance=dist; r.view_rotation=Euler((math.radians(77),0,ang)).to_quaternion(); ar.tag_redraw()
def tick():
    try:
        now=time.perf_counter(); dt=min(now-(st['last'] or now),.12); st['last']=now
        if not st.get('fin'):
            if advance(dt): st['fin']=now; finish()
            cam(st['el'],False); return .016
        f=min((now-st['fin'])/5,1)
        for ar,sp in view():                                  # fly down to the street camera
            rr=sp.region_3d; e=ease(f); q0=Euler((math.radians(77),0,math.radians(28))).to_quaternion(); q1=cam_o.matrix_world.to_quaternion(); d1=30; p1=cam_o.location+q1@Vector((0,0,-d1)); rr.view_rotation=q0.slerp(q1,e); rr.view_distance=98+(d1-98)*e; rr.view_location=Vector((-2,-6,24)).lerp(p1,e); ar.tag_redraw()
        if f<1: advance(dt); return .016
        for ar,sp in view():                                  # real sunlight, shadows and reflections
            sp.region_3d.view_perspective='CAMERA'; sp.overlay.show_overlays=False; sp.shading.type='RENDERED'; sp.region_3d.view_camera_zoom=29; sp.region_3d.view_camera_offset=(0,0); sp.show_region_toolbar=False; sp.show_gizmo=False
        try: sc.eevee.use_raytracing=True; sc.eevee.taa_samples=48
        except Exception: pass
        if st['h']: bpy.types.SpaceView3D.draw_handler_remove(st['h'],'WINDOW'); st['h']=None
        for ar,sp in view(): ar.tag_redraw()
        if st['err']: D.texts.new('crew_error').write(st['err'])
        return None
    except Exception:
        st['err']=traceback.format_exc(); finish(); D.texts.new('crew_error').write(st['err'])
        if st['h']: bpy.types.SpaceView3D.draw_handler_remove(st['h'],'WINDOW'); st['h']=None
        return None
if not bpy.app.background and C.window:
    for ar,sp in view():
        sp.shading.type='MATERIAL'; sp.shading.use_scene_lights=True; sp.shading.use_scene_world=True; sp.lens=50; sp.overlay.show_overlays=True; sp.clip_end=1000; sp.overlay.show_floor=False; sp.overlay.show_axis_x=False; sp.overlay.show_axis_y=False; sp.overlay.show_cursor=False; sp.overlay.show_text=False; sp.overlay.show_object_origins=False; sp.overlay.show_extras=False
    st['h']=bpy.types.SpaceView3D.draw_handler_add(draw,(),'WINDOW','POST_PIXEL'); bpy.app.timers.register(tick,first_interval=1.5)
