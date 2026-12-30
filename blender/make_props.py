"""Things people carry and cafe furniture for Wanted City. Run: python make_props.py out_dir"""
import bpy,bmesh,math,sys,os
from mathutils import Vector,Matrix
OUT=sys.argv[-1]; os.makedirs(OUT,exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True); S=bpy.context.scene
MATS={}
def mat(name,col,rough=.6,metal=0.):
    if name in MATS: return MATS[name]
    m=bpy.data.materials.new(name); m.use_nodes=True; b=m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value=(*col,1); b.inputs['Roughness'].default_value=rough; b.inputs['Metallic'].default_value=metal; MATS[name]=m; return m
def new(name):
    me=bpy.data.meshes.new(name); ob=bpy.data.objects.new(name,me); S.collection.objects.link(ob); return ob,bmesh.new()
def done(ob,bm,mats):
    for m in mats: ob.data.materials.append(m)
    bm.to_mesh(ob.data); bm.free()
    for p in ob.data.polygons: p.use_smooth=True
    ob.data.update(); return ob
def lathe(bm,prof,seg,mi=0,cap=True,z0=0):
    """prof = [(radius,height)], turned around the up axis"""
    rings=[]
    for r,z in prof: rings.append([bm.verts.new((r*math.cos(a),r*math.sin(a),z)) for a in [i*2*math.pi/seg for i in range(seg)]])
    for a,b in zip(rings,rings[1:]):
        for i in range(seg):
            f=bm.faces.new((a[i],a[(i+1)%seg],b[(i+1)%seg],b[i])); f.material_index=mi
    if cap:
        if prof[0][0]>0: f=bm.faces.new(rings[0][::-1]); f.material_index=mi
        if prof[-1][0]>0: f=bm.faces.new(rings[-1]); f.material_index=mi
    return rings
def box(bm,c,s,mi=0,bev=0.):
    r=bmesh.ops.create_cube(bm,size=1.0); vs=r['verts']
    for v in vs: v.co=Vector((v.co.x*s[0]+c[0],v.co.y*s[1]+c[1],v.co.z*s[2]+c[2]))
    fs=list({f for v in vs for f in v.link_faces})
    for f in fs: f.material_index=mi
    if bev: bmesh.ops.bevel(bm,geom=list({e for v in vs for e in v.link_edges})+vs,offset=bev,segments=2,affect='EDGES')
    return vs
def tube(bm,pts,r,seg=8,mi=0):
    rings=[]
    for i,p in enumerate(pts):
        p=Vector(p); d=(Vector(pts[min(i+1,len(pts)-1)])-Vector(pts[max(i-1,0)])).normalized(); a=d.orthogonal().normalized(); b=d.cross(a)
        rings.append([bm.verts.new(p+(a*math.cos(t)+b*math.sin(t))*r) for t in [k*2*math.pi/seg for k in range(seg)]])
    for x,y in zip(rings,rings[1:]):
        for k in range(seg): f=bm.faces.new((x[k],x[(k+1)%seg],y[(k+1)%seg],y[k])); f.material_index=mi
def arc(c,w,h,n=9,y=0.):
    return [(c[0]+w*math.cos(t),c[1]+y,c[2]+h*math.sin(t)) for t in [math.pi*i/(n-1) for i in range(n)]]
paper=mat('paper',(.82,.74,.58),.85); white=mat('white paper',(.86,.86,.83),.8); lid=mat('lid',(.03,.03,.035),.45); brown=mat('kraft',(.42,.27,.13),.9); band=mat('band',(.12,.30,.22),.7)
leather=mat('leather',(.10,.045,.025),.45); black=mat('black',(.015,.015,.017),.35); metal=mat('metal',(.75,.72,.65),.3,1.); screen=mat('screen',(.004,.006,.010),.08)
# ---- coffee cup: the grip point is the middle of the cup
ob,bm=new('cup'); lathe(bm,[(0,-.055),(.031,-.055),(.0415,.055),(.0435,.057)],20,0); lathe(bm,[(.0445,.057),(.0445,.066),(.036,.072),(.012,.074),(0,.074)],20,1); lathe(bm,[(.0368,-.012),(.0395,-.012),(.0405,.022),(.0378,.022)],20,2,cap=False); done(ob,bm,[white,lid,band])
# ---- shopping bag: hangs from the handles; origin = where the hand holds it
ob,bm=new('bag'); box(bm,(0,0,-.26),(.30,.12,.36),0,.004); box(bm,(0,-.061,-.20),(.22,.004,.12),1)
for x in(-.06,.06):
    pass
