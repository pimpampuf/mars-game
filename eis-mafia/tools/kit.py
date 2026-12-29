import bpy, bmesh, math, random
from mathutils import Vector as V, Matrix as M, Euler
from math import pi, sin, cos, radians as rad
C=None
def reset():
    global C
    bpy.ops.wm.read_factory_settings(use_empty=True); C=bpy.context.scene.collection; _m.clear()
Q=1.0
def q_(n,lo=6): return max(lo,int(round(n*Q)))
def lin(h):
    h=h.lstrip('#'); c=[int(h[i:i+2],16)/255 for i in (0,2,4)]
    return tuple(x/12.92 if x<=.04045 else ((x+.055)/1.055)**2.4 for x in c)+(1,)
_m={}; SPEC={}
class N:
    def __init__(s,mat): s.t=mat.node_tree; s.b=s.t.nodes['Principled BSDF']
    def n(s,k,**p):
        x=s.t.nodes.new(k)
        for a,b in p.items(): setattr(x,a,b)
        return x
    def l(s,a,b): s.t.links.new(a,b)
    def m(s,op,a,b=None,c=None):
        x=s.n('ShaderNodeMath',operation=op)
        for i,v in enumerate((a,b,c)):
            if v is None: continue
            if isinstance(v,(int,float)): x.inputs[i].default_value=v
            else: s.l(v,x.inputs[i])
        return x.outputs[0]
    def mix(s,f,a,b):
        x=s.n('ShaderNodeMix',data_type='RGBA')
        if isinstance(f,(int,float)): x.inputs[0].default_value=f
        else: s.l(f,x.inputs[0])
        for i,v in ((6,a),(7,b)):
            if isinstance(v,str): x.inputs[i].default_value=lin(v)
            else: s.l(v,x.inputs[i])
        return x.outputs[2]
    def uv(s,k='UV'):
        x=s.n('ShaderNodeSeparateXYZ'); s.l(s.n('ShaderNodeTexCoord').outputs[k],x.inputs[0]); return x.outputs
def mat(col,rough=.45,metal=0,emit=0,trans=0,coat=0,sss=0):
    k=(col,rough,metal,emit,trans,coat,sss)
    if k in _m: return _m[k]
    m=bpy.data.materials.new(col); m.use_nodes=True; b=m.node_tree.nodes['Principled BSDF']; I=b.inputs
    I['Base Color'].default_value=lin(col); I['Roughness'].default_value=rough; I['Metallic'].default_value=metal
    I['Coat Weight'].default_value=coat; I['Transmission Weight'].default_value=trans
    if emit: I['Emission Color'].default_value=lin(col); I['Emission Strength'].default_value=emit
    if sss: I['Subsurface Weight'].default_value=sss; I['Subsurface Scale'].default_value=.05
    SPEC[m.name]=dict(c=col,r=rough,cls='metal' if metal>.5 else ('glow' if emit else ('glass' if trans>.9 else 'std')),e=emit); _m[k]=m; return m
def stripes(a,b,n=24,w=.12,axis=0,coord='UV',rough=.6):
    k=('st',a,b,n,w,axis,coord)
    if k in _m: return _m[k]
    m=bpy.data.materials.new('st'); m.use_nodes=True; g=N(m)
    f=g.m('LESS_THAN',g.m('FRACT',g.m('MULTIPLY',g.uv(coord)[axis],n)),w)
    g.l(g.mix(f,a,b),g.b.inputs['Base Color']); g.b.inputs['Roughness'].default_value=rough; SPEC[m.name]=dict(c=a,c2=b,r=rough,cls='stripe',e=w,n=n,ax=axis,uv=coord); _m[k]=m; return m
