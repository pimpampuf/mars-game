from parts import *
import kit, bpy
A_,B_,C_,D_,E_='#f2c39a','#e0a67e','#b97a52','#8a5638','#ffd9c0'
import os; LIL=os.path.join(os.path.dirname(os.path.abspath(__file__)),'../../fonts/LilitaOne-Regular.ttf')
def T(p,t,c,size,loc,rot=(pi/2,0,0)): return text(p,t,mat(c,.4),size,loc,rot,.004,LIL)
def pat(kind,a,b,n=20,rough=.6,metal=0):
    k=('pat',kind,a,b,n)
    if k in kit._m: return kit._m[k]
    m=bpy.data.materials.new('pat'); m.use_nodes=True; g=N(m); I=g.b.inputs; I['Roughness'].default_value=rough; I['Metallic'].default_value=metal
    if kind=='glitter':
        v=g.n('ShaderNodeTexVoronoi'); v.inputs['Scale'].default_value=n; g.l(g.n('ShaderNodeTexCoord').outputs['Object'],v.inputs[0]); s=g.n('ShaderNodeSeparateColor'); g.l(v.outputs['Color'],s.inputs[0]); g.l(g.mix(s.outputs[0],a,b),I['Base Color'])
        bp=g.n('ShaderNodeBump'); bp.inputs['Strength'].default_value=.7; bp.inputs['Distance'].default_value=.02; g.l(s.outputs[1],bp.inputs['Height']); g.l(bp.outputs[0],I['Normal'])
    elif kind=='punkte':
        v=g.n('ShaderNodeTexVoronoi'); v.inputs['Scale'].default_value=n; v.inputs['Randomness'].default_value=.25; g.l(g.n('ShaderNodeTexCoord').outputs['Object'],v.inputs[0]); g.l(g.mix(g.m('LESS_THAN',v.outputs['Distance'],.3),a,b),I['Base Color'])
    elif kind=='karo':
        u=g.uv(); f=g.m('ADD',g.m('MULTIPLY',g.m('LESS_THAN',g.m('FRACT',g.m('MULTIPLY',u[0],n)),.5),.5),g.m('MULTIPLY',g.m('LESS_THAN',g.m('FRACT',g.m('MULTIPLY',u[1],n*.4)),.5),.5)); g.l(g.mix(f,a,b),I['Base Color'])
    kit._m[k]=m; return m
P=dict(
 m=[(0,.42),(.355,.44),(.37,.62),(.345,.86),(.29,1.02),(.2,1.13),(.12,1.17),(0,1.17)],
 weit=[(0,.36),(.40,.37),(.45,.5),(.45,.7),(.41,.88),(.33,1.03),(.22,1.13),(.12,1.17),(0,1.17)],
 kleid=[(0,.2),(.47,.2),(.42,.33),(.31,.6),(.275,.72),(.3,.88),(.25,1.04),(.14,1.15),(0,1.17)],
 robe=[(0,.05),(.55,.05),(.44,.25),(.33,.5),(.27,.72),(.3,.88),(.25,1.04),(.14,1.15),(0,1.17)],
 mantel=[(0,.2),(.45,.2),(.42,.4),(.37,.68),(.36,.86),(.3,1.02),(.2,1.13),(.12,1.17),(0,1.17)],
 fit=[(0,.42),(.3,.44),(.29,.6),(.37,.8),(.41,.93),(.33,1.05),(.2,1.13),(.12,1.17),(0,1.17)],
 fett=[(0,.36),(.6,.37),(.71,.5),(.725,.64),(.67,.82),(.52,1.0),(.33,1.12),(.14,1.18),(0,1.18)],
 kurz=[(0,.56),(.7,.565),(.72,.66),(.67,.82),(.52,1.0),(.33,1.12),(.14,1.18),(0,1.18)])
