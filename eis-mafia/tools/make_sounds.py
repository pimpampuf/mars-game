# Berechnet alle Töne und Melodien: python3 tools/make_sounds.py sounds
import numpy as np, sys, os
from scipy.io import wavfile
from scipy.signal import butter, sosfilt
SR=32000; out=sys.argv[1]; os.makedirs(out,exist_ok=True); R=np.random.default_rng(3)
def T(d): return np.arange(int(SR*d))/SR
def env(d,a=.003,k=6): t=T(d); return np.minimum(t/a,1)*np.exp(-k*t/d)
def nz(d): return R.standard_normal(int(SR*d))
def bp(x,lo,hi): return sosfilt(butter(2,[lo,hi],'band',fs=SR,output='sos'),x)
def lp(x,f): return sosfilt(butter(2,f,'low',fs=SR,output='sos'),x)
def hp(x,f): return sosfilt(butter(2,f,'high',fs=SR,output='sos'),x)
def swp(d,f0,f1,k=4): t=T(d); f=f1+(f0-f1)*np.exp(-k*t/d); return np.sin(2*np.pi*np.cumsum(f)/SR)
def mix(*p):
    n=max(int(o*SR)+len(x) for x,o in p); y=np.zeros(n)
    for x,o in p: i=int(o*SR); y[i:i+len(x)]+=x
    return y
def save(n,x,g=.85,fade=True):
    x=np.asarray(x,float); x=np.tanh(x/max(1e-9,np.abs(x).max())*1.25)/np.tanh(1.25)*g
    if fade: k=min(200,len(x)); x[-k:]*=np.linspace(1,0,k)
    wavfile.write(f'{out}/{n}.wav',SR,(x*32767).astype(np.int16))
