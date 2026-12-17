import numpy as np, cv2, json, os, math
from numba import njit, prange
SP=os.environ['SP']; W,H=int(os.environ.get('RW',2160)),int(os.environ.get('RH',2880))
PLAIN,WIN,CORR,TILE,PLANK,BRICK,AWN,GLOW,LEAF,GROUND,CAR,STONE=range(12)
@njit(cache=True)
def raster(P,zb,tb,persp):
    h,w=zb.shape
    for t in range(P.shape[0]):
        x0,y0,z0=P[t,0];x1,y1,z1=P[t,1];x2,y2,z2=P[t,2]
        if persp and (z0<1 or z1<1 or z2<1): continue
        a=(x1-x0)*(y2-y0)-(x2-x0)*(y1-y0)
        if abs(a)<1e-9: continue
        xa=max(0,int(min(x0,x1,x2)));xb=min(w-1,int(max(x0,x1,x2))+1);ya=max(0,int(min(y0,y1,y2)));yb=min(h-1,int(max(y0,y1,y2))+1)
        if persp: i0,i1,i2=1/z0,1/z1,1/z2
        else: i0,i1,i2=-z0,-z1,-z2
        for y in range(ya,yb+1):
            for x in range(xa,xb+1):
                px=x+.5;py=y+.5
                b1=((px-x0)*(y2-y0)-(x2-x0)*(py-y0))/a; b2=((x1-x0)*(py-y0)-(px-x0)*(y1-y0))/a; b0=1-b1-b2
                if b0<-1e-6 or b1<-1e-6 or b2<-1e-6: continue
                i=b0*i0+b1*i1+b2*i2
                if i>zb[y,x]: zb[y,x]=i; tb[y,x]=t
def hexc(c):
    if isinstance(c,str): c=c.lstrip('#'); c=''.join(k*2 for k in c) if len(c)==3 else c; return np.array([int(c[i:i+2],16)/255 for i in (0,2,4)],np.float32)
    return np.array(c,np.float32)
def nz(scale,seed,h=H,w=W,oct=3):
    r=np.random.default_rng(seed); out=np.zeros((h,w),np.float32); a=1;t=0
    for o in range(oct):
        s=max(1.0,scale/2**o); g=r.random((int(h/s)+3,int(w/s)+3)).astype(np.float32)
        big=cv2.resize(g,(int(g.shape[1]*s),int(g.shape[0]*s)),interpolation=cv2.INTER_CUBIC if s>1 else cv2.INTER_NEAREST); out+=a*big[:h,:w]; t+=a;a*=.5
    out/=t; m,sd=out.mean(),out.std(); return np.clip(.5+(out-m)/(sd*4.5),0,1)
def ss(a,b,x): t=np.clip((x-a)/(b-a+1e-12),0,1); return t*t*(3-2*t)
def spline(pts,step=.4):
    p=np.array(pts,float); p=np.vstack([2*p[0]-p[1],p,2*p[-1]-p[-2]]); o=[]
    for i in range(1,len(p)-2):
        for t in np.linspace(0,1,40,endpoint=False):
            o.append(.5*((2*p[i])+(-p[i-1]+p[i+1])*t+(2*p[i-1]-5*p[i]+4*p[i+1]-p[i+2])*t*t+(-p[i-1]+3*p[i]-3*p[i+1]+p[i+2])*t**3))
    o=np.array(o); s=np.r_[0,np.cumsum(np.hypot(*np.diff(o,axis=0).T))]; q=np.arange(0,s[-1],step)
    return np.c_[np.interp(q,s,o[:,0]),np.interp(q,s,o[:,1])]
def rounder(p,least=10.5,step=.4):
    """a closed line with no bend of it tighter than `least` metres"""
    n=8; k=np.array([.25,.5,.25])
    for _ in range(4000):
        a,b=p-np.roll(p,n,0),np.roll(p,-n,0)-p; t=np.abs(np.arctan2(a[:,0]*b[:,1]-a[:,1]*b[:,0],(a*b).sum(1))); bad=n*step/np.maximum(t,1e-6)<least
        if not bad.any(): break
        m=np.convolve(np.r_[bad[-20:],bad,bad[:20]].astype(float),np.ones(21)/21,'same')[20:-20][:,None]; p=p+.5*np.minimum(1,m*2)*((np.roll(p,4,0)+np.roll(p,-4,0))/2-p)
    s=np.r_[0,np.cumsum(np.hypot(*np.diff(np.vstack([p,p[:1]]),axis=0).T))]; q=np.arange(0,s[-1],step); p=np.vstack([p,p[:1]]); return np.c_[np.interp(q,s,p[:,0]),np.interp(q,s,p[:,1])]
