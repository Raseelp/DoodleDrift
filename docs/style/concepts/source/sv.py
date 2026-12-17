from snowkit import *
V=dict(cam=(0,28),sun=(-.62,-.42,.6))
def buried():
    s=Snow(51); p=road(s,[(-30,-32),(-13,-13),(5,0),(6,18),(-9,30),(-11,46),(4,58),(10,72),(4,100)],10.5); H_=[(-17,12,.5,'#b5462f'),(-21,27,-.2,None),(17.5,29,-.35,'#d9a441'),(8.5,42,.3,None),(-26,45,.2,'#5f87a0'),(-9,64,-.25,None),(22,52,.2,'#4f7f63'),(-24,66,.4,'#c98a52'),(22,74,-.2,'#b5462f'),(-10,84,.2,None),(20,-3,.15,None)]
    for x,y,a,c in H_:
        q=R2(x,y,a,0,-5); j=np.argmin(np.hypot(p[:,0]-q[0],p[:,1]-q[1])); s.paths.append(([q,((q[0]+p[j][0])/2+s.rng.normal(0,1),(q[1]+p[j][1])/2+s.rng.normal(0,1)),tuple(p[j])],1.5))
    s.pile(3.2,2.0,.38); j=int(len(p)*.69); y0=p[j][1]
    # past the plough nothing is cleared yet
    q=p[j+6:]; s.stroke(s.gk,q,12,6); m=np.zeros(s.gk.shape,np.uint8); cv2.polylines(m,[s.px(q)],False,1,int(12.5*s.R),cv2.LINE_8,4); s.g[m>0]=hexc('#f1f4f9'); s.gp[m>0]=0; k=4; mm=cv2.GaussianBlur(m[::k,::k].astype(np.float32),(0,0),6); s.hm+=mm*(.75+.5*N2(14,9,*mm.shape)); d=p[j+2]-p[j-2]; s.old_marks(p[:j],16); s.gm[m>0]=0
    for x,y in((-13.6,21),(14.5,17),(-17.5,36),(15.5,60)): s.mound(x,y,2.6,2.5,1.6)
    s.car(p,.31,ang=.6,off=.6); plough(s,*p[j],math.atan2(d[1],d[0])); pq=p[j]+d/np.hypot(*d)*4.4; s.smoke+=[(pq[0]+s.rng.normal(0,1.4),pq[1]+s.rng.normal(0,1),.8+s.rng.random()*1.6,.5+s.rng.random()*.6,.8) for _ in range(9)]
    for i,(x,y,a,c) in enumerate(H_): home(s,x,y,a,7.5+i%3,7,4.2+(i%2)*1.4,c,th=.95,cover=1.,left=1 if i%4 else .45,wood=i%3==0,shut=['#3f7f63','#b5462f',None][i%3])
    church(s,24,92,.1)
    for x,y,a,c,b in((-12.5,6,.5,'#2f6fa8',1.0),(13.5,9,1.4,'#e8a92c',.95),(-19,37,.1,'#d0432f',1.2),(15,46,1.2,'#3f8a5e',.7)): carx(s,x,y,a,c,b-.1+.0)
    for x,y,do,a in((-11.2,9.5,'shovel',1.2),(-13,24,'shovel',-.6),(12.2,26,'shovel',2.4),(13.6,33.6,'wave',0),(-16.5,40.5,'shovel',.3),(9,37,'shovel',3),(-12.5,57,'shovel',.8),(15,10.8,'push',0),(-10.2,2.5,'stand',0)): man(s,x,y,None,do,a)
    # out of the upstairs window, down a ladder
    x,y,a=8.5,42,.3; q=R2(x,y,a,-2,-5.1); z=s.z(*q); [s.beam((*R2(x,y,a,-2+e,-6.2),z),(*R2(x,y,a,-2+e,-4),z+4.4),.13,'#c98a52') for e in(-.35,.35)]; man(s,*R2(x,y,a,-2,-4.9),'#d0432f','wave',a,z=z+2.6)
    r=s.rng;
    for k in range(9): x,y=13.5+r.normal(2,2.2),1+r.normal(2,3.4); s.clear(x,y,.6) and snowman(s,x,y,.8+r.random()*.6,['#333333','#8a4f93','#3f8a5e'][k%3],COAT[k%7],r.normal(0,.5))
    x,y=14.8,20.5; z=s.z(x,y); s.beam((x,y,z),(x,y,z+2.9),.12,'#888888'); s.cyl(x,y-.1,z+2.6,.01,.01,'#ffffff'); o=s.new(); s.box(x,y,z+2.5,1.1,.12,1.1,.0,'#e8b02c')
    x,y=-11.5,17; z=s.z(x,y); s.mound(x,y,1.2,1.3); s.ball(x,y-.2,z+1.1,.42,'#a8693f',.8,8,PLAIN); s.beam((x,y-.5,z+1.3),(x+.2,y-.8,z+2.1),.14,'#a8693f')
    finish(s,p,10.5,110,46,10); return s,V
