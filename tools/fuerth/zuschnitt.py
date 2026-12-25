# Schneidet Luftbild, Oberflächen- und Geländemodell auf Fürth zu und verkleinert sie: luft/dop.jpg (0,8 m), luft/ndom.png (1 m, Höhe über Boden x 5), luft/dgm.png (2 m, (Höhe-250) x 100)
# Aufruf: python3 zuschnitt.py <Ordner mit dgm1/, dom20/, dop40/>
import os,sys; os.environ['OPENCV_IO_MAX_IMAGE_PIXELS']='2000000000'
import cv2,numpy as np
D=sys.argv[1]; X0,X1,Y0,Y1=643000,645900,5480500,5483000; os.makedirs('luft',exist_ok=True)
def mosaik(name,px,ch=()): # px = Bildpunkte je km
    f=px/1000; W=np.zeros((int((Y1-Y0)*f),int((X1-X0)*f),*ch),'u1' if ch else 'f4')
    for e in(643,644,645):
        for n in(5480,5481,5482):
            a=cv2.imread(os.path.join(D,name.format(e=e,n=n)),cv2.IMREAD_UNCHANGED); assert a is not None,(name,e,n)
            a=cv2.resize(a[...,:3] if ch else a.astype('f4'),(px,px),interpolation=cv2.INTER_AREA); x=int((e*1000-X0)*f); y=int((Y1-(n+1)*1000)*f)
            xa,xb,ya,yb=max(0,x),min(W.shape[1],x+px),max(0,y),min(W.shape[0],y+px); W[ya:yb,xa:xb]=a[ya-y:yb-y,xa-x:xb-x]
    return W
G=mosaik('dgm1/{e}_{n}.tif',500); H=mosaik('dom20/32{e}_{n}_20_DOM.tif',1000); A=mosaik('dop40/32{e}_{n}.tif',1250,(3,))
cv2.imwrite('luft/dgm.png',np.round((G-250)*100).astype('u2')); cv2.imwrite('luft/ndom.png',np.clip((H-cv2.resize(G,(H.shape[1],H.shape[0])))*5,0,255).astype('u1')); cv2.imwrite('luft/dop.jpg',A,[cv2.IMWRITE_JPEG_QUALITY,93])
