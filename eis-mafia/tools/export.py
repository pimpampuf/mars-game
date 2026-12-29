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
        g=grp(r,(0,0,-HZ)); w=1.16 if k=='cheese' else (.92 if k=='ink' else 1.0)
        B=[(0,.24),(.2,.25),(.33,.34),(.435,.52),(.45,.68),(.4,.86),(.31,1.02),(.2,1.13),(.12,1.17),(0,1.17)]
        lathe(g,B,suit(f['main'],f['line'],f['shirt'],f['tie'],f['dark']),s=(w,w*.93,1),sm=4,ang=80)
        prism(g,[(-.05,0),(.05,0),(.035,-.07),(-.035,-.07)],.07,mat(f['tie'],.5),(0,-.24,1.08),(-.5,0,0),bev=.02)
        for z in(.44,.56): ball(g,.027,brass(),(0,-(.41 if z<.5 else .452)*w*.93,z),(1,.5,1))
        if k=='atom':
            bk=grp(g,(0,.42,.75)); lathe(bk,[(0,-.3),(.2,-.3),(.22,-.27),(.22,-.1),(.235,-.09),(.235,-.05),(.22,-.04),(.22,.27),(.2,.3),(0,.3)],mat('#ffd21a',.4)); box(bk,(.03,.1,.35),mat('#8dff2a',.2,0,2.5),(.22,0,0)); box(bk,(.03,.1,.35),mat('#8dff2a',.2,0,2.5),(-.22,0,0))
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
# ------------------------------------------------------------------ Wagen
TM=lambda:kit.tint(0,.25); TD=lambda:kit.tint(1,.35)
def truck_body(r):
    g=grp(r); main=TM(); dk=TD(); cr=mat(CREAM,.28,0,0,0,.8); W=2.1
    prof=[(-2.35,.5),(-2.35,2.5),(1.25,2.5),(1.75,1.62),(2.4,1.42),(2.5,1.1),(2.5,.5)]
    b=prism(g,prof,W,cr,bev=.14,seg=4)
    cut(b,prism(g,[(-2.22,.62),(-2.22,2.38),(1.2,2.38),(1.62,1.62),(1.62,.62)],W-.2,cr,bev=0))
    cut(b,box(g,(1.75,.6,.92),cr,(-.75,-1.05,1.78),bev=0)); 
    for y in(-1,1): cut(b,box(g,(.6,.5,.6),cr,(.75,y*1.05,1.86),bev=0))
    cut(b,box(g,(.9,1.6,.66),cr,(1.5,0,2.02),bev=0))
    for sx in(1.5,-1.45):
        for sy in(-1,1): cut(b,cyl(g,.52,.6,dk,(sx,sy*1.0,.5),(pi/2,0,0),bev=0)); torus(g,.53,.06,main,(sx,sy*1.05,.5),(pi/2,0,0),a0=-.05,a1=pi+.05)
    box(g,(4.3,1.35,.25),INKM(),(0,0,.5)); box(g,(3.8,1.9,.03),mat('#8a93a0',.5),(-.3,0,.64),bev=0); box(g,(.86,W+.03,.32),main,(.02,0,.72),bev=.05)
    for y in(-1,1): sweep(g,[(-2.2,y*1.055,1.12),(2.35,y*1.055,1.12)],.03,brass(),n=1)
    prism(g,[(-2.42,2.42),(-2.42,2.6),(1.22,2.6),(1.36,2.42)],W+.14,main,bev=.075,seg=4); R=random.Random(3); x=-2.25
    while x<1.15:
        w=R.uniform(.09,.15); l=R.uniform(.08,.42)
        for y in(-1,1): L=l if(y>0 or x<-1.8 or x>.3) else min(l,.14); sweep(g,[(x,y*1.075,2.5),(x,y*1.085,2.42-L*.6),(x,y*1.085,2.4-L)],[w,w*.62,w*.72],main,seg=12,n=4)
        x+=w*1.75
    for i in range(8): l=R.uniform(.05,.3); y=-.9+i*.257; sweep(g,[(-2.385,y,2.5),(-2.39,y,2.42-l*.6),(-2.39,y,2.4-l)],[.13,.08,.09],main,seg=12)
    a=math.atan2(.88,.5); gl=mat('#9fd8f0',.05,0,0,.95); fr=grp(g,(1.52,0,2.08),(0,a-pi/2,0))
    for z in(-.36,.32): box(fr,(.06,1.76,.07),INKM(),(0,0,z))
    for y in(-.86,.86): box(fr,(.06,.07,.72),INKM(),(0,y,-.02))
    box(fr,(.02,1.66,.62),gl,(0,0,-.02),bev=0)
    for y in(-1,1): box(g,(.6,.02,.6),gl,(.75,y*1.0,1.86),bev=0); sweep(g,[(1.35,y*1.05,1.75),(1.45,y*1.3,1.8)],.02,steel(),n=1); box(g,(.06,.2,.3),main,(1.45,y*1.36,1.86),bev=.025); box(g,(.13,.03,.035),steel(),(.52,y*1.07,1.38),bev=.01); sweep(g,[(.38,y*1.052,2.2),(.38,y*1.052,.7),(1.1,y*1.052,.7),(1.1,y*1.052,2.2)],.01,INKM(),n=1)
    for y in(-1,1): cyl(g,.22,.12,steel(),(2.5,y*.72,1.12),(0,pi/2,0),bev=.03); ball(g,.18,mat('#fff3b0',.1,0,2.5),(2.54,y*.72,1.12),(.45,1,1)); prism(g,[(-.27,0),(.27,0),(.27,.17),(-.27,.17)],.16,main,(2.56,y*.72,1.2),(y*-.38,0,pi/2),bev=.03); ball(g,.07,mat('#ff8a1c',.2,0,1),(2.5,y*.95,.85),(.5,1,1)); box(g,(.05,.2,.12),mat('#ff2a1c',.3,0,1.2),(-2.37,y*.85,.95))
    box(g,(.08,1.0,.42),INKM(),(2.5,0,1.0),bev=.03)
    for i in range(6): y=-.4+i*.16; lathe(g,[(.075,0),(.05,.12),(0,.2)],waffle(6,3),(2.54,y,1.19),(pi,0,0),seg=12); lathe(g,[(.075,0),(.05,.1),(0,.16)],waffle(6,3),(2.54,y+.08 if i<5 else 0,.8),(0,0,0),seg=12)
    box(g,(.2,2.2,.2),steel(),(2.6,0,.55),bev=.07); box(g,(.2,2.1,.18),steel(),(-2.45,0,.55),bev=.06)
    box(g,(1.95,.4,.07),wood(),(-.75,-1.2,1.31),bev=.025); aw=grp(g,(-.75,-1.05,2.3),(.42,0,0)); n=9
    for i in range(n): x=-.95+(i+.5)*1.9/n; m=main if i%2==0 else mat('#fffaf0',.5); box(aw,(1.9/n+.002,.75,.035),m,(x,-.36,0),bev=.01); cyl(aw,.95/n,.036,m,(x,-.74,0),bev=.008,seg=16)
    box(g,(1.7,.35,.1),steel(),(-.75,-.78,1.28),bev=.02); box(g,(1.7,.33,.6),mat('#e8eef2',.4),(-.75,-.78,.95),bev=.02)
    box(g,(.5,.5,.12),mat('#7a2f2a',.6),(.75,.45,1.0)); box(g,(.12,.5,.6),mat('#7a2f2a',.6),(.5,.45,1.3)); torus(g,.17,.022,INKM(),(1.28,.45,1.42),(0,-1.1,0)); sweep(g,[(1.3,.45,1.4),(1.55,.45,1.25)],.025,INKM(),n=1)
    box(g,(.8,.03,.34),wood(),(-.75,-1.07,.95),bev=.01); box(g,(1.4,.03,.34),wood(),(-.75,-1.075,.95),bev=.01); text(g,'EIS-MAFIA',mat('#fffaf0',.4,0,.3),.24,(-.75,-1.1,.95),ext=.01); text(g,'EIS-MAFIA',mat('#fffaf0',.4,0,.3),.42,(-.6,1.07,1.6),(pi/2,0,pi),ext=.012); box(g,(2.7,.03,.6),TM(),(-.6,1.055,1.6),bev=.012)
    # Hecktür mit Leiter
    sweep(g,[(-2.38,0,2.3),(-2.38,0,.7)],.012,INKM(),n=1)
    for y in(.45,.85): sweep(g,[(-2.46,y,2.62),(-2.46,y,.75)],.025,steel(),n=1)
    for i in range(6): sweep(g,[(-2.46,.45,.9+i*.32),(-2.46,.85,.9+i*.32)],.02,steel(),n=1)
