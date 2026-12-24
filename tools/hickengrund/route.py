from geo import *
import heapq,collections
G=collections.defaultdict(dict)
K={'primary':1,'secondary':1,'tertiary':1.4,'residential':1.6,'unclassified':1.6,'living_street':2,'primary_link':1.1,'secondary_link':1.1}
def lab(t): return ' '.join(x for x in(t.get('ref',''),t.get('name',''))if x)
for e in E:
    t=e['t']
    if e['y']=='w' and t.get('highway') in K and t.get('area')!='yes':
        ow=t.get('oneway')=='yes' or t.get('junction')=='roundabout'
        for a,b in zip(e['g'],e['g'][1:]):
            d=math.dist(a,b); G[a][b]=(d,lab(t),K[t['highway']],t)
            if not ow: G[b][a]=(d,lab(t),K[t['highway']],t)
            else: G[b]
def near(p,name): return min((q for q in G if any(name in v[1] for v in G[q].values())),key=lambda q:math.dist(p,q))
def path(a,b,pref=()):
    D={a:0};Q={};H=[(0,a)]
    while H:
        d,u=heapq.heappop(H)
        if u==b: break
        if d>D[u]: continue
        for v,(w,n,k,t) in G[u].items():
            c=d+w*(.4 if any(p in n for p in pref) else k)
            if c<D.get(v,1e18): D[v]=c;Q[v]=u;heapq.heappush(H,(c,v))
    r=[b]
    while r[-1]!=a: r.append(Q[r[-1]])
    return r[::-1]
if __name__=='__main__':
    qs=[q for q in G if any('Hickengrundstraße' in v[1] for v in G[q].values())]
    for q in sorted(qs):
        o={v[1] for v in G[q].values()}; print([round(x) for x in q],o if len(o)>1 or len(G[q])==1 else '')
    W=[((1968,1375),'Hickengrundstraße'),((1600,300),'L 730'),((1200,-50),'L 911 Lützelner'),((-780,-280),'L 911'),((-3000,-900),'L 911'),((-3080,-640),'B 54'),((-2420,2250),'L 723 Gambach'),((-1900,2700),'L 531'),((700,3850),'L 531 Dill'),((2300,3800),'L 730')]
    pt=[near(*w) for w in W]; R=[]
    for a,b in zip(pt,pt[1:]+pt[:1]): R+=path(a,b,('Hickengrundstraße',))[:-1]
    names=[]; s=0
    for a,b in zip(R,R[1:]+R[:1]):
        n=G[a][b][1]
        if not names or names[-1][0]!=n: names.append([n,0,round(s)])
        d=math.dist(a,b); names[-1][1]+=round(d); s+=d
    print(round(s)); [print(x) for x in names]; json.dump(R,open('runde.json','w'))