def race():
    s=Snow(52); p=road(s,[(26,-34),(11,-14),(-6,-1),(-8,15),(7,27),(11,42),(-3,54),(-10,68),(0,90),(14,110)],11.5); s.area([(-34,18),(-20,14),(-15,26),(-21,36),(-34,36)],'#e6e2da',4,line=False); s.pile(1.7,.55,.52); s.mound(27,76,9,13,2.2); s.old_marks(p,18); s.car(p,.3,ang=-.6,off=-.6); N=s.normals(p); r=s.rng
    for i,(x,y,a,c) in enumerate(((-22,4,.2,'#b5462f'),(20,17,-.3,None),(-26,42,.1,'#d9a441'),(25,38,.2,'#5f87a0'),(-23,58,-.2,None),(16,56,.3,'#4f7f63'),(-24,76,.3,None),(-15,90,0,'#b5462f'),(23,0,-.2,None))): home(s,x,y,a,8+i%3,7,4.6+(i%2)*1.4,c,shut=['#3f7f63','#b5462f',None][i%3]); bunting(s,R2(x,y,a,-4,-5.2),R2(x,y,a,4,-5.2),4.4,4.4,.6,n=9,size=.6)
    def arch(i,c):
        d=p[i+2]-p[i-2]; a=math.atan2(d[1],d[0])-math.pi/2; x,y=p[i]; X=lambda u:R2(x,y,a,u,0); [s.beam((*X(e*7.2),0),(*X(e*7.2),8),.7,'#8a6543') for e in(-1,1)]; [s.beam((*X(e*9.5),0),(*X(e*7.2),5.5),.35,'#8a6543') for e in(-1,1)]; s.box(x,y,6.3,14.5,.3,2,a,'#f3ead2'); n=14
        for k in range(n):
            for j in range(2): s.box(*R2(x,y,a,-6.7+k*.97,-.2),6.45+j*.85,.9,.1,.8,a,'#2c2c33' if (k+j)%2 else '#ffffff')
        s.box(x,y,8.3,15,.6,.35,a,SN); [s.ball(*X(e*7.2),8.6,.8,c,1,9,PLAIN) for e in(-1,1)]; s.occ+=[(*X(7.2),2),(*X(-7.2),2)]
    arch(int(len(p)*.60),'#d0432f'); s.stroke(s.gp,np.array([p[int(len(p)*.6)]+N[int(len(p)*.6)]*5,p[int(len(p)*.6)]-N[int(len(p)*.6)]*5]),1.0,1)
    for at,e,n in((.36,1,9),(.47,-1,10),(.73,1,8),(.22,1,6)):
        i0=int(len(p)*at)
        for k in range(n):
            i=i0+k*5; q=p[i]+N[i]*e*(7.5+r.normal(0,.25)); d=p[i+1]-p[i-1]; a=math.atan2(d[1],d[0])+r.normal(0,.16); r.random()<.88 and s.b(*q,-.1,1.9,1.1,1,a,'#dcb457',kind=CORR); r.random()<.4 and s.b(*q,.9,1.8,1.05,.95,a+r.normal(0,.2),'#d0a545',kind=CORR)
            t=p[i]+N[i]*e*(9.6+r.normal(0,.4)); man(s,*t,None,['cheer','wave','stand','cheer'][r.integers(4)],math.atan2(-N[i][1]*e,-N[i][0]*e)+1.57)
            if r.random()<.75: t=p[i]+N[i]*e*(11.3+r.normal(0,.4)); s.k_at(*t)!=1 and man(s,*t,None,'cheer' if r.random()<.5 else 'stand',0)
    for at in(.41,.52,.79): i=int(len(p)*at); a,b=p[i]+N[i]*8.3,p[i]-N[i]*8.3; [s.beam((*q,0),(*q,7),.22,'#8a6543') for q in(a,b)]; bunting(s,a,b,7,7,1.5,n=18)
    # grandparents on the sofa they carried out
    for x,y,a in((-14.8,9,1.4),(16.5,30.5,-1.9)): s.b(x,y,.1,3.6,1.3,.6,a,'#8a4f93'); q=R2(x,y,a,0,.6); s.b(*q,.1,3.6,.4,1.6,a,'#8a4f93'); [man(s,*R2(x,y,a,e,0),None,'wave' if e>0 else 'stand',a,1.15,s.z(x,y)+.2) for e in(-.8,.8)]; s.b(*R2(x,y,a,2.7,0),0,.8,.8,.7,a,'#c98a52'); s.occ.append((x,y,3))
    # band
    for k in range(8): x,y=-28+k%4*2.3,20+k//4*2.8; man(s,x,y,'#b02f2f','stand',0,hat='#b02f2f'); s.ball(x+.5,y-.6,s.z(x,y)+1.6,.45,'#e0ae3a',1,8,PLAIN); k%3==0 and s.cyl(x-.2,y-1,s.z(x,y)+.9,.75,.8,'#ffffff',n=12)
    for x,y,c in((-18.6,28,'#d0432f'),(-25,31,'#3f8a5e'),(-31,30,'#e8a92c')): s.b(x,y,0,3.2,2.2,1.2,.1,'#c98a52',kind=CORR); [s.b(x+u,y+v,0,.14,.14,2.8,0,'#8a6543') for u in(-1.5,1.5) for v in(-1,1)]; s.gable(x,y,2.8+s.z(x,y),3.4,2.8,1,.1,c,c,.3,kind=CORR); s.cyl(x,y,1.2+s.z(x,y),.5,.6,'#777777',n=10); s.smoke+=[(x+k*.2,y+k*.3,2.4+k*.8,.35+k*.2,.8-k*.15) for k in range(4)]; man(s,x+.4,y-2,None); man(s,x-1.2,y-2.4,None)
    # tractor, sledges, the jump
    x,y,a=15.5,7.5,1.1; s.b(x,y,.9,3.4,1.4,1.1,a,'#3f7f5a'); s.b(*R2(x,y,a,-.9,0),1.9,1.5,1.5,1.5,a,'#3f7f5a'); [s.b(*R2(x,y,a,u,v),0,k,.45,k,a,'#2c2c33') for u,v,k in((-1.1,1,1.9),(-1.1,-1,1.9),(1.3,.8,1.1),(1.3,-.8,1.1))]; s.occ.append((x,y,2.5))
    T=np.array([29,88,24.]); B_=np.array([24,73,11.]); o=s.new(); s.beam(T,B_,2.6,SN); s.beam(T-[0,0,.5],B_-[0,0,.5],3.,'#8a6543'); [s.beam((x,y,4),(x,y,23),.5,'#8a6543',o) for x,y in((28,87),(31,87),(28,90),(31,90))]; s.box(29.5,88.5,23,4,4,2.6,0,'#d0432f'); x,y,z=20.5,62,12; man(s,x,y,'#e8a92c','push',.4,z=z); [s.beam((x+e,y+1,z),(x+e-.3,y-2.4,z+.9),.16,'#2f6fa8') for e in(-.25,.25)]
    finish(s,p,11.5,50,40,7); return s,V
