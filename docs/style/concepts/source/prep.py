import sys,time,os; sys.path.insert(0,os.environ['SP'])
from sc1 import *; from sc2 import *; from sc3 import *; from sv import *
import warnings; warnings.filterwarnings('ignore')
for n in sys.argv[1:]:
    t=time.time(); s,k=globals()[n](); k=dict(dict(D=112,pitch=46),**k); k['cam']=(k['cam'][0],k['cam'][1]+6); B=s.render(**k)
    i=B['col']*(.45+.6*B['shade'])[...,None]*(1-.6*B['mark'])[...,None]+B['paint'][...,None]*.3; i*=np.clip(B['eo']/3,0.1,1)[...,None]*np.clip(B['ec']/2+.2,0,1)[...,None]*(1-.6*B['det'])[...,None]
    cv2.imwrite(f'{SP}/raw_{n}.png',cv2.resize(np.clip(i[...,::-1]*255,0,255).astype(np.uint8),(540,720),interpolation=cv2.INTER_AREA))
    for q in B:
        if B[q].dtype==np.float32 and q!='pos': B[q]=B[q].astype(np.float16)
    np.savez(f'{SP}/b_{n}.npz',**B); print(n,len(s.T),round(time.time()-t,1),flush=True)
