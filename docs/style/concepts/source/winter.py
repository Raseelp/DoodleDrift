"""The last week of winter: the whole lap as one drawing model. python winter.py <view> ...  (views at the bottom)"""
import sys,os,json,time; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from snowkit import *
import warnings; warnings.filterwarnings('ignore')
class Map(Snow): X0,X1,Y0,Y1,R=-30,270,-30,385,14; step=1.0
LAP=[(100,34),(128,37),(150,28),(170,42),(188,30),(208,40),(213,62),(197,77),(191,95),(202,114),(221,132),(225,158),(207,180),(181,185),(170,202),(188,217),(211,226),(218,246),(201,263),(177,257),(159,269),(139,287),(112,291),(95,276),(104,259),(126,250),(135,233),(122,214),(99,211),(78,225),(56,231),(38,217),(34,193),(40,168),(58,152),(84,155),(111,159),(127,145),(117,127),(92,121),(66,117),(45,104),(36,82),(46,60),(62,47),(78,34)]
GR=dict(dry='#a89d8e',wet='#77757f',snow='#c6d0e0',slush='#9296a6',ice='#a9d6e8')
# where the ground changes, as points of LAP: the colour always turns before the corner it matters for
PARTS=[(0,'dry'),(2.5,'wet'),(8.6,'dry'),(12.2,'snow'),(24.6,'slush'),(28.6,'ice'),(34.5,'snow'),(39.5,'wet'),(43.6,'dry'),(46,'dry')]
def tcyl(s,a,b,r,col,r2=None,n=12,oid=None,cap=None,kind=PLAIN,emi=0):
    oid=oid or s.new(); a,b=np.array(a,float),np.array(b,float); r2=r if r2 is None else r2; D=b-a; L=np.linalg.norm(D); D/=L; S=np.cross(D,[0,0,1.] if abs(D[2])<.95 else [1.,0,0]); S/=np.linalg.norm(S); N=np.cross(D,S); t=np.linspace(0,2*np.pi,n+1); P=[math.cos(k)*S+math.sin(k)*N for k in t]
    for i in range(n):
        m=P[i]+P[i+1]; m/=np.linalg.norm(m); s.tri([[a+P[i]*r,a+P[i+1]*r,b+P[i+1]*r2],[a+P[i]*r,b+P[i+1]*r2,b+P[i]*r2]],[m,m],col,kind,oid=oid,emi=emi); s.tri([[a,a+P[i]*r,a+P[i+1]*r],[b,b+P[i]*r2,b+P[i+1]*r2]],[-D,D],cap or col,0,oid=oid)
    return oid
def parasol(s,x,y,c,h=3.4,r=2.1,z=None,tilt=(0,0)):
    z=s.z(x,y) if z is None else z; t=np.array([x+tilt[0],y+tilt[1],z+h]); s.beam((x,y,z),t,.11,'#8a6543'); o=s.new(); n=10; up=np.array([tilt[0]*.25,tilt[1]*.25,1.]); up/=np.linalg.norm(up); U=np.cross(up,[0,1,0]); U/=np.linalg.norm(U); V_=np.cross(up,U)
    for k in range(n): a,b=k*2*np.pi/n,(k+1)*2*np.pi/n; A=t-up*.1+(U*math.cos(a)+V_*math.sin(a))*r; B=t-up*.1+(U*math.cos(b)+V_*math.sin(b))*r; q=t+up*r*.42; m=np.cross(B-A,q-A); m/=np.linalg.norm(m); m=m if m@up>0 else -m; s.tri([[A,B,q]],[m],c if k%2 else '#fff6e6',0,oid=o)
def cow(s,x,y,a,z=None,c=None,jump=0):
    r=s.rng; o=s.new(); z=(s.z(x,y) if z is None else z)+jump; c=c or ['#a8693f','#f3ece0'][r.integers(2)]; f=1.25; X=lambda u,v:R2(x,y,a,u*f,v*f)
    dk='#6b4530' if c!='#a8693f' else '#f3ece0'; Z=z+1.25*f
    tcyl(s,(*X(-1.0,0),Z),(*X(-.35,0),Z),.42*f,c,.56*f,n=12,oid=o); tcyl(s,(*X(-.35,0),Z),(*X(.75,0),Z),.56*f,c,.5*f,n=12,oid=o); tcyl(s,(*X(.75,0),Z),(*X(1.3,0),Z+.32*f),.42*f,c,.26*f,n=10,oid=o)
    s.ball(*X(-1.0,0),Z,.42*f,c,1,10,PLAIN,o); s.ball(*X(.75,0),Z,.5*f,c,1,10,PLAIN,o); s.ball(*X(-.25,.2),Z+.2*f,.46*f,dk,.9,10,PLAIN); s.ball(*X(.5,-.22),Z+.16*f,.38*f,dk,.9,10,PLAIN); s.ball(*X(-.8,-.2),Z+.15*f,.3*f,dk,.9,9,PLAIN)
    h=Z+.42*f; tcyl(s,(*X(1.2,0),h),(*X(1.85,0),h-.24*f),.3*f,dk,.2*f,n=10); s.ball(*X(1.86,0),h-.25*f,.21*f,'#e8b0a8',1,8,PLAIN)
    for e in(-1,1): s.beam((*X(1.25,e*.2),h+.1),(*X(1.2,e*.62),h+.12),.17*f,dk); s.beam((*X(1.28,e*.14),h+.25),(*X(1.34,e*.34),h+.62*f),.11,'#f6ecd2')
    s.beam((*X(-1.38,0),Z+.2),(*X(-1.6-.3*(jump>0),0),Z+(.7 if jump else -.7)),.12,dk)
    for u in(-.8,.8):
        for v in(-.3,.3): s.beam((*X(u,v),z+.9*f),(*X(u+(.55 if u>0 else -.65)*(jump>0),v),z+.1*(jump>0)),.22*f,'#5a4030',o)
