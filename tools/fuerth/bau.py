# Macht aus LoD2-Häusern (Bayerische Vermessungsverwaltung, CC BY 4.0) und OpenStreetMap (ODbL) die Spieldaten js/fuerth.js
from geo import *
import numpy as np, base64, struct, sys, collections
from scipy.ndimage import gaussian_filter1d
from scipy.spatial import cKDTree
from shapely.geometry import Polygon, Point, LineString, MultiPolygon
from shapely.ops import unary_union
from shapely.strtree import STRtree
S,CX,CY,HZ=1.3,167,47,1.12        # Grundriss-Maßstab, Mitte, Höhen-Maßstab
LINE=14.3                          # Bauflucht ab Straßenmitte
g=lambda x,y:((x-CX)*S,-(y-CY)*S)  # Karte -> Spiel (x Ost, z Süd)
R=[tuple(p) for p in json.load(open('runde.json'))]
while True: # kurze Haken aus dem Straßennetz entfernen
    j=[k for k in range(len(R)) if min(math.dist(R[k],R[k-1]),math.dist(R[k],R[(k+1)%len(R)]))<16 and np.dot(np.subtract(R[k],R[k-1]),np.subtract(R[(k+1)%len(R)],R[k]))<.35*math.dist(R[k],R[k-1])*math.dist(R[k],R[(k+1)%len(R)])]
    if not j: break
    R.pop(j[0])
R=[g(*p) for p in R]
# ---- Route: gleichmäßig, geglättet
P=np.array(R+[R[0]]); L=np.r_[0,np.cumsum(np.hypot(*np.diff(P,axis=0).T))]; n=int(L[-1]/4); s=np.arange(n)*L[-1]/n
Q=np.c_[np.interp(s,L,P[:,0]),np.interp(s,L,P[:,1])]; SG=float(sys.argv[1]) if len(sys.argv)>1 else 38
RM=float(sys.argv[1]) if len(sys.argv)>1 else 65
def resamp(Q):
    P=np.r_[Q,Q[:1]]; L=np.r_[0,np.cumsum(np.hypot(*np.diff(P,axis=0).T))]; n=round(L[-1]/4); s=np.arange(n)*L[-1]/n; return np.c_[np.interp(s,L,P[:,0]),np.interp(s,L,P[:,1])],L,n
def curv(Q):
    T=np.roll(Q,-1,0)-np.roll(Q,1,0); return (lambda a:(np.roll(a,-1)-np.roll(a,1)+np.pi)%(2*np.pi)-np.pi)(np.arctan2(T[:,1],T[:,0]))/8
Q=gaussian_filter1d(Q,2.5,axis=0,mode='wrap')
for it in range(9000): # nur zu enge Kurven weiten, bis der Mindestradius passt
    k=np.abs(gaussian_filter1d(curv(Q),2,mode='wrap')); m=k>1/RM
    if not m.any(): break
    w=gaussian_filter1d(np.convolve(np.r_[m[-6:],m,m[:6]].astype(float),np.ones(13),'valid').clip(0,1),3,mode='wrap')[:,None]
    Q=Q+w*.45*(.5*(np.roll(Q,1,0)+np.roll(Q,-1,0))-Q)
    if it%25==24: Q,L,n=resamp(Q)
print('Runden',it); Q,L,n=resamp(Q)
# Start: Nürnberger Straße Mitte
k0=int(np.argmin(np.hypot(*(Q-np.array(g(560,-64))).T))); Q=np.roll(Q,-k0,axis=0)
T=np.roll(Q,-1,0)-np.roll(Q,1,0); T/=np.hypot(*T.T)[:,None]; K=np.gradient(np.unwrap(np.arctan2(T[:,1],T[:,0])))/(L[-1]/n)
print('Länge',round(L[-1]),'kleinster Radius',round(1/np.abs(K).max()),'engste Stellen',[(int(i),round(1/abs(K[i]))) for i in range(n) if abs(K[i])>.008 and abs(K[i])==np.abs(K[max(0,i-12):i+13]).max()])
tree=cKDTree(Q)
def rel(pts):
    pts=np.atleast_2d(pts); d,i=tree.query(pts); v=pts-Q[i]; return i,-v[:,0]*T[i,1]+v[:,1]*T[i,0]  # Station, Querlage (+ = rechts)