def bell(f,d,b=1.0): t=T(d); return (np.sin(2*np.pi*f*t+1.6*b*np.exp(-9*t)*np.sin(2*np.pi*f*3.01*t))+.3*np.sin(2*np.pi*f*2*t)*np.exp(-5*t))*np.minimum(t/.002,1)*np.exp(-3.2*t/d)
def tone(f,d,h=(1,.5,.33,.25),a=.01,k=1.5): t=T(d); return sum(c*np.sin(2*np.pi*f*(i+1)*t) for i,c in enumerate(h))*np.minimum(t/a,1)*np.minimum((d-t)/.02,1).clip(0)*np.exp(-k*t/d)
# ---- Schüsse: satter Knall mit nassem Eis-Klatsch
def pop(d,f0,f1,n,lo,hi,k=7): return swp(d,f0,f1,9)*env(d,.001,k)+bp(nz(d),lo,hi)*env(d,.001,k*1.6)*n
ck0=lambda d,f:bp(nz(d),f*.6,f*1.6)*env(d,.0008,7)
bum=lambda d,f0,g:swp(d,f0,38,7)*env(d,.001,5)*g   # tiefer Druck unter jedem Schuss
save('shot_pistol',mix((pop(.2,900,140,.9,900,6000),0),(bum(.22,190,.9),0),(swp(.12,1800,500)*env(.12,.002,5)*.25,.02)),.95)
save('shot_shotgun',mix((pop(.45,420,48,1.6,200,5000,6),0),(bum(.5,170,1.5),0),(lp(nz(.5),700)*env(.5,.002,5)*1.4,.01),(bp(nz(.3),300,1500)*env(.3)*.5,.03)),.99)
save('shot_smg',mix((pop(.11,620,150,1.0,700,5000,6),0),(bum(.12,180,.8),0)),.8)
save('shot_rifle',mix((bum(.6,210,1.4),0),(lp(nz(.7),900)*env(.7,.002,5)*1.1,.02),(pop(.5,700,60,1.4,600,9000,7),0),(bell(2600,.6)*.25,.01),(bp(nz(.6),500,2500)*env(.6)*.35,.05)),.95)
save('shot_launcher',mix((bum(.5,150,1.4),0),(swp(.35,380,70,5)*env(.35,.004,5),0),(bp(nz(.2),200,1200)*env(.2)*.7,0)),.9)
save('cannon',mix((swp(.45,260,45,6)*env(.45,.002,5)*1.3,0),(bp(nz(.35),150,1800)*env(.35)*.9,0),(bp(nz(.25),1500,5000)*env(.25,.03,4)*.25,.04)),.95)
save('splat',mix((bp(nz(.22),250,1600)*env(.22,.002,6),0),(swp(.18,500,90)*env(.18,.003,5)*.8,.005),(bp(nz(.12),900,4000)*env(.12)*.35,.05)))
def boomer(d): return mix((swp(d,130,28,5)*env(d,.002,4)*1.5,0),(lp(nz(d),900)*env(d,.002,5)*2.2,0),(bp(nz(d*.6),900,5000)*env(d*.6,.001,8)*.5,0))
save('bomb',mix((boomer(1.1),0),(bp(nz(.5),2500,9000)*env(.5,.02,5)*.4,.05)),.95); save('explode',mix((boomer(2.0),0),(boomer(1.2)*.6,.14),(lp(nz(1.4),500)*env(1.4,.05,4)*1.2,.2)),.98)
save('stampf',mix((bum(.35,140,1.6),0),(bell(196,.5,2.6)*.8,.004),(bell(311,.35,3)*.5,.01),(bp(nz(.2),300,2200)*env(.2)*.7,0),(ck0(.05,1800),.09),(ck0(.05,1400)*.6,.16)),.95)
save('wumms',mix((bum(.4,120,1.6),0),(bp(nz(.18),400,2600)*env(.18,.001,6)*.6,0)),.9)
save('kopf',mix((bell(1760,.35,1.2),0),(bell(2637,.3,1)*.6,.03),(bp(nz(.08),1200,6000)*env(.08)*.8,0),(bum(.15,260,.8),0)),.8)
save('zisch',bp(nz(.16),1800,7000)*np.sin(np.pi*T(.16)/.16)**3+.5*swp(.16,3800,900,3)*np.sin(np.pi*T(.16)/.16)**3,.6)
save('schub',mix((bp(nz(.7),300,3500)*env(.7,.02,4),0),(swp(.5,90,420,2)*env(.5,.02,3)*.8,0),(bum(.3,160,1.2),0)),.9)
save('whoosh',bp(nz(.25),500,2600)*np.sin(np.pi*T(.25)/.25)**2,.55)
ck=lambda f=2200:bp(nz(.05),f*.6,f*1.6)*env(.05,.0008,7)
save('reload',mix((ck(1500),0),(ck(2400),.09),(bp(nz(.12),400,1500)*env(.12)*.5,.3),(ck(1300)*1.3,.52),(ck(2700),.6)),.6)
save('hit',mix((bp(nz(.09),300,2500)*env(.09),0),(swp(.12,340,120)*env(.12)*.9,0)),.8); save('hitmark',mix((bell(1500,.07,.5),0),(ck(3500)*.4,0)),.5)
save('kill',mix((bell(784,.2),0),(bell(1175,.35),.07)),.6); save('matedown',mix((tone(330,.22),0),(tone(233,.4),.16)),.6)
save('die',mix((swp(.5,620,110,3)*env(.5,.01,3),0),(bp(nz(.25),250,1400)*env(.25)*.8,.42),(swp(.14,160,60)*env(.14)*1.2,.44)),.8)
save('revive',mix((bp(nz(.15),1500,5000)*env(.15,.05,3)*.4,0),*[(bell(f,.5),.1+i*.075) for i,f in enumerate((523,659,784,1047,1319))]),.75)
save('heal',mix(*[(bell(f,.35),i*.08) for i,f in enumerate((660,880,1100))]),.6); save('eat',mix(*[(bp(nz(.08),700,3200)*env(.08),i*.13) for i in range(3)],(bell(1200,.25)*.4,.4)),.7)
save('clank',mix((bell(620,.3,2.2),0),(bell(937,.22,2.6)*.6,.002),(ck(3000),0)),.7); save('thud',mix((swp(.12,220,90)*env(.12),0),(bp(nz(.06),500,2600)*env(.06)*.7,0)),.6)
save('crash',mix((boomer(.4)*.8,0),(bell(410,.4,3)*.5,.01),(bell(733,.3,3)*.4,.03),(bp(nz(.5),1800,8000)*env(.5,.002,5)*.7,.02)),.95)
save('coin',mix((bell(1319,.12),0),(bell(1976,.4),.07)),.6); save('wrong',mix((tone(185,.16,(1,.8,.6,.5)),0),(tone(147,.3,(1,.8,.6,.5)),.17)),.6); save('order',mix((bell(990,.18),0),(bell(1320,.25),.08)),.5)
save('door',mix((swp(.12,170,70)*env(.12),0),(ck(1100),.01),(ck(700),.05)),.7); save('step',mix((swp(.06,190,80)*env(.06)*.8,0),(bp(nz(.06),500,2400)*env(.06)*.6,0)),.6)
save('horn',(tone(349,.55,(1,.7,.6,.5,.3),.02,.3)+tone(440,.55,(1,.7,.6,.5,.3),.02,.3)),.7); save('wrench',mix(*[(ck(2200+i*150),i*.045) for i in range(9)],(bell(700,.3,2)*.5,.45)),.6)
save('kugel',bp(nz(.8),500,2600)*(.35+.65*np.abs(np.sin(2*np.pi*2.2*T(.8))))*np.minimum(T(.8)/.05,1)*np.minimum((.8-T(.8))/.1,1),.4); save('plopp',mix((swp(.14,280,760,5)*env(.14,.004,5),0),(bp(nz(.08),400,2000)*env(.08)*.5,0)),.6)
save('streusel',mix(*[(hp(nz(.03),4500)*env(.03,.001,6)*(.5+.5*R.random()),i*.045+R.random()*.02) for i in range(9)]),.4); save('schleck',mix(*[(bp(nz(.13),700,2400)*np.sin(np.pi*T(.13)/.13)**2+swp(.13,420,700,2)*np.sin(np.pi*T(.13)/.13)**2*.5,i*.24) for i in range(3)]),.35)
save('buy',mix((ck(3000)*.6,0),(bell(1568,.1),.02),(bell(2093,.35),.09)),.6); save('pick',mix((bell(880,.08),0),(bell(1318,.16),.05)),.5); save('no',mix((tone(220,.09),0),(tone(196,.14),.1)),.5)
save('gate',mix(*[(bp(nz(.07),200,1800)*env(.07),i*.055) for i in range(14)],(swp(.2,120,50)*env(.2)*1.6,.8)),.85)
save('take',mix(*[(tone(f,.5 if i>2 else .16,(1,.6,.5,.3,.2),.01,.8),i*.13) for i,f in enumerate((392,523,659,784))],*[(bell(f*2,.4)*.4,i*.13) for i,f in enumerate((392,523,659,784))],(tone(523,.6)*.6,.39),(tone(659,.6)*.6,.39)),.75)
save('lost',mix(*[(tone(f,.3 if i<2 else .7,(1,.6,.5,.3)),i*.2) for i,f in enumerate((392,330,262))]),.7); save('warn',mix(*[(tone(f,.13,(1,.7,.5,.4),.005,.3),i*.15) for i,f in enumerate((880,660,880,660))]),.6)
t=T(3); save('alarm',np.sin(2*np.pi*np.cumsum(700+260*np.sign(np.sin(2*np.pi*2.2*t)))/SR)+.4*np.sign(np.sin(2*np.pi*np.cumsum(350+130*np.sign(np.sin(2*np.pi*2.2*t)))/SR)),.6)
# ---- Schleifen (nahtlos: ganzzahlige Perioden)
d=1.0; t=T(d); f=46; e=sum(np.sin(2*np.pi*f*h*t+h*h)/h**.8 for h in range(1,14))*(1+.35*np.sin(2*np.pi*f/2*t)); N=np.fft.rfft(R.standard_normal(SR)); fr=np.fft.rfftfreq(SR,1/SR); N*=(fr>80)*np.exp(-fr/500); n=np.fft.irfft(N,SR); save('engine',np.tanh(e*.5)+n/np.abs(n).max()*.35,.6,False)
f=88; e=sum(np.sin(2*np.pi*f*h*t+h*2)/h**.6 for h in range(1,16)); save('moped',np.tanh(e*.7),.45,False)
t=T(1.0); q=np.fft.irfft(np.fft.rfft(R.standard_normal(SR))*np.exp(-((np.fft.rfftfreq(SR,1/SR)-1350)/420.)**2)); save('skid',q/np.abs(q).max()*(1+.3*np.sin(2*np.pi*23*t))+.35*np.sin(2*np.pi*980*t+2.2*np.sin(2*np.pi*31*t)),.5,False)
t=T(2); save('siren',np.sin(2*np.pi*np.cumsum(np.where(t<1,740,555))/SR)+.3*np.sin(2*np.pi*np.cumsum(np.where(t<1,1480,1110))/SR),.5,False)
# ---- Eiswagen-Melodien, alle selbst ausgedacht. (Ton, Schläge), Ton 0 = Pause
A=440; hz=lambda m:A*2**((m-69)/12)
MEL={'chili':(132,[(76,.5),(79,.5),(81,1),(79,.5),(76,.5),(74,1),(76,.5),(77,.5),(79,1),(76,1),(72,1), (74,.5),(77,.5),(79,1),(77,.5),(74,.5),(71,1),(72,.5),(74,.5),(76,1),(72,1),(0,1)],[48,55,53,55]),
 'ink':(104,[(69,1.5),(72,.5),(71,1),(69,1),(64,1.5),(65,.5),(69,2),(71,1.5),(74,.5),(72,1),(71,1),(68,1),(71,1),(69,2)],[45,52,41,52]),
 'cheese':(120,[(79,1),(76,.5),(76,.5),(77,1),(74,1),(72,.5),(74,.5),(76,.5),(77,.5),(79,2),(81,1),(77,.5),(77,.5),(79,1),(76,1),(74,.5),(76,.5),(74,.5),(71,.5),(72,2)],[48,43,53,48]),
 'atom':(144,[(74,.5),(78,.5),(81,.5),(78,.5),(83,1),(81,1),(79,.5),(76,.5),(73,.5),(76,.5),(81,2),(74,.5),(78,.5),(81,.5),(86,.5),(85,1),(81,1),(79,.5),(78,.5),(76,.5),(73,.5),(74,2)],[50,57,43,57]),
 'gold':(100,[(60,.5),(64,.5),(67,1),(67,.75),(69,.25),(67,1),(72,1.5),(71,.5),(69,1),(67,1),(65,.5),(69,.5),(72,1),(72,.75),(74,.25),(72,1),(71,.5),(69,.5),(67,.5),(71,.5),(72,2)],[48,41,53,43]),
 'uni':(152,[(77,.5),(81,.5),(84,.5),(81,.5),(86,1),(84,1),(82,.5),(79,.5),(82,.5),(86,.5),(84,2),(77,.5),(81,.5),(84,.5),(89,.5),(88,1),(86,1),(84,.5),(82,.5),(81,.5),(79,.5),(77,2)],[53,58,48,53]),
 'mint':(126,[(74,1),(74,.5),(76,.5),(77,1),(74,1),(72,1),(72,.5),(74,.5),(76,1),(72,1),(74,1),(74,.5),(76,.5),(77,.5),(79,.5),(81,1),(79,.5),(77,.5),(76,.5),(73,.5),(74,2)],[50,48,50,45]),
 'soap':(138,[(79,.5),(79,.5),(83,.5),(86,.5),(84,.5),(81,.5),(83,1),(79,.5),(76,.5),(78,.5),(81,.5),(79,2),(79,.5),(79,.5),(83,.5),(86,.5),(88,.5),(86,.5),(84,1),(83,.5),(81,.5),(78,.5),(81,.5),(79,2)],[55,52,48,50])}
