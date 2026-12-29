"""Macht aus den Kunden-Entwürfen (kunden.py, figur.py) bewegliche Figuren fürs Spiel.
Aufruf: python tools/kunden/bau.py <Ausgabeordner> [Name ...]   danach add_models.gd mit dem Ordner
Jede Figur wird zerlegt: Kopf, Rumpf, was sie in den Händen hält, was neben ihr am Boden steht. Arme und Beine baut diese Datei
passend zu Kleidung und Haut neu, weil Puppet sie selbst bewegt. Gleiche Teile werden nur einmal gespeichert."""
import sys, os, json, hashlib, numpy as np
HERE=os.path.dirname(os.path.abspath(__file__)); sys.path[:0]=[HERE,os.path.join(HERE,'..')]
OUT=sys.argv[1]; NUR=sys.argv[2:]; os.makedirs(OUT,exist_ok=True); sys.argv=['export.py',OUT]
import export as X, kit, figur, kunden, mitte
from figur import *
X.CLS.update(glitter=9,punkte=10,karo=11); HZ=X.HZ
# im Spiel sind die Beine länger, Kleider reichen darum tiefer
P['robe'][0:3]=[(0,-.28),(.57,-.28),(.47,.05)]; P['kleid'][0:3]=[(0,.03),(.48,.03),(.42,.25)]; P['mantel'][0:3]=[(0,.08),(.46,.08),(.42,.36)]
_pat=figur.pat
def pat(kind,a,b,n=20,rough=.6,metal=0): m=_pat(kind,a,b,n,rough,metal); kit.SPEC[m.name]=dict(c=a,c2=b,r=rough,cls=kind,e=metal,n=n,uv='UV'); return m
kunden.pat=pat; kunden.eile=lambda *a,**k:None
def hicks(k): [stern(k.h,.065,mat('#ffd52e',.3,0,.5),(cos(i*pi/2+.5)*.36,sin(i*pi/2+.5)*.3,.5+.05*sin(i*pi+1)),(0,.3*i,0),.03) for i in range(4)]
kunden.hicks=hicks; CUR=[None]; HAAR=[None]
def kunde(p,loc=(0,0,0),yaw=0,s=1,skin=A_,form='m',w=1,top=None,hose=None,arm=None,kurzarm=False,shorts=False,schuh=None,sohle='#4a2c20',lh=(-.56,-.16,.56),rh=(.56,-.16,.56),feet=None,lean=0,head=0,hs=1,z=0,cuff=None,hand_=None,legs=True,socke=None):
    k=K(); k.skin=sk=mat(skin,.5,sss=.12); k.sk=skin; fat=form in('fett','kurz'); k.fat=fat; k.w=w; k.prof=P[form]; k.klein=s; k.form=form
    g0=k.g0=grp(p,(0,0,0),(0,0,0),1 if not fat else (1.16,1.14,1.02)); g=k.g=grp(g0); top=top or mat('#5aa0d8',.6); hose=hose or (mat('#3a4a6a',.65) if legs else top); arm=arm or top; k.sm=4 if fat else 3
    lathe(g,k.prof,top,s=(w,w*.93,1),sm=k.sm,ang=80)
    if form in('m','fit','weit'): lathe(g,[(0,.24),(.2,.25),(.31,.33),(.345,.46),(.33,.52),(0,.52)],hose,sm=2,ang=80,s=(w,w*.95,1))
    if fat: lathe(g,[(0,.18),(.36,.19),(.55,.28),(.64,.44),(0,.46)],hose,sm=3,ang=80,s=(w,w*.93,1))
    if form=='kurz': lathe(g,[(0,.4),(.63,.42),(.70,.52),(.67,.62),(0,.62)],sk,sm=3,ang=80,s=(w,w*.93,1)); ball(g,.03,mat('#7a4030',.7),(0,-.69*w*.93-.005,.51),(1,.4,1)); torus(g,.7*w,.022,top,(0,0,.57),s=(1,.93,1))
    for sx in(-1,1): ball(g,.145 if not fat else .2,arm,(sx*(.27*w if not fat else .38),0,.95))
    k.lh=V(lh); k.rh=V(rh); k.hg=(V(rh),V((0,-1,0))); k.arm_=[(V((-9,0,0)),V((-9,0,0)))]*2; h=k.h=grp(g,(0,0,0),(0,0,0),hs)
    ball(h,.3,sk,(0,0,.02),(1,.94,1)); ball(h,.225,sk,(0,-.05,-.135),(1.14,1,.72))
    for sx in(-1,1): ball(h,.072,sk,(sx*.3,.02,0),(.5,.8,1.1))
    if fat:
        for sx in(-1,1): ball(h,.17,sk,(sx*.2,-.12,-.1),(1,1,.95))
        for r,zz in((.3,-.25),(.37,-.35)): ball(h,r,sk,(0,.02,zz),(1.05,.95,.42))
    k.m=dict(top=top,hose=hose,arm=arm,kurz=kurzarm,shorts=shorts,schuh=schuh or mat(INK,.18,0,0,0,1),sohle=sohle,cuff=cuff or arm,hand=hand_ or sk,socke=socke); CUR[0]=k; return k
