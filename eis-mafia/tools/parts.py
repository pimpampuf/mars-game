from kit import *
import kit
CREAM='#fff1d6'; INK='#1b1420'
FAM=dict(
 chili=dict(name='DIE SCHARFEN',main='#e8391c',dark='#7d150f',line='#ff9a3c',shirt='#ffe9c9',tie='#ff8a00',ice='#ff3d0a',skin='#e9a27c',hair='#3a1410'),
 ink=dict(name='TIEFSEE-BANDE',main='#3a2466',dark='#1c1236',line='#a07be8',shirt='#cfd6ff',tie='#c04de0',ice='#2a1450',skin='#9a87d8',hair='#241244'),
 cheese=dict(name='KÄSEBARONE',main='#f2c21a',dark='#8a5c0c',line='#fff0a0',shirt='#fffbe8',tie='#6aa32a',ice='#f7d42c',skin='#f2c39a',hair='#c98a2a'),
 atom=dict(name='DIE STRAHLENDEN',main='#2f9e3f',dark='#123d22',line='#b8ff4a',shirt='#e6ffe0',tie='#b8ff2a',ice='#7dff2a',skin='#d9b592',hair='#e8ffe0'),
 gold=dict(name='GOLDJUNGS',main='#7a4526',dark='#2e1a10',line='#f0b93a',shirt='#fff3d0',tie='#f0b020',ice='#8a5230',skin='#eab58c',hair='#2a1a12'),
 uni=dict(name='EINHÖRNER',main='#ff5cb4',dark='#8a1f6c',line='#ffd0f0',shirt='#fff6ff',tie='#7ae0ff',ice='#ff8fd0',skin='#ffd9c8',hair='#b46cff'),
 mint=dict(name='HERINGE',main='#12a7a5',dark='#0b4a52',line='#c8fff4',shirt='#ffffff',tie='#ff5a4a',ice='#5ff0e4',skin='#e8b08c',hair='#e07a2a'),
 soap=dict(name='SAUBERMÄNNER',main='#2468dc',dark='#10265c',line='#a8d4ff',shirt='#ffffff',tie='#ffffff',ice='#5a9cff',skin='#f0c0a0',hair='#e8ecf4'))
S_='#ffffff'
steel=lambda:mat('#aab2bd',.28,.9); dsteel=lambda:mat('#4a505c',.35,.85); brass=lambda:mat('#d9a441',.25,.9); rub=lambda:mat('#23222a',.7); tape=lambda:mat('#c9c4b4',.5)
rust=lambda:noisy('#8a4a2a','#6d6a6c',14,.6); wood=lambda:noisy('#9a5a2c','#8d5127',3,.55); ice=lambda:mat('#a9e6ff',.08,0,0,.55,.5)
def signature(p,fam,r,loc=(0,0,0)):
    """Kugel der Signature-Sorte, Radius r"""
    f=FAM[fam]; g=grp(p,loc,s=r)
    if fam=='chili':
        ball(g,1,mat('#ff4a10',.25,0,.35,0,.6)); 
        for a,b,s in ((.3,.6,.22),(1.4,.2,.28),(2.7,.7,.2),(4,.3,.25),(5.2,.65,.24),(3.3,1.2,.2),(.2,1.25,.24)): ball(g,s,mat('#ffb01f',.2,0,1.5),(cos(a)*cos(b)*.9,sin(a)*cos(b)*.9,sin(b)*.9))
        sweep(g,[(0,0,.9),(.15,0,1.3),(.5,0,1.65),(.95,0,1.75)],[.3,.32,.2,.01],mat('#c9130c',.2,0,0,0,1)); sweep(g,[(0,0,.95),(-.08,0,.7)],[.33,.2],mat('#3f8a2a'))
        sweep(g,[(-.1,0,1.05),(-.15,0,1.35),(-.35,0,1.5)],[.09,.07,.06],mat('#3f8a2a'))
    elif fam=='ink':
        ball(g,1,mat('#2b1356',.12,0,0,0,1))
        for a,h in ((.6,1.5),(2.3,1.15),(4.4,1.8)):
            c,s=cos(a),sin(a); sweep(g,[(c*.5,s*.5,.6),(c*.75,s*.75,h*.75),(c*.55,s*.55,h),(c*.95,s*.95,h+.35),(c*1.25,s*1.25,h+.1)],[.3,.25,.18,.12,.04],mat('#8d55e0',.25,0,0,0,.8))
            for t in range(4): ball(g,.08,mat('#f0b8ff',.4),(c*(.95+.02*t),s*(.95+.02*t),.75+t*(h-.7)*.2),(1,1,1))
        for x in (-.32,.32): ball(g,.25,mat('#ffffff',.2),(x,-.86,.25)); ball(g,.13,mat(INK,.1),(x,-1.07,.25))
    elif fam=='cheese':
        ball(g,1,mat('#f6c81e',.4,0,0,0,.2))
        for a,b,s in ((4.4,.3,.3),(5.3,.75,.22),(3.6,.75,.24),(5.6,.05,.25),(3.1,.1,.28),(.8,.5,.3),(2,.4,.25),(4.9,-.3,.2)): ball(g,s,mat('#bd8410',.6),(cos(a)*cos(b)*.88,sin(a)*cos(b)*.88,sin(b)*.88))
        prism(g,[(-.6,0),(.75,0),(-.6,.62)],.55,mat('#ffd93b',.4),(0,0,.85),(0,0,.3),bev=.05)
        for x,z in ((-.3,1.1),(.12,1.02)): ball(g,.12,mat('#bd8410',.6),(x,-.27,z))
        for a,h in ((1,1.8),(3,2.1),(5,1.6)): ball(g,.22,mat('#a6d43a',.9,0,.25),(cos(a)*.9,sin(a)*.7,h),(1.4,1,.8))
    elif fam=='gold':
        noisy_=noisy('#5a3018','#7a4526',9,.75); ball(g,1,noisy_)
        R=random.Random(4)
        for i in range(14): a=R.uniform(0,6.28); b=R.uniform(-.5,1.5); d=V((cos(a)*cos(b),sin(a)*cos(b),sin(b))); ball(g,R.uniform(.07,.17),brass(),d*.98,(1,1,.6))
        for i in range(3): prism(g,[(-.42,0),(.42,0),(.3,.26),(-.3,.26)],.42,mat('#ffcb3a',.18,.95),((i-1)*.2,(i-1)*.1,1.0+i*.24),(0,(i-1)*.12,i*.9),bev=.05)
    elif fam=='uni':
        for i,c in enumerate(('#ff5a7a','#ffb03a','#fff06a','#7aff9a','#6ac8ff','#c08aff')):
            z=-.8+i*.32; r=math.sqrt(max(.08,1-z*z)); torus(g,r*.78,.3,mat(c,.25,0,.15,0,.6),(0,0,z))
        ball(g,.8,mat('#ffd0f0',.3)); 
        sweep(g,[(0,0,.85),(.1,0,1.6),(.05,0,2.5)],[.3,.18,.01],stripes('#fff6d8','#ffd23a',9,.35)); 
        for a in (.4,1.7,2.9,4.1,5.3): sweep(g,[(cos(a)*.8,sin(a)*.8,.4),(cos(a)*1.15,sin(a)*1.15,-.1),(cos(a)*1.0,sin(a)*1.0,-.75)],[.2,.17,.12],mat(('#ff8fd0','#8ae8ff','#fff06a','#b88aff','#8affb0')[int(a)%5],.2,0,.1,0,.8))
        for sx in(-1,1): ball(g,.24,mat(S_,.2),(sx*.34,-.85,.3)); ball(g,.12,mat(INK,.1),(sx*.34,-1.05,.3))
    elif fam=='mint':
        ball(g,1,mat('#5ff0e4',.2,0,.25,0,.6))
        for a in range(6): c,s=cos(a*1.047),sin(a*1.047); sweep(g,[(c*.25,s*.25,1.0),(c*.85,s*.85,.62),(c*1.04,s*1.04,-.1)],[.09,.13,.05],mat('#ff4a5a' if a%2 else '#ffffff',.25))
        f_=grp(g,(0,0,1.0),(0,-.25,.35)); m=mat('#a8c4d8',.2,.6); ball(f_,.42,m,(0,0,.75),(.55,.8,1.9)); prism(f_,[(-.1,0),(.1,0),(.42,.6),(0,.42),(-.42,.6)],.12,mat('#6f93b0',.3,.4),(0,0,1.4),(0,0,pi/2),bev=.03)
        for sy in(-1,1): ball(f_,.12,mat(S_,.2),(.2,sy*.2,.3)); ball(f_,.06,mat(INK,.1),(.28,sy*.22,.29))
    elif fam=='soap':
        ball(g,1,mat('#3a72ee',.3,0,.15,0,.6)); R=random.Random(8)
        for i in range(14): a=R.uniform(0,6.28); b=R.uniform(-.4,1.5); d=V((cos(a)*cos(b),sin(a)*cos(b),sin(b))); ball(g,R.uniform(.06,.12),mat(('#ffffff','#a8d4ff','#1c3fa8')[i%3],.4),d*.97)
        for a,z,r in((0,1.05,.42),(2.1,1.0,.36),(4.2,1.02,.4),(1,1.5,.32),(3.4,1.45,.27),(5,1.75,.2)): ball(g,r,mat('#f4fbff',.12,0,.2,0,1),(cos(a)*.42,sin(a)*.42,z))
    else:
        ball(g,1,mat('#6dff1e',.25,0,1.1,0,.6))
        for t in ((0,0,0),(0,1.05,0),(0,-1.05,0)): torus(g,1.45,.05,mat('#d8ffb0',.3,0,1.5),(0,0,0),(1.2+t[1],t[1]*.5,0))
        sweep(g,[(0,0,.9),(.05,0,1.5)],.07,mat('#2a7a2a'))
        for a in range(5): ball(g,.3,mat('#2fae3a',.5),(cos(a*1.257)*.33,sin(a*1.257)*.33,1.45),(1,.45,.16),(0,-.3,a*1.257))
    return g
