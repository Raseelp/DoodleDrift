from kit import *
def port():
    s=Scene('#8d9099',4,seed=3); s.area([(17.5,-30),(80,-30),(80,170),(17.5,170)],'#3f6f9a',2,False)
    p=s.road([(-26,-34),(-12,-12),(6,6),(3,24),(-12,38),(-8,56),(6,70),(0,92),(-20,120)],col='#5f6570',kerb='#a7a9ae',dash='#ffd23f'); s.old_marks(p,12)
    s.road([(-12,38),(-30,44),(-60,46)],10,'#5f6570','#a7a9ae'); s.stroke(s.gp,np.array([(15.6,-30),(15.6,130)]),.3,1); s.stroke(s.gl,np.array([(13.4,-30),(13.4,130)]),.14,1); s.stroke(s.gl,np.array([(8.6,44),(8.6,66)]),.12,1)
    s.car(p,.285,ang=.62,off=.6); C=['#c2483c','#2f6f9f','#e0a53a','#3f8a6a','#d8d4c8','#8c4f7d']
    h=[(21,-14),(34,-14),(34,66),(31,76),(27.5,82),(24,76),(21,66)]; prism(s,h,-.2,4.6,'#9c3b34','#8f8a80'); prism(s,h,3.6,1,'#23262e','#a39c8f',taper=1.02)
    for y in range(14,66,8):
        for x in(23,26.2,29.4,32.4):
            for k in range(s.rng.integers(1,4)): s.box(x,y,4.6+k*2.8,2.9,7,2.7,0,C[s.rng.integers(6)],kind=CORR)
    s.box(27.5,-2,1.6,11,9,15,0,'#e9e6dc',kind=WIN,par=(1.6,2.8),col2='#33475c'); s.box(27.5,-2,13.6,13,6,5.6,0,'#e9e6dc',kind=WIN,par=(1.2,2.4),col2='#33475c'); s.cyl(27.5,-6,16,1.6,6,'#c2483c',top='#222222')
    G='#e8a52c'
    for y,ar,bx in((47,17,24),(84,19,27)):
        o=s.new()
        for x in(8.6,15.6):
            for d in(0,10): s.beam((x,y+d,0),(x,y+d,ar),.75,G,o)
            s.beam((x,y,ar*.45),(x,y+10,ar*.45),.6,G,o); s.beam((x,y,ar*.45),(x,y+10,ar),.35,G,o)
        for d in(0,10): s.beam((8.6,y+d,ar),(15.6,y+d,ar),.6,G,o); s.beam((8.6,y+d,ar*.45),(15.6,y+d,ar),.3,G,o)
        for d in(3.4,6.6): s.beam((-1,y+d,ar+.5),(37,y+d,ar+.5),.7,G,o)
        for x in range(0,37,3): s.beam((x,y+3.4,ar+.5),(x,y+6.6,ar+.5),.3,G,o)
        s.beam((14,y+5,ar),(14,y+5,ar+8),.6,G,o); s.beam((14,y+5,ar+8),(35,y+5,ar+.6),.25,G,o); s.beam((14,y+5,ar+8),(0,y+5,ar+.6),.25,G,o)
        s.box(4,y+5,ar+.8,5,4,2.6,0,'#d8d4c8'); s.box(bx,y+5,ar-1.6,1.8,2,1.8,0,'#e9e6dc')
        for e in(-1,1): s.beam((bx+e,y+5,ar),(bx+e,y+5,ar-5),.1,'#333333')
        s.box(bx,y+5,ar-7.8,7,2.9,2.7,0,'#c2483c',kind=CORR)
        for x in(2,12,22,34): s.lamps.append((x,y+5,ar-1,hexc('#ffd98a'),9)); s.ball(x,y+3,ar-.2,.4,'#ffe3a0',1,6,GLOW,emi=1)
    for x,y,a,n in((-22,14,0,3),(-22,17.2,0,4),(-22,20.4,0,2),(-14.4,17.2,0,2),(-14.4,20.4,0,3),(-30,15.5,0,4),(-30,19,0,3),(-29,30,0,2),(-21.5,31,0,3),(-21.5,27.8,0,1),(12.4,27,1.57,2),(12.4,35,1.57,3),(-24,60,0,3),(-24,63.2,0,4),(-24,66.4,0,3),(-32,60,0,2),(-32,63.2,0,3),(-16.4,66.4,0,1),(-17,82,0,3),(-17,85.2,0,2),(-25,83,0,4),(-34,76,0,3),(-22,-3,0,2),(-30,-2,0,3)): s.cont(x,y,n,a,C)
    s.van(14.3,11,1.57,'#2f6f9f',7,2.3,2.5,'#e9e6dc'); s.van(-30,44.5,.05,'#e0a53a',8,2.5,2.5,'#c2483c'); s.van(-11.5,10.5,.3,'#e0a53a',3,1.6,1.8)
    for x,y,ax in((-9.5,24,2),(13.4,19,-2.5),(-19,50.5,2.5),(6,57,-2),(-17.5,56,1.5),(-34,38,2),(7.5,-7,-2),(-20,6,2),(-27,24.5,2),(13.6,72,-2.5),(-14,91,2)): s.lamp(x,y,8,r=14,arm=(ax,0))
    for x,y in((13,1),(13.2,3),(12,41.5),(-17,61),(-18,59)): s.person(x,y)
    for y in range(-10,110,8): s.cyl(16.7,y,0,.4,.8,'#e0a53a',n=8)
    x,y,a=s.carpos
    for d in(5,9,14): s.lamps.append((x+math.cos(a)*d,y+math.sin(a)*d,1.2,hexc('#fff0c8')*.34,5+d*.35))
    return s,dict(night=1,cam=(7,28),yaw=7,sun=(-.5,-.5,.8))