kunden.kunde=mitte.kunde=kunde
_haar=kunden.haar
def haar(k,art,c,m=None):
    HAAR[0]=c; q=kit.Q; kit.Q=q*(.62 if art in('locken','wuschel') else 1); _haar(k,art,c,m); kit.Q=q
kunden.haar=mitte.haar=haar
# winzige Kugeln (Blüten, Stoppeln, Knöpfe) mit wenig Ecken
def ball(p,r,m,loc=(0,0,0),s=1,rot=(0,0,0),u=28,v=18): return kit.ball(p,r,m,loc,s,rot,8 if r<.012 else 12 if r<.03 else u,6 if r<.012 else 8 if r<.03 else v)
figur.ball=kunden.ball=mitte.ball=ball
def selfie(k,a,loc,rot=(0,0,0),c='#ff6fa0'): g=grp(k.g); g['hand']='l'; sweep(g,[a,loc],.014,steel(),n=1); return phone(g,V(loc)+V((0,0,.08)),rot,c,1.15)
kunden.selfie=selfie
# ---------- was wohin gehört. haupt: welche Entwurfshand das Ding trägt, das immer zu sehen ist (l oder r)
HAUPT=dict(popstar='r',kicker='l',koch='l',oma1='l',oma4='r',oma5='l',beauty='l')
RUMPF=dict(rocker=1); WEG={'fitness':2}
STOCK=dict(oma1=1)
FARBE=dict(n_pulli={'#3c8458':1},n_kapuze={'#dc7a8c':1},n_latzhose={'#426498':2},n_streifen={'#d8604a':1},n_kleid={},n_hemd={})
TINT={}
def mid(m):
    s=dict(kit.SPEC[m.name]); ta=tb=0
    if TINT and s['cls'] in('std','stripe','punkte','karo'):
        ta=TINT.get(s['c'],0); tb=TINT.get(s.get('c2'),0)
        if s['cls']=='std' and ta: s.update(cls='tint',e=ta-1,c='#808080'); ta=0
    key=json.dumps([s,ta,tb],sort_keys=True)
    if key not in X.MID:
        X.MID[key]=len(X.MAT); l=lambda c:list(lin(c)[:3])
        X.MAT.append(dict(c=l(s['c']),r=s['r'],c2=l(s.get('c2',s['c'])),p=s['e'],k=X.CLS[s['cls']],n=s.get('n',1),shirt=l(s.get('shirt','#ffffff')),tie=l(s.get('tie','#ffffff')),lap=l(s.get('lap','#ffffff')),ta=ta,tb=tb))
    return X.MID[key],s