def waffle(n=14,mm=6,coord='UV',col='#d99a4e',dark='#a8642a'):
    k=('wf',n,mm,coord,col)
    if k in _m: return _m[k]
    m=bpy.data.materials.new('wf'); m.use_nodes=True; g=N(m); u=g.uv(coord)
    if coord=='UV': a=g.m('ADD',g.m('MULTIPLY',u[0],n),g.m('MULTIPLY',u[1],mm)); b=g.m('SUBTRACT',g.m('MULTIPLY',u[0],n),g.m('MULTIPLY',u[1],mm))
    else:
        a=g.m('MULTIPLY',g.m('ADD',u[0],u[2]),n); b=g.m('MULTIPLY',g.m('SUBTRACT',u[0],u[2]),n)
    tri=lambda x:g.m('ABSOLUTE',g.m('SUBTRACT',g.m('FRACT',x),.5))
    h=g.m('SMOOTH_MIN',g.m('MAXIMUM',tri(a),tri(b)),.44,.05)
    r=g.n('ShaderNodeMapRange'); g.l(h,r.inputs[0]); r.inputs[1].default_value=.3; r.inputs[2].default_value=.43
    g.l(g.mix(r.outputs[0],dark,col),g.b.inputs['Base Color'])
    bp=g.n('ShaderNodeBump'); bp.inputs['Strength'].default_value=.6; bp.inputs['Distance'].default_value=.02
    g.l(r.outputs[0],bp.inputs['Height']); g.l(bp.outputs[0],g.b.inputs['Normal']); g.b.inputs['Roughness'].default_value=.6
    SPEC[m.name]=dict(c=col,c2=dark,r=.6,cls='waffle',e=0,n=n,mm=mm,uv=coord); _m[k]=m; return m
def suit(a,b,shirt,tie,lap):
    """Anzug: Nadelstreifen, vorne Hemd, Krawatte, Revers (UV u=.5 ist vorne)"""
    m=bpy.data.materials.new('suit'); m.use_nodes=True; g=N(m); u=g.uv()
    f=g.m('LESS_THAN',g.m('FRACT',g.m('MULTIPLY',u[0],30)),.13); c=g.mix(f,a,b)
    d=g.m('ABSOLUTE',g.m('SUBTRACT',u[0],.5)); w=g.m('MULTIPLY',g.m('SUBTRACT',u[1],.45),.23)
    c=g.mix(g.m('LESS_THAN',d,g.m('MULTIPLY',w,1.75)),c,lap)
    c=g.mix(g.m('LESS_THAN',d,w),c,shirt)
    c=g.mix(g.m('LESS_THAN',d,g.m('MINIMUM',w,.026)),c,tie)
    g.l(c,g.b.inputs['Base Color']); g.b.inputs['Roughness'].default_value=.65; SPEC[m.name]=dict(c=a,c2=b,r=.65,cls='suit',e=0,shirt=shirt,tie=tie,lap=lap); return m
def noisy(a,b,scale=3,rough=.85,coord='Object'):
    k=('no',a,b,scale)
    if k in _m: return _m[k]
    m=bpy.data.materials.new('no'); m.use_nodes=True; g=N(m)
    t=g.n('ShaderNodeTexNoise'); t.inputs['Scale'].default_value=scale; g.l(g.n('ShaderNodeTexCoord').outputs[coord],t.inputs['Vector'])
    r=g.n('ShaderNodeMapRange'); g.l(t.outputs[0],r.inputs[0]); r.inputs[1].default_value=.42; r.inputs[2].default_value=.58
    g.l(g.mix(r.outputs[0],a,b),g.b.inputs['Base Color']); g.b.inputs['Roughness'].default_value=rough; SPEC[m.name]=dict(c=a,c2=b,r=rough,cls='noise',e=0,n=scale,uv='Object'); _m[k]=m; return m
def grp(p=None,loc=(0,0,0),rot=(0,0,0),s=1):
    e=bpy.data.objects.new('g',None); C.objects.link(e); e.parent=p; e.location=loc; e.rotation_euler=rot
    e.scale=(s,s,s) if isinstance(s,(int,float)) else s; return e
