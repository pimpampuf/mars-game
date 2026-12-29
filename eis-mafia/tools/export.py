"""Baut alle 3D-Modelle der Eis-Mafia und schreibt sie nach assets/raw (models.bin, models.json).
Aufruf: python export.py <Ausgabeordner>   (Python 3.13 mit bpy==5.2.6 und numpy)
Danach: godot --headless --path . -s tools/pack_models.gd"""
import sys, json, os, numpy as np, bpy
from parts import *
import kit
OUT=sys.argv[1]; os.makedirs(OUT,exist_ok=True)
MAT=[];MID={};BIN=open(OUT+'/models.bin','wb');MAN={};SKINT=[]
CLS=dict(std=0,metal=1,glow=2,stripe=3,waffle=4,suit=5,tint=6,glass=7,noise=8)
def mid(m):
    s=kit.SPEC[m.name]; k=json.dumps(s,sort_keys=True)
    if k not in MID:
        MID[k]=len(MAT); l=lambda c:list(lin(c)[:3])
        MAT.append(dict(c=l(s['c']),r=s['r'],c2=l(s.get('c2',s['c'])),p=s['e'],k=CLS[s['cls']],n=s.get('n',1),shirt=l(s.get('shirt','#ffffff')),tie=l(s.get('tie','#ffffff')),lap=l(s.get('lap','#ffffff'))))
    return MID[k],s
def rec(o):
    for c in o.children: yield c; yield from rec(c)