def netz(objs,off=(0,0,0),nur=None):
    """Dreiecke mehrerer Objekte, verschoben um -off"""
    dg=bpy.context.evaluated_depsgraph_get(); V_=[]
    for o in objs:
        if o.type not in('MESH','FONT','CURVE'): continue
        ev=o.evaluated_get(dg); me=ev.to_mesh(); me.calc_loop_triangles()
        if not me.loop_triangles: continue
        n=len(me.vertices); co=np.empty(n*3,'f'); me.vertices.foreach_get('co',co); co=co.reshape(-1,3); loc=co.copy(); W=np.array(o.matrix_world); R=W[:3,:3]; co=co@R.T+W[:3,3]-np.array(off)
        nl=len(me.loops); no=np.empty(nl*3,'f'); me.corner_normals.foreach_get('vector',no); no=no.reshape(-1,3)@np.linalg.inv(R); no/=np.linalg.norm(no,axis=1,keepdims=True)+1e-9
        vi=np.empty(nl,'i'); me.loops.foreach_get('vertex_index',vi); tri=np.empty(len(me.loop_triangles)*3,'i'); me.loop_triangles.foreach_get('loops',tri)
        i,s=mid(o.material_slots[0].material); uv=np.zeros((nl,2),'f')
        if me.uv_layers and s.get('uv')!='Object': me.uv_layers[0].uv.foreach_get('vector',(b:=np.empty(nl*2,'f'))); uv=b.reshape(-1,2).copy()
        c=s['cls']; L=loc[vi]; d=loc.max(0)-loc.min(0)
        if c=='stripe': uv=np.stack([(uv[:,s['ax']] if s['uv']=='UV' else L[:,s['ax']])*s['n'],uv[:,1]],1)
        elif c=='waffle': uv=uv*[s['n'],s['mm']] if s['uv']=='UV' else np.stack([L[:,0]*s['n'],L[:,2]*s['n']],1)
        elif c=='karo': uv=uv*[s['n'],s['n']*.4]
        elif c=='punkte': uv=uv*[max(4,round(3.1*max(d[0],d[1])*s['n'])),max(2,round(d[2]*s['n']))]
        a=np.concatenate([co[vi],no,uv,np.full((nl,1),i+.5)],1)[tri]
        if np.linalg.det(R)<0: a=a.reshape(-1,3,9)[:,::-1].reshape(-1,9)
        V_.append((a.astype('f'),c=='glass')); ev.to_mesh_clear()
    return V_
def schreib(name,V_):
    raw=hashlib.md5(b''.join(a.tobytes() for a,_ in V_)).hexdigest()[:10]
    if name is None: name='l_'+raw
    if name in X.MAN: return name
    sf=[]
    for g in(False,True):
        A=[a for a,x in V_ if x==g]
        if not A: continue
        A=np.concatenate(A); A=np.stack([-A[:,0],A[:,2],A[:,1],-A[:,3],A[:,5],A[:,4],A[:,6],A[:,7],A[:,8]],1)
        u,ix=np.unique(np.round(A,4),axis=0,return_inverse=True); ix=ix.reshape(-1,3)[:,::-1].reshape(-1)
        sf.append(dict(glass=g,off=X.BIN.tell(),nv=len(u),ni=len(ix))); X.BIN.write(u.astype('<f4').tobytes()); X.BIN.write(ix.astype('<i4').tobytes())
    X.MAN[name]=sf; return name
def tris(n): return sum(s['ni'] for s in X.MAN[n])//3
def unter(o): return [o]+list(X.rec(o))
def abstand(objs,p):
    pts=[]
    for o in objs:
        if o.type=='EMPTY': continue
        pts+= [o.matrix_world@V(c) for c in o.bound_box] if o.type!='MESH' else [o.matrix_world@v.co for v in o.data.vertices]
    if not pts: return 9,9
    c=sum(pts,V((0,0,0)))/len(pts); return min((q-p).length for q in pts),(c-p).length
