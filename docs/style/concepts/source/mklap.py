"""Writes lap_scene.py: the winter lap as the game has it, put together from the places drawn in winter.py and extra.py, each moved
to where it stands on the bigger lap. (Run it again after changing a place there.)"""
W=open('winter.py').read().split('\n'); X=open('extra.py').read().split('\n')
def sec(a,b,src=W): i=next(k for k,l in enumerate(src) if a in l); j=next(k for k,l in enumerate(src) if b in l and k>i); return src[i:j]
def sub(ls,*rs):
    t='\n'.join(ls)
    for a,b in rs: assert t.count(a)>=1,a; t=t.replace(a,b)
    return t.split('\n')
def block(ox,oy,ls): return [f'    with s.at({ox},{oy}):']+['    '+l for l in ls if l.strip()]
HEAD='''"""Written by mklap.py: don't edit. The whole winter lap, 15.79 page px to the metre."""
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
'''
out=HEAD.split('\n')
# the puddle jump: its skiers are live, its pool and slope stay
t=sub(sec('7 the puddle jump','9 the giant snowman'),('/s.hr+s.X0;','/s.hr+s.X0-s.ox;'),('/s.hr+s.Y0;','/s.hr+s.Y0-s.oy;'),('int((v-s.Y0)*s.R)','int((v+s.oy-s.Y0)*s.R)'),('int((v-s.X0)*s.R)','int((v+s.ox-s.X0)*s.R)'),('for k in range(70)','for k in range(110)'))
t=[l for l in t if not l.strip().startswith(('def skier','for x,y,c,hh in((184','skier(157.5','man(s,150.5'))]
out+=['    k_=np.array([np.hypot(*(rv-q).T).min() for q in p]); CROSS=[float(np.interp(i,key,np.arange(len(key)))) for i in range(60,len(p)-60) if k_[i]<2 and k_[i]==k_[i-60:i+60].min()]']
out+=block(42,70,t)
t=sec('9 the giant snowman','the viaduct and its train'); out+=block(31,49,t)
# the viaduct: its train is live
t=sub(sec('the viaduct and its train','zt=Hh+.9'),('np.array([-34.,77.]),np.array([274.,120.])','np.array([-90.,93.6]),np.array([370.,158.])'),('near>W_/2+2.4','near>8.4')); out+=t+['    s.via=(a0,u,L_,ang,Hh)']
br=sub(sec('for u_ in(8,42.6)','x,y=170,97'),('for u_ in(8,42.6):','for u_ in(CROSS):'),('<7.2]','<7.6]')); out+=br
t=sub(sec('x,y=170,97','4 the cows come out')); t=[l for l in t if not l.strip().startswith(('for x,y,a in((150,80',"man(s,*R2(143"))]
t=sub(t,("    for e in(-.75,.75): pr=None;","    for e in()if s.live else(-.75,.75):"),("    for t in np.arange(0,6.2,.5236): q=wc","    for t in()if s.live else np.arange(0,6.2,.5236): q=wc"),("; logs(162,110,-.2,3)",""))
t=[l if 'man(s,x,y,None,do,a) for x,y,do,a in((174' not in l else "    [man(s,x,y,None,do,a) for x,y,do,a in((174,91.6,'wave',0),(163,96,'push',1.2),(176,102.5,'stand',2))]" for l in t]
out+=['    s.live=live']+block(50,26,t)
t=sub(sec('4 the cows come out','8 the lake breaks up'),('cow(s,*q,al,None,None,j)','s.cows.append((q[0]+s.ox,q[1]+s.oy,al))'),('s.k_at(*q)!=1 and man(s,*q,None,[\'wave\',\'cheer\',\'stand\'][k%3],3.14)',"s.k_at(*q)!=1 and man(s,*q,None,['wave','cheer','stand'][k%3],3.14)")); out+=['    s.cows=[]']+block(62,44,t)
# the harbour, with the angler on his own piece of ice
t=sec('for x,y,R_ in((-27,2,3)',"for x,y in((-20,20),(-21.5,21)",X); t=sub(t,('in((20,36,-.1,7,8.4','in((35,40,-.1,7,8.4'),('(28,35,-.12','(43,39,-.12'),('(12,52,-.15','(27,56,-.15'),('(20,51,-.12','(35,55,-.12'),('(28,50,-.1,','(43,54,-.1,'),(',(24,67,-.1,7,8,\'#8fb07a\',\'#a8492f\',None,None),(32,66,-.1,7,8.6,\'#e8c98a\',\'#7a4a3a\',None,None)',''),('(-22,70,3.4),(-38,40,3.4)','(-22,70,3.4),(-36,52,4.6),(-38,34,3.2)'))
out+=block(24,222,t+["    man(s,-36,52,'#e0762c','stand',0,z=.4); s.box(-34.4,52.5,.4,1,1,.9,0,'#8a6543'); s.beam((-35.6,51.3,1.6),(-32.2,48.8,2.5),.08,'#333333'); tcyl(s,(-37.4,53.3,.4),(-37.4,53.3,1.2),.45,'#d0432f')",
 "    q=[(2,-30),(1,-8),(4.6,10),(-1.4,27),(-11.2,42),(-10,56),(0,74)]; t=spline(q,1.4); o=s.new(); [s.box(*(u_+v_)/2,-.4,1.5,.5,.95,math.atan2(*(v_-u_)[::-1]),'#b5b0a8',kind=STONE,oid=o) for u_,v_ in zip(t[:-1],t[1:])]",
 "    for x,y in((4.2,15),(-5.5,34),(-9,48)): lampp(s,x,y)"]) 