def rivals():
    s=Snow(53); s.area([(-80,34),(-40,36),(-18,30),(4,36),(24,33),(60,40),(80,39),(80,47),(60,48),(24,41),(4,44),(-18,38),(-40,45),(-80,43)],'#7fb2d0',2)
    p=road(s,[(-28,-32),(-12,-14),(5,-1),(7,14),(-4,26),(-6,42),(6,54),(8,68),(-6,82),(-10,108)],10.5); s.area([(13,48),(40,46),(44,84),(17,86)],'#dfe3e8',4,line=False); s.pile(2.2,.9,.46); s.old_marks(p,14); s.car(p,.31,ang=.6,off=.6); r=s.rng; N=s.normals(p)
    # the old side, nothing quite straight
    for i,(x,y,a,W) in enumerate(((-17,10,.5,7),(-21,21.5,-.3,8),(17.5,12,-.5,8),(19,24,.35,7),(-29,9,.2,7),(29,17,.1,8),(20,-1,-.2,8),(-12,24,.5,5.5),(-30,26,.3,7))): home(s,x,y,a+r.normal(0,.12),W,6.5+r.random(),4+r.random()*2.6,WOOD[i%4] if i%3 else '#b5462f',rh=3.4+r.random()*1.6,wood=i%2==0,shut=['#3f7f63',None,'#d9a441'][i%3],cover=.9)
    # covered bridge
    J=[i for i in range(len(p)) if 33<p[i][1]<43]; a0,b0=p[J[0]],p[J[-1]]; c=(a0+b0)/2; L=np.hypot(*(b0-a0))+1.5; a=math.atan2(*(b0-a0)[::-1]);
    for e in(-1,1):
        for k in range(8): s.box(*R2(*c,a,-L/2+k*L/7,e*5.7),-1,.4,.4,2.7,a,'#7a4a2f'); s.box(*R2(*c,a,-L/2+k*L/7,e*5.7),1.7,.55,.55,.25,a,SN)
        for z in(.5,1.3): s.box(*R2(*c,a,0,e*5.7),z,L,.22,.3,a,'#8f5a3a')
    for q,c1,c2 in((-1,'#8a6543','#b5462f'),(1,'#8a93a0','#2f6fa8')): # each side put up its own gate
        for e in(-1,1): s.box(*R2(*c,a,q*(L/2+.8),e*6.4),0,.7,.7,6.5,a,c1)
        s.box(*R2(*c,a,q*(L/2+.8),0),5.6,.5,13.6,1.3,a,c2); s.box(*R2(*c,a,q*(L/2+.8),0),6.9,.8,13.8,.35,a,SN)
    # the new side, all glass
    gl='#9fd0e4'
    def glassy(x,y,w,d,h,a=0): s.occ.append((x,y,max(w,d)*.6)); s.box(x,y,-3,w,d,h+3,a,'#eef1f3',kind=WIN,par=(1.5,3),col2=gl); s.box(x,y,h,w+1,d+1,.5,a,'#c9d1d8',SN); [s.box(x,y,k,w+.7,d+.7,.25,a,'#ffffff') for k in np.arange(3,h,3)]
    glassy(27,60,14,9,15,.1); glassy(20,73,9,8,9,.1); glassy(32,74,9,9,21,.1); glassy(-19,57,11,8,10,-.15); glassy(-22,72,9,9,16,-.1); glassy(20,90,14,8,12,0)
    s.area([(15,49),(22.5,48),(23,53),(15.5,54)],'#5fc4d8',2); [man(s,16.5+k*2,51+k%2,None,'cheer',0,.9,-1) for k in range(3)]; s.smoke+=[(16+k*1.3,52+k%2,1+k%3*.6,.6+k*.06,.45) for k in range(5)]; [s.b(14.5+k*2.1,46.6,0,.8,2,.35,0,['#d0432f','#ffffff'][k%2]) for k in range(4)]
    for x,y,a in((-13,66,2.2),(13.5,61,.3)):
        s.beam((x,y,0),(x,y,2),.3,'#555555'); q=R2(x,y,a,1.2,0); s.beam((x,y,2.2),(*q,3),.9,'#2f6fa8'); s.smoke+=[(q[0]+math.cos(a)*k*1.3,q[1]+math.sin(a)*k*1.3,3.4+k*.5,.3+k*.28,1-k*.13) for k in range(6)]
    for k in range(3): x=13.5+k*.0; carx(s,34-k*0,50+k*3,.0,['#2c2c33','#ffffff','#d0432f'][k],0,False)
    # gondolas
    P=[np.array(q,float) for q in((38,44,14),(14,96,24))]; P0=np.array((44,20,10.)); [s.beam(P0+[e,0,0],P[0]+[e,0,0],.14,'#39404c') or s.beam(P[0]+[e,0,0],P[1]+[e,0,0],.14,'#39404c') for e in(-1.4,1.4)]
    for t in(.15,.45,.75): q=P[0]+(P[1]-P[0])*t-[1.4,0,0]; s.beam(q,q-[0,0,1.4],.1,'#39404c'); s.box(q[0],q[1],q[2]-3.6,2,1.7,2.2,.4,'#e8e8ec'); s.box(q[0],q[1],q[2]-2.9,2.06,1.76,1,.4,'#35495e')
    for q in P: s.cyl(q[0],q[1],0,.5,q[2],'#8a93a0',.35,8); s.beam(q-[2,0,0],q+[2,0,0],.4,'#8a93a0')
    # the snowball fight that never ends
    for side,y0,c in((-1,29.5,'#b5462f'),(1,47.5,'#2f6fa8')):
        for e in(-1,1):
            for k in range(4): x=(p[J[0] if side<0 else J[-1]][0])+e*(8+k*1.7); y=y0+r.normal(0,.3); s.k_at(x,y)==6 and (man(s,x,y+side*1.5,c,'throw',0 if side>0 else 3.14),s.b(x,y,-.1,1.6,.8,1.1+r.random()*.3,r.normal(0,.2),SN))
    for k in range(40): t=r.random(); x=-6+r.choice([-1,1])*(8+r.random()*6); s.ball(x,31+t*15,1.6+5*4*t*(1-t)*.8,.42,SN,1,8,PLAIN)
    def goat(x,y,z=None,a=0): z=s.z(x,y) if z is None else z; o=s.new(); c=['#f3ece0','#8a6a50'][r.integers(2)]; s.ball(x,y,z+1,.55,c,.75,8,PLAIN,o); s.box(x,y,z+.65,1.2,.5,.65,a,c,oid=o); s.ball(*R2(x,y,a,.85,0),z+1.45,.28,c,1,7,PLAIN,o); [s.box(*R2(x,y,a,u,v),z,.13,.13,.75,a,'#4a3a30',oid=o) for u in(-.45,.45) for v in(-.18,.18)]; [s.beam((*R2(x,y,a,.8,v),z+1.65),(*R2(x,y,a,.55,v*2),z+2.1),.08,'#4a3a30',o) for v in(-.1,.1)]
    for x,y,a in((-13.5,15.5,.4),(-12,17,2),(13.5,6.5,1),(14.5,18.5,3)): goat(x,y,None,a)
    finish(s,p,10.5,70,38,8); return s,V
