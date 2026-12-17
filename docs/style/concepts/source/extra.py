"""Five places that could become the extra part of the winter lap. python extra.py shops farms harbour cabins station"""
from winter import *
class Spot(Map): X0,X1,Y0,Y1,R=-75,75,-50,125,14; step=.8
DK='#2c2c33'; GL='#5d86a3'; CR='#f6efdf'; BR='#8a6543'
def base(seed,pts,kind='snow',snow=.5,pave=(),water=(),W_=11.4):
    """ground: grass and natural old snow, then paving, water and the road"""
    s=Spot(seed,'#9fc069'); h,w=s.gk.shape
    for q,c in pave: s.area(q,c,4)
    for q in water: s.area(q,'#4f95bd',2)
    p=s.road(pts,W_,GR[kind],'#c3ad88',None,False,kw=.9); s.p=p; N=s.normals(p); n0=nz(13*s.R,seed,h,w,4); sm=(n0>1-snow)&((s.gk==3)|(s.gk==6)|(s.gk==0)); gr=~sm&((s.gk==3)|(s.gk==6)|(s.gk==0))
    s.gk[gr]=3; s.g[gr]*=(.92+.15*nz(40,4,h,w,2)[gr])[:,None]; s.g[sm]=hexc('#f4f7fb'); s.gk[sm]=6; e=cv2.morphologyEx(sm.astype(np.uint8),cv2.MORPH_GRADIENT,np.ones((3,3),np.uint8))>0; s.gl[e&(s.gk!=1)]=.8; s.old_marks(p,16)
    s.pile(1.3,.5,.5); m=cv2.GaussianBlur((s.gk[::4,::4]==6).astype(np.float32),(0,0),2.2); s.hm=(s.hm*np.clip(m*1.5-.5,0,1)*.8).astype(np.float32); s.N=N; return s,p,N
def puddles(s,n=14):
    r=s.rng; p,N=s.p,s.N
    for _ in range(n): i=r.integers(20,len(p)-20); c=p[i]+N[i]*r.uniform(-4,4); d=p[i+1]-p[i-1]; a=math.atan2(d[1],d[0]); L_=r.uniform(.9,2.1); s.area([R2(*c,a,L_*math.cos(t)*r.uniform(.8,1.2),L_*.42*math.sin(t)*r.uniform(.8,1.2)) for t in np.arange(0,6.2,.9)],'#86b7d2',1)
def window(s,x,y,a,u,v,z,w=1.,h=1.4,shut=None,flower=None,frame=CR,pane=GL):
    X=lambda i,j:R2(x,y,a,i,j); s.box(*X(u,v-.05),z,w+.3,.14,h+.3,a,frame); s.box(*X(u,v-.1),z+.15,w,.14,h,a,pane); s.box(*X(u,v-.16),z+.15,.1,.1,h,a,frame); s.box(*X(u,v-.16),z+.1+h*.55,w,.1,.1,a,frame)
    if shut: [s.box(*X(u+e*(w/2+.42),v-.08),z+.05,.46,.12,h+.2,a,shut) for e in(-1,1)]
    if flower: s.box(*X(u,v-.35),z-.3,w+.3,.4,.3,a,BR); [s.ball(*X(u+e,v-.38),z+.1,.2,flower,1,6,PLAIN) for e in(-.4,0,.4)]
def awning(s,x,y,a,u,v,z,w,c,d=1.5):
    X=lambda i,j,k:np.array([*R2(x,y,a,i,j),k]); n=max(4,int(w/.6)); n+=1-n%2; o=s.new()
    for k in range(n): A,B=u-w/2+w*k/n,u-w/2+w*(k+1)/n; q=[X(A,v,z),X(B,v,z),X(B,v-d,z-.75),X(A,v-d,z-.75)]; m=np.array([0,-.5,.85]); cc=c if k%2==0 else '#fff6e6'; s.tri([[q[0],q[1],q[2]],[q[0],q[2],q[3]]],[m,m],cc,PLAIN,oid=o); s.tri([[q[3],q[2],q[2]-[0,0,.35]],[q[3],q[2]-[0,0,.35],q[3]-[0,0,.35]]],[[0,-1,0]]*2,cc,PLAIN,oid=o)