# ---- Höhenfeld aus den Bodenhöhen
hs=[]
for h in houses:
    rf=[np.array(v).reshape(-1,3) for k,v in h['fs'] if k=='R']; gr=[np.array(v).reshape(-1,3) for k,v in h['fs'] if k=='G']
    if not rf: continue
    gz=min(q[:,2].min() for q in gr) if gr else min(q[:,2].min() for q in rf)-3
    q=[]
    for f in rf:
        a=f.copy(); a[:,0]=(f[:,0]-OX-CX)*S; a[:,1]=-(f[:,1]-OY-CY)*S; a[:,2]=(f[:,2]-gz)*HZ; q.append(a)
    c=np.vstack(q); hs.append(dict(q=q,gz=gz,c=c[:,:2].mean(0),top=c[:,2].max(),f=h['f'],r=h['r'],n=h['n'],id=h['id']))
gt=cKDTree(np.array([h['c'] for h in hs])); GZ=np.array([h['gz'] for h in hs])
def field(p,k=24,soft=45):
    d,i=gt.query(p,k=k); w=1/(d+soft)**3; return ((GZ[i]*w).sum(-1)/w.sum(-1)-296)*1.7+22
G0,GC,GN=(-1700,-1300),40,(86,66); gx=G0[0]+np.arange(GN[0])*GC; gy=G0[1]+np.arange(GN[1])*GC
HG=field(np.stack(np.meshgrid(gx,gy),-1).reshape(-1,2),k=60,soft=80).reshape(GN[1],GN[0]); print('Gelände',HG.min().round(1),HG.max().round(1))
def hg(p): # bilinear wie im Spiel
    p=np.atleast_2d(p); fx=np.clip((p[:,0]-G0[0])/GC,0,GN[0]-1.001); fy=np.clip((p[:,1]-G0[1])/GC,0,GN[1]-1.001); i=fx.astype(int); j=fy.astype(int); u=fx-i; v=fy-j
    return (HG[j,i]*(1-u)+HG[j,i+1]*u)*(1-v)+(HG[j+1,i]*(1-u)+HG[j+1,i+1]*u)*v
# ---- Bahn: Band je Spalte
rl=[[g(*p) for p in e['p']] for e in osm if e.get('tags',{}).get('railway')=='rail' and e['tags'].get('service')!='yard']
xs=np.arange(-1200,1700,20.); lo=np.full(len(xs),1e9); hi=np.full(len(xs),-1e9)
for q in rl:
    for (ax,ay),(bx,by) in zip(q,q[1:]):
        for k,x in enumerate(xs):
            if min(ax,bx)<=x<=max(ax,bx) and ax!=bx:
                y=ay+(by-ay)*(x-ax)/(bx-ax); lo[k]=min(lo[k],y); hi[k]=max(hi[k],y)
ok=hi>-1e8; xs,lo,hi=xs[ok],lo[ok]-3.5,hi[ok]+3.5
lo=gaussian_filter1d(lo,1.2); hi=gaussian_filter1d(hi,1.2)
band=lambda x,y:(np.interp(x,xs,lo)<y)&(y<np.interp(x,xs,hi))&(x>xs[0])&(x<xs[-1])
B=band(Q[:,0],Q[:,1]); rs=[i for i in range(n) if B[i] and not B[i-1]]; re=[i for i in range(n) if B[i] and not B[(i+1)%n]]; UF=list(zip(rs,re)); print('Unterführungen',UF,'Bahnbreite',(hi-lo).min().round(),(hi-lo).max().round(),'x',xs[0],xs[-1])
Y=gaussian_filter1d(hg(Q),7,mode='wrap')
Y0=Y.copy()
for a,b in UF:
    m,w=(a+b)/2,(b-a)/2
    for i in range(n):
        o=abs((i-m+n/2)%n-n/2); Y[i]-=3.4*(1-np.clip((o-w-1)/16,0,1)**2*(3-2*np.clip((o-w-1)/16,0,1)))
