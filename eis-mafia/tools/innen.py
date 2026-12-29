"""Eiswagen (außen, innen, Türen, Lenkrad) und Lager (Hülle, Einrichtung).
Wagen: fährt nach +x, Fenster auf -y, alles in einer Gruppe bei x=.25. Lager: Tor auf -y."""
from parts import *
import kit
TM=lambda:kit.tint(0,.25); TD=lambda:kit.tint(1,.35)
W8='#fffaf0'
warm=lambda e=1.6:mat('#ffe2a0',.3,0,e); white=lambda:mat(W8,.45); red=lambda:mat('#e8392c',.35); pink=lambda:mat('#ff6fa0',.35); mint=lambda:mat('#8fe8b8',.4); sky=lambda:mat('#38a6d8',.35); velv=lambda:mat('#7a2430',.8); lthr=lambda:mat('#8c2f2a',.45,0,0,0,.4); dark=lambda:mat('#3a2b33',.7); wood2=lambda:noisy('#7a4524','#704020',2.2,.5)
gl_=lambda:mat('#9fd8f0',.05,0,0,.95)
CS=['#ff4f8b','#ffd23b','#38c6ff','#7be04a','#ff7a1c','#b070d0']
UP=(pi/2,0,0); BACK=(pi/2,0,pi); TOR=(pi/2,0,-pi/2); TOF=(pi/2,0,pi/2)   # Schrift: nach -y, +y, -x, +x
def slab(p,sx,sy,m,loc,th=.02): return box(p,(sx,th,sy),m,loc,(pi/2,0,0),bev=0)      # Bodenplatte, Muster liegt richtig
def tube(p,a,b,r,m,seg=10): return sweep(p,[a,b],r,m,n=1,seg=seg)
def frame(p,w,h,m,loc,rot=(0,0,0),pic=None,t=.03):
    """Bild an der Wand, Vorderseite nach -y"""
    g=grp(p,loc,rot); box(g,(w,.025,h),pic or mat('#f3e4c8',.8),(0,0,0),bev=0)
    for s in(-1,1): box(g,(w+t*2,.05,t),m,(0,-.005,s*(h/2+t/2)),bev=.006); box(g,(t,.05,h),m,(s*(w/2+t/2),-.005,0),bev=0)
    return g
def portrait(p,loc,rot,s=1,hat='#3a2b33',skin='#e9b48c',tash=True):
    """Der Don: Bild einer Figur mit Hut"""
    g=frame(grp(p,loc,rot,s),.34,.44,brass(),(0,0,0),pic=mat('#5a7a6a',.8),t=.035)
    ball(g,.12,mat('#2b2230',.7),(0,-.015,-.17),(1.25,.12,.75),u=18,v=10); prism(g,[(-.035,0),(.035,0),(0,-.09)],.012,white(),(0,-.03,-.1),bev=0); ball(g,.085,mat(skin,.6),(0,-.02,0),(1,.16,1.08),u=18,v=10)
    box(g,(.26,.012,.022),mat(hat,.6),(0,-.034,.062),bev=0); prism(g,[(-.085,0),(.085,0),(.07,.09),(-.065,.08)],.014,mat(hat,.6),(0,-.032,.07),bev=0); box(g,(.166,.016,.02),red(),(0,-.034,.08),bev=0)
    for x in(-.03,.03): ball(g,.012,mat(INK,.3),(x,-.036,.012))
    if tash: sweep(g,[(-.055,-.036,-.03),(0,-.038,-.018),(.055,-.036,-.03)],[.006,.014,.006],mat('#2b1a14',.6),n=2,seg=6)
    return g
def minicone(p,loc,s=1,c='#ff8fb0'):
    g=grp(p,loc,s=s); lathe(g,[(0,0),(.012,0),(.05,.13),(.054,.14),(0,.14)],waffle(8,4),seg=12); ball(g,.058,mat(c,.5),(0,0,.17),u=12,v=8); return g
def coneRow(p,loc,n=5,cols=1):
    """Stapel Waffeltüten, ineinander gesteckt"""
    g=grp(p,loc)
    for j in range(cols):
        for i in range(n): lathe(g,[(0,0),(.012,0),(.05,.13),(.054,.14),(0,.135)],waffle(8,4),(j*.125,0,.14+i*.035),(pi,0,0),seg=10)
def cups(p,loc,c='#ff6fa0',n=6):
    g=grp(p,loc); [lathe(g,[(0,0),(.034,0),(.046,.07),(0,.068)],mat(c if i%2 else W8,.5),(0,0,i*.028),seg=10) for i in range(n)]
def jar(p,loc,c,s=1):
    g=grp(p,loc,s=s); cyl(g,.05,.13,mat(c,.4),(0,0,.065),seg=12); cyl(g,.054,.03,brass(),(0,0,.14),seg=12); [ball(g,.011,mat(k,.4),(cos(a)*.049,sin(a)*.049,.03+.013*a),u=6,v=5) for a,k in zip(range(8),CS+CS)]
def bulbs(p,a,b,n,sag=.08,r=.022,ax='x'):
    """Lichterkette von a nach b"""
    pt=lambda t:V(a).lerp(V(b),t)-V((0,0,sag*4*t*(1-t))); sweep(p,[pt(i/6) for i in range(7)],.006,INKM(),n=1,seg=5)
    for i in range(n): ball(p,r,mat(CS[i%5],.3,0,2.2),pt((i+.5)/n)-V((0,0,r*1.3)),(1,1,1.25),u=8,v=6)
def crate_(p,loc,rz=0,s=(.8,.6,.5),lab=None,m=None):
    g=grp(p,loc,(0,0,rz)); x,y,z=s; box(g,(x-.04,y-.04,z-.02),m or wood(),(0,0,z/2),bev=0)
    for h in(.05,z-.05): box(g,(x,y,.08),mat('#7e4520',.6),(0,0,h),bev=.008,seg=1)
    for a in(-1,1):
        for b in(-1,1): box(g,(.07,.07,z-.02),mat('#7e4520',.6),(a*(x/2-.03),b*(y/2-.03),z/2),bev=0)
    if lab: text(g,lab,mat(INK,.7),min(.17,x/len(lab)*1.25),(0,-y/2+.012,z/2),ext=.004)
    return g