def add(me,m,p,loc,rot,s,ang=40):
    if me.polygons and not me.get('done'):
        me.shade_smooth(); me.set_sharp_from_angle(angle=rad(ang)); me['done']=1
    o=bpy.data.objects.new('o',me); C.objects.link(o)
    if not me.materials: me.materials.append(m)
    elif me.materials[0]!=m: o.material_slots[0].link='OBJECT'; o.material_slots[0].material=m
    o.parent=p; o.location=loc; o.rotation_euler=rot; o.scale=(s,s,s) if isinstance(s,(int,float)) else s; return o
def fin(bm,name='m'):
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces); me=bpy.data.meshes.new(name); bm.to_mesh(me); bm.free(); return me
def box(p,size,m,loc=(0,0,0),rot=(0,0,0),bev=.03,seg=3):
    seg=seg if Q>=1 else (2 if bev>.03 else 1)
    bm=bmesh.new(); bmesh.ops.create_cube(bm,size=1); bmesh.ops.scale(bm,vec=size,verts=bm.verts)
    b=min(bev,min(size)*.49)
    if b>0: bmesh.ops.bevel(bm,geom=bm.edges[:],offset=b,segments=seg,profile=.5,affect='EDGES')
    return add(fin(bm),m,p,loc,rot,1)
def ball(p,r,m,loc=(0,0,0),s=1,rot=(0,0,0),u=28,v=18):
    k=.55 if r<.06 else (.8 if r<.2 else 1); u=q_(u*k,6); v=q_(v*k,4)
    bm=bmesh.new(); bmesh.ops.create_uvsphere(bm,u_segments=u,v_segments=v,radius=r); return add(fin(bm),m,p,loc,rot,s,80)
def crom(pts,n):
    P=[V(q) for q in pts]
    if len(P)<3 or n<=1: return P
    P=[P[0]*2-P[1]]+P+[P[-1]*2-P[-2]]; o=[]
    for i in range(1,len(P)-2):
        a,b,c,d=P[i-1:i+3]
        for j in range(n):
            t=j/n; o.append(.5*((2*b)+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t**3))
    return o+[P[-2]]
def sweep(p,pts,radii,m,loc=(0,0,0),rot=(0,0,0),s=1,seg=20,n=6,flat=1,caps=True,ang=50):
    """Schlauch entlang von Punkten, radii je Punkt"""
    seg=q_(seg*(.6 if max(radii if not isinstance(radii,(int,float)) else [radii])<.03 else 1),5); n=max(1,int(round(n*Q)))
    if isinstance(radii,(int,float)): radii=[radii]*len(pts)
    P=crom(pts,n); R=[max(x[0],.0005) for x in crom([(r,0,0) for r in radii],n)]
    T=[(P[min(i+1,len(P)-1)]-P[max(i-1,0)]).normalized() for i in range(len(P))]
    up=V((0,0,1)) if abs(T[0].z)<.9 else V((0,1,0)); x=T[0].cross(up).normalized(); L=[0]
    for i in range(1,len(P)): L.append(L[-1]+(P[i]-P[i-1]).length)
    bm=bmesh.new(); uv=bm.loops.layers.uv.new(); ring=[]
    for i,q in enumerate(P):
        x=(x-T[i]*x.dot(T[i])).normalized(); y=T[i].cross(x)
        ring.append([bm.verts.new(q+(x*cos(a)*flat+y*sin(a))*R[i]) for a in [2*pi*k/seg for k in range(seg)]])
    for i in range(len(P)-1):
        for k in range(seg):
            f=bm.faces.new((ring[i][k],ring[i][(k+1)%seg],ring[i+1][(k+1)%seg],ring[i+1][k]))
            for lo,(uu,vv) in zip(f.loops,((k,i),(k+1,i),(k+1,i+1),(k,i+1))): lo[uv].uv=(uu/seg,L[vv]/max(L[-1],1e-6))
    if caps: bm.faces.new(ring[0][::-1]); bm.faces.new(ring[-1])
    return add(fin(bm),m,p,loc,rot,s,ang)
