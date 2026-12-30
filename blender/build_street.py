"""Wanted City street: a glass tower, a brick apartment and a corner shop.
Run in Blender (4.2 or newer). Four drawn cursors carry the pieces into place.
Every building is its own collection, made of separate pieces you can move and edit."""
import bpy, bmesh, math, random, time, os, traceback
from mathutils import Vector, Matrix, Euler
C=bpy.context; D=bpy.data; R=random.Random(7)
sc=D.scenes.new('Wanted City Street')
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
def noisy(n,c,c2,scale,rough,bump=.15):
    m,b=mat(n,c,0,rough); t=m.node_tree; uv=t.nodes.new('ShaderNodeTexCoord'); no=t.nodes.new('ShaderNodeTexNoise'); no.inputs['Scale'].default_value=scale; no.inputs['Detail'].default_value=6
    r=t.nodes.new('ShaderNodeValToRGB'); r.color_ramp.elements[0].position=.35; r.color_ramp.elements[1].position=.68; r.color_ramp.elements[0].color=(*c,1); r.color_ramp.elements[1].color=(*c2,1)
    bu=t.nodes.new('ShaderNodeBump'); bu.inputs['Strength'].default_value=bump
    t.links.new(uv.outputs['UV'],no.inputs['Vector']); t.links.new(no.outputs[0],r.inputs[0]); t.links.new(r.outputs[0],b.inputs['Base Color']); t.links.new(no.outputs[0],bu.inputs['Height']); t.links.new(bu.outputs[0],b.inputs['Normal'])
def brick(n,c1,c2,mortar,scale=1.0):
    m,b=mat(n,c1,0,.85); t=m.node_tree; uv=t.nodes.new('ShaderNodeTexCoord'); k=t.nodes.new('ShaderNodeTexBrick')
    for i,v in(('Color1',(*c1,1)),('Color2',(*c2,1)),('Mortar',(*mortar,1)),('Scale',scale),('Mortar Size',.010),('Brick Width',.30),('Row Height',.10)): k.inputs[i].default_value=v
    bu=t.nodes.new('ShaderNodeBump'); bu.inputs['Strength'].default_value=.35; bu.invert=True
    t.links.new(uv.outputs['UV'],k.inputs['Vector']); t.links.new(k.outputs['Color'],b.inputs['Base Color']); t.links.new(k.outputs['Fac'],bu.inputs['Height']); t.links.new(bu.outputs[0],b.inputs['Normal'])
brick('Brick',(.30,.085,.05),(.40,.13,.075),(.42,.38,.33)); brick('Plaster',(.72,.60,.42),(.75,.63,.45),(.66,.55,.39))
noisy('Concrete',(.40,.39,.37),(.52,.51,.48),1.2,.85); noisy('Asphalt',(.035,.036,.038),(.065,.065,.068),6,.9,.3); noisy('Pavement',(.36,.345,.32),(.45,.43,.40),2.5,.85); noisy('Leaf',(.035,.11,.02),(.09,.22,.04),5,.8,.6); noisy('Wood',(.23,.12,.055),(.33,.18,.085),3,.6)
mat('GlassBlue',(.045,.12,.19),.85,.06,0,.5); mat('GlassBlue2',(.07,.17,.25),.85,.10,0,.5); mat('GlassDark',(.02,.03,.04),.6,.06,0,.5)
mat('WinLit',(1,.72,.36),0,.5,1.3); mat('ShopLit',(1,.84,.60),0,.4,1.1); mat('Steel',(.55,.57,.60),.9,.3); mat('Dark',(.025,.027,.03),.4,.45); mat('White',(.82,.81,.78),0,.5); mat('Stone',(.62,.57,.48),0,.75)
mat('Red',(.55,.035,.03),0,.55); mat('Green',(.03,.22,.12),0,.5); mat('Yellow',(.85,.55,.04),0,.5); mat('Line',(.8,.8,.76),0,.7); mat('LineY',(.82,.52,.06),0,.7); mat('NeonPink',(1,.09,.38),0,.3,5); mat('NeonBlue',(.1,.55,1),0,.3,5); mat('Lamp',(1,.78,.45),0,.3,7); mat('GreenLight',(.05,1,.3),0,.3,5)
# ------------------------------------------------ mesh helpers
def box(x,y,z,sx,sy,sz,m): return('b',x,y,z,sx,sy,sz,m)      # centre x,y and BOTTOM z
def cyl(p0,p1,r0,r1,m,n=10): return('c',p0,p1,r0,r1,m,n)
def ball(x,y,z,rx,ry,rz,m,s=2): return('s',x,y,z,rx,ry,rz,m,s)
def mesh(name,prims):
    bm=bmesh.new(); uv=bm.loops.layers.uv.new('UVMap'); mats=[]
    def mi(m):
        if m not in mats: mats.append(m)
        return mats.index(m)
    for p in prims:
        n0=len(bm.faces)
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
    p=[box(0,0,0,w-.5,w-.5,h,'Dark')]; n=10; s=(w-.3)/n
    for side in range(4):
        for k in range(n):
            u=-(w-.3)/2+s*(k+.5); g='WinLit' if R.random()<.10 else R.choice(['GlassBlue','GlassBlue','GlassBlue2'])
            for z,zh,mm in((.0,.62,'GlassDark'),(.70,h-.78,g)):
                a=(u,-(w/2-.2)) if side==0 else (u,w/2-.2) if side==1 else (-(w/2-.2),u) if side==2 else (w/2-.2,u)
                p.append(box(a[0],a[1],z,s-.07 if side<2 else .10,.10 if side<2 else s-.07,zh,mm))
        if fins:
            for k in range(0,n+1,2):
                u=-(w-.3)/2+s*k; a=(u,-(w/2-.02)) if side==0 else (u,w/2-.02) if side==1 else (-(w/2-.02),u) if side==2 else (w/2-.02,u)
                p.append(box(a[0],a[1],0,.10 if side<2 else .34,.34 if side<2 else .10,h,'Steel'))
    p.append(box(0,0,.60,w-.14,w-.14,.12,'Steel')); return p
