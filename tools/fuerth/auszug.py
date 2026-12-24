# Schneidet aus den großen LoD2-Kacheln (CityGML) die Innenstadt aus und schreibt je Kachel eine kleine JSON-Datei.
# Aufruf: python3 auszug.py <Ordner mit .gml> 642_5480 642_5482 644_5480 644_5482
import re,json,sys
X0,X1,Y0,Y1=642800,646000,5480300,5483200
for t in sys.argv[2:]:
    out=[]; s=open(f'{sys.argv[1]}/{t}.gml',encoding='utf8',errors='replace').read()
    for m in re.finditer(r'<(?:\w+:)?cityObjectMember>(.*?)</(?:\w+:)?cityObjectMember>',s,re.S):
        b=m.group(1); fs=[]
        for k in ('RoofSurface','WallSurface','GroundSurface'):
            for q in re.finditer(r'<bldg:'+k+r'\b.*?</bldg:'+k+'>',b,re.S):
                for p in re.findall(r'<gml:posList[^>]*>([^<]*)<',q.group(0)):
                    v=[float(x) for x in p.split()]; fs.append([k[0],[round(x,2) for x in v[:-3]]])
        if not fs or not (X0<fs[0][1][0]<X1 and Y0<fs[0][1][1]<Y1): continue
        g=lambda r:(re.search(r,b) or [0,''])[1]
        out.append({'id':g(r'gml:id="([^"]*)"'),'f':g(r'<bldg:function>([^<]*)'),'r':g(r'<bldg:roofType>([^<]*)'),'n':g(r'<gen:stringAttribute name="Name[^>]*>\s*<gen:value>([^<]*)') or g(r'<gml:name>([^<]*)'),'fs':fs})
    json.dump(out,open(t+'.json','w'),separators=(',',':')); print(t,len(out))
