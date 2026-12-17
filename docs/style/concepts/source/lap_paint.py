"""Paints the lap's tiles in coloured pencil. All its noise repeats every tile, so that the strokes run on from one to the next."""
from lap_bake import *
import eng,styles
from eng import *
N=CORE+2*MAR; SUN=(-.62,-.42,.6); PIECE=512
wrap=lambda a:np.pad(a,MAR,mode='wrap')
def pnz(scale,seed,h=None,w=None,oct=3):
    if h is not None: return _nz(scale,seed,h,w,oct)
    r=np.random.default_rng(seed); out=np.zeros((CORE,CORE),np.float32); a=1.
    for o in range(oct):
        n=max(2,int(round(CORE/max(1.,scale/2**o)))); g=r.random((n,n)).astype(np.float32); q=4; k=CORE/n; b=cv2.resize(np.pad(g,q,mode='wrap'),None,fx=k,fy=k,interpolation=cv2.INTER_CUBIC) if n<CORE else np.pad(g,q,mode='wrap'); o0=int(round(q*k)); out+=a*b[o0:o0+CORE,o0:o0+CORE]; a*=.5
    return wrap(np.clip(.5+(out-out.mean())/(out.std()*4.5),0,1))
def pstreak(ang,thin=3,long=90,seed=1):
    f=np.fft.rfft2(np.random.default_rng(seed).normal(0,1,(CORE,CORE))); fy=np.fft.fftfreq(CORE)[:,None]; fx=np.fft.rfftfreq(CORE)[None]; a=math.radians(ang); u=fx*math.cos(a)-fy*math.sin(a); v=fx*math.sin(a)+fy*math.cos(a)
    # (lines run up along the angle, as in styles.py streak)
    g=np.fft.irfft2(f*np.exp(-2*(math.pi**2)*((v*thin*.42)**2+(u*long*.42)**2)),(CORE,CORE)).astype(np.float32); return wrap(np.clip(.5+g/g.std()*.235,0,1))
_nz=eng.nz; _c={}
def memo(f): return lambda *a,**k:_c[(f.__name__,a,tuple(k.items()))] if (f.__name__,a,tuple(k.items())) in _c else _c.setdefault((f.__name__,a,tuple(k.items())),f(*a,**k))
styles.nz=memo(pnz); styles.streak=memo(pstreak)
def pencil(B):
    for k in B:
        if B[k].dtype==np.float64: B[k]=B[k].astype(np.float32)
    B['oid']=B['oid'].astype(np.float32); B['lf']=.6/math.sqrt(.62**2+.42**2+.6**2); dx=(styles.nz(90,201,oct=2)-.5)*9; dy=(styles.nz(90,202,oct=2)-.5)*9
    for k in('col','shade','lam','eo','ec','det','kind','oid','n','gk','g','mark','paint','smoke'):
        lin=B[k].dtype==np.float32 and k not in('oid','n'); a=B[k]; tp=a.dtype; a=a.astype(np.float32) if tp==bool or tp.kind in'iu' else a; a=cv2.remap(a,styles.XX+dx,styles.YY+dy,cv2.INTER_LINEAR if lin else cv2.INTER_NEAREST,borderMode=cv2.BORDER_REPLICATE); B[k]=a>.5 if tp==bool else a.astype(tp)
    return np.clip(styles.s_pencil(B),0,1).astype(np.float32),B['g']
class Crop: pass
def scene(T,A,hm,hr,box,G,X,Y,wide):
    """what is needed for the ground from X to X+wide"""
    import lap_scene as L
    s=object.__new__(L.Game); R=box[4]; x0=max(box[0],int(math.floor(X-8))); x1=min(box[1],int(math.ceil(X+wide+8))); y0=max(box[2],int(math.floor(Y-30))); y1=min(box[3],int(math.ceil(Y+wide+8))); s.X0,s.X1,s.Y0,s.Y1,s.R=x0,x1,y0,y1,R; i0,i1,j0,j1=int((y0-box[2])*R),int((y1-box[2])*R),int((x0-box[0])*R),int((x1-box[0])*R)
    for k in G: setattr(s,k,np.ascontiguousarray(G[k][i0:i1,j0:j1]))
    s.hr=hr; s.hm=np.ascontiguousarray(hm[i0//4:i1//4+1,j0//4:j1//4+1]); s.h=s._h; s.ox=s.oy=0.; s.step=.8; s.lamps=[]; s.smoke=[]; s.shw=125.
    m=(T[...,0].max(1)>X-34)&(T[...,0].min(1)<X+wide+16)&(T[...,1].max(1)>Y-34)&(T[...,1].min(1)<Y+wide+16); s.T=T[m]; s.A=A[m]; return s
def tiles(me,of):
    z=np.load(D+'/geo.npz'); T,A,hm,hr,p=z['T'],z['A'],z['hm'],float(z['hr']),z['p'][::4]; J=json.load(open(D+'/lap.json')); box=J['box']; G={k:np.load(f'{D}/{k}.npy',mmap_mode='r') for k in('g','gk','gl','gm','gp')}; C_=CORE/S2; n=0; t0=time.time(); os.makedirs(D+'/t',exist_ok=True)
    # tile (i,j): x from i*C_, seen height (up) from j*C_
    for j in range(int(box[2]//C_),int(box[3]//C_)+2):
        for i in range(int(box[0]//C_),int(box[1]//C_)+1):
            X,Y=i*C_,j*C_; dx=np.maximum(np.maximum(X-p[:,0],p[:,0]-X-C_),0); dy=np.maximum(np.maximum(Y-p[:,1],p[:,1]-Y-C_),0)
            if np.min(np.maximum(dx-42,dy-62))>0: continue
            n+=1
            if n%of!=me or os.path.exists(f'{D}/t/{i}_{j}.npz'): continue
            g=MAR/S2; s=scene(T,A,hm,hr,box,G,X-g,Y-g,C_+2*g); k=dict(sun=SUN,cam=(X+C_/2,Y+C_/2-6),aff=(X-g,Y+C_+g,S2,K)); a,gr=pencil(s.render(**k)); st=cv2.dilate((~gr).astype(np.uint8),np.ones((5,5),np.uint8)); cr=slice(MAR,MAR+CORE)
            under=a
            if st[cr,cr].any(): b,_=pencil(s.render(bare=True,**k)); w=cv2.GaussianBlur(st.astype(np.float32),(0,0),1.5)[...,None]; under=a*(1-w)+b*w
            f=lambda q:cv2.resize(q[MAR-2:MAR+CORE+2,MAR-2:MAR+CORE+2],(CORE//2+2,CORE//2+2),interpolation=cv2.INTER_AREA)  # (a pixel of the next one all round)
            np.savez(f'{D}/t/{i}_{j}.npz',a=(f(a)*255+.5).astype(np.uint8),u=(f(under)*255+.5).astype(np.uint8),m=(f(st.astype(np.float32))*255+.5).astype(np.uint8)); print(i,j,round(time.time()-t0,1),flush=True)
    print('of',n)