def sign(s,x,y,a,u,v,z,what):
    """a round hanging board with a picture of what is sold, no writing"""
    X=lambda i,j,k:np.array([*R2(x,y,a,i,j),k]); s.beam(X(u,v,z+1.25),X(u,v-.9,z+1.25),.14,DK); tcyl(s,X(u,v-.62,z),X(u,v-.8,z),1.05,'#5a4030',n=18); tcyl(s,X(u,v-.8,z),X(u,v-.86,z),.9,'#fff6e0',n=18); f=lambda i,k,j=0:X(u+i,v-1.0-j,z+k)
    if what=='bread': [s.ball(*f(i,k),.3,'#c9823a',1,8,PLAIN) for i,k in((-.4,.05),(-.14,.14),(.14,.14),(.4,.05))]
    if what=='cheese': s.new(); s.tri([[f(-.6,-.35),f(.6,-.35),f(.6,.4)]],[[0,-1,0]],'#f0b92e',PLAIN); [s.ball(*f(i,k),.1,'#b8801c',1,6,PLAIN) for i,k in((.1,-.15),(.4,.08),(.42,-.2))]
    if what=='cup': tcyl(s,f(-.08,-.35),f(-.08,.2),.32,'#b5462f',.42,n=10); s.beam(f(.3,-.1),f(.6,-.02),.14,'#b5462f')
    if what=='flower': [s.ball(*f(.36*math.cos(t),.36*math.sin(t)),.23,'#e8739a',1,7,PLAIN) for t in np.arange(0,6.2,1.257)]; s.ball(*f(0,0,.1),.22,'#f2c94c',1,7,PLAIN)
    if what=='ski': s.beam(f(-.5,-.55),f(.4,.6),.18,'#2f6fa8'); s.beam(f(.5,-.55),f(-.4,.6),.18,'#d0432f')
    if what=='fish': s.ball(*f(-.08,0),.38,'#4f95bd',.7,9,PLAIN); s.new(); s.tri([[f(.2,0),f(.62,.3),f(.62,-.3)]],[[0,-1,0]],'#4f95bd',PLAIN)
    if what=='bike': [tcyl(s,f(i,-.15),f(i,-.15,.06),.3,DK,n=10,cap='#dfe6ee') for i in(-.38,.38)]; s.beam(f(-.38,-.1,.1),f(.1,.35,.1),.1,'#3f8a5e'); s.beam(f(.38,-.1,.1),f(.1,.35,.1),.1,'#3f8a5e')
def tall(s,x,y,a,W,D,h,wall,roof,aw=None,what=None,shut=None,rh=3.6,cover=.5,timber=False,step=False,flower='#d0432f',oriel=False,side=False):
    """a narrow town house, its pointed end to the street, a shop below"""
    X=lambda u,v:R2(x,y,a,u,v); F=-D/2; s.occ.append((x,y,max(W,D)*.6)); s.box(x,y,-1,W,D,h+1,a,wall); s.box(x,y,-.5,W+.12,D+.12,.95,a,'#b5b0a8',kind=STONE)
    if side: s.gable(x,y,h,W,D,rh,a,roof,wall,.6); snowroof(s,x,y,h,W,D,rh,a,.6,cover,.4)
    else: s.gable(x,y,h,D,W,rh,a+1.5708,roof,wall,.5); snowroof(s,x,y,h,D,W,rh,a+1.5708,.5,cover,.4)
    if step and not side:
        for k in range(5): q=W/2*(1-k/5)+.15; s.box(*X(0,F-.05),h+rh*k/5,2*q,.5,rh/5+.5,a,wall); [s.box(*X(e*(q-.25),F-.05),h+rh*k/5+rh/5+.5,.7,.6,.16,a,'#e8e2d4') for e in(-1,1)]
    if not side: window(s,x,y,a,0,F-(.3 if step else 0),h+.5,.8,1.,None,None)
    n=3 if W>7.4 else 2; fl=int((h-3.5)/2.6)
    for j in range(fl):
        z=3.95+j*2.6
        for k in range(n):
            u=(k-(n-1)/2)*(W/n)*.95
            if oriel and j==0 and k==n//2: s.box(*X(u,F-.6),z-.4,2.2,1.3,2.6,a,CR); window(s,x,y,a,u,F-1.25,z,1.3,1.5); s.box(*X(u,F-.6),z+2.2,2.5,1.6,.3,a,roof)
            else: window(s,x,y,a,u,F,z,.95,1.4,shut,flower if j==0 else None)
    if timber:
        t='#6b4530'; b=lambda u0,z0,u1,z1:s.beam((*X(u0,F-.07),z0),(*X(u1,F-.07),z1),.26,t)
        for z in(3.5,h): b(-W/2,z,W/2,z)
        [b(u,3.5,u,h) for u in(-W/2+.1,0,W/2-.1)]; b(-W/2,3.5,-W/2+1.1,h); b(W/2,3.5,W/2-1.1,h); b(-W/2+.4,h+.5,0,h+rh-.4); b(W/2-.4,h+.5,0,h+rh-.4)
    s.box(*X(-W*.13,F-.06),.75,W*.58+.35,.16,2.1,a,'#5a4030'); s.box(*X(-W*.13,F-.12),.95,W*.58,.16,1.7,a,'#ffe6a6' if what else GL); [s.box(*X(-W*.13+e*W*.19,F-.2),.95,.12,.1,1.7,a,'#5a4030') for e in(-.5,.5)]; s.box(*X(W*.34,F-.06),.1,1.35,.16,2.5,a,'#5a4030'); s.box(*X(W*.34,F-.12),.3,1,.16,2,a,shut or '#3f7f63')
    if what:
        g=s.rng; cols={'bread':['#c9823a','#e0ac62'],'cheese':['#f0b92e','#f5d676'],'flower':['#e8739a','#f2c94c','#8a4f93'],'ski':COAT,'bike':COAT,'cup':['#ffffff','#b5462f'],'fish':['#7fb4cf','#f0a080']}[what]; [s.ball(*X(-W*.13+(k-2.5)*W*.09,F-.3),1.15+.12*(k%2),.23,cols[k%len(cols)],1,6,PLAIN) for k in range(6)]
    if aw: awning(s,x,y,a,-W*.13,F,3.55,W*.72,aw)
    if what: sign(s,x,y,a,W*.36,F,4.9 if not oriel else 5.1,what)
    q=X(W*.24,D*.2); s.box(*q,h+rh*.3,.9,.9,rh*.85,a,'#9a8f86',kind=STONE); s.smoke+=[(q[0]+.4*k,q[1]+.5*k,h+rh*1.3+1+k,.4+k*.25,.6-k*.14) for k in range(3)] if s.rng.random()<.4 else []