put('Tower','Tower base',mesh('Tower base',[box(0,0,0,W+1,W+1,.35,'Stone'),box(0,-W/2-1,0,7,1.4,.17,'Stone')]),(TX,0,.15),big=True)
lob=[box(0,0,0,W-1.6,W-1.6,6,'Dark')]
for side in range(4):
    for k in range(5):
        u=-W/2+1.6+k*3.2; a=(u,-W/2+.75) if side==0 else (u,W/2-.75) if side==1 else (-W/2+.75,u) if side==2 else (W/2-.75,u)
        lob.append(box(a[0],a[1],.1,3.0 if side<2 else .12,.12 if side<2 else 3.0,5.6,'ShopLit' if side==0 and k in(1,2,3) else 'GlassDark'))
put('Tower','Lobby',mesh('Lobby',lob),(TX,0,.5),big=True)
colm=mesh('Column',[box(0,0,0,.9,.9,5.9,'Stone'),box(0,0,0,1.15,1.15,.4,'Stone'),box(0,0,5.55,1.15,1.15,.35,'Stone')])
for x in(-7.4,-3.7,3.7,7.4): put('Tower','Column',colm,(TX+x,-7.4,.5))
put('Tower','Entrance roof',mesh('Entrance roof',[box(0,0,0,7.6,3.2,.22,'Steel'),box(0,-1.62,.02,7.6,.06,.18,'NeonBlue'),cyl((-3,-1.2,.2),(-3,1.5,1.7),.03,.03,'Steel',6),cyl((3,-1.2,.2),(3,1.5,1.7),.03,.03,'Steel',6)]),(TX,-9.2,4.2))
put('Tower','Doors',mesh('Doors',[box(0,0,0,3.4,.16,3.1,'Steel')]+[box(x,-.06,.1,1.45,.12,2.8,'GlassDark') for x in(-.8,.8)]+[box(x,-.16,1.0,.05,.08,1.0,'Steel') for x in(-.16,.16)]),(TX,-7.55,.5))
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
    b(0,-.08,zs,ww,.06,wh,'WinLit' if lit else 'GlassDark')
    for s in(-1,1): b(s*(ww/2-.04),-.03,zs,.08,.12,wh,'White')
    b(0,-.03,zs+wh*.5-.03,ww,.12,.07,'White'); b(0,-.03,zs+wh-.07,ww,.12,.07,'White'); b(0,-.03,zs,ww,.12,.06,'White'); b(0,-.03,zs,.05,.10,wh,'White')
    b(0,.10,zs-.12,ww+.36,.42,.12,'Stone'); b(0,.06,zs+wh,ww+.4,.40,.24,'Stone')
    return p