class K: pass
def kunde(p,loc=(0,0,0),yaw=0,s=1,skin=A_,form='m',w=1,top=None,hose=None,arm=None,kurzarm=False,shorts=False,schuh=None,sohle='#4a2c20',lh=(-.56,-.16,.56),rh=(.56,-.16,.56),feet=None,lean=(0,0,0),head=(0,0,0),hs=1,z=0,cuff=None,hand_=None,legs=True,socke=None):
    k=K(); k.skin=sk=mat(skin,.5,sss=.12); k.sk=skin; fat=form in('fett','kurz'); k.fat=fat; k.w=w; k.prof=P[form]; g0=k.g0=grp(p,loc,(0,0,yaw),s if not fat else (1.16,1.14,1.02)); g=k.g=grp(g0,(0,0,z),lean); top=top or mat('#5aa0d8',.6); hose=hose or mat('#3a4a6a',.65); arm=arm or top; k.sm=4 if fat else 3
    lathe(g,k.prof,top,s=(w,w*.93,1),sm=k.sm,ang=80)
    if form in('m','fit','weit'): lathe(g,[(0,.24),(.2,.25),(.31,.33),(.345,.46),(.33,.52),(0,.52)],hose,sm=2,ang=80,s=(w,w*.95,1))
    if fat: lathe(g,[(0,.18),(.36,.19),(.55,.28),(.64,.44),(0,.46)],hose,sm=3,ang=80,s=(w,w*.93,1))
    if form=='kurz': lathe(g,[(0,.4),(.63,.42),(.70,.52),(.67,.62),(0,.62)],sk,sm=3,ang=80,s=(w,w*.93,1)); ball(g,.03,mat('#7a4030',.7),(0,-.69*w*.93-.005,.51),(1,.4,1)); torus(g,.7*w,.022,top,(0,0,.57),s=(1,.93,1))
    q=1.45 if fat else 1; hx=.3 if fat else .17; feet=feet or ((-hx-.03,0,0,0),(hx+.03,0,0,0)); schuh=schuh or mat(INK,.18,0,0,0,1)
    if legs:
        for (x,y,zz,pt),sx in zip(feet,(-1,1)):
            a=V((sx*hx,0,.42+z)); b=V((x,y,zz+.12)); m=(a+b)/2+V((sx*.02,-.05-.25*abs(y),.02+.2*zz)); R=[.17*q,.145*q,.125*q]
            if shorts: sweep(g0,[a,m,b],[.12*q,.105*q,.085*q],sk,seg=24); sweep(g0,[a,a.lerp(m,.55),m+V((0,0,.01))],[.18*q,.175*q,.18*q],hose,seg=24)
            else: sweep(g0,[a,m,b],R,hose,seg=24)
            if socke: cyl(g0,.1*q,.1,socke,b+V((0,0,.05)))
            sh=grp(g0,(x,y,zz),(pt,0,sx*.18),1.12 if fat else 1); ball(sh,.15,schuh,(0,-.09,.075),(.82,1.35,.62)); box(sh,(.23,.36,.05),mat(sohle,.6),(0,-.08,.02),bev=.024); ball(sh,.11,socke or hose if not shorts else (socke or sk),(0,.02,.12),(1.05,1.05,.8))
    for h,sx in((lh,-1),(rh,1)):
        sh=V((sx*(.40 if fat else .26)*w,-.02,.96 if not fat else .93)); hv=V(h); md=(sh+hv)/2; d=(hv-sh).length; el=md+V((sx*.15,.12,-.08))*max(.2,1.05-d); dr=(hv-el).normalized(); W=hv-dr*.08; r=1.35 if fat else .92
        if kurzarm: sweep(g,[sh,sh.lerp(el,.5)+V((sx*.03,0,.03)),el,W],[.11*r,.105*r,.095*r,.075*r],sk,seg=24); sweep(g,[sh,sh.lerp(el,.4)+V((sx*.02,0,.02)),sh.lerp(el,.8)+V((sx*.02,0,.02))],[.14*r,.138*r,.145*r],arm,seg=24)
        else: sweep(g,[sh,sh.lerp(el,.5)+V((sx*.03,0,.03)),el,W],[.135*r,.13*r,.115*r,.1*r],arm,seg=24); cyl(g,.092*r,.06,cuff or arm,W+dr*.01,dr.to_track_quat('Z','Y').to_euler(),bev=.02)
        k.hg=(W-dr*.03,dr)
        ball(g,(.14 if kurzarm else .135)*r,arm,sh)
        hand(g,hv,dr.to_track_quat('-Y','Z').to_euler(),hand_ or sk,side=sx)
    k.lh=V(lh); k.arm_=[(V((sx*.26*w,-.02,.96)),V(h)) for h,sx in((lh,-1),(rh,1))]; k.rh=V(rh); h=k.h=grp(g,(0,-.03,1.4 if not fat else 1.43),head,hs)
    ball(h,.3,sk,(0,0,.02),(1,.94,1)); ball(h,.225,sk,(0,-.05,-.135),(1.14,1,.72))
    for sx in(-1,1): ball(h,.072,sk,(sx*.3,.02,0),(.5,.8,1.1))
    if fat:
        for sx in(-1,1): ball(h,.17,sk,(sx*.2,-.12,-.1),(1,1,.95))
        for r,zz in((.3,-.25),(.37,-.35)): ball(h,r,sk,(0,.02,zz),(1.05,.95,.42))
    return k
