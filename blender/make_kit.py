"""Building kit for Wanted City. Run it in Blender (4.2 or newer).
It models every wall, window, balcony and shop piece on the game's 3.2 m grid, shows them side by side,
saves building_kit.blend and exports ../models/city/kit.glb, which the game snaps onto its buildings.
The front of every piece looks towards -Y. Material names tell the game what each face is made of:
Wall Frame Stone Dark Accent White Wood Lamp Stripe Plant Tower, and for see-in glass: Room Office Shop Lobby."""
import bpy, math, os, random
HERE=globals().get('HERE') or os.path.join(os.path.expanduser('~'),'OneDrive','Documents','wanted-city-project','blender')
OUT=globals().get('OUT') or os.path.join(os.path.dirname(HERE),'models','city','kit.glb')
TEX=globals().get('TEX') or os.path.join(os.path.dirname(HERE),'textures')
sc=bpy.data.scenes.new('Building kit')
if bpy.context.window: bpy.context.window.scene=sc
T=.18                                     # how far the 3D wall stands in front of the plain building box
PIECES=[]
class P:
    """One piece. Everything is measured in metres: x across, o outwards, z up. ao darkens corners a little."""
    def __init__(s,name): s.name=name; s.v=[]; s.f=[]; s.m=[]; s.ao=[]; s.sm=[]; PIECES.append(s)
    def q(s,pts,mat,ao=1,smooth=False):
        n=len(s.v); s.v+=[(x,-o,z) for x,o,z in pts]; s.f.append(tuple(range(n,n+len(pts)))); s.m.append(mat); s.ao+=list(ao) if isinstance(ao,(list,tuple)) else [ao]*len(pts); s.sm.append(smooth)
    def face(s,x0,x1,z0,z1,o,mat,ao=1): s.q([(x0,o,z0),(x1,o,z0),(x1,o,z1),(x0,o,z1)],mat,ao)
    def box(s,x0,x1,o0,o1,z0,z1,mat,skip='b',ao=1,lo=None):
        """skip: f front, b back, l left, r right, t top, d bottom"""
        lo=ao if lo is None else lo
        if 'f' not in skip: s.q([(x0,o1,z0),(x1,o1,z0),(x1,o1,z1),(x0,o1,z1)],mat,[lo,lo,ao,ao])
        if 'b' not in skip: s.q([(x1,o0,z0),(x0,o0,z0),(x0,o0,z1),(x1,o0,z1)],mat,[lo,lo,ao,ao])
        if 'l' not in skip: s.q([(x0,o0,z0),(x0,o1,z0),(x0,o1,z1),(x0,o0,z1)],mat,[lo*.8,lo,ao,ao*.8])
        if 'r' not in skip: s.q([(x1,o1,z0),(x1,o0,z0),(x1,o0,z1),(x1,o1,z1)],mat,[lo,lo*.8,ao*.8,ao])
        if 't' not in skip: s.q([(x0,o1,z1),(x1,o1,z1),(x1,o0,z1),(x0,o0,z1)],mat,[ao,ao,ao*.8,ao*.8])
        if 'd' not in skip: s.q([(x0,o0,z0),(x1,o0,z0),(x1,o1,z0),(x0,o1,z0)],mat,lo*.5)
    def cyl(s,x,o,z0,z1,r0,r1,mat,n=8,cap=True,ao=1):
        a=[2*math.pi*i/n for i in range(n)]
        for i in range(n):
            c,d=a[i],a[(i+1)%n]; s.q([(x+math.cos(d)*r0,o+math.sin(d)*r0,z0),(x+math.cos(c)*r0,o+math.sin(c)*r0,z0),(x+math.cos(c)*r1,o+math.sin(c)*r1,z1),(x+math.cos(d)*r1,o+math.sin(d)*r1,z1)],mat,ao,True)
        if cap: s.q([(x+math.cos(c)*r1,o+math.sin(c)*r1,z1) for c in reversed(a)],mat,ao)
    def hole(s,x0,x1,z0,z1,back,H=3.2,W=3.2,reveal='Wall'):
        """wall with an opening: four fields around it and the thickness of the wall inside it"""
        a,b=-W/2,W/2
        s.q([(a,T,0),(b,T,0),(b,T,z0),(a,T,z0)],'Wall',[.80,.80,.94,.94])
        s.q([(a,T,z1),(b,T,z1),(b,T,H),(a,T,H)],'Wall',[1,1,.86,.86])
        s.q([(a,T,z0),(x0,T,z0),(x0,T,z1),(a,T,z1)],'Wall',[.94,.94,1,1]); s.q([(x1,T,z0),(b,T,z0),(b,T,z1),(x1,T,z1)],'Wall',[.94,.94,1,1])
        s.q([(x0,back,z0),(x0,back,z1),(x0,T,z1),(x0,T,z0)],reveal,[.5,.5,.85,.85]); s.q([(x1,back,z0),(x1,T,z0),(x1,T,z1),(x1,back,z1)],reveal,[.5,.85,.85,.5])
        s.q([(x0,back,z1),(x1,back,z1),(x1,T,z1),(x0,T,z1)],reveal,[.4,.4,.7,.7]); s.q([(x0,T,z0),(x1,T,z0),(x1,back,z0),(x0,back,z0)],'Stone',[.9,.9,.6,.6])
    def frame(s,x0,x1,z0,z1,o,w,mat='Frame',d=.06):
        s.box(x0,x1,o,o+d,z0,z0+w,mat,'bd'); s.box(x0,x1,o,o+d,z1-w,z1,mat,'bt'); s.box(x0,x0+w,o,o+d,z0+w,z1-w,mat,'btd'); s.box(x1-w,x1,o,o+d,z0+w,z1-w,mat,'btd')
    def band(s): s.box(-1.6,1.6,T,T+.045,0,.11,'Stone','blr',.95)