tube(bm,arc((0,0,-.085),.07,.085),.0045,6,2); done(ob,bm,[brown,band,brown])
ob,bm=new('bag_white'); box(bm,(0,0,-.25),(.34,.11,.32),0,.004); box(bm,(0,-.056,-.22),(.18,.004,.10),1); tube(bm,arc((0,0,-.095),.075,.09),.0045,6,2); done(ob,bm,[white,mat('logo red',(.55,.04,.05),.6),white])
# ---- handbag
ob,bm=new('handbag'); box(bm,(0,0,-.30),(.30,.11,.21),0,.018); box(bm,(0,-.056,-.25),(.06,.006,.03),1); tube(bm,arc((0,0,-.20),.10,.19,13),.007,8,0); done(ob,bm,[mat('bag tan',(.36,.18,.08),.5),metal])
# ---- briefcase
ob,bm=new('briefcase'); box(bm,(0,0,-.21),(.44,.10,.32),0,.008); box(bm,(0,0,-.05),(.15,.018,.012),1); box(bm,(-.065,0,-.035),(.012,.018,.035),1); box(bm,(.065,0,-.035),(.012,.018,.035),1)
for x in(-.12,.12): box(bm,(x,-.051,-.07),(.03,.004,.02),2)
done(ob,bm,[black,leather,metal])
# ---- cigarette: origin between the fingers, points forward (-y)
ob,bm=new('cigarette'); r=.0042
v=lathe(bm,[(0,0),(r,0),(r,.024)],8,0,cap=False); lathe(bm,[(r,.024),(r,.082),(r*.8,.085),(0,.085)],8,1,cap=False)
bmesh.ops.rotate(bm,verts=bm.verts[:],cent=(0,0,0),matrix=Matrix.Rotation(math.radians(90),3,'X')); bmesh.ops.translate(bm,verts=bm.verts[:],vec=(0,.01,0)); done(ob,bm,[mat('filter',(.75,.42,.15),.8),white])
# ---- newspaper, opened, held with both hands in front of the chest
ob,bm=new('newspaper'); pts=[]
for i,(x,y) in enumerate([(-.38,.04),(-.19,.0),(0,.03),(.19,0),(.38,.04)]):
    pass
vs=[[bm.verts.new((x,y+.02*math.sin(t*6),z)) for z in(-.20,0,.20) for t in [0]] for x,y in [(-.38,.05),(-.19,.0),(0,.035),(.19,0),(.38,.05)]]
for a,b in zip(vs,vs[1:]):
    for k in range(2): bm.faces.new((a[k],b[k],b[k+1],a[k+1]))