def thaw():
    s=Snow(54,'#9dbb6a'); s.area([(12,4),(27,-2),(38,8),(34,24),(19,24),(12,15)],'#5f9fc4',2); s.area([(-80,44),(-40,46),(-22,41),(-2,38.5),(14,36),(40,42),(80,40),(80,45),(40,47),(14,41),(-2,43.5),(-22,46),(-40,52),(-80,50)],'#5f9fc4',2); p=s.road([(-30,-32),(-13,-13),(4,1),(5,18),(-8,30),(-9,46),(5,58),(10,72),(0,98)],10.5,'#a09a90','#b7a58a',None,False,kw=.8)
    gk=s.gk; h,w=gk.shape; n=N2(9*s.R,3,h,w,4); n=n+.10*ss(60,110,np.arange(h)/s.R+s.Y0)[:,None]-.04*ss(20,0,np.arange(h)/s.R+s.Y0)[:,None]; sm=n>.53; lake=(gk==2)&(np.arange(h)[:,None]/s.R+s.Y0<30); ice=lake&(N2(5*s.R,8,h,w,2)>.47); m=sm&(gk==3)|sm&(gk==6); grass=~sm&(gk==6); s.g[grass]*=(.93+.14*N2(40,4,h,w,2)[grass])[:,None]; s.gk[grass]=3; s.g[m]=hexc('#f4f7fb'); s.g[ice]=hexc('#dcebf3')
    for q in(m,ice): e=cv2.morphologyEx(q.astype(np.uint8),cv2.MORPH_GRADIENT,np.ones((3,3),np.uint8))>0; s.gl[e]=.8; s.gl[gk==1]=0
    s.pile(0,0,2); k=4; d=cv2.distanceTransform(m[::k,::k].astype(np.uint8),cv2.DIST_L2,5)/5; s.hm=(np.minimum(d*.5,.8)*(.6+.8*N2(8,5,*d.shape,2))).astype(np.float32); s.old_marks(p,8); s.car(p,.32,ang=.6,off=.6); r=s.rng
    for x,y,a,b in((-4,22,2.4,1.6),(6,47,.8,2.2),(1,38-12,.4,1.2)): pass
    for i,(x,y,a,c) in enumerate(((-18,10,.4,'#b5462f'),(-22,27,-.2,None),(17,32,-.3,'#d9a441'),(-25,60,.2,None),(21,54,.2,'#5f87a0'),(-8,66,-.2,None),(24,70,-.2,None),(-20,80,.3,'#4f7f63'))): home(s,x,y,a,8+i%3,7,4.6+(i%2)*1.4,c,['#a8492f','#7a4a2f','#8a5a3a'][i%3],cover=.5,left=r.random()*.9,right=.2+r.random()*.5,smoke=i%2==0,shut='#3f7f63')
    # last strip of snow, and the one who won't give up
    for x,y,a in((-13.5,20,1.9),(26,80,.3)): man(s,x,y,'#d0432f','push',a); [s.beam((*R2(x,y,a,e,1.4),s.z(x,y)+.1),(*R2(x,y,a,e,-1.8),s.z(x,y)+.15),.17,'#2f6fa8') for e in(-.25,.25)]
    x,y=-11,-1; s.mound(x,y,1.6,.5); snowman(s,x,y,1.15,lean=.7); s.beam((x+1.8,y+1,0),(x+1.6,y+1.6,5.2),.14,'#8a6543'); s.cyl(x+1.4,y+1.8,4.9,2.3,1,'#e8a92c',.05,10); man(s,x-2,y-.6,None,'push',1.57); s.occ.append((x,y,3))
    for k in range(7): x,y=13.2+k%4*1.6,27+k//4*1.5; z=s.z(x,y); s.box(x,y,z+.3,1.4,.6,.15,.1,'#d0432f'); s.box(x,y+.3,z+.4,1.4,.1,1,.1,'#d0432f'); s.beam((x,y+.3,z+.4),(x,y+.3,z+2.6),.1,'#555555')
    s.occ.append((15,28,4)); P=[np.array(q,float) for q in((-33,0,9),(-29,40,12),(-24,96,16))]
    for a,b in zip(P[:-1],P[1:]): [s.beam(a+[e,0,0],b+[e,0,0],.12,'#39404c') for e in(-1.3,1.3)]
    for a in P: s.cyl(a[0],a[1],0,.4,a[2],'#6d7685',.3,8); s.beam(a-[1.9,0,0],a+[1.9,0,0],.4,'#6d7685')
    def cow(x,y,a): o=s.new(); z=s.z(x,y); c=['#a8693f','#f3ece0'][r.integers(2)]; s.box(x,y,z+.8,2.1,.9,1,a,c,oid=o); s.box(*R2(x,y,a,.2,0),z+.85,.7,.94,.97,a,'#6b4530' if c!='#a8693f' else '#f3ece0',oid=o); s.box(*R2(x,y,a,1.35,0),z+1.3,.7,.5,.6,a,c,oid=o); [s.box(*R2(x,y,a,u,v),z,.2,.2,.85,a,'#5a4030',oid=o) for u in(-.8,.8) for v in(-.3,.3)]; s.ball(*R2(x,y,a,1.1,0),z+1.1,.17,'#e0ae3a',1,6,PLAIN)
    for x,y,a in((13,54,.5),(11,62+0,2),(-14.5,52,.2),(-17,50.2,1),(-15,40-4,2.6),(28,36,.4)): s.clear(x,y,1) and cow(x,y,a)
    for x,y in((15,-6),(24,11),(30,14)): snowx=0
    for a,b in((13,0),(-12,14),(16,47),(1,66+0)): s.clear(a,b,.3) and (man(s,a,b,None,'stand'),s.beam((a+.5,b,s.z(a,b)+.2),(a-.2,b,s.z(a,b)+3),.14,'#d0432f'))
    s.scatter(190,lambda a,b:s.ball(a,b,s.z(a,b)+.25,.2+.1*r.random(),['#f2c94c','#ffffff','#b58ad0','#f2c94c','#e8739a'][r.integers(5)],1,6,PLAIN),r=.15,ks=(3,),x=(-34,34),y=(-12,80)); fence(s,[(13,38+10),(22,45),(34,48)]); fence(s,[(-12,56),(-20,50.5),(-32,52)]); s.clods(p,10.5,14)
    s.scatter(26,lambda a,b:(pine(s,a,b,1.8+r.random()*1.4,0,'#3f7a55',.22),s.occ.pop()),r=2,ks=(3,6),x=(-50,50),y=(-12,120)); s.scatter(16,lambda a,b:(s.tree(a,b,1.6+r.random()*.6,'#a5cf6a'),s.occ.pop()),r=1.8,ks=(3,)); return s,V
