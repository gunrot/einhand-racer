# Macht aus OpenStreetMap (ODbL) und Höhenkacheln (Terrain Tiles) die Spieldaten js/hickengrund.js
from geo import *
import sys,base64,struct,collections
from scipy.ndimage import gaussian_filter1d
from scipy.spatial import cKDTree
from shapely.geometry import Polygon,Point,LineString,MultiPolygon,box
from shapely.affinity import rotate
from shapely.ops import unary_union,polygonize,linemerge
from shapely.strtree import STRtree
from shapely import contains_xy
CX,CY,Z0=-300,1560,310        # Mitte der Karte, Höhe null
LINE=13.4; RM=float(sys.argv[1]) if len(sys.argv)>1 else 62
g=lambda p:(p[0]-CX,-(p[1]-CY))
def ll(p):
    a,o=50.72,8.12
    for _ in range(4):
        x,y=utm(a,o); a+=(p[1]+OY-y)/111230; o+=(p[0]+OX-x)/(111320*math.cos(math.radians(a)))
    return a,o
# ---- Höhenfeld 40 m, im Spiel als kubischer B-Spline ausgewertet
GC,G0,GN=40,(-3560,-3280),(179,165)
HG=np.array([[hoehe(*ll((G0[0]+i*GC+CX,-(G0[1]+j*GC)+CY)))-Z0 for i in range(GN[0])] for j in range(GN[1])]); print('Gelände',HG.min().round(),HG.max().round())
def bs(t): return np.array([(1-t)**3,3*t**3-6*t*t+4,-3*t**3+3*t*t+3*t+1,t**3])/6
def hg(p):
    p=np.atleast_2d(np.asarray(p,float)); u=np.clip((p[:,0]-G0[0])/GC,1,GN[0]-3.001); v=np.clip((p[:,1]-G0[1])/GC,1,GN[1]-3.001); i=u.astype(int); j=v.astype(int); a,b=bs(u-i),bs(v-j)
    return sum(a[m]*b[n]*HG[j+n-1,i+m-1] for m in range(4) for n in range(4))
# ---- Route
R=[tuple(p) for p in json.load(open('runde.json'))]
while True:
    j=[k for k in range(len(R)) if min(math.dist(R[k],R[k-1]),math.dist(R[k],R[(k+1)%len(R)]))<16 and np.dot(np.subtract(R[k],R[k-1]),np.subtract(R[(k+1)%len(R)],R[k]))<.35*math.dist(R[k],R[k-1])*math.dist(R[k],R[(k+1)%len(R)])]
    if not j: break
    R.pop(j[0])
R=[g(p) for p in R]
def resamp(Q):
    P=np.r_[Q,Q[:1]]; L=np.r_[0,np.cumsum(np.hypot(*np.diff(P,axis=0).T))]; n=round(L[-1]/4); s=np.arange(n)*L[-1]/n; return np.c_[np.interp(s,L,P[:,0]),np.interp(s,L,P[:,1])],L,n
def curv(Q):
    T=np.roll(Q,-1,0)-np.roll(Q,1,0); return (lambda a:(np.roll(a,-1)-np.roll(a,1)+np.pi)%(2*np.pi)-np.pi)(np.arctan2(T[:,1],T[:,0]))/8
Q,L,n=resamp(np.array(R)); Q=gaussian_filter1d(Q,4,axis=0,mode='wrap')
for it in range(12000):
    k=np.abs(gaussian_filter1d(curv(Q),2,mode='wrap')); m=k>1/RM
    if not m.any(): break
    w=gaussian_filter1d(np.convolve(np.r_[m[-6:],m,m[:6]].astype(float),np.ones(13),'valid').clip(0,1),3,mode='wrap')[:,None]
    Q=Q+w*.45*(.5*(np.roll(Q,1,0)+np.roll(Q,-1,0))-Q)
    if it%25==24: Q,L,n=resamp(Q)
Q,L,n=resamp(Q); K=np.abs(gaussian_filter1d(curv(Q),8,mode='wrap'))
a0=cKDTree(Q).query(g((1905,1310)))[1]; c=[(K[np.arange(a0+o-20,a0+o+14)%n].max(),(a0+o)%n) for o in range(-60,90)]; k0=min(c)[1]; Q=np.roll(Q,-k0,axis=0)
T=np.roll(Q,-1,0)-np.roll(Q,1,0); T/=np.hypot(*T.T)[:,None]; K=curv(Q); ds=L[-1]/n
print('Länge',round(L[-1]),n,'Runden',it,'Startkrümmung',min(c)[0].round(4),'engste',[(int(i),round(1/abs(K[i]))) for i in range(n) if abs(K[i])>.009 and abs(K[i])==np.abs(K[max(0,i-12):i+13]).max()])
tree=cKDTree(Q)
def rel(pts):
    pts=np.atleast_2d(pts); d,i=tree.query(pts); v=pts-Q[i]; return i,-v[:,0]*T[i,1]+v[:,1]*T[i,0]