def song(k,dark):
    bpm,m,bass=MEL[k]; bt=60/bpm/(1.35 if dark else 1); L=sum(x for _,x in m); n=int(round(L*bt*SR)); y=np.zeros(n+SR*2)
    def put(x,o): i=int(o*SR); y[i:i+len(x)]+=x
    b=0
    for p,l in m:
        if p:
            if dark: p=p-5; p-= 1 if (p%12) in ((0+4)%12,9,11) else 0; x=mix((bell(hz(p),max(.5,l*bt*1.8),1.8),0),(.35*tone(hz(p-12),l*bt*.9,(1,.7,.6,.5,.4)),0))
            else: x=mix((bell(hz(p),max(.5,l*bt*2.0)),0),(.22*bell(hz(p+12),.4),0))
            put(x,b*bt)
        b+=l
    for i in range(int(L)):
        r=bass[int(i/L*8)%4]-(5 if dark else 0); put((tone(hz(r),bt*.8,(1,.6,.4,.3))*.5) if i%2==0 or dark else (bell(hz(r+19),.2)+bell(hz(r+24),.2))*.28,i*bt)
        if dark: put(lp(nz(.12),300)*env(.12)*2.0,i*bt); put(hp(nz(.04),5000)*env(.04)*.2,(i+.5)*bt)
        elif i%2: put(hp(nz(.03),6000)*env(.03)*.12,i*bt)
    y[:len(y)-n]+=y[n:]; y=y[:n]; return bp(y,180,6500)+.25*y
