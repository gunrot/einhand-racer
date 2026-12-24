from geo import *
import heapq,collections
G=collections.defaultdict(dict)
for e in osm:
    t=e.get('tags',{})
    if t.get('highway') in('primary','secondary','tertiary','residential','living_street','pedestrian','unclassified','primary_link','secondary_link','tertiary_link') and e['type']=='way' and t.get('area')!='yes':
        for a,b in zip(e['p'],e['p'][1:]):
            d=math.dist(a,b); G[a][b]=(d,t.get('name','')); G[b][a]=(d,t.get('name',''))
def near(p,name): return min((q for q in G if any(v[1]==name for v in G[q].values())),key=lambda q:math.dist(p,q))
def path(a,b,pref):
    D={a:0};P={};H=[(0,a)]
    while H:
        d,u=heapq.heappop(H)
        if u==b: break
        if d>D[u]: continue
        for v,(w,n) in G[u].items():
            c=d+w*(1 if n in pref else 3)
            if c<D.get(v,1e18): D[v]=c;P[v]=u;heapq.heappush(H,(c,v))
    r=[b]
    while r[-1]!=a: r.append(P[r[-1]])
    return r[::-1]
if __name__=='__main__':
    for n in ['Schwabacher Straße','Fichtenstraße','Herrnstraße','Jakobinenstraße','Nürnberger Straße','Königstraße']:
        qs=[q for q in G if any(v[1]==n for v in G[q].values())]; e=[(round(q[0]),round(q[1]),sorted({v[1] for v in G[q].values()}-{n})) for q in qs if len({v[1] for v in G[q].values()})>1]
        print(n,sorted(e))