def western():
    s=Scene('#d9b98a',5,seed=5); wd='#8a6543'
    p=s.road([(30,-34),(14,-12),(-5,4),(-3,22),(12,36),(8,56),(-8,68),(-6,90),(10,120)],12,col='#c79a68',kerb=None,dash=None,edge=False); s.old_marks(p,16); s.car(p,.29,ang=-.62,off=-.6)
    cols=['#b3472f','#c9a06a','#8d9a86','#d8c7a0','#a3583a','#7f8b94']
    def front(x,y,a,w,h,c,k):
        s.occ.append((x,y,w*.6)); o=s.new(); X=lambda u,v:R2(x,y,a,u,v); s.box(*X(0,0),0,w,.35,h,a,c,kind=PLANK,oid=o)
        if k%3==0: s.box(*X(0,0),h,w*.6,.35,1.6,a,c,kind=PLANK,oid=o)
        elif k%3==1: s.box(*X(0,0),h,w*.75,.35,1.1,a,c,oid=o,kind=PLANK); s.box(*X(0,0),h+1.1,w*.4,.35,1.1,a,c,oid=o,kind=PLANK)
        else: s.box(*X(0,0),h,w*1.04,.6,.5,a,'#efe3c8')
        s.box(*X(0,-.25),h-1.6,w*.7,.25,1.1,a,'#efe3c8')
        for u in(-w*.28,w*.28): s.box(*X(u,-.22),h*.48,1.2,.2,1.7,a,'#4b4a4a'); s.box(*X(u,-.22),.9,1.5,.2,1.7,a,'#4b4a4a')
        s.box(*X(0,-.25),0,1.5,.25,2.6,a,'#5b3a28'); s.box(*X(0,-1.5),2.9,w,2.7,.2,a,'#a8835a'); s.box(*X(0,-1.4),0,w,2.6,.25,a,'#b98f62',topk=PLANK)
        for u in(-w/2+.2,-w/6,w/6,w/2-.2): s.box(*X(u,-2.7),0,.2,.2,2.9,a,'#7d5a3c')
        for u in(-w*.35,0,w*.35): A=X(u,.2);Q=X(u,4.2); s.beam((*A,h*.8),(*Q,0),.26,wd); s.beam((*A,.3),(*Q,.2),.22,wd); s.box(*Q,0,.9,.7,.6,a,'#d8c7a0')
        M=X(-w*.35,2.4);N=X(w*.35,2.4); s.beam((*M,h*.42),(*N,h*.42),.2,wd)
    for k,(x,y,w,h) in enumerate(((-17,13,9,7.5),(-15.5,24.5,8,9),(-9,36,9,7),(9.5,10.5,9,8),(13.5,21,8,6.5),(24.5,31,9,8.5),(23,43,9,7),(-5.5,50,9,8),(-20.5,62,8,7),(5.5,72,8,8.5))):
        j=np.argmin(np.hypot(p[:,0]-x,p[:,1]-y)); d=p[j]-np.array([x,y]); front(x,y,math.atan2(d[1],d[0])+math.pi/2,w,h,cols[k%6],k)
    for x,y,w,d,c in((30,78,24,16,'#d8c7a0'),(-27,86,22,16,'#b3472f')): s.house(x,y,w,d,10,.08,c,'#8f8a80',3.5,kind=CORR,rk=CORR,chim=False,door=None); s.box(x,y-d/2-.1,0,7,.4,7.5,.08,'#5a5b5e',kind=CORR)
    x,y=-27,44; o=s.new()
    for a in(.78,2.35,3.92,5.49): s.beam((x+3.2*math.cos(a),y+3.2*math.sin(a),0),(x+2.2*math.cos(a),y+2.2*math.sin(a),9),.4,'#7d5a3c',o)
    s.cyl(x,y,9,3.2,5,'#a8835a',kind=CORR); s.cyl(x,y,14,3.6,2.2,'#b3472f',.02); s.occ.append((x,y,4))
    x,y=10.5,-1.5; s.box(x+2.5,y,.5,3.4,2,1,0,'#5a5b5e'); [s.cyl(x+2.5+i,y+j,0,.5,.5,'#333333',n=10) for i in(-1.3,1.3) for j in(-1,1)]; s.beam((x+2.5,y,1.5),(x+2.5,y,3.6),.6,'#5a5b5e'); s.beam((x+6.5,y-1.6,2.2),(x-3.2,y+2.4,7),.45,'#b3472f'); s.box(x+6.5,y-1.6,1.4,1.4,1.2,1.4,0,'#333333'); s.box(x-3.4,y+2.5,6.4,1.7,.9,1.1,.4,'#26282e'); s.cyl(x-4.4,y+2.9,6.6,.4,.6,'#26282e'); s.occ.append((x+2,y,5))
    for x,y in((-13,-4),(-10.5,44),(17,52)):
        for a in(0,2.1,4.2): s.beam((x+1.1*math.cos(a),y+1.1*math.sin(a),0),(x,y,4.6),.14,'#444444')
        s.box(x,y,4.5,1.7,1,1.6,.6,'#26282e'); s.box(x-.2,y-.55,4.65,1.4,.1,1.3,.6,'#fff2cf',emi=1); s.person(x+1.5,y-1); s.occ.append((x,y,2))
    for x,y in((14,-6),(16,-5),(-10,-6.5),(-13,-7),(-11.5,-8)): s.person(x,y)
    for x,y in((-9,-8.5),(18,-4)): s.box(x,y,.5,.8,.8,.2,.4,'#b3472f'); s.box(x,y+.4,.7,.8,.1,.8,.4,'#b3472f')
    g='#6f8a5e'
    def cactus(x,y): o=s.new(); s.cyl(x,y,0,.35,3.2,g,.3,8,oid=o); s.beam((x,y,1.4),(x+1,y,1.4),.4,g,o); s.beam((x+1,y,1.3),(x+1,y,2.6),.4,g,o); s.beam((x,y,1),(x-.9,y,1),.36,g,o); s.beam((x-.9,y,.9),(x-.9,y,2.2),.36,g,o)
    s.scatter(16,cactus,r=1.2,ks=(5,)); x,y=-21,3; s.occ.append((x,y,3)); s.box(x,y,1,4.5,2,.9,.5,wd,kind=PLANK); s.box(x,y,1.9,4.2,2.1,1.9,.5,'#efe3c8')
    for i in(-1.5,1.5):
        for j in(-1.15,1.15): s.box(*R2(x,y,.5,i,j),0,1.4,.16,1.4,.5,'#5b3a28')
    s.scatter(12,lambda a,b:s.cyl(a,b,0,.5,1.2,wd,n=10,kind=CORR),r=.6,ks=(5,)); s.scatter(10,lambda a,b:s.ball(a,b,.3,.6,'#b59a6a',.7,8),r=.6,ks=(5,)); s.van(24,61,.3,'#e8e4da',8,2.5,2.6,'#b3472f'); s.van(-31,68,1.5,'#efe3c8',6)
    return s,dict(cam=(0,27),sun=(-.6,-.35,.62))