# ---- Häuser: rücken, entfernen
SP=('St. Paul','St. Heinrich','Sitz d.Verwaltung-Landkreis Fürth','Unsere Liebe Frau','Auferstehungskirche','Stadttheater')
keep=[]; need={1:np.zeros(n),-1:np.zeros(n)}; rm=0
for h in hs:
    pts=np.vstack([q[:,:2] for q in h['q']]); ii,d=rel(pts); ci,cd=rel(h['c']); a=np.abs(d).min(); h['a']=a; h['i']=int(ii[np.abs(d).argmin()]); 
    if a>470: continue
    polys=[Polygon(q[:,:2]).buffer(0) for q in h['q'] if len(q)>=3]; u=unary_union([p for p in polys if p.area>.05]); h['u']=u; h['ar']=u.area
    if u.is_empty or h['ar']<(14 if a<30 else 45) or (h['f'] in('31001_2463','51009_1610') and a>40) or h['top']<2.4: continue
    if h['f']=='51009_1610' and h['top']>25: continue
    if h['n']!='Fürth Hauptbahnhof' and band(h['c'][0],h['c'][1]): continue
    sd=1 if cd[0]>0 else -1; dep=(d*sd).min(); h['sd']=sd; h['dep']=dep; h['cd']=abs(cd[0])
    if h['n'] not in SP and (abs(cd[0])<8 or dep<-3): rm+=1; continue
    h['own']=max(0,LINE-dep); keep.append(h)
    if h['own']>0 and h['own']<18:
        for i in set(ii[np.abs(d)<LINE+12].tolist()): need[sd][i]=max(need[sd][i],h['own'])
print('entfernt',rm,'bleibt',len(keep))
for sd in(1,-1): 
    m=np.max([np.roll(need[sd],k) for k in range(-3,4)],0); need[sd]=gaussian_filter1d(m,2,mode='wrap')
for h in keep:
    f=np.clip(1-(h['a']-25)/75,0,1); sh=max(h['own'],need[h['sd']][h['i']]*f); 
    v=(h['c']-Q[h['i']])*0+np.array([-T[h['i'],1],T[h['i'],0]])*h['sd']*sh; h['q']=[np.c_[q[:,:2]+v,q[:,2]] for q in h['q']]; h['c']=h['c']+v
    ii,d=rel(np.vstack([q[:,:2] for q in h['q']])); h['a']=np.abs(d).min(); h['i']=int(ii[np.abs(d).argmin()])
K2=[]
for h in keep: # nach dem Rücken nochmals prüfen (Innenkurven)
    if h['a']<LINE-1.2 and h['n'] not in SP: continue
    h['u']=unary_union([p for p in (Polygon(q[:,:2]).buffer(0) for q in h['q'] if len(q)>=3) if p.area>.05]); K2.append(h)
print('nach dem Rücken',len(K2)); keep=K2
# ---- Kreuzungen: gerade Stellen, an denen am wenigsten Haus im Weg steht
st=STRtree([h['u'] for h in keep]); cost=np.full(n,1e9)
for i in range(n):
    if np.abs(K[np.arange(i-9,i+10)%n]).max()>.003 or any(abs((i-(a+b)/2+n/2)%n-n/2)<(b-a)/2+34 for a,b in UF): continue
    t,r=T[i],np.array([-T[i,1],T[i,0]]); bx=Polygon([Q[i]+r*x+t*y for x,y in((-98,-11),(98,-11),(98,11),(-98,11))]); cost[i]=sum(keep[k]['u'].intersection(bx).area for k in st.query(bx))
CR=[]
for i in np.argsort(cost):
    if cost[i]>1300 or len(CR)>=5: break
    if all(min(abs(i-c),n-abs(i-c))>150 for c in CR) and 40<i<n-40: CR.append(int(i))
print('Kreuzungen',[(c,round(cost[c])) for c in sorted(CR)]); CR.sort()
rmv=set()
for i in CR:
    t,r=T[i],np.array([-T[i,1],T[i,0]]); bx=Polygon([Q[i]+r*x+t*y for x,y in((-100,-11.5),(100,-11.5),(100,11.5),(-100,11.5))]); rmv|={int(k) for k in st.query(bx) if keep[k]['u'].intersection(bx).area>2}