def window(p,ac=False):
    x0,x1,z0,z1=-.76,.76,.86,2.66; p.hole(x0,x1,z0,z1,.03); p.band()
    p.face(x0,x1,z0,z1,.045,'Room'); p.frame(x0,x1,z0,z1,.05,.07); p.box(-.03,.03,.05,.10,z0+.07,z1-.07,'Frame','btd'); p.box(x0+.07,x1-.07,.05,.12,2.04,2.10,'Frame','blr')
    p.box(-.90,.90,T-.05,.31,.76,.86,'Stone','b',1,.75); p.box(-.82,.82,T,.25,.69,.76,'Stone','bt',.8)
    p.box(-.90,.90,T,.245,2.66,2.86,'Stone','b'); p.box(-.96,.96,T,.29,2.86,2.92,'Stone','b')
    if ac:
        p.box(-.66,-.02,.06,.62,.90,1.34,'White','b',1,.8); p.face(-.62,-.22,.94,1.30,.625,'Dark')
        for i in range(5): p.box(-.62,-.22,.625,.64,.96+i*.07,.985+i*.07,'White','blr')
        p.box(-.60,-.56,.2,.58,.78,.90,'Dark','bt'); p.box(-.12,-.08,.2,.58,.78,.90,'Dark','bt')
def french(p):
    x0,x1,z0,z1=-.85,.85,.10,2.45; p.hole(x0,x1,z0,z1,.03); p.face(x0,x1,z0,z1,.045,'Room'); p.frame(x0,x1,z0,z1,.05,.08)
    p.box(-.06,.06,.05,.11,z0+.08,z1-.08,'Frame','btd'); 
    for s in(-1,1): a,b=(x0+.08,-.06) if s<0 else (.06,x1-.08); p.box(a,b,.05,.09,z0+.08,.52,'Frame','blr'); p.box(s*.10-.015,s*.10+.015,.11,.15,1.05,1.25,'Dark','b')
    p.box(-1.0,1.0,T,.245,2.45,2.63,'Stone','b'); p.box(-1.06,1.06,T,.29,2.63,2.69,'Stone','b')
