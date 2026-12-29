import sys, json
from figur import *
G=lambda:mat('#ffc62e',.2,.85); FELL=lambda c='#fffafc':mat(c,.95)
def pelz(k,c='#fffafc',z=1.05):
    for i in range(17): a=2*pi*i/17; ball(k.g,.1+.02*(i%2),FELL(c),(sin(a)*.31,-cos(a)*.27,z-.05*cos(a)))
# ---------------- PROMI
def popstar(p):
    gl=pat('glitter','#ffffff','#b8c4ff',34,.2,.8); k=kunde(p,skin=C_,top=gl,hose=gl,schuh=mat('#ff3fa0',.15,0,0,0,1),lh=(-.62,-.3,1.5),rh=(.3,-.5,1.12),form='fit',head=(0,.08,.1),feet=((-.28,-.05,0,0),(.24,.05,0,0)))
    haar(k,'tolle','#ff5cb4'); augen(k,br='#8a1f6c'); mund(k,'auf',z=-.01); nase(k)
    for sx in(-1,1): stern(k.h,.185,mat('#ffcf2e',.15,.6),(sx*.15,-.33,.09),(0,0,sx*.2),.04,.56); stern(k.h,.13,mat('#3a0a4a',.04,0,0,0,1),(sx*.15,-.355,.09),(0,0,sx*.2),.03,.56)
    g=grp(k.g,(.24,-.5,1.18),(0,-.45,0)); sweep(g,[(0,0,-.12),(0,0,.06)],[.025,.035],BL()); ball(g,.06,steel(),(0,0,.1)); torus(k.g,.33,.035,G(),(0,0,.5)); stern(k.g,.1,G(),(0,-.36,.5)); [sweep(k.g,[on(k,1.0,a,.02),on(k,.8,a*1.25,.05),on(k,.62,a*1.3,.03)],[.03,.05,.004],mat('#ff3fa0',.4)) for a in(-.9,-.5,.5,.9)]
def diva(p):
    gl=pat('glitter','#e8122e','#8a0418',40,.25,.7); k=kunde(p,skin=E_,form='robe',top=gl,arm=mat('#ffffff',.5),hand_=mat('#ffffff',.5),lh=(-.52,-.3,.72),rh=(.6,-.25,1.35),legs=False,head=(0,-.1,-.12)); pelz(k); 
    for sx in(-1,1): sweep(k.g,[(sx*.3,-.2,1.0),(sx*.4,-.32,.75),(sx*.42,-.28,.42)],[.1,.1,.06],FELL())
    haar(k,'lang','#ffe07a'); sonnig(k,'#2a1020','#ffffff',.112); mund(k,'lippen','#d8122a'); nase(k,.05); ball(k.h,.014,BL(),(.13,-.262,-.1)); augen(k,'zu',br='#b8862a',hoch=.02,lid=0) if 0 else None
    g=grp(k.h,(0,.02,.33),(-.08,.2,0)); lathe(g,[(.2,.03),(.4,.0),(.6,.05),(.58,.07),(.3,.05)],BL(),sm=2); lathe(g,[(.27,.02),(.25,.2),(0,.22)],BL(),sm=2); cyl(g,.275,.07,mat('#e8122e',.4),(0,0,.06)); sweep(g,[(.25,-.05,.08),(.4,-.1,.35),(.62,.0,.42)],[.03,.08,.01],FELL(),flat=.4)
    tasche(k.g,(-.52,-.34,.58),'#ffc62e',.75); [ball(k.h,.03,G(),(sx*.31,-.04,-.13)) for sx in(-1,1)]
def rapper(p):
    j=mat('#7a3ae8',.3,0,0,0,.6); k=kunde(p,skin=D_,form='weit',top=j,hose=mat('#20202c',.6),schuh=mat('#ffffff',.3),sohle='#ffc62e',lh=(-.66,-.34,.98),rh=(.6,-.2,.55),head=(-.08,0,0),feet=((-.3,-.05,0,0),(.3,.0,0,0)))
    for z in(.48,.62,.76,.9): torus(k.g,on(k,z,pi/2,.0).x-.03,.062,j,(0,0,z),s=(1,.93,1))
    for sx in(-1,1): torus(k.g,.12,.045,j,(sx*.38,-.0,.88),(0,pi/2-.5*sx,0))
    kette(k,.036,G(),1.12,.76,.5,15); g=eis(k.g,on(k,.63,0,.13),('#ffcf4a','#ffcf4a'),.95); 
    for o in g.children: o.material_slots[0].link='OBJECT'; o.material_slots[0].material=G()
    kappe(k,'#ffcf2e','#7a3ae8',True); augen(k,'normal',.5,INK); brille(k,.085,G(),mat('#ff5a3a',.03,0,0,0,1),False); nase(k,.065); mund(k,'grins','#ffc62e'); bart(k,INK,'stoppel'); [ball(k.h,.03,mat('#e8fbff',.03,0,.4,0,1),(sx*.33,0,-.08)) for sx in(-1,1)]
    [torus(k.g,.035,.013,G(),(-.7+i*.045,-.43,.99),(pi/2,0,0)) for i in range(3)]
def rocker(p):
    l=mat('#1c1820',.22,0,0,0,.8); k=kunde(p,skin=E_,form='m',top=mat('#f0f0f0',.6),arm=l,hose=mat('#c0182a',.35),schuh=l,lh=(-.42,-.42,.72),rh=(.62,-.3,1.42),feet=((-.32,-.05,0,0),(.3,0,0,0)))
    for sx in(-1,1): 
        lathe(k.g,[(.39,.43),(.4,.62),(.375,.86),(.32,1.02),(.23,1.12),(.2,1.1),(.3,.86),(.35,.6),(.35,.43)],l,sm=2,ang=80) if sx<0 else None
        [lathe(k.g,[(.028,0),(0,.1)],steel(),(sx*(.27+.055*i),-.04,1.09-.045*i),(0,sx*(.3+.2*i),0),seg=8) for i in range(3)]
    patch(k,.46,1.08,lambda t:.3+.55*t,mat('#f0f0f0',.6),.075); stern(k.g,.11,mat('#e8122e',.5),on(k,.82,0,.09),(-.1,0,0),.02)
    haar(k,'iro','#2ee86a'); augen(k,'normal',.45,'#2a1a1a',.35,lidc=mat('#3a2a44',.6)); nase(k); mund(k,'zunge'); torus(k.h,.03,.008,steel(),(.31,-.02,-.08))
    g=grp(k.g,(.02,-.5,.6),(0,-.62,0)); prism(g,[(-.4,-.02),(-.32,.2),(-.14,.1),(0,.13),(0,-.13),(-.14,-.1),(-.32,-.24)],.09,mat('#ffcf2e',.15,0,0,0,1),bev=.03); box(g,(.62,.05,.06),wood(),(.28,-.01,0),bev=.01); box(g,(.15,.05,.12),BL(),(.64,0,0),bev=.02); [sweep(g,[(-.24,-.055,z),(.58,-.045,z*.7)],.004,steel(),n=1) for z in(-.02,0,.02)]; box(g,(.03,.03,.12),BL(),(-.12,-.05,0),bev=.008)
def blitz(root,X):
    m=mat('#fff8d8',.3,0,5)
    for i,(x,z,r) in enumerate(((-.68,1.75,.16),(.72,1.95,.12),(-.5,2.12,.08),(.62,.62,.09))):
        for X_ in X: j=X.index(X_); g=grp(root,(X_+x+.05*sin(j*3+i),.7,z+.09*cos(j*2.3+i)),(0,.25,0)); prism(g,[(cos(a*pi/4+pi/2)*(r if a%2==0 else r*.2),sin(a*pi/4+pi/2)*(r if a%2==0 else r*.2)) for a in range(8)],.015,m,bev=0)
def kicker(p):
    k=kunde(p,skin=B_,form='fit',top=stripes('#ffffff','#ffc62e',10,.45),hose=mat('#1a2a6a',.6),arm=mat('#ffc62e',.5),kurzarm=True,shorts=True,schuh=mat('#ff5a1c',.2,0,0,0,1),sohle='#ffffff',socke=mat('#ffffff',.7),lh=(-.6,-.2,.66),rh=(.62,-.28,1.5),head=(0,-.05,.08))
    haar(k,'tolle','#f6e08a'); torus(k.h,.318,.028,mat('#ffc62e',.4),(0,.03,.2),(-.12,0,0)); augen(k,br='#c8a040',brow=-.1); nase(k,.055); mund(k,'grins'); Tk(k,'10','#1a2a6a',.24,.76,0,.05)
    b=grp(k.g,(-.66,-.26,.5)); ball(b,.17,mat('#ffffff',.3,0,0,0,.6)); [ball(b,.062,BL(),V(d).normalized()*.128) for d in((0,-1,.1),(-1,-.4,.4),(.9,-.6,.5),(-.5,-.8,-.8),(.6,-.8,-.7),(0,-.4,1.2),(-1,.3,-.6))]
    g=grp(k.g,(.62,-.32,1.55)); lathe(g,[(0,0),(.08,0),(.08,.04),(.025,.07),(.03,.12),(.11,.2),(.13,.36),(.115,.36),(0,.22)],G(),sm=2); [torus(g,.06,.014,G(),(sx*.14,0,.28),(pi/2,0,0)) for sx in(-1,1)]; stern(g,.06,mat('#ffffff',.2),(0,-.13,.28),d=.02)
