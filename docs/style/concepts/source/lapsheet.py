"""Names, driving arrows and a ground key over the lap drawn from above. python lapsheet.py out.png"""
import json,os,sys,math,numpy as np
from PIL import Image,ImageDraw,ImageFont
SP=os.environ['SP']; F='../../../../fonts/hand/PatrickHand.ttf'; ft=lambda n:ImageFont.truetype(F,n)
m=Image.open(f'{SP}/c_above.png').convert('RGB'); c=json.load(open(f'{SP}/cam_above.json')); k=m.width/c['W']; E,R,U,D=[np.array(c[q]) for q in'ERUF']
def P(x,y,z=0): q=np.array([x,y,z])-E; d=q@D; return k*(c['W']/2+c['f']*(q@R)/d),k*(c['H']/2-c['f']*(q@U)/d)
S=Image.new('RGB',(m.width,m.height+430),'#fbf7ec'); S.paste(m,(0,130)); d=ImageDraw.Draw(S); ink='#2f3440'
d.text((50,22),'The last week of winter',font=ft(84),fill=ink); d.text((m.width-50,62),'one lap, drive it in the order of the numbers',font=ft(38),fill='#5d6472',anchor='ra')
p=np.array(c['p']); key=c['key']
for u in(1.6,4.5,7.2,11,13.8,16.4,19.2,21.4,23.6,26.2,29.6,32,35.8,38,40.6,43.3):
    i=int(np.interp(u,range(len(key)),key)); a=np.array(P(*p[i])); b=np.array(P(*p[min(i+12,len(p)-1)])); t=b-a; t/=np.hypot(*t); n=np.array([-t[1],t[0]]); o=a+[0,130]
    q=[tuple(o+t*24),tuple(o-t*14+n*18),tuple(o-t*5),tuple(o-t*14-n*18)]; d.polygon(q,fill='#e0452f'); d.line(q+[q[0]],fill='#ffffff',width=4,joint='curve')
L=[(1,'Village square and start',100,13),(2,'Old street',196,52),(3,'Sawmill and flooded river',152,116),(4,'The cows come out',190,172),(5,'Forest climb',236,214),(6,'Ski station shuts',122,306),(7,'Puddle jump',166,222),(8,'The lake breaks up',5,246),(9,'Giant snowman',134,192),(10,'Mountain train',84,103)]
for n,t,x,y in L:
    X,Y=P(x,y); Y+=130; w=d.textlength(t,font=ft(40)); x0=min(max(X-(w+84)/2,10),m.width-w-100); d.rounded_rectangle((x0,Y-30,x0+w+84,Y+30),12,fill='#fffdf6',outline=ink,width=4); d.ellipse((x0+8,Y-23,x0+54,Y+23),fill='#e0452f'); d.text((x0+31,Y),str(n),font=ft(36),fill='#fff',anchor='mm'); d.text((x0+64,Y),t,font=ft(40),fill=ink,anchor='lm')
y=m.height+160; d.text((50,y),'The ground',font=ft(54),fill=ink)
K=[('Dry road','normal grip','#a89d8e'),('Wet road','slides a little longer','#77757f'),('Packed snow','drifts run wider','#c6d0e0'),('Slush','slows you, sprays','#9296a6'),('Ice','the longest slide','#a9d6e8')]
for i,(a,b,col) in enumerate(K): x=50+i*322; d.rounded_rectangle((x,y+82,x+300,y+132),10,fill=col,outline=ink,width=4); d.text((x,y+142),a,font=ft(44),fill=ink); d.text((x,y+192),b,font=ft(32),fill='#5d6472')
S.save(sys.argv[1]); print(S.size)
