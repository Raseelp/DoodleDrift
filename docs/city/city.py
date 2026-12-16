import sys,math,random,json
from PIL import Image,ImageDraw,ImageFont
K=.25; OX,OY=380,1000; W,H=int(6900*K),int(6250*K); A=2; R=random.Random(4)
im=Image.new('RGB',(W*A,H*A),(250,248,244)); d=ImageDraw.Draw(im,'RGBA'); INK=(38,38,48)
P=lambda x,y:((x+OX)*K*A,(y+OY)*K*A)
def rect(x0,y0,x1,y1,f,o=INK,w=2): d.rectangle([P(x0,y0),P(x1,y1)],fill=f,outline=o,width=w)
def tree(x,y,r=26):
    c=R.choice([(130,178,106),(104,160,112),(168,186,92),(236,160,180),(240,190,100)]); a=P(x-r,y-r);b=P(x+r,y+r); d.ellipse([a,b],fill=c,outline=INK,width=1)
X=[0,1250,2350,3450,4700,6000]; Y=[900,1900,2900,3900,4900]; hw=85
zone={(0,0):'dock',(1,0):'dock',(2,0):'down',(3,0):'down',(4,0):'homes',(0,1):'old',(1,1):'shops',(2,1):'square',(3,1):'down',(4,1):'lot',(0,2):'old',(1,2):'flats',(2,2):'down2',(3,2):'flats',(4,2):'stadium',(0,3):'homes',(1,3):'flats',(2,3):'park',(3,3):'flats',(4,3):'station'}
G={'dock':(226,232,238),'down':(232,236,244),'down2':(236,238,244),'homes':(236,243,222),'old':(250,236,214),'shops':(250,236,214),'square':(246,240,226),'lot':(226,227,232),'flats':(240,240,228),'stadium':(236,243,222),'park':(206,230,180),'station':(238,232,226)}
# river, far bank, quay
d.rectangle([P(-380,60),P(6600,700)],fill=(168,208,236)); 
for i in range(60): x=R.uniform(-350,6400); y=R.uniform(90,670); d.line([P(x,y),P(x+R.uniform(60,160),y)],fill=(255,255,255,170),width=3)
for y in (60,700): d.line([P(-380,y),P(6600,y)],fill=INK,width=4)
d.rectangle([P(-380,-1000),P(6600,58)],fill=(238,244,224))
for i in range(130): tree(R.uniform(-350,6400),R.choice([R.uniform(-950,-640),R.uniform(-330,20)]))
def road(pts,w):
    for c,ww in ((INK,w+10),((253,252,249),w)):
        for a,b in zip(pts,pts[1:]): d.line([P(*a),P(*b)],fill=c,width=int(ww*K*A))
        for a in pts: r=ww/2; d.ellipse([P(a[0]-r,a[1]-r),P(a[0]+r,a[1]+r)],fill=c)
LANES=[[(620,1900),(620,3900)],[(0,2400),(1250,2400)],[(0,3400),(1250,3400)]]
roads=[([(x,900),(x,4900)],170) for x in X]+[([(0,y),(6000,y)],170) for y in Y]+[([(2350,900),(2350,-500),(3450,-500),(3450,900)],170)]+[(l,120) for l in LANES]
for c in (0,1):
    for pts,w in roads:
        ww=w+12 if c==0 else w; col=INK if c==0 else (254,253,250)
        for a,b in zip(pts,pts[1:]): d.line([P(*a),P(*b)],fill=col,width=int(ww*K*A))
        for a in pts: r=ww/2; d.ellipse([P(a[0]-r,a[1]-r),P(a[0]+r,a[1]+r)],fill=col)
for x in (2350,3450):  # bridges
    for e in (-1,1): d.line([P(x+e*95,40),P(x+e*95,720)],fill=(190,60,50),width=7)
    for y in range(80,700,90): d.line([P(x-95,y),P(x+95,y)],fill=(190,60,50,90),width=2)
def ring(x0,y0,x1,y1,dep,wmin,wmax,cols,o=INK,gap=0):  # buildings shoulder to shoulder round a block
    for side in range(4):
        lo,hi=(x0,x1) if side<2 else (y0+dep,y1-dep); t=lo
        while t<hi-20:
            n=min(hi,t+R.uniform(wmin,wmax)); n=hi if hi-n<wmin*.6 else n; c=R.choice(cols); dd=dep*R.uniform(.82,1)
            b=[(t,y0,n-gap,y0+dd),(t,y1-dd,n-gap,y1),(x0,t,x0+dd,n-gap),(x1-dd,t,x1,n-gap)][side]; rect(*b,c); t=n