def ski():
    s=Scene('#eef2f7',6,seed=7); s.area([(13,2),(27,-3),(38,8),(34,20),(20,20),(13,12)],'#bcd9ea',2)
    p=s.road([(-34,-30),(-14,-14),(5,0),(6,18),(-9,30),(-12,46),(4,58),(12,74),(2,100)],11,col='#b9c3d3',kerb='#f4f7fb',dash=None,edge=False,kw=1.8); s.old_marks(p,16); s.car(p,.31,ang=.6,off=.7); N=s.normals(p)
    for e in(-1,1):
        o=s.new()
        for i in range(0,len(p),3):
            q=p[i]+N[i]*e*(8.1+s.rng.random()*.5); s.k_at(*q)!=1 and s.ball(q[0],q[1],0,1.3+s.rng.random()*.5,'#f7f9fc',.55,8,PLAIN,oid=o)
    w=['#a8693f','#8f5a3a','#b98252','#9c6b4c']; sn='#f6f9fd'
    def chalet(x,y,a,W=9,D=8,h=5,c=0):
        s.occ.append((x,y,W*.7)); s.box(x,y,-1.4,W,D,h+3,a,w[c%4],kind=WIN,par=(2.3,2.7),col2='#ffd889'); s.box(x,y,0,W+.15,D+.15,1.3,a,'#b9b4ab',kind=STONE); s.gable(x,y,h+1.6,W,D,4,a,sn,w[c%4],1.3,kind=PLAIN,wk=PLANK); s.gable(x,y,h+1.25,W,D,4,a,'#7a4a2f',w[c%4],1.35,kind=PLAIN)
        s.box(*R2(x,y,a,0,-D/2-.7),3.6,W*.95,1.4,.22,a,'#7a4a2f'); s.box(*R2(x,y,a,0,-D/2-1.35),3.8,W*.95,.12,.9,a,'#c98a52',kind=CORR); cx,cy=R2(x,y,a,W*.25,1.3); s.box(cx,cy,h+2,1.1,1.1,5,a,'#9a8f86',kind=STONE); s.box(cx,cy,h+7,1.4,1.4,.5,a,sn)
        for k in range(4): s.smoke.append((cx+.5*k,cy+k*.7,h+8+k*1.3,.5+k*.35,.8-k*.16))
    for i,(x,y,a) in enumerate(((-16,10,.35),(-19,24,-.15),(17.5,32,-.3),(7.5,41,.25),(-25,44,.2),(-11,62,-.2),(25,52,.25),(-25,63,.4),(26,72,-.2),(-8,82,.2))): chalet(x,y,a,8.5+i%3,7.5,4.6+(i%2)*1.6,i)
    s.house(22,91,7,12,6,.1,'#efe6d6',sn,4,chim=False,rk=PLAIN); s.box(22,83,-3,4,4,15,.1,'#efe6d6',kind=WIN,par=(2,4)); s.cyl(22,83,12,3,7,'#8a4a3a',.02,4)
    P=[np.array(q) for q in([-34,-4,10.],[-27.5,33,12.],[-18,72,14.],[-10,112,17.])]; o=s.new()
    for a,b in zip(P[:-1],P[1:]):
        for e in(-1.3,1.3): s.beam(a+[e,0,0],b+[e,0,0],.12,'#39404c',o)
        for t in np.arange(.12,1,.22):
            for e in(-1.3,1.3): q=a+(b-a)*(t+(.1 if e>0 else 0))+[e,0,0]; u=s.new(); s.beam(q,q-[0,0,2.2],.1,'#39404c',u); s.box(q[0],q[1],q[2]-3,1.5,.5,.2,0,'#c8402f',oid=u); s.box(q[0],q[1]+.25,q[2]-3,1.5,.12,1,0,'#c8402f',oid=u); s.cyl(q[0],q[1],q[2]-2.8,.28,1,'#2f6f9f',n=7,oid=u); s.ball(q[0],q[1],q[2]-1.6,.25,'#d9a583',1,7,PLAIN,u)
    for a in P: s.cyl(a[0],a[1],0,.45,a[2],'#6d7685',.3,10); s.beam(a-[1.9,0,0],a+[1.9,0,0],.4,'#6d7685')
    s.scatter(60,lambda x,y:(s.tree(x,y,1.8+s.rng.random()*1.1,'#3f6f5e','pine'),s.occ.pop()),r=1.9,ks=(6,),x=(-50,50),y=(-12,115))
    s.van(-9.6,47.5,1.45,'#e8892c',5.5,2.4,2.4); s.box(-9.2,51,.2,3.4,.5,1.4,-.1,'#e8b02c')
    for x,y in((19,9),(22,13),(26,7),(29,12),(20,4),(-10,4),(-9,5.4),(14.5,24.5),(-1,40),(1,48)): s.person(x,y)
    x,y=-10.5,15.5; s.ball(x,y,.7,1,'#f7f9fc',1,10,PLAIN); s.ball(x,y,2.1,.7,'#f7f9fc',1,10,PLAIN,s.oid); s.cyl(x,y,2.7,.45,.7,'#333333',n=8); s.beam((x,y-.4,2.1),(x+.1,y-1.3,2),.16,'#e8892c')
    for x,y in((13,-1),(-15,35.5),(14.5,58),(0,37)): s.lamp(x,y,4.2)
    return s,dict(cam=(0,27),sun=(-.6,-.5,.55))