print('für Kreuzungen entfernt',len(rmv)); keep=[h for k,h in enumerate(keep) if k not in rmv]
# ---- sichtbare Außenwände
st=STRtree([h['u'] for h in keep]); out=bytearray(); nv=ne=0
def tri_area(q): return abs(Polygon(q[:,:2]).area)
rec=[]
for hi_,h in enumerate(keep):
    qs=[]
    for q in h['q']:
        if len(q)<3 or tri_area(q)<.25: continue
        a=np.round(q*10).astype(int); m=[k for k in range(len(a)) if (a[k]!=a[k-1]).any()]; a=a[m]
        # fast gerade Punkte weglassen
        while len(a)>4:
            v=[np.linalg.norm(np.cross((a[k]-a[k-1]).astype(float),(a[(k+1)%len(a)]-a[k]).astype(float)))/(np.linalg.norm(a[(k+1)%len(a)]-a[k-1])+1e-6) for k in range(len(a))]; j=int(np.argmin(v))
            if v[j]>1.2: break
            a=np.delete(a,j,0)
        if len(a)>=3: qs.append(a)
    if not qs: continue
    E=collections.Counter(tuple(sorted((tuple(a[k-1]),tuple(a[k])))) for a in qs for k in range(len(a)))
    org=np.round(h['c']).astype(int); F=[]
    for a in qs:
        if Polygon(a[:,:2]).exterior.is_ccw: a=a[::-1]
        fl=[]
        for k in range(len(a)):
            p,q=a[k],a[(k+1)%len(a)]; L_=np.hypot(*(q-p)[:2]); vis=0
            if L_>3 and E[tuple(sorted((tuple(p),tuple(q))))]<2:
                m=(p+q)[:2]/20.; nn=np.array([(q-p)[1],-(q-p)[0]])/L_; o=m+nn*.5
                if h['u'].contains(Point(*o)): nn=-nn; o=m+nn*.5
                top=max(p[2],q[2])/10.; vis=1
                if h['u'].buffer(-.05).contains(Point(*o)): vis=1 # Stufe im Dach
                else:
                    for j in st.query(Point(*o)):
                        if j!=hi_ and keep[j]['u'].contains(Point(*o)) and keep[j]['top']>top-1.0: vis=0;break
            fl.append(vis)
        F.append((a,fl)); nv+=len(a); ne+=sum(fl)
    i,d=rel(h['c'])
    kind={'31001_1000':0,'31001_2000':1,'31001_3041':3}.get(h['f'],2)
    if h['n'] in SP: kind=4+SP.index(h['n'])
    rec.append((h,org,F,kind,int(i[0])))
rec.sort(key=lambda r:r[4])
for h,org,F,kind,i in rec:
    y=float(hg(org.astype(float))[0]); out+=struct.pack('<hhhHBBH',org[0],org[1],round(y*10),h['i'],kind,len(F) if len(F)<256 else 255,min(65535,int(h['a']*10)))
    for a,fl in F[:255]:
        out+=struct.pack('<B',len(a))
        for p,v in zip(a,fl): out+=struct.pack('<hhH',int(np.clip(p[0]-org[0]*10,-32000,32000)),int(np.clip(p[1]-org[1]*10,-32000,32000)),(max(0,int(p[2]))<<1)|v)
print('Häuser',len(rec),'Dachpunkte',nv,'Wände',ne,'Bytes',len(out))
# ---- Nebenstraßen, Bäume, Parks
used={'Schwabacher Straße','Fichtenstraße','Herrnstraße','Jakobinenstraße','Nürnberger Straße','Königstraße'}
ways=[]; W={'primary':10,'secondary':9.5,'tertiary':9,'residential':8,'living_street':7,'pedestrian':8,'unclassified':8}
for e in osm:
    t=e.get('tags',{})
    if e['type']=='way' and t.get('highway') in W and len(e['p'])>1:
        ls=LineString([g(*p) for p in e['p']]).simplify(.8); q=np.array(ls.coords); a=np.abs(rel(q)[1])
        if a.min()>330 or np.median(a)<16: continue
        ways.append([round(W[t['highway']]*1.15,1),[round(float(v)) for p in q for v in p]])