# ---------------- EILIGER KUNDE
RUN=dict(feet=((-.2,-.38,.16,-.55),(.2,.36,.2,.85)),lean=(.2,0,0),z=.06,yaw=.62)
def panik(k,br='#3a2418'): augen(k,'gross',0,br,-.35,hoch=.075); tropfen(k,3); eile(k)
def buero(p):
    k=kunde(p,skin=B_,top=suit('#5c6b80','#5c6b80','#ffffff','#ff2f3a','#3a4658'),arm=mat('#5c6b80',.65),hose=mat('#4a5668',.65),cuff=mat('#ffffff',.5),lh=(-.37,-.34,1.36),rh=(.62,.1,.62),**RUN); haar(k,'wuschel','#3a2418'); panik(k); nase(k); mund(k,'zaehne')
    phone(k.g,(-.375,-.24,1.42),(.25,0,pi/2)); sweep(k.g,[(0,-.25,1.08),(.12,-.35,1.04),(.27,-.27,1.12),(.38,-.02,1.17),(.46,.24,1.12),(.5,.42,1.22)],[.03,.05,.065,.075,.08,.01],mat('#ff2f3a',.45),flat=.3,seg=12)
    g=grp(k.g,(.64,.1,.58),(.35,0,.1)); box(g,(.13,.46,.34),mat('#6a3a1e',.4),(0,0,-.24),bev=.04); torus(g,.07,.018,mat('#4a2612',.4),(0,0,-.05),(0,pi/2,0)); [prism(g,[(-.08,-.1),(.08,-.1),(.08,.1),(-.08,.1)],.008,mat('#ffffff',.7),(x,y,z),(a,b,.6),bev=0) for x,y,z,a,b in((.05,.3,.05,.5,.4),(-.05,.45,.25,-.3,.7),(.12,.6,.0,.9,.2))]
def jogger(p):
    n=mat('#d8ff2a',.45,0,.12); k=kunde(p,skin=D_,form='fit',top=n,hose=mat('#22222e',.5),kurzarm=True,shorts=True,schuh=mat('#ff4a2a',.3),sohle='#ffffff',socke=mat('#ffffff',.7),lh=(-.42,-.46,1.02),rh=(.46,.12,.72),**RUN); haar(k,'locken','#2a1a14'); torus(k.h,.325,.045,mat('#ff4a8a',.7),(0,.02,.2),(-.1,0,0)); panik(k,INK); nase(k); mund(k,'auf')
    cyl(k.g,.075,.03,G(),(-.44,-.55,1.06),(pi/2,0,0)); cyl(k.g,.058,.034,W_(),(-.44,-.553,1.06),(pi/2,0,0)); sweep(k.g,[(-.44,-.575,1.06),(-.42,-.575,1.1)],.007,mat('#e8202c',.4),n=1); Tk(k,'42','#22222e',.2,.8,0,.05)
def pizza(p):
    j=mat('#e8391c',.45); k=kunde(p,skin=A_,top=j,hose=mat('#2f3a55',.65),lh=(-.3,-.52,.86),rh=(.3,-.52,.86),schuh=mat('#ffffff',.4),**RUN); haar(k,'zopf','#a8481c'); kappe(k,'#e8391c','#ffffff'); T(k.h,'PIZZA','#ffffff',.11,(0,-.335,.285),(pi/2-.35,0,0)); panik(k,'#8a3a14'); nase(k,.05); mund(k,'zaehne'); bahn(k,[.45,.6,.8,1.0],0,.012,G(),.01)
    for i in range(5): x=.03*sin(i*1.9)+.02*i; g=grp(k.g,(x,-.6,.95+i*.075),(0,.05*sin(i*2.3),.2*sin(i*1.7))); box(g,(.46,.46,.066),mat('#f2dcb0' if i%2 else '#fff4dc',.8),bev=.008); T(g,'PIZZA','#c8301c',.055,(0,-.234,0))
def braut(p):
    w=mat('#ffffff',.55); k=kunde(p,skin=C_,form='kleid',top=w,hose=mat('#8a5638',.5),arm=w,kurzarm=True,schuh=mat('#ffffff',.3),lh=(-.6,-.05,.6),rh=(.34,-.52,1.0),**RUN); [torus(k.g,r,.05,w,(0,0,z),s=(1,.93,1)) for r,z in((.45,.24),(.4,.38),(.345,.52))]; torus(k.g,.275,.026,mat('#ffb0d0',.4),(0,0,.71),s=(1,.93,1))
    haar(k,'dutt','#3a2014'); panik(k,'#2a1a14'); nase(k,.05); mund(k,'zaehne'); [ball(k.h,.03,G(),(sin(a)*.27,-cos(a)*.2+.04,.34)) for a in[-1.2+i*.4 for i in range(7)]]
    ve=mat('#ffffff',.6); [sweep(k.h,[(x*.6,.12,.44),(x*1.2,.5,.42+.05*sin(i*2)),(x*1.7,.85,.2+.08*sin(i*2.4)),(x*2,1.15,.22+.06*sin(i))],[.06,.1,.12,.03],ve,flat=.35,seg=12) for i,x in enumerate((-.2,-.1,0,.1,.2))]
    g=grp(k.g,(.32,-.6,1.08),(.3,0,0)); lathe(g,[(.02,-.2),(.04,-.1),(.12,.02),(0,.03)],mat('#4a9a3a',.6)); [ball(g,.055,mat(c,.6),(cos(a)*.08,sin(a)*.08,.07+.03*(i%2))) for i,(a,c) in enumerate(zip([j*.9 for j in range(7)],['#ff4a7a','#ffffff','#ffd23b']*3))]; ball(g,.06,mat('#ff4a7a',.6),(0,0,.13))
def pyjama(p):
    m=stripes('#8ac8f0','#ffffff',16,.4); k=kunde(p,skin=E_,top=m,hose=stripes('#8ac8f0','#ffffff',9,.4),schuh=mat('#ff8fc0',.9),sohle='#ffffff',lh=(-.58,-.35,1.2),rh=(.17,-.47,1.22),**RUN); 
    for f in RUN['feet']: [ball(k.g0,.05,mat('#ff8fc0',.9),(f[0]+sx*.06,f[1]-.16,f[2]+.17),(.7,.7,1.5)) for sx in(-1,1)]
    haar(k,'wuschel','#e0a03a'); panik(k,'#a06a1a'); nase(k,.055); mund(k,'zaehne'); [ball(k.h,r,mat('#ffffff',.5),q) for r,q in((.04,(.05,-.32,-.17)),(.03,(-.02,-.32,-.19)),(.028,(.1,-.3,-.15)))]; sweep(k.h,[(.02,-.33,-.12),(.17,-.42,-.15),(.3,-.45,-.17)],.014,mat('#ff4a5a',.3))
    c=grp(k.g,(-.6,-.42,1.32),(0,-.25,-.1)); cyl(c,.13,.08,mat('#e8202c',.25,0,0,0,1),(0,0,0),(pi/2,0,0)); cyl(c,.105,.09,W_(),(0,0,0),(pi/2,0,0)); [sweep(c,[(0,-.05,0),q],.009,BL(),n=1) for q in((0,-.05,.08),(.05,-.05,.02))]; [ball(c,.05,brass(),(sx*.08,0,.13),(1,1,.8)) for sx in(-1,1)]
    knoepfe(k,(.6,.76,.92))
# ---------------- VIELFRASS
def fress(k,br='#5a3a20',mu='zunge'): augen(k,'normal',.2,br,-.15); nase(k,.07); mund(k,mu); backen(k); ball(k.h,.04,mat('#ff9ac8',.4),(-.17,-.292,-.12),(1.2,.4,1)); ball(k.h,.03,mat('#7a4326',.4),(.17,-.292,-.16),(1.2,.4,1))
def keule(p,loc,rot=(0,0,0)): g=grp(p,loc,rot); ball(g,.12,noisy('#b8641e','#944a12',9,.4),(0,0,.16),(1,1,1.25)); sweep(g,[(0,0,.08),(0,0,-.12)],[.05,.024],mat('#fff4e0',.5),n=1); [ball(g,.034,mat('#fff4e0',.5),(x,0,-.13)) for x in(-.025,.025)]
def latz(p):
    k=kunde(p,skin=E_,form='kurz',top=mat('#38a6d8',.6),hose=mat('#3a4a6a',.65),kurzarm=True,lh=(-.86,-.35,1.12),rh=(.86,-.35,1.12)); haar(k,'weg','#8a5a2a'); sweep(k.h,[(0,-.08,.34),(.03,-.2,.45),(.1,-.26,.38)],[.05,.05,.005],mat('#8a5a2a',.6)); fress(k)
    patch(k,.6,1.12,lambda t:.52*math.sqrt(max(1e-4,1-(1-t)**4)) if t<.5 else .52+.25*(t-.5),mat('#fffaf0',.7),.03); Tk(k,'EIS!','#ff4a8a',.2,.8,0,.05)
    f=grp(k.g,(-.87,-.42,1.15)); sweep(f,[(0,0,-.12),(0,0,.2)],.02,steel(),n=1); box(f,(.12,.02,.05),steel(),(0,0,.22),bev=.01); [box(f,(.022,.02,.14),steel(),(x,0,.3),bev=.008) for x in(-.048,0,.048)]
    s=grp(k.g,(.87,-.42,1.15)); sweep(s,[(0,0,-.12),(0,0,.24)],.02,steel(),n=1); ball(s,.085,steel(),(0,0,.31),(.85,.35,1.2))
def tourist(p):
    k=kunde(p,skin='#f0a088',form='kurz',top=mat('#ff6a2a',.6),hose=mat('#7a9a5a',.7),kurzarm=True,shorts=True,schuh=mat('#7a4a2a',.5),socke=mat('#ffffff',.8),lh=(-.84,-.4,.98),rh=(.8,-.42,1.05)); R=random.Random(2)
    for i in range(46):
        z=R.choice([.63,.74,.85,.96])+R.uniform(-.03,.03); a=R.uniform(-1.7,1.7); q=on(k,z,a,.004); c=R.choice(['#ffffff','#ffe04a','#2ad0a0'])
        if i<30: g=grp(k.g,q,(-.3 if z>.75 else 0,0,a)); [ball(g,.026,mat(c,.6),(cos(b)*.036,0,sin(b)*.036),(1,.3,1)) for b in[j*1.257 for j in range(5)]]; ball(g,.02,mat('#c8301c',.5),(0,-.006,0),(1,.5,1))
    haar(k,'kranz','#c8b8a0'); hut_stroh(k,'#2ad0a0'); fress(k,'#c8b8a0','grins'); ball(k.h,.075,mat('#f05a4a',.4),(0,-.325,-.005)); c=grp(k.g,(0,-.74,.74)); box(c,(.27,.12,.18),mat('#22222c',.3),bev=.03); cyl(c,.07,.1,steel(),(0,-.08,0),(pi/2,0,0)); cyl(c,.05,.11,BL(),(0,-.083,0),(pi/2,0,0)); [bahn(k,[.8,.95,1.08],lambda z,sx=sx:sx*(.2+(z-.8)*1.4),.014,BL(),.03) for sx in(-1,1)]
    eis(k.g,(-.86,-.48,1.16),('#ff9ac8','#fff06a','#8fe8b8','#7a4326'),1.15); d=grp(k.g,(.82,-.52,1.12)); torus(d,.1,.05,mat('#d99a4e',.6),(0,0,.02),(pi/2,0,0)); torus(d,.1,.045,mat('#ff6fb0',.25,0,0,0,1),(0,-.018,.02),(pi/2,0,0))