def tableset(s,x,y,c,sit=True): s.cyl(x,y,s.z(x,y),.12,.9,DK,n=6); s.cyl(x,y,s.z(x,y)+.9,.75,.1,'#ffffff',n=12); parasol(s,x+.1,y+.3,c,3.1,1.75); sit and [man(s,x+e,y-.2,None,'stand',1.57*e,1.15) for e in(-1.25,1.25)]
def bike(s,x,y,a,c):
    z=s.z(x,y); X=lambda u,h:(*R2(x,y,a,u,0),z+h); X2=lambda u,h:(*R2(x,y,a,u,.08),z+h); [tcyl(s,X(u,.55),X2(u,.55),.52,DK,n=12,cap='#dfe6ee') for u in(-.8,.8)]; [s.beam(X(*i),X(*j),.13,c) for i,j in(((-.8,.55),(-.2,1.25)),((-.2,1.25),(.6,1.3)),((.8,.55),(.6,1.5)),((-.2,.5),(.6,1.3)),((-.8,.55),(-.2,.5)))]
def tub(s,x,y,c='#8a5a3a',n=2):
    z=s.z(x,y); s.occ.append((x,y,2.2)); s.cyl(x,y,z-.2,1.7,1.35,c,n=16,kind=CORR,top='#8fd0e6'); g=s.rng
    for k in range(n): t=k*2.2+.6; q=(x+.95*math.cos(t),y+.95*math.sin(t)); s.ball(*q,z+1.55,.33,'#e0ad8a',1,8,PLAIN); s.cyl(*q,z+1.68,.33,.36,COAT[g.integers(7)],.08,8)
    s.smoke+=[(x+g.normal(0,.6),y+g.normal(0,.5),z+1.9+k*.7,.45+k*.22,.6-k*.12) for k in range(4)]
def crowd(s,p,n,lo,hi,ks=(3,4,6),y=(-20,75),x=(-34,34)):
    s.scatter(n,lambda a,b:man(s,a,b,None,['stand','wave'][s.rng.integers(2)],s.rng.random()*6),r=.9,ks=ks,x=x,y=y)
def greens(s,n=16,pn=26,keep=()):
    r=s.rng; s.occ+=list(keep); s.scatter(n,lambda a,b:(s.tree(a,b,1.8+r.random()*.9,['#a5cf6a','#8cc05a','#f0b8c8'][r.integers(3)]),s.occ.pop()),r=2.3,ks=(3,),x=(-48,48),y=(-30,100)); s.scatter(pn,lambda a,b:(pine(s,a,b,2+r.random()*1.5,r.normal(0,.4),'#2f6a52',.6),s.occ.pop()),r=2.3,ks=(6,),x=(-48,48),y=(-30,105)); s.scatter(170,lambda a,b:s.ball(a,b,s.z(a,b)+.22,.2+.12*r.random(),['#f2c94c','#ffffff','#b58ad0','#e8739a'][r.integers(4)],1,5,PLAIN),r=.12,ks=(3,),x=(-45,45),y=(-30,95))