def cone(p,fam,h,loc=(0,0,0),rot=(0,0,0)):
    g=grp(p,loc,rot,h); lathe(g,[(0,0),(.05,.0),(.3,.95),(.33,.97),(.33,1.05),(.28,1.06),(0,1.0)],waffle(10,5)); signature(g,fam,.36,(0,0,1.2)); return g
# ---------- Waffen: Lauf nach +x, Griff bei (0,0,0)
def grip(g,x=0,z=0,s=1): 
    prism(g,[(x-.055*s,z),(x+.055*s,z),(x+.015*s,z-.2*s),(x-.095*s,z-.2*s)],.07*s,waffle(26,1,'Object'),bev=.018)
    torus(g,.045*s,.009*s,dsteel(),(x+.1*s,0,z-.035*s),(pi/2,0,0))
def tapes(g,x,r,w=.05): cyl(g,r,w,tape(),(x,0,0),(0,pi/2,0),bev=.005)
def pistol(p,**k):
    g=grp(p,**k); grip(g); box(g,(.26,.075,.085),dsteel(),(.07,0,.04),bev=.02); sweep(g,[(.18,0,.05),(.4,0,.05)],.03,rust()); torus(g,.032,.01,brass(),(.4,0,.05),(0,pi/2,0))
    tp=grp(g,(.26,0,.05)); tapes(tp,0,.037)
    lathe(g,[(.05,0),(.075,.02),(.08,.13),(.055,.16)],mat('#ffffff',.03,0,0,.95),(.06,0,.08)); cyl(g,.06,.035,mat('#e8391c',.4),(.06,0,.25))
    R=random.Random(4)
    for i in range(int(110*min(1,kit.Q))):
        a=R.random()*6.28; r=.066*R.random()**.5; sweep(g,[(-.011,0,0),(.011,0,0)],.0052,mat(R.choice(['#ff4f8b','#ffd23b','#38c6ff','#7be04a','#ffffff','#ff7a1c']),.4),(.06+r*cos(a),r*sin(a),.095+R.random()*.1),(R.random()*3,R.random()*3,R.random()*3),seg=6,n=1)
    return g
