# Genau vermessene Fronten aus Gunnars Fürth-Demo, in m: Eckhaus Fichtenstraße 43/43a mit Benno-Mayer-Straße 6/8 und das lange Haus daneben,
# die Comödie (1906), das Sudhaus und die Malzböden der Brauerei Humbser an der Schwabacher Straße.
# Teile je Front: [Art, x0, x1, y0, y1, Merkmal]; W Fenster, L Loggia, O Öffnung, V Lüftung, P fliederfarbene Fläche, T Treppenhaus, D Tür, C Vordach, R Fallrohr
# X Durchfahrt (Merkmal: Tiefe in cm); G Steinband, H Band in Wandfarbe (Merkmal: cm nach vorn); A Bogenleiste (Merkmal: Breite in cm); E Eckerker auf der Traufe; bei P ist das Merkmal die Farbe: 0 flieder, 1 dunkel, 2 hell, 3 grau
# Merkmal sonst: 16 Rundbogen, 32 alte Sprossenfenster mit Steinrahmen, 64 Tür; 1 Geländer, 2 Trennwand, 4 rechts offen, 8 Boden 0,9 m unter der Brüstung
import numpy as np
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
# Das lange Haus daneben: Balkone von Ende zu Ende, rechts die Durchfahrt in den Hof
lang=[]; PF=[.55,7.2,14.5,21.8,29.1,37.35,42.6,44.95]
for e in range(5):
    lo=4.65+2.66*(e-1) if e else 1.75; hi=lo+1.48 if e else 3.4
    for i in range(7):
        if e==0 and i>1 or e==1 and i==5: continue
        a,b=PF[i]+.17,10.75 if e==0 and i==1 else PF[i+1]-.17; lang.append(['L',a,b,lo,hi,8|(2 if b-a>4 else 0)])
    if e: lang+=[['P',x-.03,x+.03,lo-1.17,lo,1] for x in PF[1:6] if e>1 or x<37]
lang+=[['X',37.69,42.4,-5,6.1,1385],['P',0,11,-9,.42,1],['P',11,37,-9,3.12,2],['P',11.4,37,2.68,3.12,0],['P',43.1,44.9,2.68,3.12,0],['P',42.4,45.1,.95,1.3,3],['P',42.4,45.1,-9,.95,0]]
lang+=[['W',x,x+.95,2.68,3.12,0] for x in [11.45,36,43.2]+[13.55+3.72*i for i in range(6)]+[15.05+3.72*i for i in range(6)]]+[['V',11.1+3.75*i,14.6+3.75*i,.08,.34,0] for i in range(6)]
lang+=[['W',x,x+2.3,ROOF+1.3,ROOF+3.15,0] for x in np.arange(1.2,38.5,3.4)]
bogen=lambda x,b,y0,y1,m=48:['W',x-b/2,x+b/2,y0,y1,m]
hof=[['X',2.5,7.21,-5,6.1,0]]+[['W',x,x+1.5,y,y+1.5,0] for x in(1.1,4.6) for y in(7.4,10.4,13.4,16.6)] # Hofseite der Durchfahrt
com=[['G',0,26.17,7.45,7.7,32],['G',0,26.17,16.2,16.4,20],['E',3.85,7.75,16.1,16.4,0],['E',22.15,26.05,16.1,16.4,0]]
for x in(10.1,13.3,16.5,19.6): com+=[['G',x-.55,x+.55,11,12.05,9],['A',x-1.32,x+1.32,14.9,16.2,17],['A',x-1.02,x+1.02,14.6,15.62,16]]
com+=[['G',x-.09,x+.09,7.7,15.7,14] for x in(8.4,11.7,14.9,18.05,21.4)]
for x in(10.1,13.3,16.5,19.6,24.3): e=x>20; com+=[bogen(x,1.5,1.7,4.7,32),bogen(x,1.5,5.3,6.7),bogen(x,1.4,9,10.7,32),bogen(x,1.4,12.4,14.6 if e else 15.3,32 if e else 48)]
com+=[['W',4.9,6.7,.3,3.6,112],['W',5.05,6.55,5.3,6.7,48],['W',5.1,6.5,9,10.7,32],['W',5.1,6.5,12.4,14.6,32],['W',1,1.9,6.6,8,48]]
malz=[['G',0,78.3,-1,.95,16],['G',0,78.3,5.35,5.6,12],['G',0,78.3,10.2,10.45,12],['H',0,78.3,14.55,15.2,34],['G',0,78.3,15.2,15.5,52]]
for i in range(16): x=min(max(5.22*i,.45),77.85); malz+=[['G',x-.42,x+.42,.95,14.5,20],['G',x-.52,x+.52,14.25,14.55,30]]
malz+=[['H',x-.13,x+.13,14.1,14.55,26] for x in np.arange(.3,78,.6)] # Konsolen
for i in range(15):
    for d in(-1.15,1.15): x=78.3/15*(i+.5)+d; malz+=[bogen(x,1.45,1.5,4.7),bogen(x,1.45,6.4,9.5),bogen(x,1.15,11.1,13.2)]
# Sudhaus (1911): graue Pfeiler, hohe Stahlfenster in Gruppen, ringsum gleich
def sud(L):
    h=L/2; o=[['G',-.28,L+.28,-1,2,28],['G',-.32,L+.32,2,2.16,34],['G',-.4,L+.4,12.7,13.1,50],['G',-.35,L+.35,16.45,16.75,40],['G',-.8,L+.8,16.75,17.02,85]]
    for x,b in((.62,1.25),(h,1.35),(L-.62,1.25)): o+=[['G',x-b/2,x+b/2,2.16,12.7,26],['G',x-b/2-.08,x+b/2+.08,12.25,12.7,42],['G',x-b*.3,x+b*.3,13.75,16.4,14]]
    n=4 if L>16 else 3
    for m in(h-L/4,h+L/4):
        for i in range(n): x=m+(i-(n-1)/2)*1.42; o+=[['W',x-.52,x+.52,4.35,11.2,96],['W',x-.4,x+.4,2.55,3.45,96],['W',x-.42,x+.42,14.35,15.55,96]]
    return o