# ---------------------------------------------------------------- 1
def shops():
    s,p,N=base(11,[(-75,-3),(-34,3),(-8,1),(14,2),(25,11),(26,25),(16,36),(-6,38),(-36,34),(-75,40)],'wet',.42,[([(-75,8),(-20,7),(12,7),(21,14),(20,26),(12,31),(-10,32),(-75,30)],'#d9ccb4'),([(-75,44),(-30,38),(0,42),(22,40),(34,28),(44,34),(40,60),(-75,62)],'#d9ccb4')]); puddles(s)
    A=[('#e8a35f','#a8492f','#d0432f','bread','#3f7f63',dict(timber=False,h=9.2)),('#f3e6c8','#7a4a3a','#e8a92c','cheese','#b5462f',dict(timber=True,h=8.4)),('#7fa8bd','#8a4a3a','#2f6fa8','cup','#f6efdf',dict(step=True,h=10.6)),('#e79aa4','#a8492f','#3f8a5e','flower','#f6efdf',dict(h=8.8,flower='#f2c94c',oriel=True)),('#8fb07a','#7a4a2f','#e0762c','ski','#6b4530',dict(timber=True,h=9.6))]
    for k,(w,ro,aw,what,sh,kw) in enumerate(A): tall(s,-27.5+k*8.1,20.5+[.2,-.3,0,.3,-.2][k],0,7.5,9.5,wall=w,roof=ro,aw=aw,what=what,shut=sh,cover=[.5,.8,.35,.6,.45][k],**kw)
    B=[('#d98f6a','#7a4a2f',None,None,'#3f7f63',dict(h=8.2)),('#f0d07a','#a8492f','#3f8a5e','bike','#b5462f',dict(h=10,step=True)),('#c9b6d6','#8a4a3a','#8a4f93','cup','#6b4530',dict(h=8.8,oriel=True)),('#f6efdf','#a8492f','#d0432f','bread','#2f6fa8',dict(h=9.6,timber=True)),('#8fbfc4','#7a4a3a','#e8a92c','fish','#f6efdf',dict(h=8.6)),('#e8a35f','#8a4a3a',None,None,'#3f7f63',dict(h=9.8,timber=True)),('#e79aa4','#7a4a2f','#2f8f95','flower','#f6efdf',dict(h=8.6))]
    for k,(w,ro,aw,what,sh,kw) in enumerate(B): tall(s,-33+k*8.3,[52.5,52,52.5,54,54.5,54,52][k],[-.08,-.04,0,.02,0,-.08,-.2][k],7.6,9,wall=w,roof=ro,aw=aw,what=what,shut=sh,cover=[.6,.4,.8,.5,.4,.7,.5][k],**kw)
    for x,y,c in((-13.8,11.2,'#2f6fa8'),(-9.2,11.8,'#e8a92c'),(-4.6,11.0,'#2f6fa8')): tableset(s,x,y,c)
    for k in range(5): q=(.6+k*.95,12.3+.4*(k%2)); s.cyl(*q,0,.36,.55,'#b5623a',.44,9); s.ball(*q,.95,.48,['#e8739a','#f2c94c','#8a4f93'][k%3],.9,8,LEAF) # flowers outside
    s.box(8.4,13.2,.9,3,.14,.14,0,BR); s.box(8.4,12.9,.1,3,.8,.12,0,BR); [s.beam((7.1+k*.42,12.7,.1),(7.1+k*.42,13.3,2.9),.22,COAT[k%7]) for k in range(7)]; [bike(s,11.6+k*.2,10.4+k*1.35,.25,COAT[(k*2)%7]) for k in range(2)]
    stall(s,-25.5,11.6,.05,'#d0432f'); man(s,-25,9.2); man(s,-27,9.4); s.cyl(19.5,20.5,0,2.3,.9,'#cfc2a8',n=18,top='#6ab0d0'); s.cyl(19.5,20.5,0,.4,2.4,'#cfc2a8'); s.occ+=[(19.5,20.5,3)]; s.smoke+=[(19.5+s.rng.normal(0,.3),20.5,2.6+k*.3,.28,.7) for k in range(4)]
    for x,y in((-20,9.2),(-1.5,9.6),(14.5,12.2),(-16,45),(2,45.5),(24,41.5)): lampp(s,x,y)
    for x,y in((-29,44.5),(-21,45.5),(-5,46),(8,47),(15,46.5),(27,40),(31,38),(10.5,10.5),(16,18.5),(16.5,24),(-18.5,11.4),(5,9.9),(-33,10.5),(22,43.5)): man(s,x,y,None,['stand','wave'][s.rng.integers(2)],s.rng.random()*6)
    for x,y,a,c,ro in((-25,-14,.05,'#d98f6a','#a8492f'),(-9,-16,0,'#f0e6d2','#7a4a3a'),(7,-15,-.05,'#8fae7a','#a8492f'),(24,-10,.5,'#e8c98a','#8a4a3a'),(38,8,1.2,'#b5462f','#7a4a2f')): home(s,x,y,a,9,7.5,5,c,ro,3.6,cover=.5,left=.8,right=.5,balc=False,z=0)
    greens(s); return s,(-6,28),110,.31,.45
# ---------------------------------------------------------------- 2
def raccard(s,x,y,a,W=7,D=7,h=4,hay=False,cover=.5,stilts=True,balc=True):
    X=lambda u,v:R2(x,y,a,u,v); s.occ.append((x,y,max(W,D)*.66)); t=['#6b4530','#7a5036','#5f3f2e'][s.rng.integers(3)]; z=1.9 if stilts else 1.6
    if stilts:
        for u in(-W/2+.7,0,W/2-.7):
            for v in(-D/2+.7,D/2-.7): s.cyl(*X(u,v),-.5,.3,1.9,'#a8a39a',.22,8); s.cyl(*X(u,v),1.4,.85,.22,'#c2bdb3',n=12) # flat stones keep the mice out
        s.box(x,y,-.5,W*.6,D*.6,2.2,a,'#8d877d',kind=STONE)
    else: s.box(x,y,-1,W+.1,D+.1,2.7,a,'#b5b0a8',kind=STONE); s.box(*X(0,-D/2-.06),0,1.5,.2,1.6,a,'#4a3024'); [window(s,x,y,a,e*W*.32,-D/2,.35,.7,.8) for e in(-1,1)]
    s.box(x,y,z,W,D,h,a,t,kind=CORR); [s.box(*X(u,-D/2-.1),z,.35,.35,h,a,'#4a3024') for u in(-W/2+.1,W/2-.1)]; s.gable(x,y,z+h,D,W,2.9,a+1.5708,'#8d8f92',t,1.2); snowroof(s,x,y,z+h,D,W,2.9,a+1.5708,1.2,cover,.45)
    if hay: s.box(*X(0,-D/2-.08),z+.4,3.2,.2,h*.75,a,'#2e211b'); [s.ball(*X(u,-D/2-.2),z+k,.62,'#e0b84e',.8,8,LEAF) for u,k in((-.9,.8),(0,.75),(.9,.8),(-.4,1.6),(.5,1.5))]; s.beam((*X(2,-D/2-2.2),0),(*X(1.2,-D/2-.1),z+.4),.16,BR); s.beam((*X(1.4,-D/2-2.2),0),(*X(.6,-D/2-.1),z+.4),.16,BR)
    else:
        [window(s,x,y,a,u,-D/2,z+1.1,.95,1.25,'#b5462f' if W>7.2 else '#3f7f63',None) for u in((-W*.29,0,W*.29) if W>7.2 else (-W*.22,W*.22))]
        if balc: s.box(*X(0,-D/2-.7),z+.1,W*.96,1.3,.18,a,'#8a5a3a'); s.box(*X(0,-D/2-1.3),z+.3,W*.96,.12,.7,a,'#b98252',kind=CORR); [s.ball(*X(u,-D/2-1.45),z+1.05,.3,['#d0432f','#e8739a'][k%2],1,7,LEAF) for k,u in enumerate(np.linspace(-W*.42,W*.42,9))]
    window(s,x,y,a,0,-D/2,z+h+.35,.7,.8)
