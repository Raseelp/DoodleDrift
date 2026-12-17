from kit import *
def park():
    s=Scene('#a9cf9a',3,seed=13); s.area([(-34,30),(-18,27),(-13,38),(-19,50),(-34,50)],'#7fc4d6',2); s.area([(10,-12),(30,-14),(32,14),(22,20),(14,14)],'#f1dcb3',4); s.area([(6,48),(34,44),(38,74),(12,76)],'#f1dcb3',4)
    p=s.road([(-30,-30),(-14,-12),(4,2),(7,20),(-6,34),(-7,50),(1,70),(8,90),(0,116)],11,col='#8e8aa0',kerb='#fff3dc',dash='#ffffff'); s.old_marks(p,10); s.car(p,.32,ang=.62,off=.6)
    cx,cy,cz,rr=22,62,15.5,12.5; o=s.new(); n=24; cc=['#e2574c','#f2b134','#3fa7a0','#5b7fc7','#e88aa8','#8fbf5a']; cr='#fff3dc'
    for dy in(-1.3,1.3):
        P,Q=([(cx+r*math.cos(2*math.pi*i/n),cy+dy,cz+r*math.sin(2*math.pi*i/n)) for i in range(n+1)] for r in(rr,rr*.82))
        for i in range(n): s.beam(P[i],P[i+1],.42,cc[0],o); s.beam(Q[i],Q[i+1],.22,cr,o)
        for i in range(0,n,2): s.beam((cx,cy+dy,cz),P[i],.2,cr,o)
        for e in(-1,1): s.beam((cx+e*8,cy+dy*2.4,0),(cx,cy+dy*1.6,cz),.8,cc[3])
    s.ball(cx,cy-2,cz,1.6,cc[1],1,12,PLAIN); s.occ.append((22,62,10))
    for i in range(0,n,2): a=2*math.pi*i/n; x,z=cx+rr*math.cos(a),cz+rr*math.sin(a); q=s.new(); s.cyl(x,cy,z-2.6,1.25,1.5,cc[i//2%6],n=10,oid=q); s.cyl(x,cy,z-.5,1.5,.9,cr,.05,10,oid=q); s.beam((x,cy-1,z-1.1),(x,cy-1,z-.4),.15,cr,q)
    o=track3(s,[(-40,0,9),(-34,6,12),(-24,12,11),(-12,17,9),(2,21,10.5),(15,26,12.5),(26,34,9),(30,42,4),(22,46,3.2),(12,44,8),(2,46,12),(-12,56,15),(-22,64,10),(-30,60,4),(-40,56,6),(-50,50,8)],cc[0],1.0,.34,cr,9)
    i0=np.argmin(np.hypot(o[:,0]+9,o[:,1]-18)); L=np.r_[0,np.cumsum(np.linalg.norm(np.diff(o,axis=0),axis=1))]
    for k in range(5): j=np.argmin(abs(L-L[i0]-k*2.5)); a=o[j]; d=o[j+1]-o[j-1]; yw=math.atan2(d[1],d[0]); q=s.new(); s.box(a[0],a[1],a[2]+.2,2.1,1.7,1.1,yw,cc[1] if k%2 else cc[2],oid=q); [s.ball(*R2(a[0],a[1],yw,0,e),a[2]+1.6,.32,'#d9a583',1,7,PLAIN,q) for e in(-.4,.4)]
    def tent(x,y,r,h,c1,c2,m=16):
        s.occ.append((x,y,r)); o=s.new()
        for i in range(m):
            a,b=2*math.pi*i/m,2*math.pi*(i+1)/m; A=np.array([x+r*math.cos(a),y+r*math.sin(a),h]);B=np.array([x+r*math.cos(b),y+r*math.sin(b),h]); t=(a+b)/2; w=np.array([math.cos(t),math.sin(t),0.]); D=np.array([0,0,h]); c=c1 if i%2 else c2
            s.tri([[A,B,[x,y,h+r*.9]]],[(w+[0,0,1])/1.414],c,oid=o); s.tri([[A-D,B-D,B],[A-D,B,A]],[w]*2,c,oid=o)
        s.cyl(x,y,h+r*.9,.1,1.6,'#555555',n=6); s.box(x+.8,y,h+r*.9+.9,1.5,.1,.8,0,c1)
    tent(21,5,6.5,4,cc[0],cr,20); tent(-20,15,4.5,3.2,cc[2],cr); tent(-25,76,7,4.2,cc[1],cr,20); tent(30,30,3.5,3,cc[3],cr); tent(15,36,3.2,2.8,cc[4],cr); tent(-18,-1,3.4,2.8,cc[1],cc[0])
    for x,y,r,h,c in((-12,86,2.2,13,4),(-20,92,2.6,16,3),(-6,93,2.2,14,2),(-13,96,3.2,20,0)): s.cyl(x,y,-3,r,h+3,cr,kind=WIN,par=(2.2,4),col2='#8e8aa0'); s.cyl(x,y,h,r*1.35,r*2.6,cc[c],.02); s.occ.append((x,y,r+2))
    s.box(-13,88,-3,14,6,12,0,cr,kind=WIN,par=(2.6,4),col2='#8e8aa0')
    for c,(x,y) in enumerate(((14.5,10),(14.5,17),(15,-8),(27,-8),(12.5,55.5),(29,49))): q=s.new(); s.box(x,y,0,3,2.2,2.2,.1,cr,oid=q); s.box(x,y-1.2,2.2,3.4,4,.25,.1,cc[c]); s.gable(x,y,2.4,3.2,2.8,1,.1,cc[c],cc[c],.2,kind=PLAIN); s.occ.append((x,y,2))
    for x,y in((17,13),(-13,24.5),(10.5,60),(15,0)):
        s.person(x,y)
        for k in range(6): a=k*1.05; e=(x+math.cos(a)*.7,y+math.sin(a)*.7,4.2+(k%3)*.6); s.beam((x,y,1.4),e,.05,'#777777'); s.ball(*e,.55,cc[k],1.15,9,PLAIN)
    for k in range(2): x,y=-27+k*6,36+k*5; q=s.new(); s.ball(x,y,.6,1.2,'#ffffff',.6,9,PLAIN,q); s.beam((x+.9,y,.8),(x+1.2,y,2.6),.3,'#ffffff',q); s.ball(x+1.3,y,2.7,.35,'#ffffff',1,7,PLAIN,q)
    s.scatter(50,lambda a,b:s.person(a,b),x=(8,36),r=.5,ks=(4,)); s.scatter(44,lambda a,b:(s.tree(a,b,1.6+s.rng.random(),['#6fae62','#8cc06a','#57986a'][s.rng.integers(3)]),s.occ.pop()),r=1.6,ks=(3,))
    return s,dict(cam=(1,28),sun=(-.5,-.55,.7))
def factory():
    s=Scene('#dcd6c8',0,seed=17); br='#b4472f';gr='#6f8f78';dg='#4c6a5a';cr='#e9e2cf'
    p=s.road([(30,-34),(14,-14),(-4,2),(-5,20),(9,34),(9,50),(-6,62),(-12,78),(-2,104)],11,col='#8a8d90',kerb='#cfc9bb',dash='#ffffff'); s.old_marks(p,12); s.car(p,.3,ang=-.62,off=-.6)
    def saw(x,y,w,d,h,a,n):
        s.occ.append((x,y,max(w,d)*.55)); s.box(x,y,-3,w,d,h+3,a,br,'#9aa08f',WIN,(2.6,4.4),dg); dw=w/n; X=np.array([math.cos(a),math.sin(a),0]); Y=np.array([-math.sin(a),math.cos(a),0])
        for k in range(n):
            u=-w/2+dw*(k+.5); T=[np.r_[R2(x,y,a,u+e*dw/2,v*d/2),h] for e,v in((-1,-1),(1,-1),(1,1),(-1,1))]; t0,t1=T[0]+[0,0,3.4],T[3]+[0,0,3.4]; o=s.new(); sl=T[1]-t0; L=np.linalg.norm(sl); m=np.cross(sl/L,Y); m*=np.sign(m[2])
            s.tri([[t0,T[1],T[2]],[t0,T[2],t1]],[m,m],gr,TILE,oid=o,fr=(t0,Y,sl/L,d,L)); s.tri([[T[0],T[3],t1],[T[0],t1,t0]],[-X,-X],cr,oid=o); s.tri([[T[0],T[1],t0]],[-Y],br,oid=o); s.tri([[T[3],T[2],t1]],[Y],br,oid=o)
    saw(-20,16,17,15,8,.06,4); saw(25,38,18,15,9,-.05,4); saw(-21,46,20,16,7,0,4)
    for x,y,h,r in((-13,29.5,27,1.5),(-23.5,30.5,31,1.7),(30,53,30,1.7)):
        s.box(x,y,0,4.4,4.4,3,0,br,kind=BRICK); s.cyl(x,y,3,r*1.2,h-3,br,r*.8,14,BRICK); s.cyl(x,y,h-3,r*.98,.9,cr,n=14); s.cyl(x,y,h,r*.95,.6,br,n=14,top='#222222'); s.occ.append((x,y,3)); s.smoke+=[(x+k*1.2,y+k*.6,h+1+k*1.5,1+k*.6,1-k*.12) for k in range(7)]
    for x,y in((19,62),(29,66)): s.cyl(x,y,0,5.2,9,gr,n=26,kind=CORR); s.cyl(x,y,9,5.2,1.8,'#7d9c86',.3,26); s.occ.append((x,y,6)); [s.beam((x+5.6*math.cos(a),y+5.6*math.sin(a),0),(x+5.6*math.cos(a),y+5.6*math.sin(a),12),.35,dg) for a in np.arange(0,6.2,1.05)]
    for off in(0,5):
        for yy in np.arange(-6,27,.9): s.stroke(s.gl,np.array([(14.2+off,yy),(16.8+off,yy)]),.2,.55)
        for e in(-.75,.75): s.stroke(s.gl,np.array([(15.5+off+e,-6),(15.5+off+e,27)]),.16,1)
    s.occ+=[(18,y,5) for y in range(-6,28,6)]; x,y=15.5,20; s.box(x,y,.5,2.6,7.4,1,0,'#333333'); o=s.new()
    for i in range(12): a0,a1=i*math.pi/6,(i+1)*math.pi/6; A=[np.array([x+1.35*math.cos(t),yy,2.9+1.35*math.sin(t)]) for t in(a0,a1) for yy in(y-1.2,y+3.8)]; m=(a0+a1)/2; s.tri([[A[0],A[1],A[3]],[A[0],A[3],A[2]]],[[math.cos(m),0,math.sin(m)]]*2,dg,oid=o)
    s.box(x,y-2.6,1.6,2.9,2.8,3.4,0,br,'#333333'); s.cyl(x,y+2.9,4,.4,1.8,'#333333',.6); s.smoke+=[(x-j*.5,y+2.6-j*1.2,6+j*.9,.7+j*.35,1-j*.12) for j in range(7)]
    for x,y,c,op in((15.5,11.5,gr,0),(15.5,3,br,1),(15.5,-4.5,gr,0),(20.5,-3,cr,0),(20.5,5.5,br,0)):
        s.box(x,y,.5,2.7,7.2,.6,0,'#333333'); s.box(x,y,1.1,2.8,7,1.5 if op else 2.5,0,c,'#3a3a3a' if op else c,CORR)
        if op: s.ball(x,y-1.5,2.2,1.4,'#333333',.7,8,PLAIN); s.ball(x,y+1.5,2.2,1.4,'#333333',.7,8,PLAIN)
    s.house(-19,-2,11,8,6,.12,cr,gr,2.6); s.house(-28,68,14,10,7,.05,br,gr,3); s.house(8,86,14,10,9,.05,cr,br,3); o=s.new()
    for x in(-9.5,18):
        for y in(54,56): s.beam((x,y,0),(x,y,9),.6,dg,o)
    s.beam((-10,54.2,9.2),(18.5,54.2,9.2),1.1,cr); s.beam((-10,55.8,9.2),(18.5,55.8,9.2),.8,br); s.van(-13.4,5,1.5,gr,6,2.4,2.4,br)
    s.scatter(12,lambda a,b:[s.cyl(a+i*1.1,b,0,.5,1.3,br if i else gr,n=10) for i in range(3)],r=1.8); s.scatter(8,lambda a,b:s.box(a,b,0,1.6,1.6,1.4,s.rng.random(),'#cdb78a',kind=PLANK),r=1.4); s.scatter(16,lambda a,b:s.person(a,b,br),r=.6); s.scatter(16,lambda a,b:s.tree(a,b,1.9,gr),r=2)
    return s,dict(cam=(0,28),sun=(-.6,-.45,.65))
def japan():
    s=Scene('#e8ddbe',0,seed=19); red='#c9432e';tl='#4b6075';wh='#f0e8d2'
    s.area([(-80,-30),(-21,-30),(-17,-12),(-22,4),(-17,20),(-23,36),(-19,52),(-26,70),(-24,100),(-30,170),(-80,170)],'#5f93ad',2); s.area([(14,12),(28,10),(30,30),(17,33)],'#b9c79a',3); s.area([(-14,60),(4,66),(4,90),(-16,86)],'#b9c79a',3)
    p=s.road([(-6,-34),(-10,-14),(4,0),(7,18),(-6,32),(-8,46),(6,56),(16,70),(12,100)],10.5,col='#b5aea0',kerb='#d8cfb4',dash=None,edge=False); s.old_marks(p,10); s.car(p,.32,ang=.62,off=.6)
    def hall(x,y,w,d,h,a=0,tiers=1):
        s.occ.append((x,y,max(w,d)*.75)); s.box(x,y,0,w+3,d+3,1,a,'#c9c0a8',kind=STONE); z=1
        for k in range(tiers):
            f=1-.13*k; W,D=w*f,d*f; s.box(x,y,z-3,W,D,h+3,a,wh,kind=WIN,par=(1.9,2.6),col2='#6b4a3a')
            for i in np.linspace(-.5,.5,5):
                for v in(-.5,.5): s.box(*R2(x,y,a,i*W,v*D),z,.35,.35,h,a,red)
            s.box(x,y,z+h-.4,W+.5,D+.5,.5,a,red); ov=1.9
            if k<tiers-1: prism(s,[R2(x,y,a,u*(W/2+ov),v*(D/2+ov)) for u,v in((-1,-1),(1,-1),(1,1),(-1,1))],z+h+.1,1.5,tl,tl,taper=.6,kind=TILE); s.box(x,y,z+h+1.4,W*.95,D*.95,.6,a,red); z+=h+1.9
            else: s.gable(x,y,z+h,W,D,3.2,a,tl,wh,ov,hip=(W/2+ov)*(.6 if tiers==1 else .97)); z+=h; tiers==1 and s.box(x,y,z+3,W*.45,.5,.6,a,'#33465a')
        if tiers>1: s.cyl(x,y,z+3,.16,5,'#b08a3a',n=6); [s.cyl(x,y,z+3.8+i*.7,.6-i*.07,.2,'#b08a3a',n=10) for i in range(5)]
    hall(19,44,7.5,7.5,3.3,0,5); hall(-4,74,13,9,4.5,.1); hall(20,-1,11,8,4,.2); hall(-11,17,5.5,7,3.4,.1); hall(28,80,12,9,4.5,-.1); hall(30,60,9,7,3.6,.1); hall(21,20,7,6,3.2,-.2)
    for at,h in((.5,9.5),):
        i=int(len(p)*at); x,y=p[i]; d=p[i+2]-p[i-2]; a=math.atan2(d[1],d[0])-math.pi/2; o=s.new()
        for e in(-1,1): q=R2(x,y,a,e*7.6,0); s.cyl(*q,0,.6,h-.6,red,.5,12,oid=o); s.cyl(*q,0,.85,.9,'#333333',n=12); s.occ.append((*q,1.5))
        s.box(x,y,h-2.6,17,.6,.7,a,red); s.box(x,y,h-.9,19.5,.9,.9,a,red); s.box(x,y,h-.05,20.6,1.2,.5,a,'#2c3440'); s.box(x,y,h-1.9,1,.5,1.1,a,red)
    G='#a9a48f'; N=s.normals(p)
    for i in range(20,len(p)-20,34):
        for e in(-1,1):
            x,y=p[i]+N[i]*e*7.9
            if s.k_at(x,y) in(0,3,4) and s.clear(x,y,-.9): o=s.new(); s.cyl(x,y,0,.6,.4,G,n=6,oid=o); s.cyl(x,y,.4,.25,1.2,G,n=6,oid=o); s.cyl(x,y,1.6,.55,.7,'#f3d27a',n=6,oid=o); s.cyl(x,y,2.3,.95,.6,G,.1,6,oid=o)
    s.scatter(26,lambda a,b:(s.tree(a,b,1.9+s.rng.random()*.6,'#eeb3b8' if s.rng.random()<.75 else '#e58d98'),s.occ.pop()),r=1.8,ks=(0,3)); s.scatter(22,lambda a,b:(s.tree(a,b,1.7+s.rng.random()*.6,'#5f7f5e','pine' if s.rng.random()<.4 else 'round'),s.occ.pop()),r=1.8)
    for x,y,a in((-25,8,1.),(-29,48,.4),(-26,-5,2.2)):
        prism(s,[R2(x,y,a,u*6.5,v*6.5) for u,v in((-.5,-.1),(.25,-.13),(.55,0),(.25,.13),(-.5,.1))],0,.9,'#a8774a','#c79a68',taper=1.1); s.beam((x,y,.8),(x,y,7),.16,'#6b4a3a'); o=s.new(); s.box(x,y,2,4,.1,4.6,a+1.57,wh,kind=CORR)
    s.scatter(12,lambda a,b:(s.person(a,b,red if s.rng.random()<.5 else tl),s.cyl(a,b,1.85,.6,.3,'#d8b878',.03,8)),r=.7)
    for _ in range(26): a,b=s.rng.uniform(-24,-17),s.rng.uniform(-10,90); s.k_at(a,b)==2 and s.ball(a,b,0,.6+s.rng.random()*.9,'#8f8b80',.7,7,PLAIN)
    return s,dict(cam=(0,28),sun=(-.5,-.5,.75))
def school():
    s=Scene('#5f8f6a',3,seed=23); s.area([(-80,-30),(-9,-30),(-10,10),(-30,30),(-80,30)],'#8fa39a',4); c=np.array([28,14.])
    sg=lambda v:np.sign(v)*abs(v)**.8
    oval=lambda a,b:[(c[0]+a*sg(math.cos(k)),c[1]+b*sg(math.sin(k))) for k in np.linspace(0,2*np.pi,60,endpoint=False)]
    s.area(oval(15.5,21),'#b86a4f',4); [s.stroke(s.gp,np.array(oval(15.5-k,21-k)+oval(15.5-k,21-k)[:1]),.16,1) for k in(1.6,3.2)]; s.area(oval(10.8,16.2),'#6f9f6a',3)
    for a in([(-7,-12),(7,-12),(7,12),(-7,12),(-7,-12)],[(-7,0),(7,0)],[(2.4*math.cos(t),2.4*math.sin(t)) for t in np.linspace(0,6.3,30)],[(-3.5,-12),(-3.5,-8),(3.5,-8),(3.5,-12)],[(-3.5,12),(-3.5,8),(3.5,8),(3.5,12)]): s.stroke(s.gp,np.array(a,float)+c,.22,1)
    s.occ.append((28,14,14)); p=s.road([(-32,-30),(-15,-14),(0,-2),(3,14),(-9,28),(-10,42),(8,52),(26,60),(60,62)],11,col='#7d828c',kerb='#c9c9c0',dash='#ffffff'); s.old_marks(p,10); s.car(p,.3,ang=.6,off=.6); zebra(s,p,int(len(p)*.57))
    wl='#d9a27a';cr='#f1ead8';rf='#9c5a48'
    for x,y,w,d in((1,78,42,9),(-21,62,9,24),(27,84,9,16)): s.house(x,y,w,d,10.5,0,wl,rf,3.4,(2.4,3.2),col2='#bfe0ee',chim='#b98a6a')
    s.box(1,73,-3,9,6,18,0,'#e6c9a0',kind=WIN,par=(2.8,3.2),col2='#bfe0ee'); s.gable(1,73,15,9,6,3,0,rf,'#e6c9a0',.6); s.box(1,73,17,3.6,3.6,5,0,cr); s.cyl(1,73,22,2.9,4.5,'#5f7f95',.02,4); o=s.new()
    s.tri([[[1+1.4*math.cos(t),71.1,19.5+1.4*math.sin(t)],[1+1.4*math.cos(t+.4),71.1,19.5+1.4*math.sin(t+.4)],[1,71.1,19.5]] for t in np.arange(0,6.28,.4)],[[0,-1,0]]*16,'#ffffff',oid=o); s.beam((1,71,19.5),(1,71,20.6),.14,'#222222'); s.beam((1,71,19.5),(1.8,71,19.5),.14,'#222222'); s.box(1,69,0,5,3,3.4,0,cr); s.gable(1,69,3.4,5,3,1.6,0,rf,cr,.4)
    for y in(10,15,20):
        x=-19.5;a=.2; s.occ.append((x,y,4)); Y='#f0b429'; s.box(x,y,.4,8.6,2.6,1.5,a,Y); s.box(x,y,1.9,8.7,2.7,.9,a,'#35495e',Y); s.box(x,y,2.8,8.6,2.6,.6,a,Y); s.box(*R2(x,y,a,4.9,0),.5,1.4,2.2,1.3,a,Y); [s.box(*R2(x,y,a,u,v),0,.9,.3,.9,a,'#2c2c33') for u in(-2.8,3) for v in(-1.3,1.3)]
    for k in range(5): s.stroke(s.gp,np.array([(-24,-6+k*1.5),(-22.5,-6+k*1.5),(-22.5,-4.5+k*1.5),(-24,-4.5+k*1.5),(-24,-6+k*1.5)]),.14,1)
    o=s.new(); x=13
    for a,b in(((x-1.2,39,0),(x,39,4)),((x+1.2,39,0),(x,39,4)),((x-1.2,45,0),(x,45,4)),((x+1.2,45,0),(x,45,4)),((x,39,4),(x,45,4))): s.beam(a,b,.22,'#c8503c',o)
    for yy in(40.6,43.2): [s.beam((x,yy+e,4),(x+.5,yy+e,1),.07,'#dddddd',o) for e in(-.4,.4)]; s.box(x+.5,yy,.9,.6,1,.12,0,'#f0b429',oid=o)
    s.box(20,42.2,3,2,2,.2,0,'#5b7fc7'); [s.beam((20+i,42.2+j,0),(20+i,42.2+j,4.6),.16,'#5b7fc7') for i in(-.9,.9) for j in(-.9,.9)]; s.cyl(20,42.2,4.6,1.7,1.4,'#c8503c',.03,4); s.beam((21,42.2,3),(25,42.2,.2),.8,'#f0b429'); s.occ+=[(x,42,3.5),(21,42,4)]
    for e in(-1,1): y=14+e*12; o=s.new(); s.beam((25.4,y,0),(25.4,y,2.4),.16,'#ffffff',o); s.beam((30.6,y,0),(30.6,y,2.4),.16,'#ffffff',o); s.beam((25.4,y,2.4),(30.6,y,2.4),.16,'#ffffff',o)
    for x,y in((24,8),(31,11),(27,18),(32,20),(23,15),(28,5),(26,22)): s.person(x,y)
    s.scatter(26,lambda a,b:s.person(a,b),x=(-30,20),y=(-12,74),r=.5,ks=(4,3)); s.scatter(46,lambda a,b:(s.tree(a,b,1.8+s.rng.random()*.9,['#4f8a58','#7aa85a','#5f9a6a'][s.rng.integers(3)]),s.occ.pop()),r=2,ks=(3,)); s.cyl(-5.5,66,0,.12,11,'#dddddd',n=6); s.box(-3.8,66,8.6,3.4,.08,2,0,'#c8503c')
    return s,dict(cam=(1,28),sun=(-.55,-.5,.7))