def plain(p): p.q([(-1.6,T,0),(1.6,T,0),(1.6,T,3.2),(-1.6,T,3.2)],'Wall',[.8,.8,.88,.88]); p.band()
def door(p):
    x0,x1,z0,z1=-.66,.66,.06,2.72; p.hole(x0,x1,z0,z1,-.0); p.box(x0,x1,0,.02,z0,2.16,'Accent','blrd'); p.frame(x0,x1,z0,z1,.02,.09); p.box(x0,x1,.02,.08,2.14,2.22,'Frame','blr'); p.face(x0,x1,2.22,z1,.04,'Room')
    for a,b in((-.50,-.06),(.06,.50)):
        for c,d in((.24,.92),(1.08,1.98)): p.box(a,b,.02,.045,c,d,'Accent','b',.9)
    p.cyl(.46,.07,.98,1.05,.035,.035,'White',6); p.box(-1.0,1.0,T,.60,0,.10,'Stone','b'); p.box(-.9,.9,T,.95,2.80,2.92,'White','b'); p.box(-.96,.96,T,1.0,2.92,2.98,'Dark','b')
    for s in(-1,1): p.box(s*.8-.04,s*.8+.04,T,.26,2.35,2.80,'White','b')
    p.box(.86,.98,T,.30,1.85,2.12,'Lamp','b'); p.box(.84,1.0,T,.33,2.12,2.17,'Dark','b')
def pilaster(p,H=3.2,w=.17,o=.34):
    for s in(-1,1):
        a,b=(-1.6,-1.6+w) if s<0 else (1.6-w,1.6); p.box(a,b,0,o,0,H,'Stone','btd'+('l' if s<0 else 'r'),1,.8); a,b=(-1.6,-1.6+w+.05) if s<0 else (1.6-w-.05,1.6); p.box(a,b,0,o+.05,0,.34,'Stone','bd'+('l' if s<0 else 'r'),.95,.75); p.box(a,b,0,o+.05,H-.16,H,'Stone','b'+('l' if s<0 else 'r'))
def shop(p,door=False):
    pilaster(p); a=1.43; p.box(-a,a,.08,.30,2.82,3.2,'Accent','blrt',.9,.6); p.frame(-a,a,.06 if door else .52,2.82,.13,.06,'Dark',.08); p.box(-a+.06,a-.06,.13,.20,2.28,2.34,'Dark','blr')
    if not door:
        p.face(-a,a,.52,2.82,.14,'Shop'); p.box(-a,a,.0,.24,0,.46,'Accent','blr',.95,.7); p.box(-a,a,.0,.30,.46,.52,'Stone','blr')
        for s in(-1,0,1): p.box(s*.92-.38,s*.92+.38,.24,.26,.10,.38,'Accent','b',.85)
        p.box(-.025,.025,.13,.20,.58,2.28,'Dark','btd')
    else:
        p.face(-a,a,.06,2.82,.14,'Shop'); p.box(-a,a,0,.36,0,.06,'Stone','blr')
        for x in(-.86,0,.86): p.box(x-.035,x+.035,.13,.21,.06,2.28,'Dark','btd')
        for s in(-1,1): p.box(s*.10-.02,s*.10+.02,.24,.28,.85,1.45,'White','b'); p.box(s*.45-.37,s*.45+.37,.13,.19,.06,.26,'Dark','blrd')
        p.box(-.16,.16,.15,.155,1.55,1.68,'White','b')
def fascia(p):
    p.box(-1.6,1.6,0,.34,0,.72,'Accent','blrd'); p.box(-1.6,1.6,0,.46,.72,.80,'Stone','blr'); p.box(-1.6,1.6,0,.40,.80,.88,'Stone','blr'); p.box(-1.6,1.6,.34,.37,.04,.09,'White','blr'); p.box(-1.6,1.6,.34,.37,.63,.68,'White','blr')
    for x in(-.8,.8): p.box(x-.02,x+.02,.34,.62,.90,.93,'Dark','b'); p.box(x-.12,x+.12,.54,.72,.80,.90,'Dark','',1); p.box(x-.09,x+.09,.56,.70,.785,.80,'Lamp','t',1)
