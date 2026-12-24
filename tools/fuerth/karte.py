from route import *
import matplotlib; matplotlib.use('Agg'); import matplotlib.pyplot as plt, json
from matplotlib.collections import PolyCollection, LineCollection
from matplotlib.patheffects import withStroke
W=[((-263,200),'Schwabacher Straße'),((-410,-422),'Fichtenstraße'),((209,-585),'Fichtenstraße'),((380,-579),'Herrnstraße'),((649,-412),'Jakobinenstraße'),((745,-161),'Nürnberger Straße'),((118,187),'Königstraße'),((-166,719),'Königstraße'),((-227,608),'Schwabacher Straße')]
pref={'Schwabacher Straße','Fichtenstraße','Herrnstraße','Jakobinenstraße','Nürnberger Straße','Königstraße','Kohlenmarkt','Brandenburger Straße','Stresemannplatz','Ritterstraße'}
pt=[near(*w) for w in W]; R=[]
for a,b in zip(pt,pt[1:]+pt[:1]): R+=path(a,b,pref)[:-1]
L=sum(math.dist(a,b) for a,b in zip(R,R[1:]+R[:1])); print('Länge',round(L)); names=[]
for a,b in zip(R,R[1:]+R[:1]):
    n=G[a][b][1]
    if not names or names[-1][0]!=n: names.append([n,0])
    names[-1][1]+=round(math.dist(a,b))
print(names); json.dump(R,open('runde.json','w'))
gp=[]
for h in houses:
    for k,v in h['fs']:
        if k=='G': gp.append([(v[i]-OX,v[i+1]-OY) for i in range(0,len(v),3)])
fig=plt.figure(figsize=(14,14*1700/1700),dpi=110); ax=fig.add_axes([0,0,1,1]); ax.set_facecolor('#f3efe6')
for e in osm:
    t=e.get('tags',{})
    if e['type']=='way' and len(e.get('p',[]))>2 and e['p'][0]==e['p'][-1]:
        if t.get('leisure') in('park','garden') or t.get('landuse') in('grass','forest','cemetery','meadow') or t.get('natural')=='wood': ax.fill(*zip(*e['p']),color='#cfe0b8',lw=0)
        if t.get('natural')=='water': ax.fill(*zip(*e['p']),color='#9cc7e0',lw=0)
S=lambda f:[e['p'] for e in osm if e['type']=='way' and f(e.get('tags',{}))]
ax.add_collection(LineCollection(S(lambda t:'highway' in t and t['highway'] not in('footway','path','steps','cycleway','service')),colors='white',lw=5))
ax.add_collection(LineCollection(S(lambda t:t.get('waterway') in('river','stream')),colors='#9cc7e0',lw=9))
ax.add_collection(PolyCollection(gp,facecolors='#d2c4ae',edgecolors='#b8a78c',lw=.4))
ax.add_collection(LineCollection(S(lambda t:t.get('railway')=='rail'),colors='#6b6b6b',lw=1.4))
X=R+R[:1]; ax.plot(*zip(*X),color='white',lw=13,solid_joinstyle='round'); ax.plot(*zip(*X),color='#d63d2a',lw=8,solid_joinstyle='round')
for i in range(6,len(X)-1,max(1,len(X)//14)):
    a,b=X[i],X[i+1]; d=math.dist(a,b)
    if d>8: ax.annotate('',((a[0]+b[0])/2+(b[0]-a[0])/d*14,(a[1]+b[1])/2+(b[1]-a[1])/d*14),((a[0]+b[0])/2,(a[1]+b[1])/2),arrowprops=dict(arrowstyle='-|>',color='white',lw=0,fc='white',mutation_scale=16),zorder=6)
fx=[withStroke(linewidth=4,foreground='white')]
for x,y,t,r in [(-275,420,'Schwabacher Straße\n(Fußgängerzone)',90),(-450,-240,'Schwabacher Straße',76),(-110,-535,'Fichtenstraße',-14),(480,-605,'Herrnstraße',16),(745,-255,'Jakobinenstraße',66),(480,30,'Nürnberger Straße',-27),(50,500,'Königstraße',-62)]: ax.text(x,y,t,rotation=r,ha='center',va='center',fontsize=14,weight='bold',color='#8c1f12',path_effects=fx)
for x,y,t,dx,dy in [(-215,665,'Rathaus',-150,40),(-39,552,'Stadttheater',150,70),(-241,1000,'St. Michael',130,30),(-100,230,'Fürther Freiheit',70,-60),(-335,-50,'Bahnunterführung 1',-190,10),(663,-370,'Bahnunterführung 2',190,-70),(-60,-95,'Hauptbahnhof',0,-60)]:
    ax.plot(x,y,'o',ms=10,color='#1d5fa8',mec='white',mew=2,zorder=8); ax.annotate(t,(x,y),(x+dx,y+dy),fontsize=13,ha='center',color='#123f70',weight='bold',arrowprops=dict(arrowstyle='-',color='#1d5fa8'),path_effects=fx,zorder=9)
ax.text(-690,-790,'Häuser: Bayerische Vermessungsverwaltung (CC BY 4.0) · Straßen: © OpenStreetMap-Mitwirkende (ODbL)',fontsize=10,path_effects=fx)
ax.set_xlim(-720,1000); ax.set_ylim(-810,1080); ax.set_aspect('equal','box'); ax.axis('off'); fig.savefig('runde.png')