st=lambda x,y:int(rel(np.array(g((x,y))))[0][0])
Y=gaussian_filter1d(hg(Q),11,mode='wrap')
off=lambda i,c:np.abs((i-c+n/2)%n-n/2); I=np.arange(n)
# ---- Bahn: Hauptgleis, Höhen passend zu den vier Kreuzungen
UE=[st(1166,-39),st(2273,3925)]; BR=st(2413,2565); BU=st(-1970,2622)
YN=Y.copy()
for c in UE: Y+=6.6*np.exp(-(off(I,c)*ds/75)**2/2*1.0)
for c in UE: Y=np.where(off(I,c)<9,np.maximum(Y,YN[c]+6.3),Y)
Y-=1.6*np.exp(-(off(I,BR)*ds/70)**2/2); Y=gaussian_filter1d(Y,3,mode='wrap'); gr=np.gradient(Y)/ds; print('Steigung',gr.min().round(3),gr.max().round(3),'Kreuzungen',UE,BR,BU,'von',n)
rl=linemerge([LineString([g(p) for p in e['g']]) for e in E if e['y']=='w' and e['t'].get('railway')=='rail' and e['t'].get('usage')=='branch' and 'service' not in e['t']]); RL=[]
for ls in getattr(rl,'geoms',[rl]):
    m=int(ls.length/10)
    if m<20: continue
    p=np.array([ls.interpolate(k*ls.length/m).coords[0] for k in range(m+1)]); a=np.abs(rel(p)[1]); ok=np.where(a<1500)[0]
    if len(ok)<20: continue
    p=p[ok.min():ok.max()+1]; h=gaussian_filter1d(hg(p),9)+.5
    for c,z in [(UE[0],None),(UE[1],None),(BR,Y[BR]+6.9),(BU,Y[BU]+.02)]:
        d=np.hypot(*(p-Q[c]).T); k=int(d.argmin())
        if d[k]>14: continue
        z_=YN[c]+.4 if z is None else z; h=h+(z_-h[k])*np.exp(-(((np.arange(len(p))-k)*10)/(170 if c==BR else 90))**2/2)
    RL.append([[round(float(v),1) for v in (*q,z)] for q,z in zip(p,h)]); print('Gleis',len(p))
railL=[LineString([(a[0],a[1]) for a in r]) for r in RL]; railU=unary_union(railL).buffer(7)
# ---- Flächen
def ring(e):
    if e['y']=='w': return [Polygon([g(p) for p in e['g']]).buffer(0)] if len(e['g'])>3 and e['g'][0]==e['g'][-1] else []
    o=[LineString([g(p) for p in q]) for r,q in e.get('m',[]) if r!='inner' and len(q)>1]; i=[LineString([g(p) for p in q]) for r,q in e.get('m',[]) if r=='inner' and len(q)>1]
    if not o: return []
    a=unary_union(list(polygonize(unary_union(o)))); b=unary_union(list(polygonize(unary_union(i)))) if i else None
    return [a.difference(b) if b is not None else a]