def torte(p):
    m=pat('punkte','#e8307a','#ffffff',8); k=kunde(p,skin=C_,form='fett',top=m,hose=mat('#b97a52',.5),arm=m,kurzarm=True,schuh=mat('#8a1a4a',.2,0,0,0,1),lh=(-.4,-.86,.88),rh=(.84,-.42,1.12)); lathe(k.g,[(.7,.42),(.78,.24),(.8,.22),(.75,.24),(.6,.45)],m,s=(1,.93,1),sm=2); torus(k.g,.71,.03,mat('#ffffff',.5),(0,0,.44),s=(1,.93,1)); kette(k,.04,mat('#fff8ee',.15,0,0,0,1),1.14,1.0,.6,13)
    haar(k,'bob','#4a1a10'); fress(k,'#3a140c','grins'); prism(k.h,[(-.16,-.09),(0,-.02),(.16,-.09),(.16,.09),(0,.02),(-.16,.09)],.07,mat('#ffffff',.5),(.16,-.18,.42),(0,.4,0),bev=.03); ball(k.h,.045,mat('#e8307a',.4),(.16,-.21,.42)); [ball(k.h,.038,G(),(sx*.33,-.02,-.13)) for sx in(-1,1)]
    c=grp(k.g,(-.3,-.98,.94)); cyl(c,.27,.02,steel(),(0,0,0)); cyl(c,.21,.12,mat('#fff0d8',.6),(0,0,.07)); cyl(c,.215,.05,mat('#7a4326',.4),(0,0,.13),bev=.02); cyl(c,.14,.11,mat('#ffb0d0',.5),(0,0,.2)); ball(c,.05,mat('#e8202c',.15,0,0,0,1),(0,0,.29)); [ball(c,.03,mat('#ffffff',.5),(cos(a)*.18,sin(a)*.18,.17)) for a in[j*.785 for j in range(8)]]
    s=grp(k.g,(.85,-.5,1.15),(0,.2,0)); sweep(s,[(0,0,-.1),(0,0,.2)],.016,steel(),n=1); box(s,(.09,.02,.04),steel(),(0,0,.21),bev=.01); [box(s,(.018,.018,.1),steel(),(x,0,.27),bev=.006) for x in(-.036,0,.036)]
def jogging(p):
    j=mat('#2aa06a',.6); w=mat('#ffffff',.6); k=kunde(p,skin=D_,form='kurz',top=j,hose=j,schuh=mat('#ffffff',.3),sohle='#e8391c',lh=(-.3,-.86,1.1),rh=(.82,-.35,.72)); bahn(k,[.6,.72,.86,1.0,1.1],0,.018,steel(),.0); [bahn(k,[.6,.74,.9,1.02],a*sx,.018,w,.0) for sx in(-1,1) for a in(1.15,1.27)]; torus(k.g,.24,.055,j,(0,-.0,1.12))
    haar(k,'locken','#1c1414'); torus(k.h,.335,.04,mat('#ffffff',.7),(0,.02,.2),(-.1,0,0)); fress(k,INK); b=grp(k.g,(-.26,-.98,1.16),(.25,.1,0),1.25)
    lathe(b,[(0,-.09),(.12,-.09),(.14,-.05),(0,-.03)],mat('#d8893a',.5)); cyl(b,.145,.05,mat('#5a2a14',.7),(0,0,-.015),bev=.02); cyl(b,.155,.018,mat('#ffcf2e',.4),(0,0,.02)); [ball(b,.04,mat('#6ac83a',.6),(cos(a)*.13,sin(a)*.13,.035),(1.2,1.2,.4)) for a in range(7)]; lathe(b,[(.0,.04),(.145,.04),(.13,.1),(.07,.15),(0,.16)],mat('#d8893a',.35),sm=3); [ball(b,.01,mat('#fff4d0',.5),(cos(a*2)*.07,sin(a*2)*.07,.142)) for a in range(6)]
    g=grp(k.g,(.86,-.42,.6)); prism(g,[(-.13,-.2),(.13,-.2),(.15,.14),(-.15,.14)],.16,stripes('#ffffff','#e8391c',10,.5,0,'Object'),bev=.01); [box(g,(.035,.035,.2),mat('#ffcf4a',.6),(-.1+i*.05,.02*(-1)**i,.18+.02*(i%3)),(.1*(-1)**i,.08*(i-2),0),bev=.005) for i in range(5)]
def koch(p):
    w=mat('#ffffff',.6); k=kunde(p,skin=A_,form='fett',top=w,hose=pat('karo','#e8e8f0','#3a3a48',20),cuff=mat('#e8391c',.5),lh=(-.86,-.4,1.15),rh=(.8,-.45,.8)); [knoepfe(k,(.62,.74,.86,.98),INK,a) for a in(-.16,.16)]; torus(k.g,.24,.07,mat('#e8391c',.5),(0,-.02,1.13)); prism(k.g,[(-.04,0),(.04,0),(.09,-.2),(-.05,-.18)],.05,mat('#e8391c',.5),(.02,-.4,1.08),(-.7,0,0),bev=.02)
    dot(k,.56,.7,.06,mat('#c8401c',.6),(1.3,.15,.8)); dot(k,.7,-.6,.05,mat('#7a4326',.6),(1,.15,1.3)); haar(k,'kranz','#3a2418'); fress(k,'#3a2418','grins'); bart(k,'#3a2418','chili')
    g=grp(k.h,(0,.02,.22),(-.08,.1,0)); cyl(g,.3,.2,w,(0,0,.08)); [ball(g,.17,w,(cos(a)*.2,sin(a)*.2,.28)) for a in[j*.9 for j in range(7)]]; ball(g,.24,w,(0,0,.34)); keule(k.g,(-.88,-.47,1.2),(0,.25,0)); pn=grp(k.g,(.8,-.52,.84),(.75,0,0)); cyl(pn,.2,.05,INKM(),(.0,-.22,0),bev=.02); sweep(pn,[(0,.0,0),(0,-.1,0)],.025,INKM(),n=1); ball(pn,.13,mat('#ffffff',.4),(0,-.22,.03),(1.1,1,.2)); ball(pn,.05,mat('#ffb81e',.3),(.02,-.24,.055),(1,1,.7))
# ---------------- OMA
def alt(k,br='#e8e4ea',lid=.4,mu='smile'): augen(k,'normal',lid,br,-.2); nase(k,.065); mund(k,mu); backen(k,'#f0958a',.05)
OM=dict(s=.86,lean=(.2,0,0),head=(-.12,0,0),hs=1.08)
def boerse(k,loc): 
    g=grp(k.g,loc); ball(g,.1,mat('#a8283a',.35,0,0,0,.6),(0,0,0),(1.2,.7,.85)); torus(g,.1,.014,brass(),(0,0,.07),s=(1.1,.55,1)); [cyl(g,.034,.012,G() if i%2 else mat('#c8763a',.3,.8),(cos(i*2.1)*.09,-.03+sin(i)*.03,.13+.055*i),(i*1.1,i*.7,0)) for i in range(5)]
def stock(k,x,y,c='#7a4524'): sweep(k.g0,[(x,y,.02),(x,y,.72),(x,y-.02,.83),(x,y-.09,.88),(x,y-.16,.83)],.026,mat(c,.35),n=4)
def oma1(p):
    c=noisy('#9a6ad0','#8a5ac0',30,.9); k=kunde(p,skin=E_,form='kleid',top=mat('#e8d8f0',.7),arm=c,hose=mat('#c8a890',.6),lh=(-.5,-.42,.78),rh=(.3,-.5,.86),schuh=mat('#5a3a4a',.5),**OM); lathe(k.g,[(.36,.5),(.32,.72),(.335,.88),(.28,1.04),(.2,1.1),(.26,.88),(.25,.72),(.3,.5)],c,sm=2,ang=80); patch(k,.52,1.1,lambda t:.22+.35*t,mat('#fff6ff',.7),.075); knoepfe(k,(.62,.76,.9),'#ffd23b',.33); kette(k,.026,mat('#fff8ee',.15,0,0,0,1),1.12,.98,.5,13)
    haar(k,'dutt','#eceaf2'); alt(k); brille(k,.095,brass()); boerse(k,(.28,-.6,.93)); stock(k,-.42,-.55)
def oma2(p):
    m=pat('punkte','#4a90c8','#fff0a0',11); k=kunde(p,skin=D_,form='mantel',top=m,arm=m,hose=mat('#6a4a3a',.6),lh=(-.36,-.62,.78),rh=(.36,-.62,.78),schuh=mat('#e8e0d0',.7),**OM); haar(k,'weg','#d8d4dc'); r=mat('#e8391c',.7); ball(k.h,.345,r,(0,.06,.07),(1.02,.93,1.0)); torus(k.h,.29,.03,mat('#ffffff',.7),(0,-.1,.03),(pi/2-.25,0,0),s=(1,1.05,1)); [ball(k.h,.06,r,(sx*.05,-.2,-.31),(1.3,.6,.8)) for sx in(-1,1)]; ball(k.h,.245,k.skin,(0,-.09,-.0),(1.05,.96,1.12)); alt(k); brille(k,.1,mat('#2a2430',.3))
    g=k.g0; a=steel()
    for sx in(-1,1): sweep(g,[(sx*.32,-.42,.74),(sx*.32,-.62,.76),(sx*.33,-.74,.6),(sx*.34,-.95,.1)],.022,a,n=4); sweep(g,[(sx*.33,-.7,.62),(sx*.34,-.42,.1)],.02,a,n=1); [torus(g,.07,.026,rub(),(sx*.36,y,.09),(0,pi/2,0)) for y in(-.96,-.42)]; sweep(g,[(sx*.32,-.4,.74),(sx*.32,-.56,.755)],.032,BL(),n=1)
    box(g,(.62,.3,.2),pat('karo','#ffcf4a','#ffffff',10),(0,-.78,.42),bev=.03); [ball(g,.07,mat(c,.4),(x,-.8,.55)) for x,c in((-.2,'#e8391c'),(-.05,'#6ac83a'),(.22,'#ff9a2a'))]; flasche(g,(.1,-.75,.6),(.1,.15,0),'#ffffff','#8ac8f0',.8); boerse(k,(.36,-.78,.92))
