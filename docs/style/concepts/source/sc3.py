from kit import *
def farm():
    s=Scene('#a7bf6f',3,seed=29); cr='#f3ead6'
    for q,c,a in (([(-60,6),(-13,2),(-16,22),(-60,30)],'#d9b04c',.1),([(13,8),(60,2),(60,24),(17,27)],'#8fae4e',1.4),([(-60,34),(-20,30),(-19,52),(-60,58)],'#b98a5a',.15),([(18,56),(60,52),(60,80),(22,82)],'#d9b04c',0),([(-60,66),(-22,62),(-20,84),(-60,88)],'#8fae4e',1.5),([(16,-30),(60,-30),(60,-4),(12,-2)],'#c9a0b8',.2),([(-12,74),(-2,68),(4,88),(-14,92)],'#b98a5a',1.2)):
        m=s.area(q,c,6); L=np.zeros(s.gk.shape,np.float32); u=np.array([math.cos(a),math.sin(a)]); n=np.array([-u[1],u[0]])
        for k in np.arange(-110,110,1.5): o=np.array(q).mean(0)+n*k; s.stroke(L,np.array([o-u*90,o+u*90]),.3,1)
        s.gl=np.maximum(s.gl,L*m*.6); s.g[m]*=(1-.16*L[m])[...,None]
    s.area([(9,38),(17,34),(24,40),(20,50),(10,48)],'#7fb5c4',2)
    p=s.road([(30,-34),(13,-14),(-4,0),(-6,18),(6,30),(0,44),(-12,56),(-4,66),(10,76),(16,100)],10.5,col='#b9a488',kerb='#c7c58a',dash=None,edge=False); s.old_marks(p,10); s.car(p,.29,ang=-.62,off=-.6)
    for x,y,a in((-24,61,.12),(20,17,-.25)):
        s.occ.append((x,y,8)); s.box(x,y,0,13,9,5.5,a,'#b23a2e',kind=CORR); s.gable(x,y,5.5,13,9,4.6,a,'#6f7a86','#b23a2e',.7,wk=CORR); X=lambda u,v:R2(x,y,a,u,v); s.box(*X(0,-4.6),0,4,.2,4.2,a,cr); s.box(*X(0,-4.7),.3,3.4,.2,3.6,a,'#8c2c24'); s.beam((*X(-1.7,-4.85),.3),(*X(1.7,-4.85),3.9),.22,cr); s.beam((*X(1.7,-4.85),.3),(*X(-1.7,-4.85),3.9),.22,cr)
    for x,y in((-33.5,60),(29.5,19)): s.cyl(x,y,0,2.4,11,'#d8d4c8',n=16,kind=CORR); s.ball(x,y,11,2.45,'#6f7a86',.9,14,PLAIN); s.occ.append((x,y,3))
    s.house(-16,10,8,6.5,4.5,.2,cr,'#c2664a',3,col2='#5d7a94'); s.house(24,57,8,7,4.6,.1,cr,'#8a6a52',3); s.house(7,60,7,6,4.2,-.4,'#e7c79a','#c2664a',2.8)
    x,y=-19,35; s.cyl(x,y,0,3.6,11,cr,2.2,14); s.box(x,y-3.2,0,1.5,.8,2.6,0,'#6b4a35'); s.cyl(x,y,11,2.6,2.6,'#8a4a3a',.1,14); s.occ.append((x,y,5)); hub=np.array([x+.3,y-2.8,11.6])
    for k in range(4): a=.5+k*math.pi/2; d=np.array([math.cos(a),0,math.sin(a)]); e=np.array([-math.sin(a),0,math.cos(a)]); s.beam(hub,hub+d*9,.26,'#6b4a35'); s.new(); s.face(hub+d*2+e*.1,d,e,6.8,1.7,cr,CORR)
    s.ball(*hub,.6,'#6b4a35',1,8,PLAIN)
    def sheep(a,b): o=s.new(); s.ball(a,b,.9,.75,'#f6f1e4',.8,8,PLAIN,o); s.ball(a+.75,b,1.1,.33,'#3a3230',1,7,PLAIN,o); [s.box(a+i,b+j,0,.14,.14,.5,0,'#3a3230',oid=o) for i in(-.4,.4) for j in(-.3,.3)]
    s.scatter(16,sheep,x=(-14,26),y=(-8,70),r=.9,ks=(3,)); bale=lambda a,b:s.cyl(a,b,0,1.1,1.3,'#e3bd5a',n=14,top='#d0a545')
    s.scatter(12,bale,x=(-40,-16),y=(4,28),r=1.4,ks=(6,)); s.scatter(8,bale,x=(22,45),y=(56,82),r=1.4,ks=(6,)); s.scatter(60,lambda a,b:s.ball(a,b,.35,.55,'#6f9a4e',.8,7),x=(14,45),y=(5,27),r=.5,ks=(6,))
    s.box(-25,17,.9,3.4,1.4,1.2,.2,'#3f7f5a'); s.box(-26,16.8,2,1.5,1.5,1.5,.2,'#3f7f5a'); [s.box(*R2(-25,17,.2,u,v),0,1.9 if u<0 else 1.1,.4,1.9 if u<0 else 1.1,.2,'#2c2c33') for u in(-1.2,1.3) for v in(-1,1)]; N=s.normals(p)
    for e in(-1,1):
        o=s.new(); q=p[8:-8:9]+N[8:-8:9]*e*7.4
        for a,b in zip(q[:-1],q[1:]):
            if np.hypot(*(a-b))<6 and s.k_at(*a)!=1 and s.k_at(*b)!=1: s.box(a[0],a[1],0,.2,.2,1.2,0,'#e9dcc0',oid=o); [s.beam((*a,z),(*b,z),.12,'#e9dcc0',o) for z in(.6,1.05)]
    s.scatter(44,lambda a,b:(s.tree(a,b,1.8+s.rng.random(),['#5f8f4e','#7aa14e','#4f7f56','#d98f3f'][s.rng.integers(4)]),s.occ.pop()),r=1.9,ks=(3,)); s.scatter(70,lambda a,b:s.ball(a,b,.25,.32,['#e2574c','#f2c94c','#f6f1e4','#c98ab8'][s.rng.integers(4)],1,6),r=.35,ks=(3,),y=(-10,60),x=(-25,28)); s.scatter(6,lambda a,b:s.person(a,b),r=.6,ks=(3,))
    return s,dict(cam=(0,28),sun=(-.55,-.5,.7))