def shotgun(p,**k):
    g=grp(p,**k); grip(g)
    prism(g,[(-.05,.09),(-.05,0),(-.4,-.13),(-.43,.04),(-.2,.075)],.075,wood(),bev=.025); box(g,(.2,.11,.11),dsteel(),(.04,0,.045),bev=.025)
    for y in (-.043,.043): lathe(g,[(.03,0),(.036,.3),(.055,.5),(.06,.5),(.06,.53),(.042,.53),(.03,.3)],waffle(8,9),(.13,y,.06),(0,pi/2,0)); 
    box(g,(.17,.13,.06),wood(),(.3,0,.0),bev=.028)
    for x in (.18,.46): box(g,(.03,.16 if x<.3 else .2,.1 if x<.3 else .125),brass(),(x,0,.06),bev=.02)
    for z in (0,.02): sweep(g,[(-.05,.0,.1),(-.1,0,.13),(-.13,0,.12)],.012,steel())
    return g
def smg(p,**k):
    g=grp(p,**k); grip(g); box(g,(.42,.13,.15),mat('#f4ead8',.3,0,0,0,.6),(.08,0,.08),bev=.04); box(g,(.425,.135,.03),mat('#ff6fa0',.3),(.08,0,.05),bev=.012)
    cyl(g,.105,.1,steel(),(.17,0,-.08),(pi/2,0,0)); cyl(g,.07,.115,mat('#ff6fa0',.3),(.17,0,-.08),(pi/2,0,0))
    cyl(g,.05,.12,steel(),(.34,0,.08),(0,pi/2,0)); lathe(g,[(.045,0),(.05,.04),(.024,.13),(.018,.13)],steel(),(.39,0,.08),(0,pi/2,0),seg=10)
    swirl(g,.05,.1,mat('#fff6e6',.3,0,0,0,.4),(.52,0,.08),rot=(0,pi/2,0)); sweep(g,[(.0,0,.155),(-.02,0,.25)],.012,steel()); ball(g,.03,mat('#1b1420',.2),(-.02,0,.26))
    sweep(g,[(-.12,-.05,.1),(-.2,-.1,.17),(-.05,-.13,.22),(.12,-.1,.16),(.2,-.06,.12)],.017,mat('#38c6ff',.3)); 
    sweep(g,[(-.12,0,.11),(-.36,0,.09),(-.38,0,-.06)],.017,dsteel()); 
    for i in range(4): box(g,(.02,.14,.05),INKM(),(-.02+i*.045,0,.1),bev=.004)
    return g
INKM=lambda:mat(INK,.4)
def rifle(p,**k):
    g=grp(p,**k); grip(g); prism(g,[(-.05,.1),(-.05,-.01),(-.42,-.15),(-.47,.05),(-.2,.09)],.075,wood(),bev=.025); box(g,(.5,.085,.1),wood(),(.18,0,.035),bev=.03); box(g,(.24,.09,.06),steel(),(.05,0,.09),bev=.02)
    lathe(g,[(.045,0),(.05,.1),(.036,.2),(.042,.32),(.026,.5),(.03,.6),(.012,.8),(0,.95)],ice(),(.3,0,.09),(0,pi/2,0),sm=3,seg=9,ang=25)
    for x in (.22,.4): cyl(g,.056,.035,tape(),(x,0,.08),(0,pi/2,0),bev=.006)
    for i,(x,l) in enumerate(((.5,.09),(.58,.14),(.66,.08),(.74,.05))): lathe(g,[(.014,0),(.009,-l*.5),(0,-l)],ice(),(x,0,.06),seg=7)
    cyl(g,.04,.22,mat('#38c6ff',.3,.3),(.06,0,.18),(0,pi/2,0)); cyl(g,.05,.05,dsteel(),(.18,0,.18),(0,pi/2,0)); cyl(g,.038,.055,mat('#ff5a7a',.05,0,.4),(.18,0,.18),(0,pi/2,0)); cyl(g,.045,.04,dsteel(),(-.05,0,.18),(0,pi/2,0))
    for x in (0,.12): box(g,(.03,.05,.06),dsteel(),(x,0,.135),bev=.008)
    sweep(g,[(-.02,-.05,.09),(-.03,-.12,.08)],.011,steel()); ball(g,.022,steel(),(-.03,-.13,.08)); return g
def launcher(p,**k):
    g=grp(p,**k); grip(g); box(g,(.5,.1,.08),dsteel(),(.05,0,.03),bev=.025); cyl(g,.13,.2,steel(),(.1,0,.12),(0,pi/2,0),bev=.02)
    for i,c in enumerate(('#ff7fae','#8fe8b8','#fff0b8','#8a4f2c','#ff7fae','#8fe8b8')): a=i*pi/3; ball(g,.052,mat(c,.45),(.2,cos(a)*.08,.12+sin(a)*.08))
    lathe(g,[(.07,0),(.075,.25),(.12,.4),(.135,.4),(.135,.43),(.1,.43),(.06,.25)],mat('#ff9a3c',.3,.2),(.2,0,.17),(0,pi/2,0)); ball(g,.085,mat('#ff7fae',.45),(.56,0,.17))
    prism(g,[(-.15,.09),(-.15,-.01),(-.42,-.1),(-.44,.07)],.09,wood(),bev=.03); box(g,(.05,.05,.12),wood(),(.36,0,.02),bev=.02)
    for x in (.27,.45): cyl(g,.09 if x<.4 else .085,.03,tape(),(x,0,.17),(0,pi/2,0)); 
    return g
def scoop(p,**k):
    g=grp(p,**k); sweep(g,[(-.12,0,0),(0,0,0),(.12,0,0)],[.03,.036,.028],mat('#ff6fa0',.35,0,0,0,.5)); sweep(g,[(.12,0,0),(.32,0,0)],.016,steel()); lathe(g,[(0,-.1),(.06,-.085),(.1,-.03),(.108,.0),(.098,.0),(.05,-.07),(0,-.085)],steel(),(.41,0,.02)); ball(g,.085,mat('#8fe8b8',.5),(.41,0,.035)); return g