def katze(p,loc,c,rot=(0,0,0),s=1):
    g=grp(p,loc,rot,s); m=mat(c,.85); ball(g,.14,m,(0,.06,0),(1,1.4,.95)); ball(g,.115,m,(0,-.13,.1),(1.08,1,.95)); [prism(g,[(-.045,0),(.045,0),(sx*.012,.09)],.04,m,(sx*.065,-.12,.18),(0,sx*.2,0),bev=.01) for sx in(-1,1)]; [(ball(g,.03,mat('#b8f04a',.1,0,.2,0,1),(sx*.045,-.225,.12),(1,.5,1)),ball(g,.016,BL(),(sx*.045,-.24,.12),(.5,.5,1.2)),ball(g,.04,m,(sx*.06,-.2,-.1),(1,1.2,.8))) for sx in(-1,1)]; ball(g,.014,mat('#ff7a9a',.4),(0,-.245,.085)); [sweep(g,[(sx*.03,-.235,.075),(sx*.14,-.24,.07+d)],.003,mat('#ffffff',.5),n=1) for sx in(-1,1) for d in(0,.03)]; sweep(g,[(0,.22,.0),(.1,.36,.1),(.05,.4,.28)],[.04,.036,.03],m)
def oma3(p):
    r=mat('#ff9ac0',.95); k=kunde(p,skin=A_,form='mantel',top=r,arm=r,hose=mat('#f0c8a8',.6),lh=(-.38,-.5,.8),rh=(.34,-.5,.82),schuh=mat('#8ad0f0',.95),sohle='#ffffff',**OM); bahn(k,[.24,.45,.65,.85,1.0],lambda z:.1-.25*(z-.65),.03,mat('#ffffff',.95)); torus(k.g,.375,.035,mat('#ffffff',.9),(0,0,.66),s=(1,.95,1)); [sweep(k.g,[(0,-.38,.66),(sx*.06,-.42,.55),(sx*.09,-.42,.42)],.028,mat('#ffffff',.9)) for sx in(-1,1)]
    haar(k,'weg','#e0dce6'); [cyl(k.h,.07,.17,mat(c,.4),(x,y,z),(0,pi/2,0),bev=.02) for x,y,z,c in((0,-.17,.36,'#6ad0f0'),(-.19,-.11,.33,'#ffd23b'),(.19,-.11,.33,'#ffd23b'),(0,.02,.43,'#ff6fa0'),(-.2,.06,.37,'#6ad0f0'),(.2,.06,.37,'#6ad0f0'),(-.3,-.02,.2,'#ff6fa0'),(.3,-.02,.2,'#ff6fa0'))]; alt(k,'#d8d4dc',.5); katze(k.g,(-.2,-.56,.88),'#e88a2a',(0,0,.2)); katze(k.g0,(.46,-.35,.13),'#4a4a58',(0,0,-.4),.95); boerse(k,(.36,-.6,.9))
def oma4(p):
    l=mat('#1c1820',.25,0,0,0,.8); k=kunde(p,skin=E_,form='m',top=mat('#ffffff',.6),arm=mat('#ffffff',.6),kurzarm=True,hose=mat('#3a5a9a',.7),schuh=l,lh=(-.54,-.36,1.14),rh=(.42,-.46,.82),s=.86,hs=1.08,lean=(.08,0,0),head=(-.05,0,.08)); lathe(k.g,[(.39,.43),(.4,.62),(.375,.86),(.32,1.02),(.23,1.12),(.2,1.1),(.3,.86),(.35,.6),(.35,.43)],l,sm=2,ang=80); patch(k,.46,1.08,lambda t:.42+.4*t,mat('#ffffff',.6),.075); Tk(k,'ROCK','#e8122e',.13,.82,0,.1); 
    haar(k,'locken','#a86ae8'); alt(k,'#a86ae8',.4,'grins'); sonnig(k,'#1a1220','#1a1220',.115); torus(k.h,.03,.008,G(),(.31,-.02,-.1)); [stern(k.g,.035,steel(),on(k,z,a,.035),(0,0,a),.02) for z,a in((.95,.75),(.95,-.75),(.6,.85),(.6,-.85))]
    s=grp(k.g,(.42,-.62,.92),(0,0,.35)); m=mat('#ff9ac0',.25,0,0,0,1); ball(s,.15,m,(0,0,0),(.95,1.2,.95)); cyl(s,.055,.06,mat('#ff7ab0',.3),(0,-.18,0),(pi/2,0,0)); [(ball(s,.013,BL(),(sx*.022,-.212,0)),ball(s,.02,BL(),(sx*.06,-.15,.07)),prism(s,[(-.04,0),(.04,0),(0,.07)],.03,m,(sx*.08,-.07,.12),bev=.01),[cyl(s,.032,.06,m,(sx*.07,y,-.14)) for y in(-.08,.08)]) for sx in(-1,1)]; cyl(s,.045,.012,G(),(0,0,.17),(pi/2,0,.4)); [box(k.g,(.05,.05,.08),k.skin,(-.56+.07*i,-.4,1.24),bev=.022) for i in(0,1)]
def oma5(p):
    k=kunde(p,skin=C_,form='kleid',top=stripes('#6ac8a0','#ffffff',14,.3),arm=mat('#6ac8a0',.7),hose=mat('#a87a5a',.6),lh=(-.52,-.4,.72),rh=(.34,-.5,.86),schuh=mat('#ffcf2e',.2,0,0,0,1),**OM); [cyl(k.g0,.125,.2,mat('#ffcf2e',.2,0,0,0,1),(sx*.2,.0,.17),r2=.135) for sx in(-1,1)]; ap=mat('#8a5a34',.8); patch(k,.27,.98,lambda t:.75 if t<.55 else .75-.5*(t-.55)/.45,ap,.02); box(k.g,(.24,.05,.16),mat('#b8804a',.8),on(k,.5,0,.03),(.35,0,0),bev=.02); [box(k.g,(.025,.03,.16),mat(c,.4),(x,-.42,.62),(0,x*2,0),bev=.008) for x,c in((-.05,'#e8391c'),(.05,'#4a505c'))]
    haar(k,'lang','#e4e0e8') if 0 else haar(k,'zopf','#e4e0e8'); hut_stroh(k,'#ff6fa0',R=.54); [ball(k.h,.05,mat(c,.6),(.12+i*.09,-.27+.05*i,.3)) for i,c in enumerate(('#ff4a7a','#ffffff'))]; alt(k,'#e4e0e8',.35); brille(k,.09,mat('#c8301c',.3)); boerse(k,(.34,-.6,.93))
    g=grp(k.g,(-.55,-.48,.56),(0,-.1,.2)); b=mat('#38a6d8',.3,.3); cyl(g,.13,.24,b,(0,0,0),bev=.02); torus(g,.1,.018,b,(0,0,.14),(pi/2,0,0),a0=0,a1=pi); sweep(g,[(-.1,0,-.06),(-.25,0,.06),(-.33,0,.2)],[.035,.028,.024],b); lathe(g,[(.03,0),(.07,.04),(0,.05)],b,(-.33,0,.2),(0,-.6,0))
# ---------------- INFLUENCER
def selfie(k,a,loc,rot=(0,0,0),c='#ff6fa0'): sweep(k.g,[a,loc],.014,steel(),n=1); return phone(k.g,V(loc)+V((0,0,.08)),rot,c,1.15)
def beauty(p):
    k=kunde(p,skin=B_,form='m',top=mat(B_,.5,sss=.12),arm=mat('#ffb0d8',.35,0,0,0,.5),hose=mat('#b8a0ff',.5),schuh=mat('#ffffff',.3),sohle='#ff6fa0',lh=(-.62,-.38,1.42),rh=(.42,-.42,1.12),head=(0,.18,-.25),lean=(0,-.05,0),feet=((-.14,0,0,0),(.2,-.1,0,0))); lathe(k.g,[(.4,.62),(.4,.8),(.33,1.0),(.23,1.12),(.2,1.1),(.3,.86),(.34,.62)],mat('#ffb0d8',.35,0,0,0,.5),sm=2,ang=80); Tk(k,'WOW','#ff2f7a',.16,.8,0,.075)
    haar(k,'lang','#ff8fd0'); augen(k,'gross',.22,'#c84a90',-.15,iris='#3aa0e0',lidc=mat('#c88aff',.3,.3)); nase(k,.045); mund(k,'kuss','#ff2f6a',.01); backen(k,'#ff7a9a'); selfie(k,(-.62,-.42,1.4),(-.78,-.62,1.82),(-.15,-.1,-.5)); [box(k.g,(.045,.045,.13),k.skin,(.4+.075*i,-.47,1.24),(0,.35*(i*2-1),0),bev=.02) for i in(0,1)]; tasche(k.g,(.5,-.12,.5),'#ff4a8a',.8)