def on(k,z,a=0,out=0):
    q=[(max(c[0],0),c[1]) for c in crom([(x,y,0) for x,y in k.prof],k.sm)]; q=q[len(q)//8:]; r=max([min(c,key=lambda c:0) if 0 else c for c in [q[0]]],key=lambda c:c[0])[0]
    for a0,b0 in zip(q,q[1:]):
        if b0[1]>a0[1] and a0[1]<=z<=b0[1]: r=a0[0]+(b0[0]-a0[0])*(z-a0[1])/(b0[1]-a0[1])
    r=r*k.w+out; return V((r*sin(a),-r*.93*cos(a),z))
def neig(k,z): a=on(k,z-.03); b=on(k,z+.03); return math.atan2(b.y-a.y,.06)
def Tk(k,t,c,size,z,a=0,out=.03,roll=0): e=neig(k,z); g=grp(k.g,on(k,z,a,out),(-e,0,0)); g.rotation_euler=(M.Rotation(a,3,'Z')@M.Rotation(-e,3,'X')@M.Rotation(roll,3,'Y')).to_euler(); return T(g,t,c,size,(0,0,0))
def patch(k,z0,z1,w,m,out=.012,a0=0,nz=26,na=22):
    bm=bmesh.new(); uv=bm.loops.layers.uv.new(); G_=[]
    for i in range(nz+1):
        z=z0+(z1-z0)*i/nz; hw=w((z-z0)/(z1-z0)); G_.append([bm.verts.new(on(k,z,a0+hw*(2*j/na-1),out if 0<j<na and 0<i<nz else out*.2)) for j in range(na+1)])
    for i in range(nz):
        for j in range(na):
            f=bm.faces.new((G_[i][j],G_[i][j+1],G_[i+1][j+1],G_[i+1][j]))
            for lo,(a,b) in zip(f.loops,((i,j),(i,j+1),(i+1,j+1),(i+1,j))): lo[uv].uv=(b/na*.3,a/nz)
    return add(fin(bm),m,k.g,(0,0,0),(0,0,0),1,80)
def oval(w): return lambda t:w*math.sqrt(max(1e-4,1-(2*t-1)**2))
def dot(k,z,a,r,m,s=(1,1,1),out=0): return ball(k.g,r,m,on(k,z,a,out),s,(0,0,a))
def bahn(k,zs,a,r,m,out=.0,flat=1): return sweep(k.g,[on(k,z,(a(z) if callable(a) else a),out) for z in zs],r,m,seg=12,n=4,flat=flat)
def knoepfe(k,zs,c='#fffaf0',a=0): [dot(k,z,a,.022,mat(c,.3),(1,.5,1)) for z in zs]
def stern(p,R,m,loc,rot=(0,0,0),d=.04,ri=.45): return prism(p,[(cos(pi/2+i*pi/5)*(R if i%2==0 else R*ri),sin(pi/2+i*pi/5)*(R if i%2==0 else R*ri)) for i in range(10)],d,m,loc,rot,bev=.01)
W_=lambda:mat('#ffffff',.12,0,0,0,1); BL=lambda:mat(INK,.05,0,0,0,1)
def augen(k,art='normal',lid=0,br='#3a2418',brow=0,blick=0,iris=None,lidc=None,hoch=0):
    h=k.h
    for sx in(-1,1):
        if art=='zu': sweep(h,[(sx*.16,-.255,.075),(sx*.105,-.29,.055 if lid<0 else .105),(sx*.05,-.29,.075)],.012,BL(),n=5); 
        else:
            g=dict(normal=1,gross=1.28,klein=.8)[art]; ball(h,.088*g,W_(),(sx*.108,-.234,.085),(1,.62,1.12))
            if iris: ball(h,.056*g,mat(iris,.2,0,0,0,1),(sx*.1+blick,-.277-.006*g,.08),(1,.45,1.1))
            ball(h,(.042 if art!='gross' else .034)*1.0,BL(),(sx*.098+blick,-.286-.012*(g-1)*3,.08),(1,.5,1.12)); ball(h,.013,mat('#ffffff',.1,0,1),(sx*.098+blick-.016,-.31-.012*(g-1)*3,.1))
            if lid>0: ball(h,.095*g,lidc or k.skin,(sx*.108,-.228,.085+.05*(1-lid)),(1.03,.68,.98),(.95-lid*.95,0,0),24,16)
        if br: box(h,(.13,.05,.032),mat(br,.7),(sx*.112,-.272,.215+hoch),(0,-sx*brow,0),bev=.013)
def nase(k,r=.06,c=None): ball(k.h,r,mat(c,.4) if c else k.skin,(0,-.32,-.005),(1.08,1,.95))
def mund(k,art='smile',c='#8a2f2a',z=0):
    h=k.h
    if art=='smile': sweep(h,[(-.1,-.283,-.11+z),(0,-.31,-.155+z),(.1,-.283,-.11+z)],.017,mat(c,.5))
    elif art=='traurig': sweep(h,[(-.08,-.285,-.155+z),(0,-.305,-.12+z),(.08,-.285,-.155+z)],.017,mat(c,.5))
    elif art=='schief': sweep(h,[(-.1,-.283,-.13+z),(-.04,-.302,-.15+z),(.02,-.308,-.125+z),(.07,-.3,-.145+z),(.11,-.28,-.11+z)],.018,mat(c,.5))
    elif art=='zaehne': ball(h,.1,mat('#5a1a1a',.6),(0,-.245,-.13+z),(1.35,.62,.66)); box(h,(.2,.04,.05),mat('#ffffff',.2),(0,-.302,-.112+z),bev=.016)
    elif art=='grins':
        x=.125 if not k.fat else .11; sweep(h,[(-x,-.25,-.075+z),(-x*.6,-.278,-.125+z),(0,-.288,-.142+z),(x*.6,-.278,-.125+z),(x,-.25,-.075+z)],[.008,.036,.046,.036,.008],mat('#5a1a1a',.6)); sweep(h,[(-x*.84,-.284,-.082+z),(-x*.45,-.313,-.112+z),(0,-.322,-.122+z),(x*.45,-.313,-.112+z),(x*.84,-.284,-.082+z)],[.005,.02,.024,.02,.005],mat(c if c!='#8a2f2a' else '#ffffff',.2,.9 if c=='#ffc62e' else 0))
    elif art=='auf': ball(h,.075,mat('#5a1a1a',.6),(0,-.262,-.14+z),(1.2,.6,1)); ball(h,.045,mat('#ff6a7a',.4),(0,-.29,-.175+z),(1.2,.6,.7)); box(h,(.12,.03,.03),mat('#ffffff',.3),(0,-.303,-.095+z),bev=.01)
    elif art=='zunge': ball(h,.09,mat('#6a1a22',.6),(0,-.255,-.13+z),(1.4,.62,.75)); ball(h,.058,mat('#ff6a7a',.35),(.03,-.315,-.18+z),(1,.65,1.15))
    elif art=='kuss': [ball(h,.036,mat(c,.25,0,0,0,1),(0,-.31,-.13+z+d),(1.15,1,.72)) for d in(-.022,.022)]
    elif art=='lippen': sweep(h,[(-.085,-.285,-.115+z),(0,-.312,-.145+z),(.085,-.285,-.115+z)],[.012,.036,.012],mat(c,.25,0,0,0,1))
def backen(k,c='#ff8a80',r=.055): [ball(k.h,r,mat(c,.6),(sx*.2,-.222 if not k.fat else -.262,-.05),(1,.4,.75),(0,0,sx*.6)) for sx in(-1,1)]
def bart(k,c,art='schnauzer'):
    h=k.h; m=mat(c,.75)
    if art=='schnauzer': [sweep(h,[(0,-.32,-.07),(sx*.09,-.33,-.095),(sx*.18,-.28,-.1)],[.036,.05,.012],m) for sx in(-1,1)]
    elif art=='voll': [ball(h,.08,m,(sin(a)*.215,-cos(a)*.19-.04,-.2-.08*cos(a)),(1,.85,1.15)) for a in[-1.35+i*.27 for i in range(11)]]; [sweep(h,[(0,-.32,-.07),(sx*.09,-.33,-.09),(sx*.19,-.27,-.11)],[.036,.048,.02],m) for sx in(-1,1)]
    elif art=='stoppel':
        R=random.Random(3)
        for i in range(70):
            a=R.uniform(-1.2,1.2); z=R.uniform(-.27,-.1); r=sqrt_(max(0,1-((z+.135)/.162)**2)); ball(h,.007,m,(sin(a)*.257*r,-.05-cos(a)*.226*r,z))
    elif art=='chili': [sweep(h,[(0,-.32,-.075),(sx*.1,-.335,-.1),(sx*.22,-.27,-.09),(sx*.31,-.2,.0),(sx*.3,-.2,.06)],[.035,.056,.046,.028,.004],m) for sx in(-1,1)]
sqrt_=math.sqrt
def haar(k,art,c,m=None):
    h=k.h; m=m or mat(c,.6)
    if art in('kurz','tolle','lang','dutt','zopf','bob','wuschel','weg','hut'): ball(h,.318,m,(0,.055,.09),(1.01,.95,.92))
    if art=='kurz': ball(h,.14,m,(.08,-.17,.3),(1.4,.9,.6))
    elif art=='tolle': sweep(h,[(-.2,-.12,.26),(-.06,-.3,.42),(.14,-.26,.52),(.3,-.05,.46)],[.12,.17,.16,.04],m); sweep(h,[(-.24,0,.24),(-.1,-.1,.44),(.1,-.02,.52),(.26,.12,.4)],[.12,.16,.15,.04],m)
    elif art=='lang':
        for sx in(-1,1): sweep(h,[(sx*.05,-.17,.32),(sx*.25,-.14,.22),(sx*.34,.0,.0),(sx*.33,.03,-.25),(sx*.39,.0,-.45)],[.09,.1,.11,.12,.02],m); sweep(h,[(sx*.12,.2,.2),(sx*.2,.24,-.15),(sx*.22,.22,-.5)],[.15,.17,.04],m)
    elif art=='bob':
        for sx in(-1,1): sweep(h,[(sx*.02,-.19,.33),(sx*.24,-.17,.2),(sx*.34,-.03,.0),(sx*.31,-.08,-.2)],[.09,.1,.12,.05],m)
        ball(h,.25,m,(0,.16,-.06),(1.15,.8,1))
    elif art=='hut':
        for sx in(-1,1): sweep(h,[(sx*.31,-.06,.12),(sx*.35,-.03,-.05),(sx*.31,-.08,-.24)],[.05,.1,.04],m)
        ball(h,.25,m,(0,.16,-.06),(1.15,.8,1))
    elif art=='dutt': ball(h,.16,m,(0,.14,.42)); torus(h,.1,.03,m,(0,.12,.34)); [sweep(h,[(0,-.16,.33),(sx*.2,-.16,.24),(sx*.3,-.02,.08)],[.07,.08,.03],m) for sx in(-1,1)]
    elif art=='zopf': sweep(h,[(0,.3,.25),(.05,.5,.3),(.08,.58,.05),(.12,.55,-.2)],[.08,.12,.12,.01],m); torus(h,.08,.03,mat('#ff4a8a',.4),(0,.36,.27),(pi/2,0,0)); [sweep(h,[(0,-.16,.33),(sx*.2,-.16,.24),(sx*.3,-.02,.1)],[.06,.07,.02],m) for sx in(-1,1)]
    elif art=='wuschel':
        R=random.Random(5)
        for i in range(34):
            a=R.uniform(0,6.28); b=R.uniform(.05,1.5); d=V((cos(a)*cos(b),sin(a)*cos(b)*.95+.12,sin(b)))
            if d.y<-.55 and d.z<.68: continue
            e=d+V((R.uniform(-.3,.3),R.uniform(-.3,.3),.25)); sweep(h,[d*.27+V((0,0,.06)),d*.36+V((0,0,.08)),e*.42+V((0,0,.08))],[.07,.055,.004],m,seg=10,n=3)
    elif art=='locken':
        R=random.Random(6); ball(h,.31,m,(0,.07,.1),(1.03,.95,.95))
        for i in range(70):
            a=R.uniform(0,6.28); b=R.uniform(-.25,1.55); d=V((cos(a)*cos(b),sin(a)*cos(b),sin(b)))
            if d.y<-.35 and d.z<.72: continue
            ball(h,R.uniform(.075,.11),m,d*.33+V((0,.04,.09)))
    elif art=='kranz': [ball(h,.09,m,(sin(a)*.29,-cos(a)*.27+.02,.0+.03*(i%2)),(1,1,1.1)) for i,a in enumerate([1.35+j*.3 for j in range(12)])]
    elif art=='iro': ball(h,.306,mat('#4a3a3a',.8),(0,.04,.06),(1,.95,.93)); [prism(h,[(-.075,0),(.075,0),(.02,.4),(-.02,.4)],.13,m,(0,-.2+i*.095,.24+.07*sin(i*.7)),(.55-i*.24,0,0),bev=.02) for i in range(7)]
def brille(k,R,rahmen,glas=None,rund=True,r=.016,loc=0):
    h=k.h
    for sx in(-1,1):
        if rund: torus(h,R,r,rahmen,(sx*.118,-.312,.08),(pi/2,0,0)); glas and cyl(h,R,.02,glas,(sx*.118,-.31,.08),(pi/2,0,0))
        else: box(h,(R*2.1,.035,R*1.5),rahmen,(sx*.13,-.315,.08),(0,0,sx*.12),bev=.02); glas and box(h,(R*1.8,.03,R*1.2),glas,(sx*.13,-.326,.08),(0,0,sx*.12),bev=.014)
        sweep(h,[(sx*(.118+R*.95),-.3,.09),(sx*.3,-.12,.09),(sx*.31,.04,.07)],.012,rahmen,n=3)
    box(h,(.07,.02,.018),rahmen,(0,-.325,.09),bev=.006)
def sonnig(k,c='#1a1220',r='#1a1220',R=.12): brille(k,R,mat(r,.15,0,0,0,1),mat(c,.03,0,0,0,1),True,.02)
def tropfen(k,n=3):
    for p,q in(((-.27,-.2,.25),.036),((.31,-.14,.17),.04),((-.37,-.05,.38),.03),((.4,-.0,.36),.034))[:n+1]: ball(k.h,q,mat('#8fe0ff',.05,0,.25,0,1),p,(1,.8,1.5))
def eile(k,c='#ffffff'):
    m=mat(c,.5,0,.5)
    for x,z,l in((-.36,1.5,.55),(.36,1.2,.5),(-.38,.85,.6),(.34,.55,.45)): sweep(k.g0,[(x,.42,z),(x,.42+l*.5,z),(x,.42+l,z)],[.004,.03,.004],m,n=2,seg=8)
    for p,r in(((-.2,.55,.12),.13),((.12,.68,.1),.11),((-.05,.85,.17),.09),((.28,.5,.07),.08)): ball(k.g0,r,mat('#fff6e8',.9),p)
def hicks(k,c=('#fff3a0','#c8f0ff')):
    for (x,y,z),r in(((.22,-.4,.05),.045),((.33,-.42,.17),.06),((.42,-.38,.34),.08)): ball(k.h,r,mat('#e8fbff',.05,0,.15,.6,1),(x+.13,y,z+.06))
    for i in range(4): a=i*pi/2+.5; stern(k.h,.065,mat('#ffd52e',.3,0,.5),(cos(a)*.36,sin(a)*.3,.5+.05*sin(a*2)),(0,.3*i,0),.03)
def phone(p,loc,rot=(0,0,0),c='#1c1c26',s=1): g=grp(p,loc,rot,s); box(g,(.14,.026,.27),mat(c,.2,0,0,0,1),bev=.012); box(g,(.12,.006,.235),mat('#7ad8ff',.2,0,1.2),(0,.013,0),bev=.002); [ball(g,.016,BL(),(-.04,-.014,.1-.04*i),(1,.5,1)) for i in range(2)]; return g
def flasche(p,loc,rot=(0,0,0),c='#2f7a3a',et='#fff1c8',s=1): g=grp(p,loc,rot,s); lathe(g,[(0,-.16),(.06,-.16),(.065,-.15),(.065,.06),(.03,.14),(.026,.23),(.032,.235),(.032,.255),(0,.255)],mat(c,.05,0,0,.35,1)); cyl(g,.067,.1,mat(et,.6),(0,0,-.04),bev=.002); return g
def krug(p,loc,rot=(0,0,0)): g=grp(p,loc,rot); cyl(g,.1,.22,mat('#ffb21e',.05,0,.1,.2,1),(0,0,0)); [ball(g,.055,mat('#fffdf4',.8),(cos(a)*.06,sin(a)*.06,.12+.015*(a%2))) for a in range(6)]; ball(g,.07,mat('#fffdf4',.8),(0,0,.14)); torus(g,.07,.018,mat('#fff0c0',.1,0,0,0,1),(.13,0,0),(pi/2,0,0)); [cyl(g,.103,.02,mat('#fff0c0',.1,0,0,0,1),(0,0,z)) for z in(-.105,.09)]; return g
def tasche(p,loc,c,s=1,rot=(0,0,0)): g=grp(p,loc,rot,s); prism(g,[(-.17,-.2),(.17,-.2),(.13,.04),(-.13,.04)],.12,mat(c,.35,0,0,0,.6),bev=.04); torus(g,.09,.014,mat(c,.4),(0,0,.04),(pi/2,0,0),a0=0,a1=pi); ball(g,.025,brass(),(0,-.07,.0)); return g
def eis(p,loc,cs=('#ff9ac8',),s=1,rot=(0,0,0)): g=grp(p,loc,rot,s); lathe(g,[(0,-.2),(.012,-.2),(.075,0),(.08,.01),(.07,.01),(0,0)],waffle(8,4)); [ball(g,.078,mat(c,.45),(0,0,.05+i*.1)) for i,c in enumerate(cs)]; return g
def hut_stroh(k,band='#e8391c',c='#f0cf7a',R=.56): g=grp(k.h,(0,.02,.2),(-.12,0,0)); m=noisy(c,'#dcb458',30,.8); lathe(g,[(.2,.03),(.32,.0),(R*.85,-.01),(R,.03),(R*.98,.05),(.32,.04)],m,sm=2); lathe(g,[(.29,.02),(.28,.15),(.2,.24),(0,.26)],m,sm=3); cyl(g,.297,.07,mat(band,.6),(0,0,.06)); return g
def kappe(k,c,schirm=None,rueck=False): g=grp(k.h,(0,.02,.13),(-.08,0,pi if rueck else 0)); lathe(g,[(.325,.0),(.32,.12),(.23,.25),(0,.3)],mat(c,.6),sm=3); prism(g,[(-.25,0),(-.2,.17),(0,.24),(.2,.17),(.25,0)],.035,mat(schirm or c,.5),(0,-.24,.03),(pi/2+.12,0,0),bev=.012); ball(g,.03,mat(schirm or c,.5),(0,0,.3)); return g
def kopfhoerer(k,c='#ff4a8a',katze=False):
    h=k.h; torus(h,.37,.03,mat('#2a2434',.3,0,0,0,1),(0,.02,.06),(pi/2,0,0),a0=0,a1=pi); [(cyl(h,.12,.09,mat(c,.3,0,0,0,1),(sx*.36,.02,.02),(0,pi/2,0),bev=.03),cyl(h,.075,.1,mat('#ffffff',.3,0,.6),(sx*.365,.02,.02),(0,pi/2,0),bev=.02)) for sx in(-1,1)]
    if katze: [prism(h,[(-.08,0),(.08,0),(sx*.03,.16)],.06,mat(c,.3,0,.3,0,1),(sx*.23,-.1,.42),(0,sx*.4,0),bev=.02) for sx in(-1,1)]
def kette(k,r=.016,m=None,z0=1.06,z1=.8,w=.5,n=17,kugel=False):
    for i in range(n): a=-w*1.6+i*w*3.2/(n-1); z=z1+(z0-z1)*(abs(a)/(w*1.6))**1.6; ball(k.g,r,m or brass(),on(k,z,a,.02))
def sockel(p,loc,c,r=.66): lathe(p,[(0,0),(r+.06,0),(r+.09,.03),(r+.09,.1),(r+.05,.14),(0,.14)],mat(c,.35,0,0,0,.7),loc); lathe(p,[(0,.14),(r,.14),(r-.02,.165),(0,.165)],mat('#fff4e0',.5),loc)
def buehne(figs,out,bg,sock,size=(2600,1000),samples=40,abst=1.62,test=False,extra=None,sr=.66):
    n=len(figs); X=[(i-(n-1)/2)*abst for i in range(n)]; root=grp()
    for x,f in zip(X,figs): sockel(root,(x,0,-.165),sock,sr); g=grp(root,(x,0,0)); f(g)
    if extra: extra(root,X)
    W=n*abst+(.8 if abst>1.7 else .5); fl=noisy(bg,bg,1,.9)
    bm=bmesh.new(); pr=[(-60,0),(3,0)]+[(3+4*sin(t*pi/20),4-4*cos(t*pi/20)) for t in range(1,11)]+[(7,30)]; vs=[[bm.verts.new((x,y,z)) for y,z in pr] for x in(-40,40)]
    for i in range(len(pr)-1): bm.faces.new((vs[0][i],vs[1][i],vs[1][i+1],vs[0][i+1]))
    add(fin(bm),mat(bg,.95),root,(0,0,-.166),(0,0,0),1)
    asp=size[0]/size[1]; Hh=W/asp; lens=85; d=W*lens/36
    cz=-.78+Hh/2; c=scene((0,-d,cz+1.1),(0,0,cz),lens,sun=(48,0,-32),energy=2.3,size=size,sky=('#fff1e0','#ffe2c4'),skye=.45,samples=samples,out=out,angle=8,look_='AgX - Medium High Contrast',exposure=0)
    area((-W*.7,-5,5),(0,0,.8),4,250,(1,.95,.88)); area((W*.6,3.5,4.5),(0,0,1),3,260,(.85,.92,1)); area((0,-7,1.2),(0,0,.9),5,60)
    S=bpy.context.scene; S.cycles.use_adaptive_sampling=True; S.cycles.adaptive_threshold=.03
    if test: S.render.resolution_percentage=50; S.cycles.samples=12
    bpy.context.view_layer.update()
    from bpy_extras.object_utils import world_to_camera_view as wv
    pos=[wv(S,c,V((x,-.75,-.16))) for x in X]; bpy.ops.render.render(write_still=True); return [(p.x,1-p.y) for p in pos]