def apt_floor(w,d,h,m='Brick'):
    p=[box(0,0,0,w-.5,d-.5,h,'Dark')]; nx=round(w/3.2); ny=int((d-.7)/3.2); wx=w/nx; wy=(d-.72)/ny
    for k in range(nx):
        for f,y in((0,-d/2+.18),(1,d/2-.18)): p+=wall_bay(-w/2+wx*(k+.5),y,f,h,R.random()<.28,m,wx)
    for k in range(ny):
        for f,x in((2,-w/2+.18),(3,w/2-.18)): p+=wall_bay(x,-d/2+.36+wy*(k+.5),f,h,R.random()<.28,m,wy)
    p.append(box(0,0,h-.10,w+.10,d+.10,.10,'Stone')); return p
put('Apartment','Apartment base',mesh('Apartment base',[box(0,0,0,AW+.4,AD+.4,.35,'Stone')]),(AX,0,.15),big=True)
g=[box(0,.3,0,AW-.6,AD-1.2,3.6,'Dark'),box(0,0,3.6,AW+.2,AD+.2,.5,'Stone')]
for x in(-7.75,-4.0,-1.35,1.35,4.0,7.75): g.append(box(x,-AD/2+.25,0,.5,.5,3.6,'Stone'))
for x,w in((-5.87,3.2),(-2.67,2.1),(2.67,2.1),(5.87,3.2)): g+=[box(x,-AD/2+.35,.55,w,.08,2.5,'ShopLit'),box(x,-AD/2+.3,0,w,.2,.55,'Wood'),box(x,-AD/2+.28,3.05,w,.2,.55,'Green'),box(x,-AD/2+.28,.55,.06,.12,2.5,'Dark')]
g+=[box(0,-AD/2+.35,0,2.2,.10,3.0,'Wood'),box(-.5,-AD/2+.27,.3,.8,.06,2.3,'GlassDark'),box(.5,-AD/2+.27,.3,.8,.06,2.3,'GlassDark'),box(0,-AD/2+.2,3.0,2.2,.5,.6,'Stone')]
for s in(-1,1): g+=[box(s*(AW/2-.15),0,0,.3,AD-.2,3.6,'Brick')]
g.append(box(0,AD/2-.15,0,AW-.2,.3,3.6,'Brick'))
put('Apartment','Ground floor',mesh('Ground floor',g),(AX,0,.5),big=True)
af=[mesh('Brick floor %d'%i,apt_floor(AW,AD,3.2)) for i in range(3)]
for k in range(5): put('Apartment','Brick floor %d'%(k+2),af[k%3],(AX,0,4.6+k*3.2),big=True)
atop=4.6+5*3.2
corn=[box(0,0,0,AW+.5,AD+.5,.25,'Stone'),box(0,0,.25,AW+.9,AD+.9,.22,'Stone'),box(0,-AD/2,.47,AW+.3,.35,.75,'Brick'),box(0,AD/2,.47,AW+.3,.35,.75,'Brick'),box(-AW/2,0,.47,.35,AD,.75,'Brick'),box(AW/2,0,.47,.35,AD,.75,'Brick'),box(0,-AD/2,1.22,AW+.5,.5,.12,'Stone')]
corn+=[box(-AW/2+.5+k*.75,-AD/2-.36,-.28,.22,.30,.30,'Stone') for k in range(21)]
put('Apartment','Cornice',mesh('Cornice',corn),(AX,0,atop),big=True)
bal=[box(0,-.65,0,2.7,1.3,.16,'Concrete'),box(0,-1.27,1.05,2.7,.06,.06,'Dark')]+[box(-1.3+k*.2,-1.27,.16,.03,.03,.9,'Dark') for k in range(14)]
for s in(-1.32,1.32): bal+=[box(s,-.65,1.05,.06,1.3,.06,'Dark')]+[box(s,-.15-.22*k,.16,.03,.03,.9,'Dark') for k in range(6)]
bal+=[box(-.85,-1.05,.16,.5,.28,.26,'Wood'),ball(-.85,-1.05,.55,.30,.2,.22,'Leaf',1)]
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
def awning(w,c): return [box(-w/2+.2+.4*i,0,0,.4,1.5,.07,c if i%2==0 else 'White') for i in range(int(w/.4))]+[box(-w/2+.2+.4*i,-.74,-.24,.4,.05,.26,c if i%2==0 else 'White') for i in range(int(w/.4))]
for x,c in((-5.87,'Red'),(5.87,'Green')): o=put('Apartment','Awning',mesh('Awning',awning(3.6,c)),(AX+x,-AD/2-.62,3.35)); o.rotation_euler=(math.radians(14),0,0)
# ------------------------------------------------ corner shop: 12 x 12 m, 2 floors
SX=17.5; SW=12
put('Shop','Shop base',mesh('Shop base',[box(0,0,0,SW+.4,SW+.4,.35,'Stone')]),(SX,0,.15),big=True)
s=[box(.2,.4,0,SW-1.2,SW-1.2,3.7,'Dark'),box(0,0,3.7,SW+.1,SW+.1,.35,'White')]
for k in range(4): s+=[box(-SW/2+.25+k*(SW-.5)/3,-SW/2+.25,0,.5,.5,3.7,'Plaster'),box(-SW/2+.25,-SW/2+.25+k*(SW-.5)/3,0,.5,.5,3.7,'Plaster')]
for k in range(3):
    u=-SW/2+.25+(k+.5)*(SW-.5)/3
    if k!=1: s+=[box(u,-SW/2+.35,.6,3.3,.08,2.6,'ShopLit'),box(u,-SW/2+.3,0,3.3,.2,.6,'Green'),box(u,-SW/2+.28,.6,.07,.12,2.6,'White')]
    else: s+=[box(u,-SW/2+.35,0,3.3,.08,3.2,'GlassDark'),box(u,-SW/2+.27,0,.07,.12,3.0,'White'),box(u-.25,-SW/2+.2,1,.05,.08,.6,'Steel'),box(u+.25,-SW/2+.2,1,.05,.08,.6,'Steel')]
    s+=[box(-SW/2+.35,u,.6,.08,3.3,2.6,'ShopLit'),box(-SW/2+.3,u,0,.2,3.3,.6,'Green'),box(-SW/2+.28,u,.6,.12,.07,2.6,'White')]