def sudseiten():
    o=np.array((-620.95,-730.2)); a=np.array((-.9978,.0657)); out=[]
    for k,L in enumerate((17.4,14.2,17.4,14.2)):
        out.append(dict(farbe=[.56,.49,.33],alt=1,stein=[.34,.32,.275],o=tuple(o),a=tuple(a),tief=-.8,von=-.4,bis=L+.4,teile=sud(L),wand=[[0,L,0,-5,17]],**(dict(laterne=[8.7,-7.1,27.5]) if k==0 else {}))); n=np.array([a[1],-a[0]]); o=o+a*L; a=-n
    return out
# Farben linear. wand: x0, x1, Versatz nach vorn, von, bis (Höhe über Gehweg); tief: wie weit zurück Wandkanten des Hausmodells ersetzt werden
NEU=dict(farbe=[.70,.685,.62])
GRUPPEN=[
 dict(name='Fichtenstraße',ids=['8481746','8481747','8481748','8481749','107626359'],fronten=[
  dict(NEU,o=(-351.23,-780.06),a=(.2870,.9579),tief=-2.7,von=-1,bis=84,teile=benno,wand=[[0,19.57,0,-5,16.2],[19.57,32.53,.03,-5,16.2],[32.53,54.26,-.49,-5,16.2],[54.26,83.38,.26,-5,16.2],[3.69,40.36,-2.2,16.1,19],[43.42,83.37,-2.2,16.1,19]]),
  dict(NEU,o=(-370.40,-774.25),a=(.9579,-.2870),tief=-4,von=-4.6,bis=21,teile=ficht,wand=[[-4.11,0,.94,-5,16.2],[0,20.03,.03,-5,16.2],[-4.29,18.05,-3.58,16.1,19]]),
  dict(farbe=[.68,.67,.64],o=(-418.25,-762.59),a=(.9696,-.2448),tief=-5,von=-.5,bis=45.4,teile=lang,wand=[[0,45.05,.3,-5,16.2],[.6,41,-2.4,16.1,19.2],[41,45.1,-4.7,16.1,19.2]]),
  dict(farbe=[.68,.67,.64],hof=1,o=(-418.25+.9696*44.9+.2448*13.55,-762.59-.2448*44.9+.9696*13.55),a=(-.9696,.2448),tief=-.6,von=-.2,bis=7.6,teile=hof,wand=[[0,7.4,0,-5,19.2]])]),
 dict(name='Comödie',ids=['2973409'],fronten=[dict(farbe=[.52,.33,.095],alt=1,stein=[.40,.40,.385],o=(-528.22,-315.47),a=(.23,.9732),tief=-.6,von=-.5,bis=26.6,teile=com,wand=[[0,26.17,0,-5,16.4]]),
  dict(farbe=[.52,.33,.095],alt=1,o=(-547.64+.971*3.4,-310.72-.238*3.4),a=(.971,-.238),tief=9,von=0,bis=0,teile=[],wand=[],giebel=[16.6,16.4,25.8]),
  dict(farbe=[.52,.33,.095],alt=1,o=(-522.08,-289.91),a=(-.977,.213),tief=9,von=0,bis=0,teile=[],wand=[],giebel=[16.5,16.4,25.8])]),
 dict(name='Malzböden',ids=['2972403'],fronten=[dict(farbe=[.235,.092,.062],alt=1,ziegel=1,stein=[.42,.335,.225],o=(-629.2,-822.5),a=(.0690,.9976),tief=-.6,von=-.5,bis=78.8,teile=malz,wand=[[0,78.3,0,-5,15.5]])]),
 dict(name='Sudhaus',ids=['2972404'],fronten=sudseiten())]
VON={'DEBY_LOD2_'+i:k for k,g_ in enumerate(GRUPPEN) for i in g_['ids']}
def lage(f,karte,v): return np.array(karte(f['o'][0]+200,f['o'][1]+300))+v,np.array([f['a'][0],-f['a'][1]]),np.array([f['a'][1],f['a'][0]])
def gehweg(k,karte,v,S): # Punkte 4 m vor den Fronten
    P=[]
    for f in GRUPPEN[k]['fronten']:
        o,a,n=lage(f,karte,v); P+=[o+(a*x+n*4)*S for x in np.linspace(0,f['bis'],6)] if f['bis'] and 'hof' not in f else []
    return np.array(P)
def fronten(k,karte,v,hoehe): # -> Spielkoordinaten
    r=lambda q,n=2:[round(float(x),n) for x in q]; out=[]
    for f in GRUPPEN[k]['fronten']:
        o,a,n=lage(f,karte,v); out.append(dict(o=r(o),a=r(a,4),n=r(n,4),y=round(hoehe,2),w=f['farbe'],wand=f['wand'],teile=[[t[0]]+r(t[1:5])+[t[5]] for t in f['teile']],**{q:f[q] for q in('alt','ziegel','giebel','stein','laterne') if q in f}))
    return out
def ersetzt(k,p,q,karte,v,S): # Gehört die Wandkante p-q (Spiel) zu einer dieser Fronten?
    for f in GRUPPEN[k]['fronten']:
        o,a,n=lage(f,karte,v); d=q-p; d=d/max(1e-6,np.hypot(*d))
        if abs(d@a)>.98 and f['tief']<((p-o)@n)/S<1.4 and f['von']<((p+q)/2-o)@a/S<f['bis']: return True
    return False