def tire(p,loc,rot=(0,0,0),r=.42): return lathe(p,[(r*.5,-.13),(r*.9,-.14),(r,-.09),(r,.09),(r*.9,.14),(r*.5,.13),(r*.5,-.13)],rub(),loc,rot,seg=22)
# ================================================================== Eiswagen
SH=.25; BX=-3.05        # Verschiebung nach vorn, Rückwand
def truck_body(r):
    g=grp(r,(SH,0,0)); main=TM(); dk=TD(); cr=mat(CREAM,.28,0,0,0,.8); W=2.1; B=BX
    b=prism(g,[(B,.5),(B,2.5),(1.25,2.5),(1.75,1.62),(2.4,1.42),(2.5,1.1),(2.5,.5)],W,cr,bev=.14,seg=3)
    cut(b,prism(g,[(B+.13,.62),(B+.13,2.38),(1.2,2.38),(1.62,1.62),(1.62,.62)],W-.2,cr,bev=0))
    cut(b,box(g,(1.75,.6,.92),cr,(-.75,-1.05,1.78),bev=0)); cut(b,box(g,(.6,.9,1.6),cr,(B,-.1,1.45),bev=0))
    for y in(-1,1): cut(b,box(g,(.6,.5,.6),cr,(.75,y*1.05,1.86),bev=0))
    cut(b,box(g,(.9,1.6,.66),cr,(1.5,0,2.02),bev=0))
    for sx in(1.5,-2.0):
        for sy in(-1,1): cut(b,cyl(g,.52,.6,dk,(sx,sy*1.0,.5),(pi/2,0,0),bev=0)); torus(g,.53,.06,main,(sx,sy*1.05,.5),(pi/2,0,0),a0=-.05,a1=pi+.05)
    box(g,(5.0,1.35,.25),INKM(),(-.35,0,.5)); box(g,(4.5,1.9,.03),mat('#8a93a0',.5),(-.65,0,.64),bev=0); [box(g,(1.4,.05,.32),main,(-.25,y*(W/2-.005),.72),bev=.02) for y in(-1,1)]
    for y in(-1,1): sweep(g,[(B+.15,y*1.055,1.12),(2.35,y*1.055,1.12)],.03,brass(),n=1)
    prism(g,[(B-.07,2.42),(B-.07,2.6),(1.22,2.6),(1.36,2.42)],W+.14,main,bev=.075,seg=3); R=random.Random(3); x=B+.1
    while x<1.15:                                      # herunterlaufendes Eis
        w=R.uniform(.09,.15); l=R.uniform(.08,.42)
        for y in(-1,1): L=l if(y>0 or x<-1.8 or x>.3) else min(l,.14); sweep(g,[(x,y*1.075,2.5),(x,y*1.085,2.42-L*.6),(x,y*1.085,2.4-L)],[w,w*.62,w*.72],main,seg=12,n=3)
        x+=w*1.75
    for i in range(8): y=-.9+i*.257; l=R.uniform(.05,.3) if not -.62<y<.42 else .04; sweep(g,[(B-.035,y,2.5),(B-.04,y,2.42-l*.6),(B-.04,y,2.4-l)],[.13,.08,.09],main,seg=12,n=3)
    a=math.atan2(.88,.5); gl=gl_(); fr=grp(g,(1.52,0,2.08),(0,a-pi/2,0))
    for z in(-.36,.32): box(fr,(.06,1.76,.07),INKM(),(0,0,z))
    for y in(-.86,.86): box(fr,(.06,.07,.72),INKM(),(0,y,-.02))
    box(fr,(.02,1.66,.62),gl,(0,0,-.02),bev=0)
    for y in(-1,1): box(g,(.6,.02,.6),gl,(.75,y*1.0,1.86),bev=0); sweep(g,[(1.35,y*1.05,1.75),(1.45,y*1.3,1.8)],.02,steel(),n=1); box(g,(.06,.2,.3),main,(1.45,y*1.36,1.86),bev=.025); box(g,(.012,.16,.25),mat('#cfe8f4',.05,.9),(1.414,y*1.36,1.86),bev=0); box(g,(.13,.03,.035),steel(),(.52,y*1.07,1.38),bev=.01); sweep(g,[(.38,y*1.052,2.2),(.38,y*1.052,.7),(1.1,y*1.052,.7),(1.1,y*1.052,2.2)],.01,INKM(),n=1)
    for y in(-1,1): cyl(g,.22,.12,steel(),(2.5,y*.72,1.12),(0,pi/2,0),bev=.03); ball(g,.18,mat('#fff3b0',.1,0,2.5),(2.54,y*.72,1.12),(.45,1,1)); prism(g,[(-.27,0),(.27,0),(.27,.17),(-.27,.17)],.16,main,(2.56,y*.72,1.2),(y*-.38,0,pi/2),bev=.03); ball(g,.07,mat('#ff8a1c',.2,0,1),(2.5,y*.95,.85),(.5,1,1)); box(g,(.05,.14,.24),mat('#ff2a1c',.3,0,1.2),(B-.02,y*.93,1.0))
    box(g,(.08,1.0,.42),INKM(),(2.5,0,1.0),bev=.03)
    for i in range(6): y=-.4+i*.16; lathe(g,[(.075,0),(.05,.12),(0,.2)],waffle(6,3),(2.54,y,1.19),(pi,0,0),seg=12); lathe(g,[(.075,0),(.05,.1),(0,.16)],waffle(6,3),(2.54,y+.08 if i<5 else 0,.8),(0,0,0),seg=12)
    box(g,(.2,2.2,.2),steel(),(2.6,0,.55),bev=.07); box(g,(.22,2.1,.16),steel(),(B-.1,0,.53),bev=.05); box(g,(.2,.9,.03),dsteel(),(B-.1,-.1,.625),bev=0)
    box(g,(1.95,.4,.07),wood(),(-.75,-1.2,1.31),bev=.025); aw=grp(g,(-.75,-1.05,2.3),(.42,0,0)); n=9
    for i in range(n): x=-.95+(i+.5)*1.9/n; m=main if i%2==0 else mat(W8,.5); box(aw,(1.9/n+.002,.75,.035),m,(x,-.36,0),bev=.01); cyl(aw,.95/n,.036,m,(x,-.74,0),bev=.008,seg=16)
    # Theke mit Mulden für 7 Kübel
    st=steel(); box(g,(1.7,.33,.53),mat('#e8eef2',.4),(-.75,-.78,.915),bev=.02); box(g,(1.66,.28,.02),mat('#4a5a66',.5),(-.75,-.78,1.19),bev=0)
    for y in(-.61,-.945): box(g,(1.72,.035,.17),st,(-.75,y,1.255),bev=.012)
    for x in(-1.595,.095): box(g,(.035,.34,.17),st,(x,-.78,1.255),bev=.012)
    for i in range(6): box(g,(.02,.3,.02),st,(-.125-i*.25-.0,-.78,1.325),bev=0)
    box(g,(.5,.5,.12),lthr(),(.75,.45,1.0),bev=.05); box(g,(.12,.5,.6),lthr(),(.5,.45,1.3),bev=.05); box(g,(.36,.36,.3),dsteel(),(.75,.45,.8)); tube(g,(1.29,.45,1.41),(1.56,.45,1.25),.025,INKM())
    box(g,(.8,.03,.34),wood(),(-.75,-1.07,.95),bev=.01); box(g,(1.4,.03,.34),wood(),(-.75,-1.075,.95),bev=.01); text(g,'EIS-MAFIA',mat(W8,.4,0,.3),.24,(-.75,-1.1,.95),ext=.01)
    box(g,(3.1,.03,.6),TM(),(-.95,1.055,1.6),bev=.012); text(g,'EIS-MAFIA',mat(W8,.4,0,.3),.46,(-.95,1.07,1.6),BACK,ext=.012)
    box(g,(.75,.03,.75),TM(),(-2.25,-1.055,1.7),bev=.012); lathe(g,[(0,0),(.02,0),(.1,.3),(.11,.32),(0,.33)],waffle(8,4),(-2.25,-1.09,1.4),seg=14).scale=(1,.35,1); [ball(g,.12,mat(c,.45),(-2.25+x,-1.09,z),(1,.35,1),u=16,v=10) for x,z,c in((-.09,1.8,'#ff8fb0'),(.09,1.8,W8),(0,1.94,'#7a4326'))]
    # Türrahmen hinten und Leiter
    for y in(-.575,.375): box(g,(.06,.05,1.66),main,(B-.02,y,1.45),bev=.015)
    box(g,(.06,1.0,.05),main,(B-.02,-.1,2.275),bev=.015)
    for y in(.52,.82): tube(g,(B-.09,y,2.66),(B-.09,y,.8),.025,steel()); tube(g,(B-.09,y,2.66),(B+.15,y,2.62),.025,steel())
    for i in range(6): tube(g,(B-.09,.52,.95+i*.3),(B-.09,.82,.95+i*.3),.02,steel())
def steer(r):
    torus(r,.17,.02,INKM()); cyl(r,.05,.03,brass(),(0,0,.005),seg=16); [box(r,(.15,.026,.014),steel(),(cos(a)*.09,sin(a)*.09,0),(0,0,a),bev=.004) for a in(pi*.5,pi*1.17,pi*1.83)]; ball(r,.028,red(),(0,0,.018),(1,1,.5))
def truck_door(s):
    """Flügel, Ursprung im Scharnier. s=1 links (+y), -1 rechts. Reicht zur Mitte."""
    def b(r):
        w=.445; y=lambda t:-s*t; m=TM(); c=mat(CREAM,.3,0,0,0,.6)
        box(r,(.06,w,.72),c,(0,y(w/2),.36),bev=.015); box(r,(.06,w,.2),c,(0,y(w/2),1.49),bev=.015)
        for t in(.045,w-.045): box(r,(.06,.09,.72),c,(0,y(t),1.06),bev=.01)
        box(r,(.015,w-.16,.68),gl_(),(0,y(w/2),1.06),bev=0); box(r,(.075,w-.1,.12),m,(0,y(w/2),.12),bev=.01)
        for x in(-.045,.045): tube(r,(x,y(w-.05),.62),(x,y(w-.05),.95),.016,steel())
        box(r,(.075,.24,.2),m,(0,y(w/2),.46),bev=.02)
        for z in(.2,.8,1.4): cyl(r,.025,.1,brass(),(-.03,y(.0),z),seg=10)
    return b