def glieder(k,fig):
    """Arme, Beine, Füße, Hände: jeweils im Nullpunkt des Gelenks"""
    m=k.m; sk=k.skin; f=k.fat; q=1.5 if f else 1; o={}
    def teil(n,fn):
        r=grp(); fn(r); bpy.context.view_layer.update(); o[n]=schreib(None,netz(X.rec(r)))
    sw=lambda r,z,R,mm:sweep(r,[(0,0,x) for x in z],R,mm,seg=20,n=3,ang=80)
    if m['kurz']:
        teil('uarm',lambda r:(sw(r,(.02,-.12,-.31),[.12*q,.115*q,.1*q],sk),sw(r,(.03,-.08,-.2),[.142*q,.14*q,.15*q],m['arm'])))
        teil('farm',lambda r:(sw(r,(0,-.15,-.28),[.1*q,.1*q,.08*q],sk),ball(r,.1*q,sk,u=20,v=12)))
    else:
        teil('uarm',lambda r:sw(r,(.02,-.1,-.31),[.135*q,.13*q,.112*q],m['arm']))
        teil('farm',lambda r:(sw(r,(0,-.15,-.27),[.112*q,.108*q,.1*q],m['arm']),ball(r,.112*q,m['arm'],u=20,v=12),cyl(r,.092*q,.07,m['cuff'],(0,0,-.28))))
    if f: TR,SR=[.27,.26,.2],[.2,.19,.16]
    else: TR,SR=[.18,.165,.14],[.14,.132,.125]
    if m['shorts']:
        teil('thigh',lambda r:(sw(r,(.0,-.12,-.27),[x*.75 for x in TR],sk),sw(r,(.05,-.08,-.19),[TR[0],TR[0]*.97,TR[0]*.98],m['hose'])))
        teil('shin',lambda r:(sw(r,(0,-.12,-.25),[x*.75 for x in SR],sk),ball(r,SR[0]*.75,sk,u=20,v=12),m['socke'] and sw(r,(-.12,-.2,-.26),[SR[2]*.84,SR[2]*.82,SR[2]*.8],m['socke'])))
    else:
        teil('thigh',lambda r:sw(r,(.05,-.1,-.27),TR,m['hose'])); teil('shin',lambda r:(sw(r,(0,-.14,-.25),SR,m['hose']),ball(r,SR[0],m['hose'],u=20,v=12)))
    def fuss(r):
        s=grp(r,(0,0,0),(0,0,0),1.12 if f else 1); ball(s,.15,m['schuh'],(0,-.09,-.025),(.82,1.35,.62)); box(s,(.23,.36,.05),mat(m['sohle'],.6),(0,-.08,-.08),bev=.024); ball(s,.11,m['socke'] or (sk if m['shorts'] else m['hose']),(0,.02,.02),(1.05,1.05,.8))
        if fig=='pyjama': [ball(s,.05,m['schuh'],(sx*.06,-.13,.09),(.7,.7,1.6)) for sx in(-1,1)]
        if fig=='oma5': cyl(s,.13,.2,m['schuh'],(0,.01,.07),r2=.14)
    teil('foot',fuss)
    for sx,n in((-1,'l'),(1,'r')): teil('hand_'+n,X.handb(sx,False,lambda:m['hand'])); teil('open_'+n,X.handb(sx,True,lambda:m['hand']))
    return o