def blackout():
    s=Snow(55); p=road(s,[(30,-34),(13,-14),(-4,0),(-6,17),(8,29),(9,44),(-5,57),(-11,72),(-2,100)],10.5); s.area([(-32,24),(-19,19),(-10,27),(-9,40),(-20,46),(-33,42)],'#dfe0e6',4,line=False); s.pile(2.3,1.,.45); s.old_marks(p,14); s.car(p,.3,ang=-.62,off=-.6); r=s.rng; N=s.normals(p); x,y,a=s.carpos
    for d in(5,9,14): s.lamps.append((x+math.cos(a)*d,y+math.sin(a)*d,1.2,hexc('#fff0c8')*.5,5+d*.35))
    for i,(x,y,a,c) in enumerate(((-18,8,.3,'#b5462f'),(-29,16,.2,None),(18,12,-.3,None),(22,26,.25,'#d9a441'),(-6.5+-9,50,.2,None),(21,42,-.1,'#5f87a0'),(-27,53,.2,'#4f7f63'),(9,60,-.2,'#b5462f'),(-24,70,.3,None),(20,70,.1,None),(6,82,0,None),(20,-3,.1,'#5f87a0'))):
        z=home(s,x,y,a,8+i%3,7,4.6+(i%2)*1.4,c,win='#39466e'); u=(-1 if i%2 else 1)*2.2; q=R2(x,y,a,u,-3.9); s.box(*q,z+1,.5,.3,.7,a,'#ffd27a',emi=1); s.lamps.append((*R2(x,y,a,u,-4.8),z+1.4,hexc('#ffb050'),5))
    church(s,-21,90,.1)
    # lanterns over the road and round the square
    for at in(.2,.36,.47,.6,.7):
        i=int(len(p)*at); A,B=p[i]+N[i]*7.8,p[i]-N[i]*7.8; [s.beam((*q,0),(*q,6.4),.2,'#6b4a35') for q in(A,B)]; s.occ+=[(*A,.8),(*B,.8)]; pr=None
        for k in range(8):
            t=k/7; q=np.r_[A+(B-A)*t,6.4-1.2*4*t*(1-t)]; pr is not None and s.beam(pr,q,.07,'#444444'); pr=q
            if 0<k<7: s.ball(q[0],q[1],q[2]-.5,.42,['#ffcf6a','#ff9a4a','#ffe39a'][k%3],1.2,8,GLOW,emi=1); k%2 and s.lamps.append((q[0],q[1],q[2]-.8,hexc('#ffb454'),6.5))
    for x,y in((-21,33),(13.6,36),(-12.8,20),(14.5,-11+0)):
        s.cyl(x,y,s.z(x,y),.7,1.2,'#5a4a42',n=10); s.ball(x,y,s.z(x,y)+1.5,.6,'#ff9a3a',1.4,8,GLOW,emi=1); s.ball(x,y,s.z(x,y)+2.1,.35,'#ffe07a',1.6,7,GLOW,emi=1); s.lamps.append((x,y,s.z(x,y)+2.2,hexc('#ff9a3c'),12)); s.occ.append((x,y,2)); [man(s,x+2*math.cos(t),y+2*math.sin(t),None,'stand',t+1.57+3.14) for t in np.arange(.3,6.2,1.15)]
    for x,y in((-13,29),(-16,38),(-26,30),(-24,37),(-28,36),(13.5,20),(-13,3),(14.5,50),(2.5,64-15+18)): s.clear(x,y,.2) and man(s,x,y,None,'wave' if r.random()<.4 else 'stand',r.random()*6,light=True)
    # the line that came down, and the ones who try to mend it
    for k,(x,y,l) in enumerate(((31,-6,0),(15.2,24,0),(14.4,34.5,.9),(15.5,56,0))): s.beam((x,y,-.2),(x+l*5,y+l*1.5,8*(1-l*.45)),.32,'#5a4638'); s.beam((x+l*5-1.1,y+l*1.5,7.4*(1-l*.45)),(x+l*5+1.1,y+l*1.5,7.4*(1-l*.45)+l),.2,'#5a4638'); s.occ.append((x,y,1))
    s.beam((15.2,24,7.4),(18.9,35.9,4.3),.09,'#222222'); s.beam((15.5,56,7.4),(13.2,40,.4),.09,'#222222'); s.ball(13.2,40,.5,.4,'#fff6c0',1,7,GLOW,emi=1); s.van(16,31,1.4,'#e8a92c',5,2,2); s.beam((16,31,2.4),(17.5,34.8,6),.3,'#b5462f'); man(s,17.5,34.6,'#e0762c','push',0,z=6)
    finish(s,p,10.5,60,44,7); return s,dict(V,night=0,sun=(-.5,-.6,.55))
