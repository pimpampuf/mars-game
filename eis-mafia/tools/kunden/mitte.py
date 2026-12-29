import sys,json
from kunden import *
def m_chili(p):
    k=kunde(p,skin=A_,top=mat('#5a86b0',.75),hose=mat('#4a4f60',.7),**H); haar(k,'kurz','#6a4326'); nett(k,'#6a4326'); bahn(k,[.45,.62,.8,1.0],0,.012,steel(),.006); r=mat('#e0200f',.18,0,0,0,1)
    sweep(k.h,[(.31,.02,.16),(.36,-.1,.16),(.41,-.2,.1),(.43,-.27,-.04)],[.05,.06,.048,.004],r); sweep(k.h,[(.31,.02,.16),(.32,.08,.24)],[.022,.016],mat('#3f8a2a',.5),n=1); ball(k.h,.045,mat('#3f8a2a',.5),(.31,.015,.165),(1,.6,1))
def m_ink(p):
    k=kunde(p,skin=D_,form='weit',top=mat('#8a7a68',.75),hose=mat('#4a5a7a',.7),schuh=WS(),lh=(-.58,-.2,.58),rh=(.58,-.2,.58)); haar(k,'weg','#1c1210'); g=grp(k.h,(0,.02,.13),(-.1,0,0)); m=stripes('#5a7a6a','#4c6a5c',30,.4); lathe(g,[(.335,0),(.33,.14),(.24,.27),(0,.33)],m,sm=3); torus(g,.325,.045,mat('#5a7a6a',.9),(0,0,.02)); nett(k,INK,'schief',-.02); t=mat('#8d55e0',.3,0,0,0,.7)
    P=[(.24,-.13,.16),(.35,-.2,.1),(.37,-.2,-.06),(.34,-.2,-.2),(.41,-.21,-.29),(.5,-.21,-.24),(.47,-.21,-.17)]; sweep(k.h,P,[.05,.056,.05,.042,.034,.024,.008],t); [ball(k.h,.015,mat('#f0b8ff',.4),q) for q in((.36,-.255,.05),(.362,-.25,-.04),(.35,-.243,-.12))]
def m_cheese(p):
    k=kunde(p,skin=E_,w=1.06,top=mat('#7a9ab0',.8),hose=mat('#6a5a48',.7),lh=(-.58,-.2,.58),rh=(.58,-.2,.58)); haar(k,'weg','#c8924a'); nett(k,'#a87434'); c=mat('#ffd21e',.55); g=kappe(k,'#ffd21e','#ffd21e'); [ball(g,r,mat('#b8780e',.7),(sin(a)*R,-cos(a)*R,z),(1,1,1)) for a,z,R,r in((.45,.11,.297,.06),(-.3,.14,.288,.05),(-.95,.09,.3,.055),(.08,.215,.23,.045),(1.05,.17,.27,.05))]
def m_atom(p):
    k=kunde(p,skin=B_,top=stripes('#f4efe2','#8a9aa8',8,.35,1),arm=stripes('#f4efe2','#8a9aa8',7,.35,1),hose=mat('#5a4a40',.7),**H); haar(k,'zopf','#7a3a1c'); nett(k,'#7a3a1c'); brille(k,.108,mat('#2a2a30',.3),mat('#7dff2a',.15,0,0,0,.6),True,.018)
def m_uni(p):
    k=kunde(p,skin=C_,form='kleid',top=mat('#6a9a8a',.75),hose=mat('#3a4450',.7),**H); haar(k,'lang','#3a1c14'); nett(k,'#3a1c14'); torus(k.g,.285,.025,mat('#4a7a6a',.6),(0,0,.71),s=(1,.93,1))
    for i,c in enumerate(('#ff5a7a','#ffd23a','#6ae0ff','#b88aff')): d=i*.042; sweep(k.h,[(.1+d*.7,-.235+d*.2,.33-d*.35),(.24+d*.6,-.235+d*.3,.22-d*.1),(.33+d*.5,-.13,.0),(.32+d*.6,-.12,-.25),(.35+d*.7,-.13,-.45)],[.02,.034,.034,.034,.006],mat(c,.45),seg=12)
