# Eckhaus Fichtenstraße 43/43a, Benno-Mayer-Straße 6/8 (Neubau von 2010): Maße der Fassaden aus Gunnars Fürth-Demo, in m.
# Teile je Front: [Art, x0, x1, y0, y1, Merkmal]; W Fenster, L Loggia, O Öffnung, V Lüftung, P fliederfarbene Fläche, T Treppenhaus, D Tür, C Vordach, R Fallrohr
# Merkmal: 1 Geländer, 2 Trennwand, 4 rechts offen, 8 Boden 0,9 m unter der Brüstung
import numpy as np
IDS=['DEBY_LOD2_8481746','DEBY_LOD2_8481747','DEBY_LOD2_8481748','DEBY_LOD2_8481749']
SILL=(2.4,6.15,9.5,12.85); SLAB=(1.35,4.4,7.8,11.15); TOP=14.75; ROOF=15.45
def win(x0,x1,fl=range(4)): return [['W',x0,x1,SILL[i],SILL[i]+1.75,1] for i in fl]
def feld(x0,x1,fl=range(4)): return [['P',x0,x1,SILL[i],SILL[i]+1.75,0] for i in fl]
def log(x0,x1,first=0,m=0,art='L',kante=True):
    o=[]
    for i in range(first,4):
        lo=SLAB[i]+.95 if i else SILL[0]; o.append([art,x0,x1,lo,SLAB[i+1] if i<3 else TOP,m|(1 if i else 8)])
        if i and (kante or i>first): o.append(['P',x0-.05,x1+.05,SLAB[i],lo,0])
    return o
def treppe(a,b): return [['P',a-.95,a,0,ROOF,0],['T',a,b,2.6,15.1,0],['D',a,b,0,2.6,0],['C',a-.05,b+.45,2.6,3.15,0]]
def rohr(*X): return [['R',x-.05,x+.05,0,15.3,0] for x in X]
def luft(*X): return [['V',a,b,.14,.98,0] for a,b in X]
def keller(*X): return [['W',x,x+.92,.5,1.03,0] for x in X]
def dach(a,b): return [['W',round(x,2),round(x+1.9,2),ROOF+.55+.75,ROOF+2.4+.75,0] for x in np.arange(a,b,3.3)] # +0,75: Oberkante Brüstung im Hausmodell
S=[['P',-9,99,-9,1.3,0]]
benno=S+log(.45,2.35,art='O')+win(4.5,5.9)+win(8.65,10.7)+feld(10.7,11.8)+win(11.8,12.6)+luft((.6,2.4),(4.4,6),(8.6,10.9),(11.8,12.6),(13.7,19.2))+rohr(.14,13.2)+log(13.65,19.2,m=2)
benno+=log(19.95,22.6)+rohr(22.95,32.75,38.27)+keller(21.2,24.2,33.6,38.5,41.8,45.4)+win(23.35,25)+feld(25,26.75)+[['W',26.2,26.75,s+.62,s+1.75,0] for s in SILL]
benno+=win(33.1,34.7)+win(36.9,37.95)+feld(37.95,38.6)+win(38.6,39.65)+win(41.6,43.2)+win(44.65,46.25)+treppe(28.15,31.5)
benno+=rohr(47.85,53.85)+[['D',48.2,49.35,0,2.55,0],['C',47.95,49.6,2.55,3.05,0],['L',49.75,50.55,2.4,4.4,8],['L',51.1,53.45,2.4,4.4,8]]+log(48.2,50.55,1)+log(51.1,53.45,1)+[['P',48.1,53.55,SLAB[i],SLAB[i]+.95,0] for i in(1,2,3)]+keller(51.6)+log(54.75,57.75)+luft((54.7,57.6))
benno+=log(58.75,60.85)+luft((58.8,61.6),(79.2,82.3))+win(62.6,63.65)+feld(63.65,64.4)+win(64.4,64.95)+win(71.5,72.1,(1,2,3))+feld(72.1,72.75,(1,2,3))+win(72.75,74.2,(1,2,3))+win(75.75,77.35,(1,2,3))
benno+=[['P',71.6,74.3,2.45,4.2,0],['P',75.9,77.45,2.45,4.2,0]]+[['W',a,b,3.65,4.2,0] for a,b in((71.6,72.1),(72.75,74.2),(75.9,77.45))]+keller(64,72.8,76.7)+rohr(65.8,70.8,83.2)+treppe(66.9,70.3)+log(79.2,82.3,m=2)+dach(5.5,82)
ficht=S+sum([[['P',-3.45,-.9,y,y+.5,0],['W',-3.45,-1.45,y,y+.5,0],['P',.3,6.95,y,y+.5,0]]+[['W',a,b,y,y+.5,0] for a,b in((.35,1.15),(2.65,3.45),(6,6.95))] for y in(1.6,4.75)],[])
ficht+=win(-3.35,-1.4,(1,2,3))+log(.7,1.85,1,kante=False)+log(2.3,7.05,1,2,kante=False)+rohr(7.4,-4)+[['L',7.75,9.45,2.4,4.85,8]]+win(7.8,9.3,(1,2,3))+win(10.85,12.45)+win(14.05,15.65)+log(16.5,19.6,m=4)+luft((7.8,9.5),(10.8,12.6),(14,15.8),(17,19.2))+dach(-1.6,16)
# Wandstücke: x0, x1, Versatz nach vorn, von, bis (Höhe über Gehweg)
FRONT=[dict(o=(-351.23,-780.06),a=(.2870,.9579),teile=benno,wand=[[0,19.57,0,-5,16.2],[19.57,32.53,.03,-5,16.2],[32.53,54.26,-.49,-5,16.2],[54.26,83.38,.26,-5,16.2],[3.69,40.36,-2.2,16.1,19],[43.42,83.37,-2.2,16.1,19]]),
 dict(o=(-370.40,-774.25),a=(.9579,-.2870),teile=ficht,wand=[[-4.11,0,.94,-5,16.2],[0,20.03,.03,-5,16.2],[-4.29,18.05,-3.58,16.1,19]])]
def fronten(karte,verschiebung,hoehe): # -> Spielkoordinaten
    out=[]
    for f in FRONT:
        o=np.array(karte(f['o'][0]+200-0,f['o'][1]+300-0))+verschiebung; a=np.array([f['a'][0],-f['a'][1]]); n=np.array([f['a'][1],f['a'][0]])
        out.append(dict(o=[round(float(v),2) for v in o],a=[round(float(v),4) for v in a],n=[round(float(v),4) for v in n],y=round(hoehe,2),wand=f['wand'],teile=[[t[0]]+[round(float(v),2) for v in t[1:5]]+[t[5]] for t in f['teile']]))
    return out
def ersetzt(p,q,karte,verschiebung,S): # Gehört die Wandkante p–q (Spiel) zu einer dieser Fronten?
    for f,tief in zip(FRONT,(-2.7,-4)):
        o=np.array(karte(f['o'][0]+200,f['o'][1]+300))+verschiebung; a=np.array([f['a'][0],-f['a'][1]]); n=np.array([f['a'][1],f['a'][0]]); d=(q-p); d=d/max(1e-6,np.hypot(*d))
        if abs(d@a)>.98 and tief<((p-o)@n)/S<1.4 and -5<((p+q)/2-o)@a/S<84: return True
    return False