def bomb(p,**k):
    g=grp(p,**k); 
    for i in range(3): a=i*2.094; c=('#ff4f8b','#38c6ff','#ffb01f')[i]; lathe(g,[(0,0),(.045,0),(.05,.01),(.05,.15),(.02,.21),(.02,.24),(0,.24)],mat(c,.05,0,.1,.35),(cos(a)*.056,sin(a)*.056,0)); cyl(g,.025,.025,mat('#ffffff',.3),(cos(a)*.056,sin(a)*.056,.25))
    cyl(g,.112,.05,tape(),(0,0,.085)); box(g,(.1,.04,.07),INKM(),(0,-.115,.09),bev=.01); text(g,'0:03',mat('#ff3020',.4,0,3),.035,(0,-.137,.09),ext=.002)
    sweep(g,[(0,0,.2),(.02,0,.31),(.07,0,.34)],.008,wood()); ball(g,.022,mat('#ffd040',.4,0,6),(.075,0,.345)); return g
def cannon(p,yaw=0,pitch=0,**k):
    """Sahnekanone, drehbar, Rohr nach +x"""
    b=grp(p,**k); cyl(b,.34,.12,dsteel(),(0,0,.06),bev=.03); 
    for a in range(8): ball(b,.025,steel(),(cos(a*pi/4)*.29,sin(a*pi/4)*.29,.12))
    g=grp(b,(0,0,.4),(0,-pitch,yaw)); 
    for y in (-.2,.2): box(g,(.18,.05,.42),dsteel(),(0,y,-.12),bev=.02)
    lathe(g,[(0,-.42),(.1,-.42),(.17,-.36),(.17,.2),(.12,.28),(.11,.62),(.16,.64),(.16,.7),(.1,.7),(.09,.6)],steel(),rot=(0,pi/2,0)); cyl(g,.175,.12,mat('#ff6fa0',.3),(-.02,0,0),(0,pi/2,0))
    lathe(g,[(.13,0),(.14,.05),(.05,.24),(.035,.24)],brass(),(.7,0,0),(0,pi/2,0),seg=12); swirl(g,.07,.13,mat('#fffaf0',.3),(.92,0,0),rot=(0,pi/2,0))
    lathe(g,[(0,0),(.14,0),(.15,.02),(.15,.3),(.0,.36)],mat('#fff6e6',.25,0,0,0,.6),(-.16,0,.13)); cyl(g,.153,.06,mat('#ff6fa0',.3),(-.16,0,.27)); sweep(g,[(-.35,.0,.1),(-.5,.12,.2),(-.3,.2,.36),(-.14,.08,.46)],.025,mat('#38c6ff',.3))
    for y in (-.1,.1): sweep(g,[(-.4,y,0),(-.58,y,.02),(-.6,y,-.1)],.02,rub())
    return b
WEAP=dict(pistol=pistol,shotgun=shotgun,smg=smg,rifle=rifle,launcher=launcher,scoop=scoop,bomb=bomb)
# ---------- Figuren, Blick nach -y, Höhe rund 1,9
def hand(p,loc,rot=(0,0,0),m=None,side=1):
    g=grp(p,loc,rot); m=m or mat('#fffaf0',.6); ball(g,.085,m,s=(1,.85,1.05))
    for i in range(3): sweep(g,[(-.05+i*.05,-.04,.03),(-.055+i*.055,-.1,.0),(-.05+i*.05,-.085,-.06),(-.045+i*.045,-.03,-.07)],[.034,.036,.034,.03],m,seg=10,n=4)
    sweep(g,[(-.07*side,-.02,.03),(-.1*side,-.08,.05),(-.06*side,-.12,.05)],[.034,.034,.03],m,seg=10,n=4); return g