def wood(s,x,y,a,L=4,n=4):
    s.occ.append((x,y,L*.6)); z=s.z(x,y); [tcyl(s,(*R2(x,y,a,-L/2+.25+i*.5,-.5),z+.28+j*.47),(*R2(x,y,a,-L/2+.25+i*.5,.5),z+.28+j*.47),.25,'#8a5a3a',n=8,cap='#e6bd8a') for i in range(int(L/.5)) for j in range(n)]; s.box(x,y,z+n*.47+.1,L+.4,1.5,.14,a,'#8d8f92')
def farms():
    s,p,N=base(23,[(-75,0),(-30,-4),(-6,-2),(14,4),(19,17),(8,27),(-13,29),(-23,41),(-12,53),(14,53),(38,62),(75,70)],'dry',.40)
    for x,y,a,W,D,h,hay,c,st in((-21,12,.1,7.4,7,4.4,False,.6,False),(-9,15.5,-.05,6,6,3.2,True,.5,True),(2.5,14.5,.05,7.6,7,4.6,False,.4,False),(-1,40.5,.05,7.6,7,4.4,False,.5,False),(10.5,40,-.1,6,6,3.2,True,.8,True),(22,41,-.15,7.6,7,4.8,False,.45,False),(-35,28,.15,6.2,6,3.2,False,.7,True),(-36,48,.2,7.6,7,4.4,False,.5,False),(29.5,22,-.2,7.6,7,4.4,False,.5,False),(-18,66,.1,7.4,7,4.4,False,.6,False),(-4,68,0,6,6,3.2,False,.5,True),(10,67,-.05,7.4,7,4.4,False,.5,False),(31,4,-.1,6.2,6,3.2,True,.5,True)): raccard(s,x,y,a,W,D,h,hay,c,st)
    for q in([(-28,6.8),(-14,7.6),(0,7.2),(8,9.8)],[(-8,34.4),(4,33.6),(16,32),(27,30)]): # dry stone walls hold the slope
        t=spline(q,1.5); o=s.new(); [s.box(*(u+v)/2,-.3,1.75,.8,1.25+.12*(k%2),math.atan2(*(v-u)[::-1]),'#aaa59b',kind=STONE,oid=o) for k,(u,v) in enumerate(zip(t[:-1],t[1:]))]
    wood(s,-14.6,11.4,.1,4,4); wood(s,9.6,13.5,1.4,4,3); wood(s,28,34.8,-.15,5,4); wood(s,-29,44,.2,4,4)
    for x,y,a in((-25,-13,.1),(17.5,-9,-.15),(36,14,.1)): # vegetable beds waking up
        for k in range(4): q=R2(x,y,a,0,k*1.7); s.occ.append((*q,3)); s.box(*q,-.1,6.5,1,.4,a,'#7a5a40'); [s.ball(*R2(*q,a,-2.8+i*.8,0),.45,.28,['#6fae4a','#8cc05a','#a5cf6a'][k%3],1,6,LEAF) for i in range(8)]
    for (x0,y0),(x1,y1) in(((-4.5,8.9),(4.5,9.3)),((13,35.3),(21,34.2))): # washing
        [s.beam((*q,0),(*q,2.7),.16,BR) for q in((x0,y0),(x1,y1))]; s.beam((x0,y0,2.6),(x1,y1,2.5),.06,'#555555'); [s.box(x0+(x1-x0)*t,y0+(y1-y0)*t,1.2+.4*(k%2),.95,.08,1.35-.4*(k%2),math.atan2(y1-y0,x1-x0),['#ffffff','#d0432f','#ffffff','#2f6fa8','#f2c94c','#e8739a'][k%6]) for k,t in enumerate(np.linspace(.1,.9,6))]
    x,y=30,9; s.box(x,y,.9,3.4,1.4,1.1,.4,'#d0432f'); s.box(*R2(x,y,.4,-.9,0),1.9,1.5,1.5,1.5,.4,'#35495e','#d0432f'); [s.box(*R2(x,y,.4,u,v),0,k,.45,k,.4,DK) for u,v,k in((-1.1,1,1.9),(-1.1,-1,1.9),(1.3,.8,1.1),(1.3,-.8,1.1))]; s.occ.append((x,y,3))
    fence(s,[(-44,12),(-32,10),(-27,16),(-28,21),(-44,22)],broken=.03); [cow(s,-34+k*3.2-(k%2),14+3*(k%2),.6*k,None,c,0) for k,c in enumerate(('#a8693f','#f3ece0','#a8693f'))]
    for k in range(8): q=(-2+s.rng.normal(0,4),21+s.rng.normal(0,.8)); s.ball(*q,.35,.28,'#f6f1e4' if k%3 else '#b5623a',.85,7,PLAIN); s.ball(q[0]+.28,q[1],.7,.14,'#d0432f',1,6,PLAIN) # hens
    for x,y,d,a in((-19,6.9,'wave',0),(-15,10,'push',1.2),(10,11.4,'stand',2),(-23,-9,'shovel',0),(8,36,'stand',1),(15,36.5,'stand',0),(-6,62.5,'wave',0),(32,31.5,'shovel',1)): man(s,x,y,None,d,a)
    greens(s,24,20,[(0,21,5)]); return s,(-4,27),110,.355,.5