s+=[box(SW/2-.15,0,0,.3,SW,3.7,'Plaster'),box(0,SW/2-.15,0,SW,.3,3.7,'Plaster'),box(0,-SW/2+.25,3.2,SW,.4,.5,'Green'),box(-SW/2+.25,0,3.2,.4,SW,.5,'Green')]
put('Shop','Shop floor',mesh('Shop floor',s),(SX,0,.5),big=True)
put('Shop','Upper floor',mesh('Upper floor',apt_floor(SW,SW,3.3,'Plaster')),(SX,0,4.55),big=True)
put('Shop','Roof edge',mesh('Roof edge',[box(0,0,0,SW+.5,SW+.5,.25,'White'),box(0,-SW/2,.25,SW+.2,.3,.8,'Plaster'),box(0,SW/2,.25,SW+.2,.3,.8,'Plaster'),box(-SW/2,0,.25,.3,SW,.8,'Plaster'),box(SW/2,0,.25,.3,SW,.8,'Plaster'),box(0,0,1.05,SW+.4,SW+.4,.0+.08,'White')]),(SX,0,7.85),big=True)
for x,c in((-3.9,'Red'),(3.9,'Red')): o=put('Shop','Awning',mesh('Awning',awning(3.6,c)),(SX+x,-SW/2-.62,3.45)); o.rotation_euler=(math.radians(14),0,0)
put('Shop','Sign board',mesh('Sign board',[box(0,0,0,8.4,.25,1.7,'Dark'),box(0,-.14,.06,8.2,.04,.07,'NeonPink'),box(0,-.14,1.57,8.2,.04,.07,'NeonPink'),cyl((-3,.1,-.6),(-3,.1,0),.06,.06,'Steel',6),cyl((3,.1,-.6),(3,.1,0),.06,.06,'Steel',6)]),(SX,-SW/2-.1,9.5))
put('Shop','Market sign',text('VERANO MARKET',.84,'Lamp',.05),(SX,-SW/2-.30,10.36))
put('Shop','Air conditioner',ac,(SX+3,2,8.95)); put('Shop','Air conditioner',ac,(SX-2,3,8.95))
def crate(m,c): return mesh('Crate',[box(0,0,0,.95,.65,.30,'Wood')]+[ball(-.33+.22*(i%4),-.18+.18*(i//4),.36,.12,.10,.10,c,1) for i in range(12)])
for x,c in((-5.1,'Red'),(-4.0,'Yellow'),(-2.9,'Leaf'),(2.9,'Yellow'),(4.0,'Red'),(5.1,'Leaf')): put('Shop','Fruit stand',crate('Wood',c),(SX+x,-SW/2-.62,.95))
put('Shop','Stand table',mesh('Stand table',[box(x,0,0,3.4,.8,.08,'Wood') for x in(-4,4)]+[box(x+d,0,-.60,.08,.6,.60,'Wood') for x in(-4,4) for d in(-1.5,1.5)]),(SX,-SW/2-.62,.87))
# ------------------------------------------------ street
put('Street','Road',mesh('Road',[box(0,0,0,66,11,.10,'Asphalt')]),(0,-19.5,-.05),big=True)
pv=mesh('Pavement',[box(x*2.2,y*2.2,0,2.16,2.16,.16,'Pavement') for x in range(5) for y in range(2)]+[box(4.4,1.1,-.02,11,4.4,.12,'Dark')])
for k in range(6): put('Street','Pavement',pv,(-31.9+k*11,-12.6,-.01),big=True)
put('Street','Ground',mesh('Ground',[box(0,0,0,66,19.5,.12,'Concrete')]),(0,-.5,.0),big=True)
put('Street','Far pavement',mesh('Far pavement',[box(0,0,0,66,3,.15,'Pavement')]),(0,-26.5,0),big=True)
kb=mesh('Kerb',[box(0,0,0,33,.28,.2,'Stone')])
for x in(-16.5,16.5): put('Street','Kerb',kb,(x,-13.9,0))
put('Street','Centre line',mesh('Centre line',[box(-31+k*4,0,0,2.2,.14,.012,'LineY') for k in range(16) if not 19<-31+k*4<31]),(0,-19.5,.05))
put('Street','Crossing',mesh('Crossing',[box(0,-4.5+k*1.0,0,3.4,.55,.012,'Line') for k in range(10)]),(26,-19.5,.052))
lp=mesh('Street lamp',[cyl((0,0,0),(0,0,.5),.16,.12,'Dark',10),cyl((0,0,.5),(0,0,6.4),.08,.06,'Dark',8),cyl((0,0,6.4),(0,-.7,7.0),.05,.05,'Dark',8),cyl((0,-.7,7.0),(0,-1.9,7.1),.05,.05,'Dark',8),box(0,-1.95,6.98,.34,.75,.12,'Dark'),box(0,-1.95,6.94,.26,.6,.05,'Lamp')])
for x in(-28,-12,8,24): put('Street','Street lamp',lp,(x,-13.3,.15))
def tree(i): return mesh('Tree %d'%i,[box(0,0,-.02,1.5,1.5,.05,'Dark'),cyl((0,0,0),(.1,0,2.6),.17,.11,'Wood',8),cyl((.1,0,2.4),(.7,.2,3.6),.08,.04,'Wood',6),cyl((.1,0,2.4),(-.6,-.1,3.7),.08,.04,'Wood',6)]+[ball(R.uniform(-.9,.9),R.uniform(-.9,.9),R.uniform(3.4,4.9),R.uniform(.8,1.2),R.uniform(.8,1.2),R.uniform(.7,1.0),'Leaf',2) for _ in range(8)])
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
# ------------------------------------------------ the crew
CREW=[('Tower','Tower crew',(.16,.55,1)),('Apartment','Apartment crew',(1,.32,.22)),('Shop','Shop crew',(1,.72,.10)),('Street','Street crew',(.22,.85,.42))]
SPAN=48.0      # seconds the whole build takes
def ease(t): return t*t*(3-2*t)
class Worker:
    def __init__(s,key,label,col):
        s.col=col; s.label=label; s.jobs=JOBS[key]; s.i=0; s.t=0; s.rng=random.Random(key); s.home=Vector((sum(j[1].x for j in s.jobs)/len(s.jobs),-30,3)); s.pos=s.home.copy(); s.prev=s.pos.copy(); s.click=0; s.name=''
        wt=[1.25 if j[2] else .85 for j in s.jobs]; s.dur=[SPAN*w/sum(wt) for w in wt]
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
        cam(SPAN+1,True)
        if now-st['fin']<4: advance(dt); return .03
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
        sp.shading.type='MATERIAL'; sp.overlay.show_overlays=True; sp.clip_end=1000; sp.overlay.show_floor=False; sp.overlay.show_axis_x=False; sp.overlay.show_axis_y=False; sp.overlay.show_cursor=False; sp.overlay.show_text=False; sp.overlay.show_object_origins=False; sp.overlay.show_extras=False
    st['h']=bpy.types.SpaceView3D.draw_handler_add(draw,(),'WINDOW','POST_PIXEL'); bpy.app.timers.register(tick,first_interval=1.5)