def person(p,fam,lh=(-.62,-.28,.78),rh=(.62,-.28,.78),weapon=None,wrot=(0,0,-pi/2),wloc=None,ws=1.45,head=(0,0,0),lean=(0,0,0),feet=None,mood=1,fat=1,**k):
    f=FAM[fam]; g0=grp(p,**k); g=grp(g0,rot=lean); main=mat(f['main'],.65); dk=mat(f['dark'],.6); skin=mat(f['skin'],.5,sss=.15)
    B=[(0,.24),(.2,.25),(.33,.34),(.435,.52),(.45,.68),(.4,.86),(.31,1.02),(.2,1.13),(.12,1.17),(0,1.17)]
    lathe(g,B,suit(f['main'],f['line'],f['shirt'],f['tie'],f['dark']),s=(fat,fat*.93,1),sm=5,ang=80)
    prism(g,[(-.05,0),(.05,0),(.035,-.07),(-.035,-.07)],.07,mat(f['tie'],.5),(0,-.24,1.08),(-.5,0,0),bev=.02)
    for z in (.44,.56): 
        r=.41 if z<.5 else .452; ball(g,.027,brass(),(0,-r*fat*.93,z),(1,.5,1))
    # Beine
    feet=feet or ((-.2,0,.0,0),(.2,0,.0,0))
    for (x,y,z,pt),sx in zip(feet,(-1,1)):
        kx=(x+sx*.17)/2+sx*.02; sweep(g0,[(sx*.17,0,.42),(kx,(y)/2-.03,(.42+z+.1)/2),(x,y,z+.12)],[.17,.145,.13],stripes(f['main'],f['line'],8,.12),seg=24)
        sh=grp(g0,(x,y,z),(pt,0,sx*.18)); ball(sh,.15,mat(INK,.18,0,0,0,1),(0,-.09,.075),(.82,1.35,.62)); box(sh,(.23,.36,.05),mat('#4a2c20',.6),(0,-.08,.02),bev=.024); ball(sh,.11,mat('#fffaf0',.5),(0,.02,.12),(1.05,1.05,.8))
    # Arme
    for h,sx in ((lh,-1),(rh,1)):
        sh=V((sx*.27*fat,-.02,.98)); hv=V(h); md=(sh+hv)/2; d=(hv-sh).length; el=md+V((sx*.16,.12,-.1))*max(.25,1.1-d)
        dr=(hv-el).normalized(); w=hv-dr*.09
        sweep(g,[sh,sh.lerp(el,.5)+V((sx*.03,0,.03)),el,w],[.135,.13,.115,.105],stripes(f['main'],f['line'],8,.12),seg=24)
        q=dr.to_track_quat('Z','Y').to_euler(); cyl(g,.088,.07,mat(f['shirt'],.5),w+dr*.015,q); ball(g,.02,brass(),w+dr*.015+V((sx*.085,0,0)))
        hand(g,hv,(dr.to_track_quat('-Y','Z')).to_euler(),side=sx)
    if weapon: WEAP[weapon](g,loc=wloc or (V(rh)+V((0,-.05,.05))),rot=wrot,s=ws)
    # Kopf
    h=grp(g,(0,-.03,1.4),head); ball(h,.3,skin,(0,0,.02),(1,.94,1)); ball(h,.235,skin,(0,-.05,-.14),(1.18,1,.72))
    for sx in (-1,1):
        ball(h,.075,skin,(sx*.3,.02,.0),(.5,.8,1.15)); ball(h,.045,mat(f['dark'],.6),(sx*.322,-.0,.0),(.4,.7,1))
        if fam!='atom':
            ball(h,.088,mat('#ffffff',.12,0,0,0,1),(sx*.105,-.232,.085),(1,.62,1.12)); ball(h,.042,mat(INK,.05,0,0,0,1),(sx*.095,-.283,.075),(1,.5,1.15)); ball(h,.013,mat('#ffffff',.1,0,1),(sx*.095-.018,-.303,.1))
            ball(h,.094,skin,(sx*.105,-.226,.105),(1.02,.66,.95),(0.75,sx*.28*mood,0),24,16).name='lid'
        prism(h,[(-.09,-.012),(.07,-.032),(.1,.018),(.0,.045),(-.09,.03)],.06,mat(f['hair'],.8),(sx*.11,-.272,.2),(0,(-sx*.38*mood) if sx>0 else (.38*mood),0),bev=.014,s=(sx*-1,1,1))
    ball(h,.085,mat(f['skin'],.4,sss=.2),(0,-.33,-.0),(1.1,1,.95))
    mo=mat(f['hair'],.7)
    if fam=='chili':
        for sx in (-1,1): sweep(h,[(0,-.32,-.075),(sx*.1,-.335,-.1),(sx*.22,-.27,-.09),(sx*.33,-.2,.02),(sx*.31,-.2,.09)],[.035,.06,.05,.03,.004],mo)
        sweep(h,[(.07,-.31,-.17),(.12,-.42,-.18),(.18,-.52,-.13)],[.03,.032,.005],mat('#d5180c',.2,0,0,0,1)); ball(h,.022,mat('#ffb01f',.4,0,5),(.18,-.52,-.13))
        fedora(h,mat(f['main'],.6),dk,mat(f['tie']))
    elif fam=='ink':
        for x,l,c in ((-.2,.24,-.12),(-.1,.33,.08),(0,.38,-.07),(.1,.33,.1),(.2,.24,.14)):
            tm=mat('#8d55e0',.35,0,0,0,.5); sweep(h,[(x*.7,-.27,-.13),(x*1.1,-.33,-.2),(x*1.25,-.33,-.13-l*.6),(x*1.2+c*.5,-.37,-.13-l),(x*1.2+c,-.4,-.09-l)],[.055,.056,.045,.032,.008],tm)
            for t in range(3): ball(h,.013,mat('#f0b8ff',.4),(x*1.15,-.382+t*.004,-.2-t*l*.2))
        cap(h,f)
    elif fam=='cheese':
        for sx in (-1,1): sweep(h,[(0,-.33,-.08),(sx*.11,-.33,-.09),(sx*.2,-.28,-.05),(sx*.24,-.27,.03),(sx*.18,-.3,.05),(sx*.17,-.3,.01)],[.025,.034,.025,.018,.013,.004],mo)
        torus(h,.105,.014,brass(),(.105,-.3,.085),(pi/2,0,0)); sweep(h,[(.2,-.29,.05),(.27,-.25,-.15),(.22,-.26,-.35)],.007,brass())
        tophat(h,f)
        ball(h,.05,skin,(0,-.24,-.26),(2,1,1))
    else:
        cyl(h,.31,.07,rub(),(0,0,.09))
        for sx in (-1,1): cyl(h,.115,.12,dsteel(),(sx*.12,-.27,.09),(pi/2,0,0),bev=.02); cyl(h,.09,.13,mat('#8dff2a',.1,0,2.2),(sx*.12,-.275,.09),(pi/2,0,0),bev=.03)
        for i in range(9): a=-2.2+i*.55; sweep(h,[(sin(a)*.2,cos(a)*.16+.03,.2),(sin(a)*.33,cos(a)*.3+.04,.34),(sin(a)*.42,cos(a)*.38+.02,.48+.05*(i%2))],[.09,.07,.004],mat('#d6ff9a',.5,0,.3))
        for sx in (-1,1): sweep(h,[(0,-.32,-.085),(sx*.1,-.33,-.11),(sx*.19,-.27,-.18)],[.04,.055,.01],mat('#eaffd8',.7))
        bowler(h,f)
        bk=grp(g,(0,.42*fat,.75)); lathe(bk,[(0,-.3),(.2,-.3),(.22,-.27),(.22,-.1),(.235,-.09),(.235,-.05),(.22,-.04),(.22,.27),(.2,.3),(0,.3)],mat('#ffd21a',.4)); box(bk,(.03,.1,.35),mat('#8dff2a',.2,0,2.5),(.22,0,0)); box(bk,(.03,.1,.35),mat('#8dff2a',.2,0,2.5),(-.22,0,0))
    return g0
def fedora(h,m,band,fe):
    g=grp(h,(0,.02,.2),(-.12,.1,0)); lathe(g,[(.2,.02),(.3,.0),(.44,.03),(.47,.06),(.45,.07),(.3,.03),(.2,.05)],m,sm=3,s=(1,1.05,1)); lathe(g,[(.285,.02),(.29,.1),(.26,.25),(.2,.32),(.1,.29),(0,.26)],m,sm=4,s=(1,1.08,1)); cyl(g,.296,.075,band,(0,0,.075)).scale=(1,1.08,1)
    sweep(g,[(.29,.0,.08),(.33,.05,.25),(.3,.14,.42)],[.02,.05,.004],fe,flat=.4)