# ---------------------------------------------------------------- 3
def harbour():
    L=[(-120,-80),(2,-80),(1,-30),(-1,-8),(3,10),(-3,27),(-13,42),(-12,58),(-2,74),(0,90),(-20,104),(-120,110)]
    s,p,N=base(31,[(15,-75),(14,-30),(11,-8),(15,10),(8,29),(-2,43),(0,58),(12,74),(18,110),(20,140)],'ice',.36,[([(2,-30),(0,-8),(4,10),(-2,27),(-11,42),(-10,56),(0,72),(8,70),(-1,56),(-2,42),(7,27),(13,10),(9,-8),(12,-30)],'#d9ccb4')],[L])
    for x,y,R_ in((-27,2,3),(-34,14,4),(-31,60,4.5),(-22,70,3.4),(-38,40,3.4),(-24,-14,3.6),(-36,-8,3)): an=np.linspace(0,6.28,9)[:-1]; prism(s,[(x+R_*s.rng.uniform(.75,1.15)*math.cos(t),y+R_*.8*s.rng.uniform(.75,1.15)*math.sin(t)) for t in an],-.2,.6,'#cfe4ef','#f4f8fb')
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
    for x,y,a,W,h,c,ro,aw,wt in((20,36,-.1,7,8.4,'#e8b54a','#a8492f','#2f6fa8','fish'),(28,35,-.12,7,7.6,'#d98f6a','#7a4a3a',None,None),(12,52,-.15,7,8.8,'#f6efdf','#a8492f','#d0432f','cup'),(20,51,-.12,7,8,'#7fa8bd','#7a4a3a',None,None),(28,50,-.1,7,9,'#b5462f','#5f6470',None,None),(24,67,-.1,7,8,'#8fb07a','#a8492f',None,None),(32,66,-.1,7,8.6,'#e8c98a','#7a4a3a',None,None)): tall(s,x,y,a,W,7.5,h,c,ro,aw,wt,'#f6efdf' if c!='#f6efdf' else '#3f7f95',3.2,.5)
    for x,y,d in((3.5,3,'stand'),(3,21,'wave'),(-7.5,40,'stand'),(-8.5,54,'stand'),(-19,9.6,'stand'),(-27,40.5,'wave'),(17,30.5,'stand'),(24,29.5,'stand'),(9.5,46.6,'wave'),(3.2,-5,'wave')): man(s,x,y,None,d,s.rng.random()*6,z=1 if x<-15 else None)
    for x,y in((-20,20),(-21.5,21),(-30,33),(-33,-2),(-18,-6)): s.ball(x,y,.2,.5,'#f6f1e4',.7,8,PLAIN); s.ball(x+.45,y,.75,.24,'#3f8a5e',1,7,PLAIN,s.oid)
    for x,y in((4.2,15),(-5.5,34),(-9,48)): lampp(s,x,y)
    [s.cyl(*R2(5,8+k*.9,0,(k%2)*.8,0),0,.42,1,'#b5623a',n=9) for k in range(3)]; greens(s,18,14); return s,(1,20),120,.36,.5
