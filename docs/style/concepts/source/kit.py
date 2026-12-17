from eng import *
def prism(s,pts,z,h,col,top=None,kind=0,par=(0,0),col2=None,oid=None,taper=1):
    oid=oid or s.new(); p=np.array(pts,float); c=p.mean(0); q=c+(p-c)*taper; n=len(p); Z=np.array([0,0,1.])
    if np.sum(p[:,0]*np.roll(p[:,1],-1)-np.roll(p[:,0],-1)*p[:,1])<0: p=p[::-1];q=q[::-1]
    for i in range(n):
        j=(i+1)%n; a,b=np.r_[p[i],z],np.r_[p[j],z]; d,e=np.r_[q[i],z+h],np.r_[q[j],z+h]; U=b-a; w=np.linalg.norm(U); U/=w; nn=np.cross(b-a,d-a); nn/=np.linalg.norm(nn)+1e-9
        s.tri([[a,b,e],[a,e,d]],[nn,nn],col,kind,par,col2,oid,0,(a,U,Z,w,h)); s.tri([[np.r_[q.mean(0),z+h],d,e]],[Z],top or col,0,(0,0),None,oid)
    return oid
def R2(x,y,a,u,v): return x+u*math.cos(a)-v*math.sin(a),y+u*math.sin(a)+v*math.cos(a)
def track3(s,pts,col,w=.9,t=.22,post='#9aa0aa',every=10,ties=True):
    p=np.array(pts,float); o=[]
    for i in range(1,len(p)-2):
        for k in np.linspace(0,1,10,endpoint=False): o.append(.5*(2*p[i]+(-p[i-1]+p[i+1])*k+(2*p[i-1]-5*p[i]+4*p[i+1]-p[i+2])*k*k+(-p[i-1]+3*p[i]-3*p[i+1]+p[i+2])*k**3))
    o=np.array(o); g=np.gradient(o,axis=0); N=np.c_[-g[:,1],g[:,0],0*g[:,0]]; N/=np.linalg.norm(N,axis=1)[:,None]+1e-9; a=s.new()
    for e in(-1,1):
        for i in range(len(o)-1): s.beam(o[i]+N[i]*e*w,o[i+1]+N[i+1]*e*w,t,col,a)
    if ties:
        for i in range(0,len(o),2): s.beam(o[i]-N[i]*w,o[i]+N[i]*w,t*.8,post,a)
    b=s.new()
    for i in range(0,len(o),every):
        if o[i][2]>1.5 and s.clear(o[i][0],o[i][1],-1):
            for e in(-1,1): s.beam(np.r_[(o[i]+N[i]*e*w*1.6)[:2],0],o[i]+N[i]*e*w,.24,post,b)
    return o
def zebra(s,p,j,m=3):
    d=p[j+2]-p[j-2]; d/=np.hypot(*d); n=np.array([-d[1],d[0]])
    for k in range(-m,m+1): s.stroke(s.gp,np.array([p[j]+n*k*1.5-d*1.8,p[j]+n*k*1.5+d*1.8]),.75,1)
def facing(p,x,y):
    j=np.argmin(np.hypot(p[:,0]-x,p[:,1]-y)); t=p[min(j+2,len(p)-1)]-p[max(j-2,0)]; return math.atan2(t[1],t[0])
