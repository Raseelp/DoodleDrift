from kit import *
SN='#f7f9fd'; WOOD=['#a8693f','#8f5a3a','#b98252','#9c6b4c']; COAT=['#d0432f','#2f6fa8','#e8a92c','#3f8a5e','#8a4f93','#e0762c','#2f8f95']
def N2(sc,seed,h,w,o=3): return nz(sc,seed,h,w,o)
class Snow(Scene):
    step=.7
    def __init__(s,seed,ground='#f1f4f9'): super().__init__(ground,6,None,seed); s.paths=[]; s.sd=seed
    def edge(s,p,w,amt=1.,snow='#f1f4f9'):
        # the cleared road has no straight edge: the snow bites into it, more here, less there
        N=s.normals(p); r=s.rng; n=np.convolve(r.normal(0,1,len(p)+40),np.ones(22)/4.7,'same')[20:-20]
        for e in(-1,1):
            n=np.roll(n,97)
            for i in range(0,len(p),2):
                d=w/2+.55-amt*max(0,.55*n[i])-r.random()*.3; q=p[i]+N[i]*e*(d+.9); a=s.px([q])[0,0]//16; rr=int(s.R*(.75+r.random()*.35))
                m=(int(a[0]),int(a[1])); cv2.circle(s.gk,m,rr,6,-1); cv2.circle(s.gp,m,rr,0,-1); c=hexc(snow); cv2.circle(s.g,m,rr,[float(v) for v in c],-1); cv2.circle(s.gl,m,rr,0,-1)
    def pile(s,bank=1.7,base=.7,gaps=.45):
        k=4; gk=s.gk[::k,::k]; h,w=gk.shape; R=s.R/k; road=(gk==1)|(gk==2)|(gk==4); rd=(gk==1); d=cv2.distanceTransform((~rd).astype(np.uint8),cv2.DIST_L2,5)/R; dw=cv2.distanceTransform((~road).astype(np.uint8),cv2.DIST_L2,5)/R
        n1,n2,n3,n4=(N2(sc*R,s.sd+i,h,w,2) for i,sc in enumerate((15,4.5,1.3,9))); b=bank*np.clip((n1-gaps)*4.2+.35,0,1.35)*(.55+.9*n2); wd=1.0+1.7*n4; prof=ss(.05,wd,d)*(1-.8*ss(wd+.4,wd+2.2+3*n2,d)); H_=b*prof+base*(.25+1.5*n4*n1*1.6)*ss(.3,3,d)+(n3-.5)*.42*ss(.2,1,d)*(.4+b*.4); H_*=ss(0,1.4,dw)
        m=np.zeros(gk.shape,np.uint8)
        for q,wid in s.paths: cv2.polylines(m,[(np.c_[(np.array(q)[:,0]-s.X0)*R,(np.array(q)[:,1]-s.Y0)*R]).round().astype(np.int32).reshape(-1,1,2)],False,1,max(1,int(wid*R)))
        c=cv2.GaussianBlur(m.astype(np.float32),(0,0),1.5); s.hm=np.maximum(H_*(1-.92*np.clip(c*1.3,0,1)),0).astype(np.float32); s.hr=R; s.h=s._h
        for q,wid in s.paths: s.stroke(s.gm,np.array(q,float),wid*.5,.16)
    def mound(s,x,y,r,h,sharp=2.):
        a=np.arange(s.hm.shape[1])/s.hr+s.X0; b=np.arange(s.hm.shape[0])/s.hr+s.Y0; A,B=np.meshgrid(a,b); s.hm=np.maximum(s.hm,(h*np.exp(-(((A-x)**2+(B-y)**2)/r**2)**(sharp/2))*(1+.25*(N2(1.6*s.hr,int(abs(x*7+y*3))+5,*s.hm.shape,2)-.5))).astype(np.float32)*(h*np.exp(-(((A-x)**2+(B-y)**2)/r**2)**(sharp/2))>.05))
    def _h(s,x,y):
        x=np.asarray(x,np.float32); sh=x.shape; y=np.asarray(y,np.float32); u=((x-s.X0)*s.hr).reshape(-1,1); v=((y-s.Y0)*s.hr).reshape(-1,1); o=[]
        for i in range(0,len(u),30000): o.append(cv2.remap(s.hm,u[i:i+30000].astype(np.float32),v[i:i+30000].astype(np.float32),cv2.INTER_LINEAR,borderMode=cv2.BORDER_REPLICATE))
        return np.concatenate(o).reshape(sh)
    def clods(s,p,w,n=60):
        N=s.normals(p); r=s.rng
        for _ in range(n):
            i=r.integers(len(p)); e=r.choice([-1,1]); o=s.new(); m=1+int(r.exponential(3))
            for k in range(m):
                q=p[min(len(p)-1,i+r.integers(0,9))]+N[i]*e*(w/2+abs(r.normal(.35,.65))); R=.1+r.random()**2.2*.5; s.box(q[0],q[1],s.z(*q)-.1,R*1.7,R*1.3,R*1.2,r.random()*3,SN,oid=o) if r.random()<.45 else s.ball(q[0],q[1],s.z(*q)+R*.2,R,SN,.75,7,PLAIN,o)
    def b(s,x,y,dz,w,d,h,a=0,c='#ccc',**k): return s.box(x,y,s.z(x,y)+dz,w,d,h,a,c,**k)