# ---------------------------------------------------------------- 4
def aframe(s,x,y,a,c,W=7,D=8,h=8,cover=.5):
    X=lambda u,v:R2(x,y,a,u,v); F=-D/2; s.occ.append((x,y,6)); s.box(x,y-.0,-.3,W+.8,D+4.5,.65,a,'#b98a5a',topk=PLANK); s.gable(x,y,.3,D,W,h,a+1.5708,c,'#c98a52',.35,wk=PLANK); snowroof(s,x,y,.3,D,W,h,a+1.5708,.35,cover,.4); g=s.new(); P=lambda u,z:np.array([*X(u,F-.42),z]); m=[math.sin(a),-math.cos(a),0]
    s.tri([[P(-W*.36,.5),P(W*.36,.5),P(0,h*.82)]],[m],'#ffe6a6',PLAIN,oid=g); [s.beam(P(*i)+np.array(m)*.08,P(*j)+np.array(m)*.08,.22,CR) for i,j in(((-W*.36,.5),(0,h*.82)),((W*.36,.5),(0,h*.82)),((-W*.36,.5),(W*.36,.5)),((-W*.24,2.7),(W*.24,2.7)),((0,.5),(0,h*.82)))]
    s.box(*X(W*.12,F-.5),.4,1.1,.14,2.1,a,'#3f7f63'); [s.box(*X(e*(W/2+.1),F-1.9),.3,.12,2.2,1,a,'#c98a52',kind=CORR) for e in(-1,1)]; q=X(W*.2,D*.15); s.cyl(*q,h*.5,.25,h*.62,'#55585f',n=8); s.smoke+=[(q[0]+.3*k,q[1]+.4*k,h*1.15+.6+k,.4+k*.25,.65-k*.14) for k in range(3)]
def cabins():
    s,p,N=base(47,[(-75,-14),(-34,-6),(-12,-9),(10,-4),(22,10),(22,28),(10,41),(-10,43),(-26,35),(-44,40),(-75,36)],'snow',.72)
    for x,y,a,c,k in((-21,12,.2,'#3f7f63',.4),(-8,15,.05,'#b5462f',.6),(5,14,-.1,'#35607f',.35),(-3,30,.05,'#d9a441',.5),(-24,55,.15,'#b5462f',.5),(-10,58,.05,'#35607f',.6),(5,58,-.05,'#3f7f63',.4),(20,51,-.2,'#8a4f93',.5),(35,36,-.3,'#d9a441',.5),(36,14,-.25,'#b5462f',.5),(33,-8,-.3,'#3f7f63',.5),(-38,20,.25,'#35607f',.5)): aframe(s,x,y,a,c,cover=k)
    tub(s,-14.5,10.5,n=2); tub(s,11,12.5,n=3); tub(s,-16.5,52,n=2); tub(s,27.5,44.5,n=2)
    x,y=2.5,24; s.cyl(x,y,0,1.5,.4,'#8d877d',n=12); s.cyl(x,y,.3,.8,1.7,'#f08a2c',.05,8,emi=1); s.cyl(x,y,.3,.45,1.1,'#ffd95a',.05,8,emi=1); s.occ.append((x,y,4)) # a fire to sit by
    for t in np.arange(.3,6.2,1.05): q=(x+3.1*math.cos(t),y+2.7*math.sin(t)); man(s,*q,None,'stand' if t<4 else 'cheer',t-1.57,1.2)
    for x,y,a,c in((-27,4.5,.25,'#d0432f'),(1,2.6,.12,'#e8a92c'),(6,32.2,0,'#2f8f95'),(32.5,24,1.4,'#2f6fa8')): # packing to go home
        carx(s,x,y,a,c,snow=False); z=s.z(x,y); [s.beam((*R2(x,y,a,-1.6,v),z+1.95),(*R2(x,y,a,1.5,v),z+1.95),.17,COAT[k%7]) for k,v in enumerate((-.6,-.3,0,.3))]; s.box(*R2(x,y,a,-.2,.55),z+1.8,1.5,.6,.5,a,'#8a4f93'); man(s,*R2(x,y,a,-3.3,0),None,'push',a+1.57); [s.b(*R2(x,y,a,-3.6-k*.7,1.1),0,.8,.5,.8,a,COAT[(k+3)%7]) for k in range(2)]
    for x,y in((-2,8.5),(17,45.5),(-30,48)): s.b(x,y,.7,1.2,.8,.5,0,DK); [s.beam((x+e,y,s.z(x,y)),(x+e*.6,y,s.z(x,y)+.8),.1,DK) for e in(-.5,.5)]; [s.ball(x+e,y,s.z(x,y)+1.3,.14,'#b5462f',1,6,PLAIN) for e in(-.3,0,.3)]; s.smoke+=[(x+.2*k,y,s.z(x,y)+1.7+k*.6,.3+k*.15,.6-.12*k) for k in range(4)]; man(s,x-.2,y+1.2,'#ffffff','stand',0); s.occ.append((x,y,2))
    x,y=13,24; [s.beam((x+e*3,y,0),(x+e*3,y,2.6),.2,BR) for e in(-1,1)]; s.beam((x-3,y,2),(x+3,y,2),.06,'#555555'); s.box(x,y,.9,3.4,1,.3,0,'#e8a92c'); man(s,x,y,'#f0c9a0','stand',0,1.1,1.1); snowman(s,-15,24.5,1.1,lean=.6); snowman(s,-12.3,25.2,.8,'#3f8a5e','#e8a92c',-.3)
    for a_,b_ in(((-18.5,8.5),(-8,11)),((-8,11),(2,10.2)),((-5,26),(8,20))): # strings of bulbs
        [s.beam((*q,0),(*q,4.6),.16,BR) for q in(a_,b_)]; t=np.linspace(0,1,11); P=[(a_[0]+(b_[0]-a_[0])*u,a_[1]+(b_[1]-a_[1])*u,4.5-1.1*4*u*(1-u)) for u in t]; [s.beam(u,v,.06,'#555555') for u,v in zip(P[:-1],P[1:])]; [s.ball(*u,.2,['#f2c94c','#e0452f','#6fae4a'][k%3],1,6,PLAIN) for k,u in enumerate(P)]
    for x,y,d in((-31,11,'wave'),(0,36,'stand'),(-20,47,'stand'),(26,52,'wave'),(30,5,'stand'),(-24,24,'throw'),(-19,26,'throw')): man(s,x,y,None,d,s.rng.random()*6)
    s.clods(p,11.4,50); greens(s,6,60,[(0,21,9),(-10,24,8),(12,24,5),(0,8,5)]); return s,(-1,25),110,.33,.5
