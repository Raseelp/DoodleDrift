import sys,os,time; sys.path.insert(0,os.environ['SP'])
from eng import *
import warnings; warnings.filterwarnings('ignore')
YY,XX=np.mgrid[0:H,0:W].astype(np.float32)
def lum(c): return c[...,0]*.3+c[...,1]*.59+c[...,2]*.11
def sat(c,k): l=lum(c)[...,None]; return np.clip(l+(c-l)*k,0,1)
def mix(a,b,t): t=t[...,None] if np.ndim(t)==2 else t; return a*(1-t)+b*t
C=lambda c:hexc(c)
def warp(a,amp,scale,seed):
    dx=(nz(scale,seed,oct=2)-.5)*2*amp*2; dy=(nz(scale,seed+1,oct=2)-.5)*2*amp*2; return cv2.remap(a,XX+dx,YY+dy,cv2.INTER_LINEAR,borderMode=cv2.BORDER_REPLICATE)
def shift(a,dx,dy): return cv2.warpAffine(a,np.float32([[1,0,dx],[0,1,dy]]),(W,H),borderMode=cv2.BORDER_REPLICATE)
def line(d,w,var=.45,seed=5,scale=70): t=w*(1-var+2*var*nz(scale,seed,oct=2)); return 1-ss(t-.7,t+.9,d)
def streak(ang,thin=3,long=90,seed=1):
    S=int(math.hypot(W,H))+8; r=np.random.default_rng(seed); g=r.random((S//thin+2,S//long+3)).astype(np.float32); g=cv2.resize(g,(S,S),interpolation=cv2.INTER_CUBIC)
    M=cv2.getRotationMatrix2D((S/2,S/2),ang,1); M[0,2]-=(S-W)/2; M[1,2]-=(S-H)/2; return np.clip(cv2.warpAffine(g,M,(W,H),borderMode=cv2.BORDER_REFLECT),0,1)
def hatch(ang,per,w,seed=3,wob=.9):
    a=math.radians(ang); c=XX*math.cos(a)+YY*math.sin(a)+(nz(130,seed,oct=2)-.5)*per*wob*2.5; d=np.abs(np.mod(c,per)-per/2); return 1-ss(w-.8,w+.8,d)
tooth=None
def grain():
    global tooth
    if tooth is None: tooth=np.clip(nz(3.2,91,oct=1)*.6+nz(8,92,oct=1)*.4,0,1)
    return tooth
def tone(B,a=.35): return a+(1-a)*B['shade']
def hsh(i,k=1.): return np.mod(np.sin(i*12.9898*k+4.1)*43758.5453,1).astype(np.float32)
def facekey(B): n=np.round(B['n']*2.4); return B['oid']*7.13+n[...,0]*1.7+n[...,1]*3.1+n[...,2]*5.3
def stitch(src,ang,wd,ln_,seed,jit=.5):
    a=math.radians(ang); ca,sa=math.cos(a),math.sin(a); u=XX*ca+YY*sa; v=-XX*sa+YY*ca; i=np.floor(v/wd); off=hsh(i+seed*17.)*ln_; j=np.floor((u+off)/ln_); uc=(j+.5)*ln_-off; vc=(i+.5)*wd; x=uc*ca-vc*sa; y=uc*sa+vc*ca
    return [cv2.remap(q,x.astype(np.float32),y.astype(np.float32),cv2.INTER_NEAREST,borderMode=cv2.BORDER_REPLICATE) for q in src],np.mod(v,wd)/wd,np.mod(u+off,ln_)/ln_,hsh(i*3.3+j*7.7+seed)
def glow(img,s): k=8; q=cv2.resize(img,(W//k,H//k),interpolation=cv2.INTER_AREA); return cv2.resize(cv2.GaussianBlur(q,(0,0),s/k),(W,H),interpolation=cv2.INTER_CUBIC)
def allines(B,wo=2.6,wc=1.5,wd=.8,seed=5): return np.maximum.reduce([line(B['eo'],wo,seed=seed),line(B['ec'],wc,seed=seed+3),B['det']*wd])

def s_black(B):
    g=grain(); bg=C('#14161c')*(1+(nz(5,3)-.5)[...,None]*.5); col=sat(np.clip(B['col'],.03,1)**.62,1.35); li=1.25*B['light']/(1+.55*B['light'])*1.5+B['lam'][...,None]*(.35+.65*B['lit'][...,None])*C('#7f9ad6')*np.where(B['g'],.2,.62)[...,None]+.06; I=np.clip(lum(li),0,1.3); st=np.where(hsh(facekey(B))>.5,streak(38,5,120,2),streak(-30,5,120,4))
    emi=B['emi']; cov=ss(.0,.5,I*1.15+emi-g*.62+(st-.5)*.35); tint=li/(li.max(-1,keepdims=True)+.05); pc=np.clip(col*(tint*.6+.5),0,1); pc=np.where((emi>.3)[...,None],C('#ffd987')*1.05,pc); pc=np.where(B['car'][...,None],np.clip(sat(B['col']**.6,1.3)*1.1,0,1),pc); cov=np.maximum(cov,B['car']*(.45+.5*B['shade'])*ss(0,.5,1-g*.7)); out=mix(bg,pc,cov*.93)
    src=(emi[...,None]*C('#ffc864')+B['light']**2*C('#ffcf86')*.0).astype(np.float32); w=B['gk']==2; k=8; q=cv2.resize(src+B['light']*.35*(~w)[...,None]*0+src,(W//k,H//k),interpolation=cv2.INTER_AREA); ref=cv2.resize(cv2.GaussianBlur(q,(0,0),sigmaX=1.6,sigmaY=26),(W,H)); rip=ss(.42,.62,nz(22,8,oct=2)*.5+streak(3,9,150,9)*.5); out=np.where(w[...,None],out*.55+C('#2a5a8c')*.62*(.5+rip[...,None]*.7)+ref*4*rip[...,None],out)
    ln=allines(B,2.4,1.5,.65); lc=mix(C('#dfe6f2')*np.ones(3,np.float32),np.clip(sat(col,1.2)*1.15,0,1),np.full((H,W),.35)); br=np.clip(.45+I*.8,0,1); out=mix(out,lc*br[...,None],ln*ss(.05,.5,1.05-g)*.95); out=mix(out,C('#e6ebf2'),B['paint']*.8*ss(.0,.4,.95-g)*np.clip(.35+I,0,1)); out=mix(out,C('#aab3c4'),B['mark']*.62*ss(.1,.5,1-g)); out=mix(out,C('#cfd6e4'),B['smoke']*.3*ss(.25,.7,1.1-g))
    return np.clip(out+glow(src,16)*.9+glow(src,70)*1.3,0,1)

def s_parcel(B):
    g=grain(); base=C('#bd9a70')*(1+(nz(260,2)-.5)[...,None]*.14+(nz(3,3)-.5)[...,None]*.16); f=np.zeros((H,W),np.float32); r=np.random.default_rng(1)
    for _ in range(5200): x,y=r.integers(W),r.integers(H); a=r.random()*6.3; L=r.uniform(8,34); cv2.line(f,(x,y),(int(x+L*math.cos(a)),int(y+L*math.sin(a))),float(r.choice([-1,1])*r.uniform(.3,1)),1,cv2.LINE_AA)
    base=base*(1+.13*f[...,None]); T=B['shade']; l=lum(B['col']); c=B['col']; red=ss(.16,.34,c[...,0]-c[...,1])*(c[...,0]>.42); red=np.maximum(red*(l<.5),B['car']*red); ink=C('#2a1d18'); out=base.copy()
    road=(B['gk']==1); out=mix(out,out*C('#c79f7c'),road*.7); dark=np.clip(.62-l,0,1)*1.1*(red<.3); out=mix(out,ink,dark*(.7+.3*streak(20,6,110,3))*.62*~road)
    ch=ss(.15,.75,ss(.35,.9,T)*(.5+.8*l)+(streak(-28,5,130,5)-.5)*.3-g*.42)*(red<.4); ch*=np.where(B['g'],np.where(road,.12,.34),1.25); out=mix(out,C('#f7efe0'),ch*.88); out=mix(out,C('#a83222')*(.82+.3*T[...,None]),red*ss(-.1,.35,1.02-g*.75)*.9); out=mix(out,C('#f7efe0'),(B['bolt']|(B['emi']>.5))*.95)
    sh=1-B['lit']; s1=1-ss(.28,.5,T); h=np.maximum(hatch(48,15,2.1,3)*np.maximum(s1,sh)*.85,hatch(-38,15,1.8,4)*(1-ss(.05,.3,T+B['lit']*.35))*.75); out=mix(out,ink,np.clip(h,0,1)*.8*(~B['car'])); out=mix(out,ink,np.clip(sh*B['g'],0,1)*.2)
    out=mix(out,ink,B['mark']*.72*ss(0,.4,1.05-g)); out=mix(out,C('#f7efe0'),B['smoke']*.62*ss(.2,.7,1.1-g)); ln=allines(B,3.2,1.7,.8); ln=np.maximum(ln,warp(line(B['eo'],1.2),4,120,40)*.6); return mix(out,ink,ln*.94)

def s_pencil(B,eve=False):
    g=grain(); T=tone(B,.0); k=hsh(facekey(B)); st=np.select([k<.34,k<.67],[streak(52,5,110,2),streak(-35,5,110,3)],streak(8,5,110,4)); st2=streak(64,6,130,7); paper=C('#fcfbf7')*(1+(nz(4,5)-.5)[...,None]*.03); c=sat(B['col'],1.45); l=lum(B['col']); white=ss(.82,.95,l)*(c.max(-1)-c.min(-1)<.16)
    press=np.clip(.52+(1-T)*.3+(.6-l)*.35,0,1)*(1-white*.82); cov=ss(.02,.42,press+(st-.5)*.75-g*.5); out=mix(paper,np.clip(c*.94,0,1),cov*.9); cov2=ss(.1,.5,press*.8+(st2-.5)*.8-g*.5); out=out*mix(np.ones(3,np.float32),np.clip(c*.5+.48,0,1),cov2*.55)
    shd=np.clip(1-T,0,1); sg=B['g']&(B['gk']==6); lf=B['lf'] if 'lf' in B else np.median(B['lam'][sg]) if sg.any() else .7; shd=np.where(sg,np.clip(shd+(lf-B['lam'])*1.5-.05,0,1),shd); s=ss(.2,.62,shd*.85+(streak(40,5,120,9)-.5)*.7-g*.4); out=out*mix(np.ones(3,np.float32),C('#7c86bd'),s*.62); lc=np.clip(sat(B['col'],1.5)*.34+np.array([.05,.04,.1]),0,1); ln=np.maximum(allines(B,2.6,1.6,.75),warp(line(B['eo'],1.1),4,110,60)*.55); out=mix(out,lc,ln*ss(-.1,.35,1.02-g)*.92)
    out=mix(out,C('#4a4f66'),B['mark']*.72*ss(0,.5,1.05-g+(st2-.5)*.6)); out=mix(out,paper,B['paint']*.9); out=mix(out,paper,B['smoke']*.8*ss(.1,.6,1.1-g))
    if eve:
        li=1.5*B['light']/(1+.5*B['light']); L_=np.clip(lum(li),0,1); dk=mix(C('#56639f')*(1+.5*(streak(48,6,130,21)-.5))[...,None],np.ones(3,np.float32),ss(0,.75,L_+(st-.5)*.22)); wm=mix(np.ones(3,np.float32),C('#ffd08a'),ss(.05,.8,L_)*.75); out=out*dk*wm; em=B['emi']; out=mix(out,np.clip(B['col']*1.1,0,1),em*.97); e3=(em[...,None]*C('#ffb85c')).astype(np.float32); out=out+glow(e3,14)*.8+glow(e3,60)*1.1
    return out

def s_sunset(B):
    col=warp(B['col'],3,60,11); T=warp(B['shade'],4,70,13); l=lum(col); v=np.clip(T*.75+l*.45-.1,0,1)[...,None]; a,b,c_,d=C('#5b3a6e'),C('#b5507a'),C('#f08a5c'),C('#ffdc9c'); gr=np.where(v<.33,a+(b-a)*(v/.33),np.where(v<.66,b+(c_-b)*((v-.33)/.33),c_+(d-c_)*((v-.66)/.34))); warm=np.clip(col*np.array([1.16,.92,.82])*(.4+.72*T[...,None])+np.array([.10,.02,.12])*(1-T[...,None]),0,1); out=gr*.5+warm*.5
    w=B['gk']==2; gy=ss(.5,1.,YY/H)[...,None]; wc=C('#f7a072')*(1-gy)+C('#7a4f8e')*gy; rip=ss(.5,.64,streak(4,10,170,9)*.6+nz(30,3)*.4); wc=mix(wc,C('#ffe3a6'),rip*.75); out=np.where(w[...,None],wc*.85+out*.15,out)
    e=np.minimum(B['eo'],B['ec']); pig=.2*np.exp(-e/5.)-.0; bl=nz(240,21,oct=4); bl2=nz(60,23,oct=3); dens=1+(bl-.5)*.75+(bl2-.5)*.3+pig*1.6; ring=np.exp(-((bl-.56)/.012)**2)*.22; dens+=ring; gran=(nz(2.6,31,oct=1)-.5)*.16*(1-v[...,0]); paper=C('#fff6e6'); out=paper*np.clip(out/paper,.03,1)**np.clip(dens+gran,.4,1.9)[...,None]
    sp=ss(.70,.80,streak(12,4,60,41)*.5+nz(3,42,oct=1)*.5)*ss(.6,.95,T)*(e>3); out=mix(out,paper,sp*.55); sun=np.exp(-(((XX-W*.04)/(W*.75))**2+((YY-H*.02)/(H*.42))**2)); out=1-(1-out)*(1-sun[...,None]*C('#ffbe6a')*.42); out=mix(out,C('#4a2c52'),B['mark']*.6*(.6+.7*bl2)); out=mix(out,paper,np.clip(B['bolt']*.95+(hsh(B['oid']*1.)>.45)*B['win']*0,0,1)); lit=B['win']*(hsh(np.floor(B['pos'][...,0]/1.9)*3+np.floor(B['pos'][...,2]/2.9)*7+B['oid'])>.55); out=mix(out,C('#ffd777'),lit*.85)
    ln=np.maximum.reduce([line(B['eo'],1.5,.6),line(B['ec'],1.,.6)*.8,B['det']*.5]); out=mix(out,C('#46284a'),ln*.62); out=mix(out,C('#fff0dc'),B['smoke']*.6); ed=np.minimum.reduce([XX,YY,W-XX,H-YY])+(nz(90,77)-.5)*70+(nz(18,78)-.5)*18; m=ss(34,40,ed); rim=np.exp(-((ed-44)/9)**2)*.18; return mix(paper*(1+(nz(4,5)-.5)[...,None]*.04),out*(1-rim[...,None]),m)

def s_cut(B):
    k=facekey(B); n=B['n']; lv=np.round(B['lam']*2.2)/2.2; c=sat(B['col'],1.18)*(.72+.3*lv[...,None]); c=np.where(B['g'][...,None],sat(B['col'],1.15),c); c*=(1+(hsh(B['oid']*1.)-.5)[...,None]*.06); fib=(nz(2.4,3,oct=1)-.5)*.07+(nz(26,4)-.5)*.05+(streak(70,3,40,6)-.5)*.05; out=c*(1+fib[...,None]); ht=np.select([B['gk']==2,B['gk']==1,B['gk']==4],[0,3,2],1).astype(np.float32); z=B['dep']
    sh=np.zeros((H,W),np.float32)
    for dx,dy,a in((5,7,.5),(11,16,.34),(19,27,.2)):
        z2=shift(z,dx,dy); h2=shift(ht,dx,dy); g2=shift(B['g'].astype(np.float32),dx,dy)>.5; m=((z2<z-.35-z*.002)&~g2)|((h2>ht)&g2&B['g']&(dx<12)); sh=np.maximum(sh,cv2.GaussianBlur(m.astype(np.float32),(0,0),dx*.35+1)*a)
    soft=cv2.GaussianBlur(1-B['lit'],(0,0),9)*B['g']; out*=(1-sh*.95)[...,None]; out*=(1-soft*.16)[...,None]; z2=shift(z,-3,-3); out=np.clip(out,0,1); e=np.minimum(B['eo'],B['ec']); rim=(1-ss(1.2,2.6,e)); out=mix(out,np.clip(out*1.28+.12,0,1),rim*.75); out=mix(out,out*.72,B['det']*.28*(~B['g'])); mk=ss(.3,.5,B['mark']); out=mix(out,C('#4b4762')*(1+fib[...,None]),mk*.85); out=mix(out,C('#fffaf0')*(1+fib[...,None]),ss(.4,.6,B['paint'])); p=ss(.62,.7,B['smoke']); ps=np.clip(shift(cv2.GaussianBlur(p,(0,0),5),7,10)-p,0,1); out*=(1-ps*.4)[...,None]; return np.clip(mix(out,C('#fffaf0')*(1+fib[...,None]),p*.95),0,1)

def s_print(B):
    paper=C('#f3ead6')*(1+(nz(5,3)-.5)[...,None]*.05); R=C('#d8412c');G=C('#12473d'); p0=C('#f3ead6'); cc=np.where((B['gk']==1)[...,None],C('#93a898'),B['col']); gn=(cc[...,1]>cc[...,0]+.04)&~B['g']; t=np.clip(cc*(.5+.62*B['shade'])[...,None]*np.where(gn,.62,1.08)[...,None],.02,1); D=-np.log(np.clip(t/p0,.02,1)); a=-np.log(R/p0);b=-np.log(G/p0); aa,bb,ab=a@a,b@b,a@b; da,db=D@a,D@b; det=aa*bb-ab*ab; r=(da*bb-db*ab)/det; g=(db*aa-da*ab)/det; g=np.where(r<0,db/bb,g); r=np.where(g<0,da/aa,r); r=np.clip(r,0,1);g=np.clip(g,0,1); r=np.where(B['car'],np.where(B['bolt'],0,np.clip(r*1.3,0,1)),r)
    r=np.where(r>.78,1,r); g=np.where(g>.86,1,g); r=np.where(r<.07,0,r); g=np.where(g<.05,0,g)
    def dots(d,ang,per):
        q=math.radians(ang); u=(XX*math.cos(q)+YY*math.sin(q))*math.pi*2/per; v=(-XX*math.sin(q)+YY*math.cos(q))*math.pi*2/per; s=.5+.25*(np.cos(u)+np.cos(v)); return np.where(d>=.999,1,ss(-.09,.09,d-(1-s))*(d>0))
    rr=dots(r,22,11.5); gg=dots(g,67,11.5); ln=allines(B,3.4,2.,.85); gg=np.maximum.reduce([gg,ln,B['mark']*.85,ss(.2,.6,B['det'])*B['g']]); keep=1-np.maximum(B['paint'],ss(.3,.5,B['smoke'])); rr*=keep; gg*=np.maximum(keep,ln); sp=ss(.2,.33,nz(5,61,oct=2))*(.9+.1*nz(200,62)); sp2=ss(.17,.3,nz(6,63,oct=2)); rr=shift(rr.astype(np.float32),9,-6)*sp; gg=gg*sp2
    out=paper*mix(np.ones(3,np.float32),R/p0*1.02,rr*.96)*mix(np.ones(3,np.float32),G/p0,gg*.95); m=ss(0,3,np.minimum.reduce([XX,YY,W-XX,H-YY])-52); return mix(paper,out,m)

def s_wood(B):
    P=np.array([C(x) for x in('#26405e','#4f7f9c','#a9c6c4','#efe4c6','#d8c79c','#c8432c','#e9a9a6','#6f8f6a','#3c5a48','#8f8676','#b98a55','#2b2a30','#f8f2df','#3f5a80')]); w=np.array([3,4,2.]); c=B['col']; q=c.reshape(-1,3)[:,None,:]*w; out=np.zeros((H*W,3),np.float32)
    for i in range(0,H*W,400000): out[i:i+400000]=P[((q[i:i+400000]-P*w)**2).sum(-1).argmin(1)]
    out=out.reshape(H,W,3); out=np.where((B['gk']==1)[...,None],C('#c9bfa6'),out); out=np.where(((B['gk']==0))[...,None],C('#ecdfbd'),out); dk=(B['shade']<.35)&~B['g']; out=np.where(dk[...,None],out*C('#a3abc0'),out); out=mix(out,out*C('#a9adc4'),(1-B['lit'])*B['g']*.85); wa=B['gk']==2; x,y=B['pos'][...,0],B['pos'][...,1]; sh=ss(-19,-34,x+(nz(200,3)-.5)*5); base=mix(C('#8fb9bd')*np.ones(3,np.float32),C('#1f3f66'),sh)
    s=2.6; j=np.floor(y/(s*.5)); best=np.zeros((H,W),np.float32); done=np.zeros((H,W),bool)
    for dj in(0,-1,-2):
        jj=j+dj; ox=np.mod(jj,2)*s*.5; ux=np.mod(x-ox+s*.5,s)-s*.5; r=np.hypot(ux,(y-jj*s*.5))/(s*.5)
        ins=(r<1)&~done; arc=np.maximum.reduce([1-ss(.03,.07,np.abs(r-v)) for v in(.94,.66,.38)]); best=np.where(ins,arc,best); done|=ins
    base=mix(base,C('#f3ecd6'),best*.72); out=np.where(wa[...,None],base,out); k=cv2.distanceTransform(wa.astype(np.uint8),cv2.DIST_L2,5); foam=wa&(k<26+(nz(40,9)-.5)*34); out=np.where(foam[...,None],C('#f8f2df'),out); fl=(1-ss(1.5,3.2,np.abs(k-(26+(nz(40,9)-.5)*34))))*wa
    wg=streak(87,4,700,5)*.5+streak(90,9,1400,6)*.5; out*=(1+(wg-.5)*.17+(nz(3,8,oct=1)-.5)*.05)[...,None]; top=ss(.16,0,YY/H)[...,None]; out=mix(out,out*C('#8c9cc0')*1.0,top[...,0]*.75); bot=ss(.88,1,YY/H); out=mix(out,out*C('#e6b590'),bot*.6); ink=C('#1b2338'); out=mix(out,C('#5d5a62'),ss(.25,.5,B['mark'])*.72); p=ss(.3,.36,B['smoke']); pe=1-ss(1.4,3.2,cv2.distanceTransform((np.abs(p-.5)>.45).astype(np.uint8),cv2.DIST_L2,5)); out=mix(out,C('#f8f2df'),p); ln=np.maximum.reduce([line(B['eo'],3.3,.6,7),line(B['ec'],2.1,.6,8),B['det']*.7,fl,pe]); ln*=ss(.12,.26,nz(6,66,oct=2)); return np.clip(mix(out,ink,ln*.95),0,1)

def s_chalk(B):
    g=grain(); sm=streak(-18,60,900,3)*.6+nz(300,4)*.4; bd=C('#2c4a40')*(1+(sm-.5)[...,None]*.42+(nz(3,5,oct=1)-.5)[...,None]*.1)+ss(.55,.9,streak(24,26,700,8))[...,None]*.035; T=B['shade']; c=np.clip(sat(B['col'],1.5)*.62+.4,0,1); st=np.where(hsh(facekey(B))>.5,streak(33,9,150,2),streak(-40,9,150,4)); l=lum(B['col']); a=(.2+.42*T)*(.5+.6*l)*np.where(B['g'],.42,1); a=np.where(B['gk']==1,.06,a); a=np.where(B['car'],.78,a); cov=ss(.12,.62,a+(st-.5)*.5-g*.42+.12); cov=np.where(a<.1,cov*.35,cov); out=mix(bd,c,cov*.82); gk=B['gk']
    w=C('#f4f3ea'); d1=line(B['eo'],3.2,.5); d2=warp(line(B['eo'],1.7,.5,12),6,150,50); ln=np.maximum.reduce([d1,d2*.6,line(B['ec'],2.1,.5)*.85,B['det']*.62]); drop=ss(.0,.42,1.0-g*1.0+(nz(40,15)-.5)*.35); out=mix(out,mix(w*np.ones(3,np.float32),c,np.where(B['car'],.15,.22).astype(np.float32)*np.ones((H,W),np.float32)),ln*drop*.95); out=mix(out,w,B['paint']*drop*.95); out=mix(out,w,B['mark']*.5*ss(.2,.6,1-g+(st-.5)*.7)); out=mix(out,w,B['smoke']*.7*ss(.2,.75,1.1-g)); dust=glow((ln*.9+cov*.35).astype(np.float32),22); return np.clip(out+dust[...,None]*.075,0,1)

def s_thread(B):
    c=np.clip(sat(B['col'],1.35)*(.58+.5*B['shade'])[...,None],0,1); c=np.where(B['g'][...,None]&(B['gk']==1)[...,None],c*1.06,c); c=mix(c,C('#4a3f3a'),B['mark']*.85); c=mix(c,C('#f7f1e2'),B['paint']); c=mix(c,C('#f7f1e2'),ss(.3,.5,B['smoke'])*.9); c=mix(c,c*.45,B['det']*.5).astype(np.float32); k=hsh(facekey(B)); base=C('#d9cdb0')*(1+.12*np.sin(XX*math.pi/3.5)*np.sin(YY*math.pi/3.5)+(nz(5,3)-.5)*.1)[...,None]
    o=np.where(B['g'],np.select([B['gk']==1,B['gk']==6,B['gk']==2],[0,1,2],3),4+np.floor(k*3.99)); o=np.where(B['car'],8,o).astype(np.float32); out=base.astype(np.float32).copy(); hit=np.zeros((H,W),bool)
    for m,(ang,wd,L) in enumerate(((12,7,62),(64,7,54),(2,7,70),(-34,7.5,40),(90,6.5,46),(25,6.5,46),(-50,6.5,46),(62,6.5,46),(-25,4.6,22))):
        (cc,oo),tv,tu,h=stitch([c,o],ang,wd,L,m+3); me=(np.abs(oo-m)<.5)&((np.abs(o-m)<.5)|((hsh(XX//3+YY//3)>.5)&~hit)); pr=np.sqrt(np.clip(1-(2*tv-1)**2,0,1)); tw=.5+.5*np.sin((tu*L/wd*2.2+tv)*math.pi*2); en=ss(0,.07,tu)*ss(1,.93,tu); sd=(.42+.62*pr)*(.93+.1*tw)*(.6+.4*en)*(.9+.2*h); hi=ss(.72,1,pr)*ss(.2,.5,tu)*ss(.8,.5,tu)*.13; out=np.where(me[...,None],np.clip(cc*sd[...,None]+hi[...,None],0,1),out); hit|=me
    e=np.minimum(B['eo'],B['ec']+.8); w=3.2; dl=np.where(B['car'],1.6,w); m=e<dl; ds=np.mod(XX*.8+YY*.6+(nz(60,9)-.5)*40,26); on=m&(ds>3.5); sd=(.65+.6*np.sqrt(np.clip(1-(e/dl)**2,0,1)))*ss(3.5,7,ds)*ss(26,22,ds); out=np.where(on[...,None],C('#3a2c33')*sd[...,None]*1.35,out); dsw=shift((e<dl).astype(np.float32),3,4); out*=(1-np.clip(dsw-m,0,1)*.22)[...,None]; return np.clip(out,0,1)

def s_gouache(B):
    T=np.round((B['shade'])*2.4)/2.4; c=sat(B['col'],1.22); lt=np.clip(c*np.array([1.1,1.02,.9])+np.array([.05,.03,0]),0,1); dk=c*np.array([.42,.44,.66])+np.array([.04,.05,.12]); t=mix(dk,lt,np.clip(T*1.1,0,1)); l=lum(B['col']); t=np.where(B['g'][...,None]&(B['gk']!=1)[...,None],mix(t,np.clip(t*1.07,0,1),ss(.5,.56,nz(160,3))),t); t=mix(t,C('#2c2740'),B['mark']*.8); t=mix(t,C('#fff3d6'),B['paint']); t=mix(t,C('#fff1dc'),ss(.25,.45,B['smoke'])*.92).astype(np.float32)
    e=np.minimum(B['eo'],B['ec']); kk=np.where(B['g'],B['gk'],90).astype(np.float32)+(B['mark']>.4)*200+(B['paint']>.4)*400+(B['smoke']>.35)*800; gd=np.zeros((H,W),bool); gd[:,1:]|=kk[:,1:]!=kk[:,:-1]; gd[1:]|=kk[1:]!=kk[:-1]; e=np.minimum(e,cv2.distanceTransform((~gd).astype(np.uint8),cv2.DIST_L2,5)); (a1,),v1,u1,h1=stitch([t],24,30,120,3); (a2,),v2,u2,h2=stitch([t],-38,26,96,5); (f1,),v3,u3,h3=stitch([t],15,9,34,7); big=np.where((nz(70,12)>.5)[...,None],a1*(.955+.09*h1)[...,None],a2*(.955+.09*h2)[...,None]); big=cv2.GaussianBlur(big.astype(np.float32),(0,0),1.6); fine=f1*(.96+.08*h3)[...,None]; out=mix(fine,big,ss(60,84,e)); sh=warp(t,2.4,26,71); near=1-ss(18,30,e); out=mix(out,sh,np.maximum(near,B['car']*1.)); br=(streak(24,3,150,8)-.5)*.10+(streak(-38,3,130,9)-.5)*.07; out=out*(1+br*(1-B['car']*.6))[...,None]
    dry=ss(.62,.78,streak(30,4,90,15)*.6+nz(4,16,oct=1)*.4)*ss(.75,1,T); out=mix(out,np.clip(out*1.14+.05,0,1),dry*.5); hl=line(B['ec'],2.2,.8,9)*ss(.6,.9,B['shade'])*ss(.4,.6,nz(60,17)); out=mix(out,C('#fff0cf'),hl*.75); dl=line(B['eo'],2.,.9,19)*ss(.45,.6,nz(50,18)); out=mix(out,out*.45,dl*.7); sky=ss(.3,0,YY/H); out=mix(out,out*.8+C('#f7a36b')*.2,sky*.8); return np.clip(out*(1+(nz(3,5,oct=1)-.5)[...,None]*.05),0,1)

def s_glass(B):
    c=B['col']; g=B['g']; s=np.where(g,np.where(B['gk']==1,5.2,5.6),3.2); p=B['pos']; n=np.abs(B['n']); a=np.where(g|(n[...,2]>.6),p[...,0],np.where(n[...,0]>n[...,1],p[...,1],p[...,0])); b=np.where(g|(n[...,2]>.9),p[...,1],p[...,2]+p[...,1]*.35*(n[...,2]>.2)); u,v=a/s,b/s; iu,iv=np.floor(u),np.floor(v); d1=np.full((H,W),9.,np.float32);d2=d1.copy();key=np.zeros((H,W),np.float32)
    for i in(-1,0,1):
        for j in(-1,0,1): cu,cv=iu+i,iv+j; h1=hsh(cu*1.31+cv*57.3);h2=hsh(cu*27.7+cv*3.17); d=np.hypot(cu+.15+.7*h1-u,cv+.15+.7*h2-v); k=hsh(cu*7.7+cv*13.1); nw=d<d1; d2=np.where(nw,d1,np.minimum(d2,d)); key=np.where(nw,k,key); d1=np.where(nw,d,d1)
    px=B['dep']/(H/2/math.tan(math.radians(20))); sm=B['car']|(B['kind']==LEAF); vd=np.where(sm,99,(d2-d1)*s*.5/px); e=np.minimum(B['eo'],B['ec']); e=np.where(B['car'],e*1.6,e); kd=np.where(g,cv2.distanceTransform((B['det']<.5).astype(np.uint8),cv2.DIST_L2,5)*1.2,99); dd=np.minimum.reduce([e,vd+1.2,kd]); lead=1-ss(4.4,6.2,dd)
    q=sat(np.clip(c,.02,1)**.85,1.9); q=np.where((B['gk']==1)[...,None],C('#7c86c2'),q); q=np.where((B['gk']==4)[...,None],C('#e7c56a'),q); q=np.where((B['gk']==2)[...,None],C('#1f7fd0'),q); q=q*(.74+.5*key[...,None])+(hsh(key*91)-.5)[...,None]*np.array([.16,.04,-.16]); q=q*(.5+.62*(.35+.65*B['shade']))[...,None]; q=np.where(B['win'][...,None]>.5,np.clip(c*1.25+.1,0,1),q); sw=nz(46,5,oct=3); tex=1+(sw-.5)*.55+(np.sin((sw*9+XX/160)*6.28)*.5)*.09+(nz(7,6,oct=1)-.5)*.12; rad=np.exp(-(((XX-W*.5)/(W*.72))**2+((YY-H*.42)/(H*.62))**2)); ed=.62+.38*ss(4,30,dd); q=np.where(B['car'][...,None],np.clip(sat(c,1.5)*1.5,0,1),q); out=np.clip(q,0,1)*tex[...,None]*(.62+.75*rad)[...,None]*ed[...,None]; bub=ss(.83,.9,nz(9,14,oct=1))*.16; out=out+bub[...,None]
    out=mix(out,C('#23233a'),ss(.3,.5,B['mark'])*.72); out=mix(out,np.clip(C('#fff3cf')*(.8+.4*rad[...,None]),0,1),np.maximum(ss(.4,.6,B['paint']),ss(.3,.5,B['smoke'])*.55)); out=np.clip(out+glow(np.clip(out,0,1).astype(np.float32),30)*.22,0,1); bev=np.clip(1-dd/5.,0,1); hi=ss(.55,1,bev)*(.5+.5*nz(30,16)); L=C('#17171c')+hi[...,None]*.2; return np.clip(mix(out,L,lead),0,1)

def s_marker(B):
    paper=C('#fcfcf8')*(1+(nz(4,3)-.5)[...,None]*.02); G=46; gx=1-ss(.7,1.8,np.abs(np.mod(XX+8,G)-G/2)); gy=1-ss(.7,1.8,np.abs(np.mod(YY+4,G)-G/2)); out=mix(paper,C('#9fc4e8'),np.maximum(gx,gy)*.6); mg=1-ss(1.2,2.6,np.abs(XX-150)); out=mix(out,C('#f08a8a'),mg*.8); NE=np.array([C(x) for x in('#ff5fae','#fff04a','#63f0ae','#62cfff','#ffab4f')]); c=shift(B['col'],5,-4); c=warp(c,3,30,9); mx,mn=c.max(-1),c.min(-1); s=mx-mn; nrm=(c-mn[...,None])/(s[...,None]+1e-3); nn=np.array([(n-n.min())/(n.max()-n.min()) for n in NE]); best=np.zeros((H,W),int); bd=np.full((H,W),9.)
    for i in range(5): d=((nrm-nn[i])**2).sum(-1); m=d<bd; best[m]=i; bd[m]=d[m]
    on=ss(.16,.26,s)*(~(B['g']&(B['gk']!=3))); on=np.where(B['g'],0,on); wl=(B['kind']==WIN)&(s<.16)&(hsh(B['oid']*3.)>.3); best=np.where(wl,np.floor(hsh(B['oid']*5.)*4.99).astype(int),best); on=np.maximum(on,wl*.62*(B['win']<.5)); ink=NE[best]; ba=np.where(hsh(B['oid']*1.)>.5,1,0); wv=(nz(160,14,oct=2)-.5)*26; t1=np.mod(YY+XX*.16+wv,40); t2=np.mod(XX-YY*.12+wv,40); t=np.where(ba,t1,t2); ov=1-ss(0,5,np.minimum(t,40-t)); st=np.where(ba,streak(-9,4,260,3),streak(83,4,260,4)); dens=np.clip(.82+.5*ov+(st-.5)*.35,0,1.6)*on; out=out*np.clip(ink,.02,1)**dens[...,None]
    sh=np.maximum((1-B['lit'])*.9,(B['shade']<.3)*(~B['g'])*.75); gm=np.clip(sh,0,1)*(.8+.4*ov); out=out*(C('#c4cad8')**(gm*.95)[...,None]); road=(B['gk']==1); out=out*(C('#d9dde6')**((road*(.85+.5*ov*1.0+(streak(60,4,240,8)-.5)*.5))[...,None])); out=mix(out,C('#ffffff'),B['paint']); pen=C('#1c1f2b'); h=hatch(45,13,1.15,3,.4)*(B['shade']<.3)*(~B['g'])*(~B['car'])*.6; out=mix(out,pen,h); out=mix(out,pen,np.clip(B['mark']*1.1,0,1)*ss(.3,.6,streak(30,4,60,12)*.7+.35)*.85); cr=B['car']; out=np.where(cr[...,None],mix(paper,np.clip(sat(B['col'],1.5)*1.1,0,1)*(.75+.3*B['shade'][...,None]),np.where(B['bolt'],0,.95).astype(np.float32)),out); out=mix(out,paper,B['smoke']*.8); ln=np.maximum(allines(B,2.5,1.5,.85),warp(line(B['eo'],.9),3,140,44)*.7); return np.clip(mix(out,pen,ln*.95),0,1)
MAP=dict(port=s_black,western=s_parcel,ski=s_pencil,hill=s_sunset,park=s_cut,factory=s_print,japan=s_wood,school=s_chalk,farm=s_thread,desert=s_gouache,gothic=s_glass,neon=s_marker,buried=s_pencil,race=s_pencil,rivals=s_pencil,thaw=s_pencil,blackout=lambda B:s_pencil(B,True),giant=s_pencil,sea=s_pencil,moving=s_pencil)
if __name__=='__main__':
    for n in sys.argv[1:]:
        t=time.time(); z=np.load(f'{SP}/b_{n}.npz'); B={k:z[k] for k in z.files}
        for k in B:
            if B[k].dtype==np.float16: B[k]=B[k].astype(np.float32)
        B['oid']=B['oid'].astype(np.float32)
        if n not in('farm','gothic','park'):  # the hand is never quite steady
            dx=(nz(90,201,oct=2)-.5)*9; dy=(nz(90,202,oct=2)-.5)*9
            for k in B:
                lin=B[k].dtype==np.float32 and k not in('oid','pos','n','dep'); a=B[k]; tp=a.dtype; a=a.astype(np.float32) if tp==bool or tp.kind in'iu' else a; a=cv2.remap(a,XX+dx,YY+dy,cv2.INTER_LINEAR if lin else cv2.INTER_NEAREST,borderMode=cv2.BORDER_REPLICATE); B[k]=a>.5 if tp==bool else a.astype(tp)
        o=MAP.get(n,s_pencil)(B); o=np.clip(o,0,1); cv2.imwrite(f'{SP}/c_{n}.png',cv2.resize((o[...,::-1]*255).astype(np.uint8),(W//2,H//2),interpolation=cv2.INTER_AREA)); print(n,round(time.time()-t,1),flush=True)
