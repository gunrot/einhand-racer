# Liest aus Luftbild (DOP40), Oberflächen- (DOM20) und Geländemodell (DGM1) der Bayerischen Vermessungsverwaltung (CC BY 4.0), was die Strecke braucht:
# Dachfarbe je Haus, Bäume mit Höhe und Krone, Gelände, Bodenbild. Vorher: zuschnitt.py schneidet die Kacheln zu (Ordner luft/). Ergebnis: luft.npz, web3d/tex/fuerth.jpg
from geo import *
import numpy as np, cv2, re, csv
from scipy.ndimage import gaussian_filter, maximum_filter
X0,Y1=643000,5483000; CX,CY,S=167,47,1.3
A=cv2.imread('luft/dop.jpg'); H=cv2.imread('luft/ndom.png',0).astype('f4')/5; D=cv2.imread('luft/dgm.png',-1).astype('f4')/100+250   # 0,8 m · 1 m · 2 m
px=lambda q,f:np.stack([(q[:,0]-X0)*f,(Y1-q[:,1])*f],-1)
# ---- Dachfarbe: Median aller Bildpunkte im Dach
roof={}; mask=np.zeros(H.shape,'u1')
for h in houses:
    P=[np.array(v).reshape(-1,3)[:,:2] for k,v in h['fs'] if k=='R']
    if not P: continue
    for q in P: cv2.fillPoly(mask,[np.round(px(q,1)).astype('i4')],1)
    q=np.vstack(P); a=px(q,1.25); x0,y0=np.floor(a.min(0)).astype(int)-1; x1,y1=np.ceil(a.max(0)).astype(int)+2
    if x0<0 or y0<0 or x1>A.shape[1] or y1>A.shape[0]: continue
    m=np.zeros((y1-y0,x1-x0),'u1')
    for r in P: cv2.fillPoly(m,[np.round(px(r,1.25)-(x0,y0)).astype('i4')],1)
    e=cv2.erode(m,np.ones((3,3),'u1')); m=e if e.sum()>12 else m; c=A[y0:y1,x0:x1][m>0]
    if len(c): 
        l=c.sum(1); c=c[l>=np.percentile(l,35)]; roof[h['id']]=np.median(c,0)[::-1]   # Schattenseite weglassen
print('Dächer',len(roof))
# ---- Baustil und was über einzelne Häuser bekannt ist (Gunnars Fürth-Demo)
row={}; adr={}
import os
da=os.path.exists('luft/houses.txt') # ohne die Demo gilt die fertige stil.json
for r in csv.reader(open('luft/houses.txt',encoding='utf8'),delimiter=';') if da else []:
    if len(r)>9 and r[2].startswith('DEBY'): row[r[2]]=(int(float(r[8])),int(float(r[7]))); adr.setdefault((r[0],r[1]),r[2])
t=open('luft/looks.txt',encoding='utf8').read() if da else ''; K={k:tuple(map(int,v.split(','))) for k,v in re.findall(r'(k[A-Z]\w+)\{([\d, ]+)\}',t)}; N=dict(re.findall(r'\*?(k[A-Z]\w+) = "([^"]+)"',t))
ST=dict(Stone=0,Brick=1,Plaster=2,Postwar=3,Modern=4); DO=dict(Any=0,**{'None':1},Shed=2,Gabled=3); look={}
for l in t.splitlines():
    m=re.match(r'\s*\{("?[^",]+"?), "([^"]*)", (\w+), (\{[^}]+\}|k\w+), (\d+), W::(\w+), S::(\w+), D::(\w+)(.*)',l)
    if not m: continue
    s=N.get(m[1]) or m[1].strip('"'); i=s if s.startswith('DEBY') else adr.get((s,m[2])); c=K[m[4]] if m[4] in K else tuple(map(int,m[4].strip('{}').split(',')))
    if i: look[i]=(ST[m[3]],c,int(m[5]),DO[m[8]],int('Oriel' in m[9]))