done(ob,bm,[mat('newsprint',(.70,.69,.64),.9)])
# ---- food
ob,bm=new('hotdog'); bun=lathe(bm,[(0,-.085),(.018,-.083),(.026,-.06),(.028,0),(.026,.06),(.018,.083),(0,.085)],10,0)
for v in bm.verts: v.co.x*=1.25
s=lathe(bm,[(0,-.10),(.011,-.098),(.013,-.08),(.013,.08),(.011,.098),(0,.10)],8,1)
for v in bm.verts[-50:]: v.co.x+=0.0; v.co.z+=0.0
bmesh.ops.rotate(bm,verts=bm.verts[:],cent=(0,0,0),matrix=Matrix.Rotation(math.radians(90),3,'X')); done(ob,bm,[mat('bun',(.62,.34,.12),.8),mat('sausage',(.40,.09,.05),.45)])
ob,bm=new('icecream'); lathe(bm,[(0,-.07),(.004,-.07),(.028,.04),(.030,.045)],12,0); lathe(bm,[(.029,.040),(.034,.055),(.033,.075),(.022,.092),(0,.098)],12,1); done(ob,bm,[mat('cone',(.70,.45,.18),.85),mat('scoop',(.88,.55,.62),.6)])
# ---- phone: screen faces -y, long side up
ob,bm=new('phone'); box(bm,(0,0,0),(.072,.008,.150),0,.005); box(bm,(0,-.0042,.0),(.064,.001,.138),1); done(ob,bm,[mat('phone body',(.02,.02,.025),.3,.6),screen])
# ---- cafe furniture
ob,bm=new('cafe_table'); lathe(bm,[(0,0),(.26,0),(.26,.02),(.05,.04),(.025,.05),(.025,.70),(.05,.715)],16,0); lathe(bm,[(0,.715),(.36,.715),(.36,.745),(0,.745)],24,1); done(ob,bm,[mat('iron',(.03,.03,.032),.4,.8),mat('marble',(.80,.78,.74),.25)])
ob,bm=new('cafe_chair'); m_=0
for x in(-.19,.19):
    for y in(-.19,.19): tube(bm,[(x*1.08,y*1.08,0),(x,y,.44)],.012,6,0)
lathe_s=[(0,.44),(.22,.44),(.22,.47),(0,.47)]; v=lathe(bm,lathe_s,20,1)
for y0 in(.20,):
    tube(bm,[(-.19,.19,.44),(-.21,.22,.62),(-.19,.23,.82)],.012,6,0); tube(bm,[(.19,.19,.44),(.21,.22,.62),(.19,.23,.82)],.012,6,0); tube(bm,[(-.19,.23,.82)]+[(.19*math.cos(math.pi-t*math.pi),.23+.05*math.sin(t*math.pi),.82) for t in [i/8 for i in range(1,8)]]+[(.19,.23,.82)],.014,6,1)
    tube(bm,[(-.19,.215,.66),(0,.245,.66),(.19,.215,.66)],.01,6,0)
done(ob,bm,[mat('iron',(.03,.03,.032),.4,.8),mat('rattan',(.45,.30,.15),.8)])
ob,bm=new('parasol'); lathe(bm,[(0,0),(.22,0),(.22,.05),(.02,.07),(.02,2.25),(0,2.3)],12,0); lathe(bm,[(.02,2.36),(1.25,2.05),(1.25,2.0),(.02,2.3)],16,1); done(ob,bm,[mat('iron',(.03,.03,.032),.4,.8),mat('canvas',(.85,.82,.72),.85)])
ob,bm=new('saucer_cup'); lathe(bm,[(0,0),(.07,0),(.075,.008),(0,.004)],16,0); lathe(bm,[(0,.006),(.028,.006),(.040,.05),(.036,.05),(.024,.012)],16,0,cap=False); done(ob,bm,[white])
for o in S.objects: o.select_set(True)
bpy.ops.export_scene.gltf(filepath=OUT+'/props.glb',export_format='GLB',use_selection=True,export_yup=True,export_apply=True)
# picture to check
for i,o in enumerate(S.objects): o.location=((i%7)*.9-2.7,0,(i//7)*-1.2)
c=bpy.data.cameras.new('c'); co=bpy.data.objects.new('c',c); S.collection.objects.link(co); S.camera=co; co.location=(0,-6.5,-.2); co.rotation_euler=(math.radians(88),0,0); c.lens=40
w=bpy.data.worlds.new('w'); S.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(.6,.65,.7,1)
l=bpy.data.lights.new('k','SUN'); l.energy=3; lo=bpy.data.objects.new('k',l); S.collection.objects.link(lo); lo.rotation_euler=(math.radians(50),0,math.radians(30))
for o in S.objects:
    if o.type=='MESH' and o.name not in('cafe_table','cafe_chair','parasol'): o.scale=(3,3,3)
S.render.engine='CYCLES'; S.cycles.samples=16; S.cycles.use_denoising=True; S.render.resolution_x=1400; S.render.resolution_y=700; S.render.filepath=OUT+'/props.png'; bpy.ops.render.render(write_still=True)
bpy.ops.wm.save_as_mainfile(filepath=OUT+'/props.blend')