def awning(p):
    o0,o1,z0,z1=.34,1.60,-.06,-.62; n=4
    p.q([(-1.6,o1,z1),(1.6,o1,z1),(1.6,o0,z0),(-1.6,o0,z0)],'Stripe',[1,1,.8,.8]); p.q([(-1.6,o0,z0-.02),(1.6,o0,z0-.02),(1.6,o1,z1-.02),(-1.6,o1,z1-.02)],'Stripe',[.35,.35,.6,.6])
    for i in range(8): x=-1.6+i*.4; p.q([(x,o1,z1),(x,o1,z1-.16),(x+.1,o1,z1-.24),(x+.3,o1,z1-.24),(x+.4,o1,z1-.16),(x+.4,o1,z1)],'Stripe',.95)
    for x in(-1.55,1.55): p.box(x-.015,x+.015,o0,o1-.05,z1+.0,z1+.03,'Dark','b')
def balcony(p,plants=False):
    p.box(-1.32,1.32,T,1.28,-.14,.06,'Stone','b',1,.8); p.box(-1.36,1.36,T,1.32,-.02,.02,'White','b')
    p.box(-1.28,1.28,1.18,1.23,1.02,1.07,'Dark',''); p.box(-1.28,1.28,1.19,1.22,.16,.19,'Dark','')
    for s in(-1,1): x=s*1.255; p.box(x-.025,x+.025,T,1.20,1.02,1.07,'Dark','bf'); p.box(x-.015,x+.015,T,1.20,.16,.19,'Dark','bf')
    for i in range(17): x=-1.255+i*2.51/16; w=.025 if i in(0,8,16) else .010; p.box(x-w,x+w,1.205-w,1.205+w,.06 if i in(0,8,16) else .17,1.03,'Dark','td')
    for s in(-1,1):
        for i in range(6): x=s*1.255; o=.28+i*.155; p.box(x-.010,x+.010,o-.010,o+.010,.17,1.03,'Dark','td')
    if plants:
        rn=random.Random(4)
        for x in(-.85,.75):
            p.box(x-.32,x+.32,.86,1.10,.06,.30,'Accent','d')
            for i in range(16): a,b=x+rn.uniform(-.34,.34),.98+rn.uniform(-.13,.16); h=.30+rn.uniform(0,.30); t=rn.uniform(0,3.1); c,d=math.cos(t)*.11,math.sin(t)*.11; p.q([(a-c,b-d,h-.06),(a+c,b+d,h-.02),(a+c*.8,b+d*.8+.05,h+.16),(a-c*.8,b-d*.8+.05,h+.12)],'Plant',rn.uniform(.6,1)); p.q([(a+c,b+d,h-.02),(a-c,b-d,h-.06),(a-c*.8,b-d*.8+.05,h+.12),(a+c*.8,b+d*.8+.05,h+.16)],'Plant',rn.uniform(.6,1))
        p.box(.1,.5,.35,.75,.06,.48,'White','d'); p.box(.1,.5,.35,.40,.48,.9,'White','d')
def corner(p,quoin=False):
    """post for the corner of a building; its middle sits 1.5 cm inside the corner"""
    r=.225; p.box(-r,r,-r,r,0,3.2,'Wall','td',.95,.85); p.box(-r-.03,r+.03,-r-.03,r+.03,0,.11,'Stone','',.95)
    if quoin:
        for i in range(6): k=.10 if i%2 else .0; z=.16+i*.5; p.box(-r-.035-k*0,r+.035,-r-.035,r+.035,z,z+.42,'Stone','',.95)