FIGS={}
def figur_bauen(name,fn,tint=False,q=.6):
    global TINT
    kit.reset(); kit.C=bpy.context.scene.collection; kit.Q=q; root=grp(); TINT={}; fn(root); k=CUR[0]; bpy.context.view_layer.update(); fid=fn.__name__
    if tint:
        TINT={v:s for v,s in ((HAAR[0],4),(kit.SPEC[k.m['hose'].name]['c'],2),(kit.SPEC[k.m['top'].name]['c'],1),(k.sk,3)) if v!='#ffffff'}
        if fid=='n_rentner': TINT.pop(HAAR[0],None)
        TINT.update(FARBE.get(fid,{}))
    kopf=[o for o in X.rec(k.h)]; T=[]; hd={'l':[],'r':[]}; bod=[]
    sc=V((1.16,1.14,1.02)) if k.fat else V((1,1,1)); L=V([a*b for a,b in zip(k.lh,sc)]); R=V([a*b for a,b in zip(k.rh,sc)])
    for c in k.g.children:
        if c==k.h: continue
        al=unter(c); dl,cl=abstand(al,L); dr,cr=abstand(al,R)
        cx=abstand(al,V((-9,0,0)))[0]<4
        if cx: continue            # hing an einem Arm, der anders gebaut wird
        s='l' if dl<=dr else 'r'; d,ce=(dl,cl) if s=='l' else (dr,cr)
        groß=max((o.dimensions.length for o in al if o.type!='EMPTY'),default=0)
        if fid=='ringlicht' and dl<.3 and cl<.6: hd['l']+=al
        elif fid=='pizza' and c.type=='EMPTY' and al[1].matrix_world.translation.y<-.5: hd['l']+=al
        elif c.get('hand'): hd[c['hand']]+=al
        elif fid=='beauty' and dr<.17 and ce<.5: pass
        elif d<.17 and ce<.5 and groß<1.1 and not (name in('vielfrass_4',) and c.type!='EMPTY') and not(fid=='rocker'): hd[s]+=al
        else: T+=al
    for c in k.g0.children:
        if c==k.g: continue
        if fid=='pyjama' or fid=='oma5': continue
        bod+=unter(c)
    e=dict(klein=k.klein,fat=k.fat); kz=.2+(.03 if k.fat else 0)
    e['torso']=schreib('f_%s_torso'%name,netz(T,(0,0,HZ))); e['head']=schreib('f_%s_head'%name,netz(kopf,(0,0,-kz)))
    haupt=HAUPT.get(fid,'l' if hd['l'] else 'r')[0]; neben='r' if haupt=='l' else 'l'; pos={'l':L,'r':R}
    if fid=='oma1': hd['l']=bod; bod=[]; pos['l']=V((-.42,-.55,.83))
    if fid=='pizza': pos[haupt]=V((0,-.56,.84))
    if hd[haupt]: e['ding']=schreib('f_%s_ding'%name,netz(hd[haupt],pos[haupt]))
    if hd[neben]: e['ding2']=schreib('f_%s_ding2'%name,netz(hd[neben],pos[neben]))
    if bod: e['boden']=schreib('f_%s_boden'%name,netz(bod))
    e.update(glieder(k,fid)); FIGS[name]=e
    print(name,fid,{a:tris(b) for a,b in e.items() if isinstance(b,str)},'Hand',{s:len(x) for s,x in hd.items()},flush=True)
if __name__=='__main__':
    n=kunden; A=n.ALLE
    for key,tint in(('normal1',1),('normal2',1),('promi',0),('eilig',0),('vielfrass',0),('oma',0),('influencer',0),('betrunken',0)):
        for i,(_,fn) in enumerate(A[key][4]):
            nm='%s_%d'%(key.rstrip('12') if tint else key,i+(5 if key=='normal2' else 0))
            if not NUR or any(nm.startswith(x) for x in NUR): figur_bauen(nm,fn,tint)
    for f in FAM:
        if not NUR or 'spion' in NUR: figur_bauen('spion_'+f,getattr(mitte,'m_'+f),1)
    X.BIN.close(); json.dump(dict(mats=X.MAT,models=X.MAN,figs=FIGS),open(OUT+'/models_part.json','w')); print('MATS',len(X.MAT),'Netze',len(X.MAN),'Dreiecke',sum(tris(m) for m in X.MAN))