def truck_inside(r):
    g=grp(r,(SH,0,0)); F=.655; st=steel(); B=BX+.13
    slab(g,3.36,1.88,waffle(3.2,3.2,'Object','#e2ab62','#b87838'),(-1.25,0,F+.012)); slab(g,1.2,1.88,noisy('#5a4650','#4c3a44',6),(1.03,0,F+.012))
    # Wände: Streifentapete oben, Holzlatten in Familienfarbe unten
    pap=stripes('#fff1d6','#ffd3bf',7,.5,0,'Object')
    box(g,(3.3,.012,1.02),pap,(-1.25,.94,1.87),bev=0); box(g,(3.3,.02,.66),TM(),(-1.25,.938,F+.35),bev=0); tube(g,(-2.9,.925,1.355),(.4,.925,1.355),.018,brass())
    box(g,(1.26,.012,1.02),pap,(-2.27,-.94,1.87),bev=0); box(g,(1.26,.02,.66),TM(),(-2.27,-.938,F+.35),bev=0)
    for x in[-2.8+i*.2 for i in range(16)]: box(g,(.012,.024,.62),TD(),(x,.934,F+.35),bev=0)
    for y,w in((.65,.58),(-.75,.38)): box(g,(.012,w,1.02),mat('#ffe3c8',.6),(B+.012,y,1.87),bev=0); box(g,(.02,w,.66),TM(),(B+.012,y,F+.35),bev=0)
    box(g,(3.3,1.88,.012),mat('#fff6e4',.6),(-1.25,0,2.374),bev=0)
    # Radkästen und Kabinenverkleidung
    for y in(-1,1): box(g,(1.1,.2,.42),dsteel(),(-2.0,y*.84,F+.2),bev=.05); box(g,(.72,.025,.72),TM(),(.78,y*.935,1.16),bev=.03); tube(g,(.6,y*.9,1.42),(.95,y*.9,1.42),.018,st); box(g,(.4,.05,.14),lthr(),(.78,y*.91,1.28),bev=.03)
    # Decke: Lampen, Haltestange, Lichterkette
    for x in(-.35,-1.45,-2.4): box(g,(.5,.16,.035),st,(x,.0,2.355),bev=.01); box(g,(.44,.1,.03),warm(2.2),(x,0,2.33),bev=.01)
    tube(g,(-2.8,.42,2.27),(.3,.42,2.27),.016,brass()); [tube(g,(x,.42,2.27),(x,.42,2.38),.012,brass()) for x in(-2.7,-1.25,.2)]; [(torus(g,.045,.01,lthr(),(x,.42,2.2),(pi/2,0,pi/2)),) for x in(-2.2,-.2)]
    bulbs(g,(-1.65,-.9,2.33),(.35,-.9,2.33),11,.03)
    # Trennwand: links Fenster zur Kabine, Mitte offen
    P=mat(CREAM,.45); X=.42
    box(g,(.04,.91,.80),P,(X,.495,F+.4),bev=.01); box(g,(.04,.91,.26),P,(X,.495,2.25),bev=.01); [box(g,(.04,w,.68),P,(X,y,1.785),bev=0) for y,w in((.885,.13),(.1,.12))]; box(g,(.04,.37,1.72),P,(X,-.765,F+.86),bev=.01); box(g,(.04,.62,.16),P,(X,-.27,2.3),bev=.01)
    for z in(1.46,2.11): box(g,(.06,.7,.03),TM(),(X,.495,z),bev=.008)
    for y in(.03,-.575): box(g,(.06,.03,1.56),TM(),(X,y,F+.78),bev=.008)
    portrait(g,(X-.035,.68,1.12),(0,0,-pi/2),.95); text(g,'DON GELATO',mat(INK,.5),.055,(X-.03,.68,.83),TOR,ext=.003)
    frame(g,.26,.34,TD(),(X-.035,.25,1.14),(0,0,-pi/2),pic=mat('#ffe3a8',.8),t=.02); text(g,'GESUCHT',red(),.052,(X-.052,.25,1.26),TOR,ext=.002); minicone(grp(g,(X-.05,.25,1.03),s=(.2,1,.8)),(0,0,0),1,'#38c6ff')
    # Softeis-Automat neben dem Fenster
    a=grp(g,(.265,-.745,F)); box(a,(.24,.34,.72),mat('#e8eef2',.35),(0,0,.36),bev=.03); box(a,(.24,.36,.62),pink(),(0,0,1.04),bev=.05); box(a,(.2,.02,.2),mat('#5a2438',.6),(0,.175,.9),bev=0); cyl(a,.03,.12,st,(0,.22,1.08),seg=12); tube(a,(0,.22,1.14),(0,.3,1.19),.012,st); ball(a,.025,red(),(0,.305,1.195)); box(a,(.2,.12,.02),st,(0,.22,.77),bev=0); swirl(a,.06,.1,white(),(0,0,1.36)); text(a,'SOFT',white(),.08,(0,.183,1.27),BACK,ext=.004)
    # Theke innen: Rollladen, Kasse, Preis, Kellen
    for i in range(4): box(g,(.4,.016,.42),mint(),(-1.38+i*.42,-.608,.9),bev=.012); tube(g,(-1.47+i*.42,-.59,1.06),(-1.29+i*.42,-.59,1.06),.01,st)
    text(g,'FRISCH & ILLEGAL',mat('#2a6a4a',.5),.1,(-.75,-.597,.88),BACK,ext=.004)
    # Schienen mit Kellen über dem Fenster
    tube(g,(-1.55,-.86,2.27),(.05,-.86,2.27),.01,st)
    for i,x in enumerate((-1.4,-1.2,-.3,-.1)): tube(g,(x,-.86,2.26),(x,-.86,2.1),.008,st); ball(g,.04,st if i%2 else mint(),(x,-.86,2.07),u=10,v=6)
    # ---- Waffenschrank
    w=grp(g,(-.55,.78,0)); D=.30; T=TD()
    box(w,(.8,.02,1.5),velv(),(0,.14,F+.76),bev=0); [box(w,(.04,D,1.56),T,(s*.4,0,F+.78),bev=.01) for s in(-1,1)]; box(w,(.84,D,.1),T,(0,0,F+.05),bev=.01); box(w,(.84,D+.02,.04),T,(0,0,F+1.56),bev=.01); box(w,(.78,.02,.02),brass(),(0,-D/2,F+.11),bev=0)
    for z in(F+.33,F+.95): box(w,(.76,.05,.04),wood(),(0,.1,z),bev=.008); [box(w,(.018,.09,.035),brass(),(-.275+i*.183+q,.06,z),bev=0) for i in range(4) for q in(-.035,.035)]
    box(w,(.74,.05,.13),T,(0,-D/2+.02,F+1.49),bev=.015); text(w,'WAFFEN',mat('#ffd23b',.3,0,1.2),.1,(0,-D/2-.008,F+1.49),ext=.005)
    for s in(-1,1): d=grp(w,(s*.42,-D/2,F+.1),(0,0,s*1.45)); box(d,(.36,.025,1.42),T,(-s*.18,0,.71),bev=.01) if False else None
    [(box(w,(.13,.1,.09),mat('#4a6a3a',.5),(x,.02,F+.147),bev=.01),) for x in(-.27,-.1)]; box(w,(.2,.12,.07),mat('#ffd23b',.5),(.18,.02,F+.137),bev=.01)
    # ---- Vorratsregal
    v=grp(g,(-1.45,.78,0)); wd=wood(); [box(v,(.03,D,1.56),wd,(s*.385,0,F+.78),bev=0) for s in(-1,1)]; box(v,(.76,.015,1.5),wood2(),(0,.14,F+.78),bev=0)
    Z=[F+.04,F+.45,F+.83,F+1.2]; [box(v,(.77,D,.03),wd,(0,0,z),bev=0) for z in Z+[F+1.56]]; [box(v,(.77,.012,.05),brass(),(0,-D/2,z+.03),bev=0) for z in Z[1:]]
    box(v,(.34,.24,.26),mat('#c89a5a',.8),(-.19,0,Z[0]+.15),bev=.02); text(v,'ZUCKER',mat(INK,.6),.075,(-.19,-.124,Z[0]+.16),ext=.003); [cyl(v,.075,.2,mat(c,.4),(x,-.02,Z[0]+.12),seg=14) for x,c in((.09,'#e8392c'),(.27,'#7a4326'))]; [cyl(v,.06,.02,st,(x,-.02,Z[0]+.23),seg=12) for x in(.09,.27)]
    coneRow(v,(-.3,-.05,Z[1]+.02),5,4); coneRow(v,(-.24,.06,Z[1]+.02),6,3); cups(v,(.25,-.04,Z[1]+.02),'#ff6fa0',7); 
    [cups(v,(-.3+i*.115,-.03,Z[2]+.02),c,8-i%3) for i,c in enumerate(('#38a6d8','#ff6fa0','#4fae5a','#ff6fa0','#38a6d8'))]; [jar(v,(x,-.04,Z[2]+.02),c) for x,c in((.28,'#ffb01f'),)]
    [jar(v,(-.3+i*.12,-.03,Z[3]+.02),c,1.05) for i,c in enumerate(('#ff6fa0','#7be04a','#ffd23b','#38c6ff','#ff7a1c','#b070d0'))]
    # ---- Kühlschrank
    k=grp(g,(-2.05,-.725,0)); kw=mat('#eaf6ff',.3,0,0,0,.5); X2=.35
    [box(k,(.04,.44,1.5),kw,(s*.33,0,F+.77),bev=.012) for s in(-1,1)]; box(k,(.7,.44,.1),kw,(0,0,F+.05),bev=.015); box(k,(.7,.44,.06),kw,(0,0,F+1.5),bev=.015); box(k,(.64,.02,1.4),mat('#bfeaff',.3,0,.7),(0,-.2,F+.78),bev=0)
    for z in(F+.095,F+.515,F+.935): box(k,(.63,.38,.018),st,(0,-.01,z),bev=0)
    box(k,(.6,.012,1.24),gl_(),(0,.215,F+.75),bev=0); [box(k,(.035,.03,1.3),sky(),(s*.31,.215,F+.76),bev=.008) for s in(-1,1)]; box(k,(.65,.035,.12),sky(),(0,.215,F+1.42),bev=.01); text(k,'EISKALT',white(),.085,(0,.235,F+1.42),BACK,ext=.004); tube(k,(.27,.25,F+.6),(.27,.25,F+.95),.014,st)
    for i in range(7): x=-.3+i*.1; sweep(k,[(x,.2,F+1.36),(x,.2,F+1.3-.03*(i%3))],[.018,.002],ice(),n=1,seg=6)
    box(k,(.3,.24,.12),wood(),(-.1,-.02,F+1.59),bev=.01); minicone(k,(.2,0,F+1.53),1.1,'#8fe8b8')
    # ---- hinten links: Speisekarte, Hut am Haken, Kiste, Feuerlöscher
    m=frame(g,.6,.58,wood(),(-2.42,.925,1.9),pic=mat('#26332d',.9),t=.03); text(m,'HEUTE',mat('#ffd23b',.8),.085,(0,-.02,.22),ext=.002)
    for i,(t,c) in enumerate((('VANILLE','#fff0c0'),('SCHOKO','#d89a6a'),('ERDBEERE','#ff9ac0'),('ZITRONE','#fff06a'))): text(m,t,mat(c,.8),.058,(-.05,-.018,.1-i*.095),ext=.002); ball(m,.02,mat(c,.6),(.235,-.018,.1-i*.095),(1,.4,1),u=8,v=6)
    crate_(g,(-2.62,.66,F+.02),.12,(.44,.36,.3),'BANANEN'); [sweep(g,[(-2.75+i*.05,.55,F+.34),(-2.68+i*.05,.66,F+.4),(-2.7+i*.05,.78,F+.36)],[.008,.024,.01],mat('#ffd93b',.5),n=2,seg=7) for i in range(4)]
    cyl(g,.05,.3,red(),(-2.84,-.8,1.15),seg=14); cyl(g,.022,.06,INKM(),(-2.84,-.8,1.33),seg=8); box(g,(.02,.14,.04),st,(-2.9,-.8,1.2),bev=0)
    h=grp(g,(-2.895,.62,1.95),(0,pi/2,0),.62); fedora(h,mat('#3a2b33',.6),red(),mat('#ff8a00',.5))
    # ---- Kabine: Armaturenbrett, Uhren, Radio, Wackel-Eis, Würfel, Beifahrerbank
    prism(g,[(1.40,1.0),(1.36,1.30),(1.42,1.42),(1.6,1.46),(1.6,1.0)],1.86,TD(),bev=.03); box(g,(.03,1.84,.03),brass(),(1.37,0,1.34),bev=.006)
    c=grp(g,(1.47,.45,1.5),(0,-.25,0)); box(c,(.12,.5,.17),INKM(),(0,0,0),bev=.05)
    for y,R_,an in((.13,.075,.7),(-.03,.055,-.4),(-.16,.055,.2)): q=grp(c,(-.062,y,0),(0,-pi/2,0)); cyl(q,R_,.012,brass(),bev=0,seg=36); cyl(q,R_*.88,.016,mat('#fff6e0',.5,0,.5),(0,0,.002),bev=0,seg=36); box(q,(R_*.8,.008,.006),red(),(cos(an)*R_*.3,sin(an)*R_*.3,.013),(0,0,an),bev=0)
    q=grp(g,(1.355,-.05,1.19)); box(q,(.03,.34,.15),steel(),(0,0,0),bev=.01); box(q,(.034,.18,.06),mat('#9aff8a',.4,0,1.4),(0,0,.02),bev=0); [cyl(q,.022,.03,INKM(),(-.02,s*.13,.015),(0,pi/2,0),seg=10) for s in(-1,1)]; text(q,'FM 99',mat('#12401c',.5),.045,(-.019,0,.02),TOR,ext=.001)
    box(g,(.02,.44,.2),TM(),(1.36,-.56,1.18),bev=.02); box(g,(.03,.1,.025),brass(),(1.345,-.56,1.25),bev=.006)
    minicone(g,(1.5,-.12,1.45),1.35,'#ff8fb0'); ball(g,.0786,mat('#ff8fb0',.5),(1.5,-.12,1.68),u=30,v=20); ball(g,.018,red(),(1.5,-.12,1.76),u=8,v=6); cyl(g,.05,.02,brass(),(1.5,-.12,1.46),seg=12)
    for y,l,cc in((-.62,.17,'#ff6fa0'),(-.68,.24,W8)): tube(g,(1.28,y+.6,2.28),(1.26,y+.6,2.28-l),.005,INKM(),5); d=grp(g,(1.26,y+.6,2.24-l),(.3,.2,.5)); box(d,(.075,)*3,mat(cc,.7),bev=.012); [ball(d,.011,mat(INK,.5),q_,u=6,v=4) for q_ in((-.04,.018,.018),(-.04,-.018,-.018),(.0,-.04,0),(.02,.02,.04))]
    for y in(-.45,.45): box(g,(.16,.5,.03),lthr(),(1.12,y,2.345),(0,.15,0),bev=.01)
    box(g,(.4,.38,.12),lthr(),(.86,-.68,1.0),bev=.05); box(g,(.34,.32,.3),dsteel(),(.86,-.68,.8)); box(g,(.1,.38,.45),lthr(),(.65,-.68,1.26),bev=.05)
    tube(g,(1.12,.08,F),(1.02,.08,1.12),.016,st); ball(g,.04,mat('#e8392c',.2),(1.01,.08,1.14)); [box(g,(.03,.09,.13),INKM(),(1.42,y,F+.13),(0,-.5,0),bev=.01) for y in(.35,.52)]