def fitness(p):
    k=kunde(p,skin=C_,form='fit',w=1.2,top=mat('#22222c',.45),hose=mat('#3ad0c0',.5),arm=k_sk(C_),kurzarm=True,shorts=True,schuh=mat('#3ad0c0',.3),sohle='#ffffff',socke=mat('#ffffff',.7),lh=(-.62,-.3,1.5),rh=(.64,-.42,1.14),head=(0,-.1,.18)); [(ball(k.g,.17,k.skin,a),ball(k.g,.155,k.skin,a.lerp(b,.5)+V((sx*.1,.06,-.05)))) for (a,b),sx in zip(k.arm_,(-1,1))]
    ball(k.g,.23,mat('#22222c',.45),(-.15,-.27,.9),(1,.62,.7)); ball(k.g,.23,mat('#22222c',.45),(.15,-.27,.9),(1,.62,.7)); T(k.g,'FIT','#3ad0c0',.16,(0,-.475,.84)); haar(k,'kurz','#1c1414'); torus(k.h,.32,.036,mat('#3ad0c0',.6),(0,.02,.2),(-.1,0,0)); augen(k,'normal',.25,INK,.1); nase(k); mund(k,'grins'); selfie(k,(-.62,-.36,1.52),(-.7,-.6,1.86),(-.15,0,-.4),'#22222c')
    g=grp(k.g,(.66,-.5,1.2),(0,.15,0)); cyl(g,.07,.24,mat('#e8f4ff',.1,0,0,.4,1),(0,0,0),r2=.08); cyl(g,.082,.06,mat('#3ad0c0',.3),(0,0,.14)); cyl(g,.072,.13,mat('#ffb0c8',.5),(0,0,-.04),r2=.077)
def k_sk(c): return mat(c,.5,sss=.12)
def streamer(p):
    j=mat('#3a2a6a',.6); k=kunde(p,skin=E_,form='weit',top=j,hose=mat('#22222c',.6),schuh=mat('#2ee8ff',.2,0,.4),sohle='#ffffff',lh=(-.6,-.42,1.3),rh=(.56,-.35,1.32)); torus(k.g,.25,.085,j,(0,.05,1.1),(.2,0,0)); [sweep(k.g,[(sx*.09,-.27,1.08),(sx*.1,-.4,.95),(sx*.1,-.44,.82)],.014,mat('#2ee8ff',.3,0,1)) for sx in(-1,1)]; box(k.g,(.42,.1,.16),mat('#32245c',.6),(0,-.4,.55),bev=.05)
    prism(k.g,[(-.07,-.09),(-.07,.09),(.1,0)],.03,mat('#2ee8ff',.3,0,1.2),(0,-.445,.76),bev=.012); haar(k,'wuschel','#2ee8c8'); kopfhoerer(k,'#ff3fa0',True); sweep(k.h,[(-.36,-.05,-.05),(-.33,-.25,-.16),(-.18,-.35,-.18)],.012,BL()); ball(k.h,.026,BL(),(-.17,-.355,-.18)); augen(k,'gross',.12,'#1a8a78',-.3,iris='#a04aff'); nase(k,.05); mund(k,'auf'); selfie(k,(-.6,-.48,1.3),(-.66,-.62,1.66),(-.15,0,-.45),'#22222c'); [ball(k.g,.075,mat('#ffffff',.2),(.56,-.5,1.38),(1.5,.5,.8))]; [(ball(k.g,.055,mat('#ffffff',.2),(.56+sx*.1,-.5,1.33),(.8,.8,1.3)),ball(k.g,.02,mat(c,.3,0,.6),(.56+sx*.06,-.545,1.4))) for sx,c in((-1,'#ff3fa0'),(1,'#2ee8ff'))]
def foodie(p):
    k=kunde(p,skin=D_,form='m',top=stripes('#ffffff','#2a4a8a',9,.45,1),arm=stripes('#ffffff','#2a4a8a',7,.45,1),hose=mat('#d8a04a',.65),schuh=mat('#a8481c',.4),lh=(-.55,-.4,1.18),rh=(.48,-.45,1.12),head=(0,-.12,0)); haar(k,'locken','#2a1610'); g=grp(k.h,(.05,.02,.27),(-.15,.3,0)); lathe(g,[(.24,-.02),(.4,.05),(.42,.12),(.3,.2),(0,.22)],mat('#e8391c',.8),sm=3); sweep(g,[(0,0,.2),(.02,0,.29)],.02,mat('#e8391c',.8),n=1); augen(k,'normal',0,INK,-.25,iris='#6a3a1a'); brille(k,.11,G()); nase(k); mund(k,'lippen','#e8391c'); 
    selfie(k,(-.55,-.46,1.2),(-.58,-.62,1.5),(-.35,0,-.4),'#e8391c'); eis(k.g,(.48,-.54,1.27),('#ff9ac8','#8fe8b8','#fff06a'),1.25); c=grp(k.g,on(k,.72,0,.07)); box(c,(.24,.1,.16),mat('#c8a07a',.4),bev=.03); cyl(c,.06,.1,steel(),(0,-.07,0),(pi/2,0,0)); cyl(c,.045,.11,BL(),(0,-.073,0),(pi/2,0,0)); [bahn(k,[.78,.92,1.08],lambda z,sx=sx:sx*(.3+(z-.78)*1.1),.013,mat('#7a4a2a',.5),.02) for sx in(-1,1)]
def ringlicht(p):
    k=kunde(p,skin=A_,form='weit',top=mat('#ff8a1c',.5),arm=mat('#ffffff',.5),hose=mat('#4aa0ff',.6),schuh=mat('#d8ff2a',.3),sohle='#ffffff',lh=(-.5,-.42,.95),rh=(.66,-.15,1.55),lean=(0,.1,0),head=(0,-.15,.12),feet=((-.32,-.05,0,0),(.24,-.2,.12,-.4))); patch(k,.6,.92,oval(.36),mat('#ffffff',.4),.02); Tk(k,'LIKE','#ff5a1c',.14,.76,0,.045); 
    haar(k,'hut','#f0d060'); kappe(k,'#d8ff2a','#ff8a1c'); augen(k,'normal',0,'#b08a2a',-.2,iris='#2a9a6a'); nase(k,.05); mund(k,'grins'); 
    r=grp(k.g,(-.52,-.62,1.12),(-.05,0,-.45)); torus(r,.21,.032,mat('#fff6e0',.3,0,2.6),(0,0,.12),(pi/2,0,0)); phone(r,(0,0,.12),(0,0,0),'#ff8a1c',.95); sweep(r,[(0,0,-.08),(0,0,-.26)],.016,BL(),n=1); 
    for i,(x,z) in enumerate(((-.38,.35),(.3,.42),(-.32,-.02))): h=grp(k.h,(x,-.2,z+.1),(0,.25*(-1)**i,0),.55+.12*i); m=mat('#ff2f5a',.25,0,.4,0,1); prism(h,[(0,-.12),(.13,.02),(.12,.09),(.06,.12),(0,.07),(-.06,.12),(-.12,.09),(-.13,.02)],.07,m,bev=.02)
# ---------------- BETRUNKENER
SUFF=dict(lean=(-.03,.17,0),head=(.05,.2,0),feet=((-.16,-.1,0,0),(.38,-.02,0,0)))
def blau(k,br='#5a3a20',mu='schief',R=.085,ic=None): augen(k,'normal',.62,br,-.28); nase(k,R,'#ee3a2c'); mund(k,mu); backen(k,'#ff5a4a',.07); hicks(k)
def feierabend(p):
    k=kunde(p,skin=A_,top=mat('#e8f0ff',.6),hose=mat('#5a5a6a',.65),lh=(-.55,-.35,.6),rh=(.52,-.45,1.1),**SUFF); haar(k,'wuschel','#7a4a20'); blau(k,'#7a4a20'); bart(k,'#5a3a20','stoppel'); t=mat('#d8302a',.5); torus(k.h,.322,.04,t,(0,.02,.2),(-.12,0,0)); sweep(k.h,[(.28,.02,.2),(.4,-.02,.1),(.42,-.03,-.15),(.44,-.04,-.38)],[.03,.05,.065,.02],t,flat=.35,seg=12); [sweep(k.g,[(sx*.05,-.34,.44),(sx*.15,-.4,.36),(sx*.24,-.36,.3)],[.05,.09,.02],mat('#e8f0ff',.6),flat=.4) for sx in(1,)]; knoepfe(k,(.6,.74,.88)); krug(k.g,(.55,-.55,1.14),(0,.4,0)); tasche(k.g,(-.56,-.38,.5),'#6a3a1e',1.1)
def fan(p):
    k=kunde(p,skin=E_,form='weit',top=stripes('#ffffff','#2468dc',10,.5),arm=mat('#2468dc',.6),kurzarm=True,hose=mat('#3a4a6a',.7),schuh=mat('#ffffff',.4),lh=(-.68,-.25,1.35),rh=(.6,-.4,.85),**SUFF); haar(k,'weg','#c87a3a'); blau(k,'#c87a3a','zunge'); s=stripes('#2468dc','#ffcf2e',7,.45,1); torus(k.g,.24,.085,s,(0,-.02,1.12)); sweep(k.g,[(.12,-.26,1.1),(.2,-.42,.85),(.22,-.48,.55)],[.07,.085,.085],s,flat=.4,seg=14)
    for sx in(-1,1): sweep(k.h,[(sx*.2,-.2,-.03),(sx*.24,-.205,-.07)],.024,mat('#2468dc',.6),n=1)
    h=kappe(k,'#ffcf2e','#2468dc'); [(cyl(h,.075,.2,mat('#e8202c',.25,.4),(sx*.39,0,.1)),cyl(h,.07,.21,steel(),(sx*.39,0,.1)),sweep(h,[(sx*.39,0,.2),(sx*.42,-.2,.15),(sx*.3,-.38,-.1),(sx*.06,-.36,-.26)],.011,mat('#ffffff',.2))) for sx in(-1,1)]; flasche(k.g,(.62,-.5,.93),(.1,.35,0)); fl=grp(k.g,(-.7,-.3,1.38),(0,-.15,0)); sweep(fl,[(0,0,-.1),(0,0,.45)],.014,wood(),n=1); prism(fl,[(0,.2),(-.34,.24),(-.32,.46),(0,.44)],.015,mat('#2468dc',.6),bev=.004)