def cornice(p,w=1.6,end=False):
    st=[(0,.12,.24),(.12,.30,.30),(.40,.52,.46),(.52,.66,.54)]
    if not end:
        p.box(-w,w,-.35,T+.02,0,.66,'Stone','blrd',.8)
        for z0,z1,o in st: p.box(-w,w,0,o,z0,z1,'Stone','blr',1,.7)
        p.box(-w,w,-.35,.54,.62,.67,'Stone','blrfd'); p.q([(-w,-.35,.66),(w,-.35,.66),(w,-.35,0),(-w,-.35,0)],'Wall',.8)
        for i in range(8): x=-w+(i+.5)*2*w/8; p.box(x-.09,x+.09,T,.40,.28,.40,'Stone','bt',1,.8)
    else:
        for z0,z1,o in st: p.box(-o-.0,o,-o,o,z0,z1,'Stone','',1,.7)
        p.box(-.30,.30,-.30,.30,.30,.40,'Stone','')
def towerwall(p):
    p.face(-1.6,1.6,.62,3.2,.045,'Office'); p.box(-1.6,1.6,0,.06,0,.58,'Tower','blr',.9,.75); p.box(-1.6,1.6,.0,.13,.56,.64,'White','blr')
    p.box(-1.65,-1.55,0,.30,0,3.2,'White','btd',1); p.box(-.03,.03,0,.11,0,3.2,'White','btd'); p.box(-1.6,1.6,0,.09,3.14,3.2,'White','blrt',.8)
def towercorner(p): p.box(-.14,.14,-.14,.14,0,3.2,'White','td')
def lobby(p,door=False):
    """tall ground floor of the glass towers, two storeys"""
    H=6.4
    for s in(-1,1): a,b=(-1.6,-1.28) if s<0 else (1.28,1.6); p.box(a,b,0,.40,0,H-.6,'Stone','btd'+('l' if s<0 else 'r'),1,.8); a,b=(-1.6,-1.22) if s<0 else (1.22,1.6); p.box(a,b,0,.46,0,.5,'Stone','bd'+('l' if s<0 else 'r'),.9,.7)
    p.box(-1.6,1.6,0,.46,H-.75,H-.12,'Stone','blrt',1,.7); p.box(-1.6,1.6,0,.54,H-.12,H,'Stone','blr'); p.face(-1.28,1.28,.12,H-.75,.10,'Lobby'); p.box(-1.28,1.28,0,.18,0,.12,'Stone','blrd')
    for x in(-.43,.43): p.box(x-.03,x+.03,.09,.18,.12,H-.75,'Dark','btd')
    for z in(2.6,4.2): p.box(-1.28,1.28,.09,.17,z-.035,z+.035,'Dark','blr')
    if door:
        p.box(-1.5,1.5,.2,1.9,2.75,2.95,'White','b',1,.8); p.box(-1.2,1.2,.4,1.7,2.735,2.75,'Lamp','bt'); p.box(-.03,.03,.09,.2,.12,2.6,'Dark','btd')
        for s in(-1,1): p.box(s*.12-.02,s*.12+.02,.2,.25,.9,1.7,'White','b')
def garagefront(p):
    x0,x1,z1=-1.34,1.34,2.36; p.q([(-1.6,T,z1),(1.6,T,z1),(1.6,T,2.9),(-1.6,T,2.9)],'Wall',1)
    for s in(-1,1): a,b=(-1.6,x0) if s<0 else (x1,1.6); p.face(a,b,0,z1,T,'Wall',.92); x=x0 if s<0 else x1; pts=[(x,0,0),(x,T,0),(x,T,z1),(x,0,z1)]; p.q(pts[::-1] if s<0 else pts,'Wall',.6)
    p.q([(x0,0,z1),(x1,0,z1),(x1,T,z1),(x0,T,z1)],'Wall',.5); p.box(x0-.09,x1+.09,T,.22,z1,z1+.09,'White','b'); p.box(-.1,.1,T,.28,2.52,2.68,'Lamp','b')