def cars(x0,y0,x1,y1):
    y=y0
    while y+60<y1:
        x=x0
        while x+26<x1:
            if R.random()<.8: rect(x,y,x+22,y+44,R.choice([(214,90,80),(100,140,200),(240,240,236),(240,196,90),(120,124,134)]),w=1)
            x+=32
        y+=96 if int((y-y0)/48)%2 else 52
def blocks(i,j):
    x0,x1,y0,y1=X[i]+hw+30,X[i+1]-hw-30,Y[j]+hw+30,Y[j+1]-hw-30
    if zone[i,j] in('old',) or (i==0 and j==3): 
        xs=[x0,620-90,620+90,x1] if j in(1,2) else [x0,x1]; ym=2400 if j==1 else 3400
        ys=[y0,ym-90,ym+90,y1] if j in(1,2) else [y0,y1]
        return [(a,c,b,e) for a,b in zip(xs[::2],xs[1::2]) for c,e in zip(ys[::2],ys[1::2])]
    return [(x0,y0,x1,y1)]
for (i,j),z in zone.items():
    for x0,y0,x1,y1 in blocks(i,j):
        d.rectangle([P(x0-25,y0-25),P(x1+25,y1+25)],fill=(236,234,228),outline=(150,150,156),width=1); d.rectangle([P(x0,y0),P(x1,y1)],fill=G[z])
        cx,cy=(x0+x1)/2,(y0+y1)/2
        if z=='flats':
            ring(x0,y0,x1,y1,150,130,230,[(244,214,170),(236,190,160),(222,226,232),(240,224,196),(204,216,226)])
            for k in range(14): tree(R.uniform(x0+200,x1-200),R.uniform(y0+200,y1-200))
            cars(cx-150,cy-40,cx+150,cy+60)
        elif z in('old','shops'):
            ring(x0,y0,x1,y1,105 if z=='old' else 130,60,120,[(232,150,120),(240,186,130),(246,214,160),(216,130,110),(236,200,176)])
            for k in range(5): tree(R.uniform(x0+130,x1-130),R.uniform(y0+130,y1-130),20)
        elif z=='homes':
            y=y0+20
            while y<y1-130:
                x=x0+20
                while x<x1-120: rect(x,y,x+85,y+70,R.choice([(220,120,100),(236,160,110),(140,160,190)])); tree(x+115,y+80,22); x+=150
                y+=150
        elif z in('down','down2'):
            n=3 if z=='down' else 4; s=(x1-x0)/n
            for a in range(n):
                for b in range(n):
                    m=R.uniform(18,40); q=(x0+a*s+m,y0+b*s*(y1-y0)/(x1-x0)+m,x0+(a+1)*s-m,y0+(b+1)*s*(y1-y0)/(x1-x0)-m); rect(q[0]+26,q[1]+26,q[2]+26,q[3]+26,(60,66,90,60),None,0); rect(*q,R.choice([(176,200,224),(196,206,220),(214,220,226),(160,188,214)]),w=3); rect(q[0]+40,q[1]+40,q[2]-40,q[3]-40,(236,240,244))
        elif z=='dock':
            for a in range(11):
                for b in range(7):
                    if R.random()<.72 and b!=3: rect(x0+20+a*72,y0+230+b*62,x0+84+a*72,y0+256+b*62,R.choice([(214,110,90),(100,140,190),(236,180,90),(120,170,130),(170,130,180)]),w=1)
            rect(x0+20,y1-130,x0+400,y1-10,(206,212,218)); rect(x0+430,y1-130,x1-20,y1-10,(222,214,200))
            for k in (x0+120,cx,x1-120): d.line([P(k,y0+160),P(k,560)],fill=(226,150,40),width=9); rect(k-45,y0+40,k+45,y0+170,(244,190,90))
        elif z=='square':
            ring(x0,y0,x1,y1,120,110,200,[(224,206,190),(206,214,226),(236,220,186)]); d.ellipse([P(cx-90,cy-90),P(cx+90,cy+90)],fill=(168,208,236),outline=INK,width=3)
            for k in range(16): tree(cx+230*math.cos(k*.393),cy+230*math.sin(k*.393),22)
            for k in range(14): rect(x0+170+k%7*70,[y0+150,y1-190][k//7],x0+215+k%7*70,[y0+185,y1-155][k//7],R.choice([(220,90,80),(90,150,200),(240,190,80)]),w=1)
        elif z=='lot': cars(x0+30,y0+30,x1-250,y1-30); [rect(x1-200,y0+40+k*95,x1-160,y0+120+k*95,(240,180,60)) for k in range(7)]
        elif z=='stadium':
            d.ellipse([P(x0+20,y0+60),P(x1-20,y1-60)],fill=(214,214,222),outline=INK,width=5); d.ellipse([P(x0+110,y0+140),P(x1-110,y1-140)],fill=(230,150,120),outline=INK,width=2); rect(cx-270,cy-165,cx+270,cy+165,(140,196,110),(255,255,255),4); d.line([P(cx,cy-165),P(cx,cy+165)],fill=(255,255,255),width=4)
            for a in (x0+50,x1-50):
                for b in (y0+50,y1-50): rect(a-22,b-22,a+22,b+22,(250,230,140))
        elif z=='station':
            for k in range(4): d.line([P(x0+430+k*62,y0),P(x0+430+k*62,y1)],fill=(120,110,110),width=5)
            rect(x0+20,y0+60,x0+260,y1-60,(226,180,150),w=3); rect(x0+280,y0+120,x0+400,y1-120,(206,212,218)); rect(x1-300,y0+30,x1-20,y0+360,(200,204,212),w=3); cars(x1-280,y0+420,x1-30,y1-30)
        elif z=='park':
            d.ellipse([P(cx-220,cy-90),P(cx+150,cy+130)],fill=(168,208,236),outline=INK,width=2)
            for k in range(60):
                x,y=R.uniform(x0+20,x1-20),R.uniform(y0+20,y1-20)
                if ((x-cx+35)/260)**2+((y-cy-20)/170)**2>1: tree(x,y,30)
# the route, its corners rounded
RT=[(4700,3300),(4700,4900),(2350,4900),(2350,3900),(1250,3900),(1250,3400),(620,3400),(620,2400),(1250,2400),(1250,1900),(0,1900),(0,900),(2350,900),(2350,-500),(3450,-500),(3450,1900),(2350,1900),(2350,2900),(4700,2900)]
pts=[]; n=len(RT); L=0
for k in range(n):
    a,c,b=RT[k-1],RT[k],RT[(k+1)%n]; la,lb=math.dist(a,c),math.dist(c,b); r=min(230,la/2.1,lb/2.1)
    if k==0: pts.append(c); continue
    p=(c[0]+(a[0]-c[0])*r/la,c[1]+(a[1]-c[1])*r/la); q=(c[0]+(b[0]-c[0])*r/lb,c[1]+(b[1]-c[1])*r/lb)
    pts+=[((1-t)**2*p[0]+2*t*(1-t)*c[0]+t*t*q[0],(1-t)**2*p[1]+2*t*(1-t)*c[1]+t*t*q[1]) for t in [i/10 for i in range(11)]]
pts.append(pts[0]); L=sum(math.dist(a,b) for a,b in zip(pts,pts[1:])); print('lap px',int(L),'s',L/300)
for a,b in zip(pts,pts[1:]): d.line([P(*a),P(*b)],fill=(214,44,40),width=13)
s=0
for a,b in zip(pts,pts[1:]):
    l=math.dist(a,b)
    while s<l:
        t=s/max(l,1e-6); x,y=a[0]+(b[0]-a[0])*t,a[1]+(b[1]-a[1])*t; h=math.atan2(b[1]-a[1],b[0]-a[0]); tri=[P(x+60*math.cos(h+e),y+60*math.sin(h+e)) for e in (0,2.5,-2.5)]; d.polygon(tri,fill=(214,44,40),outline=(255,255,255)); s+=620
    s-=l
for k in range(8): rect(4615+k%4*42,3290+(k//4)*21+0,4615+k%4*42+21,3311+(k//4)*21,(20,20,26),None,0)
f=ImageFont.truetype('C:/Windows/Fonts/segoeprb.ttf',52)
for t,x,y in [('DOCKS',1180,1400),('OLD TOWN',620,2880),('MARKET',1800,2400),('MAIN SQUARE',2900,2230),('DOWNTOWN',3450,1330),('APARTMENTS',1800,3400),('APARTMENTS',4075,4400),('PARK',2900,4400),('STADIUM',5350,3400),('MATCH PARKING',5350,2400),('STATION',5350,4400),('HOUSES',5350,1400),('HOUSES',620,4400),('RIVER',4700,380),('start',4420,3300)]:
    w=d.textlength(t,font=f); q=P(x,y); d.rounded_rectangle([q[0]-w/2-16,q[1]-36,q[0]+w/2+16,q[1]+40],12,fill=(255,255,255,225),outline=INK,width=2); d.text((q[0]-w/2,q[1]-42),t,font=f,fill=INK)
im=im.resize((W,H),3); im.save(S+'/city_plan.png') if (S:=sys.argv[1]) else 0; json.dump({'X':X,'Y':Y,'route':RT,'lanes':LANES,'zone':{f'{a},{b}':z for (a,b),z in zone.items()}},open(S+'/city_plan.json','w'))
im.resize((W*2//3,H*2//3)).save(S+'/city_s.png')