def cap(h,f):
    g=grp(h,(0,.02,.2),(-.1,0,0)); cyl(g,.3,.1,mat('#f4f0ff',.5),(0,0,.05)); lathe(g,[(.3,.08),(.39,.17),(.37,.24),(.2,.27),(0,.27)],mat(f['main'],.6),sm=3); cyl(g,.306,.04,brass(),(0,0,.03)); prism(g,[(-.24,0),(-.16,-.13),(0,-.18),(.16,-.13),(.24,0)],.035,mat(INK,.15,0,0,0,1),(0,-.24,.02),(pi/2+.3,0,0),bev=.012); ball(g,.06,brass(),(0,-.31,.12),(1,.4,1))
def tophat(h,f):
    g=grp(h,(0,.02,.22),(-.06,-.1,0)); lathe(g,[(.2,.02),(.36,.0),(.42,.05),(.4,.065),(.3,.03),(.2,.04)],mat(f['main'],.5),sm=2); lathe(g,[(.27,.02),(.25,.2),(.29,.46),(.27,.48),(0,.48)],mat(f['main'],.5)); cyl(g,.275,.09,mat(f['tie'],.5),(0,0,.08)); 
    for a,z,r in ((4.4,.3,.06),(5.2,.4,.045),(5.3,.24,.035),(3.7,.38,.05),(4.8,.42,.03)): ball(g,r,mat('#a06c0c',.7),(cos(a)*.255,sin(a)*.255,z),(1,1,1))
def bowler(h,f):
    g=grp(h,(0,.02,.24),(-.08,.08,0)); lathe(g,[(.2,.02),(.32,0),(.38,.05),(.36,.065),(.2,.04)],mat(f['main'],.6),sm=2); lathe(g,[(.27,.02),(.28,.12),(.22,.24),(.1,.29),(0,.3)],mat(f['main'],.6),sm=4); cyl(g,.283,.06,mat('#8dff2a',.3,0,1.6),(0,0,.06))
# ---------- Eiswagen, fährt nach +x, Verkaufsluke auf -y
def wheel(p,loc,r=.42,spin=0):
    g=grp(p,loc,(pi/2,0,0)); lathe(g,[(r*.5,-.14),(r*.9,-.15),(r,-.1),(r,.1),(r*.9,.15),(r*.5,.14)],rub(),seg=30); 
    for s in(-1,1):
        cyl(g,r*.62,.04,mat('#fffaf0',.4),(0,0,s*.135),seg=24); cyl(g,r*.5,.05,steel(),(0,0,s*.14),bev=.02,seg=20); ball(g,r*.2,brass(),(0,0,s*.16),(1,1,.5))
        for i in range(5): a=i*1.257; ball(g,.03,dsteel(),(cos(a)*r*.35,sin(a)*r*.35,s*.165))
    for i in range(20): a=i*pi/10; box(g,(.05,.09,.27),rub(),(cos(a)*r,sin(a)*r,0),(0,0,a),bev=0)
