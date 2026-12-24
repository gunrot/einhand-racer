from geo import *
import matplotlib; matplotlib.use('Agg'); import matplotlib.pyplot as plt
from matplotlib.collections import LineCollection,PolyCollection
from matplotlib.patheffects import withStroke
from matplotlib.colors import LightSource
from prof import ll
Q=json.load(open('profil.json')); X0,X1,Y0,Y1=-3900,3250,-1500,4650
gx=np.linspace(X0,X1,300); gy=np.linspace(Y0,Y1,260)
la=np.array([[hoehe(*ll((x,y))) for x in gx] for y in gy])
fig=plt.figure(figsize=(14,15.2),dpi=105); ax=fig.add_axes([0,.2,1,.8]); ax.set_facecolor('#eef0dc')
def ringe(f):
    for e in E:
        if f(e['t']):
            if e['y']=='w' and len(e['g'])>3 and e['g'][0]==e['g'][-1]: yield e['g']
            for r,g in e.get('m',[]):
                if r!='inner' and len(g)>3 and g[0]==g[-1]: yield g
ax.add_collection(PolyCollection(list(ringe(lambda t:t.get('landuse')=='forest' or t.get('natural')=='wood')),facecolors='#bcd3a0',lw=0))
ax.add_collection(PolyCollection(list(ringe(lambda t:t.get('landuse') in('residential','commercial','industrial','retail'))),facecolors='#e3d8c6',lw=0))
sh=LightSource(315,40).hillshade(la,vert_exag=2.2,dx=gx[1]-gx[0],dy=gy[1]-gy[0])
im=np.zeros(sh.shape+(4,)); im[...,3]=np.clip(.62-sh,0,1)*.55; ax.imshow(im,extent=(X0,X1,Y0,Y1),origin='lower',interpolation='bilinear',zorder=2)
W=lambda f:[e['g'] for e in E if e['y']=='w' and f(e['t'])]
ax.add_collection(LineCollection(W(lambda t:t.get('waterway') in('river','stream')),colors='#7fb3d5',lw=1.2,zorder=3))
ax.add_collection(LineCollection(W(lambda t:t.get('highway') in('primary','secondary','tertiary','residential','unclassified')),colors='white',lw=2.4,zorder=3))
ax.add_collection(LineCollection(W(lambda t:t.get('highway')=='motorway'),colors='#7d8fb8',lw=4,zorder=3))
ax.add_collection(LineCollection(W(lambda t:t.get('railway')=='rail'),colors='#555',lw=1.5,zorder=3))
ax.add_collection(PolyCollection([g for g in W(lambda t:'building' in t) if len(g)>3],facecolors='#a8937a',lw=0,zorder=3))
xs=[q[1] for q in Q]+[Q[0][1]]; ys=[q[2] for q in Q]+[Q[0][2]]
ax.plot(xs,ys,color='white',lw=9,zorder=5,solid_joinstyle='round'); ax.plot(xs,ys,color='#d63d2a',lw=5.5,zorder=6,solid_joinstyle='round')
for i in range(30,len(Q)-3,75):
    ax.annotate('',(xs[i+3],ys[i+3]),(xs[i],ys[i]),arrowprops=dict(arrowstyle='-|>',lw=0,fc='#7a160b',mutation_scale=26),zorder=7)
fx=[withStroke(linewidth=4,foreground='white')]
for x,y,t in [(2560,1180,'Holzhausen'),(2220,-420,'Niederdresselndorf'),(-560,-560,'Lützeln'),(-2600,3150,'Burbach'),(1000,4330,'Würgendorf')]: ax.text(x,y,t,fontsize=21,weight='bold',ha='center',path_effects=fx,zorder=9)
for x,y,t,r in [(1420,1330,'Hickengrundstraße',0),(150,150,'hoch nach Lützeln',0),(-1900,-1010,'Oranienstraße',0),(-3420,-800,'B 54',0),(-2330,900,'Gambach',0),(-900,3400,'Richtung Würgendorf',0),(2620,2900,'runter in den\nHickengrund',0)]: ax.text(x,y,t,fontsize=14,ha='center',color='#8c1f12',weight='bold',path_effects=fx,zorder=9)
ax.plot(xs[0],ys[0],'o',ms=15,color='#1d5fa8',mec='white',mew=3,zorder=8); ax.text(xs[0]+130,ys[0]+60,'Start',fontsize=15,weight='bold',color='#1d5fa8',path_effects=fx,zorder=9)
ax.text(X0+60,Y0+50,'Karte: © OpenStreetMap-Mitwirkende (ODbL) · Höhen: Terrain Tiles (AWS Open Data)',fontsize=10,path_effects=fx,zorder=9)
ax.set_xlim(X0,X1); ax.set_ylim(Y0,Y1); ax.set_aspect('equal'); ax.axis('off')
a2=fig.add_axes([.06,.045,.91,.13]); s=[q[0]/1000 for q in Q]; z=[q[3] for q in Q]
a2.fill_between(s,z,300,color='#e9a79c'); a2.plot(s,z,color='#d63d2a',lw=2.5); a2.set_ylim(300,680); a2.set_xlim(0,s[-1])
for k,t in ((.05,'Holzhausen'),(1.75,'Niederdresselndorf'),(4.2,'Lützeln'),(7.1,'B 54'),(9.3,'Gambach'),(11.2,'Burbach'),(15.2,'Würgendorf'),(18.6,'Holzhausen')):
    a2.text(k,z[int(k*1000/s[-1]/1000*len(z))]+(48 if t[:3]=='Nie' else 16),t,fontsize=11.5,ha='left' if k<.5 else 'center')
a2.set_xlabel('Kilometer'); a2.set_ylabel('Höhe in m'); [a2.spines[k].set_visible(False) for k in('top','right')]
fig.savefig('hickengrund-runde.png')