def fl(f): return unary_union([p for e in E if f(e['t']) for p in ring(e) if not p.is_empty])
wald=fl(lambda t:t.get('landuse')=='forest' or t.get('natural')=='wood'); wohn=fl(lambda t:t.get('landuse') in('residential','farmyard')); acker=fl(lambda t:t.get('landuse')=='farmland'); gew=fl(lambda t:t.get('landuse') in('industrial','commercial','retail')); busch=fl(lambda t:t.get('natural')=='scrub'); see=fl(lambda t:t.get('natural')=='water')
RC,RN=12,(592,546); xs=G0[0]+60+(np.arange(RN[0])+.5)*RC; zs=G0[1]+60+(np.arange(RN[1])+.5)*RC; XX,ZZ=np.meshgrid(xs,zs); C=np.zeros(XX.shape,np.uint8)
for v,p in((3,acker),(1,wald),(5,busch),(2,wohn),(4,gew),(6,see)): C[contains_xy(p,XX.ravel(),ZZ.ravel()).reshape(C.shape)]=v
print('Anteile',{k:round(float((C==k).mean()),3) for k in range(7)})
def kl(p):
    i=int((p[0]-G0[0]-60)//RC); j=int((p[1]-G0[1]-60)//RC); return C[min(max(j,0),RN[1]-1),min(max(i,0),RN[0]-1)]
# ---- Häuser in Rechtecke zerlegen
def rects(P):
    P=P.buffer(0); 
    if P.geom_type!='Polygon': P=max(P.geoms,key=lambda q:q.area)
    c=np.array(P.exterior.coords); d=np.diff(c,axis=0); l=np.hypot(*d.T); a=np.arctan2(d[:,1],d[:,0])
    an=np.angle((l*l*np.exp(4j*a)).sum())/4; R_=rotate(P,-an,origin=(0,0),use_radians=True); b=R_.bounds; W=b[2]-b[0]; H_=b[3]-b[1]; out=[]
    if P.area>.86*W*H_: f=math.sqrt(P.area/(W*H_)); out=[((b[0]+b[2])/2,(b[1]+b[3])/2,W*f,H_*f)]
    else:
        def ax(v,lo,hi):
            v=sorted(v); o=[lo]
            for x in v:
                if x-o[-1]>1.3: o.append(x)
            if hi-o[-1]<.6 and len(o)>1: o[-1]=hi
            elif o[-1]!=hi: o.append(hi)
            return o
        q=np.array(R_.exterior.coords); X=ax(q[:,0],b[0],b[2]); Z=ax(q[:,1],b[1],b[3])
        if len(X)>14 or len(Z)>14: X=list(np.linspace(b[0],b[2],9)); Z=list(np.linspace(b[1],b[3],9))
        M=np.zeros((len(Z)-1,len(X)-1),bool)
        for j in range(len(Z)-1):
            for i in range(len(X)-1): ce=box(X[i],Z[j],X[i+1],Z[j+1]); M[j,i]=R_.intersection(ce).area>.55*ce.area
        for _ in range(5):
            be=(0,)
            for j0 in range(M.shape[0]):
                for i0 in range(M.shape[1]):
                    if not M[j0,i0]: continue
                    im=M.shape[1]
                    for j1 in range(j0,M.shape[0]):
                        i=i0
                        while i<im and M[j1,i]: i+=1
                        im=i
                        if im==i0: break
                        A=(X[im]-X[i0])*(Z[j1+1]-Z[j0])
                        if A>be[0]: be=(A,i0,im,j0,j1+1)
            if be[0]<max(6,.05*P.area): break
            _,i0,im,j0,j1=be; M[j0:j1,i0:im]=False
            if min(X[im]-X[i0],Z[j1]-Z[j0])>1.8: out.append(((X[i0]+X[im])/2,(Z[j0]+Z[j1])/2,X[im]-X[i0],Z[j1]-Z[j0]))
        if not out: out=[((b[0]+b[2])/2,(b[1]+b[3])/2,W*.8,H_*.8)]
    co,si=math.cos(an),math.sin(an); return an,[(x*co-z*si,x*si+z*co,w,h) for x,z,w,h in out]
ORT=[('Holzhausen',1949,1541),('Niederdresselndorf',1555,-120),('Lützeln',-782,-283),('Burbach',-2300,2560),('Würgendorf',820,3920)]
oc=np.array([g(p[1:]) for p in ORT]); hs=[]; need={1:np.zeros(n),-1:np.zeros(n)}; rng=np.random.default_rng(3)
KIR={133049266:9,301450121:8,322321221:7,51049452:7,246720957:6,305833759:7,314503753:7,314503551:7}
for e in E:
    t=e['t']
    if e['y']!='w' or 'building' not in t or t['building'] in('roof','carport','greenhouse','bunker','ruins') or len(e['g'])<4: continue
    P=Polygon([g(p) for p in e['g']]).buffer(0)
    if P.is_empty or P.area<11: continue
    if P.geom_type!='Polygon': P=max(P.geoms,key=lambda q:q.area)
    c=np.array(P.centroid.coords[0]); 
    if min(c[0]-G0[0],G0[0]+GC*GN[0]-c[0],c[1]-G0[1],G0[1]+GC*GN[1]-c[1])<200: continue
    ci,cd=rel(c); cd=float(cd[0]); A=P.area; B=t['building']; k=KIR.get(e['i'],0)
    if abs(cd)>520 or (abs(cd)>140 and A<34) or (abs(cd)>300 and A<60): 
        if not k: continue
    if P.intersects(railU) and not k: continue
    pts=np.array(P.exterior.coords); ii,d=rel(pts); sd=1 if cd>0 else -1; dep=(d*sd).min()
    if abs(cd)<8 or dep<-3: continue
    lv=t.get('building:levels','').split(';')[0].replace(',','.'); lv=float(lv) if lv.replace('.','').isdigit() else 0
    typ=k or (2 if B in('industrial','warehouse','commercial','retail','hangar','service') and A>120 or A>620 else 1 if B in('garage','garages','shed','hut','service') or A<42 else 3 if B in('barn','farm_auxiliary','stable','cowshed') else 5 if B in('school','kindergarten','office','apartments','hospital','fire_station','public','civic') or A>420 else 0)
    hs.append(dict(P=P,c=c,i=int(ii[np.abs(d).argmin()]),a=abs(d).min(),sd=sd,own=max(0,LINE-dep),typ=typ,lv=lv,A=A,old=np.hypot(*(oc-c).T).min()<260 or 'historic' in t or 'heritage' in t,ii=ii,d=d))
    if 0<hs[-1]['own']<15:
        for i in set(ii[np.abs(d)<LINE+10].tolist()): need[sd][i]=max(need[sd][i],hs[-1]['own'])
for sd in(1,-1): need[sd]=gaussian_filter1d(np.max([np.roll(need[sd],k) for k in range(-3,4)],0),2,mode='wrap')
keep=[]
for h in hs:
    f=np.clip(1-(h['a']-22)/40,0,1); sh=max(h['own'],need[h['sd']][h['i']]*f); v=np.array([-T[h['i'],1],T[h['i'],0]])*h['sd']*sh
    from shapely.affinity import translate
    h['P']=translate(h['P'],*v); h['c']=h['c']+v; ii,d=rel(np.array(h['P'].exterior.coords)); h['a']=np.abs(d).min(); h['i']=int(ii[np.abs(d).argmin()])
    if h['a']<LINE-1.3 and h['typ']<6: continue
    keep.append(h)
print('Häuser',len(hs),'->',len(keep),collections.Counter(h['typ'] for h in keep),'verschoben',sum(h['own']>0 for h in keep),'Kirche Ndd',[(h['c'].round(),h['a'].round(),h['i']) for h in keep if h['typ']==9])
# ---- Ampelkreuzungen: je eine in Burbach und Würgendorf
kn=[h for h in keep if h['typ']==9][0]; blick=MultiPolygon([Polygon([p,q,kn['c']]).buffer(2) for p,q in zip(Q[262:296:2],Q[264:298:2])]).buffer(0) # freier Blick von der Straße auf die Kirche in Niederdresselndorf
m0=len(keep); keep=[h for h in keep if h['typ']>5 or not h['P'].intersects(blick)]; print('für den Kirchenblick weggelassen',m0-len(keep))
tr=STRtree([h['P'] for h in keep]); CR=[]
for lo,hi in((st(-900,3420)-0,st(700,3850)+60),(st(-2420,2150)-160,st(-1950,2700))):
    be=(1e9,)
    for i in range(lo,hi,2):
        if np.abs(K[np.arange(i-9,i+10)%n]).max()>.0045 or min(off(i,c) for c in UE+[BR,BU])<34: continue
        t,r=T[i],np.array([-T[i,1],T[i,0]]); bx=Polygon([Q[i]+r*x+t*y for x,y in((-98,-11),(98,-11),(98,11),(-98,11))]); near=len(tr.query(bx.buffer(60))); co=sum(keep[k]['P'].intersection(bx).area for k in tr.query(bx))-near*6
        if co<be[0]: be=(co,i)
    if len(be)>1: CR.append(be[1])
rmv=set()
for i in CR:
    t,r=T[i],np.array([-T[i,1],T[i,0]]); bx=Polygon([Q[i]+r*x+t*y for x,y in((-100,-11.5),(100,-11.5),(100,11.5),(-100,11.5))]); rmv|={int(k) for k in tr.query(bx) if keep[k]['P'].intersection(bx).area>2 and keep[k]['typ']<6}
keep=[h for k,h in enumerate(keep) if k not in rmv]; CR.sort(); print('Ampeln',CR,'dafür entfernt',len(rmv))
keep.sort(key=lambda h:h['i']); out=bytearray(); nb=0
for h in keep:
    an,rs=rects(h['P']); rs.sort(key=lambda r:-r[2]*r[3]); ty=h['typ']; seed=int(rng.integers(256)); A=h['A']
    fl_=h['lv'] or {0:2 if rng.random()<(.75 if h['old'] else .45) else 1.4,1:.9,2:2.4 if A>700 else 1.7,3:1.7,5:2.6 if A<900 else 2.2}.get(ty,2); ea={0:.7+2.75*fl_,1:2.5,2:1.2+3*fl_,3:1+2.8*fl_,5:.8+3.1*fl_}.get(ty,6); ea=min(ea,16)
    pit=(.9 if h['old'] else .78)+rng.uniform(-.08,.12) if ty in(0,3) else .5
    if ty in(6,7,8,9): rs=rs[:1] if ty==9 else rs
    m=min(rs[0][2],rs[0][3])/2*pit
    for q,(x,z,w,d) in enumerate(rs):
        a=an
        if w<d: w,d,a=d,w,an+math.pi/2
        ri=min(m,d/2*pit) if ty in(0,3) else (0 if ty==1 and seed%3 else d*.22) if ty==1 else (0 if ty in(2,5) and (A>420 or seed%2) else min(5,d*.3)); a=(a+math.pi)%(2*math.pi)-math.pi
        i,dd=rel((x,z)); out+=struct.pack('<hhHHhBBBBHB',round(x*5),round(z*5),round(w*10),round(d*10),round(a*1000),round(min(25,ea-(.0 if q==0 else (.25 if ty!=2 else (q%3)*.8)))*10),round(min(25,ri)*10),ty|(16 if h['old'] else 0)|(32 if q else 0),seed,int(i[0]),int(min(255,abs(dd[0])))); nb+=1
print('Kästen',nb,'Bytes',len(out))
# ---- Nebenstraßen und Feldwege
ways=[]; WW={'primary':8,'secondary':7.5,'tertiary':7,'residential':6,'living_street':5.5,'unclassified':6,'primary_link':6,'service':4,'track':3}
for e in E:
    t=e['t']; hw=t.get('highway')
    if e['y']=='w' and hw in WW and len(e['g'])>1 and not t.get('tunnel'):
        q=np.array(LineString([g(p) for p in e['g']]).simplify(1.0).coords); a=np.abs(rel(np.array([LineString(q).interpolate(k/8,normalized=True).coords[0] for k in range(9)]))[1])
        if a.min()>(420 if hw not in('service','track') else 260) or np.median(a)<11: continue
        if hw=='service' and (a.min()>120 or LineString(q).length<25): continue
        ways.append([WW[hw] if hw not in('track',) else -3]+[[round(float(v)) for p in q for v in p]])
dn=[]
for (ax,ay),(bx,by) in zip(R,R[1:]+R[:1]):
    k=max(1,int(math.dist((ax,ay),(bx,by))//4)); dn+=[(ax+(bx-ax)*j/k,ay+(by-ay)*j/k) for j in range(k)]
of=np.abs(rel(np.array(dn))[1])>6; m=len(dn); s0=[i for i in range(m) if of[i] and not of[i-1]]
for i in s0:
    j=i
    while of[j%m]: j+=1
    if j-i>1: ways.append([9,[round(float(v)) for p in LineString([dn[k%m] for k in range(i-3,j+4)]).simplify(.6).coords for v in p]])
print('Wege',len(ways),'Punkte',sum(len(w[1])//2 for w in ways),'Straßenreste',len(s0))
bach=[]
for e in E:
    if e['y']=='w' and e['t'].get('waterway') in('stream','river') and not e['t'].get('tunnel') and len(e['g'])>1:
        q=np.array(LineString([g(p) for p in e['g']]).simplify(1.2).coords); a=np.abs(rel(q)[1])
        if a.min()<330: bach.append([4 if e['t'].get('name') in('Heller','Wetterbach') else 2.2,[round(float(v)) for p in q for v in p]])
ht=STRtree([h['P'].buffer(1.5) for h in keep]); free=lambda p:len(ht.query(Point(*p),predicate='within'))==0
trees=[]
for e in E:
    t=e['t'].get('natural')
    if t=='tree' and e['y']=='n': cand=[g(e['p'])]
    elif t=='tree_row' and e['y']=='w': ls=LineString([g(p) for p in e['g']]); cand=[ls.interpolate(k*9).coords[0] for k in range(int(ls.length/9)+1)]
    else: continue
    for p in cand:
        a=abs(rel(p)[1][0])
        if 12.5<a<420 and free(p) and not railU.contains(Point(*p)): trees.append(p)
print('Bäche',len(bach),'Bäume',len(trees))
# ---- Ortsdurchfahrten: wo beidseits Häuser dicht an der Straße stehen
RR=[g(p) for p in json.load(open('runde.json'))]; rls=LineString(RR+RR[:1]); sm=lambda m:int(rel(rls.interpolate(m%rls.length).coords[0])[0][0]) # Ortsgrenzen: Tempolimits auf der echten Strecke
nam=[]
for t,m0,m1 in(('Niederdresselndorf',1169,2128),('Lützeln',3376,4400),('Burbach',10423,11476),('Würgendorf',14426,16091),('Holzhausen',18847,rls.length+494)):
    i,j=sm(m0),sm(m1); nam.append((i,j if j>i else j+n,t,0))
print('Orte',nam)
f=lambda i:round((i%n)/n,5); km=lambda a,b:max(1,round(((b-a)%n)*ds/1000))
W=dict(nd=st(1567,-60),b54=st(-3060,-880),gam=st(-3070,-580),bur=st(-1968,2660),wue=st(2230,4120),hol=st(2230,1665),lue=st(-782,-283),buo=st(-2390,2380),wuo=st(200,3790),hoo=st(1949,1500),ndo=st(1650,150)); print(W)
weg=[[W['nd']-38,1,'Lützeln %d km\nBurbach %d km'%(km(W['nd'],W['lue']),km(W['nd'],W['buo'])),'L 911'],[W['b54']-45,1,'Burbach %d km\nSiegen'%km(W['b54'],W['buo']),'B 54'],[W['gam']-36,1,'Burbach %d km'%km(W['gam'],W['buo']),'L 723'],[W['bur']-60,1,'Würgendorf %d km\nHaiger'%km(W['bur'],W['wuo']),'L 531'],[W['wue']-45,1,'Holzhausen %d km\nNiederdresselndorf %d km'%(km(W['wue'],W['hol']),km(W['wue'],W['ndo'])),'L 730']]
stra=[['Hickengrundstraße',st(1900,1341)],['Westerwaldstraße',st(1700,250)],['Lützelner Straße',st(1380,-40)],['Oranienstraße',st(-560,-180)],['Oranienstraße',st(-2000,-800)],['Gambach',st(-2440,2200)],['Jägerstraße',st(-2250,2540)],['Ewald-Sahm-Straße',st(-1960,2700)],['Dillenburger Straße',st(500,3830)],['Dillenburger Straße',st(1500,4030)],['Hickengrundstraße',st(2093,1612)]]
b64=lambda a:base64.b64encode(bytes(a)).decode(); J=lambda a:json.dumps(a,separators=(',',':'),ensure_ascii=False); A=lambda a:J([round(float(v),1) for v in a])
c4=C.ravel(); c4=np.r_[c4,np.zeros(len(c4)%2,np.uint8)]; cb=(c4[::2]<<4|c4[1::2]).astype(np.uint8)
js=f'''// Hickengrund nach echten Karten, erzeugt von tools/hickengrund/bau.py – nicht von Hand ändern.
// Straßen, Häuser, Wald, Bäche, Bahn: © OpenStreetMap-Mitwirkende (ODbL). Höhen: Terrain Tiles (Tilezen/Mapzen, AWS Open Data).
export const F = {{ land: 1, x: {A(Q[:,0])}, y: {A(Y)}, z: {A(Q[:,1])}, uf: [], cross: {J([f(c) for c in CR])},
 br: {J([[c-6,c+6] for c in UE])}, rb: {BR}, bue: {BU}, ort: {J([[a,b,t] for a,b,t,_ in nam])}, weg: {J(weg)}, names: {J(stra)},
 ext: [{G0[0]+60},{G0[1]+60},{RN[0]*RC},{RN[1]*RC}],
 hg: {{ x0: {G0[0]}, z0: {G0[1]}, c: {GC}, nx: {GN[0]}, nz: {GN[1]}, b: '{b64(np.round(HG*10).astype('<i2').tobytes())}' }},
 kl: {{ c: {RC}, nx: {RN[0]}, nz: {RN[1]}, b: '{b64(cb.tobytes())}' }}, rail: {J(RL)},
 ways: {J(ways)},
 bach: {J(bach)},
 trees: '{b64(np.round(np.array(trees)*5).astype('<i2').tobytes())}',
 boxes: '{b64(out)}' }};
'''
open(sys.argv[2] if len(sys.argv)>2 else 'hickengrund.js','w').write(js); print('Datei',len(js))