# ================================================================== Lager
LW,LD,LH=20.0,17.0,6.6; GY=4.1; GZ=2.9      # Breite, Tiefe, Höhe, Vorderkante und Höhe der Galerie
def lagerb(r):
    c=kit.tint(0); dk=TD(); X,Y=LW/2,LD/2; trim=mat('#5a5560',.7)
    box(r,(LW,.4,LH),c,(0,Y-.2,LH/2),bev=.05); [box(r,(.4,LD,LH),c,(s*(X-.2),0,LH/2),bev=.05) for s in(-1,1)]
    [box(r,(X-2.5,.4,LH),c,(s*(2.5+(X-2.5)/2),-Y+.2,LH/2),bev=.05) for s in(-1,1)]; box(r,(5,.4,LH-3.8),c,(0,-Y+.2,3.8+(LH-3.8)/2),bev=0)
    box(r,(LW+.5,LD+.5,.3),trim,(0,0,LH+.12),bev=.08); [box(r,(LW+.5,.35,.6),trim,(0,s*(Y+.05),LH+.45),bev=.06) for s in(-1,1)]; [box(r,(.35,LD+.4,.6),trim,(s*(X+.05),0,LH+.45),bev=.06) for s in(-1,1)]
    slab(r,LW-.5,LD-.1,noisy('#b3aaa2','#aca39c',.8),(0,0,.03))
    for s in(-1,1):                                     # Sockel, Pfeiler, Fenster
        box(r,(X-2.7,.12,.7),dk,(s*(2.8+(X-2.7)/2),-Y-.03,.35),bev=.02); box(r,(.12,LD+.1,.7),dk,(s*(X+.03),0,.35),bev=.02)
        for x in(3.0,6.5,9.8): box(r,(.45,.25,LH),dk,(s*x,-Y-.08,LH/2),bev=.04)
        for y in(-8.2,-4.1,0,4.1,8.2): box(r,(.25,.45,LH),dk,(s*(X+.08),y,LH/2),bev=.04)
        for x in(4.75,8.15): win(r,(s*x,-Y+.0,4.9),0,2.0,1.1,lit=True); win(r,(s*x,-Y+.4,4.9),pi,2.0,1.1,lit=True)
        for y in(-6.1,-2.05,2.05,6.1): win(r,(s*X,y,5.1),s*pi/2,2.2,1.0,lit=True); win(r,(s*(X-.4),y,5.1),-s*pi/2,2.2,1.0,lit=True)
    for s in(-1,1): box(r,(.3,.55,3.9),mat('#ffd21a',.5),(s*2.62,-Y+.15,1.95),bev=.05); [box(r,(.31,.56,.28),INKM(),(s*2.62,-Y+.15,.5+i*.75),bev=0) for i in range(5)]
    box(r,(5.6,.6,.3),mat('#ffd21a',.5),(0,-Y+.15,3.92),bev=.05)
    box(r,(8.2,.35,1.25),dk,(0,-Y-.2,5.25),bev=.08); text(r,'LAGER',mat(W8,.4,0,1),1.0,(0,-Y-.4,5.25),ext=.05); [ball(r,.08,warm(3),(-3.9+i*.6,-Y-.4,s*.52+5.25),u=8,v=6) for i in range(14) for s in(-1,1)]
    g=grp(r,(-7.4,-4.5,LH+.2)); cyl(g,.3,.9,trim,(0,0,.45),seg=14); lathe(g,[(0,0),(.15,0),(1.0,2.6),(1.1,2.65),(1.1,2.9),(0,2.9)],waffle(12,7),(0,0,.7),seg=24); swirl(g,1.25,2.2,c,(0,0,3.5)); ball(g,.35,red(),(0,0,5.75),u=16,v=10)
    for x in(-3.6,3.6): box(r,(2.6,7,.5),trim,(x,-1.5,LH+.5),bev=.06); box(r,(2.3,6.7,.1),mat('#bfe6f4',.1,0,.4),(x,-1.5,LH+.78),bev=0)
    cyl(r,.35,1.6,mat('#c8ccd2',.5),(7.5,5.5,LH+1),seg=16); box(r,(1.8,1.8,1),mat('#c8ccd2',.5),(5,5.5,LH+.8),bev=.08)
    for x in(4.75,): crate_(r,(8.6,-Y-.75,0),.1,(1,.8,.7),'EIS')
