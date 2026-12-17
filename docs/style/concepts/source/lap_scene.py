"""Written by mklap.py: don't edit. The whole winter lap, 15.79 page px to the metre."""
from extra import *
from contextlib import contextmanager
LAP=[(172,30,12.0),(208,66,13.0),(240,14,13.0),(276,56,13.0),(308,20,22.0),(320,76,13.0),(242,76,13.0),(250,166,13.0),(308,164,13.0),(282,206,13.0),(326,230,22.0),(292,252,12.0),(214,244,22.0),(214,272,13.0),(302,276,22.0),(264,316,13.0),(318,344,13.0),(290,396,13.0),(230,361,13.0),(202,402,13.0),(172,362,13.0),(126,398,13.0),(118,332,13.0),(178,330,13.0),(165,268,22.0),(138,308,13.0),(106,272,13.0),(80,318,14.0),(41,315,14.0),(22,272,14.0),(63,240,14.5),(30,206,14.5),(58,160,22.0),(70,224,13.0),(94,224,13.0),(98,178,13.0),(162,208,13.0),(170,174,13.0),(104,162,13.0),(98,141,13.0),(50,137,13.0),(56,70,13.0),(26,42,13.0),(80,10,13.0),(112,48,13.0),(142,0,13.0)]  # (its corners, and how round each is)
PARTS=[(0,'dry'),(2.5,'wet'),(6.4,'dry'),(10.6,'snow'),(16,'wet'),(20.6,'snow'),(24.5,'slush'),(26.5,'ice'),(32.4,'snow'),(37.6,'wet'),(42.5,'dry'),(46,'dry')]
WIDE=dict(dry=11.4,wet=11.4,snow=12.4,slush=12.0,ice=13.8)
class Game(Map):
    X0,X1,Y0,Y1,R=-70,345,-45,485,12; step=1.0; ox=oy=0.; o0=0
    def __init__(s,*a): super().__init__(*a); s.people=[]; s.puffs=[]
    @contextmanager
    def at(s,ox,oy):
        t0,s0,c0,p0=len(s.T),len(s.smoke),len(s.occ),len(s.people); s.ox,s.oy,s.o0=ox,oy,c0; yield; s.ox=s.oy=0.; D=np.array([ox,oy,0.])
        for i in range(t0,len(s.T)): s.T[i]=np.array(s.T[i],float)+D; a=np.array(s.A[i],float); a[14:17]+=D; s.A[i]=a
        s.smoke[s0:]=[(x+ox,y+oy,z,r,q) for x,y,z,r,q in s.smoke[s0:]]; s.occ[c0:]=[(x+ox,y+oy,r) for x,y,r in s.occ[c0:]]; s.people[p0:]=[(x+ox,y+oy,*q) for x,y,*q in s.people[p0:]]
    def px(s,p): return super().px(np.asarray(p,float).reshape(-1,2)+[s.ox,s.oy])
    def _h(s,x,y): return super()._h(np.asarray(x)+s.ox,np.asarray(y)+s.oy)
    def k_at(s,x,y): return super().k_at(x+s.ox,y+s.oy)
    def clear(s,x,y,r):
        X,Y=x+s.ox,y+s.oy
        if s.rdist(X,Y)<6.6+r: return False
        return all(math.hypot(X-a,Y-b)>r+c for a,b,c in s.occ[:s.o0]) and all(math.hypot(x-a,y-b)>r+c for a,b,c in s.occ[s.o0:]) if s.ox or s.oy else all(math.hypot(X-a,Y-b)>r+c for a,b,c in s.occ)
    def rdist(s,x,y): return np.min(np.hypot(s.p[::3,0]-x,s.p[::3,1]-y)-(s.wd[::3]-11.4)/2)
    def open_(s,x,y,H_): return s.rdist(x,y+.75*H_)>6.4 and s.rdist(x,y+.4*H_)>6.4  # it doesn't stand between the eye and the road
_man=man
def man(s,x,y,c=None,do='stand',a=0,f=1.35,z=None,hat=None,light=False):
    """people who only stand, wave or cheer on the ground are live ones in the game"""
    if z is None and f==1.35 and do in('stand','wave','cheer') and c is None and hat is None: s.people.append((x,y,do,int(s.rng.integers(7)),s.z(x,y))); return
    return _man(s,x,y,c,do,a,f,z,hat,light)
