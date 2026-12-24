import json,gzip,math,numpy as np
from utm import utm
from PIL import Image
OX,OY=437500,5619500
E=json.load(gzip.open('hick.json.gz','rt',encoding='utf8'))
def P(a,o):
    x,y=utm(a,o); return (round(x-OX,2),round(y-OY,2))
for e in E:
    if 'p' in e: e['p']=P(*e['p'])
    if 'g' in e: e['g']=[P(*q) for q in e['g']]
    if 'm' in e: e['m']=[(r,[P(*q) for q in g]) for r,g in e['m']]
H=np.zeros((512,512))
for i in(0,1):
    for j in(0,1):
        a=np.asarray(Image.open(f'h{1069+i}_{687+j}.png').convert('RGB')).astype(float); H[j*256:j*256+256,i*256:i*256+256]=a[...,0]*256+a[...,1]+a[...,2]/256-32768
def hoehe(lat,lon):
    z=2**11; u=((lon+180)/360*z-1069)*256-.5; v=((1-math.asinh(math.tan(math.radians(lat)))/math.pi)/2*z-687)*256-.5
    i,j=int(u),int(v); f,g=u-i,v-j
    return (H[j,i]*(1-f)+H[j,i+1]*f)*(1-g)+(H[j+1,i]*(1-f)+H[j+1,i+1]*f)*g