def lathe(p,prof,m,loc=(0,0,0),rot=(0,0,0),s=1,seg=40,ang=40,sm=1):
    """Drehkörper um z, prof=[(r,z)], u=.5 zeigt nach -y"""
    seg=q_(seg*(.6 if max(r for r,_ in prof)<.08 else 1),6)
    if sm>1: prof=[(max(q[0],0),q[1]) for q in crom([(a,b,0) for a,b in prof],sm)]
    bm=bmesh.new(); uv=bm.loops.layers.uv.new(); z0=min(q[1] for q in prof); z1=max(q[1] for q in prof)
    ring=[[bm.verts.new((max(r,.0004)*sin(2*pi*k/seg),max(r,.0004)*cos(2*pi*k/seg),z)) for k in range(seg)] for r,z in prof]
    for i in range(len(prof)-1):
        for k in range(seg):
            f=bm.faces.new((ring[i][k],ring[i][(k+1)%seg],ring[i+1][(k+1)%seg],ring[i+1][k]))
            for lo,(a,b) in zip(f.loops,((k,i),(k+1,i),(k+1,i+1),(k,i+1))): lo[uv].uv=(a/seg,(prof[b][1]-z0)/(z1-z0+1e-9))
    return add(fin(bm),m,p,loc,rot,s,ang)
def cyl(p,r,h,m,loc=(0,0,0),rot=(0,0,0),r2=None,bev=.01,seg=32):
    r2=r if r2 is None else r2; b=min(bev,h*.45,max(r,r2)*.45)
    return lathe(p,[(0,-h/2),(r-b,-h/2),(r-b*.3,-h/2+b*.3),(r,-h/2+b),(r2,h/2-b),(r2-b*.3,h/2-b*.3),(r2-b,h/2),(0,h/2)],m,loc,rot,1,seg)
def torus(p,R,r,m,loc=(0,0,0),rot=(0,0,0),s=1,a0=0,a1=2*pi,seg=40,rs=14):
    seg=q_(seg)
    pts=[(R*cos(a0+(a1-a0)*i/seg),R*sin(a0+(a1-a0)*i/seg),0) for i in range(seg+1)]
    return sweep(p,pts,r,m,loc,rot,s,seg=rs,n=1,caps=abs(a1-a0)<6.28)
def prism(p,poly,d,m,loc=(0,0,0),rot=(0,0,0),bev=.02,seg=3,s=1,ang=40):
    """Umriss in xz, Tiefe entlang y"""
    bm=bmesh.new(); a=[bm.verts.new((x,-d/2,z)) for x,z in poly]; b=[bm.verts.new((x,d/2,z)) for x,z in poly]; n=len(poly)
    bm.faces.new(a); bm.faces.new(b[::-1])
    for i in range(n): bm.faces.new((a[i],b[i],b[(i+1)%n],a[(i+1)%n]))
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces)
    if bev: bmesh.ops.bevel(bm,geom=bm.edges[:],offset=bev,segments=seg,profile=.5,affect='EDGES',clamp_overlap=True)
    return add(fin(bm),m,p,loc,rot,s,ang)
_f={}
def text(p,t,m,size=.3,loc=(0,0,0),rot=(pi/2,0,0),ext=.012,font='/usr/share/fonts/opentype/inter/Inter-ExtraBold.otf',s=1):
    c=bpy.data.curves.new('t','FONT'); c.body=t; c.size=size; c.extrude=ext; c.bevel_depth=ext*.3 if Q>=1 else 0; c.resolution_u=12 if Q>=1 else (4 if Q>.55 else 1 if size<.2 else 2); c.align_x='CENTER'; c.align_y='CENTER'
    if font not in _f or _f[font] not in list(bpy.data.fonts): _f[font]=bpy.data.fonts.load(font)
    c.font=_f[font]; c.materials.append(m); o=bpy.data.objects.new('t',c); C.objects.link(o); o.parent=p; o.location=loc; o.rotation_euler=rot
    o.scale=(s,s,s) if isinstance(s,(int,float)) else s; return o