def truck(p,fam,yaw=0,pitch=.05,roll=0,steer=0,gun=True,armor=True,plate='EIS-1',**k):
    f=FAM[fam]; r0=grp(p,**k); g=grp(r0,rot=(roll,0,0)); main=mat(f['main'],.22,0,0,0,1); dk=mat(f['dark'],.35,0,0,0,.6); cr=mat(CREAM,.28,0,0,0,.8); W=2.1
    prof=[(-2.35,.5),(-2.35,2.5),(1.25,2.5),(1.75,1.62),(2.4,1.42),(2.5,1.1),(2.5,.5)]
    b=prism(g,prof,W,cr,bev=.14,seg=5); c=box(g,(1.75,1.5,.92),cr,(-.75,-.75,1.78),bev=.04); cut(b,c)
    for sx in (1.5,-1.45):
        for sy in (-1,1): cc=cyl(g,.52,.6,dk,(sx,sy*1.0,.5),(pi/2,0,0),bev=0); cut(b,cc); torus(g,.53,.06,main,(sx,sy*1.05,.5),(pi/2,0,0),a0=-.05,a1=pi+.05)
    box(g,(4.5,1.5,.25),INKM(),(0,0,.5))
    # Unterer Streifen
    box(g,(.86,W+.03,.32),main,(.02,0,.72),bev=.05); 
    for y in(-1,1): sweep(g,[(-2.2,y*1.055,1.12),(2.35,y*1.055,1.12)],.03,brass(),n=1)
    # Schmelzender Guss auf dem Dach
    prism(g,[(-2.42,2.42),(-2.42,2.6),(1.22,2.6),(1.36,2.42)],W+.14,main,bev=.075,seg=4)
    R=random.Random(fam); 
    x=-2.25
    while x<1.15:
        w=R.uniform(.09,.15); l=R.uniform(.08,.42)
        for y in(-1,1):
            L=l if (y>0 or x<-1.8 or x>.3) else min(l,.16)
            sweep(g,[(x,y*1.075,2.5),(x,y*1.085,2.42-L*.6),(x,y*1.085,2.4-L)],[w,w*.62,w*.72],main,seg=14,n=4,flat=.55 if False else 1).scale=(1,1,1)
        x+=w*1.75
    for i in range(8): l=R.uniform(.05,.3); y=-.9+i*.257; sweep(g,[(-2.385,y,2.5),(-2.39,y,2.42-l*.6),(-2.39,y,2.4-l)],[.13,.08,.09],main,seg=14)
    # Frontscheibe
    gl=mat('#16323f',.04,0,0,0,1); a=math.atan2(.88,.5); fr=grp(g,(1.52,0,2.08),(0,a-pi/2,0)); box(fr,(.05,1.72,.72),INKM(),(.0,0,-.02),bev=.024); box(fr,(.05,1.6,.6),gl,(.018,0,-.02),bev=.02)
    for y in(-.4,.4): sweep(fr,[(.05,y,-.32),(.055,y+.28,.05)],.014,INKM(),n=1)
    for y in(-1,1): box(g,(.62,.04,.62),INKM(),(.75,y*1.045,1.85),bev=.03); box(g,(.54,.05,.54),gl,(.75,y*1.05,1.85),bev=.03); sweep(g,[(1.35,y*1.05,1.75),(1.45,y*1.3,1.8)],.02,steel(),n=1); box(g,(.06,.2,.3),main,(1.45,y*1.36,1.86),bev=.025); box(g,(.13,.03,.035),steel(),(.52,y*1.07,1.38),bev=.01)
    # Gesicht: Scheinwerfer mit grimmigen Lidern, Zähne
    for y in(-1,1):
        cyl(g,.22,.12,steel(),(2.5,y*.72,1.12),(0,pi/2,0),bev=.03); ball(g,.18,mat('#fff3b0',.1,0,2.5),(2.54,y*.72,1.12),(.45,1,1)); prism(g,[(-.27,0),(.27,.0),(.27,.17),(-.27,.17)],.16,main,(2.56,y*.72,1.2),(y*-.38,0,pi/2),bev=.03)
        ball(g,.07,mat('#ff8a1c',.2,0,1),(2.5,y*.95,.85),(.5,1,1))
    box(g,(.08,1.0,.42),INKM(),(2.5,0,1.0),bev=.03)
    for i in range(6): y=-.4+i*.16; lathe(g,[(.075,.0),(.05,.12),(0,.2)],waffle(6,3),(2.54,y,1.19),(pi,0,0),seg=14); lathe(g,[(.075,.0),(.05,.1),(0,.16)],waffle(6,3),(2.54,y+.08 if i<5 else 0,.8),(0,0,0),seg=14)
    box(g,(.2,2.2,.2),steel(),(2.6,0,.55),bev=.07); 
    for y in(-.85,-.5,.5,.85): lathe(g,[(.07,0),(0,.24)],steel(),(2.68,y,.55),(0,pi/2,0),seg=16)
    box(g,(.03,.5,.14),mat('#ffffff',.4),(2.715,0,.56),bev=.01); text(g,plate,INKM(),.12,(2.735,0,.56),(pi/2,0,pi/2),.004)
    for s in(-1,1): wheel(g if 0 else r0,(-1.45,s*.98,.42)); 
    for s in(-1,1): w=grp(r0,(1.5,s*.98,.42),(0,0,steer)); wheel(w,(0,0,0))
    # Luke
    box(g,(1.95,.4,.07),wood(),(-.75,-1.2,1.31),bev=.025); 
    aw=grp(g,(-.75,-1.05,2.3),(.42,0,0)); n=9
    for i in range(n): x=-.95+(i+.5)*1.9/n; m=main if i%2==0 else mat('#fffaf0',.5); box(aw,(1.9/n+.002,.75,.035),m,(x,-.36,0),bev=.01); cyl(aw,.95/n,.036,m,(x,-.74,0),(0,0,0),bev=.008)
    il=bpy.data.lights.new('i','POINT'); il.energy=28; il.color=(1,.85,.6); il.shadow_soft_size=.15; io=bpy.data.objects.new('i',il); kit.C.objects.link(io); io.parent=g; io.location=(-.75,-.75,2.12)
    box(g,(1.7,.55,.1),steel(),(-.75,-.7,1.36),bev=.02)
    for i,cc in enumerate(('#fff3cf','#6b3a20','#ff8fb0','#fff06a')): cyl(g,.16,.12,steel(),(-1.35+i*.33,-.72,1.42)); ball(g,.145,mat(cc,.5),(-1.35+i*.33,-.72,1.46),(1,1,.75))
    cyl(g,.19,.14,brass(),(-.05,-.72,1.43)); signature(g,fam,.15,(-.05,-.72,1.52))
    for i in range(3): lathe(g,[(0,0),(.075,.24),(.07,.24),(0,.05)],waffle(8,4),(-1.45+i*.13,-.1,1.75+.0),seg=16)
    # Schild und Panzerung
    if armor:
        box(g,(.8,.05,.5),dsteel(),(.75,-1.08,1.0),(0,.05,0),bev=.015)
        for x in(.42,1.08):
            for z in(.82,1.18): ball(g,.028,steel(),(x,-1.11,z))
        box(g,(1.4,.05,.42),rust(),(-.75,-1.09,.98),(0,-.02,0),bev=.015)
        for i in range(6): 
            for z in(.83,1.13): ball(g,.024,steel(),(-1.35+i*.24,-1.12,z))
    text(g,'EIS-MAFIA',mat('#fffaf0',.4,0,.3),.27,(-.75,-1.13,.985) if armor else (-.75,-1.07,.9),ext=.012)
    for y in(-.75,.75): sweep(g,[(-2.3,y,.6),(-2.6,y,.6),(-2.72,y,.75),(-2.72,y,1.05)],.07,steel())
    # Dach
    cone(g,fam,.95,(-1.85,0,2.55))
    lathe(g,[(.03,0),(.06,.12),(.2,.35),(.21,.35),(.08,.12)],brass(),(1.0,-.62,2.78),(0,pi/2,0)); lathe(g,[(.03,0),(.06,.12),(.2,.35),(.21,.35),(.08,.12)],brass(),(1.0,.62,2.78),(0,pi/2,0)); 
    for y in(-.62,.62): box(g,(.08,.08,.2),dsteel(),(1.02,y,2.67))
    if gun: cannon(g,yaw,pitch,loc=(.35,0,2.58))
    return r0
# ---------- Stadt
def win(p,loc,rz,w=.9,h=1.3,sh=None,lit=False):
    g=grp(p,loc,(0,0,rz)); box(g,(w+.2,.12,h+.2),mat('#fffaf0',.6),bev=0); box(g,(w,.14,h),mat('#ffd98a',.3,0,1) if lit else mat('#3b7f9f',.06,0,0,0,1),bev=0); box(g,(.05,.17,h),mat('#fffaf0',.6),bev=0); box(g,(w,.17,.05),mat('#fffaf0',.6),bev=0); box(g,(w+.35,.3,.1),mat('#fffaf0',.6),(0,-.08,-h/2-.1),bev=0)
    if sh:
        for s in(-1,1): box(g,(w*.45,.08,h+.1),mat(sh,.6),(s*(w*.73+.08),-.05,0),bev=0)
