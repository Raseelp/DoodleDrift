"""What moves on the lap (drawn one by one onto two sheets), what is solid, and all of it packed for the game.
python lap_pack.py sheets | pack <game folder>"""
from lap_paint import *
import lap_scene as L,io,struct
from lap_scene import *
from lap_scene import _man
from PIL import Image
PX=15.79  # page px to the metre
class Bare(L.Game): X0,X1,Y0,Y1,R=0,56,0,56,12; step=2.
def sheet(name,draw):
    """draw(s) returns [(name, x, y, half width, how far down, how far up)] in metres; each is cut out with nothing round it"""
    s=Bare(5,'#ffffff'); s.hm=np.zeros((168,168),np.float32); s.hr=3.; s.h=lambda x,y:np.zeros_like(np.asarray(x,float)); s.p=np.array([[-99.,-99.]]); s.wd=np.array([11.4]); s.live=False
    L_=draw(s); s.smoke=[]; s.shw=80.; X=Y=2.; a,gr=pencil(s.render(sun=SUN,cam=(X+26,Y+26),aff=(X,Y+N/S2,S2,K))); st=cv2.dilate((~gr).astype(np.uint8),np.ones((5,5),np.uint8)).astype(np.float32)
    h=N//2; im=np.dstack([cv2.resize(a,(h,h),interpolation=cv2.INTER_AREA),cv2.resize(st,(h,h),interpolation=cv2.INTER_AREA)]); im=(im*255+.5).astype(np.uint8); out={}; q=S2/2
    for n,x,y,w,dn,up in L_:
        cx,cy=(x-X)*q,(Y+N/S2-y)*q; x0,x1,y0,y1=[int(round(v)) for v in(cx-w*q,cx+w*q,cy-up*q,cy+dn*q)]; x0,y0,x1,y1=max(0,x0),max(0,y0),min(h,x1),min(h,y1); m=im[y0:y1,x0:x1,3]>8
        if not m.any(): print('empty',n); continue
        ys,xs=np.where(m); x1,y1=x0+int(xs.max())+2,y0+int(ys.max())+2; x0,y0=x0+max(0,int(xs.min())-1),y0+max(0,int(ys.min())-1); out[n]=[name,x0,y0,x1-x0,y1-y0,round(cx-x0,1),round(cy-y0,1)]
    return im,out