def cut(o,cutter):
    md=o.modifiers.new('b','BOOLEAN'); md.object=cutter; md.operation='DIFFERENCE'; md.solver='EXACT'
    bpy.context.view_layer.update(); dg=bpy.context.evaluated_depsgraph_get(); me=bpy.data.meshes.new_from_object(o.evaluated_get(dg))
    o.modifiers.clear(); o.data=me; me.set_sharp_from_angle(angle=rad(40)); bpy.data.objects.remove(cutter)
def swirl(p,r,h,m,loc=(0,0,0),turns=3.2,rot=(0,0,0),s=1):
    """Softeis-Haube"""
    pts=[];R=[];k=int(turns*14)
    for i in range(k+1):
        t=i/k; a=t*turns*2*pi; q=r*(1-t)**.85*.62; pts.append((q*cos(a),q*sin(a),h*t**.95*.85)); R.append(r*(.46*(1-t)+.07))
    g=grp(p,loc,rot,s); sweep(g,pts,R,m,n=2,seg=16); lathe(g,[(0,0),(r*.7,0),(r*.4,h*.45),(0,h*.7)],m); return g
def tint(k=0,rough=.7):
    m=mat('#%02xff01'%k,rough); SPEC[m.name].update(cls='tint',e=k); return m
def scene(cam,look,lens=50,sun=(50,0,35),energy=4.2,size=(1920,1080),sky=('#5db4f0','#dff1ff'),skye=.9,samples=72,ortho=None,out='x.png',angle=4,look_='AgX - Medium High Contrast',exposure=0,fstop=None):
    S=bpy.context.scene; c=bpy.data.cameras.new('c'); o=bpy.data.objects.new('c',c); C.objects.link(o); S.camera=o; c.lens=lens; c.clip_end=3000
    o.location=cam; o.rotation_euler=(V(look)-V(cam)).to_track_quat('-Z','Y').to_euler()
    if ortho: c.type='ORTHO'; c.ortho_scale=ortho
    if fstop: c.dof.use_dof=True; c.dof.aperture_fstop=fstop; c.dof.focus_distance=(V(look)-V(cam)).length
    l=bpy.data.lights.new('s','SUN'); l.energy=energy; l.angle=rad(angle); l.color=(1,.9,.74); so=bpy.data.objects.new('s',l); C.objects.link(so); so.rotation_euler=[rad(x) for x in sun]
    w=bpy.data.worlds.new('w'); S.world=w; w.use_nodes=True; t=w.node_tree; bg=t.nodes['Background']; bg.inputs[1].default_value=skye
    tc=t.nodes.new('ShaderNodeTexCoord'); sp=t.nodes.new('ShaderNodeSeparateXYZ'); mr=t.nodes.new('ShaderNodeMapRange'); mx=t.nodes.new('ShaderNodeMix'); mx.data_type='RGBA'
    t.links.new(tc.outputs['Generated'],sp.inputs[0]); t.links.new(sp.outputs[2],mr.inputs[0]); mr.inputs[2].default_value=.55; t.links.new(mr.outputs[0],mx.inputs[0])
    mx.inputs[6].default_value=lin(sky[1]); mx.inputs[7].default_value=lin(sky[0]); t.links.new(mx.outputs[2],bg.inputs[0])
    S.render.engine='CYCLES'; S.cycles.samples=samples; S.cycles.use_denoising=True; S.cycles.max_bounces=6; S.cycles.device='CPU'
    S.render.resolution_x,S.render.resolution_y=size; S.view_settings.view_transform='AgX'; S.view_settings.look=look_; S.view_settings.exposure=exposure
    S.render.filepath=out; return o
def area(loc,look,size,energy,col=(1,1,1)):
    l=bpy.data.lights.new('a','AREA'); l.size=size; l.energy=energy; l.color=col; o=bpy.data.objects.new('a',l); C.objects.link(o); o.location=loc; o.rotation_euler=(V(look)-V(loc)).to_track_quat('-Z','Y').to_euler()