# ---------------------------------------------------------------- 5
def station():
    s,p,N=base(53,[(-75,10),(-38,4),(-16,0),(4,4),(20,-1),(30,-14),(34,-50)],'wet',.42,[([(-75,14),(-36,10),(-14,7),(4,11),(22,7),(36,8),(38,27),(20,29),(-75,30)],'#d9ccb4'),([(-75,-3),(-38,-4),(-16,-8),(4,-4),(14,-8),(8,-14),(-75,-13)],'#d9ccb4')]); puddles(s,10)
    # tracks and platforms
    for y in(40.5,52): s.box(0,y,-.2,150,4,.35,0,'#b5ab9c'); [s.box(x,y,.1,.4,2.6,.15,0,'#7a5a40') for x in np.arange(-60,60,1.5)]; [s.box(0,y+e,.25,150,.16,.2,0,'#555555') for e in(-.8,.8)]
    s.box(0,35.6,-.3,86,5,1.2,0,'#cfc4b0'); s.box(0,37.9,.88,86,.3,.06,0,'#f2c94c'); s.box(0,46.2,-.3,74,5,1.2,0,'#cfc4b0'); s.box(0,43.9,.88,74,.3,.06,0,'#f2c94c'); s.gk[int((32-s.Y0)*s.R):int((55-s.Y0)*s.R)]=4; s.g[int((32-s.Y0)*s.R):int((55-s.Y0)*s.R)]=hexc('#cbbfa9'); s.gl[int((32-s.Y0)*s.R):int((55-s.Y0)*s.R)]=0; s.hm[int((31-s.Y0)*s.hr):int((56-s.Y0)*s.hr)]=0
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
    for k,(w,ro,aw,what,sh,kw) in enumerate((('#8fbfc4','#a8492f','#d0432f','bread','#f6efdf',dict(h=7.4)),('#e8a35f','#7a4a3a','#2f6fa8','bike','#3f7f63',dict(h=8.2,timber=True)),('#f3e6c8','#a8492f','#3f8a5e','flower','#b5462f',dict(h=7.6)),('#e79aa4','#8a4a3a','#e8a92c','cheese','#f6efdf',dict(h=8.4,step=True)))): tall(s,-28+k*9,-19+.6*k,.03,8,7.5,wall=w,roof=ro,aw=aw,what=what,shut=sh,cover=.5,**kw)
    for x,y,d in((-29,35.4,'stand'),(-26,36.4,'stand'),(-21,35.2,'wave'),(18,36.3,'stand'),(21,35.4,'stand'),(25,36.4,'wave'),(30,35.2,'stand'),(-20,46,'stand'),(-11,46.6,'stand'),(-3,45.6,'wave'),(6,46.4,'stand'),(14,45.8,'stand')): man(s,x,y,None,d,s.rng.random()*6,z=.9); s.rng.random()<.6 and s.box(x+.9,y-.1,.9,.8,.45,.8,.2,COAT[s.rng.integers(7)])
    for x,y,d in((-10,20.5,'push'),(-3,20,'stand'),(3,20.8,'wave'),(8,17.5,'stand'),(-12,13.5,'stand'),(15,13.5,'stand'),(-22,-10.5,'stand'),(-12,-11.4,'wave'),(1,-9.6,'stand')): man(s,x,y,None,d,s.rng.random()*6)
    bike(s,4.5,12.6,.1,'#d0432f'); bike(s,6.8,12.9,.1,'#3f8a5e'); [lampp(s,*q) for q in((-18,9.5),(10,11.8),(21,20-9.5),(-8,-9))]; bunting(s,(-13,23.6),(11,23.6),6.6,6.6,1.2,n=26,size=.8)
    for x,y,a in((-24,66,.1),(-6,69,0),(14,66,-.1),(31,63,-.1)): home(s,x,y,a,9.5,8,5,None,'#7a4a2f',cover=.8,left=.9,right=.8,z=0)
    greens(s,12,40,[(0,22,12)]); return s,(-2,16),118,.45,.5
if __name__=='__main__':
    for v in sys.argv[1:]:
        t=time.time(); s,c,D,at,ang=globals()[v](); s.rng=np.random.default_rng(5); s.shw=210.; s.car(s.p,at,ang=ang,off=.5,scale=1.3,tr=45); B=s.render(sun=(-.62,-.42,.6),cam=c,D=D,pitch=46)
        for q in B:
            if B[q].dtype==np.float32 and q!='pos': B[q]=B[q].astype(np.float16)
        np.savez(f'{SP}/b_{v}.npz',**B); print(v,len(s.T),round(time.time()-t,1),flush=True)