def desert():
    s=Scene('#e6b480',5,seed=31); g=s.rng; cr='#f4e6cf';rd='#d9472f';tq='#4f8f9a'
    for k in range(9): a,b=g.uniform(-40,40),g.uniform(-10,100); r=g.uniform(5,11); s.area([(a+r*g.uniform(.6,1.2)*math.cos(t),b+r*.45*g.uniform(.6,1.2)*math.sin(t)) for t in np.arange(0,6.2,.8)],['#dfa56f','#ecc295'][k%2],5,line=False)
    p=s.road([(-30,-32),(-14,-14),(5,0),(8,18),(-5,32),(-10,48),(4,60),(10,76),(-4,104)],11,col='#6d6a78',kerb='#dba873',dash='#ffd23f',kw=1); s.old_marks(p,10); s.car(p,.32,ang=.62,off=.6); cs=['#b5563c','#d07a4e','#c4653f','#e09a66','#b04f3a']
    for x,y,r,h in((-23,66,8,17),(27,64,10,21),(-33,30,8,14),(30,88,11,17),(-8,102,8,15),(35,30,6,12),(-33,92,10,20)):
        s.occ.append((x,y,r*1.15)); an=np.linspace(0,6.28,14)[:-1]+g.uniform(-.15,.15,13); rad=r*g.uniform(.75,1.15,13); z=-.2
        for k in range(6): f=(1-.09*k)*(1 if k%2 else 1.07); hh=h/6*(1.3 if k%2 else .7); prism(s,[(x+math.cos(a)*q*f,y+math.sin(a)*q*f) for a,q in zip(an,rad)],z,hh,cs[k%5],'#e9ac78',taper=.93); z+=hh
    o=s.new(); P=[np.array([19.5+6*math.cos(t),41.5+math.cos(t)*1.5,8*math.sin(t)]) for t in np.linspace(0,math.pi,11)]
    for a,b in zip(P[:-1],P[1:]): s.beam(a,b,2.6,'#c4653f',o)
    s.occ+=[(13.5,41,2.5),(25.5,42,2.5)]; s.area([(15,0),(31,-2),(32,17),(16,18)],'#b9a89c',4); s.occ.append((23,8,9)); s.box(27,9,-3,7,12,7.6,0,cr,'#d9c7aa',WIN,(3,3.4),tq); s.box(27,9,4.6,7.6,12.6,.8,0,rd); s.box(19.5,8,4.8,7,11,.9,0,cr); s.box(19.5,8,5,7.2,11.2,.4,0,rd)
    for y in(4.5,11.5): s.box(19.5,y,0,.5,.5,4.8,0,cr); s.box(19.5,y,0,2,4,.2,0,'#e8dcc8'); s.box(19.5,y+1.2,0,1.1,.9,1.9,0,rd); s.box(19.5,y+1.2,1.2,1.2,1,.4,0,cr)
    s.box(15.4,-4.5,0,.5,.5,7.5,0,'#6d6a78'); s.box(15.4,-4.5,7.4,5,.6,3.2,0,rd); s.box(15.4,-4.85,8,4,.2,2,0,cr); s.box(15.4,-5,8.6,2,.2,.8,0,tq)
    s.area([(-28,4),(-11,6),(-13,22),(-28,22)],'#cfa27c',4); s.occ.append((-20,14,9)); s.box(-21,18,-3,15,5,6.4,.05,'#f2d9b8',tq,WIN,(2.5,3),tq); s.box(-21,17,3.4,16,8,.4,.05,rd,tq); [s.box(*R2(-21,17,.05,u,-3.7),0,.2,.2,3.4,0,cr) for u in(-7.5,-2.5,2.5,7.5)]; s.area([(-25,7),(-17,7.5),(-16.5,12),(-25,11.5)],'#4fb3bf',2); s.van(-14.2,10.5,1.4,tq); s.van(23,14.5,1.6,'#f2c14e')
    for x,y in((-27,12.5),(-14.6,5.2),(-12,23.6),(15.5,20),(32.5,1)): s.tree(x,y,2.6,'#5f8f6a','palm')
    c='#4f8066'
    def cactus(x,y): o=s.new(); s.cyl(x,y,0,.42,3.8,c,.36,9,oid=o); s.ball(x,y,3.8,.36,c,1,8,PLAIN,o); s.beam((x,y,1.6),(x+1.2,y,1.6),.45,c,o); s.beam((x+1.2,y,1.4),(x+1.2,y,3),.45,c,o); s.beam((x,y,1.2),(x-1.05,y,1.2),.42,c,o); s.beam((x-1.05,y,1),(x-1.05,y,2.5),.42,c,o)
    x,y=-18,38; o=s.new(); [s.beam((x+2*a,y+2*b,0),(x+1.4*a,y+1.4*b,7),.28,'#7a4f3a',o) for a in(-1,1) for b in(-1,1)]; s.cyl(x,y,7,2.4,3.6,cr,n=14,kind=CORR); s.cyl(x,y,10.6,2.7,1.5,rd,.02,14); s.occ.append((x,y,3))
    s.scatter(26,cactus,r=1.3,ks=(5,)); s.scatter(34,lambda a,b:s.ball(a,b,.2,.4+g.random()*.5,['#a89a5e','#c4653f','#8f9a5e'][g.integers(3)],.75,7,PLAIN),r=.7,ks=(5,)); N=s.normals(p)
    for i in range(0,len(p)-40,44):
        x,y=p[i]-N[i]*8.8
        if s.clear(x,y,-1): s.beam((x,y,0),(x,y,8),.3,'#7a4f3a'); s.beam((x-1.3,y,7.2),(x+1.3,y,7.2),.22,'#7a4f3a')
    for x,y in((16.5,12),(-19,5.6),(-22,13),(24,1.5)): s.person(x,y)
    return s,dict(cam=(0,28),sun=(-.75,-.1,.48))