def party(p):
    m=pat('punkte','#ff5cb4','#ffe04a',9); k=kunde(p,skin=C_,form='m',top=mat('#ffffff',.6),arm=m,hose=mat('#2a2a3a',.6),lh=(-.58,-.35,1.12),rh=(.6,-.35,.72),**SUFF); lathe(k.g,[(.385,.45),(.395,.62),(.37,.86),(.31,1.02),(.22,1.12),(.2,1.1),(.3,.86),(.35,.6),(.35,.45)],m,sm=2,ang=80); patch(k,.47,1.08,lambda t:.25+.5*t,mat('#ffffff',.6),.075)
    for i in range(20): a=i*.314; ball(k.g,.055,mat(('#ff4a5a','#ffcf2e','#4ad88a','#4ab0ff')[i%4],.6),(sin(a)*.3,-cos(a)*(.33)-.04,1.02-.12*max(0,cos(a))))
    haar(k,'kurz','#2a1610'); blau(k,INK,'smile'); g=grp(k.h,(.1,.0,.32),(-.05,.38,0)); lathe(g,[(.18,0),(0,.45)],stripes('#ffcf2e','#2468dc',7,.4,1)); [ball(g,.04,mat('#ff4a5a',.7),(cos(i)*.05,sin(i)*.05,.45)) for i in range(6)]; sweep(k.h,[(.02,-.32,-.13),(.0,-.5,-.15),(-.03,-.68,-.13)],[.018,.022,.03],stripes('#ff4a8a','#ffffff',8,.5,1)); lathe(k.h,[(.02,0),(.07,.1),(.065,.1),(0,.02)],mat('#ffcf2e',.3),(-.03,-.66,-.13),(pi/2+.1,0,0)); c=grp(k.g,(-.6,-.45,1.22),(0,-.35,0)); lathe(c,[(0,-.12),(.06,-.12),(.012,-.1),(.012,-.02),(.1,.1),(.09,.1),(0,.0)],mat('#e8fbff',.04,0,0,.6,1)); lathe(c,[(0,0),(.08,.075),(0,.076)],mat('#ff8a2a',.1,0,.2)); prism(c,[(-.12,0),(.12,0),(0,.07)],.2,mat('#4ad88a',.6),(.05,0,.16),(0,.4,0),bev=.004); flasche(k.g,(.63,-.42,.72),(.2,.5,0),'#1a5a2a','#ffcf2e',1.15)
def pirat(p):
    k=kunde(p,skin=B_,form='m',top=stripes('#ffffff','#c8202c',6,.5,1),arm=stripes('#ffffff','#c8202c',6,.5,1),hose=mat('#4a3424',.7),lh=(-.62,-.3,.75),rh=(.58,-.42,1.25),**SUFF); lathe(k.g,[(.385,.45),(.395,.62),(.37,.86),(.31,1.02),(.22,1.12),(.2,1.1),(.3,.86),(.35,.6),(.35,.45)],mat('#2a2030',.5),sm=2,ang=80); patch(k,.47,1.08,lambda t:.25+.5*t,stripes('#ffffff','#c8202c',7,.5,1),.075); torus(k.g,.375,.045,mat('#7a4a1e',.5),(0,0,.5),s=(1,.95,1)); box(k.g,(.15,.05,.12),brass(),(0,-.385,.5),bev=.02); haar(k,'weg','#3a2014'); blau(k,'#3a2014'); bart(k,'#3a2014','voll'); nase(k,.085,'#ee3a2c'); [ball(k.h,.034,mat('#ff5a4a',.5),(0,-.335,-.125),(1.6,.5,.6))]
    cyl(k.h,.1,.03,BL(),(-.115,-.31,.08),(pi/2+.1,0,-.15)); torus(k.h,.318,.012,BL(),(0,.0,.13),(-.1,.25,0)); g=grp(k.h,(0,.02,.22),(-.1,.12,0)); m=mat('#1c1820',.5); lathe(g,[(.32,0),(.3,.12),(.18,.22),(0,.24)],m,sm=2); prism(g,[(-.5,.02),(-.36,.0),(0,-.03),(.36,0),(.5,.02),(.36,.24),(.14,.34),(0,.36),(-.14,.34),(-.36,.24)],.06,m,(0,-.3,.02),(.12,0,0),bev=.02); s=mat('#ffffff',.5); ball(g,.075,s,(0,-.335,.19),(1,.4,.95)); box(g,(.07,.04,.05),s,(0,-.34,.12),bev=.01); [ball(g,.02,BL(),(sx*.028,-.366,.19)) for sx in(-1,1)]; torus(k.h,.045,.011,G(),(.32,-.02,-.12)); flasche(k.g,(.6,-.52,1.32),(.1,.5,0),'#8a4a14','#fff1c8',1.15); T(k.g,'XXX',INK,.05,(.575,-.59,1.29),(pi/2,.5,0))
def braeutigam(p):
    k=kunde(p,skin=D_,form='m',top=mat('#ffffff',.6),arm=mat('#ffffff',.6),kurzarm=True,hose=mat('#e8a0c8',.6),schuh=mat('#ffffff',.4),lh=(-.6,-.35,.72),rh=(.6,-.38,1.2),**SUFF); [lathe(k.g,[(.34+.0,.5),(.44+.03*(i%2),.42),(.56,.4+.03*i),(.44,.45),(.34,.52)],mat(c,.6),sm=2) for i,c in enumerate(('#ff8fd0','#ffb0e0'))]; sa=mat('#ffcf2e',.4); pts=[on(k,1.06-.52*t,-.75+1.5*t,.03) for t in(0,.2,.4,.6,.8,1)]; sweep(k.g,pts,.095,sa,flat=.2,seg=16); Tk(k,'LETZTE',INK,.1,.81,-.02,.09,.72); 
    haar(k,'kurz','#1c1210'); blau(k,INK,'zunge'); g=grp(k.h,(.05,.0,.27),(-.06,.2,0),1.05); o=mat('#ff6a1c',.4); box(g,(.56,.56,.045),o,(0,0,0),bev=.03); lathe(g,[(.2,.02),(.05,.62),(0,.62)],o); [cyl(g,.2-.255*z+.006,.1,mat('#ffffff',.35),(0,0,z),r2=.2-.255*(z+.1)+.006,bev=.002) for z in(.18,.36)]; flasche(k.g,(-.63,-.45,.76),(.1,-.4,0),'#1a5a2a','#ffcf2e',1.1); krug(k.g,(.63,-.48,1.24),(0,.35,0)); 
# ---------------- TEAM-SPION
def tarn(k,blick=.02,br='#3a2418'): augen(k,'normal',.38,br,.12,blick)
def funk(p,loc,rot=(0,0,0),c='#e8391c'): g=grp(p,loc,rot); box(g,(.1,.06,.2),mat('#2a2a34',.4),bev=.02); sweep(g,[(.03,0,.1),(.03,0,.28)],.009,BL(),n=1); [box(g,(.06,.01,.008),steel(),(0,-.031,.05-i*.018),bev=0) for i in range(3)]; ball(g,.014,mat(c,.3,0,3),(-.02,-.03,.085))
def sp_chili(p):
    b=mat('#cbb088',.7); f=FAM['chili']; k=kunde(p,skin=f['skin'],form='mantel',top=b,hose=stripes(f['main'],f['line'],8,.12),lh=(-.3,-.52,.92),rh=(.3,-.52,.92)); torus(k.g,.37,.035,mat('#a88a60',.6),(0,0,.66),s=(1,.95,1)); box(k.g,(.09,.04,.09),brass(),(0,-.36,.66),bev=.02); [prism(k.g,[(0,0),(sx*.17,.04),(sx*.13,.2),(0,.13)],.04,b,(sx*.02,-.31,.97),(-.35,0,0),bev=.012) for sx in(-1,1)]; [knoepfe(k,(.4,.52,.8),'#6a4a2a',a) for a in(.16,-.16)]
    haar(k,'weg','#3a1410'); tarn(k,0,'#3a1410'); nase(k,.08); bart(k,'#3a1410','chili'); fedora(k.h,mat('#9a8058',.7),mat(f['main'],.5),mat('#ff8a00',.5)); n=grp(k.g,(0,-.62,.86),(-.12,0,0)); [prism(n,[(0,-.2),(.27,-.2),(.27,.2),(0,.2)],.012,mat('#f4efe0',.8),(0,0,0),(0,0,-.22 if sx>0 else pi+.22),bev=0) for sx in(-1,1)]; T(n,'ZEITUNG',INK,.085,(0,-.075,.13)); [box(n,(.17,.01,.014),mat('#a8a294',.8),(sx*.14,-.05,z),(0,0,sx*-.22),bev=0) for sx in(-1,1) for z in(.05,.01,-.03,-.07,-.11)]
def sp_ink(p):
    k=kunde(p,skin='#e6c6c6',form='weit',top=mat('#6a7a8a',.7),hose=mat('#4a4a58',.7),lh=(-.55,-.25,.6),rh=(.42,-.46,1.06)); haar(k,'weg','#241244'); s=stripes('#4a8a7a','#e8e0d0',9,.4,1); torus(k.g,.25,.1,s,(0,-.03,1.12)); torus(k.h,.27,.085,s,(0,-.03,-.2)); tarn(k,.02,'#241244'); nase(k); tm=mat('#8d55e0',.35,0,0,0,.5)
    for x,l,c in((-.13,.2,-.1),(.09,.26,.08)): sweep(k.h,[(x,-.3,-.22),(x*1.2,-.4,-.27),(x*1.3,-.4,-.3-l*.6),(x*1.3+c*.6,-.43,-.3-l),(x*1.3+c,-.46,-.27-l)],[.045,.045,.036,.026,.008],tm)
    kappe(k,'#5a6472','#3a424e'); bahn(k,[.4,.6,.8,1.0],0,.012,steel(),.005); funk(k.g,(.42,-.55,1.14),(0,.15,0),'#c04de0')