def small(s):
    o=[]; gx=[0]; row=[4.]
    def place(n,f,w=1.5,dn=1.2,up=4.2,wide=3.1,high=5.2):
        if gx[0]+wide>50: gx[0]=0; row[0]+=high
        x,y=3.6+gx[0]+wide/2-1.2,row[0]; f(x,y); o.append((n,x,y,w,dn,up)); gx[0]+=wide
    for k,do in enumerate(('stand','wave','cheer')):
        for c in range(7): place(f'man{k}{c}',lambda x,y:_man(s,x,y,COAT[c],do,0,z=0,hat=COAT[(c*3+2)%7]),1.1,.7,3.2,2.4,3.9)
    row[0]+=4.6; gx[0]=0
    for c in range(2):
        for k in range(8): place(f'cow{c}{k}',lambda x,y:cow(s,x,y,k*math.pi/4+.2,0,['#a8693f','#f3ece0'][c]),2.5,2.4,3.6,5.6,6.4)
        row[0]+=6.4; gx[0]=0
    hats=['#d0432f','#e8e8e8','#e8a92c','#2f6fa8']; cs=['#e8a92c','#8a4f93','#3f8a5e','#d0432f']
    def skier(x,y,c,hat): _man(s,x,y,c,'cheer',1.57,1.35,.15,hat); [s.beam((x+1.5,y+e,.12),(x-1.6,y+e,.12),.2,'#2f6fa8') for e in(-.28,.28)]
    for k in range(4): place(f'ski{k}',lambda x,y:skier(x,y,cs[k],hats[k]),1.9,.8,3.2,4.4,4.6)
    def duck(x,y): _man(s,x,y,'#f3ece0','cheer',1.57,1.35,.5,'#e0762c'); s.ball(x-.2,y-.1,1.1,1.2,'#f7d34a',.8,10,PLAIN); s.ball(x-1.1,y-.3,1.7,.5,'#f7d34a',1,9,PLAIN); s.ball(x-1.65,y-.35,1.65,.18,'#e0762c',1,7,PLAIN)
    place('ski4',duck,2.2,1,3.4,4.6,4.6); place('bird',lambda x,y:(s.ball(x,y,.2,.5,'#f6f1e4',.7,8,PLAIN),s.ball(x+.45,y,.75,.24,'#3f8a5e',1,7,PLAIN),s.beam((x+.6,y,.72),(x+.95,y,.68),.12,'#e8a92c')),1.3,.7,1.4,3)
    for k,a in enumerate((.15,-.2)): place(f'log{k}',lambda x,y:tcyl(s,(*R2(x,y,a,-2.4,0),.1),(*R2(x,y,a,2.4,0),.1),.45,'#8a5a3a',n=9,cap='#e0b883'),2.9,1.4,1.4,6)
    row[0]+=4.6; gx[0]=0
    # what can be knocked over
    place('snowman',lambda x,y:snowman(s,x,y,1.05,z=0),1.7,1.1,3.6,3.6,5); place('heap',lambda x,y:[s.ball(x+a,y+b,r_*.6,r_,SN,.8,9,PLAIN) for a,b,r_ in((0,0,.95),(-.8,-.2,.6),(.8,-.1,.62),(.1,-.6,.5))],1.7,1.4,1.6,3.6,5)
    place('barrel',lambda x,y:(s.cyl(x,y,0,.45,1.15,'#b5623a',n=12),s.cyl(x,y,.25,.48,.12,'#5a4030',n=12),s.cyl(x,y,.8,.48,.12,'#5a4030',n=12)),.9,.8,1.8,2.4,5); place('crate',lambda x,y:(s.box(x,y,0,1.2,.9,.75,.2,'#c98a52',kind=PLANK),[s.ball(x-.35+.35*(k%3),y-.15+.3*(k//3),.85,.2,['#d0432f','#e8a92c','#6fae4a'][k%3],1,6,PLAIN) for k in range(6)]),1.1,.9,1.5,2.8,5)
    place('skis',lambda x,y:(s.box(x,y,.8,1.9,.14,.14,0,BR),s.box(x,y,0,1.9,.5,.12,0,BR),[s.beam((x-.75+k*.3,y-.15,.1),(x-.75+k*.3,y+.25,2.6),.2,COAT[k%7]) for k in range(6)]),1.3,.8,2.8,3.2,5); place('pot',lambda x,y:(s.cyl(x,y,0,.4,.6,'#b5623a',.5,10),s.ball(x,y,1.0,.55,'#6fae4a',.9,8,LEAF),[s.ball(x+.35*math.cos(t),y-.15+.3*math.sin(t),1.25,.16,['#e8739a','#f2c94c'][int(t*2)%2],1,6,PLAIN) for t in np.arange(0,6,1.1)]),.9,.8,2,2.4,5)
    place('stake',lambda x,y:(s.cyl(x,y,0,.1,2.1,'#e0452f',n=7),s.cyl(x,y,1.5,.13,.4,'#ffffff',n=7)),.6,.5,2.3,1.8,5); place('can',lambda x,y:(s.cyl(x,y,0,.38,.9,'#c9d1d8',n=12),s.cyl(x,y,.9,.38,.25,'#c9d1d8',.2,12),s.cyl(x,y,1.15,.26,.2,'#9aa4ae',n=12)),.8,.7,1.6,2.2,5); place('case',lambda x,y:(s.box(x,y,.05,1.0,.45,.85,.2,'#8a4f93'),s.box(x,y,.9,.35,.12,.14,.2,DK)),.9,.7,1.5,2.4,5); place('hay',lambda x,y:tcyl(s,(x-.7,y,.75),(x+.7,y,.75),.75,'#e0b84e',n=14,cap='#f0d07a'),1.3,1.2,1.9,3,5)
    return o
def big(s):
    o=[]; a=json.load(open(D+'/lap.json'))['via'][3]; cl=['#d0432f','#e8a92c','#2f6fa8','#3f8a5e']
    for j,kind in enumerate(('loco','ski','bike','plain')):
        q=(12.,8.+j*8); X=lambda f,v:R2(*q,a,f,v); zt=.1; c='#b5462f'
        s.box(*q,zt,10.6,2.7,.5,a,DK); s.box(*q,zt+.5,10.6,2.8,1.1,a,'#b5462f'); s.box(*q,zt+1.6,10.5,2.75,1,a,'#35495e','#35495e'); [s.box(*X(f,0),zt+1.6,.5,2.85,1,a,CR) for f in np.arange(-5,5.1,2.5)]; s.box(*q,zt+2.6,10.7,2.85,.4,a,c if kind=='loco' else CR)
        if kind=='loco': s.box(*X(0,0),zt+3,4,1.4,.4,a,'#8d877d'); [s.beam((*X(-1.2+e*1.2,0),zt+3.4),(*X(0,0),zt+4.6),.12,DK) for e in(0,2)]; s.beam((*X(0,-.9),zt+4.6),(*X(0,.9),zt+4.6),.12,DK)
        if kind=='ski': [s.beam((*X(f,-.9+v*.35),zt+3.1),(*X(f+2.2,-.9+v*.35),zt+3.1),.16,cl[(v+k)%4]) for k,f in enumerate((-4,-.9,2.2)) for v in range(6)]
        if kind=='bike':
            for k,f in enumerate((-3.4,-.6,2.2)): [tcyl(s,(*X(f+g,.0),zt+3.75),(*X(f+g,.1),zt+3.75),.62,DK,n=10,cap='#dfe6ee') for g in(0,1.6)]; s.beam((*X(f,.05),zt+3.75),(*X(f+1.6,.05),zt+4.2),.14,cl[k%4]); s.beam((*X(f+.8,.05),zt+3.7),(*X(f+.5,.05),zt+4.7),.14,cl[k%4])
        o.append(('train'+str(j),*q,5.9,2.9,5.4))
    for k in range(4): q=(22.+k*5,8.); s.box(*q,.1,2.5,2.1,2.4,.5,cl[k]); s.box(*q,1.,2.58,2.18,1,.5,'#bfe0ee',cl[k]); s.beam((*q,2.5),(*q,4.1),.14,'#39404c'); o.append((f'cabin{k}',*q,2.0,1.9,4.))
    for k in range(4): # the water wheel, an eighth of the way from one paddle to the next each
        wc=np.array([22.+k*9.2,18.,4.4]); t0=k/4*.5236
        for e in(-.75,.75): [s.beam(wc+[4.2*math.cos(t+t0),e,4.2*math.sin(t+t0)],wc+[4.2*math.cos(t+t0+.5236),e,4.2*math.sin(t+t0+.5236)],.45,'#7a5a40') for t in np.arange(0,6.2,.5236)]; [s.beam(wc+[0,e,0],wc+[4.2*math.cos(t+t0),e,4.2*math.sin(t+t0)],.25,'#8a6543') for t in np.arange(0,6.2,1.0472 if 0 else .5236)]
        for t in np.arange(0,6.2,.5236): q=wc+[3.9*math.cos(t+t0),0,3.9*math.sin(t+t0)]; tt=np.array([math.cos(t+t0),0,math.sin(t+t0)]); s.beam(q-tt*.7+[0,-.8,0],q-tt*.7+[0,.8,0],.9,'#a8774a')
        o.append((f'wheel{k}',wc[0],18.,4.6,1.2,7.6))
    return o
def sheets():
    a,o1=sheet('a',small); b,o2=sheet('b',big); np.savez(D+'/sheets.npz',a=a,b=b); json.dump({**o1,**o2},open(D+'/sprites.json','w'))
    for n,i in(('a',a),('b',b)): q=i[...,3:]/255.; cv2.imwrite(f'{SP}/sh_{n}.png',cv2.resize((i[...,:3]*q+np.array([150,190,150])*(1-q)).astype(np.uint8)[...,::-1],None,fx=.75,fy=.75,interpolation=cv2.INTER_AREA))
def webp(a,q,**k): b=io.BytesIO(); Image.fromarray(a).save(b,'WEBP',quality=q,method=6,**k); return b.getvalue()
def solid():
    """a grid of quarter metres: how far it is to the nearest solid thing (0.1 m steps, 128 is its edge), what hides the car, the kind of ground"""
    z=np.load(D+'/geo2.npz' if os.path.exists(D+'/geo2.npz') else D+'/geo.npz'); T,hm,hr,p,wd=z['T'],z['hm'],float(z['hr']),z['p'],z['wd']; T=T[~z['nosolid']] if 'nosolid' in z.files else T  # (lap_loose.py: without what can be knocked about, and flowers)
    J=json.load(open(D+'/lap.json')); X0,X1,Y0,Y1,R=J['box']; q=4; w,h=int((X1-X0)*q),int((Y1-Y0)*q); gk=cv2.resize(np.load(D+'/gk.npy'),(w,h),interpolation=cv2.INTER_NEAREST)
    c=T.mean(1); gz=hm[np.clip(((c[:,1]-Y0)*hr).astype(int),0,hm.shape[0]-1),np.clip(((c[:,0]-X0)*hr).astype(int),0,hm.shape[1]-1)]; lo,hi=T[...,2].min(1)-gz,T[...,2].max(1)-gz; m=np.zeros((h,w),np.uint8); up=(hi>.5)&(lo<.9); thin=hi-lo
    for t in T[up&((hi<1.6)|(thin>.3))]:
        e=t.copy();
        if (t[:,2].max()-t[:,2].min())>1.2:  # (a wall or a slope: only the part of it near the ground)
            pts=[]
            for a,b in((0,1),(1,2),(2,0)):
                za,zb=t[a,2],t[b,2]
                for k in(.4,.9):
                    if (za-k)*(zb-k)<0: f=(k-za)/(zb-za); pts.append(t[a]+(t[b]-t[a])*f)
                if .4<=za<=.9: pts.append(t[a])
            if len(pts)<2: continue
            e=np.array(pts)
        s_=np.round((e[:,:2]-[X0,Y0])*q*16).astype(np.int32); hull=cv2.convexHull(s_.reshape(-1,1,2)); cv2.fillPoly(m,[hull],1,cv2.LINE_8,4); cv2.polylines(m,[hull],True,1,1,cv2.LINE_8,4)
    road=np.zeros((h,w),np.uint8); away=np.ones((h,w),np.uint8)
    for k in range(len(p)): a=tuple(int(v) for v in np.round((p[k]-[X0,Y0])*q*16)); cv2.circle(road,a,int((wd[k]/2)*q*16),1,-1,cv2.LINE_8,4); cv2.circle(away,a,int(27*q*16),0,-1,cv2.LINE_8,4)
    on=int((m&road).sum()); cs,_=cv2.findContours(m,cv2.RETR_EXTERNAL,cv2.CHAIN_APPROX_NONE)
    for c_ in cs:
        f=np.zeros((h,w),np.uint8) if cv2.contourArea(c_)>40 else None
        if f is None: continue
        cv2.drawContours(f,[c_],-1,1,-1)
        if not (f&road).any(): m|=f
    print('solid cells on the road',on); ys,xs=np.where((m&road)>0); print(sorted({(int(x/q+X0)//4*4,int(y/q+Y0)//4*4) for x,y in zip(xs,ys)})[:20]); water=(gk==2)&(road==0); m[(road>0)&(cv2.erode(road,np.ones((3,3),np.uint8))>0)]=0; m=((m>0)|water|(away>0)).astype(np.uint8)
    d=cv2.distanceTransform(1-m,cv2.DIST_L2,5)/q-cv2.distanceTransform(m,cv2.DIST_L2,5)/q; d=cv2.GaussianBlur(d,(0,0),1.); kind=np.select([road>0,gk==6,gk==3],[0,1,2],3).astype(np.uint8); return np.clip(d*10+128,0,255).astype(np.uint8),kind,J,p,wd
def flat(m):
    """only what is big enough to hide the car stands; flowers and tufts lie on the ground"""
    n,l,s_,_=cv2.connectedComponentsWithStats((m>20).astype(np.uint8),connectivity=8); h,w=m.shape; keep=(s_[:,4]>700)|(s_[:,0]<=2)&(s_[:,4]>60)|(s_[:,1]<=2)&(s_[:,4]>60)|(s_[:,0]+s_[:,2]>=w-2)&(s_[:,4]>60)|(s_[:,1]+s_[:,3]>=h-2)&(s_[:,4]>60); keep[0]=False
    return np.where(cv2.dilate(keep[l].astype(np.uint8),np.ones((5,5),np.uint8))>0,m,0)
def pack(out):
    S=S2/2; d,kind,J,p,wd=solid(); X0,X1,Y0,Y1,R=J['box']; h,w=d.shape; cover=np.zeros((h,w),np.uint8); parts=[]; blob=bytearray(); C_=CORE/S2; import glob
    def put(b): parts.append((len(blob),len(b))); blob.extend(b); return len(parts)-1
    tl=[]; n=PIECE
    for f in sorted(glob.glob(D+'/t/*.npz')):
        i,j=map(int,os.path.basename(f)[:-4].split('_')); z=np.load(D+'/t2/'+os.path.basename(f) if os.path.exists(D+'/t2/'+os.path.basename(f)) else f);  # (t2: painted again without what can be knocked about, lap_loose.py)
        a,u,m=z['a'],z['u'].copy(),flat(z['m']); gone_=cv2.dilate(((z['m']>0)&(m==0)).astype(np.uint8),np.ones((5,5),np.uint8))>0; gone_&=m==0; u[gone_]=a[gone_]; c=cv2.resize(m[1:-1,1:-1],(int(C_*4)+1,)*2,interpolation=cv2.INTER_AREA)[::-1]
        ix,iy=int(round((i*C_-X0)*4)),int(round((j*C_-Y0)*4)); y0,x0=max(0,iy),max(0,ix); q=c[y0-iy:,x0-ix:][:h-y0,:w-x0]; cover[y0:y0+q.shape[0],x0:x0+q.shape[1]]=q
        for r_ in range(2):
            for k in range(2):
                s_=slice(r_*n,(r_+1)*n+2),slice(k*n,(k+1)*n+2); mm=m[s_]; g=u[s_]; px,py=i*C_+k*C_/2,(j+1)*C_-r_*C_/2; near=np.min(np.maximum(np.maximum(px-p[:,0],p[:,0]-px-C_/2)-42,np.maximum(py-C_/2-p[:,1],p[:,1]-py)-60))
                if near>0: continue
                far=cv2.dilate((mm>0).astype(np.uint8),np.ones((9,9),np.uint8)); e=[px,py,put(webp(g,70)),-1]
                if mm.max()>20: v=a[s_].copy(); fill=v[mm>20].mean(0); v[far==0]=fill.astype(np.uint8); e[3]=put(webp(np.dstack([v,mm]),74,alpha_quality=85,exact=True))
                tl.append(e)
    z=np.load(D+'/sheets.npz'); sp=json.load(open(D+'/sprites.json')); sh={k:put(webp(z[k],92,alpha_quality=95,exact=True)) for k in 'ab'}
    knock=[]
    if os.path.exists(D+'/loose.json'):  # (lap_loose.py: the pieces' own pictures, and where they are)
        z=np.load(D+'/loose_sheets.npz'); sh.update({k:put(webp(z[k],92,alpha_quality=95,exact=True)) for k in z.files}); sp.update(json.load(open(D+'/loose_sprites.json')))
        knock=[[e[0],round(e[1],2),round(e[2],2),round(e[3],2),round(e[4],2),round(e[5],2),e[6],e[7],e[8]] for e in json.load(open(D+'/loose.json')) if e[0] in sp]
    at=lambda x,y:cover[min(h-1,max(0,int((y-Y0)*4))),min(w-1,max(0,int((x-X0)*4)))]
    ppl=[q for q in J['people'] if at(q[0],q[1])<90 and np.min(np.hypot(*(p-np.array(q[:2])).T)-wd/2)>1.]; print('people',len(J['people']),'->',len(ppl)); png=lambda a:put(cv2.imencode('.png',a)[1].tobytes()); grid=png(np.dstack([kind*40,cover,d])) # (b,g,r: the game reads r how far, g hidden, b kind)
    step=14/PX; s=np.r_[0,np.cumsum(np.hypot(*np.diff(p,axis=0).T))]; nw=int(round(s[-1]/step)); q=np.arange(nw)*s[-1]/nw; way=np.c_[np.interp(q,s,p[:,0]),np.interp(q,s,p[:,1])]; kn=np.array([['dry','wet','snow','slush','ice'].index(k) for k in J['kind']]); wk=kn[np.minimum(len(p)-1,np.searchsorted(s,q))]; wide=np.interp(q,s,wd)
    z=np.load(D+'/geo.npz'); rv=z['river'][::12]; hz=lambda x,y:float(z['hm'][min(z['hm'].shape[0]-1,int((y-Y0)*float(z['hr']))),int((x-X0)*float(z['hr']))]); hm=z['hm']; hz=lambda x,y:float(hm[int((y-Y0)*float(z['hr'])),int((x-X0)*float(z['hr']))])
    run=[[x,306-.0*x,max(0.,hz(x,306.)) if x>205 else 0.] for x in np.arange(240,186,-1.5)]
    # loose things beside the road, where there is room for them
    g=np.random.default_rng(8); U=__import__('lap_scene').LAP; U=[int(np.argmin(np.hypot(*(way-np.array(c[:2])).T))) for c in U]+[nw]; U[0]=0; sets=[(np.interp(a,range(len(U)),U),np.interp(b,range(len(U)),U),t) for a,b,t in((0,6.2,['pot','crate','barrel']),(6.2,8,['barrel','crate']),(8,10.5,['hay','can','hay']),(10.5,16,['snowman','heap','stake','heap']),(16,21,['case','pot','case']),(21,26.5,['skis','heap','stake']),(26.5,32.4,['barrel','crate','barrel']),(32.4,39,['snowman','heap','stake']),(39,46,['can','pot','hay']))]; loose=[]; N_=np.c_[-np.gradient(way[:,1]),np.gradient(way[:,0])]; N_/=np.hypot(*N_.T)[:,None]; k=24
    while k<nw-8:
        nm=next(t for a,b,t in sets if a<=k<=b); e=g.choice([-1,1]); t=nm[g.integers(len(nm))]
        for m_ in range(g.integers(1,4) if t!='snowman' else 1):
            i=(k+m_*int(g.integers(2,4)))%nw; x,y=way[i]+N_[i]*e*(wide[i]/2+1.9+g.random()*1.6)
            if d[int((y-Y0)*4),int((x-X0)*4)]>128+11 and at(x,y)<40 and np.min(np.hypot(*(way-[x,y]).T))>wide[i]/2+1.4: loose.append([t,float(x),float(y)])
        k+=int(g.integers(9,19))
    r2=lambda v:round(float(v),2); head=dict(px=PX,texel=S2/2,k=K,box=[X0,Y0,X1,Y1],grid=grid,tiles=[[round(float(a),5),round(float(b),5),c,e] for a,b,c,e in tl],piece=PIECE,parts=parts,sheets=sh,sprites=sp,way=[[r2(a),r2(b)] for a,b in way],kind=[int(v) for v in wk],wide=[r2(v) for v in wide],people=[[r2(x),r2(y),['stand','wave','cheer'].index(do),c,r2(zz)] for x,y,do,c,zz in ppl],cows=[[r2(x),r2(y),r2(a)] for x,y,a in J['cows']],puffs=[[r2(v) for v in q[:3]] for k_,q in enumerate(J['smoke']) if q[2]>5 and (k_==0 or math.dist(q[:2],J['smoke'][k_-1][:2])>2.5)],cable=J['cable'],via=J['via'],river=[[r2(a),r2(b)] for a,b in rv],run=[[r2(v) for v in q] for q in run],loose=[[a,r2(b),r2(c)] for a,b,c in loose])
    head['knock']=knock
    hb=json.dumps(head,separators=(',',':')).encode(); os.makedirs(out,exist_ok=True); open(out+'/lap.bin','wb').write(struct.pack('<I',len(hb))+hb+bytes(blob)); print('tiles',len(tl),'over',sum(e[3]>=0 for e in tl),'loose',len(loose),'MB',round((len(hb)+len(blob))/1e6,1),'head kB',len(hb)//1000,'way',nw)
    o=cv2.resize(np.dstack([kind*60,cover//2,d])[::-1],None,fx=.5,fy=.5,interpolation=cv2.INTER_AREA); cv2.imwrite(SP+'/solid.png',o)
if __name__=='__main__': sheets() if sys.argv[1]=='sheets' else pack(sys.argv[2])