import snowkit,kit
def build(live=False):
    s=Game(61,'#9fc069'); r=s.rng; h,w=s.gk.shape; yy=np.arange(h)[:,None]/s.R+s.Y0; xx=np.arange(w)[None]/s.R+s.X0; cl=['#d0432f','#e8a92c','#2f6fa8','#3f8a5e']
    p=route(LAP); p=s.p=np.vstack([p,p[:1]]); N=s.N=s.normals(p); key=[int(np.argmin(np.hypot(*(p-np.array(q)).T))) for q in[c[:2] for c in LAP]]+[len(p)-1]; at=lambda u:int(np.interp(u,np.arange(len(key)),key)); s.at_=at; s.kindof=[]
    for (u,k),(v,_) in zip(PARTS[:-1],PARTS[1:]): s.kindof+=[k]*(at(v)-at(u))
    s.kindof+=['dry']*(len(p)-len(s.kindof)); ker=np.ones(61)/61; sm1=lambda a:np.convolve(np.r_[np.repeat(a[:1],30),a,np.repeat(a[-1:],30)],ker,'valid'); s.wd=sm1(np.array([WIDE[k] for k in s.kindof])); col=np.stack([sm1(np.array([hexc(GR[k]) for k in s.kindof])[:,c]) for c in range(3)],1); s.roads=[]
    # water and paving
    s.area([(-160,142),(26,142),(25,192),(23,214),(27,232),(21,249),(11,264),(12,280),(22,296),(24,312),(4,326),(-160,332)],'#4f95bd',2)
    rv=spline([(420,132),(325,117),(285,121),(248,118),(208,107),(166,95),(125,90),(83,98),(55,91),(13,80),(-100,74)]); rn=s.normals(rv); rw=4.9+1.1*np.sin(np.arange(len(rv))*.02); q=np.r_[rv+rn*rw[:,None],(rv-rn*rw[:,None])[::-1]]; s.area(q[::4],'#4f95bd',2,False); s.river=rv
    s.area([(x+30,y+9) for x,y in((70,44),(88,42),(128,45),(134,52),(130,63),(100,62),(72,62))],'#d9ccb4',4)
    s.area([(26,192),(24,214),(28,232),(22,249),(13,264),(14,278),(24,294),(32,292),(23,278),(22,264),(31,249),(37,232),(33,214),(36,192)],'#d9ccb4',4)
    s.area([(170,400),(199,401),(223,398),(241,401),(259,397),(275,398),(277,420),(257,422),(170,422)],'#d9ccb4',4)
    s.area([(204,360),(216,357),(246,358),(254,355),(252,344),(204,344)],'#d9ccb4',4)
    for grow,c,k in((1.02,None,0),(.9,'#c3ad88',4),(.12,None,0),(0,'road',1)):
        m=np.zeros(s.gk.shape,np.uint8)
        for i in range(0,len(p)): a=s.px([p[i]])[0,0]; cv2.circle(m,(int(a[0]),int(a[1])),int((s.wd[i]/2+grow)*s.R*16),1,-1,cv2.LINE_8,4)
        m=m>0
        if c is None: s.gl[m]=1
        elif c=='road':
            s.gk[m]=1; s.gl[m]=0
            for i in range(0,len(p),2): a=s.px([p[i]])[0,0]//16; cv2.circle(s.g,(int(a[0]),int(a[1])),int(s.wd[i]/2*s.R),[float(v) for v in col[i]],-1)
        else: s.g[m]=hexc(c); s.gk[m]=k; s.gl[m]=0
    # snow: little of it in the south, nearly all of it up the mountain
    n0=nz(15*s.R,3,h,w,4); cool=ss(95,300,yy)*(1-.25*ss(375,395,yy)); sm=(n0>.80-.62*cool)&((s.gk==3)|(s.gk==6)|(s.gk==0)); grass=~sm&((s.gk==3)|(s.gk==6)|(s.gk==0)); s.gk[grass]=3; s.g[grass]*=(.92+.15*nz(40,4,h,w,2)[grass])[:,None]; s.g[sm]=hexc('#f4f7fb'); s.gk[sm]=6; me=((xx-257)/24)**2+((yy-191)/22)**2+.5*(nz(5*s.R,21,h,w,2)-.5)<1; me=me&(s.gk==6); s.gk[me]=3; s.g[me]=hexc('#9fc069'); sm&=~me; e=cv2.morphologyEx(sm.astype(np.uint8),cv2.MORPH_GRADIENT,np.ones((3,3),np.uint8))>0; s.gl[e&(s.gk!=1)]=.8
    for _ in range(40): # cracks in the icy road
        i=r.integers(at(26.7),at(32.2)); a=r.random()*6.3; q=[p[i]+r.normal(0,3,2)]
        for k in range(r.integers(3,6)): a+=r.normal(0,.5); q.append(q[-1]+r.uniform(1.2,3)*np.array([math.cos(a),math.sin(a)]))
        t=np.zeros_like(s.gl); s.stroke(t,np.array(q),.13,.6); s.gl=np.maximum(s.gl,t*(s.gk==1))
    for u0,u1,nn in((2.7,6.2,18),(16.3,20.3,16),(24.8,26.3,12),(37.9,42.3,16)):
        for _ in range(nn): i=r.integers(at(u0),at(u1)); c=p[i]+N[i]*r.uniform(-4,4); d=p[i+1]-p[i-1]; a=math.atan2(d[1],d[0]); L_=r.uniform(1,2.6); s.area([R2(*c,a,L_*math.cos(t)*r.uniform(.8,1.2),L_*.45*math.sin(t)*r.uniform(.8,1.2)) for t in np.arange(0,6.2,.9)],'#86b7d2',1)
    s.old_marks(p,90)
    for a,b,q in((10.9,15.7,.9),(20.9,24.2,.9),(32.8,37.3,.6)): s.edge(p[at(a):at(b)],12.4,q)
    s.pile(1.6,.7,.5); m=cv2.GaussianBlur((s.gk[::4,::4]==6).astype(np.float32),(0,0),2.2); hy=np.arange(s.hm.shape[0])[:,None]/s.hr+s.Y0; s.hm*=np.clip(m*1.5-.4,0,1)*(.35+.65*ss(150,270,hy)).astype(np.float32)
    flat=np.ones(s.hm.shape,np.float32); flat[int((394-s.Y0)*s.hr):int((452-s.Y0)*s.hr)]=0; flat[(np.arange(s.hm.shape[0])/s.hr+s.Y0>336)&(np.arange(s.hm.shape[0])/s.hr+s.Y0<362)]*=.6; s.hm=(s.hm*cv2.GaussianBlur(flat,(0,0),3)).astype(np.float32)
    s.stroke(s.gp,np.array([p[0]+N[0]*5.6,p[0]-N[0]*5.6]),.5,1); [s.stroke(s.gp,np.array([p[k]+N[k]*(j*1.25+(.6 if k else 0)),p[k]+N[k]*(j*1.25+.6+(.6 if k else 0))]),.6,1) for k in(3,5) for j in range(-4,4)]

    k_=np.array([np.hypot(*(rv-q).T).min() for q in p]); CROSS=[float(np.interp(i,key,np.arange(len(key)))) for i in range(60,len(p)-60) if k_[i]<2 and k_[i]==k_[i-60:i+60].min()]
    with s.at(42,70):
        # ---------- 7 the puddle jump
        px,py=154,236; s.area([(px-6,py-6),(px+3,py-7),(px+8,py-3),(px+8,py+4),(px+2,py+7),(px-6,py+6),(px-9,py)],'#55b4d8',2); a=np.arange(s.hm.shape[1])/s.hr+s.X0-s.ox; b=np.arange(s.hm.shape[0])/s.hr+s.Y0-s.oy; A_,B_=np.meshgrid(a,b); hill=11*ss(163,188,A_)*ss(216,203,A_)*np.exp(-((B_-py)/9.5)**4); s.hm=np.maximum(s.hm,hill).astype(np.float32); ii=lambda v:int((v+s.oy-s.Y0)*s.R); jj=lambda v:int((v+s.ox-s.X0)*s.R)
        reg=np.zeros(s.gk.shape,bool); reg[ii(223):ii(249),jj(161):jj(208)]=True; reg&=(s.gk!=1)&(s.gk!=2); s.g[reg]=hexc('#f6f9fd'); s.gk[reg]=6; s.gl[reg]=0; s.occ+=[(154,236,11),(172,236,11),(188,236,12),(202,236,9),(150,224,6),(160,223,7),(170,223,7),(180,224,6),(150,249,5),(160,249,5),(170,249,5)]
        for k in range(6):
            t=np.linspace(0,1,40); ln=np.stack([200-39*t,232.5+k*1.5+.8*np.sin(t*7+k)],1); s.stroke(s.gl,ln,.16,.55)
        for k in range(9): x=164+k*4.4; [(s.beam((x,v,s.z(x,v)),(x,v,s.z(x,v)+2.6),.16,'#8a6543'),s.box(x+.45,v,s.z(x,v)+1.8,.9,.1,.7,0,['#d0432f','#2f6fa8'][k%2])) for v in(230,242)]
        q=(199,236); [s.beam((q[0],q[1]+e*4,s.z(q[0],q[1]+e*4)),(q[0],q[1]+e*4,s.z(*q)+5),.35,'#8a6543') for e in(-1,1)]; s.box(*q,s.z(*q)+3.8,.3,8.4,1.4,0,'#e8a92c')
        for k in range(110):
            e=r.choice([-1,1]); x=r.uniform(145,182); y=py+e*(9.3+r.random()*4.6+(x>165)*1.6); s.clear(x,y,-9) and s.k_at(x,y) not in(1,2) and man(s,x,y,None,['cheer','wave','stand'][r.integers(3)],0 if e>0 else 3.14,z=s.z(x,y))
        for k in range(9): a_,b_=(146+k*4.3,py-8.6),(146+k*4.3,py+9.4); [s.beam((*q,s.z(*q)),(*q,s.z(*q)+2.6),.14,'#8a6543') for q in(a_,b_)]
        bunting(s,(146,py-8.6),(180,py-8.6),2.8,s.z(180,py-8.6)+3,.5,n=26,size=.7); bunting(s,(146,py+9.4),(180,py+9.4),2.8,s.z(180,py+9.4)+3,.5,n=26,size=.7); q=(143.6,229.3); s.box(*q,s.z(*q),1.2,5,1.1,0,'#d0432f'); [man(s,q[0]-1,q[1]+e,None,'stand',1.57) for e in(-1.6,0,1.6)]; [s.box(q[0]-.2,q[1]+e,s.z(*q)+1.9,.12,.8,.9,0,'#ffffff') for e in(-1.6,0,1.6)]
    with s.at(31,49):
        # ---------- 9 the giant snowman
        gx,gy=97,179; s.area([(gx+11*math.cos(t)*r.uniform(.85,1.2),gy-1.5+8.8*math.sin(t)*r.uniform(.85,1.15)) for t in np.arange(0,6.2,.5)],'#86b7d2',2); s.area([(gx-9,gy-10),(gx-4,gy-12.4),(gx-1,gy-10.6),(gx-5,gy-8)],'#86b7d2',2); s.occ.append((gx,gy,14)); o=s.new(); G='#eef3f9'
        s.ball(gx,gy,3.6,9.3,G,.72,30,PLAIN,o); s.ball(gx-1.2,gy-2.5,1.2,9.6,G,.25,24,PLAIN,o); s.ball(gx+1.5,gy,13.2,6.1,G,.84,28,PLAIN,o); s.ball(gx+4.0,gy-.3,20.6,4.25,G,.92,26,PLAIN,o); hd=np.array([gx+4,gy-.3,20.6])
        for t,hh,rr in((-2.4,8.8,.9),(-1.9,6.2,1.1),(-1.2,8.0,.8),(-.6,6.8,1.),(-2.9,7.,.9),(-1.55,16.2,.6),(-2.2,16.8,.5)): R_=8.2 if hh<12 else 5; c=(gx+(1.5 if hh>12 else 0)+R_*math.cos(t),gy+R_*math.sin(t)); s.ball(c[0],c[1],hh-1.4,rr*.75,G,2.2,9,PLAIN,o)
        for e,dz in((-1,.9),(1,.2)): s.ball(hd[0]+e*1.5,gy-4.1,hd[2]+dz,.52,'#2c2c33',1.15,10,PLAIN)
        tcyl(s,(hd[0],gy-4.1,hd[2]-.5),(hd[0]+.3,gy-7.4,hd[2]-2.2),.75,'#e8892c',.12); [s.ball(hd[0]+(k-2)*.75,gy-4.0,hd[2]-1.9-abs(k-2)*.22,.24,'#2c2c33',1,8,PLAIN) for k in range(5)]
        for dx,hh,dy in((1.2,15.,-5.6),(.6,12.2,-6.1),(-.6,7.2,-8.3)): s.ball(gx+dx,gy+dy,hh,.62,'#2c2c33',1,10,PLAIN)
        s.ball(gx-2.5,gy-11.2,.35,.6,'#2c2c33',1,9,PLAIN); t=np.array([.42,-.16,.9]); t/=np.linalg.norm(t); H0=hd+np.array([1.5,-.4,3.1]); tcyl(s,H0,H0+t*.5,4.7,'#3a3a44',n=24); tcyl(s,H0+t*.4,H0+t*4.8,3.05,'#3a3a44',n=24); tcyl(s,H0+t*.5,H0+t*1.5,3.15,'#d0432f',n=24)
        cl=['#d0432f','#e8a92c','#2f6fa8','#3f8a5e']
        for k in range(26): f=lambda u:np.array([gx+2.9+4.7*math.cos(u),gy-.3+4.6*math.sin(u),17.1+.9*math.cos(u)+.25*math.sin(3*u)]); s.beam(f(k/26*6.283),f((k+1)/26*6.283),1.5,cl[k//2%4])
        q=f(5.2)
        for k in range(11): nx=q+np.array([.55,-.62,-1.75]) if k<8 else q+np.array([2.1,-.5,-1.2]); nx[2]=max(nx[2],.5); s.beam(q,nx,1.5,cl[k%4]); q=nx
        a1=np.array([gx-3.6,gy,14.2]); b1=np.array([gx-12.5,gy+1,10.2]); s.beam(a1,b1,.75,'#6b4a35'); s.beam(b1,b1+[-1.8,0,-1.6],.4,'#6b4a35'); s.beam(b1,b1+[-2,0,.5],.4,'#6b4a35'); q=np.array([gx+13.5,gy-8.5,.5]); s.beam(q,q+[8.5,2.6,0],.75,'#6b4a35'); s.beam(q+[8.5,2.6,0],q+[10.2,4.2,.4],.4,'#6b4a35'); s.beam(q+[8.5,2.6,0],q+[10.6,2,.2],.4,'#6b4a35') # one arm is down already
        for A0,B0 in(((17,-5,0),(7,-1.6,13.5)),((18.5,1,0),(8,0,15.)),((14.5,-9.5,0),(6.6,-3.6,17)),((19,5,0),(8,1.5,12))): # held up with planks
            a_,b_=np.array([gx+A0[0],gy+A0[1],0.]),np.array([gx+B0[0],gy+B0[1],B0[2]]); s.beam(a_,b_,.5,'#c98a52'); s.box(b_[0]-.3,b_[1],b_[2]-.8,.5,2,1.6,0,'#c98a52'); s.box(a_[0],a_[1],0,1.4,1,.5,0,'#8a6543')
        for x,y,c,hh,rr,tl in((-10.5,-6.5,'#e8a92c',11,3.6,(2,1.2)),(-4,-12,'#d0432f',7.5,3.2,(1,1.6)),(8.5,-11.5,'#2f8f95',9,3.3,(-1,1.5)),(-14,2,'#8a4f93',10.5,3.3,(2.2,0))): parasol(s,gx+x,gy+y,c,hh,rr,0,tl)
        for i,(x,y) in enumerate(((-16,-9),(-20.5,-10.5),(-25,-11),(-13,-13.5))): barrow(s,gx+x,gy+y,.25); man(s,*R2(gx+x,gy+y,.25,-2.4,0),None,'push',1.82)
        [s.beam((gx-5.5+e,gy-13,0),(gx-3+e,gy-6.2,9),.18,'#c98a52') for e in(-.45,.45)]; [s.beam((gx-5.95+2.5*k,gy-13+6.8*k,9*k),(gx-5.05+2.5*k,gy-13+6.8*k,9*k),.13,'#c98a52') for k in np.arange(.06,1,.09)]; man(s,gx-4,gy-9,'#d0432f','shovel',3.14,z=5)
        for x,y,do in((4,-13,'shovel'),(1,-14.5,'stand'),(11.5,-13.5,'wave'),(-8,-14.5,'shovel'),(20.5,-3,'push'),(16,-13,'cheer')): man(s,gx+x,gy+y,None,do,r.random()*6 if do!='push' else -1.57)
        for e in(0,): x,y=gx+6.5,gy-13.2; s.beam((x,y,0),(x,y,1.9),.16,'#555555'); tcyl(s,(x,y,2.4),(x-.1,y+.5,2.45),1.05,'#c9d1d8',n=16); [s.beam((x-.05+.9*math.cos(t),y+.2,2.4+.9*math.sin(t)),(x-.05-.9*math.cos(t),y+.2,2.4-.9*math.sin(t)),.2,'#2f6fa8') for t in(0,1.05,2.1)] # a fan
        stall(s,gx-24,gy-3,.1,'#e8739a'); man(s,gx-23,gy-5.5); man(s,gx-25.3,gy-6)
    # ---------- the viaduct and its train
    a0,b0=np.array([-90.,93.6]),np.array([370.,158.]); L_=np.hypot(*(b0-a0)); u=(b0-a0)/L_; ang=math.atan2(u[1],u[0]); Hh=12.; P=[0.]; x=0
    while x<L_: x+=13.5; P.append(x)
    ok=[];
    for t in P:
        q=a0+u*t; i=np.argmin(np.hypot(*(p-q).T)); near=np.hypot(*(p[i]-q)); ok.append(t) if near>8.4 else None
    st='#c9bda6'; o1,o2=s.new(),s.new()
    for t in ok: q=a0+u*t; s.box(*q,-1,2.6,5,Hh,ang,st,kind=BRICK); s.box(*q,-1,3.3,5.8,1.9,ang,'#b5a88f',kind=BRICK); s.occ.append((*q,2.5))
    for t0,t1 in zip(ok[:-1],ok[1:]):
        n_=26; sp=t1-t0-2.6; rise=min(sp/2,7.5)
        for k in range(n_):
            c=(k+.5)/n_*2-1; zb=Hh-1.2-rise+rise*math.sqrt(max(0,1-c*c)); q=a0+u*(t0+1.3+sp*(k+.5)/n_); s.box(*q,zb,sp/n_+.02,4.8,Hh-zb,ang,st,oid=o1,kind=PLAIN)
    q=a0+u*L_/2; s.box(*q,Hh,L_,5.6,.6,ang,'#b5a88f',oid=o2); nrm=np.array([-u[1],u[0]]); [s.box(*(q+nrm*e*2.6),Hh+.6,L_,.4,.9,ang,st) for e in(-1,1)]; [s.box(*(q+nrm*e*.8),Hh+.6,L_,.15,.18,ang,'#555555') for e in(-1,1)]
    for t in np.arange(0,L_,2.4): s.box(*(a0+u*t),Hh+.55,.35,2.4,.12,ang,'#7a5a40',oid=o2)
    s.via=(a0,u,L_,ang,Hh)
    for u_ in(CROSS):
        c0=at(u_); J=[i for i in range(c0-70,c0+70) if min(np.hypot(*(rv-p[i]).T))<7.6]
        for e in(-1,1):
            o=s.new(); [s.beam((*(p[i]+N[i]*e*6.2),.9),(*(p[i+4]+N[i+4]*e*6.2),.9),.45,'#8a6543',o) for i in range(J[0],J[-1],4)]; [s.box(*(p[i]+N[i]*e*6.2),-1,.5,.5,2.5,0,'#7a5a40') for i in range(J[0],J[-1]+1,8)]
    s.live=live
    with s.at(50,26):
        x,y=170,97; s.occ+=[(x,y,9),(158,103,7),(179,105,5)]; s.box(x,y,-3,13,8,8.5,.2,'#8f5a3a',kind=CORR); s.gable(x,y,5.5,13,8,3.8,.2,'#a8492f','#8f5a3a',.8); snowroof(s,x,y,5.5,13,8,3.8,.2,.8,.3,.4,.1); s.box(*R2(x,y,.2,0,-4.1),0,4,.2,3.6,.2,'#5a3a28'); wc=np.array([160.8,89.4,3.4]);
        for e in()if s.live else(-.75,.75): [s.beam(wc+[4.2*math.cos(t),e,4.2*math.sin(t)],wc+[4.2*math.cos(t+.5236),e,4.2*math.sin(t+.5236)],.45,'#7a5a40') for t in np.arange(0,6.2,.5236)]; [s.beam(wc+[0,e,0],wc+[4.2*math.cos(t),e,4.2*math.sin(t)],.25,'#8a6543') for t in np.arange(0,6.2,1.0472)]
        for t in()if s.live else np.arange(0,6.2,.5236): q=wc+[3.9*math.cos(t),0,3.9*math.sin(t)]; tt=np.array([math.cos(t),0,math.sin(t)]); s.beam(q-tt*.7+[0,-.8,0],q-tt*.7+[0,.8,0],.9,'#a8774a')
        tcyl(s,wc-[0,1.2,0],wc+[0,4,0],.4,'#555555'); s.smoke+=[(wc[0]+r.normal(0,2.4),wc[1]-1+r.normal(0,.8),.4+r.random()*2.4,.4+r.random()*.5,.85) for _ in range(9)]
        def logs(x,y,a,n=4,L=6): s.occ.append((x,y,4)); [tcyl(s,(*R2(x,y,a,-L/2,(k-(n-1-j)/2)*.95),.5+j*.82+s.z(x,y)),(*R2(x,y,a,L/2,(k-(n-1-j)/2)*.95),.5+j*.82+s.z(x,y)),.47,'#8a5a3a',n=9,cap='#e0b883') for j in range(n) for k in range(n-j)]
        logs(156,102,.3); logs(181,100.5,1.2,3,5); logs(178,108,.2,4);
    s.cows=[]
    with s.at(62,44):
        # ---------- 4 the cows come out
        s.occ+=[(186,150,9),(196,140,8),(200,155,9),(186,162,6),(184,138,9),(192,132,8),(205,143,9),(180,128,5)]; x,y,a=180,158,-.15; s.box(x,y,-3,15,9,8.6,a,'#b23a2e',kind=CORR); s.gable(x,y,5.6,15,9,4.6,a,'#7a4a3a','#b23a2e',.8,wk=CORR); snowroof(s,x,y,5.6,15,9,4.6,a,.8,.22,.4); X=lambda u_,v:R2(x,y,a,u_,v); s.box(*X(0,-4.6),0,4.6,.2,4.2,a,'#3a2a24'); [s.box(*X(e*3.6,-4.9),0,2.3,.2,4.1,a,'#f3ead6') for e in(-1,1)]
        for q,al,j in(((181,149.5),-1.4,0),((185,144.5),-.7,1.1),((190,139.5),-.4,0),((178,142),-2.2,1.3),((194,147),.2,1.),((200,139),.1,0),((188,134),-.9,0),((203,148),1,1.2),((197,154),1.4,0),((182,137),-2.5,0),((206,155),.6,0)): s.cows.append((q[0]+s.ox,q[1]+s.oy,al))
        fence(s,[(174,148),(172,136),(182,129),(197,131),(209,139),(214,152),(208,164),(190,168)],broken=.02)
        for k in range(17): t=k/16; q=np.array([173.5+t*12,133-t*6.5+4*abs(t-.5)]) if k<9 else np.array([199+(k-9)*1.7,128.5+(k-9)*1.9]); s.k_at(*q)!=1 and man(s,*q,None,['wave','cheer','stand'][k%3],3.14)
    with s.at(24,222):
        for x,y,R_ in((-27,2,3),(-34,14,4),(-31,60,4.5),(-22,70,3.4),(-36,52,4.6),(-38,34,3.2),(-24,-14,3.6),(-36,-8,3)): an=np.linspace(0,6.28,9)[:-1]; prism(s,[(x+R_*s.rng.uniform(.75,1.15)*math.cos(t),y+R_*.8*s.rng.uniform(.75,1.15)*math.sin(t)) for t in an],-.2,.6,'#cfe4ef','#f4f8fb')
        def boathouse(x,y,a,c,ro,W=6,D=9,cover=.5,door=True):
            X=lambda u,v:R2(x,y,a,u,v); s.occ.append((x,y,6)); [s.cyl(*X(u,v),-2,.22,3.2,'#6b4a35',n=7) for u in(-W/2+.4,W/2-.4) for v in np.linspace(-D/2+.4,D/2-.4,4)]; s.box(x,y,1,W+1,D+1.6,.25,a,'#b98a5a',topk=PLANK); s.box(x,y,1.2,W,D,3.8,a,c,kind=CORR); s.gable(x,y,5,D,W,2.8,a+1.5708,ro,c,.6,wk=CORR); snowroof(s,x,y,5,D,W,2.8,a+1.5708,.6,cover,.4); F=-D/2
            s.box(*X(0,F-.06),1.25,3,.16,2.8,a,CR); s.box(*X(0,F-.12),1.35,2.6,.16,2.5,a,DK if door else '#8a6543'); door and s.ball(*X(0,F-.3),1.9,.75,'#f6efdf',.7,9,PLAIN); window(s,x,y,a,0,F,5.2,.8,.9); s.ball(*X(W/2-.6,F-.25),3,.42,'#e0452f',1,9,PLAIN)
        for x,y,a,c,ro,cv in((-6.5,0,-.12,'#b5462f','#5f6470',.5),(-10,17.5,-.3,'#e8b54a','#7a4a3a',.4),(-17,30,-.35,'#3f7f95','#5f6470',.7),(-20.5,53,-.2,'#b5462f','#7a4a3a',.4)): boathouse(x,y,a,c,ro,cover=cv)
        def boat(x,y,a,c,mast=True,z=-.1,L_=5.5,top=True):
            X=lambda u,v:R2(x,y,a,u,v); prism(s,[X(L_/2,0),X(L_*.22,.95),X(-L_/2,.8),X(-L_/2,-.8),X(L_*.22,-.95)],z,1,c,'#e0b883'); s.box(*X(-.6,0),z+1,1.6,1.2,1,a,CR) if top else None; mast and s.beam((*X(.5,0),z+1),(*X(.5,0),z+6.8),.14,'#d9d6cf'); mast and s.beam((*X(.5,0),z+1.9),(*X(-2.3,0),z+1.9),.3,'#2f6fa8')
        for x,y,a,n in((-15,9,-.1,11),(-23,40,-.25,13)): # piers
            X=lambda u,v:R2(x,y,a,u,v); s.box(x,y,.75,n+6,2,.25,a,'#b98a5a',topk=PLANK); [s.cyl(*X(u,e),-2,.18,3.5,'#6b4a35',n=6) for u in np.arange(-n/2,n/2+1,3.5) for e in(-.9,.9)]
            for k in range(3): boat(*X(-n/2+1+k*3.9,-3.8),a+1.57,['#ffffff','#d0432f','#2f8f95'][k]);
        x,y=-27.5,11.5; s.cyl(x,y,.2,1.7,1.2,'#cfc2a8',n=14);
        for k in range(4): s.cyl(x,y,1.4+k*1.5,1.05-.08*k,1.5,['#ffffff','#d0432f'][k%2],.97-.08*k,14)
        s.cyl(x,y,7.4,1.1,.2,DK,n=14); s.cyl(x,y,7.6,.6,1.1,'#ffe2a0',n=10); s.cyl(x,y,8.7,.95,.9,'#d0432f',.05,12)
        x,y,a=-2.5,-14,-.05; s.box(x-3.5,y-2,.9,16,13,.3,a,'#b98a5a',topk=PLANK); s.occ.append((x-3,y,9)); s.box(x,y+1,1.2,8.5,7,3.6,a,'#f0e6d2',kind=CORR); s.gable(x,y+1,4.8,8.5,7,3,a,'#3f7f95','#f0e6d2',.8); snowroof(s,x,y+1,4.8,8.5,7,3,a,.8,.4); [window(s,x,y+1,a,u,-3.5,2,1.2,1.5,'#3f7f95') for u in(-2.9,2.9)]; s.box(*R2(x,y+1,a,0,-3.6),1.2,1.2,.16,2.3,a,'#b5462f'); sign(s,x,y+1,a,2.2,-4.3,4.2,'fish')
        for u,v,c in((-8.5,-5,'#d0432f'),(-5,-6.2,'#ffffff'),(-8.5,-.5,'#2f6fa8'),(-1,-6,'#e8a92c')): q=(x+u,y+v); s.cyl(*q,1.2,.75,.95,'#ffffff',n=10); parasol(s,*q,c,3,1.8,1.2); [man(s,q[0]+e,q[1]-.2,None,'stand',1.57*e,1.15,1.2) for e in(-1.2,1.2)]
        for x,y,a,c in((52,21,.5,'#d0432f'),(64,18,.2,'#2f8f95'),(29,-8,.4,'#ffffff')): # boats on land, being painted for summer
            [s.box(*R2(x,y,a,u,0),0,.35,2,1.1,a,BR) for u in(-1.5,1.5)]; boat(x,y,a,c,False,1.1,6.5); s.occ.append((x,y,4)); man(s,*R2(x,y,a,0,-2.1),None,'push',a+3.14); s.cyl(*R2(x,y,a,1.2,-2.2),0,.3,.5,c,n=8)
        for x,y,a,W,h,c,ro,aw,wt in((35,40,-.1,7,8.4,'#e8b54a','#a8492f','#2f6fa8','fish'),(43,39,-.12,7,7.6,'#d98f6a','#7a4a3a',None,None),(27,56,-.15,7,8.8,'#f6efdf','#a8492f','#d0432f','cup'),(35,55,-.12,7,8,'#7fa8bd','#7a4a3a',None,None),(43,54,-.1,7,9,'#b5462f','#5f6470',None,None)): tall(s,x,y,a,W,7.5,h,c,ro,aw,wt,'#f6efdf' if c!='#f6efdf' else '#3f7f95',3.2,.5)
        for x,y,d in((3.5,3,'stand'),(3,21,'wave'),(-7.5,40,'stand'),(-8.5,54,'stand'),(-19,9.6,'stand'),(-27,40.5,'wave'),(17,30.5,'stand'),(24,29.5,'stand'),(9.5,46.6,'wave'),(3.2,-5,'wave')): man(s,x,y,None,d,s.rng.random()*6,z=1 if x<-15 else None)
        man(s,-36,52,'#e0762c','stand',0,z=.4); s.box(-34.4,52.5,.4,1,1,.9,0,'#8a6543'); s.beam((-35.6,51.3,1.6),(-32.2,48.8,2.5),.08,'#333333'); tcyl(s,(-37.4,53.3,.4),(-37.4,53.3,1.2),.45,'#d0432f')
        q=[(2,-30),(1,-8),(4.6,10),(-1.4,27),(-11.2,42),(-10,56),(0,74)]; t=spline(q,1.4); o=s.new(); [s.box(*(u_+v_)/2,-.4,1.5,.5,.95,math.atan2(*(v_-u_)[::-1]),'#b5b0a8',kind=STONE,oid=o) for u_,v_ in zip(t[:-1],t[1:])]
        for x,y in((4.2,15),(-5.5,34),(-9,48)): lampp(s,x,y)
    with s.at(35,82):
        # ---------- 6 the ski station shuts
        x,y=116,272; s.occ+=[(x,y,9),(107,268,5)]; z=home(s,x,y,.08,15,9,6,'#a8693f','#5f7f95',4,cover=.75,right=.9,left=.7,shut='#b5462f',z=0); tcyl(s,(x-11,y+1,7.5),(x-11,y+1,8.2),3,'#e8a92c',n=20); s.beam((x-11,y+1,0),(x-11,y+1,7.5),.9,'#6d7685')
        Q=[np.array(v,float) for v in((x-11,y+1,8),(67,315,15),(34,396,21))]; s.cable=[v+[35,82,0] for v in Q]
        for a_,b_ in zip(Q[:-1],Q[1:]): [s.beam(a_+[e*2,e*1.2,0],b_+[e*2,e*1.2,0],.13,'#39404c') for e in(-1,1)]
        for v in Q[1:]: s.cyl(v[0],v[1],0,.6,v[2],'#6d7685',.4,10); s.beam(v-[2.4,1.4,0],v+[2.4,1.4,0],.45,'#6d7685')
        for k in range(14): v=np.array([124+k%5*2.0,263.2+k//5*1.8]); z=s.z(*v); s.box(*v,z+.3,1.7,.7,.18,.1,'#d0432f'); s.box(v[0],v[1]+.35,z+.45,1.7,.12,1.2,.1,'#d0432f'); s.beam((*v,z+.4),(v[0],v[1],z+2.8),.12,'#555555')
        s.occ.append((128,265,5)); s.van(106.5,265.5,.5,'#e8a92c',5.5,2.3,1.2,'#e8a92c'); [man(s,*v,'#e0762c',d_,a) for v,d_,a in(((122,266),'push',-1.57),((110,263.8),'push',1.6),((125.5,260.6),'stand',0))]
        for k in range(13): v=(109.5+k*.8,266.3); z=s.z(*v); s.beam((*v,z),(v[0]+.1,v[1]+.7,z+3),.2,cl[k%4]) # skis in a row, waiting to fall
        for v,a,c in(((88,262),.3,None),((84,284),-.2,'#5f87a0'),((146,272+8-4),.2,'#b5462f'),((78,270),.1,'#d9a441')): s.clear(*v,5) and home(s,*v,a,8.5,7,5,c,cover=.85,left=.9,right=.8,wood=True)
    with s.at(236,392):
        # tracks and platforms
        for y in(40.5,52): s.box(-90,y,-.2,480,4,.35,0,'#b5ab9c'); [s.box(x,y,.1,.4,2.6,.15,0,'#7a5a40') for x in np.arange(-326,130,1.5)]; [s.box(-90,y+e,.25,480,.16,.2,0,'#555555') for e in(-.8,.8)]
        s.box(0,35.6,-.3,86,5,1.2,0,'#cfc4b0'); s.box(0,37.9,.88,86,.3,.06,0,'#f2c94c'); s.box(0,46.2,-.3,74,5,1.2,0,'#cfc4b0'); s.box(0,43.9,.88,74,.3,.06,0,'#f2c94c'); s.gk[int((32+s.oy-s.Y0)*s.R):int((55+s.oy-s.Y0)*s.R),int((180-s.X0)*s.R):]=4; s.g[int((32+s.oy-s.Y0)*s.R):int((55+s.oy-s.Y0)*s.R),int((180-s.X0)*s.R):]=hexc('#cbbfa9'); s.gl[int((32+s.oy-s.Y0)*s.R):int((55+s.oy-s.Y0)*s.R),int((180-s.X0)*s.R):]=0; pass
        for k in range(5): # the mountain train in the station
            x=-38+k*11.4; e=k in(0,4); [s.box(x+u,40.5,.4,2.2,2.2,.5,0,DK) for u in(-3.4,3.4)]; s.box(x,40.5,.9,10.8,2.8,1.4,0,'#c23c2c'); s.box(x,40.5,2.3,10.8,2.75,1.1,0,'#35495e'); [s.box(x+u,40.5,2.3,.45,2.85,1.1,0,CR) for u in np.arange(-5.2,5.3,2.08)]; s.box(x,40.5,3.4,10.9,2.9,.5,0,CR); [s.box(x+u,39.05,1,1.2,.1,2.3,0,'#e8a92c') for u in(-2.1,2.1)]
            if k in(1,3): s.box(x,40.5,3.9,7,1.6,.35,0,SN)
        for y,xs in((35.8,(-36,-31,28,33)),(46.4,np.arange(-24,28,8))): # canopies
            x0,x1=min(xs)-3,max(xs)+3
            if y<40:
                for a_,b_ in((-38,-29),(26,35)): s.box((a_+b_)/2,y,4.7,b_-a_,4.6,.25,0,'#3f7f95'); s.box((a_+b_)/2,y-2.3,4.5,b_-a_,.12,.55,0,CR,kind=CORR)
            else: s.box((x0+x1)/2,y,4.7,x1-x0,4.6,.25,0,'#3f7f95'); s.box((x0+x1)/2,y-2.3,4.5,x1-x0,.12,.55,0,CR,kind=CORR); s.box((x0+x1)/2-8,y+.4,4.95,(x1-x0)*.5,3.4,.3,0,SN)
            [s.box(x,y,.9,.25,.25,3.8,0,'#3f5f6f') for x in xs]
        # the station house
        x,y=-1,28.5; s.occ+=[(x,y,9),(x-11,y,6),(x+11,y,6)]
        for e in(-1,1): s.box(x+e*10.5,y,-1,11,7,6,0,'#f0d9a8'); s.gable(x+e*10.5,y,5,11,7,2.8,0,'#a8492f','#f0d9a8',.6); snowroof(s,x+e*10.5,y,5,11,7,2.8,0,.6,.5,.4); [window(s,x+e*10.5,y,0,u,-3.5,1.1,1.3,2.2,'#3f7f63','#d0432f') for u in(-3.4,0,3.4)]
        s.box(x,y,-1,10.5,8.6,10,0,'#f0d9a8'); s.gable(x,y,9,8.6,10.5,4.2,1.5708,'#a8492f','#f0d9a8',.7); snowroof(s,x,y,9,8.6,10.5,4.2,1.5708,.7,.45,.4); [s.box(x+u,y-4.3,-.5,.5,.3,9.5,0,'#d9b98a') for u in(-5,5)]; s.box(x,y-4.35,4.9,10.5,.3,.35,0,'#d9b98a')
        tcyl(s,(x,y-4.3,10.3),(x,y-4.75,10.3),1.65,'#6b4530',n=24); tcyl(s,(x,y-4.75,10.3),(x,y-4.85,10.3),1.4,'#ffffff',n=24); s.beam((x,y-4.95,10.3),(x,y-4.95,11.3),.16,DK); s.beam((x,y-4.95,10.3),(x+.7,y-4.95,10.),.18,DK)
        [window(s,x,y,0,u,-4.3,5.9,1.2,2,None,'#e8739a') for u in(-3.2,0,3.2)]; [(s.box(x+u,y-4.36,.0,1.9,.16,3.2,0,'#5a4030'),s.box(x+u,y-4.42,.1,1.5,.16,2.9,0,'#ffe6a6'),s.box(x+u,y-4.5,.1,.12,.1,2.9,0,'#5a4030')) for u in(-3,0,3)]; awning(s,x,y,0,0,-4.3,4.7,10,'#3f7f95',2)
        q=(x+4,y+1.2); s.box(*q,10,1,1,3.4,0,'#9a8f86',kind=STONE)
        # cafe, taxis, car park
        for u,c in((12,'#d0432f'),(16.5,'#e8a92c'),(21,'#d0432f')): tableset(s,u,20.6+.6*(u%2),c)
        for k,c in enumerate(('#f2c94c','#f2c94c')): carx(s,-6+k*7,15.2+k*.3,.06,c,snow=False); s.box(-6.3+k*7,15.2+k*.3,1.72,.9,.4,.35,.06,'#ffffff')
        for k in range(6): xx=-35+k*3.4; s.stroke(s.gp,np.array([(xx-1.7,15.5),(xx-1.7,21)]),.16,1); k!=3 and carx(s,xx,18.3-.2*k,1.57,['#2f6fa8','#d0432f','#3f8a5e','','#ffffff','#8a4f93'][k],snow=k%2==0)
        s.stroke(s.gp,np.array([(-15.2,14.7),(-15.2,20)]),.16,1); s.box(27,15,.4,9,2.5,2.9,.12,'#2f8f95'); s.box(27,15,1.6,9.1,2.6,1.1,.12,'#35495e'); [s.box(*R2(27,15,.12,u,0),1.6,.3,2.65,1.1,.12,'#2f8f95') for u in np.arange(-4.4,4.5,1.75)]; s.box(27,15,3.3,9,2.5,.2,.12,CR); [s.box(*R2(27,15,.12,u,v),0,1,.3,1,.12,DK) for u in(-2.8,2.8) for v in(-1.2,1.2)]; s.occ.append((27,15,6)) # the bus
        # shops over the road
        for k,(w,ro,aw,what,sh,kw) in enumerate((('#8fbfc4','#a8492f','#d0432f','bread','#f6efdf',dict(h=7.4)),('#e8a35f','#7a4a3a','#2f6fa8','bike','#3f7f63',dict(h=8.2,timber=True)),('#f3e6c8','#a8492f','#3f8a5e','flower','#b5462f',dict(h=7.6)),('#e79aa4','#8a4a3a','#e8a92c','cheese','#f6efdf',dict(h=8.4,step=True)))): tall(s,-28+k*9,-45+.6*k,.03,8,7.5,wall=w,roof=ro,aw=aw,what=what,shut=sh,cover=.5,**kw)
        s.occ+=[(q_,27,5) for q_ in range(-60,45,9)]
        for x,y,d in((-29,35.4,'stand'),(-26,36.4,'stand'),(-21,35.2,'wave'),(18,36.3,'stand'),(21,35.4,'stand'),(25,36.4,'wave'),(30,35.2,'stand'),(-20,46,'stand'),(-11,46.6,'stand'),(-3,45.6,'wave'),(6,46.4,'stand'),(14,45.8,'stand')): man(s,x,y,None,d,s.rng.random()*6,z=.9); s.rng.random()<.6 and s.box(x+.9,y-.1,.9,.8,.45,.8,.2,COAT[s.rng.integers(7)])
        for x,y,d in((-10,20.5,'push'),(-3,20,'stand'),(3,20.8,'wave'),(8,17.5,'stand'),(-12,13.5,'stand'),(15,13.5,'stand'),(-22,-36.5,'stand'),(-12,-36.6,'wave'),(1,-35.6,'stand')): man(s,x,y,None,d,s.rng.random()*6)
        bike(s,4.5,12.6,.1,'#d0432f'); bike(s,6.8,12.9,.1,'#3f8a5e'); [lampp(s,*q) for q in((-18,9.5),(10,11.8),(21,20-9.5),(-8,-35))]; bunting(s,(-13,23.6),(11,23.6),6.6,6.6,1.2,n=26,size=.8)
    with s.at(30,9):
        # ---------- 1 the square
        x,y=100,53; s.occ.append((x,y,4)); s.cyl(x,y,0,3.2,1,'#cfc2a8',n=20,top='#6ab0d0'); s.cyl(x,y,0,.5,2.8,'#cfc2a8'); s.cyl(x,y,2.6,1.5,.4,'#cfc2a8',top='#6ab0d0',n=14); s.smoke+=[(x+r.normal(0,.5),y+r.normal(0,.5),3.2+k*.3,.3,.8) for k in range(5)]; church(s,131,60,.1,cover=.3)
        for x,y,a,c in((82,56,.1,'#d0432f'),(88,57.5,0,'#3f8a5e'),(112,57,-.1,'#e8a92c'),(118,55,-.2,'#2f6fa8')): stall(s,x,y,a,c); man(s,x+.5,y-2.4); man(s,x-1,y-2.2)
        for x,y,c in((90,47.5,'#e8a92c'),(106,46.5,'#d0432f'),(112.5,48.5,'#2f8f95'),(76,48,'#8a4f93')): parasol(s,x,y,c,3.2,2.2); s.cyl(x+.7,y-.3,0,.8,.9,'#ffffff',n=10); man(s,x-1.2,y-.4,None,'stand',1.57)
        v=(95.5,46.8); s.box(*v,.5,2.6,.9,.2,.2,'#d0432f'); s.box(v[0]-1,v[1]-.2,.6,.5,.9,1,.2,'#d0432f'); man(s,v[0]+.3,v[1],'#f0c9a0','cheer',1.4,1.2,.5) # out in the sun
    d_=p[2]-p[0]; a=math.atan2(d_[1],d_[0])-math.pi/2; X=lambda e,v:R2(*p[0],a,e,v); [s.beam((*X(e*7.4,0),0),(*X(e*7.4,0),7.6),.55,'#8a6543') for e in(-1,1)]; bunting(s,X(-7.4,0),X(7.4,0),7.6,7.6,1.2,n=15,size=1.)
    # houses: the village in the south, a few on their own further up
    s.occ+=[(128,226,25),(150,224,9),(258,190,27),(243,203,10)]+[(q_,398.5,5) for q_ in range(172,284,8)]+[(q_,341,7) for q_ in range(204,256,8)]+[(q_,310,9) for q_ in range(186,246,9)]
    Wl=['#f0e6d2','#e8c98a','#d98f6a','#b5462f','#5f87a0','#8fae7a','#a8693f','#e6b3a0']; cnt=0
    for tr in range(30000):
        up=tr>9000
        if up and cnt<500: cnt=500
        if cnt>=532: break
        if not up and cnt>80: continue
        y=r.uniform(115,470) if up else r.uniform(-30,118); x=r.uniform(-45,330); W2,D2=r.uniform(7.5,10),r.uniform(6.5,8); hh,rh=4.4+r.random()*2.4,r.uniform(3,4.2); dd=s.rdist(x,y)
        if not(12.4<dd<(38 if up else 30)) or not all(s.k_at(x+i,y+j) in(3,6) for i in(-5.5,0,5.5) for j in(-5.5,0,5.5)) or not s.clear(x,y,5.6) or not s.open_(x,y+D2/2,hh+rh*.8): continue
        if abs(y-(93.6+(x+90)*.14))<11: continue  # (the viaduct)
        a=facing(p,x,y)+r.normal(0,.08); a=a if abs(math.sin(a))<.75 else a+1.5708
        home(s,x,y,a,W2,D2,hh,Wl[r.integers(8)],['#a8492f','#7a4a2f','#8a4a3a','#b5613a'][r.integers(4)],rh,cover=.45+.4*(y>230),left=max(0,r.random()*.9-.3+.6*(y>230)),right=max(0,r.random()*.9-.3+.5*(y>230)),balc=r.random()<.5,smoke=r.random()<.4,shut=['#3f7f63','#b5462f',None][r.integers(3)],z=0,wood=up); cnt+=1
    # fences along the river, so that nobody drives in
    for e in(-1,1):
        run=[]
        for i in range(0,len(rv),6):
            q=rv[i]+rn[i]*e*(rw[i]+1.1); near=s.rdist(*q); ok=8.2<near<46 and s.k_at(*q)!=2 and all(math.hypot(q[0]-a,q[1]-b)>c*.8 for a,b,c in s.occ)
            if ok: run.append(tuple(q))
            if (not ok or i+6>=len(rv)) and len(run)>2: fence(s,run,broken=0)
            if not ok: run=[]
    for a,b in((10.8,15.8),(20.8,24.3)): s.clods(p[at(a):at(b)],12.4,110)
    far=lambda f,H_:(lambda a_,b_:(f(a_,b_),s.occ.pop()) if s.open_(a_,b_,H_) and s.rdist(a_,b_)<70 else s.occ.pop() if False else None)
    s.scatter(900,lambda a_,b_:s.ball(a_,b_,s.z(a_,b_)+.22,.2+.12*r.random(),['#f2c94c','#ffffff','#b58ad0','#f2c94c','#e8739a'][r.integers(5)],1,5,PLAIN) if s.rdist(a_,b_)<45 else None,r=.12,ks=(3,),x=(-40,335),y=(-25,470))
    def plant(n_,f,H_,r_,ks,X_,Y_):
        c=0
        for _ in range(n_*25):
            if c>=n_: break
            a_,b_=r.uniform(*X_),r.uniform(*Y_)
            if s.k_at(a_,b_) in ks and s.rdist(a_,b_)<62 and s.open_(a_,b_,H_) and s.clear(a_,b_,r_): f(a_,b_); s.occ.append((a_,b_,r_*.8)); c+=1
    plant(90,lambda a_,b_:(s.tree(a_,b_,1.9+r.random()*.9,['#a5cf6a','#8cc05a','#f0b8c8'][r.integers(3)]),s.occ.pop()),5,2.3,(3,),(-60,335),(-35,230))
    plant(230,lambda a_,b_:(pine(s,a_,b_,2.1+r.random()*1.7,r.normal(0,.5),'#2f6a52',.6),s.occ.pop()),10,2.3,(6,3),(185,340),(212,480)); plant(150,lambda a_,b_:(pine(s,a_,b_,2.+r.random()*1.6,0,'#35735a',.65),s.occ.pop()),10,2.4,(6,),(-60,335),(150,480)); plant(60,lambda a_,b_:birch(s,a_,b_,2.8),6,1.5,(6,3),(-50,330),(110,460))
    plant(70,lambda a_,b_:man(s,a_,b_,None,['stand','wave'][r.integers(2)]),2,.9,(3,4),(60,290),(0,105)); plant(36,lambda a_,b_:man(s,a_,b_,None,['stand','wave'][r.integers(2)]),2,.9,(3,4,6),(10,290),(120,420))
    for x,y in((115,36),(150,57),(192,48),(212,40),(236,52)): s.clear(x,y,-.3) and lampp(s,x,y)
    return s