def house(p,loc,rz,w,d,fl,col,roof='#d8553a',kind='gable',sh='#3f7f8f',shop=None,seed=0,back=True):
    g=grp(p,loc,(0,0,rz)); R=random.Random(seed); H=fl*2.9+.4; m=mat(col,.8); box(g,(w,d,H),m,(0,0,H/2),bev=.08,seg=2); box(g,(w+.12,d+.12,.5),mat('#cdbfae',.8),(0,0,.25),bev=.05,seg=1)
    rm=stripes(roof,'#%02x%02x%02x'%tuple(int(int(roof[i:i+2],16)*.72) for i in(1,3,5)),1.6,.25,1,'Object',.7)
    if kind=='gable':
        h=w*.34; prism(g,[(-w/2,0),(w/2,0),(0,h)],d,m,(0,0,H-.02),bev=0)
        L=math.hypot(w/2+.4,h*(w/2+.4)/(w/2)); a=math.atan2(h,w/2)
        for s in(-1,1): box(g,(L,d+.7,.22),rm,(s*(w/4+.2)*1.0,0,H+h/2-.2*h/(w/2)+.12),(0,s*a,0),bev=.05,seg=2)
        box(g,(.7,.7,1.5),mat('#b8604a',.8),(w*.25,d*.2,H+h*.75),bev=.05,seg=1)
    else:
        box(g,(w+.4,d+.4,.35),mat(roof,.6),(0,0,H+.1),bev=.08,seg=2); box(g,(1.6,1.6,1),mat('#c8ccd2',.5),(w*.2,d*.1,H+.7),bev=.1,seg=2)
        if R.random()<.5: cyl(g,.8,1.6,mat('#9a6a42',.7),(-w*.22,d*.15,H+1.3)); lathe(g,[(.9,0),(0,.7)],mat(roof),(-w*.22,d*.15,H+2.1))
    n=max(1,int(w/2.3)); nd=max(1,int(d/2.6))
    for q in range(fl):
        z=1.75+q*2.9
        for i in range(n):
            x=-w/2+(i+.5)*w/n
            for s in((-1,1) if back else (-1,)):
                if q==0 and s<0 and (shop or i==n//2): continue
                win(g,(x,s*d/2,z),0 if s<0 else pi,sh=sh,lit=R.random()<.12)
        for i in range(nd):
            y=-d/2+(i+.5)*d/nd
            for s in(-1,1): win(g,(s*w/2,y,z),s*pi/2,sh=sh)
    if shop:
        box(g,(w*.86,.15,2),mat('#2f6f8a',.05,0,0,0,1),(0,-d/2,1.45),bev=.02); box(g,(w*.94,.3,.65),mat(shop[1],.5),(0,-d/2-.1,3.05),bev=.06); text(g,shop[0],mat('#fffaf0',.4),.5,(0,-d/2-.27,3.05),ext=.03); k=int(w/.7)
        for i in range(k): box(g,(w*.9/k,1.5,.07),mat(shop[1] if i%2 else '#fffaf0',.6),(-w*.45+(i+.5)*w*.9/k,-d/2-.75,2.45),(.35,0,0),bev=.02,seg=1)
    else: i=n//2; x=-w/2+(i+.5)*w/n; box(g,(1.25,.16,2.3),mat('#fffaf0',.6),(x,-d/2,1.3),bev=.03); box(g,(1.0,.22,2.1),mat(sh,.5),(x,-d/2,1.25),bev=.04); ball(g,.06,brass(),(x+.35,-d/2-.14,1.2)); box(g,(1.6,.6,.25),mat('#cdbfae',.8),(x,-d/2-.25,.12),bev=.04)
    return g
def tree(p,loc,s=1,c='#4fa83a'):
    g=grp(p,loc,s=s); sweep(g,[(0,0,0),(.05,0,1.2),(0,0,2.2)],[.22,.16,.14],mat('#7a4a2a',.8))
    for x,y,z,r in((0,0,3,1.15),(.7,.2,2.6,.8),(-.7,-.1,2.55,.85),(.1,-.65,2.5,.75),(0,.6,2.6,.8)): ball(g,r,mat(c,.8),(x,y,z),u=14,v=10)
def palm(p,loc,s=1,rz=0):
    g=grp(p,loc,(0,0,rz),s); sweep(g,[(0,0,0),(.2,0,1.6),(.6,0,3.2),(1.1,0,4.4)],[.26,.2,.17,.15],stripes('#a8743f','#7d5028',8,.3,1),seg=12); 
    for i in range(8): a=i*pi/4; c,q=cos(a),sin(a); sweep(g,[(1.1,0,4.4),(1.1+c*.8,q*.8,4.85),(1.1+c*1.7,q*1.7,4.55),(1.1+c*2.2,q*2.2,3.8)],[.1,.32,.26,.02],mat('#3f9e3c',.7),flat=1,seg=6,n=3).scale=(1,1,1)
    for a in(0,2,4): ball(g,.17,mat('#7a4a24',.6),(1.1+cos(a)*.22,sin(a)*.22,4.25))
def lamp(p,loc,rz=0):
    g=grp(p,loc,(0,0,rz)); cyl(g,.16,.4,INKM(),(0,0,.2),seg=14); sweep(g,[(0,0,0),(0,0,3.6),(0,-.35,4.1),(0,-.8,4.1)],.06,INKM(),seg=10,n=3); ball(g,.22,mat('#fff0c0',.2,0,1.5),(0,-.85,3.95),u=16,v=10); lathe(g,[(.32,0),(.1,.25),(0,.27)],INKM(),(0,-.85,3.98),seg=18)
def car(p,loc,rz,c):
    g=grp(p,loc,(0,0,rz)); prism(g,[(-1.7,.35),(-1.75,.95),(-1.3,1.05),(1.0,1.05),(1.7,.92),(1.75,.35)],1.6,mat(c,.25,0,0,0,1),bev=.12); prism(g,[(-1.25,1),(-1.0,1.6),(.35,1.6),(.85,1)],1.4,mat('#16323f',.05,0,0,0,1),bev=.08); box(g,(1.35,1.42,.12),mat(c,.25,0,0,0,1),(-.33,0,1.62),bev=.05)
    for x in(-1.1,1.1):
        for y in(-.75,.75): cyl(g,.34,.26,rub(),(x,y,.34),(pi/2,0,0),bev=.05); cyl(g,.18,.28,steel(),(x,y,.34),(pi/2,0,0),bev=.03)
    for y in(-.5,.5): ball(g,.13,mat('#fff3b0',.2,0,1),(1.72,y,.75),(.5,1,1)); box(g,(.06,.25,.12),mat('#e82a1c',.3,0,.5),(-1.76,y,.78))