# the ski station; cabins on the cable are live
t=sub(sec('6 the ski station shuts','# ---------- 1 the square'),("Q=[np.array(v,float) for v in((x-11,y+1,8),(83,296,15),(56,338,20))]","Q=[np.array(v,float) for v in((x-11,y+1,8),(67,315,15),(34,396,21))]; s.cable=[v+[35,82,0] for v in Q]"))
t=[l if 'for k,t in enumerate((.25,.62' not in l else '' for l in t]; out+=block(35,82,t)
# the railway station on top
t=sub(sec('# tracks and platforms','for x,y,a in((-24,66,.1)',X),('s.box(0,y,-.2,150,4','s.box(-90,y,-.2,480,4'),('np.arange(-60,60,1.5)','np.arange(-326,130,1.5)'),('s.box(0,y+e,.25,150','s.box(-90,y+e,.25,480'),('int((32-s.Y0)*s.R):int((55-s.Y0)*s.R)]=4','int((32+s.oy-s.Y0)*s.R):int((55+s.oy-s.Y0)*s.R),int((180-s.X0)*s.R):]=4'),("int((32-s.Y0)*s.R):int((55-s.Y0)*s.R)]=hexc('#cbbfa9')","int((32+s.oy-s.Y0)*s.R):int((55+s.oy-s.Y0)*s.R),int((180-s.X0)*s.R):]=hexc('#cbbfa9')"),('int((32-s.Y0)*s.R):int((55-s.Y0)*s.R)]=0','int((32+s.oy-s.Y0)*s.R):int((55+s.oy-s.Y0)*s.R),int((180-s.X0)*s.R):]=0'),('s.hm[int((31-s.Y0)*s.hr):int((56-s.Y0)*s.hr)]=0','pass'),('-19+.6*k,.03','-45+.6*k,.03'),("(-22,-10.5,'stand'),(-12,-11.4,'wave'),(1,-9.6,'stand')","(-22,-36.5,'stand'),(-12,-36.6,'wave'),(1,-35.6,'stand')"),('(-8,-9)','(-8,-35)'),('for x,y,d in((-29,35.4','s.occ+=[(q_,27,5) for q_ in range(-60,45,9)]\n    for x,y,d in((-29,35.4'))
out+=block(236,392,t)
# the square and the start
t=sec('# ---------- 1 the square','d_=p[2]-p[0]'); out+=block(30,9,t); out+=sec('d_=p[2]-p[0]','# houses: the village')
out+='''    # houses: the village in the south, a few on their own further up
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
    return s'''.split('\n')
open('lap_scene.py','w').write('\n'.join(out)+'\n')