def horns(r):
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
def lagerb(r):
    c=kit.tint(0); W,D,H=14,12,5.5
    box(r,(W,.4,H),c,(0,D/2-.2,H/2)); [box(r,(.4,D,H),c,(s*(W/2-.2),0,H/2)) for s in(-1,1)]; [box(r,((W-5)/2,.4,H),c,(s*(5/2+(W-5)/4),-D/2+.2,H/2)) for s in(-1,1)]; box(r,(5,.4,H-3.8),c,(0,-D/2+.2,H-(H-3.8)/2))
    box(r,(W+.6,D+.6,.35),mat('#5a5560',.7),(0,0,H+.1),bev=.08); box(r,(W-.4,D-.4,.06),mat('#b8b2a8',.8),(0,0,.03),bev=0)
    box(r,(8.6,.3,1.1),TD(),(0,-D/2-.1,4.7),bev=.06); text(r,'LAGER',mat('#fffaf0',.4,0,1),.8,(0,-D/2-.27,4.7),ext=.04)
    f=grp(r,(-4.6,D/2-1.0,0)); box(f,(3.6,1.1,2.3),mat('#dff3ff',.25),(0,0,1.15),bev=.08); [box(f,(1.0,.1,1.9),mat('#9fd8f0',.08,0,.4),(-1.15+i*1.15,-.55,1.15),bev=.04) for i in range(3)]
    s=grp(r,(4.9,D/2-1.0,0)); box(s,(1.4,1.2,1.6),mat('#3f4654',.35,.8),(0,0,.8),bev=.08); cyl(s,.28,.12,brass(),(0,-.62,.9),(pi/2,0,0)); [sweep(s,[(0,-.7,.9),(cos(a)*.35,-.7,.9+sin(a)*.35)],.03,brass(),n=1) for a in(0,2.1,4.2)]
    w=grp(r,(1.0,D/2-.6,0)); box(w,(2.6,.3,1.9),wood(),(0,0,1.2)); [box(w,(.1,.3,.1),dsteel(),(x,-.2,z)) for x in(-.8,.8) for z in(.8,1.5)]
    [crate(grp(r,(x,y,z),(0,0,a))) for x,y,z,a in((-5.6,0,0,.2),(-5.7,.1,.5,.5),(-5.5,-1.6,0,0),(5.7,.5,0,1.3))]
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
def huette(r): box(r,(2.6,2.6,2.3),stripes('#fffaf0','#ff8a5a',2.5,.5,0,'Object'),(0,0,1.45),bev=.0); prism(r,[(-1.7,0),(1.7,0),(0,1.1)],3.1,kit.tint(0),(0,0,2.55),bev=.05); box(r,(.9,.1,1.8),kit.tint(0),(0,-1.32,1.2))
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
    for w,fn in WEAP.items(): bake('w_'+w,lambda r,fn=fn:fn(r),rz=-pi/2 if w!='bomb' else 0,scale=1.35,q=.6)
    H=-pi/2; T=1.2
    bake('t_body',truck_body,H,T); bake('t_horns',horns,H,T); bake('t_wheel',wheel_b(.42),H,T)
    for k in FAM: bake('t_cone_'+k,lambda r,k=k:cone(r,k,.95),H,T)
    for n,b in(('plate',plate),('ram',ram),('motor',motor),('turbo',turbo),('waffle',bigwaffle),('freezer',freezer),('cannon_base',cannon_base),('cannon_gun',cannon_gun)): bake('u_'+n,b,H,T)
    bake('v_car',tintcar(None),H); bake('v_police',tintcar('#f4f6fa'),H); bake('v_moped',moped,H); bake('v_cool',cooltruck,H,1.1); bake('v_wheel',wheel_b(.36),H)
    for k in list(IC)+list(FAM): bake('i_tub_'+k,tub(k),q=.6)
    for n,b in dict(cup=cup,cone=conee,syringe=syringe,medkit=medkit,pills=pills,defi=defi,repair=repair,pick=pick,crate=crate,lootbox=lootbox,sprinkles=sprink,cash=cash,ammo=ammo).items(): bake('i_'+n,b,q=.6)
    for i,(w,d,fl,kd) in enumerate([(8,8,2,'gable'),(8.6,8,3,'gable'),(9,8.5,2,'flat'),(8.6,8,4,'flat'),(8,8,3,'flat')]): bake('h_%d'%i,tint_house(w,d,fl,kd,None,i),q=.5)
    for i,(t,c) in enumerate([('BÄCKEREI','#d8553a'),('CAFÉ MARE','#2f8f7a'),('FISCH','#3a6fb0'),('BLUMEN','#c04d90'),('BARBIER','#3a3a6a')]): bake('h_s%d'%i,tint_house(8.6,8,2+i%3,'gable' if i%2 else 'flat',(t,c),20+i),q=.5)
    bake('h_villa',tint_house(12,10,2,'gable',None,77),q=.5)
    for n,b in dict(garage=garageb,lager=lagerb,gate=gate,werkstatt=werkstatt,supermarkt=supermarkt,stand=stand,rad=riesenrad,rad_rad=riesenrad_rad,zelt=zelt,fabrik=fabrik,halle=halle,kran=kran,turm=turm,bahnhof=bahnhof,huette=huette,boot=boot,brunnen=brunnen,silo=silo).items(): bake('b_'+n,b,q=.5)
    for i,c in enumerate(['#ff5a8a','#ffd23b','#38c6ff']): bake('b_gondel%d'%i,gondel(c),q=.5)
    for i,c in enumerate(['#d8553a','#38a6d8','#4fae5a']): bake('d_container%d'%i,container(c),q=.5)
    for n,b in dict(tree=tree_b('#4fa83a'),tree2=tree_b('#7ab83a'),palm=lambda r:palm(r,(0,0,0)),lamp=lambda r:lamp(r,(0,0,0)),umbrella=umbrella,bench=bench,hedge=hedge,fence=fence,trash=trash,hydrant=hydrant).items(): bake('d_'+n,b,q=.5)
    for x in('ball','cube'): bake('x_'+x,(lambda r:ball(r,1,kit.tint(0,.35))) if x=='ball' else (lambda r:box(r,(1,1,1),kit.tint(0),bev=0)),q=.6)
    json.dump(dict(mats=MAT,models=MAN),open(OUT+'/models%s.json'%('_part' if ONLY else ''),'w')); print('MATS',len(MAT))