def sp_kaese(p):
    f=FAM['cheese']; k=kunde(p,skin=f['skin'],w=1.12,top=mat('#7a9ab0',.8),hose=mat('#8a6a44',.7),lh=(-.55,-.3,.62),rh=(.5,-.42,.95)); prism(k.g,[(-.14,0),(.14,0),(0,-.24)],.05,mat('#fffbe8',.6),(0,-.31,1.08),(-.4,0,0),bev=.01); tie=mat('#f2c21a',.5); sweep(k.g,[(0,-.31,1.05),(0,-.4,.9),(0,-.45,.7)],[.03,.05,.07],tie,flat=.35); [ball(k.g,r,mat('#a06c0c',.7),(x,-.44-.02*(z<.8),z),(1,.4,1)) for x,z,r in((.0,.88,.018),(-.025,.79,.022),(.03,.73,.02))]
    haar(k,'kurz','#c98a2a'); tarn(k,-.02,'#c98a2a'); nase(k,.08); bart(k,'#c98a2a','schnauzer'); torus(k.h,.105,.014,brass(),(.105,-.305,.085),(pi/2,0,0)); sweep(k.h,[(.2,-.29,.05),(.27,-.25,-.15),(.22,-.26,-.35)],.007,brass()); c=grp(k.g,(.52,-.52,1.02),(0,.2,-.3)); prism(c,[(-.13,-.06),(.16,-.06),(-.13,.12)],.12,mat('#ffd93b',.4),bev=.015); [ball(c,.026,mat('#bd8410',.6),(x,-.058,z)) for x,z in((-.07,.03),(.02,-.02))]; box(k.g,(.2,.06,.02),mat('#5a7a90',.8),(.2,-.36,.7),(0,0,.5),bev=.008)
def sp_atom(p):
    f=FAM['atom']; y=mat('#e8c83a',.25,0,0,0,.8); k=kunde(p,skin=f['skin'],form='mantel',top=y,hose=mat('#4a5a4a',.7),schuh=mat('#2f9e3f',.2,0,0,0,1),lh=(-.34,-.48,1.1),rh=(.56,-.2,.6)); knoepfe(k,(.4,.56,.72,.88),'#7a5a1a'); torus(k.g,.24,.07,y,(0,0,1.12)); haar(k,'weg',f['hair']); h=k.h
    g=grp(h,(0,.02,.16),(-.12,0,0)); lathe(g,[(.33,.02),(.31,.14),(.2,.25),(0,.28)],y,sm=3); lathe(g,[(.31,.04),(.46,-.04),(.44,-.06),(.3,.01)],y,sm=2); [sweep(h,[(sx*.24,-.08,.12),(sx*.38,-.06,.14+d),(sx*.5,-.04,.22+d*1.6)],[.07,.05,.004],mat('#d6ff9a',.5,0,.3)) for sx in(-1,1) for d in(-.06,.05)]; augen(k,'normal',.2,'#d6ffb0',.1); brille(k,.11,INKM(),mat('#9dff4a',.05,0,.9),True,.02); nase(k,.075); mund(k,'traurig'); cam=grp(k.g,(-.36,-.58,1.16)); box(cam,(.2,.09,.13),mat('#3a3a44',.4),bev=.02); cyl(cam,.05,.09,steel(),(0,-.07,0),(pi/2,0,0)); cyl(cam,.038,.1,mat('#8dff2a',.1,0,1),(0,-.072,0),(pi/2,0,0))
def sp_uni(p):
    f=FAM['uni']; k=kunde(p,yaw=-.35,skin=f['skin'],form='weit',top=mat('#8a94a4',.8),hose=mat('#5a6a94',.7),schuh=mat('#ff5cb4',.2,0,0,0,1),lh=(-.58,-.25,.62),rh=(.35,-.46,1.2)); box(k.g,(.44,.1,.17),mat('#7c8696',.8),(0,-.4,.55),bev=.05); torus(k.g,.24,.08,mat('#8a94a4',.8),(0,.03,1.1))
    for i,c in enumerate(('#ff5a7a','#ffd23a','#6ae0ff','#b88aff')): x=(i-1.5)*.07; sweep(k.g,[(.12+x*.5,.3,.45),(.42+x,.52,.52),(.62+x*1.3,.5,.3),(.72+x*1.6,.42,.08)],[.05,.075,.07,.012],mat(c,.4),seg=12)
    haar(k,'hut','#b46cff'); g=grp(k.h,(0,.02,.13),(-.1,0,0)); m=stripes('#c8505a','#b8404a',30,.4); lathe(g,[(.335,0),(.33,.14),(.24,.27),(.0,.33)],m,sm=3); torus(g,.325,.045,mat('#c8505a',.9),(0,0,.02)); sweep(g,[(0,-.14,.24),(0,-.2,.4),(0,-.26,.58)],[.075,.05,.004],stripes('#fff0c0','#ffc83a',10,.4)); torus(g,.075,.02,mat('#a83a44',.9),(0,-.15,.27),(.4,0,0)); tarn(k,-.02,'#8a4ac8'); nase(k,.055); mund(k,'schief'); fe=grp(k.g,(.3,-.58,1.3),(0,0,0)); [cyl(fe,.055,.14,INKM(),(sx*.06,0,0),(pi/2,0,0),r2=.045) for sx in(-1,1)]; box(fe,(.05,.05,.04),INKM())
# ---------------- TEAM-SPION, nur ein kleiner Hinweis
def jacke(k,c,hemd,rough=.7):
    lathe(k.g,[(.39,.43),(.4,.62),(.375,.86),(.32,1.02),(.23,1.12),(.2,1.1),(.3,.86),(.35,.6),(.35,.43)],mat(c,rough),sm=2,ang=80); patch(k,.46,1.08,lambda t:.42+.35*t,hemd,.075)
def plak(k,z,a,r,c,out=.06): e=neig(k,z); g=grp(k.g,on(k,z,a,out)); g.rotation_euler=(M.Rotation(a,3,'Z')@M.Rotation(-e,3,'X')).to_euler(); cyl(g,r,.025,mat(c,.25,0,0,0,1),(0,0,0),(pi/2,0,0),bev=.008); return g
def nett(k,br,mu='smile',bl=.02): augen(k,'normal',.22,br,-.05,bl); nase(k,.06); mund(k,mu)
def le_abz(p):
    k=kunde(p,skin=A_,top=mat('#5a86b0',.75),hose=mat('#4a4f60',.7),lh=(-.56,-.2,.58),rh=(.56,-.2,.58)); haar(k,'kurz','#6a4326'); nett(k,'#6a4326'); bahn(k,[.45,.62,.8,1.0],0,.012,steel(),.006)
    g=plak(k,.86,.52,.085,'#fff1d6',.02); sweep(g,[(-.045,-.025,.035),(-.01,-.03,.03),(.03,-.03,-.005),(.045,-.025,-.05)],[.016,.022,.018,.002],mat('#e0200f',.2,0,0,0,1)); sweep(g,[(-.045,-.025,.035),(-.055,-.03,.062)],.008,mat('#3f8a2a',.5),n=1)
def le_shirt(p):
    k=kunde(p,skin=D_,top=mat('#8a7a68',.75),hose=mat('#4a5a7a',.7),schuh=mat('#ffffff',.4),lh=(-.56,-.2,.58),rh=(.54,-.28,.66)); jacke(k,'#8a7a68',mat('#5a3a9a',.65)); haar(k,'locken','#241612'); nett(k,INK,'schief',-.02); g=plak(k,.8,0,.115,'#e8dcff',.09); v=mat('#6a35c0',.35); ball(g,.05,v,(0,-.02,.03),(1,.4,1.1)); [sweep(g,[(x*.5,-.02,.0),(x,-.026,-.04),(x*1.5,-.024,-.075)],[.014,.013,.004],v,n=3) for x in(-.045,-.016,.016,.045)]; [ball(g,.011,W_(),(sx*.018,-.042,.035)) for sx in(-1,1)]
def le_krawatte(p):
    k=kunde(p,skin=E_,form='m',w=1.06,top=mat('#e8eef6',.7),hose=mat('#6a5a48',.7),lh=(-.58,-.2,.58),rh=(.58,-.2,.58)); haar(k,'weg','#c8924a'); nett(k,'#a87434'); brille(k,.095,mat('#3a3040',.3)); knoepfe(k,(.5,),'#a8b0bc'); m=mat('#ffd21e',.5); patch(k,.6,1.03,lambda t:.03+.16*min(1,t/.2) if t<.2 else .19-.1*(t-.2)/.8,m,.02); ball(k.g,.045,m,on(k,1.06,0,.0),(1.1,.8,.9)); [plak(k,z,a,r,'#b8780e',.026) for z,a,r in((.96,.03,.014),(.86,-.05,.02),(.77,.07,.022),(.69,-.06,.018))]; [prism(k.g,[(0,0),(sx*.13,-.07),(sx*.15,.04)],.03,mat('#f6f9ff',.6),(sx*.02,-.27,1.08),(-.5,0,0),bev=.008) for sx in(-1,1)]
def le_uhr(p):
    k=kunde(p,skin=B_,form='m',top=stripes('#f4efe2','#8a9aa8',8,.35,1),hose=mat('#5a4a40',.7),kurzarm=True,lh=(-.56,-.2,.58),rh=(.6,-.3,1.22)); haar(k,'zopf','#7a3a1c'); nett(k,'#7a3a1c','smile',.03); W,d=k.hg; e=d.to_track_quat('Z','Y').to_euler(); cyl(k.g,.092,.045,INKM(),W,e); n=V((0,-1,0)); n=(n-d*n.dot(d)).normalized(); q=n.to_track_quat('Z','Y').to_euler(); cyl(k.g,.07,.04,INKM(),W+n*.095,q); cyl(k.g,.055,.05,mat('#7dff2a',.2,0,2.2),W+n*.097,q)
def le_kette(p):
    k=kunde(p,skin=C_,form='kleid',top=mat('#6a9a8a',.75),hose=mat('#3a4450',.7),lh=(-.56,-.2,.58),rh=(.56,-.24,.62)); haar(k,'lang','#3a1c14'); nett(k,'#3a1c14'); torus(k.g,.285,.025,mat('#4a7a6a',.6),(0,0,.71),s=(1,.93,1)); t=grp(k.g,(.58,-.3,.42)); prism(t,[(-.18,-.2),(.18,-.2),(.15,.06),(-.15,.06)],.13,mat('#b88a5a',.5),bev=.035); torus(t,.1,.014,mat('#8a5a34',.5),(0,0,.06),(pi/2,0,0),a0=0,a1=pi)
    a=grp(t,(-.06,-.085,-.0)); ball(a,.05,mat('#fff6ff',.4),(0,0,0),(1,.8,1)); sweep(a,[(0,-.01,.04),(0,-.03,.12)],[.018,.002],mat('#ffc83a',.3)); [sweep(a,[(x*.4,.0,-.03),(x,-.01,-.09),(x*1.4,-.01,-.15)],[.013,.014,.004],mat(c,.4)) for x,c in((-.035,'#ff5a7a'),(-.012,'#ffd23a'),(.012,'#6ae0ff'),(.035,'#b88aff'))]