def road(s,pts,w=11,col='#b3bdce',cut=1.): p=s.road(pts,w,col,None,None,False); s.gl*=0; s.edge(p,w,cut); return p
def snowroof(s,x,y,z,w,d,h,a,over=.9,cover=.95,th=.5,ragged=.12,oid=None,left=1.,right=1.):
    o=oid or s.new(); r=s.rng; X=np.array([math.cos(a),math.sin(a),0]);Y=np.array([-math.sin(a),math.cos(a),0]);Z=np.array([0,0,1.]); C_=np.array([x,y,z]); n=12; w2=w/2+over+.1; d2=d/2+over; sl=h/(d/2)
    for q,cv in((1,left),(-1,right)):
        if cv<=.02: continue
        f=np.clip(np.convolve(r.normal(0,1,n+7),np.ones(3)/1.7,'valid')[:n+1]*ragged+cover*cv,.12,1.04); t=th*(1+np.convolve(r.normal(0,1,n+7),np.ones(3)/1.7,'valid')[:n+1]*.22); P=[]
        for i in range(n+1):
            u=-w2+2*w2*i/n; e=d2*f[i]; rd=C_+X*u+Z*(h+t[i]); lo=C_+X*u-Y*q*e+Z*(h-sl*e+t[i]*.95); kn=C_+X*u-Y*q*(e+.16)+Z*(h-sl*e+t[i]*.45); ft=C_+X*u-Y*q*e+Z*(h-sl*e-.02); P.append((rd,lo,kn,ft))
        for i in range(n):
            for j in range(3):
                A,B,C1,D=P[i][j],P[i+1][j],P[i+1][j+1],P[i][j+1]; m=np.cross(B-A,D-A); m/=np.linalg.norm(m)+1e-9; m=m if m@(Z-Y*q*.6)>0 else -m; s.tri([[A,B,C1],[A,C1,D]],[m,m],SN,PLAIN,oid=o)
        for i,e in((0,-1),(n,1)): A,B,C1,D=P[i]; g=C_+X*(w2*e)+Z*h; s.tri([[A,B,D],[A,D,g]],[X*e,X*e],SN,PLAIN,oid=o)
    return o
