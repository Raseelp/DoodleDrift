"""The lap as the game has it: builds it once, then paints it in tiles seen at the game's slant. python lap_bake.py build | peek | tiles <worker> <of>"""
import sys,os,json,time,math
SP=os.environ['SP']; S2,CORE,MAR=44.,2048,128; K=.75  # (painted at 44 px to the metre, kept at half that; a height z shows K*z further up)
os.environ['RW']=os.environ['RH']=str(CORE+2*MAR)
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import numpy as np,cv2
D=SP+'/lap'; os.makedirs(D,exist_ok=True)
def build():
    import lap_scene as L
    t=time.time(); s=L.build(True); T=np.array(s.T,np.float32).reshape(-1,3,3); A=np.array(s.A,np.float32).reshape(len(s.A),-1); d=np.r_[0,np.cumsum(np.hypot(*np.diff(s.p,axis=0).T))]
    for k in('g','gk','gl','gm','gp'): np.save(f'{D}/{k}.npy',getattr(s,k))
    np.savez(D+'/geo.npz',T=T,A=A,hm=s.hm,hr=s.hr,p=s.p,wd=s.wd,river=s.river)
    json.dump(dict(kind=s.kindof,people=s.people,cows=s.cows,smoke=s.smoke,cable=[list(map(float,v)) for v in s.cable],via=[list(map(float,s.via[0])),list(map(float,s.via[1])),float(s.via[2]),float(s.via[3]),float(s.via[4])],occ=[list(map(float,o)) for o in s.occ],box=[s.X0,s.X1,s.Y0,s.Y1,s.R],long=float(d[-1])),open(D+'/lap.json','w'),default=float)
    print('lap m',round(d[-1]),'px',round(d[-1]*15.79),'tris',len(T),'people',len(s.people),'built',round(time.time()-t,1))
def peek():
    """a small picture of it all, to look at"""
    import lap_scene as L
    z=np.load(D+'/geo.npz'); T,A=z['T'],z['A']; q=3.; X0,X1,Y0,Y1,R=json.load(open(D+'/lap.json'))['box']; g=np.load(D+'/g.npy',mmap_mode='r'); gl=np.load(D+'/gl.npy',mmap_mode='r'); w,h=int((X1-X0)*q),int((Y1-Y0)*q); img=cv2.resize(np.array(g[::2,::2]),(w,h),interpolation=cv2.INTER_AREA)[::-1]*(1-.6*cv2.resize(np.array(gl[::2,::2]),(w,h),interpolation=cv2.INTER_AREA)[::-1])[...,None]
    P=np.stack([(T[...,0]-X0)*q,(Y1-T[...,1]-K*T[...,2])*q,-(K*T[...,1]*-1+T[...,2])],-1).astype(float); zb=np.full((h,w),-1e9); tb=np.full((h,w),-1,np.int32); L.raster(P,zb,tb,False); m=tb>=0; sun=np.array([-.62,-.42,.6]); sun/=np.linalg.norm(sun); c=A[np.maximum(tb,0)]; img=np.where(m[...,None],c[...,3:6]*(.55+.45*np.clip(c[...,:3]@sun,0,1))[...,None],img); cv2.imwrite(D+'/peek.png',(np.clip(img,0,1)[...,::-1]*255).astype(np.uint8)); print(img.shape)
if __name__=='__main__': dict(build=build,peek=peek)[sys.argv[1]]() if sys.argv[1] in('build','peek') else __import__('lap_paint').tiles(int(sys.argv[2]),int(sys.argv[3]))