# ---------------- NORMALE KUNDEN
H=dict(lh=(-.56,-.2,.58),rh=(.56,-.2,.58)); WS=lambda:mat('#ffffff',.4)
def n_pulli(p):
    k=kunde(p,skin=A_,top=mat('#4a9a6a',.8),hose=mat('#4a5a80',.7),schuh=WS(),**H); haar(k,'kurz','#6a4326'); nett(k,'#6a4326'); torus(k.g,.215,.04,mat('#3c8458',.8),(0,0,1.1)); torus(k.g,.36,.025,mat('#3c8458',.8),(0,0,.46),s=(1,.93,1))
def n_kleid(p):
    m=pat('punkte','#f0c03a','#ffffff',11); k=kunde(p,skin=D_,form='kleid',top=m,arm=m,kurzarm=True,hose=mat(D_,.5),schuh=mat('#c8503a',.4),lh=H['lh'],rh=(.54,-.3,.62)); torus(k.g,.285,.022,mat('#c8503a',.5),(0,0,.71),s=(1,.93,1)); haar(k,'locken','#2a1812'); nett(k,INK,'lippen'); [ball(k.h,.03,brass(),(sx*.32,-.03,-.1)) for sx in(-1,1)]; tasche(k.g,(.55,-.36,.44),'#c8503a',.8)
def n_hemd(p):
    m=pat('karo','#c8483a','#3a3048',16); k=kunde(p,skin=B_,w=1.06,top=m,arm=m,hose=mat('#3a4a70',.7),schuh=mat('#7a5030',.5),lh=(-.58,-.2,.58),rh=(.58,-.2,.58)); haar(k,'weg','#3a2418'); bart(k,'#3a2418','voll'); nett(k,'#3a2418',bl=0); knoepfe(k,(.52,.68,.84,.99)); [prism(k.g,[(0,0),(sx*.13,-.07),(sx*.15,.04)],.03,mat('#c8483a',.7),(sx*.02,-.27,1.09),(-.5,0,0),bev=.008) for sx in(-1,1)]
def n_kapuze(p):
    c=mat('#e88a9a',.8); k=kunde(p,skin=E_,form='weit',top=c,hose=mat('#5a6478',.7),schuh=WS(),lh=(-.58,-.2,.58),rh=(.58,-.2,.58)); torus(k.g,.24,.075,c,(0,.03,1.1)); box(k.g,(.42,.1,.15),mat('#dc7a8c',.8),(0,-.4,.55),bev=.05); [sweep(k.g,[(sx*.08,-.3,1.05),(sx*.09,-.41,.95),(sx*.09,-.43,.86)],.012,mat('#ffffff',.6)) for sx in(-1,1)]; haar(k,'zopf','#e0b050'); nett(k,'#b08430'); backen(k)
def n_rentner(p):
    c=mat('#8a6a4a',.85); k=kunde(p,skin=A_,w=1.08,top=c,arm=c,hose=mat('#6a6a72',.7),schuh=mat('#4a3020',.5),lh=(-.58,-.2,.58),rh=(.58,-.2,.58)); jacke(k,'#8a6a4a',mat('#dfe8f2',.7),.85); haar(k,'kranz','#dcd8dc'); nett(k,'#dcd8dc'); brille(k,.09,brass()); bart(k,'#dcd8dc'); [plak(k,z,.0,.018,'#a8b4c0',.09) for z in(.56,.72,.88)]
def n_streifen(p):
    m=stripes('#ffffff','#d8604a',7,.45,1); k=kunde(p,skin=C_,top=m,arm=m,hose=mat('#40598a',.7),schuh=mat('#d8604a',.5),**H); haar(k,'bob','#2a1814'); nett(k,'#2a1814','lippen'); [ball(k.h,.026,mat('#fff8ee',.2),(sx*.31,-.05,-.12)) for sx in(-1,1)]
def n_kappe(p):
    k=kunde(p,skin=D_,form='weit',top=mat('#3a8ac0',.7),kurzarm=True,hose=mat('#b89a68',.75),schuh=WS(),sohle='#3a8ac0',lh=(-.6,-.2,.6),rh=(.6,-.2,.6)); haar(k,'weg','#1c1210'); kappe(k,'#e8a03a','#d08428'); nett(k,INK,'grins'); plak(k,.78,0,.1,'#f0d060',.012)
def n_mantel(p):
    c=mat('#7a5a9a',.75); k=kunde(p,skin=E_,form='mantel',top=c,hose=mat('#3a3444',.7),schuh=mat('#5a3a30',.4),**H); haar(k,'lang','#a8502a'); nett(k,'#8a4020','lippen'); torus(k.g,.24,.075,mat('#f0c860',.85),(0,-.02,1.12)); sweep(k.g,[(-.1,-.27,1.1),(-.13,-.41,.92),(-.13,-.43,.68)],[.06,.075,.07],mat('#f0c860',.85),flat=.4); knoepfe(k,(.4,.55,.7,.85),'#f0e0c0',.12)
def n_latzhose(p):
    j=mat('#4a70a8',.75); k=kunde(p,skin=C_,top=mat('#f4ead0',.7),arm=mat('#f4ead0',.7),hose=j,schuh=mat('#8a5a30',.5),**H); patch(k,.45,.88,lambda t:.72,j,.02); [bahn(k,[.86,.96,1.06,1.12],lambda z,sx=sx:sx*(.55-(z-.86)*.3),.035,j,.0,.4) for sx in(-1,1)]; [plak(k,.84,sx*.55,.03,'#e0b040',.03) for sx in(-1,1)]; box(k.g,(.2,.03,.13),mat('#426498',.75),on(k,.68,0,.03),bev=.012); haar(k,'dutt','#3a1c12'); nett(k,'#3a1c12','grins')
def n_weste(p):
    c=mat('#d8862a',.55); k=kunde(p,skin=B_,top=mat('#5a6470',.75),arm=mat('#5a6470',.75),hose=mat('#3c4250',.7),schuh=mat('#4a4a54',.5),**H); lathe(k.g,[(.36,.44),(.4,.46),(.405,.62),(.385,.84),(.335,1.0),(.25,1.1),(.2,1.1)],c,sm=2,ang=80); [torus(k.g,on(k,z,pi/2,.0).x-.012,.062,c,(0,0,z),s=(1,.93,1)) for z in(.49,.59,.69,.79,.89,.98)]; bahn(k,[.45,.6,.75,.9,1.04],0,.013,steel(),.06); haar(k,'wuschel','#4a3020') if 0 else haar(k,'kurz','#4a3020'); nett(k,'#4a3020'); bart(k,'#4a3020','stoppel')
ALLE=dict( normal1=('Normale Kunden','#e6c878','#8a6a2a',1.62,[('Pulli',n_pulli),('Punktekleid',n_kleid),('Karohemd',n_hemd),('Kapuzenpulli',n_kapuze),('Rentner',n_rentner)]),
 normal2=('Normale Kunden','#e6c878','#8a6a2a',1.62,[('Streifenshirt',n_streifen),('Kappe',n_kappe),('Mantel',n_mantel),('Latzhose',n_latzhose),('Weste',n_weste)]),
 promi=('Promi','#e88ab4','#b0306a',1.62,[('Popstar',popstar),('Filmdiva',diva),('Rapper',rapper),('Punkrocker',rocker),('Fußballstar',kicker)]),
 eilig=('Eiliger Kunde','#6ab4d8','#2a7a9a',1.75,[('Büro-Typ',buero),('Jogger',jogger),('Pizzabotin',pizza),('Braut',braut),('Verschlafen',pyjama)]),
 vielfrass=('Vielfraß','#f0b45a','#c8641c',2.4,[('Lätzchen',latz),('Tourist',tourist),('Tortenfan',torte),('Jogginganzug',jogging),('Koch',koch)]),
 oma=('Oma','#a88ae0','#6a4aa8',1.62,[('Klassisch',oma1),('Mit Rollator',oma2),('Katzen-Oma',oma3),('Rocker-Oma',oma4),('Garten-Oma',oma5)]),
 influencer=('Influencer','#6ad0a8','#1a9a7a',1.8,[('Beauty',beauty),('Fitness',fitness),('Streamer',streamer),('Food-Blogger',foodie),('Tänzerin',ringlicht)]),
 betrunken=('Betrunkener','#ee9a6a','#a84a2a',1.75,[('Feierabend',feierabend),('Fußballfan',fan),('Partygast',party),('Pirat',pirat),('Bräutigam',braeutigam)]),
 leise=('Team-Spion, unauffällig','#8a9ab0','#4a5668',1.62,[('Abzeichen',le_abz),('T-Shirt',le_shirt),('Krawatte',le_krawatte),('Armbanduhr',le_uhr),('Anhänger',le_kette)]),
 spion=('Team-Spion, auffälliger','#8a9ab0','#4a5668',1.62,[('von den Scharfen',sp_chili),('der Tiefsee-Bande',sp_ink),('der Käsebarone',sp_kaese),('der Strahlenden',sp_atom),('der Einhörner',sp_uni)]))
if __name__=='__main__':
    key=sys.argv[1]; test='test' in sys.argv; n,bg,so,ab,fs=ALLE[key]; kit.reset(); kit.C=bpy.context.scene.collection
    pos=buehne([f for _,f in fs],'/tmp/out/%s_roh.png'%key,bg,so,sr=.84 if key=='vielfrass' else .66,abst=ab,test=test,extra=blitz if key=='promi' else None); json.dump(dict(titel=n,namen=[a for a,_ in fs],pos=pos,farbe=so),open('/tmp/out/%s.json'%key,'w'))