def m_gold(p):
    k=kunde(p,skin=D_,form='weit',top=mat('#6a7a4a',.8),hose=mat('#4a4a52',.7),lh=(-.58,-.2,.58),rh=(.58,-.2,.58)); torus(k.g,.24,.07,mat('#6a7a4a',.8),(0,.03,1.1)); haar(k,'kurz','#1c1210'); augen(k,'normal',.22,INK,-.05,.02); nase(k,.06); mund(k,'grins','#ffc62e'); [torus(k.h,.045,.014,G(),(sx*.325,-.03,-.1),(0,0,pi/2+sx*.5)) for sx in(-1,1)]
def m_mint(p):
    c=mat('#c86a5a',.75); k=kunde(p,skin=A_,top=c,hose=mat('#4a5670',.7),schuh=mat('#6a4a34',.5),**H); haar(k,'weg','#a8582a'); nett(k,'#a8582a'); bart(k,'#a8582a','stoppel'); f=grp(k.h,(.12,-.42,-.2),(0,.35,0)); s=mat('#8ab4cc',.2,.5)
    ball(f,.06,s,(.03,0,0),(1.9,.7,.95)); prism(f,[(.12,0),(.22,.075),(.19,0),(.22,-.075)],.03,s,bev=.008); f2=grp(k.h,(.0,-.36,-.145),(0,.35,0)); sweep(k.h,[(.03,-.3,-.14),(.08,-.4,-.18)],.022,s,n=1); ball(f,.015,BL(),(-.03,-.045,.012)) if 0 else None
def m_soap(p):
    k=kunde(p,skin=E_,form='mantel',top=mat('#a87a5a',.75),hose=mat('#3a3444',.7),schuh=mat('#5a3a30',.4),**H); haar(k,'bob','#5a3420'); nett(k,'#5a3420','lippen'); knoepfe(k,(.4,.55,.7,.85),'#f0e0c0'); w=mat('#f8fdff',.35); b=mat('#cfeeff',.05,0,.15,.5,1)
    [ball(k.h,r,w,q) for q,r in(((-.12,-.13,.37),.075),((-.02,-.12,.41),.09),((.09,-.1,.39),.08),((.03,-.02,.44),.09),((-.09,0,.42),.08),((.16,0,.37),.065),((-.19,-.08,.33),.05))]; [ball(k.h,r,b,q) for q,r in(((.24,-.16,.42),.05),((.33,-.1,.53),.035),((-.24,-.14,.48),.04))]
S_A=[('Die Scharfen','Chili hinterm Ohr',m_chili),('Tiefsee-Bande','Tentakel unter der Mütze',m_ink),('Käsebarone','Käse-Kappe',m_cheese),('Die Strahlenden','grüne Brillengläser',m_atom)]
S_B=[('Einhörner','bunte Strähnen',m_uni),('Goldjungs','goldene Zähne',m_gold),('Heringe','Fisch im Mund',m_mint),('Saubermänner','Schaum im Haar',m_soap)]
def fenster(root,X):
    w=(X[-1]-X[0])/2+1.2
    box(root,(2*w,.6,.09),wood(),(0,-1.05,1.03),bev=.03); box(root,(2*w,.1,1.2),mat('#d8351c',.4),(0,-1.0,.4),bev=.02)
    for x in(-w,w): box(root,(.22,.2,3),mat('#d8351c',.4),(x,-1.0,1.6),bev=.04)
    n=17
    for i in range(n): x=-w+(i+.5)*2*w/n; m=mat('#e8391c',.5) if i%2==0 else mat('#fffaf0',.5); box(root,(2*w/n+.002,.06,.42),m,(x,-1.1,2.46),bev=.01); cyl(root,w/n-.002,.045,m,(x,-1.1,2.25),(pi/2,0,0),bev=.01)
if __name__=='__main__':
    key=sys.argv[1]; test='test' in sys.argv; S=S_A if key[0]=='a' else S_B; fe=key[1]=='f'; kit.reset(); kit.C=bpy.context.scene.collection
    if fe:
        import figur; f0=figur.scene
        def sc(cam,look,lens,**kw): kw['size']=(2600,900); return f0((0,-9.5,2.35),(0,-.4,1.55),52,**kw)
        figur.scene=sc
    pos=buehne([f for *_,f in S],'/tmp/out/m%s_roh.png'%key,'#8a9ab0','#4a5668',size=(2600,1180),abst=1.62,test=test,extra=fenster if fe else None); json.dump(dict(pos=pos,n=[(a,b) for a,b,_ in S]),open('/tmp/out/m%s.json'%key,'w'))