def bake(name,build,rz=0,scale=1,q=.75):
    kit.reset(); kit.C=bpy.context.scene.collection; kit.Q=q; root=grp(); build(root); root.rotation_euler=(0,0,rz); root.scale=(scale,)*3
    bpy.context.view_layer.update(); dg=bpy.context.evaluated_depsgraph_get(); V_=[];
    for o in rec(root):
        if o.type not in('MESH','FONT','CURVE'): continue
        ev=o.evaluated_get(dg); me=ev.to_mesh(); me.calc_loop_triangles()
        if not me.loop_triangles: continue
        n=len(me.vertices); co=np.empty(n*3,'f'); me.vertices.foreach_get('co',co); co=co.reshape(-1,3); loc=co.copy()
        W=np.array(o.matrix_world); R=W[:3,:3]; co=co@R.T+W[:3,3]
        nl=len(me.loops); no=np.empty(nl*3,'f'); me.corner_normals.foreach_get('vector',no); no=no.reshape(-1,3)@np.linalg.inv(R); no/=np.linalg.norm(no,axis=1,keepdims=True)+1e-9
        vi=np.empty(nl,'i'); me.loops.foreach_get('vertex_index',vi)
        tri=np.empty(len(me.loop_triangles)*3,'i'); me.loop_triangles.foreach_get('loops',tri)
        m=o.material_slots[0].material; i,s=mid(m); uv=np.zeros((nl,2),'f')
        if me.uv_layers and s.get('uv')!='Object': me.uv_layers[0].uv.foreach_get('vector',(b:=np.empty(nl*2,'f'))); uv=b.reshape(-1,2).copy()
        c=s['cls']; L=loc[vi]
        if c=='stripe': uv=np.stack([(uv[:,s['ax']] if s['uv']=='UV' else L[:,s['ax']])*s['n'],uv[:,1]],1)
        elif c=='waffle': uv=uv*[s['n'],s['mm']] if s['uv']=='UV' else np.stack([L[:,0]*s['n'],L[:,2]*s['n']],1)
        a=np.concatenate([co[vi],no,uv,np.full((nl,1),i+.5)],1)[tri]
        if np.linalg.det(R)<0: a=a.reshape(-1,3,9)[:,::-1].reshape(-1,9)
        V_.append((a.astype('f'),c=='glass')); ev.to_mesh_clear()
    sf=[]
    for g in(False,True):
        A=[a for a,x in V_ if x==g]
        if not A: continue
        A=np.concatenate(A); A=np.stack([-A[:,0],A[:,2],A[:,1],-A[:,3],A[:,5],A[:,4],A[:,6],A[:,7],A[:,8]],1)
        u,ix=np.unique(np.round(A,4),axis=0,return_inverse=True); ix=ix.reshape(-1,3)[:,::-1].reshape(-1)
        sf.append(dict(glass=g,off=BIN.tell(),nv=len(u),ni=len(ix))); BIN.write(u.astype('<f4').tobytes()); BIN.write(ix.astype('<i4').tobytes())
    MAN[name]=sf; print(name,sum(s['ni'] for s in sf)//3,flush=True)
S='#ffffff'
# ------------------------------------------------------------------ Figuren
HZ=.42
FAMS=dict(FAM); FAMS['police']=dict(main='#26407a',dark='#14213f',line='#26407a',shirt='#cfe0ff',tie='#14213f',skin='#e0ad86',hair='#3a2a1e')
FAMS['dealer']=dict(main='#6a5138',dark='#3a2b1e',line='#6a5138',shirt='#e8dcc0',tie='#7a1f2a',skin='#c99a78',hair='#1b1420')
def torso(f,k):
    def b(r):
        g=grp(r,(0,0,-HZ)); w=dict(cheese=1.16,ink=.92,gold=1.1,uni=.94,mint=1.05,soap=.98).get(k,1.0)
        B=[(0,.24),(.2,.25),(.33,.34),(.435,.52),(.45,.68),(.4,.86),(.31,1.02),(.2,1.13),(.12,1.17),(0,1.17)]
        lathe(g,B,suit(f['main'],f['line'],f['shirt'],f['tie'],f['dark']),s=(w,w*.93,1),sm=4,ang=80)
        prism(g,[(-.05,0),(.05,0),(.035,-.07),(-.035,-.07)],.07,mat(f['tie'],.5),(0,-.24,1.08),(-.5,0,0),bev=.02)
        for z in(.44,.56): ball(g,.027,brass(),(0,-(.41 if z<.5 else .452)*w*.93,z),(1,.5,1))
        if k=='atom':
            bk=grp(g,(0,.42,.75)); lathe(bk,[(0,-.3),(.2,-.3),(.22,-.27),(.22,-.1),(.235,-.09),(.235,-.05),(.22,-.04),(.22,.27),(.2,.3),(0,.3)],mat('#ffd21a',.4)); box(bk,(.03,.1,.35),mat('#8dff2a',.2,0,2.5),(.22,0,0)); box(bk,(.03,.1,.35),mat('#8dff2a',.2,0,2.5),(-.22,0,0))
        if k=='gold':   # schwere Goldkette mit Barren
            for i in range(13): a=pi+.35+i*(pi-.7)/12; torus(g,.052,.017,brass(),(cos(a)*.33*w,sin(a)*.40*w,1.0-.24*math.sin(a-pi)),(pi/2,0,a+(pi/2 if i%2 else 0)))
            prism(g,[(-.1,0),(.1,0),(.07,.075),(-.07,.075)],.07,mat('#ffcb3a',.15,.95),(0,-.50*w,.66),bev=.015)
        if k=='uni':    # Regenbogenschweif
            for i,c in enumerate(('#ff5a7a','#ffd23a','#6ae0ff','#b88aff')): x=(i-1.5)*.075; sweep(g,[(x*.5,.36,.5),(x*1.3,.62,.56),(x*2,.72,.3),(x*2.6,.66,.05)],[.05,.075,.07,.012],mat(c,.4),seg=12)
        if k=='mint':   # Matrosenkragen und Rettungsring
            torus(g,.45,.085,stripes('#ffffff','#ff4a3a',4,.5),(0,0,.42),s=(1,.95,1)); prism(g,[(-.27,0),(.27,0),(.2,-.34),(-.2,-.34)],.05,mat('#ffffff',.5),(0,.33,1.1),(-.28,0,0),bev=.02)
        if k=='soap':   # Schürze mit Seifenblasen
            lathe(g,[(.43,.3),(.485,.52),(.475,.7),(.42,.86),(.405,.86),(.46,.7),(.47,.52),(.415,.3)],mat('#f4fbff',.5),s=(1,.96,1)); [ball(g,r,mat('#a8dcff',.1,0,.3,0,1),(x,-.475,z),(1,.5,1)) for x,z,r in((-.14,.5,.07),(.1,.62,.05),(.16,.44,.045),(-.04,.74,.04))]
        if k=='police': box(g,(.1,.03,.12),brass(),(.2,-.36,.9),(-.4,0,.3),bev=.02); torus(g,.43,.04,INKM(),(0,0,.5),s=(1,.95,1))
        if k=='dealer': lathe(g,[(.44,.55),(.47,.3),(.52,.02),(.5,.02),(.42,.5)],mat(f['main'],.7),s=(1,.95,1))
    return b
def headb(f,k):
    def b(r):
        h=grp(r,(0,0,.2)); skin=mat(f['skin'],.5,sss=.15); ball(h,.3,skin,(0,0,.02),(1,.94,1)); ball(h,.235,skin,(0,-.05,-.14),(1.18,1,.72))
        for sx in(-1,1):
            ball(h,.075,skin,(sx*.3,.02,0),(.5,.8,1.15)); ball(h,.045,mat(f['dark'],.6),(sx*.322,0,0),(.4,.7,1))
            if k not in('atom','dealer'):
                ball(h,.088,mat(S,.12,0,0,0,1),(sx*.105,-.232,.085),(1,.62,1.12)); ball(h,.042,mat(INK,.05,0,0,0,1),(sx*.095,-.283,.075),(1,.5,1.15)); ball(h,.013,mat(S,.1,0,1),(sx*.095-.018,-.303,.1)); ball(h,.094,skin,(sx*.105,-.226,.105),(1.02,.66,.95),(.75,sx*.28,0),24,16)
            prism(h,[(-.09,-.012),(.07,-.032),(.1,.018),(0,.045),(-.09,.03)],.06,mat(f['hair'],.8),(sx*.11,-.272,.2),(0,(-sx*.38) if sx>0 else .38,0),bev=.014,s=(sx*-1,1,1))
        ball(h,.085,mat(f['skin'],.4,sss=.2),(0,-.33,0),(1.1,1,.95)); mo=mat(f['hair'],.7)
        if k=='chili':
            for sx in(-1,1): sweep(h,[(0,-.32,-.075),(sx*.1,-.335,-.1),(sx*.22,-.27,-.09),(sx*.33,-.2,.02),(sx*.31,-.2,.09)],[.035,.06,.05,.03,.004],mo)
            sweep(h,[(.07,-.31,-.17),(.12,-.42,-.18),(.18,-.52,-.13)],[.03,.032,.005],mat('#d5180c',.2,0,0,0,1)); ball(h,.022,mat('#ffb01f',.4,0,5),(.18,-.52,-.13))
        elif k=='ink':
            for x,l,c in((-.2,.24,-.12),(-.1,.33,.08),(0,.38,-.07),(.1,.33,.1),(.2,.24,.14)): sweep(h,[(x*.7,-.27,-.13),(x*1.1,-.33,-.2),(x*1.25,-.33,-.13-l*.6),(x*1.2+c*.5,-.37,-.13-l),(x*1.2+c,-.4,-.09-l)],[.055,.056,.045,.032,.008],mat('#8d55e0',.35,0,0,0,.5))
        elif k=='cheese':
            for sx in(-1,1): sweep(h,[(0,-.33,-.08),(sx*.11,-.33,-.09),(sx*.2,-.28,-.05),(sx*.24,-.27,.03),(sx*.18,-.3,.05),(sx*.17,-.3,.01)],[.025,.034,.025,.018,.013,.004],mo)
            torus(h,.105,.014,brass(),(.105,-.3,.085),(pi/2,0,0)); sweep(h,[(.2,-.29,.05),(.27,-.25,-.15),(.22,-.26,-.35)],.007,brass()); ball(h,.05,skin,(0,-.24,-.26),(2,1,1))
        elif k=='atom':
            cyl(h,.31,.07,rub(),(0,0,.09))
            for sx in(-1,1): cyl(h,.115,.12,dsteel(),(sx*.12,-.27,.09),(pi/2,0,0),bev=.02); cyl(h,.09,.13,mat('#8dff2a',.1,0,2.2),(sx*.12,-.275,.09),(pi/2,0,0),bev=.03); sweep(h,[(0,-.32,-.085),(sx*.1,-.33,-.11),(sx*.19,-.27,-.18)],[.04,.055,.01],mat('#eaffd8',.7))
            for i in range(9): a=-2.2+i*.55; sweep(h,[(sin(a)*.2,cos(a)*.16+.03,.2),(sin(a)*.33,cos(a)*.3+.04,.34),(sin(a)*.42,cos(a)*.38+.02,.48+.05*(i%2))],[.09,.07,.004],mat('#d6ff9a',.5,0,.3))
        elif k=='gold':   # goldene Zähne, Sonnenbrille, Kinnbart
            for sx in(-1,1): cyl(h,.115,.07,brass(),(sx*.12,-.285,.085),(pi/2,0,0),bev=.02); cyl(h,.095,.09,mat('#241208',.05,0,0,0,1),(sx*.12,-.29,.085),(pi/2,0,0),bev=.02)
            box(h,(.09,.03,.025),brass(),(0,-.31,.1),bev=.008); box(h,(.17,.04,.05),mat('#ffcb3a',.12,.95),(0,-.315,-.12),bev=.012); ball(h,.075,mo,(0,-.27,-.27),(1.0,.8,1.2)); torus(h,.035,.012,brass(),(.33,-.0,-.09),(0,0,pi/2))
        elif k=='uni':    # Glitzerschnauzer und bunte Mähne
            for sx in(-1,1): sweep(h,[(0,-.32,-.08),(sx*.1,-.335,-.09),(sx*.2,-.28,-.04),(sx*.25,-.25,.04)],[.035,.05,.03,.005],mat('#ff8fd0' if sx<0 else '#8ae8ff',.5))
            for i,c in enumerate(('#ff5a7a','#ffb03a','#fff06a','#7aff9a','#6ac8ff','#c08aff')): z=.28-i*.09; sweep(h,[(0,.12,z),(.03*(-1)**i,.36,z+.03),(.07*(-1)**i,.42,z-.12)],[.09,.1,.02],mat(c,.5),seg=12)
        elif k=='mint':   # roter Seebärenbart mit Pfeife
            for x,l in((-.24,.1),(-.16,.17),(-.06,.23),(.06,.23),(.16,.17),(.24,.1)): sweep(h,[(x,-.25,-.12),(x*1.12,-.3,-.2),(x*.9,-.27,-.2-l)],[.075,.085,.015],mo,seg=12)
            for sx in(-1,1): sweep(h,[(0,-.33,-.075),(sx*.1,-.34,-.1),(sx*.19,-.29,-.08)],[.035,.05,.012],mo)
            sweep(h,[(-.08,-.33,-.12),(-.16,-.45,-.15),(-.2,-.5,-.12)],[.018,.018,.02],mat('#4a2412',.4)); lathe(h,[(0,0),(.045,.01),(.05,.09),(.035,.09),(0,.03)],mat('#4a2412',.4),(-.2,-.5,-.12))
        elif k=='soap':   # Schaumbart und runde Brille
            for i in range(11): a=pi+.25+i*(pi-.5)/10; ball(h,.075+.025*(i%2),mat('#f8fdff',.35),(cos(a)*.27,sin(a)*.25-.02,-.2-.05*math.sin(a-pi)))
            for sx in(-1,1): ball(h,.07,mat('#f8fdff',.35),(sx*.08,-.325,-.09)); torus(h,.1,.014,steel(),(sx*.115,-.3,.085),(pi/2,0,0))
            box(h,(.05,.02,.016),steel(),(0,-.32,.1),bev=.005)
        elif k=='police':
            for sx in(-1,1): sweep(h,[(0,-.32,-.08),(sx*.1,-.33,-.1),(sx*.16,-.29,-.12)],[.04,.05,.012],mo)
        elif k=='dealer':
            for sx in(-1,1): box(h,(.2,.06,.13),INKM(),(sx*.11,-.28,.08),(0,0,sx*-.15),bev=.03)
            box(h,(.4,.03,.03),INKM(),(0,-.29,.12)); lathe(h,[(.2,-.3),(.34,-.28),(.36,-.1),(.33,-.1)],mat(f['main'],.7))
    return b
def hatb(f,k):
    def b(r):
        h=grp(r,(0,0,.2)); m=mat(f['main'],.6)
        if k in('chili','dealer'): fedora(h,m,mat(f['dark'],.6),mat(f['tie']))
        elif k=='ink': cap(h,f)
        elif k=='cheese': tophat(h,f)
        elif k=='atom': bowler(h,f)
        elif k=='gold':   # Melone mit Goldband und Barren obendrauf
            g=grp(h,(0,.02,.22),(-.08,.1,0)); lathe(g,[(.2,.02),(.34,0),(.43,.04),(.41,.06),(.2,.04)],m,sm=2,s=(1,1.05,1)); lathe(g,[(.28,.02),(.3,.16),(.31,.24),(.12,.26),(0,.24)],m,sm=3); cyl(g,.3,.09,mat('#ffcb3a',.18,.95),(0,0,.08)); sweep(g,[(.28,0,.12),(.36,.08,.3),(.32,.2,.46)],[.02,.05,.004],mat('#fff3d0',.6),flat=.4)
        elif k=='uni':    # Horn mit Ohren
            g=grp(h,(0,-.02,.2),(.12,0,0)); lathe(g,[(.0,.13),(.2,.1),(.29,.0),(.27,-.02),(0,0)],mat('#fff6ff',.5)); sweep(g,[(0,-.08,.08),(0,-.13,.32),(0,-.2,.62)],[.085,.055,.004],stripes('#fff0c0','#ffc83a',10,.4))
            for sx in(-1,1): ear=grp(g,(sx*.2,.04,.06),(0,sx*.3,0)); lathe(ear,[(0,0),(.075,.04),(.06,.16),(0,.27)],mat('#fff6ff',.5),s=(1,.6,1)); ball(ear,.045,mat('#ff8fd0',.5),(0,-.035,.12),(.7,.4,1.7))
        elif k=='mint':   # Matrosenmütze mit Bändern
            g=grp(h,(0,.02,.2),(-.1,.12,0)); cyl(g,.29,.11,mat('#0b4a52',.5),(0,0,.05)); lathe(g,[(.29,.09),(.4,.14),(.41,.18),(.3,.22),(0,.22)],mat('#ffffff',.6),sm=3); ball(g,.07,mat('#ff4a3a',.6),(0,0,.25)); [sweep(g,[(sx*.05,.28,.05),(sx*.1,.36,-.08),(sx*.13,.35,-.24)],[.035,.035,.03],mat('#0b4a52',.5),flat=.25,seg=10) for sx in(-1,1)]
            torus(g,.045,.014,brass(),(0,-.3,.05),(pi/2,0,0))
        elif k=='soap':   # Duschhaube mit Blasen
            g=grp(h,(0,.02,.13),(-.12,0,0)); lathe(g,[(.3,0),(.38,.05),(.41,.2),(.3,.34),(.12,.4),(0,.4)],stripes('#eaf6ff','#5a9cff',9,.5),sm=3); torus(g,.32,.045,mat('#2468dc',.4),(0,0,.03)); [ball(g,r,mat('#dff2ff',.08,0,.25,0,1),p) for r,p in((.09,(.2,-.1,.42)),(.06,(.05,.05,.5)),(.05,(-.22,-.1,.38)))]
        else: cap(h,dict(main='#26407a'))
    return b
def limbs(pfx,m,cuffm,shoe=None,handm=None,pm=None):
    pm=pm or m
    bake(pfx+'uarm',lambda r:sweep(r,[(0,0,.02),(0,0,-.1),(0,0,-.31)],[.135,.13,.112],m,seg=20,n=3,ang=80))
    def fa(r): sweep(r,[(0,0,.0),(0,0,-.15),(0,0,-.27)],[.112,.108,.1],m,seg=20,n=3,ang=80); ball(r,.112,m,u=20,v=12); cyl(r,.092,.07,cuffm,(0,0,-.28)); ball(r,.02,brass(),(.09,0,-.28))
    bake(pfx+'farm',fa)
    bake(pfx+'thigh',lambda r:(sweep(r,[(0,0,.05),(0,0,-.1),(0,0,-.27)],[.18,.165,.14],pm,seg=20,n=3,ang=80)))
    bake(pfx+'shin',lambda r:(sweep(r,[(0,0,0),(0,0,-.14),(0,0,-.25)],[.14,.132,.125],pm,seg=20,n=3,ang=80),ball(r,.14,pm,u=20,v=12)))
def foot(r): ball(r,.15,mat(INK,.18,0,0,0,1),(0,-.09,-.025),(.82,1.35,.62)); box(r,(.23,.36,.05),mat('#4a2c20',.6),(0,-.08,-.08),bev=.024); ball(r,.11,mat('#fffaf0',.5),(0,.02,.02),(1.05,1.05,.8))
def handb(sx,open_=False,m=None):
    def b(r):
        mm=m() if m else mat('#fffaf0',.6)
        if not open_: hand(r,(0,-.0,0),(0,0,0),mm,sx)
        else:
            ball(r,.085,mm,s=(1,.7,1.05))
            for i in range(3): sweep(r,[(-.05+i*.05,-.01,-.05),(-.06+i*.06,-.03,-.13),(-.065+i*.065,-.05,-.18)],[.036,.036,.03],mm,seg=10,n=3)
            sweep(r,[(-.07*sx,-.02,0),(-.12*sx,-.04,-.05),(-.13*sx,-.05,-.1)],[.036,.034,.028],mm,seg=10,n=3)
    return b
def civ_torso(kind):
    def b(r):
        g=grp(r,(0,0,-HZ)); t=kit.tint(0); p=kit.tint(1)
        if kind=='f': lathe(g,[(0,.1),(.46,.1),(.42,.25),(.3,.6),(.27,.72),(.29,.9),(.24,1.05),(.14,1.15),(0,1.17)],t,sm=3,ang=80); torus(g,.29,.03,p,(0,0,.68))
        else:
            lathe(g,[(0,.24),(.2,.25),(.31,.33),(.35,.5),(.345,.55),(0,.55)],p,sm=2,ang=80); lathe(g,[(0,.48),(.36,.5),(.37,.62),(.34,.86),(.29,1.02),(.2,1.13),(.12,1.17),(0,1.17)],t,sm=3,ang=80)
            box(g,(.24,.02,.2),mat('#fffaf0',.6),(0,-.36,.8),bev=.01)
    return b
def civ_head(kind):
    def b(r):
        h=grp(r,(0,0,.2)); sk=kit.tint(2,.5); hr=kit.tint(3); ball(h,.3,sk,(0,0,.02),(1,.94,1)); ball(h,.22,sk,(0,-.05,-.13),(1.12,1,.72)); ball(h,.06,sk,(0,-.32,0))
        for sx in(-1,1): ball(h,.07,sk,(sx*.3,.02,0),(.5,.8,1.1)); ball(h,.085,mat(S,.12,0,0,0,1),(sx*.105,-.235,.085),(1,.6,1.15)); ball(h,.045,mat(INK,.05,0,0,0,1),(sx*.1,-.283,.085),(1,.5,1.15)); box(h,(.13,.05,.03),hr,(sx*.11,-.27,.215),(0,sx*.12,0),bev=.012)
        sweep(h,[(-.09,-.29,-.12),(0,-.31,-.16),(.09,-.29,-.12)],.018,mat('#8a2f2a',.5))
        if kind=='m': ball(h,.315,hr,(0,.05,.09),(1,.95,.9)); ball(h,.14,hr,(.08,-.17,.3),(1.4,.9,.6))
        elif kind=='f':
            ball(h,.33,hr,(0,.07,.07),(1.02,.93,.98)); ball(h,.15,hr,(0,.26,.33))
            for sx in(-1,1): sweep(h,[(sx*.29,0,.1),(sx*.33,.03,-.12),(sx*.3,0,-.3)],[.09,.1,.03],hr)
        else: lathe(h,[(.31,.0),(.3,.14),(.2,.27),(0,.32)],hr,(0,.03,.08),sm=3); prism(h,[(-.2,0),(-.12,-.17),(.12,-.17),(.2,0)],.03,hr,(0,-.22,.15),(pi/2+.1,0,0),bev=.01)
    return b
# Verrückte Kunden, die man schon von weitem erkennt: p = Promi, e = eilig, d = Vielfraß
def odd_torso(kind):
    def b(r):
        g=grp(r,(0,0,-HZ))
        if kind=='p':   # Goldjacke, weißer Pelzkragen, Sternkette
            gold=mat('#ffc62e',.22,.75); lathe(g,[(0,.24),(.2,.25),(.31,.33),(.35,.5),(.345,.55),(0,.55)],mat('#f4f0ff',.4),sm=2,ang=80); lathe(g,[(0,.42),(.4,.44),(.39,.62),(.36,.86),(.31,1.02),(.2,1.13),(.12,1.17),(0,1.17)],gold,sm=3,ang=80)
            ball(g,.3,mat('#2a1040',.35),(0,-.19,.8),(.52,.7,1.0))
            for i in range(15): a=2*pi*i/15; ball(g,.105+.02*(i%2),mat('#fffafc',.95),(cos(a)*.31,sin(a)*.27,1.05+.05*sin(a)))
            for sx in(-1,1):
                for i in range(4): ball(g,.085,mat('#fffafc',.95),(sx*(.2+.02*i),-.33-.012*i,.93-.12*i))
            P=[(cos(pi/2+i*pi/5)*(.095 if i%2==0 else .042),sin(pi/2+i*pi/5)*(.095 if i%2==0 else .042)) for i in range(10)]; prism(g,P,.04,mat('#ffe45a',.1,.95,.4),(0,-.425,.76),bev=.008)
        elif kind=='e': # Anzug, die Krawatte weht über die Schulter
            lathe(g,[(0,.24),(.2,.25),(.3,.34),(.36,.52),(.37,.68),(.34,.86),(.29,1.02),(.2,1.13),(.12,1.17),(0,1.17)],suit('#5c6b80','#5c6b80','#ffffff','#ff2f3a','#3a4658'),s=(1,.93,1),sm=4,ang=80)
            sweep(g,[(0,-.25,1.08),(.12,-.33,1.04),(.27,-.25,1.12),(.38,-.02,1.17),(.46,.24,1.1),(.5,.42,1.2)],[.03,.05,.065,.075,.08,.01],mat('#ff2f3a',.45),flat=.3,seg=12)
        else:           # Riesenbauch, das Hemd reicht nicht bis unten, Lätzchen
            t=kit.tint(0); sk=kit.tint(2,.5); lathe(g,[(0,.2),(.36,.2),(.56,.3),(.63,.44),(0,.46)],kit.tint(1),sm=3,ang=80); lathe(g,[(0,.4),(.63,.42),(.69,.52),(.66,.62),(0,.62)],sk,sm=3,ang=80); ball(g,.03,mat('#8a4a34',.7),(0,-.685,.52),(1,.4,1))
            lathe(g,[(0,.56),(.7,.565),(.715,.66),(.66,.82),(.5,1.0),(.32,1.12),(.14,1.18),(0,1.18)],t,sm=4,ang=80); torus(g,.7,.02,t,(0,0,.57))
            bib=mat('#fffaf0',.6); ball(g,.36,bib,(0,-.36,.86),(.95,.72,.86)); ball(g,.05,mat('#ff5a8a',.4),(-.1,-.625,.86),(1.2,.3,1)); ball(g,.04,mat('#7a4326',.4),(.12,-.625,.8),(1,.3,1.3)); ball(g,.03,mat('#8dd84a',.4),(.03,-.62,.96),(1,.3,1))
    return b
def odd_head(kind):
    def b(r):
        h=grp(r,(0,0,.2)); sk=kit.tint(2,.5); hr=kit.tint(3); ball(h,.3,sk,(0,0,.02),(1,.94,1)); ball(h,.22,sk,(0,-.05,-.13),(1.12,1,.72)); ball(h,.06,sk,(0,-.32,0))
        for sx in(-1,1): ball(h,.07,sk,(sx*.3,.02,0),(.5,.8,1.1))
        if kind=='p':   # Haartolle, riesige Sternbrille, breites Lächeln, Ohrringe
            bl=mat('#ffe27a',.35); ball(h,.33,bl,(0,.07,.08),(1.03,.95,.98)); sweep(h,[(-.2,-.12,.26),(-.06,-.3,.42),(.14,-.26,.52),(.3,-.05,.46)],[.12,.17,.16,.04],bl); sweep(h,[(-.24,.0,.24),(-.1,-.1,.44),(.1,-.02,.52),(.26,.12,.4)],[.12,.16,.15,.04],bl)
            for sx in(-1,1):
                P=[(cos(pi/2+i*pi/5)*(.185 if i%2==0 else .105),sin(pi/2+i*pi/5)*(.185 if i%2==0 else .105)) for i in range(10)]; prism(h,P,.05,mat('#ff3fa0',.12,0,.25,0,1),(sx*.15,-.315,.09),(0,0,sx*.2),bev=.012); P2=[(x*.68,y*.68) for x,y in P]; prism(h,P2,.03,mat('#1a0a24',.04,0,0,0,1),(sx*.15,-.342,.09),(0,0,sx*.2),bev=.006); ball(h,.045,mat('#ffe45a',.1,.95),(sx*.33,.0,-.12))
            sweep(h,[(-.13,-.27,-.1),(0,-.325,-.17),(.13,-.27,-.1)],.034,mat('#ffffff',.2))
        elif kind=='e': # Haare nach hinten geweht, Glupschaugen, Schweiß, Telefon am Ohr
            ball(h,.31,hr,(0,.06,.09),(1,.93,.9)); [sweep(h,[(x,-.1,.3),(x*1.1,.14,.42),(x*1.3,.42,.38+.06*i%.12)],[.09,.1,.01],hr,seg=12) for i,x in enumerate((-.2,-.07,.07,.2))]
            for sx in(-1,1): ball(h,.115,mat(S,.12,0,0,0,1),(sx*.12,-.235,.1),(1,.62,1.2)); ball(h,.036,mat(INK,.05,0,0,0,1),(sx*.105,-.303,.1),(1,.5,1.1)); box(h,(.15,.05,.032),hr,(sx*.13,-.27,.28),(0,sx*-.35,0),bev=.012)
            ball(h,.075,mat('#5a1a1a',.6),(0,-.27,-.14),(1.35,.55,.9)); box(h,(.15,.03,.035),mat('#ffffff',.3),(0,-.305,-.105),bev=.01)
            for p,q in(((-.25,-.22,.24),.035),((.29,-.16,.16),.04),((.22,-.26,-.02),.028),((-.3,-.13,.02),.032)): ball(h,q,mat('#8fe0ff',.05,0,.2,0,1),p,(1,.8,1.5))
            box(h,(.05,.12,.27),mat('#1c1c26',.2),(-.36,-.06,-.02),(.25,0,0),bev=.02); box(h,(.012,.09,.2),mat('#6ad8ff',.2,0,1.2),(-.388,-.06,-.02),(.25,0,0),bev=.004)
        else:           # Hängebacken, Dreifachkinn, Zunge raus, Rest vom letzten Eis
            for sx in(-1,1): ball(h,.17,sk,(sx*.2,-.12,-.1),(1,1,.95)); ball(h,.06,mat('#ff8a80',.6),(sx*.23,-.262,-.05),(1,.4,.8)); ball(h,.07,mat(S,.12,0,0,0,1),(sx*.105,-.25,.1),(1,.55,1.05)); ball(h,.04,mat(INK,.05,0,0,0,1),(sx*.1,-.288,.09),(1,.5,1.1)); box(h,(.13,.05,.035),hr,(sx*.11,-.27,.2),(0,sx*-.2,0),bev=.012)
            for q,z in((.3,-.25),(.36,-.34)): ball(h,q,sk,(0,.02,z),(1.05,.95,.42))
            ball(h,.09,mat('#6a1a22',.6),(0,-.27,-.13),(1.4,.5,.75)); ball(h,.06,mat('#ff6a7a',.35),(.03,-.325,-.17),(1,.7,1.1)); ball(h,.045,mat('#ff9ac8',.4),(-.16,-.29,-.12),(1.2,.4,1)); ball(h,.03,mat('#7a4326',.4),(.17,-.29,-.17),(1.2,.4,1))
            ball(h,.31,hr,(0,.05,.1),(1,.95,.86)); sweep(h,[(0,-.08,.34),(.03,-.2,.43),(.1,-.26,.36)],[.05,.05,.005],hr,seg=10)
    return b
def odd2_torso(kind):
    def b(r):
        g=grp(r,(0,0,-HZ)); t=kit.tint(0); p=kit.tint(1)
        if kind=='o':   # Kleid, Strickjacke, Schal, Perlenkette
            lathe(g,[(0,.08),(.44,.08),(.42,.25),(.35,.55),(.33,.7),(.32,.9),(.26,1.05),(.14,1.15),(0,1.17)],mat('#8a5aa8',.8),sm=3,ang=80); [ball(g,.03,mat('#f4e6ff',.6),(cos(a)*.415,sin(a)*.415,.22+.13*(i%2)),(1,1,1)) for i in range(14) for a in(2*pi*i/14,)]
            lathe(g,[(.36,.5),(.39,.62),(.37,.85),(.29,1.03),(.2,1.12)],mat('#d8c2a0',.95),sm=3,ang=80); torus(g,.23,.085,mat('#c85a6a',.95),(0,-.01,1.08)); [ball(g,.032,mat('#fffaf0',.15),(cos(a)*.24,sin(a)*.3-.02,.98-.1*math.sin(a-pi)),(1,1,1)) for i in range(9) for a in(pi+.4+i*(pi-.8)/8,)]
        elif kind=='i': # bauchfreies Neon-Oberteil, weite Hose
            lathe(g,[(0,.22),(.24,.23),(.35,.32),(.36,.5),(.32,.56),(0,.56)],mat('#3a3f8a',.6),sm=2,ang=80); lathe(g,[(0,.54),(.31,.55),(.3,.68),(0,.7)],kit.tint(2,.5),sm=2,ang=80); lathe(g,[(0,.66),(.35,.67),(.35,.86),(.29,1.02),(.2,1.13),(.12,1.17),(0,1.17)],stripes('#2affc8','#ff4ad0',5,.4),sm=3,ang=80); torus(g,.355,.03,mat('#fff04a',.3),(0,0,.68)); torus(g,.335,.035,mat('#ffcb3a',.2,.9),(0,0,.545))
        else:           # Unterhemd voller Flecken, Hosenträger
            lathe(g,[(0,.24),(.22,.25),(.34,.33),(.4,.5),(.4,.55),(0,.55)],mat('#6a5a44',.9),sm=2,ang=80); lathe(g,[(0,.48),(.41,.5),(.44,.64),(.37,.86),(.29,1.02),(.2,1.13),(.12,1.17),(0,1.17)],mat('#e8e2d0',.9),sm=3,ang=80)
            for x,z,q in((.1,.75,.06),(-.14,.62,.05),(.03,.9,.035)): ball(g,q,mat('#b08a3a',.8),(x,-(.42 if z<.7 else .39 if z<.8 else .33),z),(1,.3,1))
            for sx in(-1,1): sweep(g,[(sx*.17,-.37,.52),(sx*.18,-.41,.66),(sx*.17,-.35,.88),(sx*.13,-.2,1.08),(sx*.12,.1,1.1)],.028,mat('#a83a2a',.6),flat=.5,seg=8)
    return b
def odd2_head(kind):
    def b(r):
        h=grp(r,(0,0,.2)); sk=kit.tint(2,.5); hr=kit.tint(3); ball(h,.3,sk,(0,0,.02),(1,.94,1)); ball(h,.22,sk,(0,-.05,-.13),(1.12,1,.72))
        for sx in(-1,1): ball(h,.07,sk,(sx*.3,.02,0),(.5,.8,1.1))
        if kind=='o':
            gr=mat('#e4e6ee',.8); ball(h,.06,sk,(0,-.32,0)); ball(h,.325,gr,(0,.06,.09),(1.02,.95,.95)); ball(h,.17,gr,(0,.16,.4)); [ball(h,.085,gr,(cos(a)*.27,sin(a)*.2-.04,.24),(1,1,1)) for i in range(7) for a in(pi+.1+i*(pi-.2)/6,)]
            for sx in(-1,1): ball(h,.07,mat(S,.12,0,0,0,1),(sx*.11,-.25,.07),(1,.55,1)); ball(h,.045,mat(INK,.05,0,0,0,1),(sx*.105,-.285,.06),(1,.5,1)); torus(h,.105,.016,mat('#c84a8a',.2),(sx*.115,-.31,.07),(pi/2,0,0)); ball(h,.05,mat('#ff9a9a',.7),(sx*.2,-.23,-.08),(1,.4,.8)); box(h,(.12,.04,.022),gr,(sx*.11,-.28,.2),(0,sx*.2,0),bev=.008)
            box(h,(.05,.02,.016),mat('#c84a8a',.2),(0,-.33,.08),bev=.005); sweep(h,[(-.08,-.29,-.13),(0,-.31,-.16),(.08,-.29,-.13)],.016,mat('#b0404a',.5))
        elif kind=='i':
            pk=mat('#ff5ac8',.4); bl=mat('#5ad8ff',.4); ball(h,.05,sk,(0,-.315,-.01)); ball(h,.33,pk,(0,.07,.08),(1.02,.93,.98))
            for sx,m in((-1,pk),(1,bl)): ball(h,.14,m,(sx*.3,.1,.28)); sweep(h,[(sx*.34,.1,.26),(sx*.48,.12,.1),(sx*.47,.1,-.18),(sx*.4,.08,-.34)],[.1,.12,.1,.02],m); sweep(h,[(0,-.2,.3),(sx*.12,-.25,.27),(sx*.24,-.2,.16)],[.07,.075,.02],m)
            for sx in(-1,1): ball(h,.1,mat(S,.12,0,0,0,1),(sx*.115,-.24,.07),(1,.6,1.1)); ball(h,.062,mat('#1a6ad8',.05,0,0,0,1),(sx*.11,-.285,.065),(1,.5,1.1)); ball(h,.02,mat(S,.05,0,1,0,1),(sx*.09,-.318,.095)); [sweep(h,[(sx*(.17+.02*i),-.27,.15),(sx*(.22+.03*i),-.31,.2-.03*i)],[.012,.004],mat(INK,.4),seg=6) for i in range(3)]
            sweep(h,[(-.07,-.3,-.13),(0,-.33,-.12),(.07,-.3,-.13)],[.025,.045,.025],mat('#ff2a7a',.2))
        else:
            ball(h,.085,mat('#ff4a3a',.4),(0,-.33,0)); ball(h,.31,hr,(0,.07,.07),(1.03,.93,.92)); [sweep(h,[(x,-.05,.3),(x*1.5,-.12+.1*(i%2),.42)],[.06,.005],hr,seg=8) for i,x in enumerate((-.2,-.1,.02,.13,.22))]
            ball(h,.235,mat('#8a7a6a',.95),(0,-.062,-.15),(1.1,1,.66))
            for sx in(-1,1): ball(h,.09,mat('#fff0e8',.12,0,0,0,1),(sx*.11,-.235,.09),(1,.6,1)); ball(h,.045,mat(INK,.05,0,0,0,1),(sx*.11-.03,-.288,.06+.04*sx),(1,.5,1)); ball(h,.1,sk,(sx*.11,-.236,.135),(1.02,.68,.62)); ball(h,.075,mat('#ff7a6a',.6),(sx*.21,-.235,-.03),(1,.45,.8))
            sweep(h,[(-.09,-.3,-.12),(-.02,-.325,-.15),(.05,-.32,-.12),(.1,-.3,-.16)],.022,mat('#8a2f2a',.5))
    return b
def tasche(r): box(r,(.13,.34,.26),mat('#7a2a3a',.35),(0,0,-.27),bev=.05); torus(r,.12,.018,mat('#7a2a3a',.35),(0,0,-.1),(0,pi/2,0)); ball(r,.035,brass(),(.07,0,-.16)); ball(r,.035,brass(),(-.07,0,-.16))
def handy(r): cyl(r,.018,.3,steel(),(0,-.02,.1)); box(r,(.17,.03,.32),mat('#ff4ad0',.25),(0,-.04,.38),bev=.025); box(r,(.14,.012,.27),mat('#bff0ff',.1,0,.9),(0,-.058,.38),bev=.01); box(r,(.14,.012,.27),mat('#1a1a24',.1),(0,-.022,.38),bev=.01); torus(r,.1,.02,mat('#ffffff',.2,0,2.0),(0,-.0,.62),(pi/2,0,0))
def flasche(r): lathe(r,[(0,-.2),(.07,-.2),(.075,-.17),(.075,.05),(.03,.14),(.028,.24),(.036,.25),(0,.25)],mat('#2f7a3a',.1,0,0,0,1),(0,-.04,-.02),sm=2); cyl(r,.077,.12,mat('#f4e6c0',.7),(0,-.04,-.1))
def koffer(r): box(r,(.13,.46,.34),mat('#6a3a1e',.4),(0,0,-.3),bev=.04); box(r,(.14,.47,.03),mat('#4a2612',.4),(0,0,-.24),bev=.005); torus(r,.07,.018,mat('#4a2612',.4),(0,0,-.1),(0,pi/2,0)); [box(r,(.15,.05,.05),brass(),(0,y,-.22),bev=.006) for y in(-.13,.13)]
def fat_limbs():
    t=lambda:kit.tint(0); p=lambda:kit.tint(1); sk=lambda:kit.tint(2,.5)
    bake('p_civd_uarm',lambda r:sweep(r,[(0,0,.04),(0,0,-.1),(0,0,-.31)],[.2,.2,.165],t(),seg=20,n=3,ang=80)); bake('p_civd_farm',lambda r:(sweep(r,[(0,0,0),(0,0,-.13),(0,0,-.28)],[.155,.165,.115],sk(),seg=20,n=3,ang=80),ball(r,.155,sk(),u=20,v=12)))
    bake('p_civd_thigh',lambda r:sweep(r,[(0,0,.05),(0,0,-.1),(0,0,-.27)],[.27,.26,.2],p(),seg=20,n=3,ang=80)); bake('p_civd_shin',lambda r:(sweep(r,[(0,0,0),(0,0,-.14),(0,0,-.25)],[.2,.19,.16],p(),seg=20,n=3,ang=80),ball(r,.2,p(),u=20,v=12)))
# ------------------------------------------------------------------ Wagen
TM=lambda:kit.tint(0,.25); TD=lambda:kit.tint(1,.35)
from innen import *
def horns(r):
    r=grp(r,(.25,0,0))
    for y in(-.62,.62): lathe(r,[(.03,0),(.06,.12),(.2,.35),(.21,.35),(.08,.12)],brass(),(1.0,y,2.78),(0,pi/2,0)); box(r,(.08,.08,.2),dsteel(),(1.02,y,2.67))
def plate(r):
    box(r,(1.1,.06,.62),dsteel(),bev=.015); box(r,(.6,.05,.4),rust(),(.15,-.03,.02),(0,.12,0),bev=.012)
    for x in(-.47,.47):
        for z in(-.23,.23): ball(r,.035,steel(),(x,-.035,z))
def ram(r):
    prism(r,[(0,0),(.55,.12),(.55,.2),(0,.62)],2.1,rust(),bev=.03)
    for i in range(5): lathe(r,[(.1,0),(0,.4)],steel(),(.45,-.84+i*.42,.18),(0,pi/2,0),seg=14)
    for y in(-.6,.6): sweep(r,[(-.2,y,.1),(.1,y,.1)],.07,dsteel(),n=1)
def motor(r):
    box(r,(.6,.6,.3),steel(),(0,0,.15),bev=.05); box(r,(.4,.5,.2),mat('#d5180c',.3),(0,0,.36),bev=.04); 
    for y in(-1,1):
        for i in range(3): sweep(r,[(-.2+i*.2,y*.3,.2),(-.2+i*.2,y*.5,.3),(-.26+i*.2,y*.55,.55)],.05,steel(),n=3)
    cyl(r,.17,.14,brass(),(.02,0,.5))
def turbo(r):
    for y in(-.3,.3):
        lathe(r,[(0,-.5),(.09,-.42),(.15,-.2),(.16,.3),(.12,.36),(.18,.55),(.16,.55),(.08,.3)],mat('#ff8a1c',.3,.2),(0,y,0),(0,-pi/2,0)); cyl(r,.165,.08,steel(),(.1,y,0),(0,pi/2,0)); ball(r,.09,mat('#ffb040',.3,0,2),(-.42,y,0))
    box(r,(.3,.7,.08),dsteel(),(0,0,-.16))
def bigwaffle(r): cone(r,'chili',.0001); lathe(r,[(0,0),(.08,0),(.42,1.3),(.48,1.32),(.48,1.45),(.4,1.46),(0,1.38)],waffle(12,7)); swirl(r,.55,1.0,mat('#fff6e6',.3,0,0,0,.4),(0,0,1.4)); ball(r,.16,mat('#e8202c',.15,0,0,0,1),(0,0,2.35)); [box(r,(.05,.05,.16),mat(c,.4),(cos(a)*.42,sin(a)*.42,1.55+.1*(i%3)),(a,1,.4)) for i,(a,c) in enumerate(zip([j*.7 for j in range(9)],['#ff4f8b','#ffd23b','#38c6ff']*3))]
def freezer(r): box(r,(.8,.8,.55),mat('#dff3ff',.25),(0,0,.28),bev=.07); box(r,(.84,.84,.08),mat('#38a6d8',.3),(0,0,.5),bev=.03); text(r,'*',mat('#38a6d8',.3),.7,(0,-.41,.1)); [sweep(r,[(x,-.42,.02),(x+.02,-.42,-.12)],[.04,.004],ice(),n=2) for x in(-.3,-.1,.2,.33)]
def gun(r):
    b=cannon(r,0,0); 
def cannon_base(r): cyl(r,.34,.12,dsteel(),(0,0,.06),bev=.03); [ball(r,.025,steel(),(cos(a*pi/4)*.29,sin(a*pi/4)*.29,.12)) for a in range(8)]; cyl(r,.12,.2,dsteel(),(0,0,.2))
def cannon_gun(r):
    b=cannon(r,0,0,loc=(0,0,-.4)); ch=list(b.children)
    for c in ch:
        if c.type=='MESH': bpy.data.objects.remove(c)
def carb(r): car(r,(0,0,0),0,'#123456'); 
def tintcar(col):
    def b(r):
        t=kit.tint(0,.25)
        o=grp(r); prism(o,[(-1.9,.35),(-1.95,1.0),(-1.45,1.12),(1.1,1.12),(1.9,.98),(1.95,.35)],1.75,t if not col else mat(col,.25,0,0,0,1),bev=.13); prism(o,[(-1.35,1.1),(-1.05,1.72),(.4,1.72),(.95,1.1)],1.5,mat('#16323f',.05,0,0,0,1),bev=.08); box(o,(1.45,1.52,.12),t if not col else mat('#26407a',.3),(-.33,0,1.75),bev=.05)
        for y in(-.55,.55): ball(o,.14,mat('#fff3b0',.2,0,1),(1.9,y,.78),(.5,1,1)); box(o,(.06,.25,.12),mat('#e82a1c',.3,0,.5),(-1.95,y,.82))
        box(o,(.15,1.8,.18),steel(),(1.95,0,.45),bev=.05); box(o,(.15,1.8,.18),steel(),(-1.95,0,.45),bev=.05)
        if col:
            box(o,(1.3,1.79,.4),mat('#26407a',.3),(-.1,0,.72),bev=.03); box(o,(.25,1.0,.1),dsteel(),(-.3,0,1.85)); box(o,(.2,.4,.16),mat('#2a5cff',.2,0,4),(-.3,.28,1.95),bev=.05); box(o,(.2,.4,.16),mat('#ff2a2a',.2,0,4),(-.3,-.28,1.95),bev=.05)
            for s in(-1,1): text(o,'POLIZEI',mat(S,.4),.3,(-.1,s*.905,.72),(pi/2,0,0 if s<0 else pi))
    return b
def moped(r):
    t=kit.tint(0,.25); g=grp(r); prism(g,[(-.7,.5),(-.75,.8),(-.3,.92),(.0,.85),(.05,.4),(-.5,.38)],.36,t,bev=.1); box(g,(.55,.34,.06),t,(.25,0,.36),bev=.02); prism(g,[(.45,.36),(.62,1.05),(.7,1.05),(.62,.36)],.42,t,bev=.03); box(g,(.65,.3,.12),mat('#5a2f22',.6),(-.35,0,.95),bev=.05); sweep(g,[(.62,0,1.0),(.6,0,1.18)],.04,steel(),n=1); sweep(g,[(.5,-.33,1.2),(.6,0,1.18),(.5,.33,1.2)],.025,INKM()); ball(g,.1,mat('#fff3b0',.2,0,1.5),(.72,0,1.05)); sweep(g,[(.65,0,.9),(.8,0,.3)],.04,steel(),n=1)
def wheel_b(rr): return lambda r:wheel(r,(0,0,0),rr)
def cooltruck(r):
    g=grp(r); box(g,(4.0,2.3,2.4),mat('#eaf6ff',.35),(-1.0,0,1.95),bev=.1); prism(g,[(1.1,.5),(1.1,2.5),(1.9,2.45),(2.4,1.6),(2.7,1.3),(2.7,.5)],2.2,mat('#38a6d8',.25,0,0,0,1),bev=.14); box(g,(5.6,1.5,.3),INKM(),(-.2,0,.55)); 
    fr=grp(g,(2.16,0,2.03),(0,-.53,0)); box(fr,(.06,1.8,.7),mat('#16323f',.05,0,0,0,1)); 
    for s in(-1,1): text(g,'KÜHL & KALT',mat('#38a6d8',.4),.5,(-1.0,s*1.16,2.2),(pi/2,0,0 if s<0 else pi)); ball(g,.15,mat('#fff3b0',.1,0,2),(2.7,s*.75,.95),(.4,1,1)); box(g,(.6,.04,.6),mat('#16323f',.05),(1.75,s*1.1,1.9))
    box(g,(.6,1.2,.5),steel(),(1.0,0,2.95),bev=.08); [sweep(g,[(-2.8+i*.4,-1.1,3.15),(-2.8+i*.4,-1.18,2.95-.1*(i%3))],[.09,.01],ice(),n=2) for i in range(10)]
# ------------------------------------------------------------------ Sachen
IC=dict(vanille='#fff0c0',schoko='#6b3a20',erdbeere='#ff8fb0',zitrone='#fff06a')
def tub(kind):
    def b(r):
        lathe(r,[(0,0),(.2,0),(.25,.36),(.27,.37),(.27,.41),(.23,.41),(.22,.34),(0,.34)],steel() if kind in IC else brass()); cyl(r,.243,.12,mat(IC[kind],.5) if kind in IC else mat(FAM[kind]['main'],.4),(0,0,.2),bev=.005)
        if kind in IC: [ball(r,.12,mat(IC[kind],.5),(cos(a)*.1,sin(a)*.1,.36)) for a in(0,2.1,4.2)]
        else: signature(r,kind,.19,(0,0,.42))
        sweep(r,[(-.26,0,.36),(-.24,-.12,.5),(0,-.2,.56),(.24,-.12,.5),(.26,0,.36)],.013,dsteel())
    return b
def cup(r): lathe(r,[(0,0),(.055,0),(.085,.14),(.09,.14),(.078,.13),(0,.12)],stripes('#ff6fa0','#fffaf0',10,.5)); 
def conee(r): lathe(r,[(0,0),(.012,0),(.075,.19),(.08,.2),(.07,.2),(0,.18)],waffle(8,4))
def syringe(r): cyl(r,.035,.2,mat('#ffb040',.1,0,.8),(0,0,0)); cyl(r,.045,.03,steel(),(0,0,.11)); cyl(r,.045,.03,steel(),(0,0,-.11)); cyl(r,.012,.14,steel(),(0,0,.18)); cyl(r,.05,.02,mat('#e8202c',.3),(0,0,.25)); sweep(r,[(0,0,-.12),(0,0,-.26)],[.01,.001],steel(),n=1)
def medkit(r): box(r,(.34,.13,.24),mat('#f7f7f7',.35),bev=.04); box(r,(.06,.14,.17),mat('#e8202c',.4)); box(r,(.17,.14,.06),mat('#e8202c',.4)); torus(r,.06,.014,dsteel(),(0,0,.12),(pi/2,0,0))
def pills(r): cyl(r,.055,.13,mat('#ff8a1c',.2),(0,0,0)); cyl(r,.06,.05,mat(S,.4),(0,0,.09)); cyl(r,.057,.06,mat(S,.6),(0,0,-.01))
def defi(r): box(r,(.32,.16,.22),mat('#ffd21a',.35),bev=.04); [box(r,(.11,.06,.13),mat('#e8202c',.3),(x,-.11,.0),bev=.02) for x in(-.08,.08)]; box(r,(.1,.02,.06),mat('#6dff1e',.2,0,2),(0,-.08,.08))
def repair(r): box(r,(.4,.18,.18),mat('#e8391c',.35),bev=.03); torus(r,.08,.015,dsteel(),(0,0,.1),(pi/2,0,0)); sweep(r,[(-.2,-.05,.12),(.15,-.05,.14)],.02,steel(),n=1); torus(r,.035,.014,steel(),(.18,-.05,.14),(pi/2,0,0))
def pick(r): sweep(r,[(0,0,0),(.2,0,0),(.23,0,.03)],.009,steel(),n=2); torus(r,.045,.012,brass(),(-.045,0,0),(pi/2,0,0)); sweep(r,[(0,.03,0),(.18,.03,.03),(.2,.03,0)],.008,steel(),n=2)
def crate(r): box(r,(.8,.6,.5),wood(),(0,0,.25),bev=.02); [box(r,(.84,.64,.07),mat('#7e4520',.6),(0,0,z)) for z in(.06,.44)]
def lootbox(r): crate(r); [ball(r,.05,mat(c,.4),(x,y,.52)) for x,y,c in((-.2,.1,'#ff4f8b'),(.1,-.1,'#ffd23b'),(.25,.12,'#38c6ff'),(-.05,.15,'#7be04a'),(0,0,'#ff7a1c'))]; box(r,(.3,.65,.1),mat('#ffd23b',.4),(0,0,.3))
def sprink(r): lathe(r,[(0,0),(.09,0),(.1,.02),(.1,.2),(.06,.25),(.06,.28),(0,.28)],mat('#ff6fa0',.3)); [ball(r,.02,mat(c,.4),(cos(i*1.3)*.1,sin(i*1.3)*.1,.04+.02*i)) for i,c in enumerate(['#ffd23b','#38c6ff',S,'#7be04a']*2)]
def cash(r): box(r,(.2,.1,.05),mat('#4fae5a',.6),bev=.01); box(r,(.06,.11,.055),mat('#fff3d0',.6),bev=.005)
def ammo(r): box(r,(.26,.16,.16),mat('#4a6a3a',.5),bev=.02); text(r,'MUNI',mat('#ffd23b',.4),.07,(0,-.082,0),ext=.003)
# ------------------------------------------------------------------ Stadt
def tint_house(w,d,fl,kind,shop=None,seed=0):
    def b(r):
        o=house(r,(0,0,0),0,w,d,fl,'#101010','#202020',kind,'#303030',shop,seed)
        rep={}
        for x in rec(r):
            if x.type!='MESH': continue
            m=x.material_slots[0].material; s=kit.SPEC[m.name]
            for c,k in(('#101010',0),('#303030',1)):
                if s['c']==c: x.material_slots[0].link='OBJECT'; x.material_slots[0].material=kit.tint(k)
            if s['c']=='#202020': x.material_slots[0].link='OBJECT'; x.material_slots[0].material=rtint() if s['cls']=='stripe' else kit.tint(2)
    return b
def rtint():
    m=stripes('#02ff01','#02ff01',1.6,.25,1,'Object',.7); return m
def tree_b(c): return lambda r:tree(r,(0,0,0),1,c)
def umbrella(r): sweep(r,[(0,0,0),(0,0,2.2)],.04,mat('#fffaf0',.5),n=1); lathe(r,[(1.3,0),(1.0,.28),(.5,.5),(0,.6)],stripes('#ff5a5a','#fffaf0',8,.5),(0,0,1.8),sm=2,seg=32); box(r,(.7,1.7,.12),mat('#38a6d8',.6),(1.3,0,.3)); box(r,(.7,.6,.12),mat('#38a6d8',.6),(1.3,.9,.5),(-.7,0,0))
def bench(r): [box(r,(1.6,.12,.05),wood(),(0,-.15+i*.15,.45),bev=.01) for i in range(3)]; [box(r,(1.6,.05,.12),wood(),(0,.27,.62+i*.17),bev=.01) for i in range(2)]; [box(r,(.08,.45,.45),INKM(),(x,0,.23),bev=.02) for x in(-.65,.65)]
def hedge(r): box(r,(3,.7,1.0),noisy('#4a9a3a','#3a8030',4),(0,0,.5),bev=.18)
def fence(r): [prism(r,[(-.07,0),(.07,0),(.07,.8),(0,.95),(-.07,.8)],.05,mat('#fffaf0',.7),(-1.35+i*.3,0,0),bev=0) for i in range(10)]; [box(r,(3,.05,.08),mat('#fffaf0',.7),(0,.04,z),bev=0) for z in(.25,.65)]
def trash(r): cyl(r,.3,.85,mat('#3a7a5a',.5),(0,0,.43),bev=.04); cyl(r,.33,.12,mat('#2a5a44',.5),(0,0,.88),bev=.04)
def hydrant(r): cyl(r,.16,.6,mat('#e8391c',.35),(0,0,.3)); ball(r,.17,mat('#e8391c',.35),(0,0,.6)); cyl(r,.08,.5,mat('#e8391c',.35),(0,0,.4),(0,pi/2,0)); cyl(r,.2,.08,mat('#e8391c',.35),(0,0,.04))
def container(c): return lambda r:(box(r,(6,2.4,2.5),mat(c,.5),(0,0,1.25),bev=.05),[box(r,(.12,2.46,2.3),mat(c,.6),(-2.7+i*.45,0,1.25),bev=.02) for i in range(13)])
def garageb(r):
    box(r,(4.4,5,2.9),kit.tint(0),(0,0,1.45),bev=.06); box(r,(4.8,5.4,.3),mat('#8a4a3a',.7),(0,0,3.0),bev=.06); box(r,(3.4,.12,2.3),mat('#e6ebef',.5),(0,-2.5,1.15)); [box(r,(3.3,.15,.05),mat('#b8c0c8',.5),(0,-2.52,.3+i*.42),bev=0) for i in range(5)]
def gate(r): [box(r,(5,.12,.36),mat('#c9ced6',.4,.7),(0,0,.2+i*.38),bev=.03) for i in range(10)]; box(r,(1.6,.14,.5),mat('#ffd21a',.4),(0,-.02,1.5))
def werkstatt(r):
    W,D,H=14,10,6; c=mat('#ffb04a',.7); box(r,(W,D*.45,H),c,(0,D*.275,H/2),bev=.08); [box(r,(.6,D*.55,H),c,(x,-D*.225,H/2),bev=.05) for x in(-6.7,6.7)]; box(r,(W+.5,D+.5,.4),mat('#4a4654',.7),(0,0,H+.1),bev=.08); box(r,(W,.3,1.6),mat('#1b1420',.5),(0,-D/2,H-.9),bev=.05); text(r,'WERKSTATT',mat('#ffb01f',.4,0,2),1.15,(0,-D/2-.2,H-.92),ext=.06)
    for x in(-3.3,3.3): box(r,(3.2,.1,3.2),mat('#2a2632',.7),(x,D*.045,1.7)); 
    torus(r,.8,.2,rub(),(-6,-D/2-.4,.8),(pi/2,0,0)); torus(r,.8,.2,rub(),(-6,-D/2-.6,2.0),(1.3,0,0)); [box(r,(.9,.12,.25),steel(),(x,-.0,1.9)) for x in(-1.2,1.2)]; box(r,(4.4,6.,.05),mat('#ffd21a',.6),(0,-D/2-1.2,.04),bev=0); box(r,(4.0,5.6,.06),mat('#8a8590',.8),(0,-D/2-1.2,.05),bev=0)
def supermarkt(r):
    W,D,H=16,11,5; box(r,(W,D,H),mat('#f4f7ef',.7),(0,0,H/2),bev=.08); box(r,(W+.4,D+.4,.5),mat('#4fae5a',.5),(0,0,H),bev=.1); box(r,(12.5,.2,2.7),mat('#2f7f9a',.05,0,0,0,1),(0,-D/2,1.6)); [box(r,(.15,.3,2.8),mat(S,.5),(-6.2+i*2.48,-D/2-.02,1.6)) for i in range(6)]
    box(r,(11,.5,1.5),mat('#4fae5a',.4),(0,-D/2-.15,4.1),bev=.1); text(r,'FROSTI-MARKT',mat(S,.4,0,1),1.05,(0,-D/2-.45,4.1),ext=.05); cone(r,'cheese',1.6,(6.6,-2,5.2)); [box(r,(1.2,.8,.6),wood(),(x,-D/2-.9,.3)) for x in(-5.2,-3.8,4.6)]; [ball(r,.16,mat(c,.5),(x+dx,-D/2-.9+dy,.65)) for x,c in((-5.2,'#ff5a3a'),(-3.8,'#ffd23b'),(4.6,'#7be04a')) for dx in(-.35,0,.35) for dy in(-.2,.15)]
def stand(r):
    [sweep(r,[(x,y,0),(x,y,2.4)],.05,wood(),n=1) for x in(-1.3,1.3) for y in(-.8,.8)]; box(r,(2.9,2.0,.1),stripes('#3a2b4a','#6a4a7a',2,.5,0,'Object'),(0,0,2.45),(.12,0,0)); box(r,(2.6,.7,1.0),wood(),(0,-.6,.5)); box(r,(2.2,.05,.45),INKM(),(0,-1.0,2.05)); text(r,'PSSST!',mat('#ff5ad0',.4,0,3),.36,(0,-1.04,2.05),ext=.02)
    pistol(r,loc=(-.8,-.6,1.05),rot=(pi/2,0,.3),s=1.3); scoop(r,loc=(.2,-.7,1.05),s=1.2); bomb(r,loc=(.95,-.6,1.0),s=1.2)
def riesenrad(r):
    for y in(-1.2,1.2): [sweep(r,[(s*5,y*1.6,0),(0,y,11)],.22,mat('#fffaf0',.4),n=1) for s in(-1,1)]
    cyl(r,.6,3.4,brass(),(0,0,11),(pi/2,0,0))
def riesenrad_rad(r):
    for y in(-.9,.9): torus(r,9,.14,mat('#ff5a8a',.35),(0,y,0),(pi/2,0,0),seg=48,rs=8); [sweep(r,[(0,y,0),(cos(a)*9,y,sin(a)*9)],.07,mat('#fffaf0',.4),n=1,seg=6) for a in[i*pi/6 for i in range(12)]]
    [ball(r,.16,mat(['#ffd23b','#38c6ff','#ff4f8b'][i%3],.3,0,3),(cos(i*pi/18)*9,-1.05,sin(i*pi/18)*9)) for i in range(36)]
def gondel(c): return lambda r:(lathe(r,[(0,-2.2),(.8,-2.1),(1.0,-1.6),(1.0,-1.3),(.9,-1.3),(.9,-1.6),(0,-1.9)],mat(c,.3)),lathe(r,[(1.1,-.3),(0,.1)],mat(c,.3)),[sweep(r,[(x,0,-1.3),(x,0,-.3)],.04,steel(),n=1) for x in(-.9,.9)])
def zelt(r): lathe(r,[(7,0),(7,3.6)],stripes('#e8391c','#fffaf0',12,.5),seg=48); lathe(r,[(7.6,3.4),(4,5.4),(1.2,8),(0,9)],stripes('#e8391c','#fffaf0',12,.5),sm=3,seg=48); sweep(r,[(0,0,8.8),(0,0,11)],.08,steel(),n=1); prism(r,[(0,0),(1.8,.4),(0,.9)],.05,mat('#ffd23b',.5),(0,0,10)); prism(r,[(-1.5,0),(1.5,0),(1.2,2.6),(-1.2,2.6)],.2,INKM(),(0,-6.95,0))
def fabrik(r):
    W,D,H=20,13,7; box(r,(W,D,H),noisy('#b5604a','#a05440',2),(0,0,H/2),bev=.08)
    for i in range(4): prism(r,[(-2.5,0),(2.5,0),(2.5,.3),(-2.5,2.6)],D,mat('#6a7480',.6),(-7.5+i*5,0,H-.05),bev=.04); box(r,(.12,D-1,1.6),mat('#9fd8f0',.1,0,.3),(-10.0+i*5,0,H+1.2))
    for x in(-6,-2,2,6): win(r,(x,-D/2,4.6),0,2.4,2.2); win(r,(x,D/2,4.6),pi,2.4,2.2)
    box(r,(4,.2,3.6),mat('#4a5a6a',.6),(0,-D/2,1.8)); [lathe(r,[(1.1,0),(.8,14),(.95,14.2),(.95,14.8),(.6,14.8)],stripes('#c8684e','#fffaf0',5,.25,1),(x,3,0)) for x in(7,3.6)]
def halle(r): W,D,H=18,12,6; box(r,(W,D,H),kit.tint(0),(0,0,H/2),bev=.08); lathe(r,[(6.4,-9.4),(6.4,9.4)],mat('#8a93a0',.5,.4),(0,0,3.9),(0,pi/2,0),(.62,1,1)); [box(r,(4,.2,4),mat('#d8553a',.5),(x,-D/2,2)) for x in(-5,0,5)]; text(r,'HAFEN 7',mat('#fffaf0',.4),.9,(0,-D/2-.05,4.9))
def kran(r):
    for x in(-3,3):
        for y in(-3,3): sweep(r,[(x,y,0),(x*.8,y*.8,12)],.25,mat('#ffb01f',.4),n=1)
    box(r,(6,6,1),mat('#ffb01f',.4),(0,0,12)); box(r,(24,1.4,1.2),mat('#ffb01f',.4),(6,0,14)); box(r,(2.4,2.4,2.2),mat('#4a5a6a',.4),(0,-1.5,13.6)); sweep(r,[(14,0,13.4),(14,0,7)],.05,INKM(),n=1); box(r,(3,2.4,2),mat('#38a6d8',.5),(14,0,6)); sweep(r,[(0,0,14),(0,0,18),(17,0,14.5)],.07,INKM(),n=1)
def turm(r): box(r,(6,6,16),mat('#f0dcc0',.8),(0,0,8),bev=.1); [win(r,(0,-3,z),0,1.2,2) for z in(5,9)]; [(cyl(r,1.6,.2,mat('#fffaf0',.5),(3.0*sin(a),-3.0*cos(a),13),(pi/2,0,a)),box(grp(r,(3.12*sin(a),-3.12*cos(a),13),(0,0,a)),(.14,.06,1.1),INKM(),(0,0,.45)),box(grp(r,(3.12*sin(a),-3.12*cos(a),13),(0,0,a)),(.8,.06,.14),INKM(),(.35,0,0))) for a in(0,pi/2,pi,-pi/2)]; lathe(r,[(4.8,0),(3.4,1.5),(.8,6),(0,9)],mat('#3f8f7f',.5),(0,0,16),seg=4,sm=1,rot=(0,0,pi/4)); box(r,(1.8,.2,3),wood(),(0,-3,1.5))
def bahnhof(r):
    W,D=24,12; box(r,(W,D,7),mat('#e8c79a',.8),(0,0,3.5),bev=.08); prism(r,[(-13,0),(13,0),(9,3.4),(-9,3.4)],D+1,mat('#7a4a5a',.6),(0,0,7),bev=.1); box(r,(7,D+1,10),mat('#f0d8b0',.8),(0,0,5),bev=.08); prism(r,[(-4,0),(4,0),(0,3)],D+1.6,mat('#7a4a5a',.6),(0,0,10),bev=.1); cyl(r,1.3,.3,mat(S,.4),(0,-6.6,8.4),(pi/2,0,0)); box(r,(.12,.1,.9),INKM(),(0,-6.8,8.75)); box(r,(.6,.1,.12),INKM(),(.28,-6.8,8.4)); text(r,'BAHNHOF',mat(INK,.4),1.1,(0,-6.56,6.2),ext=.04)
    [win(r,(x,-D/2,3.6),0,1.6,3) for x in(-10,-7.4,-5,5,7.4,10)]; [box(r,(1.7,.2,3.4),wood(),(x,-6.5,1.7)) for x in(-1.1,1.1)]
def huette(r): box(r,(2.6,2.6,2.3),stripes('#fffaf0','#ff8a5a',2.3,.5,0,'Object'),(0,0,1.45),bev=.0); prism(r,[(-1.7,0),(1.7,0),(0,1.1)],3.1,kit.tint(0),(0,0,2.55),bev=.05); box(r,(.9,.1,1.8),kit.tint(0),(0,-1.32,1.2))
def boot(r): prism(r,[(-3,.9),(3.6,1.2),(2.6,0),(-2.6,0)],2.2,mat('#fffaf0',.4),bev=.2); box(r,(5.5,2.0,.1),wood(),(0,0,.95)); box(r,(1.8,1.4,1.3),mat('#38a6d8',.4),(-1,0,1.6),bev=.1); sweep(r,[(.6,0,1),(.6,0,5)],.07,wood(),n=1); prism(r,[(0,0),(2.4,0),(0,3.4)],.05,mat('#ffeccc',.7),(.7,0,1.5),bev=0)
def brunnen(r): lathe(r,[(3.4,0),(3.5,.7),(3.1,.7),(3.0,.3),(0,.3)],mat('#d8cdbc',.8)); cyl(r,3.05,.1,mat('#5cc8e8',.05),(0,0,.5)); lathe(r,[(.5,.3),(.35,1.6),(1.4,2.0),(1.3,2.1),(0,1.9)],mat('#d8cdbc',.8)); cone(r,'atom',1.5,(0,0,1.9))
def silo(r): cyl(r,2.4,9,mat('#c8d0d8',.35,.6),(0,0,4.5)); lathe(r,[(2.4,0),(0,1.6)],mat('#a8b0b8',.35,.6),(0,0,9)); [torus(r,2.42,.06,dsteel(),(0,0,z)) for z in(2,4.5,7)]
if __name__=='__main__':
    ONLY=sys.argv[2:] 
    if ONLY:
        _b=bake
        def bake(n,*a,**k):
            if any(n.startswith(o) for o in ONLY): _b(n,*a,**k)
    for k,f in FAMS.items():
        bake('p_%s_torso'%k,torso(f,k)); bake('p_%s_head'%k,headb(f,k)); bake('p_%s_hat'%k,hatb(f,k))
        limbs('p_%s_'%k,stripes(f['main'],f['line'],8,.12) if k not in('police','dealer') else mat(f['main'],.65),mat(f['shirt'],.5)) if False else None
    def L(k,f):
        # Materialien gehören zur jeweiligen Szene, darum erst im Bau erzeugen
        m=(lambda:stripes(f['main'],f['line'],8,.12)) if k not in('police','dealer','civ') else ((lambda:mat(f['main'],.65)) if k!='civ' else (lambda:kit.tint(0))); pm=m if k!='civ' else (lambda:kit.tint(1)); cu=(lambda:mat(f['shirt'],.5)) if k!='civ' else (lambda:kit.tint(2,.5)); p='p_%s_'%k
        bake(p+'uarm',lambda r:sweep(r,[(0,0,.02),(0,0,-.1),(0,0,-.31)],[.135,.13,.112],m(),seg=20,n=3,ang=80))
        bake(p+'farm',lambda r:(sweep(r,[(0,0,0),(0,0,-.15),(0,0,-.27)],[.112,.108,.1],m(),seg=20,n=3,ang=80),ball(r,.112,m(),u=20,v=12),cyl(r,.092,.07,cu(),(0,0,-.28))))
        bake(p+'thigh',lambda r:sweep(r,[(0,0,.05),(0,0,-.1),(0,0,-.27)],[.18,.165,.14],pm(),seg=20,n=3,ang=80)); bake(p+'shin',lambda r:(sweep(r,[(0,0,0),(0,0,-.14),(0,0,-.25)],[.14,.132,.125],pm(),seg=20,n=3,ang=80),ball(r,.14,pm(),u=20,v=12)))
    for k,f in FAMS.items(): L(k,f)
    L('civ',{})
    bake('p_foot',foot)
    for s,n in((-1,'l'),(1,'r')): bake('p_hand_'+n,handb(s)); bake('p_open_'+n,handb(s,True)); bake('p_civ_hand_'+n,handb(s,True,lambda:kit.tint(2,.5)))
    for k in 'mfk': bake('p_civ%s_torso'%k,civ_torso(k)); bake('p_civ%s_head'%k,civ_head(k))
    for k in 'ped': bake('p_civ%s_torso'%k,odd_torso(k)); bake('p_civ%s_head'%k,odd_head(k))
    fat_limbs(); bake('i_koffer',koffer,q=.6)
    for k in 'oib': bake('p_civ%s_torso'%k,odd2_torso(k)); bake('p_civ%s_head'%k,odd2_head(k))
    bake('i_tasche',tasche,q=.6); bake('i_handy',handy,q=.6); bake('i_flasche',flasche,q=.6)
    for w,fn in WEAP.items(): bake('w_'+w,lambda r,fn=fn:fn(r),rz=-pi/2 if w!='bomb' else 0,scale=1.35,q=.6)
    H=-pi/2; T=1.2
    bake('t_body',truck_body,H,T,q=.62); bake('t_inside',truck_inside,H,T,q=.6); bake('t_door_l',truck_door(1),H,T,q=.6); bake('t_door_r',truck_door(-1),H,T,q=.6); bake('t_steer',steer,H,T,q=1.4); bake('t_horns',horns,H,T); bake('t_wheel',wheel_b(.42),H,T)
    for k in FAM: bake('t_cone_'+k,lambda r,k=k:cone(r,k,.95),H,T)
    for n,b in(('plate',plate),('ram',ram),('motor',motor),('turbo',turbo),('waffle',bigwaffle),('freezer',freezer),('cannon_base',cannon_base),('cannon_gun',cannon_gun)): bake('u_'+n,b,H,T)
    bake('v_car',tintcar(None),H); bake('v_police',tintcar('#f4f6fa'),H); bake('v_moped',moped,H); bake('v_cool',cooltruck,H,1.1); bake('v_wheel',wheel_b(.36),H)
    for k in list(IC)+list(FAM): bake('i_tub_'+k,tub(k),q=.6)
    for n,b in dict(cup=cup,cone=conee,syringe=syringe,medkit=medkit,pills=pills,defi=defi,repair=repair,pick=pick,crate=crate,lootbox=lootbox,sprinkles=sprink,cash=cash,ammo=ammo).items(): bake('i_'+n,b,q=.6)
    for i,(w,d,fl,kd) in enumerate([(8,8,2,'gable'),(8.6,8,3,'gable'),(9,8.5,2,'flat'),(8.6,8,4,'flat'),(8,8,3,'flat')]): bake('h_%d'%i,tint_house(w,d,fl,kd,None,i),q=.5)
    for i,(t,c) in enumerate([('BÄCKEREI','#d8553a'),('CAFÉ MARE','#2f8f7a'),('FISCH','#3a6fb0'),('BLUMEN','#c04d90'),('BARBIER','#3a3a6a')]): bake('h_s%d'%i,tint_house(8.6,8,2+i%3,'gable' if i%2 else 'flat',(t,c),20+i),q=.5)
    bake('h_villa',tint_house(12,10,2,'gable',None,77),q=.5)
    for n,b in dict(garage=garageb,lager=lagerb,lager_in=lager_in,gate=gate,werkstatt=werkstatt,supermarkt=supermarkt,stand=stand,rad=riesenrad,rad_rad=riesenrad_rad,zelt=zelt,fabrik=fabrik,halle=halle,kran=kran,turm=turm,bahnhof=bahnhof,huette=huette,boot=boot,brunnen=brunnen,silo=silo).items(): bake('b_'+n,b,q=.5)
    for i,c in enumerate(['#ff5a8a','#ffd23b','#38c6ff']): bake('b_gondel%d'%i,gondel(c),q=.5)
    for i,c in enumerate(['#d8553a','#38a6d8','#4fae5a']): bake('d_container%d'%i,container(c),q=.5)
    for n,b in dict(tree=tree_b('#4fa83a'),tree2=tree_b('#7ab83a'),palm=lambda r:palm(r,(0,0,0)),lamp=lambda r:lamp(r,(0,0,0)),umbrella=umbrella,bench=bench,hedge=hedge,fence=fence,trash=trash,hydrant=hydrant).items(): bake('d_'+n,b,q=.5)
    for x in('ball','cube'): bake('x_'+x,(lambda r:ball(r,1,kit.tint(0,.35))) if x=='ball' else (lambda r:box(r,(1,1,1),kit.tint(0),bev=0)),q=.6)
    json.dump(dict(mats=MAT,models=MAN),open(OUT+'/models%s.json'%('_part' if ONLY else ''),'w')); print('MATS',len(MAT))