class Scene:
    X0,X1,Y0,Y1,R=-80,80,-30,170,20
    def __init__(s,ground,gk=0,height=None,seed=1):
        s.T=[];s.A=[];s.oid=1;s.rng=np.random.default_rng(seed);s.h=height or (lambda x,y:np.zeros_like(np.asarray(x,float)))
        gh,gw=(s.Y1-s.Y0)*s.R,(s.X1-s.X0)*s.R
        s.g=np.ones((gh,gw,3),np.float32)*hexc(ground); s.gk=np.full((gh,gw),gk,np.uint8); s.gl=np.zeros((gh,gw),np.float32); s.gm=np.zeros((gh,gw),np.float32); s.gp=np.zeros((gh,gw),np.float32)
        s.roads=[];s.occ=[];s.lamps=[];s.smoke=[]
    def px(s,p): p=np.asarray(p,float).reshape(-1,2); return np.round(np.c_[(p[:,0]-s.X0)*s.R,(p[:,1]-s.Y0)*s.R]*16).astype(np.int32).reshape(-1,1,2)
    def new(s): s.oid+=1; return s.oid
    def z(s,x,y): return float(s.h(x,y))
    # ground drawing
    def area(s,pts,col,k,smooth=True,line=True):
        p=spline(list(pts)+[pts[0]],.5) if smooth else np.array(pts,float); q=s.px(p)
        m=np.zeros(s.gk.shape,np.uint8); cv2.fillPoly(m,[q],1,cv2.LINE_8,4); s.g[m>0]=hexc(col); s.gk[m>0]=k; s.gl[m>0]=0; s.gp[m>0]=0
        if line: cv2.polylines(s.gl,[q],True,1.0,4,cv2.LINE_AA,4)
        return m>0
    def stroke(s,layer,p,w,v): cv2.polylines(layer,[s.px(p)],False,v,max(1,int(round(w*s.R))),cv2.LINE_AA,4)
    def road(s,pts,w=11,col='#7d828c',kerb='#d9d6cf',dash='#ffffff',edge=True,close=False,kw=1.6):
        p=spline(pts); s.roads.append((p,w)); q=s.px(p); z=np.zeros(s.gk.shape,np.uint8)
        def band(width): m=np.zeros(s.gk.shape,np.uint8); cv2.polylines(m,[q],False,1,int(width*s.R),cv2.LINE_8,4); return m>0
        if kerb: 
            m=band(w+kw*2); a=band(w+kw*2+.22)&~m; keep=s.gk!=1; s.g[m&keep]=hexc(kerb); s.gk[m&keep]=4; s.gl[m&keep]=0; s.gl[a&keep]=1
        m=band(w); a=band(w+.24)&~m&(s.gk!=1); s.gl[a]=1; s.g[m]=hexc(col); s.gk[m]=1; s.gl[m]=0; s.gp[m]=0
        n=s.normals(p)
        if edge:
            for e in(-1,1): s.stroke(s.gp,p+n*e*(w/2-.7),.16,1.0)
        if dash:
            for i in range(0,len(p)-8,18): s.stroke(s.gp,p[i:i+8],.24,1.0)
        return p
    def normals(s,p): d=np.gradient(p,axis=0); d/=np.hypot(*d.T)[:,None]; return np.c_[-d[:,1],d[:,0]]
    def old_marks(s,p,n=10):
        N=s.normals(p)
        for k in range(n):
            a=s.rng.integers(0,max(1,len(p)-60)); L=s.rng.integers(30,90); q=p[a:a+L]; nn=N[a:a+L]; t=np.linspace(0,1,len(q)); o=s.rng.uniform(-3,3)+s.rng.uniform(-2.5,2.5)*np.sin(t*3.1)
            for e in(-.75,.75): s.stroke(s.gm,q+nn*(o+e)[:,None],.22,.35)
    def clear(s,x,y,r):
        for p,w in s.roads:
            if np.min(np.hypot(p[:,0]-x,p[:,1]-y))<w/2+1.2+r: return False
        return all(math.hypot(x-a,y-b)>r+c for a,b,c in s.occ)
    def k_at(s,x,y):
        i,j=int((y-s.Y0)*s.R),int((x-s.X0)*s.R); return s.gk[i,j] if 0<=i<s.gk.shape[0] and 0<=j<s.gk.shape[1] else 255
    # geometry
    def face(s,O,U,V,w,h,col,kind=0,par=(0,0),col2=None,oid=None,emi=0):
        O,U,V=(np.array(a,float) for a in(O,U,V)); a,b,c,d=O,O+U*w,O+U*w+V*h,O+V*h; n=np.cross(U,V); n/=np.linalg.norm(n)+1e-9
        s.tri([[a,b,c],[a,c,d]],[n,n],col,kind,par,col2,oid,emi,(O,U,V,w,h))
    def tri(s,tr,ns,col,kind=0,par=(0,0),col2=None,oid=None,emi=0,fr=None):
        c=hexc(col); c2=hexc(col2) if col2 is not None else c; O,U,V,w,h=fr or (np.zeros(3),np.array([1,0,0.]),np.array([0,0,1.]),1,1); oid=oid or s.oid
        for t,n in zip(tr,ns): s.T.append(np.array(t,float)); s.A.append(np.r_[n,c,c2,kind,par,oid,emi,O,U,V,w,h])
    def box(s,x,y,z,w,d,h,yaw=0,col='#cccccc',top=None,kind=0,par=(0,0),col2=None,oid=None,emi=0,topk=0):
        oid=oid or s.new(); c,sn=math.cos(yaw),math.sin(yaw); X=np.array([c,sn,0]);Y=np.array([-sn,c,0]);Z=np.array([0,0,1.]); C=np.array([x,y,z],float)
        for U,V,w1,O in((X,Y,w,C-X*w/2-Y*d/2),(Y,-X,d,C+X*w/2-Y*d/2),(-X,-Y,w,C+X*w/2+Y*d/2),(-Y,X,d,C-X*w/2+Y*d/2)): s.face(O,U,Z,w1,h,col,kind,par,col2,oid,emi)
        s.face(C-X*w/2-Y*d/2+Z*h,X,Y,w,d,top if top is not None else col,topk,par,None,oid,emi); return oid
    def gable(s,x,y,z,w,d,h,yaw,col,wall,over=.5,oid=None,kind=TILE,hip=0,wk=PLAIN):
        oid=oid or s.new(); c,sn=math.cos(yaw),math.sin(yaw); X=np.array([c,sn,0]);Y=np.array([-sn,c,0]);Z=np.array([0,0,1.]); C=np.array([x,y,z],float)
        w2,d2=w/2+over,d/2+over; e=-over*h/(d/2); ri=w2-hip
        for q in(1,-1):
            a=C-X*w2*q-Y*d2*q+Z*e; b=C+X*w2*q-Y*d2*q+Z*e; r1=C+X*ri*q+Z*h; r0=C-X*ri*q+Z*h; V=(Y*d2*q+Z*(h-e)); L=np.linalg.norm(V); V/=L; n=np.cross(X*q,V)
            s.tri([[a,b,r1],[a,r1,r0]],[n,n],col,kind,(0,0),None,oid,0,(a,X*q,V,2*w2,L))
            if hip:
                b2=C+X*w2*q+Y*d2*q+Z*e; n=np.cross(b2-b,r1-b); n/=np.linalg.norm(n); V2=(r1-(b+b2)/2); V2/=np.linalg.norm(V2); s.tri([[b,b2,r1]],[n],col,kind,(0,0),None,oid,0,(b,Y*q,V2,2*d2,L))
            else:
                g=C+X*w/2*q; s.tri([[g-Y*d/2*q,g+Y*d/2*q,g+Z*h]],[X*q],wall,wk,(0,0),None,oid,0,(g-Y*d/2*q,Y*q,Z,d,h))
        return oid
    def cyl(s,x,y,z,r,h,col,r2=None,n=20,kind=0,par=(0,0),col2=None,oid=None,top=None,emi=0):
        oid=oid or s.new(); r2=r if r2 is None else r2; a=np.linspace(0,2*np.pi,n+1); C=np.array([x,y,z],float); Z=np.array([0,0,1.]); per=2*np.pi*r/n
        for i in range(n):
            d0=np.array([math.cos(a[i]),math.sin(a[i]),0]);d1=np.array([math.cos(a[i+1]),math.sin(a[i+1]),0]); p0,p1,q0,q1=C+d0*r,C+d1*r,C+d0*r2+Z*h,C+d1*r2+Z*h; nn=(d0+d1)/2; nn=nn*h+Z*(r-r2); nn/=np.linalg.norm(nn)+1e-9; U=(d1-d0)/(np.linalg.norm(d1-d0)+1e-9)
            s.tri([[p0,p1,q1],[p0,q1,q0]],[nn,nn],col,kind,par,col2,oid,emi,(p0-U*i*per,U,Z,per*n,h))
            if r2>.05: s.tri([[C+Z*h,q0,q1]],[Z],top or col,0,(0,0),None,oid,emi)
        return oid
    def ball(s,x,y,z,r,col,sq=1,n=12,kind=LEAF,oid=None,emi=0):
        oid=oid or s.new(); th=np.linspace(0,2*np.pi,n+1); ph=np.linspace(-np.pi/2,np.pi/2,n//2+2); C=np.array([x,y,z])
        f=lambda t,p:np.array([math.cos(t)*math.cos(p),math.sin(t)*math.cos(p),math.sin(p)*sq])
        for i in range(n):
            for j in range(len(ph)-1):
                a,b,c,d=f(th[i],ph[j]),f(th[i+1],ph[j]),f(th[i+1],ph[j+1]),f(th[i],ph[j+1]); nn=a+b+c+d; nn/=np.linalg.norm(nn); s.tri([[C+a*r,C+b*r,C+c*r],[C+a*r,C+c*r,C+d*r]],[nn,nn],col,kind,(0,0),None,oid,emi,(C,np.array([1,0,0.]),np.array([0,0,1.]),-1,sq))
        return oid
    def beam(s,a,b,t,col,oid=None,emi=0,kind=0):
        oid=oid or s.new(); a,b=np.array(a,float),np.array(b,float); D=b-a; L=np.linalg.norm(D); D/=L; S=np.cross(D,[0,0,1.] if abs(D[2])<.95 else [1.,0,0]); S/=np.linalg.norm(S); N=np.cross(S,D)
        for A,B in((S,N),(N,-S),(-S,-N),(-N,S)): s.face(a-A*t/2+B*t/2-0*D,D,A,L,t,col,kind,(0,0),None,oid,emi) if False else s.tri([[a-A*t/2+B*t/2,b-A*t/2+B*t/2,b+A*t/2+B*t/2],[a-A*t/2+B*t/2,b+A*t/2+B*t/2,a+A*t/2+B*t/2]],[B,B],col,kind,(0,0),None,oid,emi,(a-A*t/2+B*t/2,D,A,L,t))
        return oid
    # things
    def house(s,x,y,w,d,h,yaw=0,wall='#e8e0d0',roof='#b5533c',rh=2.4,win=(2.2,3),kind=WIN,hip=0,flat=False,chim=True,col2='#5d6b7a',over=.5,rk=TILE,door='#6b4a35'):
        z=s.z(x,y)-.0; o=s.box(x,y,z-3,w,d,h+3,yaw,wall,wall if not flat else roof,kind,win,col2); s.occ.append((x,y,max(w,d)*.55))
        c,sn=math.cos(yaw),math.sin(yaw)
        if flat:
            for q in((0,-d/2+.15,w,.3),(0,d/2-.15,w,.3),(-w/2+.15,0,.3,d),(w/2-.15,0,.3,d)): s.box(x+q[0]*c-q[1]*sn,y+q[0]*sn+q[1]*c,z+h,q[2],q[3],.5,yaw,wall)
        else:
            s.gable(x,y,z+h,w,d,rh,yaw,roof,wall,over,hip=hip,kind=rk)
            if chim: cx=w*.28; s.box(x+cx*c-d*.2*sn,y+cx*sn+d*.2*c,z+h+rh*.3,.9,.9,rh*.95,yaw,wall if chim is True else chim)
        if door: s.box(x+(d/2)*sn,y-(d/2)*c,z,1.3,.16,2.2,yaw,door)
        return o
    def tree(s,x,y,r=2,col='#5f8f4e',kind='round',trunk='#7a5a40'):
        z=s.z(x,y); s.occ.append((x,y,r*.7)); g=s.rng
        if kind=='round':
            s.cyl(x,y,z,.22*r*.6+.08,r*1.2,trunk,n=8); o=s.new()
            for k in range(5): a=k*1.26+g.random(); s.ball(x+math.cos(a)*r*.45*(k>0),y+math.sin(a)*r*.45*(k>0),z+r*(1.5 if k else 1.95),r*(.62 if k else .8),col,.9,10,oid=o)
        elif kind=='pine':
            s.cyl(x,y,z,.2,r,trunk,n=6); o=s.new()
            for k in range(4): s.cyl(x,y,z+r*(.5+k*.75),r*(1-.2*k),r*1.25,col,.02,10,LEAF,oid=o if k%2 else s.new())
        elif kind=='cypress': s.ball(x,y,z+r*2,r*.62,col,3.1,10)
        elif kind=='palm':
            s.cyl(x,y,z,.22,r*2.4,trunk,.14,7)
            o=s.new()
            for k in range(9):
                a=k*.7; p=None
                for t in(0,.5,1): q=np.array([x+math.cos(a)*r*1.15*t,y+math.sin(a)*r*1.15*t,z+r*2.4+.5*t-1.6*t*t]); p is not None and s.beam(p,q,.95*(1.15-t),col,o,kind=LEAF); p=q
    def person(s,x,y,col=None):
        z=s.z(x,y); col=col or ['#c8503c','#3f6ea5','#e0a83a','#5c8a58','#8a5c8f'][s.rng.integers(5)]; o=s.new(); s.cyl(x,y,z,.2,.8,'#3b4252',n=8,oid=o); s.cyl(x,y,z+.8,.3,.7,col,.22,8,oid=o); s.ball(x,y,z+1.72,.24,'#d9a583',1,8,PLAIN,o)
    def van(s,x,y,yaw,col='#e8e4da',L=5,wd=2.1,h=2.1,cab=None):
        z=s.z(x,y); s.occ.append((x,y,L*.5)); c,sn=math.cos(yaw),math.sin(yaw); o=s.new()
        for a in(-.3,.3):
            for b in(-.5,.5): s.box(x+L*a*c-wd*b*sn,y+L*a*sn+wd*b*c,z,.8,.3,.75,yaw,'#2c2c33')
        if cab: s.box(x-L*.14*c,y-L*.14*sn,z+.7,L*.72,wd,h,yaw,col,kind=CORR); s.box(x+L*.38*c,y+L*.38*sn,z+.45,L*.22,wd*.95,h*.85,yaw,cab); s.box(x+L*.47*c,y+L*.47*sn,z+1.25,L*.06,wd*.85,.8,yaw,'#35495e')
        else: s.box(x,y,z+.4,L,wd,h*.42,yaw,col,oid=o); s.box(x-L*.05*c,y-L*.05*sn,z+.4+h*.42,L*.55,wd*.86,h*.36,yaw,'#35495e',col)
    def lamp(s,x,y,h=5,col='#ffd98a',r=7,post='#4a4f5a',arm=None):
        z=s.z(x,y); s.cyl(x,y,z,.11,h,post,n=6); ax,ay=(arm if arm else (0,0)); 
        if arm: s.beam((x,y,z+h),(x+ax,y+ay,z+h),.14,post)
        s.ball(x+ax,y+ay,z+h,.32,col,1,8,GLOW,emi=1); s.lamps.append((x+ax,y+ay,z+h-.5,hexc(col),r))
    def cont(s,x,y,n,yaw,cols,L=7,w=2.9):
        z=s.z(x,y); s.occ.append((x,y,L*.5))
        for k in range(n): s.box(x,y,z+k*2.8,L,w,2.7,yaw,cols[s.rng.integers(len(cols))],kind=CORR)
    def rail(s,p,z0=.5,col='#c9ccd2',post='#8a8f99',step=8,t=.28):
        o=s.new()
        for i in range(0,len(p)-step,step): a,b=p[i],p[min(i+step,len(p)-1)]; s.beam((*a,s.z(*a)+z0+.2),(*b,s.z(*b)+z0+.2),t,col,o); s.box(a[0],a[1],s.z(*a),.16,.16,z0+.2,0,post,oid=o)
    def car(s,p,at,ang=.55,off=0,scale=1.5,leaves=True,tr=85):
        i=int(len(p)*at); N=s.normals(p); d=p[min(i+3,len(p)-1)]-p[i-3]; hd=math.atan2(d[1],d[0]); c0=p[i]+N[i]*off; yaw=hd+ang; s.carpos=(c0[0],c0[1],yaw)
        parts=json.load(open(SP+'/car.json'))[0]; v=np.array(parts['v']).reshape(-1,3); vc=np.array(parts['vc']).reshape(-1,3); X=v[:,0];Y=-v[:,2];Z=v[:,1]
        e=1e-2; cs,sn=math.cos(yaw),math.sin(yaw); gz=s.z(*c0); gx=(s.z(c0[0]+.5,c0[1])-gz)*2; gy=(s.z(c0[0],c0[1]+.5)-gz)*2
        wx=c0[0]+(X*cs-Y*sn)*scale; wy=c0[1]+(X*sn+Y*cs)*scale; wz=gz+gx*(wx-c0[0])+gy*(wy-c0[1])+Z*scale+.03
        w3=np.c_[wx,wy,wz].reshape(-1,3,3); o=s.new(); n=np.cross(w3[:,1]-w3[:,0],w3[:,2]-w3[:,0]); n/=np.linalg.norm(n,axis=1)[:,None]+1e-9
        lo=np.c_[X,Y,Z].reshape(-1,3,3).mean(1); cc=vc.reshape(-1,3,3).mean(1); ctr=np.array([c0[0],c0[1],gz+.7])
        n[((w3.mean(1)-ctr)*n).sum(1)<0]*=-1
        for k in range(len(w3)):
            pid=0 if cc[k][0]>.6 and cc[k][1]<.3 else (1 if abs(cc[k][2]-.33)<.02 else 2); s.T.append(w3[k]); s.A.append(np.r_[n[k],cc[k],cc[k],CAR,pid,0,o,1 if cc[k].min()>.75 and Z.reshape(-1,3)[k].mean()<.85 else 0,np.array([c0[0],c0[1],gz]),np.array([cs,sn,0]),np.array([-sn,cs,0]),scale,0])
        # trail from the rear wheels
        a=max(0,i-int(tr/.4)); seg=np.arange(a,i+1); t=(seg-a)/max(1,i-a); swing=ang*ss(0,.45,t); lat=off*ss(.1,.9,t)
        for e in(-.8,.8):
            for rear,wt in((-1.5,1.),(1.4,.45)):
                r=scale; dd=np.gradient(p,axis=0)[seg]; th=np.arctan2(dd[:,1],dd[:,0])+swing; q=p[seg]+N[seg]*lat[:,None]+np.c_[np.cos(th)*rear-np.sin(th)*e,np.sin(th)*rear+np.cos(th)*e]*r
                k0=int(len(q)*(.12 if rear<0 else .4)); s.stroke(s.gm,q[k0:],.36 if rear<0 else .2,float(wt))
        back=c0-np.array([cs,sn])*2.6*scale
        for k in range(9): j=max(0,i-6-k*5); s.smoke.append((p[j][0]+N[j][0]*(off+s.rng.uniform(-1,1)),p[j][1]+N[j][1]*(off+s.rng.uniform(-1,1)),.5+k*.12,.7+.17*k,1-k/10))
        if leaves:
            for k in range(46):
                j=max(0,i-8-int(s.rng.exponential(22))); r=s.rng.normal(0,1.5); q=p[j]+N[j]*(off+r); a=s.rng.random()*6.3; z=s.z(*q)+.1+s.rng.random()*.7; L=.42+s.rng.random()*.3; X=np.array([math.cos(a),math.sin(a),.25]);Y=np.array([-math.sin(a),math.cos(a),.1]); C=np.array([*q,z]); s.new(); s.tri([[C-X*L,C-Y*L*.55,C+X*L],[C-X*L,C+X*L,C+Y*L*.55]],[[0,0,1]]*2,['#c8402f','#e0822f','#d9a12f','#a8322a'][s.rng.integers(4)],PLAIN)
    def scatter(s,n,fn,x=(-60,60),y=(-12,110),r=1.5,ks=(0,3)):
        c=0
        for _ in range(n*30):
            if c>=n: break
            a,b=s.rng.uniform(*x),s.rng.uniform(*y)
            if s.k_at(a,b) in ks and s.clear(a,b,r): fn(a,b); s.occ.append((a,b,r)); c+=1
    # render
    def render(s,cam=(0,26),D=88,pitch=48,yaw=0,fov=40,sun=(-.55,-.45,.75),night=0,aff=None,bare=False):
        g=getattr(s,'step',1.6); xs=np.arange(s.X0,s.X1+.1,g); ys=np.arange(s.Y0,s.Y1+.1,g); XX,YY=np.meshgrid(xs,ys); ZZ=np.broadcast_to(s.h(XX,YY),XX.shape); P=np.dstack([XX,YY,ZZ]); a,b,c,d=P[:-1,:-1],P[:-1,1:],P[1:,1:],P[1:,:-1]
        gt=np.concatenate([np.stack([a,b,c],2).reshape(-1,3,3),np.stack([a,c,d],2).reshape(-1,3,3)]); n=np.cross(gt[:,1]-gt[:,0],gt[:,2]-gt[:,0]); n/=np.linalg.norm(n,axis=1)[:,None]
        ga=np.zeros((len(gt),25)); ga[:,:3]=n; ga[:,9]=GROUND; ga[:,12]=1
        A=np.array(s.A); A=A.reshape(len(A),-1); T=np.concatenate([gt,np.array(s.T)]); A=np.concatenate([ga,A]).astype(np.float32)
        ph,yw=math.radians(pitch),math.radians(yaw); F=np.array([math.sin(yw)*math.cos(ph),math.cos(yw)*math.cos(ph),-math.sin(ph)]); Rr=np.array([math.cos(yw),-math.sin(yw),0]); Up=np.cross(Rr,F); tz=s.z(*cam); E=np.array([cam[0],cam[1],tz])-F*D; f=H/2/math.tan(math.radians(fov)/2)
        s.cam=(E,Rr,Up,F,f)
        q=T-E; zc=q@F; pr=np.stack([W/2+f*(q@Rr)/np.maximum(zc,.01),H/2-f*(q@Up)/np.maximum(zc,.01),zc],-1)
        if aff:  # seen at a slant with no vanishing point (the game's map): (x at the left, y at the top, px to the metre, how far up a height shows)
            x0_,y1_,S_,K_=aff; m_=math.sqrt(K_*K_+1); zc=-(T[...,2]-K_*T[...,1])/m_; pr=np.stack([(T[...,0]-x0_)*S_,(y1_-T[...,1]-K_*T[...,2])*S_,zc],-1); nv=len(gt) if bare else len(T)
            zb=np.full((H,W),-1e9); tb=np.full((H,W),-1,np.int32); raster(pr[:nv],zb,tb,False); tb[tb<0]=0; dep=-zb
        else: zb=np.zeros((H,W)); tb=np.full((H,W),-1,np.int32); raster(pr,zb,tb,True); tb[tb<0]=0; dep=1/np.maximum(zb,1e-4)
        yy,xx=np.mgrid[0:H,0:W].astype(np.float32); ray=F+((xx+.5-W/2)/f)[...,None]*Rr-((yy+.5-H/2)/f)[...,None]*Up; pos=(E+ray*dep[...,None]).astype(np.float32)
        if aff: v_=y1_-(yy+.5)/S_; t_=(K_*v_-dep*m_)/(m_*m_); pos=np.dstack([x0_+(xx+.5)/S_,v_-K_*t_,t_]).astype(np.float32)
        L=np.array(sun,float); L/=np.linalg.norm(L); S1=np.cross(L,[0,0,1.]); S1/=np.linalg.norm(S1); S2=np.cross(S1,L); M=4096; sc=M/getattr(s,'shw',210.); cen=np.array([cam[0],cam[1]+(0 if aff else 15),0.])
        st=np.stack([(T-cen)@S1*sc+M/2,(T-cen)@S2*sc+M/2,-(T@L)],-1); sz=np.full((M,M),-1e9); raster(st,sz,np.zeros((M,M),np.int32),False)
        nn=A[tb,:3].copy(); bl=A[tb,23]==-1; q=(pos-A[tb,14:17])[bl]; q[:,2]/=A[tb,24][bl]**2; nn[bl]=q/(np.linalg.norm(q,axis=1)[:,None]+1e-6); kind=A[tb,9].astype(np.int32)
        if hasattr(s,'hm'):
            hb=cv2.GaussianBlur(s.hm,(0,0),1.1); gy_,gx_=np.gradient(hb); uu_=((pos[...,0]-s.X0)*s.hr).astype(np.float32); vv_=((pos[...,1]-s.Y0)*s.hr).astype(np.float32); a_=cv2.remap(gx_*s.hr,uu_,vv_,cv2.INTER_LINEAR); b_=cv2.remap(gy_*s.hr,uu_,vv_,cv2.INTER_LINEAR); m_=np.dstack([-a_,-b_,np.ones_like(a_)]); m_/=np.linalg.norm(m_,axis=-1,keepdims=True); nn=np.where((kind==GROUND)[...,None],m_,nn)
        pp=pos+nn*.12
        u=((pp-cen)@S1*sc+M/2); v=((pp-cen)@S2*sc+M/2); zz=(pp@L); sh=cv2.remap(sz.astype(np.float32),u.astype(np.float32),v.astype(np.float32),cv2.INTER_NEAREST); lit=(zz>sh-.22).astype(np.float32); lit=cv2.GaussianBlur(lit,(0,0),1.5)
        lam=np.clip(nn@L.astype(np.float32),0,1); shade=lam*lit
        # material detail
        col=A[tb,3:6].copy(); c2=A[tb,6:9]; par=A[tb,10:12]; oid=A[tb,12].astype(np.int32); emi=A[tb,13].copy(); O=A[tb,14:17];U=A[tb,17:20];V=A[tb,20:23];ww=A[tb,23];hh=A[tb,24]
        q=pos-O; uu=(q*U).sum(-1); vv=(q*V).sum(-1); det=np.zeros((H,W),np.float32); win=np.zeros((H,W),np.float32); lw=np.full((H,W),2.2/aff[2]) if aff else dep/f*2.2
        def ln(d,w=1.): return 1-ss(lw*w*.5,lw*w*1.3,np.abs(d))
        m=kind==WIN; vw=vv-3
        if m.any():
            cw,ch=np.maximum(par[...,0],.1),np.maximum(par[...,1],.1); nx=np.maximum(1,np.floor(ww/cw)); cx=ww/nx; fx=np.mod(uu,cx)/cx; fy=np.mod(vw,ch)/ch; ok=m&(vw>0)&(vw<hh-3-.3)&(np.abs(nn[...,2])<.5)&(np.floor(vw/ch)*ch+ch<=hh-3+.2)
            inn=ok&(fx>.26)&(fx<.74)&(fy>.3)&(fy<.8); h1=np.mod(np.sin(np.floor(uu/cx)*12.9+np.floor(vw/ch)*78.2+oid*3.7+nn[...,0]*5)*43758.5,1); win=inn.astype(np.float32); col[inn]=c2[inn]; litw=inn&(h1>.45); emi=np.maximum(emi,litw*.8*night)
            bx=np.minimum(np.abs(fx-.26),np.abs(fx-.74))*cx; by=np.minimum(np.abs(fy-.3),np.abs(fy-.8))*ch; near=ok&(fx>.22)&(fx<.78)&(fy>.26)&(fy<.84)
            e=np.where((fy>.3)&(fy<.8),ln(bx),0)+np.where((fx>.26)&(fx<.74),ln(by),0)+np.where(inn,.7*ln((fx-.5)*cx,.7),0); det=np.maximum(det,np.where(near,np.clip(e,0,1),0))
            s.warm=litw
        for K,per,ax in((CORR,.55,uu),(PLANK,.42,vv),(TILE,.75,vv)):
            m=kind==K; r=np.abs(np.mod(ax,per)-per/2); far=np.clip(1.6-lw*9,0.25,1); det=np.where(m,np.maximum(det,ln(per/2-r,.8)*.6*far),det)
            if K==TILE: row=np.floor(vv/per); det=np.where(m,np.maximum(det,ln((np.mod(uu+row*.45,.9)-.45),.6)*.45*far),det)
        m=(kind==BRICK)|(kind==STONE); row=np.floor(vv/.6); hb=np.mod(np.sin(row*31.7+np.floor((uu+row*.7)/1.4)*17.3+oid)*9871.,1); brick=np.maximum(ln(np.mod(vv,.6)-.02,.8),ln(np.mod(uu+row*.7,1.4)-.02,.8)); det=np.where(m&(hb>.45),np.maximum(det,brick*.7),det)
        m=kind==AWN; st=np.mod(uu,1.4)>.7; col=np.where((m&st)[...,None],c2,col)
        m=kind==CAR; X=uu/np.maximum(ww,.1);Y=vv/np.maximum(ww,.1); Zc=pos[...,2]-O[...,2]
        bolt=np.zeros((H,W),bool)
        def poly(pts,a,b):
            r=np.zeros((H,W),bool); n=len(pts)
            for i in range(n):
                (x1,y1),(x2,y2)=pts[i],pts[(i+1)%n]; r^=((y1>b)!=(y2>b))&(a<(x2-x1)*(b-y1)/(y2-y1+1e-9)+x1)
            return r
        if m.any():
            bolt=m&(par[...,0]==0)&(nn[...,2]>.45)&poly([(2.1,.35),(.5,-.15),(.75,.2),(-1.9,-.45),(-.2,.45),(-.45,.05)],X,Y); col[bolt]=(.97,.95,.9)
        # ground look-up
        gmask=kind==GROUND; gu=((pos[...,0]-s.X0)*s.R).astype(np.float32); gv=((pos[...,1]-s.Y0)*s.R).astype(np.float32)
        gg=lambda a,i=cv2.INTER_LINEAR:cv2.remap(a,gu,gv,i,borderMode=cv2.BORDER_REPLICATE)
        col=np.where(gmask[...,None],gg(s.g),col); gk=np.where(gmask,gg(s.gk,cv2.INTER_NEAREST),255); gl=gg(s.gl)*gmask; mark=gg(s.gm)*gmask; paint=gg(s.gp)*gmask; det=np.maximum(det,gl)
        oid=np.where(gmask,-gk.astype(np.int32)-1,oid)
        gx=cv2.Sobel  # edges
        def dif(a,b): return a!=b
        eo=np.zeros((H,W),bool); ec=np.zeros((H,W),bool)
        for dy,dx in((0,1),(1,0)):
            a=slice(0,H-dy),slice(0,W-dx); b=slice(dy,H),slice(dx,W); bothg=gmask[a]&gmask[b]; jump=np.abs(dep[a]-dep[b])>(1.3 if aff else .9+dep[a]*.004)
            carb=(kind[a]==CAR)&(kind[b]==CAR); x=((oid[a]!=oid[b])&~bothg)|(jump&~bothg); eo[a]|=x|(bothg&(np.abs(dep[a]-dep[b])>.42)); cr=((nn[a]*nn[b]).sum(-1)<.8)&~bothg&~x&~carb; ec[a]|=cr
            cc=carb&((np.abs(col[a]-col[b]).sum(-1)>.35)); ec[a]|=cc
        pts=np.array([[x,y,z] for x,y,z,_,_ in s.smoke]+[[0,0,0]]); q=pts-E; zc=q@F; sx=W/2+f*(q@Rr)/zc; sy=H/2-f*(q@Up)/zc; smoke=np.zeros((H,W),np.float32)
        for i,(x,y,z,r,a) in enumerate(s.smoke): 
            if zc[i]<5 or not(-400<sx[i]<W+400 and -400<sy[i]<H+400): continue
            t=np.zeros((H,W),np.float32); cv2.circle(t,(int(sx[i]),int(sy[i])),int(f*r*1.3/zc[i]),float(a),-1,cv2.LINE_AA); smoke=np.maximum(smoke,t)
        smoke*=(kind!=CAR); light=np.zeros((H,W,3),np.float32)
        for x,y,z,c,r in s.lamps:
            v_=np.array([x,y,z],np.float32)-pos; d2=(v_*v_).sum(-1); nl=np.clip((v_*nn).sum(-1)/np.sqrt(d2+.01)*.8+.25,0,1); light+=(nl/(1+d2/(r*r*.25))**1.5)[...,None]*c
        lsd=lambda m:cv2.distanceTransform((~m).astype(np.uint8),cv2.DIST_L2,5)
        near=cv2.GaussianBlur(dep.astype(np.float32),(0,0),28); ao=np.clip((dep-near)/8,0,1).astype(np.float32)
        return dict(col=np.clip(col,0,1).astype(np.float32),shade=shade.astype(np.float32),lam=lam.astype(np.float32),lit=lit,eo=lsd(eo),ec=lsd(ec),det=det.astype(np.float32),emi=emi.astype(np.float32),kind=kind,oid=oid,pos=pos,n=nn,dep=dep.astype(np.float32),gk=gk,g=gmask,mark=mark,paint=paint,win=win,smoke=smoke,light=light,ao=ao,car=kind==CAR,leaf=kind==LEAF,bolt=bolt)
def route(at,step=.4,ease=2.2):
    """a closed line from corner to corner, (x, y, its radius) each, easing in and out of every turn; it begins at the first"""
    C=np.array([a[:2] for a in at],float); n=len(C); o=[]
    for k in range(n):
        c=C[k]; u=C[k-1]-c; v=C[(k+1)%n]-c; lu,lv=np.hypot(*u),np.hypot(*v); u/=lu; v/=lv; a=math.acos(np.clip(u@v,-1,1)); r=at[k][2] if len(at[k])>2 else 12.
        if math.pi-a<.02: o.append(c); continue
        t=min(r/math.tan(a/2),lu*.5,lv*.5); r=t*math.tan(a/2); m=c+(u+v)/np.hypot(*(u+v))*r/math.sin(a/2); p0,p1=c+u*t-m,c+v*t-m; w0=math.atan2(p0[1],p0[0]); d=(math.atan2(p1[1],p1[0])-w0+math.pi)%(2*math.pi)-math.pi
        o+=[m+r*np.array([math.cos(w0+d*q),math.sin(w0+d*q)]) for q in np.linspace(0,1,max(3,int(abs(d)*r/.4)))]
    o=np.array(o); o=np.vstack([o,o[:1]]); s=np.r_[0,np.cumsum(np.hypot(*np.diff(o,axis=0).T))]; q=np.arange(0,s[-1],step); p=np.c_[np.interp(q,s,o[:,0]),np.interp(q,s,o[:,1])]
    g=np.exp(-.5*(np.arange(-30,31)*step/ease)**2); g/=g.sum(); p=np.stack([np.convolve(np.r_[p[-30:,j],p[:,j],p[:30,j]],g,'valid') for j in(0,1)],1); i=int(np.argmin(np.hypot(*(p-C[0]).T))); return np.roll(p,-i,0)