def roller(p):
    p.box(-1.6,1.6,0,.10,0,3.0,'White','blrtd',.8); n=15
    for i in range(n): z=i*.2; p.q([(-1.6,.10,z),(1.6,.10,z),(1.6,.155,z+.10),(-1.6,.155,z+.10)],'White',[.5,.5,.95,.95]); p.q([(-1.6,.155,z+.10),(1.6,.155,z+.10),(1.6,.10,z+.2),(-1.6,.10,z+.2)],'White',[.95,.95,.8,.8])
    p.box(-1.6,1.6,0,.34,2.96,3.2,'Dark','blr')
def roofac(p):
    p.box(-1.1,1.1,-.8,.8,.12,1.15,'White','d',1,.85); p.box(-1.0,1.0,-.7,.7,0,.12,'Dark','dt')
    for s in(-1,1):
        p.cyl(s*.52,0,1.15,1.24,.40,.40,'Dark',14); p.cyl(s*.52,0,1.24,1.26,.10,.10,'White',8)
    for i in range(6): p.box(-1.0,1.0,.8,.815,.24+i*.13,.31+i*.13,'Dark','b'); p.box(-1.0,1.0,-.815,-.8,.24+i*.13,.31+i*.13,'Dark','f')
    p.box(1.1,1.5,-.2,.0,.3,.5,'White','l'); p.box(1.3,1.5,-.2,.0,0,.3,'White','t')
def roofvent(p): p.cyl(0,0,0,.9,.12,.12,'White',8,False); p.cyl(0,0,.9,.95,.24,.22,'White',8); p.cyl(.5,.2,0,.6,.07,.07,'Dark',6)
def stairs(p):
    p.box(-1.2,1.2,-1.4,1.4,0,2.5,'Wall','d',1,.85); p.box(-1.3,1.3,-1.5,1.5,2.5,2.64,'Stone',''); p.box(-.45,.45,1.4,1.43,.1,2.15,'Dark','b'); p.box(-.1,.1,1.4,1.5,2.22,2.32,'Lamp','b')
def fireescape(p):
    """one storey: landing with railings and the stair going down to the next landing"""
    p.box(-1.45,1.45,T,1.15,.02,.07,'Dark','b'); p.box(-1.45,1.45,1.10,1.14,1.0,1.04,'Dark',''); p.box(-1.45,1.45,1.11,1.13,.55,.58,'Dark','')
    for i in range(9): x=-1.43+i*2.86/8; p.box(x-.012,x+.012,1.11,1.135,.07,1.0,'Dark','td')
    for s in(-1,1): x=s*1.43; p.box(x-.02,x+.02,T,1.1,1.0,1.04,'Dark','bf'); p.box(x-.02,x+.02,T,1.1,.55,.58,'Dark','bf')
    n=11
    for i in range(n): t=(i+.5)/n; x=-1.05+2.0*t; z=.02-3.1*t; p.box(x-.10,x+.10,.45,1.02,z-.02,z+.02,'Dark','')
    for o in(.43,1.02): p.q([(-1.05,o,.05),(-1.05,o,-.13),(.95,o,-3.22),(.95,o,-3.04)],'Dark'); p.q([(.95,o,-3.04),(.95,o,-3.22),(-1.05,o,-.13),(-1.05,o,.05)],'Dark')
    for s in(-1,1): x=s*1.3; p.q([(x,T,-.75),(x,T,-.68),(x,1.1,.02),(x,1.04,.02)],'Dark'); p.q([(x,1.04,.02),(x,1.1,.02),(x,T,-.68),(x,T,-.75)],'Dark')