def lager_in(r):
    X,Y=LW/2-.4,LD/2-.4; st=steel(); ds=dsteel(); dk=TD(); F=.05; wd=wood()
    # Wandverkleidung: Backstein unten, Putz oben, Leiste
    br=mat('#b5604a',.85); pu=mat('#f3dfc2',.85)
    def wall(x,y,rz,L):
        g=grp(r,(x,y,0),(0,0,rz)); box(g,(L,.05,1.25),br,(0,.0,.65),bev=0); box(g,(L,.03,LH-1.3),pu,(0,.0,1.25+(LH-1.3)/2),bev=0); box(g,(L,.09,.1),dk,(0,0,1.3),bev=0); box(g,(L,.08,.16),wood2(),(0,0,.1),bev=0)
        n=int(L/1.1)
        for i in range(n): box(g,(.5,.07,.2),mat('#c87058',.85),(-L/2+(i+.5)*L/n+(.2 if i%2 else -.1),0,.38+.25*(i*7%4)),bev=0)
    wall(-X+.02,-2.1,pi/2,12.4); wall(X-.02,-2.1,-pi/2,12.4); wall(-6.2,-Y+.02,pi,6.9); wall(6.2,-Y+.02,pi,6.9); box(r,(19.2,.03,3.7),pu,(0,Y-.02,4.75),bev=0); [box(r,(.03,4.2,3.7),pu,(s*(X-.02),6.2,4.75),bev=0) for s in(-1,1)]
    box(r,(5.53,.03,2.6),pu,(0,-Y+.0,5.38),bev=0); o=grp(r,(0,-Y+.12,5.15),(0,0,pi)); box(o,(4.2,.1,1.0),dk,bev=.03); text(o,'BLEIB KALT!',mat('#ff5ad0',.4,0,3),.62,(0,-.08,0),ext=.02); [box(o,(4.3,.12,.05),brass(),(0,0,q*.5),bev=0) for q in(-1,1)]
    # Decken von Kühlraum und Büro mit Leuchten
    box(r,(7.9,4.1,.03),mat('#e4f4fb',.4),(-5.6,6.2,2.71),bev=0); [box(r,(1.6,.22,.05),mat('#dff6ff',.3,0,2.4),(x,5.75,2.68),bev=0) for x in(-7.3,-4.0)]
    box(r,(7.9,4.1,.03),mat('#e9d6b4',.8),(5.6,6.2,2.71),bev=0); [box(r,(7.9,.14,.1),wood2(),(5.6,y,2.68),bev=0) for y in(5.0,6.2,7.4)]; [(cyl(r,.3,.06,brass(),(x,5.6,2.67),seg=20),cyl(r,.25,.05,warm(2.4),(x,5.6,2.64),seg=20)) for x in(3.4,6.6)]
    # Decke: Fachwerkträger, Oberlichter, Rohre
    box(r,(19.2,16.2,.05),mat('#6a5a5e',.9),(0,0,LH-.03),bev=0)
    for y in(-6.2,-3.1,0,3.1):
        for z in(5.85,6.4): box(r,(19.2,.14,.12),ds,(0,y,z),bev=0)
        for i in range(12): a=1 if i%2 else -1; box(r,(1.7,.07,.07),ds,(-8.8+i*1.6,y,6.12),(0,a*.32,0),bev=0)
    for x in(-3.6,3.6): box(r,(2.4,6.7,.06),mat('#d6f0ff',.2,0,1.3),(x,-1.5,LH-.08),bev=0); [box(r,(2.5,.08,.1),ds,(x,-1.5+q*1.65,LH-.12),bev=0) for q in(-2,-1,0,1,2)]; [box(r,(.08,6.7,.1),ds,(x+q*1.2,-1.5,LH-.12),bev=0) for q in(-1,0,1)]
    for (x,rr,c) in((-9.2,.13,'#d8553a'),(-8.85,.09,'#38a6d8'),(9.2,.13,'#c8ccd2')): tube(r,(x,-8,5.72),(x,4,5.72),rr,mat(c,.4)); [torus(r,rr+.02,.025,brass(),(x,y,5.72),(pi/2,0,0),seg=16,rs=6) for y in(-6,-2,2)]
    # Boden: Markierung, Teppich, Abfluss
    ye=mat('#ffd21a',.7)
    for s in(-1,1): slab(r,.14,8.6,ye,(s*2.1,-3.2,F),.012)
    slab(r,4.34,.14,ye,(0,1.1,F),.012); [box(r,(.35,1.3,.012),ye if i%2 else INKM(),(-2.28+i*.35,-7.7,F),(0,0,-.5),bev=0) for i in range(14)]
    slab(r,2.4,1.5,mat('#6a6268',.8),(0,-2.6,F+.002),.012); [box(r,(2.2,.05,.02),INKM(),(0,-3.15+i*.22,F+.006),bev=0) for i in range(6)]; text(r,'EIS-WAGEN',ye,.62,(0,-5.3,F+.002),(0,0,0),ext=.004)
    # ---- Galerie
    box(r,(19.2,4.3,.16),wood2(),(0,6.16,GZ-.09),bev=0); [slab(r,19.2,.02,mat('#4e2a14',.8),(0,4.4+i*.42,GZ-.004),.012) for i in range(10)]; box(r,(19.2,.14,.36),dk,(0,GY-.02,GZ-.16),bev=.03)
    [ (box(r,(.22,.22,2.6),ds,(x,GY+.1,1.35),bev=.02),box(r,(.4,.4,.1),ds,(x,GY+.1,.1),bev=0)) for x in(-1.72,1.72)]
    RX=8.25
    for z in(.35,.62,.92): tube(r,(-9.55,GY,GZ+z),(RX,GY,GZ+z),.03 if z<.9 else .045,brass() if z>.9 else ds,8)
    for i in range(13): x=-9.5+i*(RX+9.5)/12; tube(r,(x,GY,GZ-.05),(x,GY,GZ+.92),.035,ds,8)
    # Familienschild an der Galerie
    s=grp(r,(0,GY-.16,GZ+.55)); box(s,(4.6,.12,1.35),TM(),bev=.05); box(s,(4.3,.14,1.08),dk,bev=.03); text(s,'DIE FAMILIE',mat('#fff1c0',.4,0,2.4),.5,(0,-.09,.0),ext=.02); [ball(s,.055,warm(3),(-2.2+i*.4,-.08,q*.62),u=8,v=6) for i in range(12) for q in(-1,1)]; [minicone(s,(q*2.62,-.02,-.42),4.2,c) for q,c in((-1,'#ff8fb0'),(1,'#8fe8b8'))]
    # Treppe
    for i in range(8):
        y=GY-(8-i)*.9+.45; h=(i+1)*GZ/9; box(r,(1.3,.92,h-.06),br,(8.95,y,(h-.06)/2),bev=0); box(r,(1.36,.98,.07),wood2(),(8.93,y,h-.035),bev=.015,seg=1); box(r,(.9,.98,.012),velv(),(8.95,y,h+.003),bev=0); tube(r,(8.32,y,h),(8.32,y,h+.9),.028,ds,8)
    tube(r,(8.32,GY-6.75,GZ/9+.9),(8.32,GY-.45,GZ*8/9+.9),.045,brass(),10); ball(r,.09,brass(),(8.32,GY-6.8,GZ/9+.92),u=12,v=8)
    for i,(hc,sk) in enumerate((('#8a2a3a','#e9b48c'),('#2f5a8a','#c98a5a'),('#3a2b33','#f2c39a'),('#6a3a7a','#d89a6a'),('#2f7a4a','#e9b48c'))): portrait(r,(X-.06,-3.3+i*1.45,2.45+i*.47),(0,0,-pi/2),1.75,hc,sk,i%2==0)
    e=grp(r,(5.3,-.7,F)); cu=mat('#d8804a',.28,.85); box(e,(2.0,3.3,.22),dk,(0,0,.11),bev=.03); box(e,(1.9,3.2,.012),ye,(0,0,.226),bev=0)
    for y,h in((-1.0,1.55),(.35,1.95)): lathe(e,[(0,0),(.62,0),(.68,.1),(.68,h-.35),(.5,h-.08),(.16,h),(.16,h+.12),(0,h+.12)],cu,(.1,y,.22),seg=26); [torus(e,.69,.028,brass(),(.1,y,.22+q),seg=26,rs=5) for q in(.3,h-.45)]; cyl(e,.17,.05,white(),(-.56,y,1.1),(0,pi/2,0),seg=18); box(e,(.02,.02,.12),red(),(-.595,y,1.13),(.6,0,0),bev=0)
    sweep(e,[(.1,-1.0,1.9),(.1,-1.0,2.65),(.1,.35,2.65),(.1,.35,2.3)],.07,brass(),n=2,seg=10); sweep(e,[(.45,.35,2.0),(.75,.35,3.0),(.75,.35,6.3)],.09,cu,n=2,seg=10); [box(e,(.06,.5,.05),st,(-.62,-1.0,q),bev=0) for q in(.62,)]
    box(e,(.75,1.0,1.05),TM(),(.1,1.2,.75),bev=.05); box(e,(.02,.7,.5),INKM(),(-.285,1.2,.92),bev=0); [ball(e,.05,mat(k,.3,0,2),(-.31,.95+j*.17,1.05),u=10,v=6) for j,k in enumerate(('#ff3020','#ffd23b','#5aff5a','#38c6ff'))]; box(e,(.03,.5,.14),mat('#9aff8a',.4,0,1.5),(-.3,1.2,.82),bev=0)
    box(e,(.42,3.0,.1),ds,(-.75,-.15,.78),bev=0); box(e,(.34,2.96,.03),INKM(),(-.75,-.15,.84),bev=0); [box(e,(.06,.06,.6),ds,(-.75,y,.45),bev=0) for y in(-1.5,1.2)]; [minicone(e,(-.75,-1.45+i*.42,.85),2.0,CS[i%6]) for i in range(7)]
    lathe(e,[(.14,.3),(.05,0),(0,0)],st,(-.75,-1.0,1.35),seg=14); tube(e,(-.75,-1.0,1.6),(-.4,-1.0,1.6),.05,st); text(e,'GELATO 3000',mat('#ffd98a',.3,0,1),.24,(-.65,-.15,.28),TOR,ext=.01) if False else None
    # ---- Kühlraum (x -9.6..-1.6)
    tl=mat('#e4f4fb',.3); ti=mat('#8cc8e0',.4); x0,x1=-9.6,-1.6
    box(r,(7.9,.06,2.7),tl,(-5.6,Y-.05,1.4),bev=0); box(r,(.06,4.1,2.7),tl,(x0+.03,6.2,1.4),bev=0); box(r,(.16,4.2,2.72),tl,(x1,6.2,1.37),bev=0); [box(r,(7.9,.07,.05),ti,(-5.6,Y-.06,z),bev=0) for z in(.7,1.5,2.3)]; [box(r,(.05,.07,2.6),ti,(-9.2+i*.9,Y-.06,1.4),bev=0) for i in range(9)]
    slab(r,7.9,4.1,mat('#cfe8f2',.25),(-5.6,6.18,F),.02); [box(r,(7.9,.03,.03),ti,(-5.6,4.5+i*.8,F),bev=0) for i in range(5)]; [box(r,(.03,4.1,.03),ti,(-9.0+i*.8,6.18,F),bev=0) for i in range(10)]
    for a,b in((-9.55,-7.05),(-4.05,-1.7)):              # Glasfront
        w=b-a; m=(a+b)/2; box(r,(w,.1,.75),sky(),(m,GY+.05,.42),bev=.02); box(r,(w,.03,1.75),gl_(),(m,GY+.05,1.68),bev=0); box(r,(w,.12,.12),st,(m,GY+.05,.84),bev=0); box(r,(w,.12,.14),st,(m,GY+.05,2.6),bev=0); [box(r,(.1,.14,2.6),st,(q,GY+.05,1.35),bev=.01) for q in(a+.05,m,b-.05)]
    box(r,(3.0,.14,.4),sky(),(-5.55,GY+.05,2.5),bev=.02); text(r,'KÜHLRAUM',mat(W8,.4,0,1.6),.34,(-5.55,GY-.1,2.74),ext=.012); [box(r,(.17,.02,.24+.05*(i*5%3)),mat('#c4ecfa',.2),(-6.93+i*.23,GY+.06,2.2),bev=0) for i in range(13)]
    f=grp(r,(-4.5,7.92,0))                               # Regal für 8 Kübel
    for x in(-2.35,-1.2,0,1.2,2.35): [box(f,(.07,.07,2.35),st,(x,y,1.2),bev=0) for y in(-.35,.3)]
    for z in(.32,1.12,1.92): box(f,(4.8,.72,.05),st,(0,-.02,z),bev=0); box(f,(4.8,.03,.1),sky(),(0,-.38,z),bev=0)
    [crate_(f,(-1.85+i*1.25,0,1.95),.05*(i%3-1),(.7,.5,.42),t,mat('#bfe0ee',.5)) for i,t in enumerate(('NÜSSE','BEEREN','MILCH','SAHNE'))]
    box(f,(4.7,.04,.05),mat('#bff0ff',.3,0,3),(0,-.3,1.06),bev=0); box(f,(4.7,.04,.05),mat('#bff0ff',.3,0,3),(0,-.3,1.86),bev=0)
    for i in range(2): b=grp(r,(-8.95,5.35+i*1.75,0),(0,0,pi/2)); box(b,(1.55,.95,.85),white(),(0,0,.47),bev=.06); box(b,(1.5,.9,.08),sky(),(0,0,.93),bev=.03); text(b,('FISCH?','GEHEIM')[i],sky(),.26,(0,-.49,.5),ext=.01); tube(b,(-.3,-.47,.93),(.3,-.47,.93),.025,st)
    box(r,(1.5,.5,.45),mat('#dfe6ea',.4),(-7.9,8.0,2.42),bev=.04); [torus(r,.15,.02,ds,(-8.25+i*.7,7.74,2.42),UP,seg=16,rs=6) for i in(0,1)]; [box(r,(.24,.02,.04),ds,(-8.25+i*.7,7.745,2.42),(0,a,0),bev=0) for i in(0,1) for a in(.4,1.97)]
    [sweep(r,[(x0+.4+i*.37,GY+.4+(i*37%30)*.12,2.76),(x0+.4+i*.37,GY+.4+(i*37%30)*.12,2.55-.08*(i%4))],[.05,.004],ice(),n=1,seg=6) for i in range(20)]
    t=grp(r,(x1-.1,5.9,1.75),(0,0,-pi/2)); box(t,(.8,.06,.4),INKM(),bev=.03); text(t,'-18°',mat('#6ae8ff',.4,0,3),.28,(0,-.035,0),ext=.005)
    p=grp(r,(-2.25,7.6,F),(0,0,-.5)); ball(p,.34,INKM(),(0,0,.42),(1,.9,1.2),u=18,v=12); ball(p,.29,white(),(0,-.1,.4),(.9,.85,1.15),u=18,v=12); ball(p,.22,INKM(),(0,0,.95),u=18,v=12); ball(p,.16,white(),(0,-.09,.93),u=14,v=10); lathe(p,[(.05,0),(0,.14)],mat('#ff9a1c',.4),(0,-.2,.93),(pi/2,0,0),seg=8); [ball(p,.028,INKM(),(x,-.225,1.0)) for x in(-.07,.07)]; [ball(p,.12,mat('#ff9a1c',.5),(x,-.16,.06),(1,1.4,.4),u=10,v=6) for x in(-.14,.14)]; [ball(p,.14,INKM(),(q*.33,0,.5),(.35,.8,1.7),(0,-q*.25,0),u=10,v=8) for q in(-1,1)]; h=grp(p,(0,.03,.9),s=.72); fedora(h,mat('#3a2b33',.6),red(),mat('#ff8a00',.5))
    # ---- Büro (x 1.6..9.6)
    pan=wood2(); box(r,(7.9,.06,2.7),mat('#3f6a58',.8),(5.6,Y-.05,1.4),bev=0); box(r,(7.9,.09,1.0),pan,(5.6,Y-.06,.55),bev=0); box(r,(.06,4.1,2.7),mat('#3f6a58',.8),(9.57,6.2,1.4),bev=0); box(r,(.09,4.1,1.0),pan,(9.56,6.2,.55),bev=0); box(r,(.16,4.2,2.72),pan,(1.6,6.2,1.37),bev=0); [box(r,(7.9,.11,.05),brass(),(5.6,Y-.06,z),bev=0) for z in(1.07,)]
    slab(r,7.9,4.1,stripes('#a8683a','#8f5630',4,.5,0,'Object'),(5.6,6.18,F),.02); slab(r,3.6,2.3,velv(),(5.4,6.0,F+.012),.02); slab(r,3.3,2.0,mat('#c9973a',.8),(5.4,6.0,F+.018),.02); slab(r,3.15,1.85,velv(),(5.4,6.0,F+.024),.02)
    for a,b in((1.7,3.0),(6.0,9.55)):
        w=b-a; m=(a+b)/2; box(r,(w,.12,1.05),pan,(m,GY+.05,.57),bev=.02); box(r,(w,.03,1.4),gl_(),(m,GY+.05,1.8),bev=0); box(r,(w,.14,.1),brass(),(m,GY+.05,1.12),bev=0); box(r,(w,.12,.2),pan,(m,GY+.05,2.6),bev=0); [box(r,(.12,.14,2.6),pan,(q,GY+.05,1.35),bev=.01) for q in(a+.06,b-.06)]
    [box(r,(.06,.1,1.4),pan,(x,GY+.05,1.8),bev=0) for x in(7.2,8.4)]; box(r,(3.0,.14,.4),pan,(4.5,GY+.05,2.5),bev=.02); text(r,'BÜRO DES DONS',mat('#ffd98a',.3,0,1.6),.32,(4.5,GY-.1,2.74),ext=.012)
    k=grp(r,(6.5,7.75,0)); box(k,(1.9,.95,2.1),mat('#4f5868',.35,.8),(0,0,1.07),bev=.09); cyl(k,.72,.16,st,(0,-.5,1.12),UP,bev=.04,seg=28); torus(k,.62,.035,brass(),(0,-.59,1.12),UP,seg=28,rs=8); [cyl(k,.055,.1,brass(),(cos(i*pi/4)*.62,-.58,1.12+sin(i*pi/4)*.62),UP,seg=8) for i in range(8)]; cyl(k,.12,.2,ds,(0,-.62,1.12),UP,seg=14); [(sweep(k,[(0,-.72,1.12),(cos(a)*.36,-.74,1.12+sin(a)*.36)],.028,brass(),n=1,seg=8),ball(k,.05,red(),(cos(a)*.37,-.74,1.12+sin(a)*.37),u=10,v=6)) for a in(.5,2.6,4.7)]; [box(k,(.12,.14,.4),brass(),(-.86,-.45,z),bev=.02) for z in(.6,1.65)]; text(k,'TRESOR',brass(),.17,(0,-.485,1.98),ext=.01)
    [box(k,(.3,.16,.09),mat('#4fae5a',.6),(-.62+i*.34+(j*.05),-.15,2.17+j*.09),bev=0) for i in range(3) for j in range(3-i)]; [box(k,(.06,.17,.095),mat('#fff3d0',.6),(-.62+i*.34+(j*.05),-.15,2.17+j*.09),bev=0) for i in range(3) for j in range(3-i)]
    d=grp(r,(8.35,5.75,0),(0,0,-pi/2)); box(d,(1.9,.85,.09),wd,(0,0,.84),bev=.02); [box(d,(.5,.75,.75),pan,(q*.66,0,.42),bev=.02) for q in(-1,1)]; box(d,(.85,.05,.6),pan,(0,-.3,.5),bev=0); [box(d,(.34,.03,.17),wd,(q*.66,.385,.2+i*.23),bev=0) for q in(-1,1) for i in range(3)]; box(d,(.9,.5,.012),mat('#2f6a4a',.8),(0,.05,.89),bev=0)
    cyl(d,.09,.03,brass(),(.7,-.05,.9),seg=14); tube(d,(.7,-.05,.9),(.7,-.05,1.2),.014,brass(),6); lathe(d,[(.05,.1),(.17,0),(.16,0),(.04,.09)],mat('#2f9e5a',.3,0,.8),(.7,-.05,1.17),seg=18); box(d,(.3,.22,.02),white(),(-.1,.05,.91),(0,0,.2),bev=0); box(d,(.3,.22,.02),white(),(.12,.0,.905),(0,0,-.15),bev=0)
    box(d,(.24,.2,.08),red(),(-.62,.0,.93),bev=.03); sweep(d,[(-.75,0,1.02),(-.62,0,1.05),(-.49,0,1.02)],[.045,.022,.045],red(),n=2,seg=8); [box(d,(.17,.09,.05),mat('#4fae5a',.6),(-.25+j*.02,-.25,.91+j*.05),bev=0) for j in range(4)]; minicone(d,(.4,-.22,.89),1.5,'#7a4326')
    ch=grp(r,(9.0,5.75,0)); ch.location=(9.12,5.75,0); cyl(ch,.3,.06,ds,(0,0,.1),seg=14); tube(ch,(0,0,.1),(0,0,.5),.04,st); box(ch,(.55,.6,.14),lthr(),(0,0,.56),bev=.06); box(ch,(.14,.62,.95),lthr(),(.26,0,1.1),(0,.08,0),bev=.06)
    m=grp(r,(9.5,5.75,1.98),(0,0,-pi/2)); box(m,(2.3,.05,1.2),wd,(0,0,0),bev=.02); box(m,(2.14,.06,1.04),mat('#9fd3e6',.8),bev=0); cyl(m,.47,.07,mat('#e8d6a8',.8),(0,0,0),UP,bev=0,seg=26); cyl(m,.42,.075,mat('#a8c878',.8),(0,0,0),UP,bev=0,seg=26); cyl(m,.12,.08,mat('#e8c8a0',.8),(0,0,0),UP,bev=0,seg=18); [torus(m,q,.008,white(),(0,-.042,0),UP,seg=24,rs=4) for q in(.13,.27,.38)]; [box(m,(.3,.01,.014),white(),(cos(a)*.27,-.04,sin(a)*.27),(0,-a,0),bev=0) for a in[i*pi/4+.2 for i in range(8)]]; [ball(m,.025,red(),q,u=8,v=6) for q in((-.2,-.05,.22),(.25,-.05,.1),(.1,-.05,-.3),(.75,-.05,.3))]; sweep(m,[(-.2,-.06,.22),(.25,-.06,.1),(.1,-.06,-.3)],.006,red(),n=1,seg=5); text(m,'UNSERE STADT',mat(INK,.7),.1,(-.0,-.035,.46),ext=.002)
    portrait(r,(3.35,Y-.14,1.75),(0,0,0),2.1); text(r,'PAPA',brass(),.12,(3.35,Y-.13,1.16),ext=.006); portrait(r,(4.6,Y-.13,1.85),(0,0,0),1.1,'#8a2a3a','#d89a6a',False)
    q=grp(r,(2.02,6.2,0),(0,0,pi/2)); box(q,(1.7,.6,.7),pan,(0,0,.4),bev=.02); [box(q,(.75,.03,.55),wd,(s*.4,-.31,.4),bev=.01) for s in(-1,1)]; box(q,(1.4,.45,.6),mat('#58c8e8',.1,0,.5),(0,0,1.07),bev=0); box(q,(1.46,.51,.07),INKM(),(0,0,.78),bev=0); box(q,(1.46,.51,.07),INKM(),(0,0,1.4),bev=0); [(ball(q,.065,mat(c,.4,0,.4),(x,-.23,z),(1.3,.3,1),u=10,v=6),prism(q,[(0,0),(s*.09,.06),(s*.09,-.06)],.02,mat(c,.4,0,.4),(x+s*.06,-.23,z),bev=0)) for x,z,c,s in((-.4,1.15,'#ff8a1c',1),(.1,1.0,'#ffd23b',-1),(.42,1.22,'#ff5a8a',1))]; [sweep(q,[(x,-.225,.82),(x+.05,-.225,1.0),(x-.02,-.225,1.15)],[.02,.015,.004],mat('#3fae5a',.5),n=2,seg=5) for x in(-.6,-.15,.6)]
    [ (box(r,(.55,.6,1.3),mat('#7a8a6a',.5),(x,7.9,.7),bev=.03),[box(r,(.45,.04,.33),mat('#8c9c7c',.5),(x,7.59,.3+i*.4),bev=.01) for i in range(3)],[box(r,(.16,.05,.03),st,(x,7.56,.34+i*.4),bev=0) for i in range(3)]) for x in(8.6,9.2)]; lathe(r,[(0,0),(.12,0),(.16,.22),(0,.22)],mat('#c8684e',.7),(8.9,7.9,1.36),seg=12); [sweep(r,[(8.9,7.9,1.55),(8.9+cos(a)*.18,7.9+sin(a)*.14,1.85),(8.9+cos(a)*.32,7.9+sin(a)*.2,1.75)],[.03,.06,.01],mat('#3f9e3c',.7),n=2,seg=5) for a in[i*1.05 for i in range(6)]]
    # ---- Mitte: Waffenwand
    v=grp(r,(0,GY+.42,0)); box(v,(3.2,.14,2.72),dk,(0,.08,1.37),bev=0); box(v,(2.7,.06,1.75),velv(),(0,-.02,1.5),bev=.01); [box(v,(.09,.12,1.85),brass(),(s*1.38,-.03,1.5),bev=.02) for s in(-1,1)]; [box(v,(2.85,.12,.09),brass(),(0,-.03,z),bev=.02) for z in(.6,2.4)]
    q0=kit.Q; kit.Q=.32
    for fn,x,z,sc,a in((rifle,-.35,2.05,1.0,0),(shotgun,-.75,1.62,1.05,0),(smg,.7,1.62,1.05,0),(launcher,-.72,1.12,1.05,0),(scoop,.35,1.14,1.3,0),(scoop,.35,.92,1.3,0)): fn(v,loc=(x,-.13,z),rot=(0,0,0),s=sc)
    kit.Q=q0
    box(v,(2.9,.3,.42),pan,(0,-.12,.25),bev=.02); [box(v,(.6,.02,.26),wd,(-1.05+i*.7,-.28,.25),bev=.01) for i in range(4)]; [cyl(v,.025,.04,brass(),(-1.05+i*.7,-.3,.25),UP,seg=8) for i in range(4)]; box(v,(2.4,.1,.05),warm(3),(0,-.18,2.55),bev=0)
    # ---- Werkstatt an der linken Wand (x -9.6)
    w=grp(r,(-9.05,-.6,0),(0,0,pi/2)); box(w,(4.4,.95,.1),wd,(0,0,.92),bev=.02); [box(w,(.12,.12,.88),ds,(x,y,.45),bev=0) for x in(-2.05,0,2.05) for y in(-.38,.38)]; box(w,(4.2,.8,.05),ds,(0,0,.3),bev=0)
    box(w,(4.3,.05,1.35),mat('#d8a868',.8),(0,.42,1.85),bev=0); box(w,(4.4,.08,.07),ds,(0,.42,2.55),bev=0)
    for i in range(6): x=-1.95+i*.3; l=.55-.045*i; sweep(w,[(x,.36,2.35),(x,.36,2.35-l)],.02,st,n=1,seg=6); torus(w,.05,.02,st,(x,.36,2.4),UP,seg=12,rs=5)
    for x,c in((.1,'#e8392c'),(.45,'#38a6d8'),(.8,'#ffb01f')): tube(w,(x,.36,2.1),(x,.36,1.75),.014,st,6); tube(w,(x,.36,2.38),(x,.36,2.1),.035,mat(c,.4),8)
    tube(w,(1.25,.36,2.35),(1.25,.36,1.7),.025,wd,8); box(w,(.32,.1,.13),ds,(1.25,.35,2.37),bev=.02); prism(w,[(0,0),(.75,.1),(.75,.18),(0,.26)],.02,st,(1.35,.36,1.55),bev=0); box(w,(.16,.05,.3),wd,(1.4,.36,1.68),bev=.02)
    box(w,(.3,.2,.12),ds,(-1.6,-.25,1.04),bev=.02); [box(w,(.08,.26,.14),st,(-1.6+s*.09,-.27,1.14),bev=.015) for s in(-1,1)]; tube(w,(-1.6,-.42,1.1),(-1.6,-.56,1.1),.02,st,6)
    g=grp(w,(-.55,-.02,.97)); motor_(g); pistol(w,loc=(.45,-.15,1.03),rot=(pi/2,0,.4),s=1.2); box(w,(.55,.28,.26),red(),(1.55,.05,1.1),bev=.03); tube(w,(1.35,.05,1.3),(1.75,.05,1.3),.018,st,6); [cyl(w,.09,.2,mat(c,.4),(x,.22,1.07),seg=12) for x,c in((.75,'#38a6d8'),(.98,'#ff6fa0'))]; [cyl(w,.13,.28,mat(c,.4),(x,-.05,.47),seg=14) for x,c in((-1.6,'#ffd23b'),(-1.25,'#4fae5a'),(-.9,'#e8392c'))]; crate_(w,(1.1,0,.33),0,(1.2,.6,.42),'TEILE')
    lp=grp(r,(-8.9,-.6,2.62)); box(lp,(.3,2.6,.08),ds,bev=.02); box(lp,(.2,2.5,.03),warm(3),(0,0,-.05),bev=0); [tube(lp,(0,y,.03),(0,y,3.2),.01,ds,5) for y in(-1.1,1.1)]
    [tire(r,(-8.75,-3.95,.2+i*.29),(0,0,i)) for i in range(4)]; tire(r,(-9.2,-4.95,.5),(0,pi/2-.2,0)); tire(r,(-8.85,-4.95,.5),(0,pi/2-.2,0))
    # Kran mit hängendem Motor
    box(r,(.3,11.6,.4),ye,(-5.6,-2.2,5.5),bev=.02); cr=grp(r,(-5.6,-1.6,5.2)); box(cr,(.7,.7,.35),ye,bev=.04); [box(cr,(.72,.1,.36),INKM(),(0,y,0),(0,0,0),bev=0) for y in(-.2,.1)]; [torus(cr,.05,.014,st,(0,0,-.25-i*.075),(pi/2,0,(i%2)*pi/2),s=(.7,1,1),seg=10,rs=5) for i in range(12)]; sweep(cr,[(0,0,-1.1),(.1,0,-1.22),(0,0,-1.33),(-.09,0,-1.24)],.03,ds,n=2,seg=6); g=grp(cr,(0,0,-1.95),s=1.25); motor_(g); [tube(cr,(0,0,-1.32),(x,0,-1.55),.012,st,5) for x in(-.3,.3)]
    # Vorne links: Kisten auf Palette, Zapfsäulen für Soße
    pl=grp(r,(-7.6,-7.15,0)); [box(pl,(2.4,.2,.05),wood2(),(0,-.6+i*.3,.16),bev=0) for i in range(5)]; [box(pl,(.12,1.4,.1),wood2(),(x,0,.09),bev=0) for x in(-1.1,0,1.1)]
    for x,y,z,a,t in((-.7,.25,.19,.05,'WAFFELN'),(.45,.2,.19,-.06,'BECHER'),(-.55,-.35,.19,0,'KAKAO'),(.6,-.35,.19,.04,'WAFFELN'),(-.1,.2,.71,.12,'NICHT ÖFFNEN')): crate_(pl,(x,y,z),a,(1.0,.55,.5),t)
    for i,(c,t) in enumerate((('#ff5a8a','ERDBEER'),('#7a4326','SCHOKO'),('#ffd23b','VANILLE'))): b=grp(r,(-4.95+i*.78,-7.7,0),(0,0,pi)); cyl(b,.34,1.0,mat(c,.4),(0,0,.55),bev=.03,seg=20); [torus(b,.345,.02,st,(0,0,z),seg=20,rs=5) for z in(.35,.75)]; text(b,t,white() if i<2 else mat(INK,.5),.13,(0,-.35,.55),ext=.012); cyl(b,.05,.05,st,(.12,0,1.07),seg=8)
    # Schaltkasten mit Falle neben dem Tor
    b=grp(r,(3.3,-Y+.12,1.55),(0,0,pi)); box(b,(.85,.2,1.05),ye,bev=.03); [box(b,(.2,.21,.12),INKM(),(-.33+i*.22,0,.48),(0,.5,0),bev=0) for i in range(4)]; box(b,(.16,.06,.5),ds,(0,-.11,-.05),bev=0); tube(b,(0,-.13,-.05),(0,-.34,.18),.025,st,8); ball(b,.075,red(),(0,-.35,.2),u=12,v=8); text(b,'FALLE',mat('#e8202c',.5),.19,(0,-.11,-.4),ext=.006); ball(b,.05,mat('#ff3020',.3,0,4),(.3,-.11,.2),u=10,v=6); ball(b,.05,mat('#5aff5a',.3,0,3),(-.3,-.11,.2),u=10,v=6); tube(b,(.3,0,.5),(.3,0,4.2),.03,ds,8)
    # Vorne rechts: Plantisch mit Modell der Stadt, Stühle, Hängelampe
    p=grp(r,(6.1,-5.5,0)); cyl(p,1.15,.1,wd,(0,0,.86),bev=.03,seg=30); cyl(p,1.0,.02,mat('#2f6a4a',.8),(0,0,.915),bev=0,seg=30); cyl(p,.12,.8,ds,(0,0,.45),seg=12); cyl(p,.5,.08,ds,(0,0,.09),seg=18)
    cyl(p,.62,.03,mat('#9fd3e6',.5),(0,0,.93),bev=0,seg=24); cyl(p,.54,.05,mat('#a8c878',.8),(0,0,.94),bev=0,seg=24); R=random.Random(5)
    for i in range(26): a=i*2.4; q=.09+.4*((i*7)%26)/26; box(p,(.07,.07,.05+R.random()*.13),mat(['#ff9e80','#ffd27a','#8fd6c4','#fff0cf','#d8553a'][i%5],.7),(cos(a)*q,sin(a)*q,1.0),(0,0,a),bev=0)
    [ (cyl(p,.035,.05,mat(c,.4),(x,y,.95),seg=8)) for x,y,c in((.75,.2,'#e8391c'),(.7,-.35,'#6a45c8'),(-.72,.3,'#f2c21a'),(-.6,-.55,'#35b84a'))]; [box(p,(.2,.12,.01),white(),(x,y,.93),(0,0,a),bev=0) for x,y,a in((.05,.8,.3),(-.25,-.82,-.2),(.4,-.78,.5))]
    for a in(.3,1.9,3.5,5.0): s=grp(p,(cos(a)*1.45,sin(a)*1.45,0),(0,0,a)); box(s,(.45,.45,.08),lthr(),(0,0,.5),bev=.03); [box(s,(.05,.05,.48),pan,(x,y,.25),bev=0) for x in(-.18,.18) for y in(-.18,.18)]; box(s,(.06,.45,.5),pan,(.21,0,.85),(0,.12,0),bev=.02)
    tube(r,(6.1,-5.5,3.05),(6.1,-5.5,6.2),.015,INKM(),5); lathe(r,[(.1,.35),(.55,0),(.52,0),(.08,.3)],mat('#2f9e5a',.35),(6.1,-5.5,2.75),seg=24); ball(r,.14,warm(3.5),(6.1,-5.5,2.85),u=12,v=8)
    # Rechte Wand: Fässer unter der Lampe, Uhr, Dart, Plakate, Automat
    a=grp(r,(9.05,-5.6,0),(0,0,-pi/2)); box(a,(1.2,.95,2.1),red(),(0,0,1.1),bev=.07); box(a,(.75,.04,1.35),mat('#bfeaff',.2,0,.9),(-.13,-.48,1.25),bev=0); [cyl(a,.055,.15,mat(CS[(i+j)%6],.35),(-.42+i*.145,-.51,.75+j*.27),seg=8) for i in range(5) for j in range(5)]; box(a,(.7,.03,.18),white(),(0,-.49,2.0),bev=.01); text(a,'LIMO',red(),.17,(0,-.51,2.0),ext=.006); box(a,(.16,.05,.3),INKM(),(.42,-.48,1.3),bev=0); box(a,(.6,.05,.18),INKM(),(-.1,-.48,.35),bev=.01)
    crate_(r,(9.0,-7.6,F),.08,(1.0,.9,.7),'WAFFELN'); crate_(r,(7.95,-7.75,F),-.1,(.9,.7,.6),'EIS'); crate_(r,(8.9,-7.6,F+.72),-.12,(.8,.7,.5),'PSST!')
    q=grp(r,(X-.06,-2.0,3.1),(0,0,-pi/2)); cyl(q,.55,.08,wd,(0,0,0),UP,seg=28); [cyl(q,rr,.09+.004*i,mat(c,.7),(0,0,0),UP,bev=0,seg=28) for i,(rr,c) in enumerate(((.46,INK),(.4,'#f3e4c8'),(.27,'#e8392c'),(.15,'#f3e4c8'),(.06,'#e8392c')))]; [tube(q,(x,-.05,z),(x+.02,-.25,z+.02),.01,mat(c,.4),5) for x,z,c in((.05,.02,'#38a6d8'),(-.12,.2,'#ffd23b'),(.24,-.1,'#38a6d8'))]
    c=grp(r,(-4.6,-Y+.08,3.05),(0,0,pi)); cyl(c,.5,.1,INKM(),(0,0,0),UP,seg=26); cyl(c,.44,.12,white(),(0,0,0),UP,bev=0,seg=26); box(c,(.04,.03,.34),INKM(),(0,-.07,.15),bev=0); box(c,(.24,.03,.04),red(),(.1,-.07,0),bev=0); [box(c,(.03,.03,.07),INKM(),(sin(i*pi/6)*.38,-.06,cos(i*pi/6)*.38),(0,i*pi/6,0),bev=0) for i in range(12)]
    for x,y,rz,t1,t2,co in((-X+.06,-6.1,pi/2,'VERTRAU','NIEMANDEM','#38a6d8'),(5.4,-Y+.06,pi,'ERST EIS,','DANN PREIS','#ff6fa0'),(-7.9,-Y+.06,pi,'KEIN EIS','FÜR POLIZEI','#ffb01f')): f=frame(r,1.35,1.75,INKM(),(x,y,2.5),(0,0,rz),pic=mat(co,.8),t=.05); text(f,t1,mat(W8,.6),.21,(0,-.02,.7),ext=.006); text(f,t2,mat(W8,.6),.19,(0,-.02,-.72),ext=.006); minicone(grp(f,(0,-.03,-.52),s=(1,.3,1)),(0,0,0),4.6,['#8fe8b8','#ffd23b','#ff8fb0'][int(abs(x))%3])
    # Hängelampen, Lichterketten
    for x,y in((2.7,-5.0),(0,-.8),(-6.8,-5.6),(6.4,.4)): tube(r,(x,y,4.75),(x,y,6.2),.015,INKM(),5); lathe(r,[(.09,.4),(.5,0),(.46,0),(.07,.34)],TM(),(x,y,4.4),seg=22); ball(r,.15,warm(4),(x,y,4.5),u=12,v=8)
    bulbs(r,(-9.4,-6.2,5.6),(9.4,-3.1,5.6),22,.5,.055); bulbs(r,(9.4,-6.2,5.6),(-9.4,-.05,5.6),24,.6,.055)
    # ---- Oben auf der Galerie: Lounge
    Z=GZ+.01; slab(r,5.2,2.9,velv(),(-4.6,6.4,Z+.005),.02); slab(r,4.8,2.5,mat('#e8c98a',.8),(-4.6,6.4,Z+.01),.02); slab(r,4.5,2.2,velv(),(-4.6,6.4,Z+.015),.02)
    o=grp(r,(-4.6,7.55,Z)); box(o,(3.4,.95,.4),lthr(),(0,0,.28),bev=.1); box(o,(3.4,.3,.95),lthr(),(0,.4,.55),bev=.12); [box(o,(.35,1.0,.68),lthr(),(s*1.7,0,.38),bev=.12) for s in(-1,1)]; [box(o,(1.45,.75,.18),mat('#a33a33',.5),(s*.74,-.08,.53),bev=.07) for s in(-1,1)]; [box(o,(.45,.16,.42),mat(c,.7),(x,.14,.8),(.25,0,a),bev=.07) for x,c,a in((-1.2,'#ffd23b',.2),(1.15,'#38a6d8',-.2))]
    t=grp(r,(-4.6,6.05,Z)); box(t,(1.6,.75,.07),wd,(0,0,.45),bev=.02); [tube(t,(x,y,0),(x*.9,y*.9,.45),.03,brass(),6) for x in(-.7,.7) for y in(-.3,.3)]; lathe(t,[(0,0),(.12,0),(.03,.04),(.03,.12),(.14,.22),(.16,.26),(0,.25)],mat('#cfeaf4',.1),(-.3,0,.485),seg=16); [ball(t,.075,mat(c,.45),(-.3+x,y,.76),u=12,v=8) for x,y,c in((-.07,0,'#ff8fb0'),(.07,0,W8),(0,.02,'#7a4326'))]; [box(t,(.09,.13,.008),white() if i%2 else red(),(.25+i*.07,.05*(i%3-1),.49),(0,0,i),bev=0) for i in range(5)]; box(t,(.22,.14,.06),mat('#4fae5a',.6),(.6,.15,.515),bev=0)
    a=grp(r,(-2.35,6.15,Z),(0,0,-pi/2-.25)); box(a,(.95,.9,.4),lthr(),(0,0,.28),bev=.1); box(a,(.95,.28,.95),lthr(),(0,.38,.6),bev=.12); [box(a,(.26,.9,.62),lthr(),(s*.42,0,.36),bev=.1) for s in(-1,1)]
    j=grp(r,(-9.0,7.55,Z),(0,0,.6)); prism(j,[(-.5,0),(.5,0),(.5,1.15),(.34,1.5),(0,1.65),(-.34,1.5),(-.5,1.15)],.55,TM(),bev=.05); prism(j,[(-.36,.75),(.36,.75),(.36,1.15),(.24,1.36),(0,1.47),(-.24,1.36),(-.36,1.15)],.03,warm(1.8),(0,-.29,0),bev=0); torus(j,.4,.05,mat('#ff5ad0',.3,0,2.5),(0,-.28,1.1),UP,a0=0,a1=pi,seg=16,rs=6); [box(j,(.08,.05,.95),mat(c,.3,0,2),(s*.42,-.28,.6),bev=.02) for s,c in((-1,'#38c6ff'),(1,'#7be04a'))]; box(j,(.6,.04,.4),brass(),(0,-.28,.38),bev=.02); [box(j,(.5,.05,.02),INKM(),(0,-.29,.25+i*.09),bev=0) for i in range(4)]; text(j,'HITS',mat(INK,.4),.17,(0,-.31,1.0),ext=.006)
    b=grp(r,(3.6,6.2,Z)); box(b,(2.7,1.5,.2),wd,(0,0,.82),bev=.05); box(b,(2.4,1.2,.03),mat('#2f8f5a',.9),(0,0,.925),bev=0); [box(b,(2.7 if s else 2.7,.13,.1),pan,(0,q*.68,.95),bev=.03) for q in(-1,1) for s in(1,)]; [box(b,(.13,1.3,.1),pan,(q*1.28,0,.95),bev=.03) for q in(-1,1)]; [lathe(b,[(.06,0),(.12,.35),(.1,.75)],pan,(x,y,0),seg=10) for x in(-1.1,1.1) for y in(-.5,.5)]; [cyl(b,.075,.02,INKM(),(x,y,.945),seg=10) for x in(-1.18,0,1.18) for y in(-.58,.58)]
    k=0
    for i in range(4):
        for n in range(i+1): ball(b,.045,mat((CS+['#e8392c',INK,'#fff06a','#2f8f7a'])[k],.15),(.55+i*.085,-.048*i+n*.096,.985),u=10,v=6); k+=1
    ball(b,.045,white(),(-.7,.1,.985),u=10,v=6); sweep(b,[(-.8,.12,.99),(-2.0,.3,1.12)],[.01,.022],wd,n=1,seg=6)
    tube(r,(3.6,6.2,Z+2.35),(3.6,6.2,6.3),.012,INKM(),5); box(r,(1.7,.4,.18),mat('#2f9e5a',.4),(3.6,6.2,Z+2.28),bev=.06); box(r,(1.5,.28,.03),warm(3),(3.6,6.2,Z+2.18),bev=0)
    fr=grp(r,(.2,8.0,Z)); box(fr,(1.6,.6,1.05),pan,(0,0,.53),bev=.03); box(fr,(1.7,.7,.06),brass(),(0,0,1.08),bev=.02); [cyl(fr,.05,.3,mat(c,.15),(x,.05,1.26),seg=10) for x,c in((-.6,'#4fae5a'),(-.45,'#c8902a'),(-.3,'#a03a5a'),(.55,'#38a6d8'))]; [cyl(fr,.02,.1,mat(c,.2),(x,.05,1.45),seg=8) for x,c in((-.6,'#4fae5a'),(-.45,'#c8902a'),(-.3,'#a03a5a'),(.55,'#38a6d8'))]; lathe(fr,[(0,0),(.1,0),(.13,.12),(0,.12)],st,(.15,0,1.11),seg=12); text(fr,'BAR',mat('#ff5ad0',.4,0,3),.45,(0,.27,2.05),ext=.015)
    portrait(r,(-4.6,Y-.08,Z+1.75),(0,0,0),2.6); portrait(r,(-6.4,Y-.08,Z+1.55),(0,0,0),1.5,'#2f5a8a','#c98a5a'); portrait(r,(-2.8,Y-.08,Z+1.55),(0,0,0),1.5,'#6a3a7a','#f2c39a',False)
    l=grp(r,(-6.95,7.85,Z)); cyl(l,.18,.04,brass(),(0,0,.02),seg=14); tube(l,(0,0,0),(0,0,1.45),.02,brass(),6); lathe(l,[(.16,.3),(.27,0),(.26,0),(.15,.28)],mat('#ffe0a0',.6,0,1.6),(0,0,1.4),seg=16)
    pf=grp(r,(6.5,7.8,Z)); lathe(pf,[(0,0),(.24,0),(.32,.5),(.28,.5),(0,.42)],TM(),seg=16); [sweep(pf,[(0,0,.45),(cos(a)*.35,sin(a)*.35,1.15),(cos(a)*.7,sin(a)*.6,.95)],[.03,.1,.01],mat('#3f9e3c',.7),n=3,seg=5) for a in[i*.9 for i in range(7)]]
    f=frame(r,2.6,1.3,brass(),(3.6,Y-.05,Z+1.7),pic=stripes('#ffb87a','#ff8a5a',3,.5,2,'Object'),t=.07); ball(f,.28,warm(1.5),(.5,-.02,.05),(1,.1,1),u=18,v=10); box(f,(2.55,.03,.4),mat('#2f7f9a',.6),(0,-.01,-.44),bev=0); prism(f,[(-1.2,0),(-.9,.45),(-.6,.1),(-.3,.6),(.1,0)],.03,mat('#8a4a6a',.7),(0,-.015,-.25),bev=0)
def motor_(r):
    box(r,(.6,.45,.3),steel(),(0,0,.15),bev=.05); box(r,(.4,.4,.18),mat('#d5180c',.3),(0,0,.36),bev=.04); [sweep(r,[(-.2+i*.2,y*.22,.2),(-.2+i*.2,y*.36,.28),(-.26+i*.2,y*.4,.5)],.04,dsteel(),n=2,seg=8) for y in(-1,1) for i in range(3)]; cyl(r,.14,.12,brass(),(.02,0,.48),seg=14)