for k in MEL: save('mel_'+k,song(k,False),.75,False); save('mel_'+k+'_kampf',song(k,True),.8,False)
# Menümusik: gemütlicher Gauner-Swing
bpm=112; bt=60/bpm; ch=[(45,(57,60,64,67)),(50,(57,60,65,69)),(52,(56,59,62,64)),(45,(57,60,64,69))]*2; L=32; n=int(L*bt*SR); y=np.zeros(n+SR*2); put=lambda x,o:y.__setitem__(slice(int(o*SR),int(o*SR)+len(x)),y[int(o*SR):int(o*SR)+len(x)]+x)
walk=[0,3,7,9]; 
for b in range(L):
    r,c=ch[b//4]; put(tone(hz(r+walk[b%4]-(12 if r>48 else 0)),bt*.9,(1,.5,.25,.1),.008,2)*.9,b*bt); put(hp(nz(.05),6000)*env(.05)*.22,b*bt)
    if b%2: put(bp(nz(.09),1200,5000)*env(.09)*.3,b*bt); put(hp(nz(.04),6000)*env(.04)*.15,(b+.66)*bt); [put(tone(hz(q),.13,(1,.4,.2),.004,3)*.16,b*bt) for q in c]
lead=[(0,76,1),(1,74,.66),(1.66,72,.34),(2,69,1.6),(4,72,.66),(4.66,74,.34),(5,77,1),(6,74,1.6),(8,71,1),(9,74,.66),(9.66,71,.34),(10,68,1.6),(12,69,.66),(12.66,72,.34),(13,76,2),(16,81,1),(17,79,.66),(17.66,76,.34),(18,72,1.6),(20,74,.66),(20.66,77,.34),(21,81,1),(22,77,1.6),(24,76,.66),(24.66,74,.34),(25,71,1),(26,68,.66),(26.66,71,.34),(27,74,.8),(28,72,1),(29,71,.66),(29.66,68,.34),(30,69,1.6)]
for b,p,l in lead: put(bell(hz(p),l*bt*1.6,.8)*.42,b*bt); put(tone(hz(p-12),l*bt*.9,(1,.6,.5,.3,.2),.02,1)*.16,b*bt)
y[:len(y)-n]+=y[n:]; save('menu',y[:n],.7,False)
# Rülpser: tiefes Knattern, das kurz ansteigt und abfällt
_t=T(.75); _f=78+34*np.sin(np.pi*_t/.75)+6*np.sin(2*np.pi*9*_t); _ph=2*np.pi*np.cumsum(_f)/SR; save('burp',bp(np.sign(np.sin(_ph))*(.7+.3*np.sin(_ph*.5))+nz(.75)*.25,180,1500)*np.minimum(_t/.04,1)*np.minimum((.75-_t)/.25,1)*(.75+.25*np.sin(2*np.pi*23*_t)),.8)