print('Stile',len(row),'bekannte Häuser',len(look))
# ---- Bäume: Kuppen im Höhenbild, wo es grün ist und kein Haus steht
g=cv2.resize(A,(H.shape[1],H.shape[0]),interpolation=cv2.INTER_AREA).astype('f4'); b,gg,r=g[...,0],g[...,1],g[...,2]; ex=(2*gg-r-b)/(r+g[...,0]+gg+1); ex=gaussian_filter(ex,1.5)
near=cv2.dilate(mask,np.ones((3,3),'u1')); V=np.where((near==0)&(ex>.035),H,0); V=np.where(cv2.morphologyEx((V>2.5).astype('u1'),cv2.MORPH_OPEN,np.ones((3,3),'u1'))>0,V,0)
s=gaussian_filter(V,1.3); pk=(s==maximum_filter(s,7))&(s>2.6); y,x=np.nonzero(pk); o=np.argsort(-s[y,x]); T=[]; used=np.zeros(H.shape,'u1')
for k in o:
    yy,xx=y[k],x[k]
    if used[yy,xx]: continue
    h=float(V[max(0,yy-2):yy+3,max(0,xx-2):xx+3].max()); rr=1
    while rr<9:
        n=0
        for a in np.arange(0,6.28,.785):
            u,v=int(round(yy+rr*np.sin(a))),int(round(xx+rr*np.cos(a)))
            if 0<=u<V.shape[0] and 0<=v<V.shape[1] and V[u,v]>h*.45: n+=1
        if n<5: break
        rr+=1
    cv2.circle(used,(int(xx),int(yy)),max(2,int(rr*.75)),1,-1); cc=g[max(0,yy-1):yy+2,max(0,xx-1):xx+2].mean((0,1))[::-1]
    T.append((xx+X0+.5,Y1-yy-.5,h,max(1.5,rr),*cc))
T=np.array(T); print('Bäume',len(T),'Höhe',np.percentile(T[:,2],[10,50,90]).round(1),'Krone',np.percentile(T[:,3],[10,50,90]))
# ---- Boden: Häuser und Schatten heraus, helle Autos geglättet; Wasser reinblau als Kennung
nx,ny=1020,780; M=(mask|(H>2.2)&(ex<.035)).astype('u1'); M=cv2.dilate(M,np.ones((3,3),'u1')); lum=g.mean(2); M|=((lum<62)&(ex<.05)).astype('u1')
w=(1-M).astype('f4'); f=g*w[...,None]; F=np.zeros_like(f); W=np.zeros_like(w); B=np.zeros_like(f); done=np.zeros_like(w)
for sg in(1.2,3,8,20):
    n=cv2.GaussianBlur(f,(0,0),sg); d=cv2.GaussianBlur(w,(0,0),sg); q=np.clip(d*6,0,1)*(1-done); B+=q[...,None]*n/np.maximum(d,1e-4)[...,None]; done+=q
B=B/np.maximum(done,1e-3)[...,None]
wa=np.zeros(H.shape,'u1'); nw=0
for e in osm:
    q=e.get('tags',{}); P=[]
    if q.get('natural')=='water' or q.get('waterway')=='riverbank':
        if e['type']=='way' and len(e.get('p',[]))>3: P=[e['p']]
        for m in e.get('members',[]):
            if m.get('geometry') and m.get('role')!='inner': P.append([tuple(a-o for a,o in zip(utm(c['lat'],c['lon']),(OX,OY))) for c in m['geometry'] if c])
    for p in P: cv2.fillPoly(wa,[np.round(px(np.array(p)+(OX,OY),1)).astype('i4')],1); nw+=1
print('Wasserflächen',nw,int(wa.sum()),'m²')
np.savez_compressed('luft.npz',dgm=D,trees=T,water=wa,roofid=np.array(list(roof)),roof=np.array(list(roof.values())),mask=mask)
if row: json.dump(dict(row=row,look=look),open('stil.json','w'))
gx=-1700+(np.arange(nx)+.5)*3400/nx; gy=-1300+(np.arange(ny)+.5)*2600/ny; mx,my=np.meshgrid(gx/S+CX+OX-X0,Y1-(-gy/S+CY+OY)); mx,my=mx.astype('f4'),my.astype('f4')
I=cv2.remap(cv2.GaussianBlur(B,(0,0),1.1),mx,my,cv2.INTER_LINEAR); wm=cv2.remap(cv2.GaussianBlur(wa.astype('f4'),(0,0),.8),mx,my,cv2.INTER_LINEAR)[...,None]>.5
I=np.where(wm,np.array([255,20,0]),I); cv2.imwrite('../../web3d/tex/fuerth.jpg',np.clip(I,0,255).astype('u1'),[cv2.IMWRITE_JPEG_QUALITY,72,cv2.IMWRITE_JPEG_PROGRESSIVE,1]); print('boden',os.path.getsize('../../web3d/tex/fuerth.jpg'))