def flatsnow(s,x,y,z,w,d,a,t=.45): s.box(x,y,z,w*.97,d*.97,t,a,SN)
def home(s,x,y,a,W=8.5,D=7.5,h=5,col=None,roof='#7a4a2f',rh=3.6,cover=.95,left=1.,right=1.,balc=True,win='#ffe09a',chim=True,smoke=True,wood=False,stone=True,z=None,shut=None,kind=WIN,th=.5):
    r=s.rng; col=col or WOOD[r.integers(4)]; z=s.z(x,y)*.4 if z is None else z; s.occ.append((x,y,max(W,D)*.62)); X=lambda u,v:R2(x,y,a,u,v); s.box(x,y,z-3,W,D,h+3,a,col,kind=kind,par=(2.2,2.6),col2=win)
    if stone: s.box(x,y,z-1,W+.16,D+.16,2.1,a,'#b5b0a8',kind=STONE)
    s.gable(x,y,z+h,W,D,rh,a,roof,col,.9,kind=TILE if cover*min(left,right)<.8 else PLAIN,wk=PLANK); snowroof(s,x,y,z+h,W,D,rh,a,.9,cover,th,left=left,right=right)
    s.box(*X(0,-D/2-.08),z,1.3,.16,2.2,a,'#6b3f28')
    if balc: s.box(*X(0,-D/2-.65),z+2.7,W*.92,1.3,.2,a,'#7a4a2f'); s.box(*X(0,-D/2-1.25),z+2.9,W*.92,.12,.85,a,'#c98a52',kind=CORR); s.box(*X(0,-D/2-1.25),z+3.75,W*.92,.22,.14,a,SN)
    if shut:
        for u in(-W*.3,W*.3): s.box(*X(u-.75,-D/2-.06),z+1.1,.35,.12,1.3,a,shut); s.box(*X(u+.75,-D/2-.06),z+1.1,.35,.12,1.3,a,shut)
    if chim: cx,cy=X(W*.24,.9); s.box(cx,cy,z+h+rh*.3,1,1,rh*.95,a,'#9a8f86',kind=STONE); s.box(cx,cy,z+h+rh*1.25,1.25,1.25,.4,a,SN)
    if chim and smoke: s.smoke+=[(cx+.45*k,cy+k*.6,z+h+rh+1.6+k*1.2,.45+k*.33,.75-k*.15) for k in range(4)]
    if wood:
        u,v=W/2+.6,0; o=s.new()
        for i in range(5):
            for j in range(3): q=X(W/2+.55,-1.6+i*.75); s.cyl(q[0],q[1],z+j*.5,.26,.46,'#c99a66',n=7,oid=o)
        s.box(*X(W/2+.55,-.1),z+1.5,1.2,4,.3,a,SN)
    return z
def pine(s,x,y,r=2.2,lean=0,c='#2f6a52',sn=.75):
    z=s.z(x,y); g=s.rng; s.cyl(x,y,z-.3,.22,r,'#6b4a35',n=6); n=4 if r<2.4 else 5
    for k in range(n):
        f=1-k/(n+.4); rr=r*f*(1+g.normal(0,.06)); zz=z+r*(.45+k*.68); ox,oy=x+lean*zz*.06,y; s.cyl(ox,oy,zz,rr,r*1.05,c,.04,11,LEAF)
        if g.random()<sn: a=g.random()*6.3; s.cyl(ox+math.cos(a)*rr*.14,oy+math.sin(a)*rr*.14,zz+r*.36,rr*.74,r*.78,SN,.03,9,PLAIN)
def birch(s,x,y,r=3):
    z=s.z(x,y); g=s.rng; o=s.new(); s.beam((x,y,z-.2),(x+.2,y,z+r*1.9),.24,'#d9d6cf',o)
    for k in range(9): a=g.random()*6.3; h=z+r*(.7+.13*k); L=r*(.75-.06*k); e=(x+math.cos(a)*L,y+math.sin(a)*L,h+L*.8); s.beam((x+.1,y,h),e,.12,'#8f867c',o); s.beam(e,(e[0]+math.cos(a+.7)*.6,e[1]+math.sin(a+.7)*.6,e[2]+.5),.07,'#8f867c',o)