def column(p):
    """bank column, 7 m"""
    p.box(-.62,.62,-.62,.62,0,.25,'Stone','d'); p.cyl(0,0,.25,.45,.60,.50,'Stone',20,False); n=40; pts=[]
    for i in range(n): a=2*math.pi*i/n; pts.append((math.cos(a),math.sin(a),.46 if i%2 else .50))
    for i in range(n):
        a,b=pts[i],pts[(i+1)%n]; p.q([(b[0]*b[2],b[1]*b[2],.45),(a[0]*a[2],a[1]*a[2],.45),(a[0]*a[2]*.86,a[1]*a[2]*.86,6.45),(b[0]*b[2]*.86,b[1]*b[2]*.86,6.45)],'Stone',[.8 if b[2]<.5 else 1,.8 if a[2]<.5 else 1,.8 if a[2]<.5 else 1,.8 if b[2]<.5 else 1])
    p.cyl(0,0,6.45,6.72,.44,.62,'Stone',20,False); p.box(-.66,.66,-.66,.66,6.72,7.0,'Stone','t')
def porch(p):
    p.box(-1.35,1.35,T,1.75,0,.16,'Stone','b'); p.box(-.8,.8,1.75,2.1,0,.08,'Stone','b')
    for s in(-1,1): x=s*1.2; p.box(x-.07,x+.07,1.5,1.64,.16,2.55,'White','td'); p.box(x-.11,x+.11,1.46,1.68,.16,.30,'White','d'); p.box(x-.11,x+.11,1.46,1.68,2.43,2.55,'White','t')
    p.box(-1.45,1.45,T,1.85,2.55,2.72,'White','b',1,.6); z0,z1=2.72,3.12; p.q([(-1.55,1.95,z0),(1.55,1.95,z0),(1.55,T,z1),(-1.55,T,z1)],'Dark',1); 
    for s in(-1,1): x=s*1.55; pts=[(x,T,z0),(x,1.95,z0),(x,T,z1)]; p.q(pts if s<0 else pts[::-1],'White',.8)
def chimney(p):
    p.box(-.38,.38,-.38,.38,0,1.9,'Wall','d',1,.8); p.box(-.45,.45,-.45,.45,1.9,2.05,'Stone',''); p.cyl(-.16,0,2.05,2.4,.11,.09,'Accent',8); p.cyl(.17,0,2.05,2.32,.11,.09,'Accent',8)
def pipe(p): p.cyl(0,0,0,3.2,.05,.05,'White',6,False); p.cyl(0,0,1.5,1.56,.07,.07,'White',6,False)
def eave(p): p.box(-1.6,1.6,0,.12,-.16,0,'White','blr'); p.box(-1.6,1.6,.12,.22,-.10,.0,'White','blr')
for n,fn in(('win',window),('win_ac',lambda p:window(p,True)),('french',french),('plain',plain),('door',door),('shop',shop),('shop_door',lambda p:shop(p,True)),('fascia',fascia),('awning',awning),('balcony',balcony),('balcony_plants',lambda p:balcony(p,True)),('corner',corner),('corner_stone',lambda p:corner(p,True)),('cornice',cornice),('cornice_end',lambda p:cornice(p,0,True)),('tower',towerwall),('tower_corner',towercorner),('lobby',lobby),('lobby_door',lambda p:lobby(p,True)),('garage_front',garagefront),('roller',roller),('roof_ac',roofac),('roof_vent',roofvent),('roof_stairs',stairs),('fire_escape',fireescape),('column',column),('porch',porch),('chimney',chimney),('pipe',pipe)): fn(P(n))
# ------------------------------------------------ simple materials, so the pieces also look right here in Blender
LOOK={'Wall':((.62,.30,.22),.9,0),'Frame':((.86,.86,.83),.5,0),'Stone':((.66,.63,.57),.85,0),'Dark':((.035,.037,.04),.45,.6),'Accent':((.05,.22,.20),.5,0),'White':((.72,.74,.75),.4,.3),'Wood':((.30,.17,.08),.7,0),'Lamp':((1,.82,.5),.5,0),'Stripe':((.65,.08,.07),.8,0),'Plant':((.08,.22,.05),.8,0),'Tower':((.10,.17,.22),.3,.6),'Room':((.10,.14,.18),.05,.4),'Office':((.12,.24,.32),.05,.7),'Shop':((.30,.26,.20),.05,.2),'Lobby':((.28,.26,.22),.05,.3)}
MAT={}
for n,(c,r,me) in LOOK.items():
    m=bpy.data.materials.get(n) or bpy.data.materials.new(n); m.use_nodes=True; b=next(x for x in m.node_tree.nodes if x.type=='BSDF_PRINCIPLED'); b.inputs['Base Color'].default_value=(*c,1); b.inputs['Roughness'].default_value=r; b.inputs['Metallic'].default_value=me; m.diffuse_color=(*c,1); MAT[n]=m
    if n=='Lamp': b.inputs['Emission Color'].default_value=(1,.75,.4,1); b.inputs['Emission Strength'].default_value=3
    f=os.path.join(TEX,'red_brick_03_diff.jpg')
    if n=='Wall' and os.path.exists(f):
        t=m.node_tree; im=t.nodes.new('ShaderNodeTexImage'); im.image=bpy.data.images.load(f,check_existing=True); im.projection='BOX'; co=t.nodes.new('ShaderNodeTexCoord'); mp=t.nodes.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value=(.7,.7,.7); t.links.new(co.outputs['Object'],mp.inputs[0]); t.links.new(mp.outputs[0],im.inputs[0]); t.links.new(im.outputs[0],b.inputs['Base Color'])