# Reste der echten Straßen dort, wo die Rennstrecke die Ecke abkürzt
dn=[]
for (ax,ay),(bx,by) in zip(R,R[1:]+R[:1]):
    k=max(1,int(math.dist((ax,ay),(bx,by))//4)); dn+=[(ax+(bx-ax)*j/k,ay+(by-ay)*j/k) for j in range(k)]
off=np.abs(rel(np.array(dn))[1])>6; m=len(dn); st0=[i for i in range(m) if off[i] and not off[i-1]]
for i in st0:
    j=i
    while off[j%m]: j+=1
    q=[dn[k%m] for k in range(i-3,j+4)]
    if j-i>1: ways.append([15,[round(float(v)) for p in LineString(q).simplify(.6).coords for v in p]])
print('Straßenreste',len(st0))
ht=STRtree([r[0]['u'].buffer(1.2) for r in rec]); free=lambda p:len(ht.query(Point(*p),predicate='within'))==0
trees=[]
for e in osm:
    if e.get('tags',{}).get('natural')=='tree' and e['type']=='node':
        p=np.array(g(*e['p'][0])); a=abs(rel(p)[1][0])
        if 12.5<a<260 and free(p): trees.append(p)
rng=np.random.default_rng(5); park=[]
for e in osm:
    t=e.get('tags',{})
    if e['type']=='way' and len(e.get('p',[]))>3 and e['p'][0]==e['p'][-1] and (t.get('leisure') in('park','garden') or t.get('landuse') in('forest','grass','cemetery') or t.get('natural')=='wood'):
        pg=Polygon([g(*p) for p in e['p']]).buffer(0)
        if pg.is_empty or pg.area<150: continue
        a=abs(rel(np.array(pg.representative_point().coords[0]))[1][0])
        if a>420 and pg.area<9000: continue
        if t.get('leisure') in('park',) or t.get('landuse')=='grass' or t.get('natural')=='wood' or t.get('landuse')=='forest': park.append(pg)
        x0,y0,x1,y1=pg.bounds
        for _ in range(min(500,int(pg.area/(170 if t.get('leisure')=='park' else 330)))):
            p=rng.uniform((x0,y0),(x1,y1)); a=abs(rel(p)[1][0])
            if pg.contains(Point(*p)) and 15<a<420 and free(p): trees.append(p)
trees=np.round(np.array(trees)).astype(int); print('Wege',len(ways),'Bäume',len(trees),'Grün',len(park))
# Grünraster: 1 Bit je 20 m
gp=unary_union(park); gn=(170,130); bits=np.zeros(gn[0]*gn[1],np.uint8); from shapely.prepared import prep; pp=prep(gp)
for j in range(gn[1]):
    for i in range(gn[0]): bits[j*gn[0]+i]=pp.contains(Point(-1700+(i+.5)*20,-1300+(j+.5)*20))
b64=lambda a:base64.b64encode(bytes(a)).decode()
A=lambda a:json.dumps([round(float(v),1) for v in a],separators=(',',':'))
f=lambda i:round(i/n,5)
names=[('Nürnberger Straße',(402,17)),('Königstraße',(50,347)),('Königstraße',(-120,665)),('Schwabacher Straße',(-226,430)),('Schwabacher Straße',(-338,-98)),('Schwabacher Straße',(-388,-320)),('Fichtenstraße',(-318,-445)),('Fichtenstraße',(24,-535)),('Herrnstraße',(420,-566)),('Jakobinenstraße',(700,-250)),('Nürnberger Straße',(690,-133))]
nm=[[t,int(rel(np.array(g(*p)))[0][0])] for t,p in names]; mk={k:int(rel(np.array(g(*p)))[0][0]) for k,p in dict(rathaus=(-215,665),theater=(-39,552),freiheit=(60,300)).items()}
ped=[f(rel(np.array(g(-226,560)))[0][0]),f(rel(np.array(g(-263,200)))[0][0])]
js='''// Fürth nach echten Karten, erzeugt von tools/fuerth/bau.py – nicht von Hand ändern.
// Häuser: Bayerische Vermessungsverwaltung – www.geodaten.bayern.de (CC BY 4.0), verändert. Straßen, Bahn, Bäume, Grün: © OpenStreetMap-Mitwirkende (ODbL).
export const F = { x: %s, y: %s, z: %s, uf: %s, cross: %s, ped: %s, names: %s, mark: %s,
 hg: { x0: %d, z0: %d, c: %d, nx: %d, nz: %d, v: %s }, green: '%s', rail: { x: %s, lo: %s, hi: %s },
 ways: %s,
 trees: '%s',
 houses: '%s' };
'''%(A(Q[:,0]),A(Y),A(Q[:,1]),json.dumps([[f(a),f(b)] for a,b in UF]),json.dumps([f(c) for c in CR]),json.dumps(ped),json.dumps(nm,ensure_ascii=False),json.dumps(mk),G0[0],G0[1],GC,GN[0],GN[1],A(HG.ravel()),b64(np.packbits(bits)),A(xs),A(lo),A(hi),json.dumps(ways,separators=(',',':')),b64(trees.astype('<i2').tobytes()),b64(out))
open('../../web3d/js/fuerth.js','w').write(js); print('Datei',len(js),n)