def man(s,x,y,c=None,do='stand',a=0,f=1.35,z=None,hat=None,light=False):
    g=s.rng; c=c or COAT[g.integers(len(COAT))]; hat=hat or COAT[g.integers(len(COAT))]; z=s.z(x,y) if z is None else z; o=s.new(); P=lambda u,v,h:(*R2(x,y,a,u*f,v*f),z+h*f)
    for e in(-.14,.14): s.box(*P(e,0,0)[:2],z,.2*f,.24*f,.8*f,a,'#39404f',oid=o)
    s.cyl(x,y,z+.7*f,.33*f,.78*f,c,.22*f,8,oid=o); s.ball(*P(0,0,1.68),.23*f,'#e0ad8a',1,8,PLAIN,o); s.cyl(*P(0,0,1.74),.25*f,.28*f,hat,.06*f,8,oid=o)
    arm=dict(stand=((-.45,-.1,.9),(.45,-.1,.9)),wave=((-.45,-.1,.9),(.5,-.1,2.1)),cheer=((-.5,0,2.1),(.5,0,2.1)),shovel=((.3,-.65,.8),(.1,-.75,1.0)),push=((-.2,-.75,1.15),(.2,-.75,1.15)),throw=((-.5,-.2,.9),(.35,.45,2.0)))[do]
    for e,q in zip((-.28,.28),arm): s.beam(P(e,0,1.35),P(*q),.15*f,c,o)
    if do=='shovel': s.beam(P(.25,-.35,1.3),P(.1,-1.25,.35),.07*f,'#8a6543',o); s.box(*P(.1,-1.35,0)[:2],z+.15*f,.5*f,.4*f,.12*f,a,'#d0432f')
    if light: q=P(-.5,-.2,.75); s.ball(*q,.2*f,'#ffd27a',1,7,GLOW,emi=1); s.lamps.append((q[0],q[1],q[2]+.4,hexc('#ffb85a'),4.5))
    return o
def snowman(s,x,y,f=1.,hat='#333333',scarf='#d0432f',lean=0,z=None):
    z=s.z(x,y) if z is None else z; o=s.new(); s.ball(x,y,z+.55*f,.8*f,SN,.9,11,PLAIN,o); s.ball(x+lean*.3*f,y,z+1.6*f,.57*f,SN,.95,11,PLAIN,o); X=x+lean*.55*f; s.ball(X,y,z+2.4*f,.4*f,SN,1,10,PLAIN,o); s.beam((X,y-.35*f,z+2.4*f),(X,y-.95*f,z+2.35*f),.12*f,'#e8892c'); s.cyl(x+lean*.42*f,y,z+1.98*f,.47*f,.2*f,scarf,n=10); s.cyl(X,y,z+2.72*f,.5*f,.07*f,hat,n=10); s.cyl(X,y,z+2.75*f,.3*f,.42*f,hat,n=10)
    for e in(-1,1): s.beam((x+lean*.3*f+e*.45*f,y,z+1.7*f),(x+e*1.2*f,y-.1,z+2.2*f),.07*f,'#6b4a35'); s.ball(X+e*.14*f,y-.35*f,z+2.5*f,.055*f,'#222222',1,6,PLAIN)
def carx(s,x,y,a,c,bury=0.,snow=True,L=4.6):
    z=s.z(x,y)-bury; s.occ.append((x,y,2.3)); X=lambda u,v:R2(x,y,a,u,v); o=s.new(); [s.box(*X(u,v),z,.75,.3,.75,a,'#2c2c33') for u in(-1.4,1.4) for v in(-.85,.85)]; s.box(x,y,z+.35,L,1.9,.75,a,c,oid=o); s.box(*X(-.2,0),z+1.1,L*.52,1.7,.62,a,'#35495e',c)
    if snow: s.box(*X(-.2,0),z+1.72,L*.5,1.65,.45,a,SN); s.box(*X(L*.37,0),z+1.1,L*.22,1.7,.25,a,SN); s.box(*X(-L*.42,0),z+1.1,L*.13,1.7,.25,a,SN)
def plough(s,x,y,a,c='#e8892c'):
    X=lambda u,v:R2(x,y,a,u,v); s.occ.append((x,y,3)); [s.box(*X(u,v),0,1.2,.45,1.2,a,'#2c2c33') for u in(-1.8,1.7) for v in(-1.15,1.15)]; s.box(*X(-1.3,0),1,3.6,2.4,1.5,a,c,kind=CORR); s.box(*X(1.5,0),.9,1.7,2.3,2.5,a,c); s.box(*X(2.3,0),2.1,.2,2,1,a,'#35495e'); s.ball(*X(1.4,0),3.6,.25,'#ffb02c',1,7,PLAIN); s.box(*X(3.6,.2),.15,.4,4.2,1.6,a+.25,'#e8b02c'); s.box(*X(-1.3,0),2.5,3.3,2.1,.4,a,'#a08a70')