def hill():
    f=lambda x,y: .8*np.log1p(np.exp((np.asarray(y,float)-12)/5))+.65*np.log1p(np.exp((-np.asarray(x,float)-12)/5))
    s=Scene('#dcc9a3',0,f,seed=11); s.area([(9,-32),(80,-32),(80,12),(40,13),(24,9),(15,2),(10,-8)],'#6aa5b8',2); R='#a99a8c';K='#d8c9ae'
    p=s.road([(-22,-34),(-8,-14),(3,0),(13,14),(8,28),(-8,36),(-11,50),(4,60),(14,74),(6,98)],10.5,col=R,kerb=K,dash=None,edge=False); s.old_marks(p,10); s.car(p,.34,ang=.65,off=.6)
    s.area([(-25,10),(-11,7),(-6,16),(-9,25),(-23,24)],'#cdb894',4); s.road([(-11,50),(-26,48),(-50,54)],8,R,K,None,False)
    x,y=-15.5,16; z=s.z(x,y); s.cyl(x,y,z-.5,2.6,1.2,'#cfc2a8',top='#6aa5b8'); s.cyl(x,y,z,.5,2.4,'#cfc2a8'); s.cyl(x,y,z+2.2,1.3,.35,'#cfc2a8',top='#6aa5b8'); s.occ.append((x,y,3))
    Wl=['#e9c79a','#e0a57e','#f0dcb8','#d98f72','#e8d2a6','#d9b48a']; Rf=['#b5533c','#a8492f','#c2664a']
    x,y=-18,70; s.house(x,y,11,20,10,0,'#f0dcb8','#b5533c',4,(3,6),chim=False); z=s.z(x,y); s.cyl(x,y+3,z+9,4.6,5,'#f0dcb8',kind=WIN,par=(2.4,2.5),col2='#6b5a5a'); s.ball(x,y+3,z+14,4.7,'#c2664a',1,16,PLAIN); s.cyl(x,y+3,z+18.3,.7,2,'#f0dcb8')
    x,y=-8.5,63.5; z=s.z(x,y); s.box(x,y,z-2,4.4,4.4,21,0,'#e9c79a',kind=WIN,par=(2.2,5),col2='#5a4a55'); s.box(x,y,z+19,5,5,.6,0,'#f0dcb8'); s.box(x,y,z+19.6-3,3.6,3.6,6.4,0,'#e9c79a',kind=WIN,par=(3.4,3),col2='#40343f'); s.cyl(x,y,z+23,3,4.4,'#b5533c',.02,4); s.occ.append((x,y,3.5)); g=s.rng
    for _ in range(2600):
        x,y=g.uniform(-48,50),g.uniform(-9,118); w,d=g.uniform(6,9),g.uniform(6,8.5)
        if s.k_at(x,y)==0 and s.clear(x,y,max(w,d)*.56) and all(s.k_at(x+a,y+b) in(0,4) for a in(-4,4) for b in(-4,4)):
            s.house(x,y,w,d,g.uniform(5,10),facing(p,x,y)+1.5708*g.integers(2),Wl[g.integers(6)],Rf[g.integers(3)],2.1,(2.1,3),col2='#5f7f86' if g.random()<.5 else '#6b5048',over=.45,hip=1.8 if g.random()<.3 else 0); s.occ[-1]=(x,y,max(w,d)*.47)
    s.scatter(38,lambda x,y:(s.tree(x,y,1.3+g.random()*.5,'#5f7a4c','cypress' if g.random()<.6 else 'round'),s.occ.pop()),r=.9,ks=(0,))
    for x,y,a,c,q in((19,-5,.7,'#c2483c',1),(27,-2,.3,'#f0dcb8',0),(16,-12,1.2,'#3f7f8f',0),(31,5,2.6,'#3f7f8f',1),(24,-12,.1,'#e0a53a',0)):
        L=5.5; prism(s,[R2(x,y,a,u*L,v*L) for u,v in((-.5,-.16),(.15,-.19),(.5,0),(.15,.19),(-.5,.16))],0,.9,c,'#c79a68',taper=1.1)
        if q: s.beam((x,y,.8),(x,y,8),.16,'#7a5a40'); m=[x,y,1.5]; b=[*R2(x,y,a,-2.7,0),1.5]; t=[x,y,7.8]; s.new(); s.tri([[m,b,t]],[[math.sin(a),-math.cos(a),0]],'#f6ead2')
        else: s.box(*R2(x,y,a,-.6,0),.9,1.6,1.2,1.2,a,'#f0dcb8')
    s.box(21.5,3.2,-.3,1.8,9,.9,.6,'#a8835a',topk=PLANK)
    for x,y,c in((-20,12,'#c2483c'),(-11.5,20.5,'#f6ead2'),(-20.5,20.5,'#c2483c'),(-12.6,11,'#e0a53a')): z=s.z(x,y); s.cyl(x,y,z,.1,2.4,'#7a5a40',n=6); s.cyl(x,y,z+2.2,1.7,.8,c,.05,8); s.cyl(x,y,z,.6,.9,'#f0dcb8',n=8); s.person(x+1.2,y-.8)
    for x,y in((-16,11.5),(-12,16),(-18.5,17)): s.person(x,y)
    return s,dict(cam=(-1,27),sun=(-.75,-.35,.5))