def barrow(s,x,y,a,load=SN): z=s.z(x,y); X=lambda u,v:R2(x,y,a,u,v); s.box(*X(0,0),z+.5,1.5,1,.45,a,'#3f7f5a'); s.ball(*X(0,0),z+1.05,.62,load,.75,9,PLAIN); tcyl(s,(*X(1,-.12),z+.35),(*X(1,.12),z+.35),.35,'#2c2c33',n=9); [s.beam((*X(-.6,v),z+.7),(*X(-1.7,v),z+1),.1,'#8a6543') for v in(-.4,.4)]
def stall(s,x,y,a,c): z=s.z(x,y); s.occ.append((x,y,2.4)); s.box(x,y,z,3.6,2.2,1.1,a,'#c98a52',kind=CORR); [s.box(*R2(x,y,a,u,v),z,.14,.14,2.8,a,'#8a6543') for u in(-1.7,1.7) for v in(-1,1)]; s.box(x,y,z+2.8,4,3,.2,a,c); [s.box(*R2(x,y,a,u,0),z+2.95,.5,3.1,.14,a,'#fff6e6') for u in(-1.5,-.5,.5,1.5)]; [s.ball(*R2(x,y,a,-1.3+k*.5,-.6),z+1.25,.22,['#d0432f','#e8a92c','#6fae4a'][k%3],1,6,PLAIN) for k in range(6)]
def build():
    s=Map(61,'#9fc069'); r=s.rng; yy=np.arange(s.gk.shape[0])[:,None]/s.R+s.Y0; h,w=s.gk.shape; W_=11.4
    lake=[(-60,252),(10,250),(40,244),(66,241),(63,222),(50,205),(48,182),(57,163),(40,146),(10,138),(-60,134)]; s.area(lake,'#4f95bd',2)
    river=[(300,100),(250,90),(215,92),(191,91),(160,82),(128,73),(96,70),(64,76),(42,71),(10,62),(-60,58)]; rv=spline(river); n=s.normals(rv); wd=4.6+1.2*np.sin(np.arange(len(rv))*.02); q=np.r_[rv+n*wd[:,None],(rv-n*wd[:,None])[::-1]]; s.area(q[::4],'#4f95bd',2,False)
    s.area([(70,43),(88,41),(128,44),(134,52),(130,63),(100,62),(72,62)],'#d9ccb4',4)
    p=s.road(LAP+[LAP[0]],W_,GR['dry'],'#c3ad88',None,False,kw=.9); s.p=p; key=[int(np.argmin(np.hypot(*(p-np.array(q)).T))) for q in LAP]+[len(p)-1]; at=lambda u:int(np.interp(u,np.arange(len(key)),key)); s.at=at; cs=[]; s.kindof=[]
    for (u,k),(v,_) in zip(PARTS[:-1],PARTS[1:]): s.kindof+= [k]*(at(v)-at(u))
    s.kindof+=['dry']*(len(p)-len(s.kindof)); col=np.array([hexc(GR[k]) for k in s.kindof]); ker=np.ones(41)/41; col=np.stack([np.convolve(np.r_[np.repeat(col[:1,c],20),col[:,c],np.repeat(col[-1:,c],20)],ker,'valid') for c in range(3)],1)
    for i in range(0,len(p),2): c=s.px([p[i]])[0,0]//16; cv2.circle(s.g,(int(c[0]),int(c[1])),int(W_/2*s.R),[float(v) for v in col[i]],-1)
    # snow: a little left in the south, nearly all of it in the north
    n0=nz(15*s.R,3,h,w,4); cool=ss(70,235,yy); sm=(n0>.80-.62*cool)&(s.gk==3)|(n0>.80-.62*cool)&(s.gk==6); grass=~sm&((s.gk==3)|(s.gk==6)); s.gk[grass]=3; s.g[grass]*=(.92+.15*nz(40,4,h,w,2)[grass])[:,None]; s.g[sm]=hexc('#f4f7fb'); s.gk[sm]=6; me=((np.arange(w)[None]/s.R+s.X0-193)/24)**2+((yy-147)/22)**2+.5*(nz(5*s.R,21,h,w,2)-.5)<1; me&=(s.gk==6); s.gk[me]=3; s.g[me]=hexc('#9fc069'); sm&=~me; e=cv2.morphologyEx(sm.astype(np.uint8),cv2.MORPH_GRADIENT,np.ones((3,3),np.uint8))>0; s.gl[e&(s.gk!=1)]=.8
    # the lake: solid by the shore and under the road, open further out
    L=(s.gk==2)&(yy>130)&(yy<256); d=cv2.distanceTransform((s.gk!=1).astype(np.uint8),cv2.DIST_L2,5)/s.R; xx=np.arange(w)[None]/s.R+s.X0; ice=L&((d<9+7*(nz(6*s.R,8,h,w,2)-.3))|((nz(5*s.R,12,h,w,2)>.60)&(xx<26))); s.g[ice]=hexc('#dcecf4'); e=cv2.morphologyEx(ice.astype(np.uint8),cv2.MORPH_GRADIENT,np.ones((3,3),np.uint8))>0; s.gl[e&(s.gk!=1)]=.9; s.ice=ice
    for _ in range(26):
        a=r.random()*6.3; i=r.integers(at(28.8),at(34)); q=[p[i]+r.normal(0,7,2)]
        for k in range(r.integers(3,7)): a+=r.normal(0,.5); q.append(q[-1]+r.uniform(1.5,4)*np.array([math.cos(a),math.sin(a)]))
        t=np.zeros_like(s.gl); s.stroke(t,np.array(q),.13,.6); s.gl=np.maximum(s.gl,t*((s.gk==2)&ice|(s.gk==1)))
    N=s.normals(p)
    for u0,u1,nn in((2.7,8.4,16),(24.8,28.4,20),(39.8,43.4,12)): # puddles
        for _ in range(nn): i=r.integers(at(u0),at(u1)); c=p[i]+N[i]*r.uniform(-4,4); d=p[i+1]-p[i-1]; a=math.atan2(d[1],d[0]); L_=r.uniform(1,2.6); s.area([R2(*c,a,L_*math.cos(t)*r.uniform(.8,1.2),L_*.45*math.sin(t)*r.uniform(.8,1.2)) for t in np.arange(0,6.2,.9)],'#86b7d2',1)
    s.old_marks(p,70); A,B=at(12.6),at(24.4); s.edge(p[A:B],W_,.9); s.edge(p[at(34.8):at(38.8)],W_,.6); s.pile(1.6,.7,.5); m=cv2.GaussianBlur((s.gk[::4,::4]==6).astype(np.float32),(0,0),2.2); s.hm*=np.clip(m*1.5-.4,0,1)*(.35+.65*ss(110,200,np.arange(s.hm.shape[0])[:,None]/s.hr+s.Y0)).astype(np.float32); s.hm=s.hm.astype(np.float32)
    s.stroke(s.gp,np.array([p[0]+N[0]*5.6,p[0]-N[0]*5.6]),.5,1); [s.stroke(s.gp,np.array([p[k]+N[k]*(j*1.25+(.6 if k else 0)),p[k]+N[k]*(j*1.25+.6+(.6 if k else 0))]),.6,1) for k in(3,5) for j in range(-4,4)]
    # ---------- 7 the puddle jump
    px,py=154,236; s.area([(px-6,py-6),(px+3,py-7),(px+8,py-3),(px+8,py+4),(px+2,py+7),(px-6,py+6),(px-9,py)],'#55b4d8',2); a=np.arange(s.hm.shape[1])/s.hr+s.X0; b=np.arange(s.hm.shape[0])/s.hr+s.Y0; A_,B_=np.meshgrid(a,b); hill=11*ss(163,188,A_)*ss(216,203,A_)*np.exp(-((B_-py)/9.5)**4); s.hm=np.maximum(s.hm,hill).astype(np.float32); ii=lambda v:int((v-s.Y0)*s.R); jj=lambda v:int((v-s.X0)*s.R)
    reg=np.zeros(s.gk.shape,bool); reg[ii(223):ii(249),jj(161):jj(208)]=True; reg&=(s.gk!=1)&(s.gk!=2); s.g[reg]=hexc('#f6f9fd'); s.gk[reg]=6; s.gl[reg]=0; s.occ+=[(154,236,11),(172,236,11),(188,236,12),(202,236,9),(150,224,6),(160,223,7),(170,223,7),(180,224,6),(150,249,5),(160,249,5),(170,249,5)]
    for k in range(6):
        t=np.linspace(0,1,40); ln=np.stack([200-39*t,232.5+k*1.5+.8*np.sin(t*7+k)],1); s.stroke(s.gl,ln,.16,.55)
    for k in range(9): x=164+k*4.4; [(s.beam((x,v,s.z(x,v)),(x,v,s.z(x,v)+2.6),.16,'#8a6543'),s.box(x+.45,v,s.z(x,v)+1.8,.9,.1,.7,0,['#d0432f','#2f6fa8'][k%2])) for v in(230,242)]
    q=(199,236); [s.beam((q[0],q[1]+e*4,s.z(q[0],q[1]+e*4)),(q[0],q[1]+e*4,s.z(*q)+5),.35,'#8a6543') for e in(-1,1)]; s.box(*q,s.z(*q)+3.8,.3,8.4,1.4,0,'#e8a92c')
    def skier(x,y,c,z=None,hat=None,a=1.57): z=s.z(x,y) if z is None else z; man(s,x,y,c,'cheer',a,1.35,z+.15,hat); [s.beam((x+1.5,y+e,z+.12),(x-1.6,y+e,z+.12),.2,'#2f6fa8') for e in(-.28,.28)]
    for x,y,c,hh in((184,236,'#e8a92c','#d0432f'),(176,235,'#8a4f93','#e8e8e8'),(168,237.5,'#3f8a5e','#e8a92c'),(188,239,'#2f6fa8',None),(189.5,234,'#d0432f',None),(191,237,'#e0762c',None)): skier(x,y,c,None,hh)
    skier(157.5,236.5,'#f3ece0',-.2,'#e0762c'); s.ball(157,236.5,1.4,.95,'#f7d34a',.85,10,PLAIN) # someone came as a duck
    man(s,150.5,233.5,'#d0432f','cheer',0,z=-1.2); s.smoke+=[(155.5+r.normal(0,1),236.5+r.normal(0,1.5),.4+r.random(),.5+r.random()*.5,.9) for _ in range(7)]
    for k in range(70):
        e=r.choice([-1,1]); x=r.uniform(145,182); y=py+e*(9.3+r.random()*4.6+(x>165)*1.6); s.clear(x,y,-9) and s.k_at(x,y) not in(1,2) and man(s,x,y,None,['cheer','wave','stand'][r.integers(3)],0 if e>0 else 3.14,z=s.z(x,y))
    for k in range(9): a_,b_=(146+k*4.3,py-8.6),(146+k*4.3,py+9.4); [s.beam((*q,s.z(*q)),(*q,s.z(*q)+2.6),.14,'#8a6543') for q in(a_,b_)]
    bunting(s,(146,py-8.6),(180,py-8.6),2.8,s.z(180,py-8.6)+3,.5,n=26,size=.7); bunting(s,(146,py+9.4),(180,py+9.4),2.8,s.z(180,py+9.4)+3,.5,n=26,size=.7); q=(143.6,229.3); s.box(*q,s.z(*q),1.2,5,1.1,0,'#d0432f'); [man(s,q[0]-1,q[1]+e,None,'stand',1.57) for e in(-1.6,0,1.6)]; [s.box(q[0]-.2,q[1]+e,s.z(*q)+1.9,.12,.8,.9,0,'#ffffff') for e in(-1.6,0,1.6)]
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
    a0,b0=np.array([-34.,77.]),np.array([274.,120.]); L_=np.hypot(*(b0-a0)); u=(b0-a0)/L_; ang=math.atan2(u[1],u[0]); Hh=12.; P=[0.]; x=0
    while x<L_: x+=13.5; P.append(x)
    ok=[];
    for t in P:
        q=a0+u*t; i=np.argmin(np.hypot(*(p-q).T)); near=np.hypot(*(p[i]-q)); ok.append(t) if near>W_/2+2.4 else None
    st='#c9bda6'; o1,o2=s.new(),s.new()
    for t in ok: q=a0+u*t; s.box(*q,-1,2.6,5,Hh,ang,st,kind=BRICK); s.box(*q,-1,3.3,5.8,1.9,ang,'#b5a88f',kind=BRICK); s.occ.append((*q,2.5))
    for t0,t1 in zip(ok[:-1],ok[1:]):
        n_=26; sp=t1-t0-2.6; rise=min(sp/2,7.5)
        for k in range(n_):
            c=(k+.5)/n_*2-1; zb=Hh-1.2-rise+rise*math.sqrt(max(0,1-c*c)); q=a0+u*(t0+1.3+sp*(k+.5)/n_); s.box(*q,zb,sp/n_+.02,4.8,Hh-zb,ang,st,oid=o1,kind=PLAIN)
    q=a0+u*L_/2; s.box(*q,Hh,L_,5.6,.6,ang,'#b5a88f',oid=o2); nrm=np.array([-u[1],u[0]]); [s.box(*(q+nrm*e*2.6),Hh+.6,L_,.4,.9,ang,st) for e in(-1,1)]; [s.box(*(q+nrm*e*.8),Hh+.6,L_,.15,.18,ang,'#555555') for e in(-1,1)]
    for t in np.arange(0,L_,2.4): s.box(*(a0+u*t),Hh+.55,.35,2.4,.12,ang,'#7a5a40',oid=o2)
    zt=Hh+.9; s.train=[]
    for k in range(6):
        t=62+k*11.4; q=a0+u*t; X=lambda f,v:R2(*q,ang,f,v); c='#b5462f' if k in(0,5) else '#f0e6d2'; s.box(*q,zt,10.6,2.7,.5,ang,'#2c2c33'); s.box(*q,zt+.5,10.6,2.8,1.1,ang,'#b5462f'); s.box(*q,zt+1.6,10.5,2.75,1,ang,'#35495e','#35495e'); [s.box(*X(f,0),zt+1.6,.5,2.85,1,ang,'#f0e6d2') for f in np.arange(-5,5.1,2.5)]; s.box(*q,zt+2.6,10.7,2.85,.4,ang,'#f0e6d2')
        if k in(1,2): [s.beam((*X(f,-.9+v*.35),zt+3.1),(*X(f+2.2,-.9+v*.35),zt+3.1),.16,cl[(v+k)%4]) for f in(-4,-.9,2.2) for v in range(6)]
        if k in(3,4):
            for f in(-3.4,-.6,2.2): [tcyl(s,(*X(f+g,.0),zt+3.75),(*X(f+g,.1),zt+3.75),.62,'#2c2c33',n=10,cap='#dfe6ee') for g in(0,1.6)]; s.beam((*X(f,.05),zt+3.75),(*X(f+1.6,.05),zt+4.2),.14,cl[k%4]); s.beam((*X(f+.8,.05),zt+3.7),(*X(f+.5,.05),zt+4.7),.14,cl[k%4])
    # ---------- 3 the sawmill in the flood, 2 bridges
    for u_ in(8,42.6):
        c0=at(u_); J=[i for i in range(c0-70,c0+70) if min(np.hypot(*(rv-p[i]).T))<7.2]
        for e in(-1,1):
            o=s.new(); [s.beam((*(p[i]+N[i]*e*6.2),.9),(*(p[i+4]+N[i+4]*e*6.2),.9),.45,'#8a6543',o) for i in range(J[0],J[-1],4)]; [s.box(*(p[i]+N[i]*e*6.2),-1,.5,.5,2.5,0,'#7a5a40') for i in range(J[0],J[-1]+1,8)]
    x,y=170,97; s.occ+=[(x,y,9),(158,103,7),(179,105,5)]; s.box(x,y,-3,13,8,8.5,.2,'#8f5a3a',kind=CORR); s.gable(x,y,5.5,13,8,3.8,.2,'#a8492f','#8f5a3a',.8); snowroof(s,x,y,5.5,13,8,3.8,.2,.8,.3,.4,.1); s.box(*R2(x,y,.2,0,-4.1),0,4,.2,3.6,.2,'#5a3a28'); wc=np.array([160.8,89.4,3.4]);
    for e in(-.75,.75): pr=None; [s.beam(wc+[4.2*math.cos(t),e,4.2*math.sin(t)],wc+[4.2*math.cos(t+.5236),e,4.2*math.sin(t+.5236)],.45,'#7a5a40') for t in np.arange(0,6.2,.5236)]; [s.beam(wc+[0,e,0],wc+[4.2*math.cos(t),e,4.2*math.sin(t)],.25,'#8a6543') for t in np.arange(0,6.2,1.0472)]
    for t in np.arange(0,6.2,.5236): q=wc+[3.9*math.cos(t),0,3.9*math.sin(t)]; tt=np.array([math.cos(t),0,math.sin(t)]); s.beam(q-tt*.7+[0,-.8,0],q-tt*.7+[0,.8,0],.9,'#a8774a')
    tcyl(s,wc-[0,1.2,0],wc+[0,4,0],.4,'#555555'); s.smoke+=[(wc[0]+r.normal(0,2.4),wc[1]-1+r.normal(0,.8),.4+r.random()*2.4,.4+r.random()*.5,.85) for _ in range(9)]
    def logs(x,y,a,n=4,L=6): s.occ.append((x,y,4)); [tcyl(s,(*R2(x,y,a,-L/2,(k-(n-1-j)/2)*.95),.5+j*.82+s.z(x,y)),(*R2(x,y,a,L/2,(k-(n-1-j)/2)*.95),.5+j*.82+s.z(x,y)),.47,'#8a5a3a',n=9,cap='#e0b883') for j in range(n) for k in range(n-j)]
    logs(156,102,.3); logs(181,100.5,1.2,3,5); logs(178,108,.2,4); logs(162,110,-.2,3);
    for x,y,a in((150,80,.5),(143,77,.2),(140,79.5,.6),(133,74,.3),(181,87.5,.1),(120,72.5,.1),(105,71,-.2),(205,92.5,.2)): tcyl(s,(*R2(x,y,a,-2.4,0),.1),(*R2(x,y,a,2.4,0),.1),.45,'#8a5a3a',n=9,cap='#e0b883')
    man(s,*R2(143,77,.2,0,0),'#d0432f','cheer',0,z=.45); [man(s,x,y,None,do,a) for x,y,do,a in((174,91.6,'wave',0),(163,96,'push',1.2),(176,102.5,'stand',2))]
    # ---------- 4 the cows come out
    s.occ+=[(186,150,9),(196,140,8),(200,155,9),(186,162,6),(184,138,9),(192,132,8),(205,143,9),(180,128,5)]; x,y,a=180,158,-.15; s.box(x,y,-3,15,9,8.6,a,'#b23a2e',kind=CORR); s.gable(x,y,5.6,15,9,4.6,a,'#7a4a3a','#b23a2e',.8,wk=CORR); snowroof(s,x,y,5.6,15,9,4.6,a,.8,.22,.4); X=lambda u_,v:R2(x,y,a,u_,v); s.box(*X(0,-4.6),0,4.6,.2,4.2,a,'#3a2a24'); [s.box(*X(e*3.6,-4.9),0,2.3,.2,4.1,a,'#f3ead6') for e in(-1,1)]
    for q,al,j in(((181,149.5),-1.4,0),((185,144.5),-.7,1.1),((190,139.5),-.4,0),((178,142),-2.2,1.3),((194,147),.2,1.),((200,139),.1,0),((188,134),-.9,0),((203,148),1,1.2),((197,154),1.4,0),((182,137),-2.5,0),((206,155),.6,0)): cow(s,*q,al,None,None,j)
    fence(s,[(174,148),(172,136),(182,129),(197,131),(209,139),(214,152),(208,164),(190,168)],broken=.02)
    for k in range(17): t=k/16; q=np.array([173.5+t*12,133-t*6.5+4*abs(t-.5)]) if k<9 else np.array([199+(k-9)*1.7,128.5+(k-9)*1.9]); s.k_at(*q)!=1 and man(s,*q,None,['wave','cheer','stand'][k%3],3.14)
    # ---------- 8 the lake breaks up
    for x,y,R_ in((14,206,4.6),(4,190,5.5),(16,176,3.6),(-6,212,5),(2,172,4),(20,160,3.2),(-10,178,5),(12,226,3.8),(-4,232,5)): an=np.linspace(0,6.28,9)[:-1]; prism(s,[(x+R_*r.uniform(.75,1.15)*math.cos(t),y+R_*.8*r.uniform(.75,1.15)*math.sin(t)) for t in an],-.2,.6,'#cfe4ef','#f4f8fb')
    man(s,14,206,'#e0762c','stand',0,z=.4); s.box(15.6,206.5,.4,1,1,.9,0,'#8a6543'); s.beam((14.4,205.3,1.6),(17.8,202.8,2.5),.08,'#333333'); tcyl(s,(12.6,207.3,.4),(12.6,207.3,1.2),.45,'#d0432f')
    for x,y in((9,199),(10.5,200),(8,197.5),(11,215),(20,182),(-1,202),(21,184)): s.ball(x,y,.2,.5,'#f6f1e4',.7,8,PLAIN); s.ball(x+.45,y,.75,.24,'#3f8a5e',1,7,PLAIN,s.oid); s.beam((x+.6,y,.72),(x+.95,y,.68),.12,'#e8a92c')
    def hut(x,y,a,c,z=0): s.occ.append((x,y,2.4)); s.box(x,y,z,2.8,2.8,2.6,a,c,kind=CORR); s.gable(x,y,z+2.6,2.8,2.8,1.1,a,'#6b4a35',c,.25); s.box(*R2(x,y,a,0,-1.45),z,1,.1,1.9,a,'#f3ead2')
    hut(52,192,.1,'#d0432f'); hut(54,185,-.2,'#e8a92c'); hut(51.5,178,.1,'#2f6fa8'); hut(21,197,.3,'#3f8a5e'); x,y=55.5,200; hut(x,y,1.3,'#8a4f93',.6); s.box(x,y,.2,3.2,3.2,.4,1.3,'#8a6543'); x,y=57.5,206.5; s.beam((56,202,.6),(57,204.8,.9),.12,'#333333'); s.box(x,y,.9,3.4,1.4,1.1,1.3,'#3f7f5a'); s.box(*R2(x,y,1.3,-.9,0),1.9,1.5,1.5,1.5,1.3,'#3f7f5a'); [s.box(*R2(x,y,1.3,u_,v),0,k,.45,k,1.3,'#2c2c33') for u_,v,k in((-1.1,1,1.9),(-1.1,-1,1.9),(1.3,.8,1.1),(1.3,-.8,1.1))]; [man(s,x,y,None,d_,a) for x,y,d_,a in((53.5,209,'wave',0),(50.5,187.5,'push',1.57),(56,175,'stand',1))]
    s.box(50,168,.6,9,2.2,.3,-.5,'#b98a5a',topk=PLANK) if False else None
    # ---------- 6 the ski station shuts
    x,y=116,272; s.occ+=[(x,y,9),(107,268,5)]; z=home(s,x,y,.08,15,9,6,'#a8693f','#5f7f95',4,cover=.75,right=.9,left=.7,shut='#b5462f',z=0); tcyl(s,(x-11,y+1,7.5),(x-11,y+1,8.2),3,'#e8a92c',n=20); s.beam((x-11,y+1,0),(x-11,y+1,7.5),.9,'#6d7685')
    Q=[np.array(v,float) for v in((x-11,y+1,8),(83,296,15),(56,338,20))]
    for a_,b_ in zip(Q[:-1],Q[1:]): [s.beam(a_+[e*2,e*1.2,0],b_+[e*2,e*1.2,0],.13,'#39404c') for e in(-1,1)]
    for v in Q[1:]: s.cyl(v[0],v[1],0,.6,v[2],'#6d7685',.4,10); s.beam(v-[2.4,1.4,0],v+[2.4,1.4,0],.45,'#6d7685')
    for k,t in enumerate((.25,.62,1.15,1.45,1.8)): a_,b_=(Q[0],Q[1]) if t<1 else (Q[1],Q[2]); e=1 if k%2 else -1; v=a_+(b_-a_)*(t%1)+[e*2,e*1.2,0]; s.beam(v,v-[0,0,1.6],.12,'#39404c'); s.box(v[0],v[1],v[2]-4,2.5,2.1,2.4,.5,cl[k%4]); s.box(v[0],v[1],v[2]-3.1,2.58,2.18,1,.5,'#bfe0ee',cl[k%4])
    for k in range(14): v=np.array([124+k%5*2.0,263.2+k//5*1.8]); z=s.z(*v); s.box(*v,z+.3,1.7,.7,.18,.1,'#d0432f'); s.box(v[0],v[1]+.35,z+.45,1.7,.12,1.2,.1,'#d0432f'); s.beam((*v,z+.4),(v[0],v[1],z+2.8),.12,'#555555')
    s.occ.append((128,265,5)); s.van(106.5,265.5,.5,'#e8a92c',5.5,2.3,1.2,'#e8a92c'); [man(s,*v,'#e0762c',d_,a) for v,d_,a in(((122,266),'push',-1.57),((110,263.8),'push',1.6),((125.5,260.6),'stand',0))]
    for k in range(13): v=(109.5+k*.8,266.3); z=s.z(*v); s.beam((*v,z),(v[0]+.1,v[1]+.7,z+3),.2,cl[k%4]) # skis in a row, waiting to fall
    for v,a,c in(((88,262),.3,None),((84,284),-.2,'#5f87a0'),((146,272+8-4),.2,'#b5462f'),((78,270),.1,'#d9a441')): s.clear(*v,5) and home(s,*v,a,8.5,7,5,c,cover=.85,left=.9,right=.8,wood=True)
    # ---------- 1 the square
    x,y=100,53; s.occ.append((x,y,4)); s.cyl(x,y,0,3.2,1,'#cfc2a8',n=20,top='#6ab0d0'); s.cyl(x,y,0,.5,2.8,'#cfc2a8'); s.cyl(x,y,2.6,1.5,.4,'#cfc2a8',top='#6ab0d0',n=14); s.smoke+=[(x+r.normal(0,.5),y+r.normal(0,.5),3.2+k*.3,.3,.8) for k in range(5)]; church(s,131,60,.1,cover=.3)
    for x,y,a,c in((82,56,.1,'#d0432f'),(88,57.5,0,'#3f8a5e'),(112,57,-.1,'#e8a92c'),(118,55,-.2,'#2f6fa8')): stall(s,x,y,a,c); man(s,x+.5,y-2.4); man(s,x-1,y-2.2)
    for x,y,c in((90,47.5,'#e8a92c'),(106,46.5,'#d0432f'),(112.5,48.5,'#2f8f95'),(76,48,'#8a4f93')): parasol(s,x,y,c,3.2,2.2); s.cyl(x+.7,y-.3,0,.8,.9,'#ffffff',n=10); man(s,x-1.2,y-.4,None,'stand',1.57)
    v=(95.5,46.8); s.box(*v,.5,2.6,.9,.2,.2,'#d0432f'); s.box(v[0]-1,v[1]-.2,.6,.5,.9,1,.2,'#d0432f'); man(s,v[0]+.3,v[1],'#f0c9a0','cheer',1.4,1.2,.5) # out in the sun
    d_=p[2]-p[0]; a=math.atan2(d_[1],d_[0])-math.pi/2; X=lambda e,v:R2(*p[0],a,e,v); [s.beam((*X(e*7.4,0),0),(*X(e*7.4,0),7.6),.55,'#8a6543') for e in(-1,1)]; bunting(s,X(-7.4,0),X(7.4,0),7.6,7.6,1.2,n=15,size=1.)
    # houses: the village in the south, a few more along the way
    Wl=['#f0e6d2','#e8c98a','#d98f6a','#b5462f','#5f87a0','#8fae7a','#a8693f','#e6b3a0']; cnt=0
    for _ in range(6000):
        if cnt>44: break
        y=r.uniform(-4,72); x=r.uniform(-12,250); dd=np.min(np.hypot(*(p-[x,y]).T)); dd=0 if 78<x<132 and 8<y<34 and dd<19 else dd; W2,D2=r.uniform(7.5,10),r.uniform(6.5,8)
        if 11.8<dd<26 and s.k_at(x,y) in(3,6) and s.clear(x,y,5.4) and all(s.k_at(x+i,y+j) in(3,6) for i in(-5,5) for j in(-5,5)): home(s,x,y,facing(p,x,y)+r.normal(0,.08),W2,D2,4.4+r.random()*2.4,Wl[r.integers(8)],['#a8492f','#7a4a2f','#8a4a3a','#b5613a'][r.integers(4)],r.uniform(3,4.2),cover=.45,left=max(0,r.random()*.9-.3),right=max(0,r.random()*.9-.3),balc=r.random()<.5,smoke=r.random()<.4,shut=['#3f7f63','#b5462f',None][r.integers(3)],z=0); cnt+=1
    for x,y,a,c in((58,131,.2,'#b5462f'),(142,118,.1,'#e8c98a'),(238,120,.2,None),(236,170,-.3,'#5f87a0'),(146,186,.1,None),(152,172,-.2,'#d9a441'),(68,262,.2,None),(70,186+4,.1,'#b5462f'),(20,108,.1,'#e8c98a'),(142,140,.1,None)): s.clear(x,y,5) and s.k_at(x,y) in(3,6) and home(s,x,y,a,9,7.5,5,c,'#7a4a2f',cover=.6,left=.5+.4*(y>160),right=.3+.5*(y>160),wood=True,shut='#3f7f63')
    # life between
    s.scatter(500,lambda a_,b_:s.ball(a_,b_,s.z(a_,b_)+.22,.2+.12*r.random(),['#f2c94c','#ffffff','#b58ad0','#f2c94c','#e8739a'][r.integers(5)],1,5,PLAIN),r=.12,ks=(3,),x=(-20,260),y=(-10,200)); s.clods(p[A:B],W_,90)
    s.scatter(34,lambda a_,b_:(s.tree(a_,b_,1.9+r.random()*.9,['#a5cf6a','#8cc05a','#f0b8c8'][r.integers(3)]),s.occ.pop()),r=2.2,ks=(3,),x=(-20,260),y=(-8,150)); s.scatter(120,lambda a_,b_:(pine(s,a_,b_,2.1+r.random()*1.7,r.normal(0,.5),'#2f6a52',.6),s.occ.pop()),r=2.3,ks=(6,3),x=(142,262),y=(178,300)); s.scatter(90,lambda a_,b_:(pine(s,a_,b_,2.+r.random()*1.6,0,'#35735a',.65),s.occ.pop()),r=2.4,ks=(6,),x=(-20,262),y=(120,345)); s.scatter(26,lambda a_,b_:(birch(s,a_,b_,2.8),s.occ.pop()),r=1.4,ks=(6,3),x=(-10,250),y=(90,300)); s.scatter(34,lambda a_,b_:man(s,a_,b_,None,['stand','wave'][r.integers(2)],r.random()*6),r=.8,ks=(3,4),x=(40,220),y=(0,75))
    for x,y,f,l in((64,172,1.1,.5),(140,206,1.,-.6),(60,140,.9,.8),(150,125,.8,1)): s.k_at(x,y) in(3,6) and snowman(s,x,y,f,lean=l)
    for x,y in((83,43.5),(120,45.5),(145,41),(163,28),(180,43)): s.clear(x,y,-.3) and lampp(s,x,y)
    return s
# view: camera target, distance, where on the lap the car is, which way it slides
VIEW=dict(snowman=((97,181),104,35.45,.5,(0,0)),puddle=((155,239),108,26.1,-.6,(0,0)),cows=((196,151),96,10.2,.5,(0,0)),lake=((34,197),112,32.1,.5,(0,0)),train=((58,92),108,42.35,.5,(0,0)),station=((112,276),104,23.3,.6,(0,0)),sawmill=((178,94),108,8.9,-.5,(0,0)),square=((108,50),96,.75,.35,(0,0)))
if __name__=='__main__':
    t=time.time(); s=build(); T0,A0,g0,sm0,oc=len(s.T),len(s.A),s.gm.copy(),list(s.smoke),s.oid; d=np.hypot(*np.diff(s.p,axis=0).T).sum(); print('lap m',round(d),'tris',T0,'built',round(time.time()-t,1),flush=True)
    for v in sys.argv[1:]:
        del s.T[T0:]; del s.A[A0:]; s.gm=g0.copy(); s.smoke=list(sm0); s.rng=np.random.default_rng(5)
        if v=='above': k=dict(cam=(120,156),D=1330,pitch=64,fov=14); s.shw=430.
        else:
            c,D,u,ang,_=VIEW[v]; s.shw=210.; i=s.at(u); s.car(s.p,i/len(s.p),ang=ang,off=.5 if ang>0 else -.5,scale=1.3,tr=60); k=dict(cam=c,D=D,pitch=46)
        B=s.render(sun=(-.62,-.42,.6),**k)
        for q in B:
            if B[q].dtype==np.float32 and q!='pos': B[q]=B[q].astype(np.float16)
        np.savez(f'{SP}/b_{v}.npz',**B); E,Rr,Up,F,f=s.cam; json.dump(dict(E=list(E),R=list(Rr),U=list(Up),F=list(F),f=f,W=W,H=H,p=s.p.tolist(),kind=s.kindof,key=[s.at(i) for i in range(len(LAP))]),open(f'{SP}/cam_{v}.json','w')); print(v,round(time.time()-t,1),flush=True)