def gothic():
    s=Scene('#cdbf9a',4,seed=37); g=s.rng; st='#d9c49a';rf='#5a6f9c'
    s.area([(-80,20),(-30,22),(-14,17.5),(10,22),(30,30),(80,30),(80,42),(30,41),(10,33),(-14,28),(-30,33),(-80,31)],'#4f8fb5',2)
    p=s.road([(-26,-34),(-12,-14),(3,-2),(6,14),(1,26),(-6,38),(-8,52),(6,62),(18,74),(16,104)],10.5,col='#8f8a95',kerb='#c9b98f',dash=None,edge=False); s.old_marks(p,9); s.car(p,.285,ang=.6,off=.5); N=s.normals(p)
    for e in(-1,1):
        o=s.new(); J=[i for i in range(len(p)) if 16.5<p[i][1]<35.5]
        for i in range(J[0],J[-1],4): a,b=p[i]+N[i]*e*6.6,p[i+4]+N[i+4]*e*6.6; s.beam((*a,.6),(*b,.6),1.1,'#b8a883',o)
        for i in(J[0],J[-1]): q=p[i]+N[i]*e*6.9; s.cyl(*q,0,1.1,3,'#b8a883',n=8); s.cyl(*q,3,1.3,1.8,'#8c3f4a',.02,8)
    x,y=-19.5,66; s.occ+=[(x,y,11),(x,y+12,11),(x,y-8,9)]; s.box(x,y,-3,9,30,18,0,st,kind=WIN,par=(3,9),col2='#a83a55'); s.gable(x,y,15,30,9,6.5,1.5708,rf,st,.4); s.box(x,y,-3,17,30,10,0,st,rf,WIN,(3,5),'#3f7fb0'); s.box(x,y+4,-3,22,8,17,0,st,kind=WIN,par=(2.6,8),col2='#a83a55'); s.gable(x,y+4,14,22,8,6,0,rf,st,.4)
    for e in(-1,1):
        tx,ty=x+e*6,y-15; s.box(tx,ty,-3,5.4,5.4,27,0,st,kind=WIN,par=(2.6,6.5),col2='#3f7fb0'); s.box(tx,ty,24,5.9,5.9,.6,0,'#eadcb5'); s.cyl(tx,ty,24.6,3.1,11,rf,.03,8); [s.cyl(tx+a*2.5,ty+b*2.5,24.6,.6,3.2,st,.02,4) for a in(-1,1) for b in(-1,1)]
        for k in range(5): yy=y-9+k*5.2; s.beam((x+e*8.6,yy,8),(x+e*4.5,yy,13),.5,st); s.box(x+e*8.8,yy,0,.9,1,9,0,st); s.cyl(x+e*8.8,yy,9,.6,1.8,st,.02,4)
    s.cyl(x,y+4,20,2,10,rf,.03,8); s.box(x,y-15.2,0,7,1,17,0,st); s.gable(x,y-15.2,17,7,1,4,0,rf,st,.2); f=y-15.85
    for i in range(12): t=i*.5236; s.new(); s.tri([[[x+2.3*math.cos(t),f,11.5+2.3*math.sin(t)],[x+2.3*math.cos(t+.5236),f,11.5+2.3*math.sin(t+.5236)],[x,f,11.5]]],[[0,-1,0]],['#a83a55','#e0a53a','#3f7fb0'][i%3])
    s.box(x,y-15.8,0,2.6,.3,4.6,0,'#6b3a35'); Wl=['#e8d4a8','#d98f6a','#a9c08a','#e0b060','#c98a9a','#8fb0b8']; Rf=['#a8452f','#8c3f4a','#b5613a']
    for _ in range(3000):
        x,y=g.uniform(-48,50),g.uniform(-9,116); w,d=g.uniform(5.5,8),g.uniform(6,8)
        if s.k_at(x,y)==4 and s.clear(x,y,max(w,d)*.56) and all(s.k_at(x+a,y+b)==4 for a in(-5,5) for b in(-5,5)): s.house(x,y,w,d,g.uniform(5.5,9),facing(p,x,y)+1.5708*g.integers(2),Wl[g.integers(6)],Rf[g.integers(3)],g.uniform(4,5.5),(1.9,2.8),col2='#f2d06a',over=.4); s.occ[-1]=(x,y,max(w,d)*.48)
    s.scatter(36,lambda a,b:(s.tree(a,b,1.5+g.random()*.6,['#4f8f5a','#7fa84f'][g.integers(2)]),s.occ.pop()),r=1.4,ks=(4,)); s.scatter(14,lambda a,b:s.person(a,b),r=.6,ks=(4,))
    for x,y,a in((-19,24.5,.1),(19,31.5,.4)): prism(s,[R2(x,y,a,u*5,v*5) for u,v in((-.5,-.14),(.2,-.18),(.55,0),(.2,.18),(-.5,.14))],0,.8,'#8c3f4a','#c79a68'); s.person(x,y)
    return s,dict(cam=(0,28),sun=(-.5,-.55,.7))