objs=[]; x=0; row=0
for p in PIECES:
    me=bpy.data.meshes.new(p.name); me.from_pydata(p.v,[],p.f); names=sorted(set(p.m)); [me.materials.append(MAT[n]) for n in names]
    me.polygons.foreach_set('material_index',[names.index(n) for n in p.m]); me.polygons.foreach_set('use_smooth',p.sm); uv=me.uv_layers.new(name='UVMap'); i=0
    for k,f in enumerate(p.f):
        for j in range(len(f)): uv.data[i].uv=(0,1-min(p.ao[f[j]],1)); i+=1
    me.update(); o=bpy.data.objects.new(p.name,me); sc.collection.objects.link(o); w=4.6
    if x>w*9.5: x=0; row+=1
    o.location=(x,row*8,0 if p.name not in('fire_escape','awning') else 3.2); x+=w; objs.append(o)
print('KIT',len(objs),'pieces',{o.name:sum(len(f.vertices)-2 for f in o.data.polygons) for o in objs})
w=bpy.data.worlds.new('Sky'); sc.world=w; w.use_nodes=True; next(n for n in w.node_tree.nodes if n.type=='BACKGROUND').inputs[0].default_value=(.55,.68,.85,1)
l=bpy.data.lights.new('Sun','SUN'); l.energy=3.5; so=bpy.data.objects.new('Sun',l); sc.collection.objects.link(so); so.rotation_euler=(math.radians(50),0,math.radians(-35))
gm=bpy.data.meshes.new('Floor'); gm.from_pydata([(-6,-8,0),(48,-8,0),(48,30,0),(-6,30,0)],[],[(0,1,2,3)]); go=bpy.data.objects.new('Floor',gm); sc.collection.objects.link(go)
cd=bpy.data.cameras.new('Camera'); co=bpy.data.objects.new('Camera',cd); sc.collection.objects.link(co); co.location=(21,-34,19); co.rotation_euler=(math.radians(65),0,0); cd.lens=34; sc.camera=co
os.makedirs(os.path.dirname(OUT),exist_ok=True)
for o in bpy.context.view_layer.objects: o.select_set(False)
for o in objs: o.select_set(True)
bpy.ops.export_scene.gltf(filepath=OUT,export_format='GLB',use_selection=True,export_yup=True,export_apply=False,export_animations=False,export_image_format='NONE',export_normals=True,export_tangents=False)
for o in objs: o.select_set(False)
if globals().get('SAVE',True): bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE,'building_kit.blend'))