def giant():
    s=Snow(56); p=road(s,[(-31,-32),(-15,-15),(4,-5),(16,6),(19,23),(12,38),(-3,46),(-14,57),(-10,74),(8,92)],11); s.area([(-13,10),(-2,5),(9,12),(11,24),(3,33),(-10,32),(-16,22)],'#e9edf3',4,line=False); s.pile(1.5,.5,.54); s.old_marks(p,16); s.car(p,.27,ang=.55,off=.6); r=s.rng; gx,gy=-2.5,21
    o=s.new(); s.ball(gx,gy,6.2,8.2,SN,.88,28,PLAIN,o); s.ball(gx+.3,gy,16.6,5.8,SN,.9,26,PLAIN,o); s.ball(gx+.6,gy-.2,24.2,4.1,SN,.95,24,PLAIN,o); s.occ.append((gx,gy,10))
    for h,dy in((14.5,-5.45),(17,-5.8),(19.3,-5.1)): s.ball(gx+.3,gy+dy,h,.62,'#2c2c33',1,10,PLAIN)
    for e in(-1,1): s.ball(gx+.6+e*1.5,gy-3.75,25.3,.5,'#2c2c33',1,10,PLAIN)
    for k in range(5): s.ball(gx+.6+(k-2)*.8,gy-3.85,22.7+abs(k-2)*.28,.26,'#2c2c33',1,8,PLAIN)
    n0=np.array([gx+.6,gy-3.9,24.1]); D=np.array([.25,-1,-.1]); D/=np.linalg.norm(D); s.new()
    for k in range(7): s.beam(n0+D*k*.75,n0+D*(k+1)*.75,1.35*(1-k/7.6),'#e8892c',s.oid)
    for k in range(26): t=k/26*6.283; t1=(k+1)/26*6.283; f=lambda u:np.array([gx+.5+4.4*math.cos(u),gy-.1+4.4*math.sin(u),20.7+.25*math.sin(u*2)]); s.beam(f(t),f(t1),1.5,['#d0432f','#e8a92c','#2f6fa8','#3f8a5e'][k//2%4])
    q=np.array([gx+4.2,gy-2.6,20.3]); pr=q
    for k in range(9): nx=pr+np.array([.75-.05*k,-.5,-1.9]) if k<7 else pr+np.array([2.2,-1.2,-1.2]); nx[2]=max(nx[2],.5); s.beam(pr,nx,1.5,['#d0432f','#e8a92c','#2f6fa8','#3f8a5e'][k%4]); pr=nx
    # scaffolding and ladders
    for x0 in(-14.6,):
        for i in range(3):
            for j in range(2): x,y=x0+i*2.2,gy-2+j*3; s.beam((x,y,0),(x,y,19),.2,'#8a6543')
        for z in(5,10,15): s.box(x0+2.2,gy-.5,z,5,3.4,.25,0,'#c98a52',topk=PLANK); man(s,x0+1.5+r.random()*2,gy-1,None,'push',-1.57+3.14,z=z+.25)
        for k in range(3): s.beam((x0+k%2*4.4,gy-2,k*5),(x0+(k+1)%2*4.4,gy-2,k*5+5),.2,'#8a6543')
    [s.beam((gx+9.5+e,gy-9,0),(gx+4+e,gy-4.6,17),.18,'#c98a52') for e in(-.4,.4)]; [s.beam((gx+9.1-5.5*t,gy-9+4.4*t,17*t),(gx+9.9-5.5*t,gy-9+4.4*t,17*t),.13,'#c98a52') for t in np.arange(.05,1,.07)]; man(s,gx+6.6,gy-7,'#2f6fa8','push',.6,z=7.6)
    for e,A in((-1,(-15.5,26.5,23)),(1,(12.8,27.5,22.5))): a=np.array([gx+.3+e*5.2,gy,17.5]); b=np.array(A,float); s.beam(a,b,.75,'#6b4a35'); s.beam(b,b+[e*1.6,0,2],.4,'#6b4a35'); s.beam(b,b+[e*2,0,-.4],.4,'#6b4a35')
    # crane with the hat
    cx,cy=9.6,36; s.van(cx,cy-2.6,.4,'#e8a92c',6,2.6,2); T=np.array([6,30,38.]); B_=np.array([cx,cy-2.6,2.5]); d=T-B_; [s.beam(B_+[u,v,0],T+[u*.4,v*.4,0],.24,'#e8a92c') for u in(-.6,.6) for v in(-.6,.6)]; [s.beam(B_+d*t+[-.5,-.5,0],B_+d*(t+.06)+[.5,.5,0],.14,'#e8a92c') for t in np.arange(0,.94,.06)]; H0=np.array([gx+2.4,gy+.3,31]); s.beam(T,[H0[0],H0[1],37.5],.16,'#333333'); s.beam([H0[0],H0[1],37.5],H0+[0,0,4.5],.1,'#333333'); s.cyl(*H0,4.6,.5,'#3a3a44',n=22); s.cyl(*(H0+[0,0,.4]),3,4.4,'#3a3a44',n=22); s.cyl(*(H0+[0,0,.5]),3.08,1,'#d0432f',n=22)
    # everyone brings snow; their own roofs are bare
    for i,(x,y,a,c) in enumerate(((-27,3,.3,'#b5462f'),(-27,18,.1,None),(-26,33,-.2,'#d9a441'),(29.5,11,-.2,None),(30,26,.1,'#5f87a0'),(22,46,.3,None),(8,56,-.2,'#4f7f63'),(-26,52,.2,None),(22,62,.2,'#b5462f'),(-1,70,.1,None),(-25,70,.3,'#5f87a0'),(20,80,.1,None),(16,-12,.2,None))): home(s,x,y,a,8+i%3,7,4.6+(i%2)*1.4,c,['#a8492f','#7a4a2f','#5f6f85'][i%3],cover=.35,left=r.random()*.6,right=r.random()*.5); i%2==0 and man(s,x-1,y-.5,None,'shovel',a,z=s.z(x,y)*.4+4.6+(i%2)*1.4+3.4)
    for x,y,a in((-13.5,7.5,-.4),(4.5,5.5,1.4),(-15,33,.6)): man(s,x,y,None,'push',a); q=R2(x,y,a,0,-2.2); s.ball(*q,s.z(*q)+.8,1.1,SN,.95,12,PLAIN)
    for k in range(11): x,y=gx+10.8*math.cos(k*.57+3.4)+r.normal(0,.4),gy-1+11*math.sin(k*.57+3.4)+r.normal(0,.4); s.clear(x,y,-1.5) and s.k_at(x,y)!=1 and man(s,x,y,None,['shovel','cheer','wave','stand'][k%4],r.random()*6)
    i=int(len(p)*.52); d=p[i+2]-p[i-2]; a=math.atan2(d[1],d[0]); x,y=p[i]+s.normals(p)[i]*2.5; X=lambda u,v:R2(x,y,a,u,v); s.box(x,y,.7,7.5,2.5,.5,a,'#6b4a35'); s.box(*X(5.2,0),.6,2.2,2.3,2.4,a,'#b5462f'); s.box(*X(6,0),1.8,.8,2.1,.9,a,'#35495e'); [s.box(*X(u,v),0,1,.35,1,a,'#2c2c33') for u in(-2.5,-1.2,5) for v in(-1.1,1.1)]; s.ball(*X(-.5,0),2.2,1.7,SN,.8,12,PLAIN); s.ball(*X(-2.1,.1),2,1.2,SN,.8,12,PLAIN); s.ball(*X(1.4,0),2,1.3,SN,.8,12,PLAIN)
    [snowman(s,x,y,f,lean=l) for x,y,f,l in((-11.5,38,.9,.3),(-13.5,39.5,.7,-.5),(24.5,36,1,.2))]; finish(s,p,11,50,38,6); return s,dict(V,cam=(-1,27))
def sea():
    s=Snow(57); s.area([(-80,-40),(10,-40),(12,-12),(22,6),(18,24),(27,42),(20,60),(27,80),(24,170),(-80,170)],'#cfe3ee',2); ic=s.gk==2
    p=s.road([(30,-34),(14,-14),(-3,-1),(-7,16),(6,28),(9,43),(-5,56),(-11,71),(0,86),(8,110)],11,'#93b4c8',None,None,False); s.gl*=0; h,w=s.gk.shape; r=s.rng
    s.g[ic]*=(.96+.08*N2(7*s.R,3,h,w,3)[ic])[:,None]; m=ic&(N2(6*s.R,6,h,w,3)>.66)&(s.gk!=1); s.g[m]=hexc('#f3f7fa')
    for _ in range(34):
        x,y=r.uniform(-38,14),r.uniform(-14,105); a=r.random()*6.3; q=[(x,y)]
        for k in range(r.integers(3,8)): a+=r.normal(0,.55); L=r.uniform(2,5); q.append((q[-1][0]+L*math.cos(a),q[-1][1]+L*math.sin(a)))
        s.stroke(s.gl,np.array(q),.13,.65); j=r.integers(len(q)); b=a+1.2; s.stroke(s.gl,np.array([q[j],(q[j][0]+4*math.cos(b),q[j][1]+4*math.sin(b))]),.1,.5)
    s.gl[~ic]=0; s.pile(0,.9,.5); d=cv2.distanceTransform((~ic[::4,::4]).astype(np.uint8),cv2.DIST_L2,5)/5; gg=s.gk[::4,::4]; s.hm=np.where(gg==6,(ss(0,3.5,d)*1.5+.9*(N2(22,8,*d.shape,3)-.3)*ss(.5,3,d)),0).clip(0).astype(np.float32); e=cv2.distanceTransform((gg!=1).astype(np.uint8),cv2.DIST_L2,5)/5; nn=N2(30,9,*d.shape,2); s.hm+=(np.clip(nn*2.6-1.15,0,.9)*ss(.1,1,e)*(1-ss(1.2,2.6,e))*(gg!=1)).astype(np.float32); s.old_marks(p,20); s.car(p,.3,ang=-.62,off=-.6); N=s.normals(p); i=0
    while i<len(p): # birch twigs show where the road is
        for e_ in(-1,1): q=p[i]+N[i]*e_*(6.6+r.normal(0,.25)); o=s.new(); z=s.z(*q); s.beam((*q,z),(q[0]+r.normal(0,.25),q[1],z+2.2),.12,'#6b4a35',o); [s.beam((*q,z+1+.35*k),(q[0]+r.normal(0,.6),q[1]+r.normal(0,.4),z+1.7+.35*k),.07,'#6b4a35',o) for k in range(4)]
        i+=r.integers(15,24)
    def boat(x,y,a,L,c,cab,tilt=.12):
        s.occ.append((x,y,L*.45)); X=lambda u,v:R2(x,y,a,u*L,v*L); prism(s,[X(u,v) for u,v in((-.5,-.15),(.12,-.19),(.36,-.11),(.52,0),(.36,.11),(.12,.19),(-.5,.15))],-.2,L*.2,c,'#b98a5a',taper=1.1); prism(s,[X(u,v) for u,v in((-.5,-.16),(.12,-.205),(.37,-.12),(.55,0),(.37,.12),(.12,.205),(-.5,.16))],L*.19,.3,'#ffffff','#d9b98a',taper=1.02); s.box(*X(-.22,0),L*.2,L*.28,L*.2,L*.2,a,cab,kind=WIN,par=(1.1,1.6),col2='#35495e'); s.box(*X(-.22,0),L*.4,L*.3,L*.23,.35,a,SN); s.beam((*X(.05,0),L*.2),(*X(.05,tilt),L*.95),.18,'#6b4a35'); s.beam((*X(.05,tilt*.3),L*.45),(*X(-.35,0),L*.7),.13,'#6b4a35'); s.box(*X(.2,0),L*.2+.3,L*.25,L*.16,.25,a,SN)
        for k in range(9): t=k*.7; q=X(.6*math.cos(t),.3*math.sin(t)); s.box(*q,-.15,1.1+r.random(),.8+r.random()*.5,.35+r.random()*.4,r.random()*3,'#e4f0f6')
    for q in((-19,3,.9,10,'#b5462f','#f3ead2',.2),(-21,40,-.4,12,'#2f6fa8','#ffffff',-.18),(13.5,17,2.2,8,'#3f8a5e','#f3ead2',.15),(-25,68,.5,9,'#e8a92c','#ffffff',.2),(11.5,62,1.2,8,'#b5462f','#ffffff',.1)): boat(*q)
    # huts of those who fish through the ice
    for i,(x,y) in enumerate(((-14,22),(-18.5,24),(-15.5,28.5),(-22,29),(-27,22),(-16,52),(-21,55),(-29,50),(1.5,66),(6,70),(3,75),(-28,12))):
        if not s.clear(x,y,1.2): continue
        c=COAT[i%7]; a=r.normal(0,.4); s.box(x,y,0,2.5,2.5,2.4,a,c,kind=CORR); s.gable(x,y,2.4,2.5,2.5,1,a,'#6b4a35',c,.25); snowroof(s,x,y,2.4,2.5,2.5,1,a,.25,.9,.3); s.box(*R2(x,y,a,0,-1.3),0,.9,.1,1.8,a,'#f3ead2'); s.cyl(*R2(x,y,a,.7,.5),3,.14,1.2,'#444444',n=6); s.smoke+=[(x+.5+k*.25,y+.5+k*.3,4.4+k*.7,.25+k*.15,.7-k*.15) for k in range(3)]; s.occ.append((x,y,2))
        q=R2(x,y,a,1.6,-3); s.cyl(*q,0,.5,.04,'#2f5f7c',n=10); man(s,q[0]+.2,q[1]+1,None,'push',0); s.beam((q[0],q[1]+.2,1.4),(q[0],q[1],.1),.05,'#333333')
    # the harbour
    for i,(x,y,a,c) in enumerate(((27.5,3,-1.45,'#b5462f'),(26.5,15,-1.7,'#b5462f'),(27,29,-1.4,'#d9a441'),(33,40,-1.5,'#b5462f'),(27,53,-1.6,'#f3ead2'),(28,68,-1.5,'#5f87a0'),(33,80,-1.4,'#b5462f'),(38,12,-1.5,None),(39,27,-1.5,'#f3ead2'),(38,56,-1.5,None))): home(s,x,y,a,8,6.5,4.4+(i%2)*1.3,c,balc=False,smoke=i%2==0)
    for y,x0 in((9.5,22),(35,24),(47,24.5)): s.box(x0-4,y,.9,9,2,.25,0,'#b98a5a',topk=PLANK); [s.beam((x0-8+k*2.6,y+v,-.2),(x0-8+k*2.6,y+v,2),.28,'#7a5a40') for k in range(4) for v in(-1,1)]
    x,y=-27,92; s.ball(x,y,0,5,'#8f8b86',.4,12,PLAIN); s.cyl(x,y,1,2.3,14,'#f5f1e8',1.6,16); [s.cyl(x,y,z,2.3-.05*z+.06,2.6,'#d0432f',2.17-.05*z,16) for z in(4,9)]; s.cyl(x,y,15,2.2,.4,'#444444',n=14); s.cyl(x,y,15.4,1.2,2,'#ffe9a0',n=10); s.cyl(x,y,17.4,1.7,1.5,'#d0432f',.05,12)
    for x,y in((1,8),(3,10),(5.5,7),(2.5,4),(-28,36),(-13,8+1),(10,33-30)): s.clear(x,y,.3) and man(s,x,y,None,'wave',r.random()*6)
    for x,y in((-29,60),(-31,62),(-27.5,59)): o=s.new(); s.ball(x,y,.4,.75,'#8f939c',.55,9,PLAIN,o); s.ball(x+.7,y-.2,.75,.35,'#8f939c',.9,8,PLAIN,o)
    s.scatter(24,lambda x,y:(pine(s,x,y,1.9+r.random()*1.3),s.occ.pop()),r=2,ks=(6,),x=(22,60),y=(-14,120)); return s,V
def moving():
    s=Snow(58); p=road(s,[(28,-34),(13,-15),(-5,-3),(-9,13),(3,26),(11,40),(1,54),(-10,66),(-6,84),(10,108)],12.5); r=s.rng; N=s.normals(p)
    hole=[(-22,20,.2,9,8),(21,14,-.2,9,7.5),(-18,40,.1,10,8),(24,56,.15,9,8)]
    for x,y,a,w,d in hole: s.area([R2(x,y,a,u*(w/2+1.2),v*(d/2+1.2)) for u,v in((-1,-1),(1,-1),(1,1),(-1,1))],'#a58e78',5,False)
    s.pile(1.9,.7,.5); s.hm*=1-cv2.GaussianBlur((s.gk[::4,::4]==5).astype(np.float32),(0,0),3); s.old_marks(p,18); s.car(p,.3,ang=-.6,off=-.8)
    for x,y,a,w,d in hole:
        s.occ.append((x,y,6)); X=lambda u,v:R2(x,y,a,u,v)
        for u,v,W,D in((0,-d/2,w,.5),(0,d/2,w,.5),(-w/2,0,.5,d),(w/2,0,.5,d),(0,0,.4,d)): s.box(*X(u,v),-.2,W,D,1,a,'#b5b0a8',kind=STONE)
        [s.box(*X(w*.25,-d/2-.4-k*.5),-.1,1.8,.5,.9-k*.28,a,'#c9c4bb') for k in range(3)]; s.box(*X(-w*.25,0),-.1,2,1.1,.8,a,'#ffffff'); s.box(*X(-w*.25,0),.6,1.7,.8,.12,a,'#bcd9ea'); s.box(*X(w*.3,d*.25),-.2,1,1,3.6,a,'#a8604a',kind=BRICK)
    def lorry(i,off,load,back=False):
        d=p[min(i+3,len(p)-1)]-p[i-3]; a=math.atan2(d[1],d[0])+math.pi; x,y=p[i]+N[i]*off; X=lambda u,v:R2(x,y,a,u,v); s.occ.append((x,y,8)); s.box(x,y,1,13,5.2,.55,a,'#e8a92c'); [s.box(*X(u,v),0,.95,.5,.95,a,'#2c2c33') for u in np.arange(-5.6,5.7,1.25) for v in(-2.2,2.2)]; s.box(*X(9.2,0),.5,3.2,2.8,1.3,a,'#d0432f'); s.box(*X(9.9,0),1.6,1.7,2.7,2,a,'#d0432f'); s.box(*X(10.6,0),2.3,.5,2.4,1,a,'#35495e'); s.box(*X(9.9,0),3.6,1.6,2.5,.25,a,SN); s.beam((*X(6.4,0),1.3),(*X(7.8,0),1.2),.5,'#444444'); load(x,y,a-math.pi); return X,a
    def cottage(c,roof,g=False):
        def f(x,y,a):
            home(s,x,y,a,9.5,6.6,4.6,c,roof,3.2,z=1.55,stone=False,cover=.9,shut='#3f7f63',win='#ffe09a',balc=False); q=R2(x,y,a,0,-4.0); s.box(*q,1.5,8,1.5,.2,a,'#8a6543'); [s.box(*R2(x,y,a,u,-4.6),1.7,.15,.15,1.9,a,'#8a6543') for u in(-3.8,0,3.8)]
            if g: q=R2(x,y,a,2.4,-4); s.box(*q,1.7,.9,.8,.5,a,'#8a4f93'); man(s,*q,'#8a4f93','wave',a,1.2,1.9,'#ffffff'); s.box(*R2(x,y,a,-2.4,-4),1.7,.9,.5,.5,a,'#b5462f'); s.ball(*R2(x,y,a,-2.4,-4),2.5,.45,'#3f8a5e',1,8,LEAF)
        return f
    def chapel(x,y,a):
        s.box(x,y,1.55,11,5.2,5,a,'#f0e6d2',kind=WIN,par=(2.6,4),col2='#6f8fae'); s.gable(x,y,6.55,11,5.2,3.6,a,'#8a4a3a','#f0e6d2',.5); snowroof(s,x,y,6.55,11,5.2,3.6,a,.5,.7); q=R2(x,y,a,4.4,0); s.box(*q,1.55,3,3,10.5,a,'#f0e6d2',kind=WIN,par=(2.8,4),col2='#5d6b7a'); s.cyl(*q,12,2.4,5.5,'#3f7f72',.03,4); o=s.new(); [s.beam((*R2(x,y,a,u,v*2.9),1.6),(*R2(x,y,a,u*.8,v*.4),9.9),.12,'#e8a92c') for u in(-4,0) for v in(-1,1)]
    lorry(int(len(p)*.53),2.0,cottage('#b5462f','#7a4a2f',True)); lorry(int(len(p)*.74),-2.0,chapel)
    # still standing, waiting for their turn
    for i,(x,y,a,c) in enumerate(((-25,4,.2,'#d9a441'),(23,29,-.2,None),(-25,55,.2,'#5f87a0'),(24,73,.1,None),(-25,78,-.1,'#4f7f63'),(22,-2,.1,'#b5462f'))):
        z=home(s,x,y,a,8.5,7,4.8+(i%2)*1.2,c)
        if i%2==0: [s.box(*R2(x,y,a,u,-4.6),z,.6,.6,1.4,a,'#8a6543',kind=PLANK) for u in(-4,4)]; [s.beam((*R2(x,y,a,u,v),z+.8),(*R2(x,y,a,u*1.0,v*1.5),z+.1),.3,'#e8a92c') for u in(-3,3) for v in(-4,4)]
    # things carried by hand
    for x,y,a,c in((-14.5,6,.5,'#8a4f93'),(13.2,22,1.3,'#3f8a5e')): s.b(x,y,1.1,3,1.1,.5,a,c); s.b(*R2(x,y,a,0,.5),1.1,3,.3,1.2,a,c); [man(s,*R2(x,y,a,e,0),None,'push',a+(1.57 if e<0 else -1.57)) for e in(-2.3,2.3)]
    x,y=14.5,9; s.b(x,y,.2,2.2,1,1.4,.3,'#4a3028'); man(s,x-2,y-.4,None,'push',1.57); s.b(x+3,y-3,0,1.4,1.4,1.2,.5,'#c98a52',kind=PLANK); s.b(x+3.2,y-2.9,1.2,.9,.9,.8,.2,'#c98a52',kind=PLANK); s.b(x+1.4,y-4,0,1.1,1.1,1,.1,'#c98a52',kind=PLANK)
    for x,y in((-15,24),(-12.6,33),(15.4,44),(-15.4,12),(12.5,55+5),(-2,42.5)): s.clear(x,y,.2) and man(s,x,y,'#e0762c','wave' if r.random()<.5 else 'stand',r.random()*6,hat='#e8c92c')
    # crane with a garden shed, the mine behind it all
    x,y=-15,49; s.van(x,y,.3,'#e8a92c',6,2.6,2); T=np.array([-21,40.5,20.]); B_=np.array([x,y,2.5]); [s.beam(B_+[u,v,0],T+[u*.4,v*.4,0],.24,'#e8a92c') for u in(-.5,.5) for v in(-.5,.5)]; s.beam(T,T-[0,0,6],.1,'#333333'); s.box(T[0],T[1],10.5,3,2.6,2.2,.3,'#c98a52',kind=CORR); s.gable(T[0],T[1],12.7,3,2.6,1.1,.3,'#7a4a2f','#c98a52',.2)
    x,y=24,96; o=s.new(); [s.beam((x+u*5,y+v*5,0),(x+u*1.6,y+v*1.6,26),.7,'#8a4a3a',o) for u in(-1,1) for v in(-1,1)]; [s.beam((x-f*5,y-f*5,z),(x+f*5,y-f*5,z),.4,'#8a4a3a',o) for f,z in((.8,7),(.6,14),(.45,20))]; s.box(x,y,25,5,4,4,0,'#b5462f',SN); s.mound(x-16,y+4,8,7); s.occ.append((x,y,7))
    for k in range(5): q=p[int(len(p)*.40)+k*9]-N[int(len(p)*.40)+k*9]*8.6; s.cyl(*q,s.z(*q),.35,.9,'#e0762c',.05,8)
    fence(s,[(-16,15),(-27,13),(-29,24)],broken=.4); finish(s,p,12.5,60,40,8); return s,V