def neon():
    s=Scene('#f2f2ee',4,seed=41); rc='#c9ccd2'; w0='#ffffff'
    p=s.road([(30,-34),(14,-14),(-3,0),(-5,18),(7,32),(7,48),(-6,62),(-8,80),(4,108)],12,col=rc,kerb=w0,dash=w0); s.old_marks(p,12); s.road([(-5,18),(-20,23),(-60,28)],9,rc,w0,w0); s.road([(7,48),(22,52),(60,54)],9,rc,w0,w0); s.car(p,.295,ang=-.62,off=-.6); zebra(s,p,int(len(p)*.475)); zebra(s,p,int(len(p)*.64)); NE=['#ff4fa0','#ffe53b','#4fe0a0','#4fc3ff','#ff9a3b']; g=s.rng
    def tower(x,y,w,d,h,a):
        s.occ.append((x,y,max(w,d)*.52)); c=['#ffffff','#f4f4f0'][g.integers(2)]; n1,n2=g.permutation(5)[:2]; X=lambda u,v:R2(x,y,a,u,v); s.box(x,y,.6,w,d,h-.6,a,c,kind=WIN,par=(1.7,2.7),col2=NE[3] if g.random()<.6 else '#dfe6ee'); s.box(x,y,0,w+.06,d+.06,3.6,a,c)
        for q in((0,-d/2,w,.3),(0,d/2,w,.3),(-w/2,0,.3,d),(w/2,0,.3,d)): s.box(*X(q[0],q[1]),h,q[2],q[3],.6,a,c)
        for v in(-1,1): s.box(*X(0,v*(d/2+.7)),2.8,w*.94,1.5,.25,a,NE[n1]); s.box(*X(0,v*(d/2+.06)),.3,w*.8,.16,2.2,a,NE[3]); s.box(*X(0,v*(d/2+.2)),3.5,w*.9,.3,1.2,a,NE[n2])
        for u in(-1,1):
            for v in(-1,1):
                if g.random()<.8: s.box(*X(u*(w/2-.3),v*(d/2+.75)),5.2,.35,1.3,min(h-5.4,g.uniform(4,9)),a,NE[g.integers(5)])
                if g.random()<.5: s.box(*X(u*(w/2+.75),v*(d/2-.6)),5.5,1.3,.35,min(h-5.6,g.uniform(3,7)),a,NE[g.integers(5)])
        r=g.random()
        if r<.3: s.box(*X(0,0),h+1.2,w*.9,.4,3,a,NE[n1]); [s.box(*X(u*w*.3,0),h,.2,.2,1.2,a,'#555555') for u in(-1,1)]
        elif r<.55: s.cyl(*X(0,0),h+.8,1.4,2.2,w0,n=12,kind=CORR); s.cyl(*X(0,0),h+3,1.5,.8,NE[n2],.03,12)
        elif r<.8: [s.box(*X(i*1.8-1,1),h,1.3,1.3,.9,a,w0) for i in range(2)]
    for _ in range(4000):
        x,y=g.uniform(-46,48),g.uniform(-6,112); w,d=g.uniform(6.5,9),g.uniform(6.5,9)
        if s.k_at(x,y)==4 and s.clear(x,y,max(w,d)*.55+.9): tower(x,y,w,d,g.uniform(8,12) if y<24 else g.uniform(11,20),facing(p,x,y))
    s.scatter(70,lambda a,b:s.person(a,b,NE[g.integers(5)]),r=.35,ks=(4,),x=(-30,32),y=(-10,90)); s.scatter(16,lambda a,b:s.box(a,b,0,1,.8,1.9,0,NE[g.integers(5)]),r=.7,ks=(4,)); s.scatter(16,lambda a,b:(s.tree(a,b,1.2,NE[2]),s.occ.pop()),r=1,ks=(4,))
    o=track3(s,[(-60,50,11),(-40,46,11),(-22,42,11),(-6,40,11),(14,38.5,11),(30,35,11),(46,30,11),(60,24,11)],w0,.9,.7,w0,12,False)
    for k in range(3): a,b=o[22+k*5],o[26+k*5]; s.beam(a+[0,0,1.5],b+[0,0,1.5],2.5,[NE[0],w0,NE[0]][k])
    return s,dict(cam=(0,28),sun=(-.5,-.5,.75))