def lampp(s,x,y,h=4.4,lit=False): z=s.z(x,y); s.cyl(x,y,z,.1,h,'#4a4f5a',n=6); s.cyl(x,y,z+h,.22,.55,'#ffe2a0' if lit else '#f3e3b0',.32,6,emi=1 if lit else 0); s.cyl(x,y,z+h+.55,.45,.3,'#4a4f5a',.05,6); s.cyl(x,y,z+h+.7,.34,.22,SN,.1,6); lit and s.lamps.append((x,y,z+h,hexc('#ffc36a'),9))
def church(s,x,y,a=0,col='#f0e6d2',cover=.95):
    z=s.z(x,y)*.4; X=lambda u,v:R2(x,y,a,u,v); s.occ+=[(x,y,8),(*X(0,-9),4)]; s.box(x,y,z-3,7,13,9,a,col,kind=WIN,par=(3,5),col2='#6f8fae'); s.gable(x,y,z+6,13,7,4.6,a+1.5708,'#7a4a3a',col,.7); snowroof(s,x,y,z+6,13,7,4.6,a+1.5708,.7,cover); q=X(0,-8.2); s.box(*q,z-3,4.2,4.2,15,a,col,kind=WIN,par=(4,4.6),col2='#5d6b7a'); s.box(*q,z+12,4.8,4.8,.4,a,'#8a5a3a'); s.ball(*q,z+13.6,2.3,'#3f7f72',.95,14,PLAIN); s.cyl(*q,z+15.2,1.1,4.6,'#3f7f72',.03,8); s.ball(q[0]-.35,q[1]+.1,z+14.15,2.05,SN,.95,12,PLAIN); t=X(0,-10.4); s.box(*t,z,1.6,.2,2.6,a,'#6b3f28')
def fence(s,pts,c='#8a6543',h=1.1,broken=.12):
    q=spline(pts,2.2) if len(pts)>2 else np.linspace(pts[0],pts[1],int(np.hypot(*(np.array(pts[1])-pts[0]))/2.2)+1); o=s.new()
    for i in range(len(q)): z=s.z(*q[i]); s.box(*q[i],z-.4,.18,.18,h+.4+s.rng.normal(0,.08),0,c,oid=o); s.box(*q[i],z+h,.26,.26,.16,0,SN)
    for a,b in zip(q[:-1],q[1:]):
        if s.rng.random()>broken: [s.beam((*a,s.z(*a)+t*h),(*b,s.z(*b)+t*h),.11,c,o) for t in(.45,.85)]
def bunting(s,a,b,za,zb,sag=1.4,cols=COAT,n=16,size=.8):
    a,b=np.array(a,float),np.array(b,float); P=[np.r_[a+(b-a)*t,za+(zb-za)*t-sag*4*t*(1-t)] for t in np.linspace(0,1,n+1)]; o=s.new()
    for i in range(n):
        s.beam(P[i],P[i+1],.07,'#555555',o); A,B=P[i]*.88+P[i+1]*.12,P[i]*.12+P[i+1]*.88; s.new(); s.tri([[A,B,(A+B)/2-[0,0,size]]],[[0,-1,0]],cols[i%len(cols)],PLAIN)
def dots(s,pts,h=None):
    for x,y in pts: s.person(x,y)
def finish(s,p,w=11,clod=70,pines=40,birches=8,xr=(-52,52),yr=(-14,122),r=(1.7,1.5)):
    s.clods(p,w,clod); g=s.rng; s.scatter(pines,lambda x,y:(pine(s,x,y,r[0]+g.random()*r[1],g.normal(0,.6)),s.occ.pop()),r=2.0,ks=(6,),x=xr,y=yr); s.scatter(birches,lambda x,y:(birch(s,x,y,2.6+g.random()),s.occ.pop()),r=1.2,ks=(6,),x=(-32,32),y=(-8,90))
