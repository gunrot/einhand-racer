import math,json,glob
def utm(lat,lon,z0=9):
    a=6378137;f=1/298.257222101;k=.9996;e2=f*(2-f);ep=e2/(1-e2);p=math.radians(lat);l=math.radians(lon-z0)
    N=a/math.sqrt(1-e2*math.sin(p)**2);T=math.tan(p)**2;C=ep*math.cos(p)**2;A=l*math.cos(p)
    M=a*((1-e2/4-3*e2**2/64-5*e2**3/256)*p-(3*e2/8+3*e2**2/32+45*e2**3/1024)*math.sin(2*p)+(15*e2**2/256+45*e2**3/1024)*math.sin(4*p)-35*e2**3/3072*math.sin(6*p))
    return 500000+k*N*(A+(1-T+C)*A**3/6+(5-18*T+T*T+72*C-58*ep)*A**5/120), k*(M+N*math.tan(p)*(A*A/2+(5-T+9*C+4*C*C)*A**4/24+(61-58*T+T*T+600*C-330*ep)*A**6/720))
OX,OY=644300,5481700
osm=json.load(open('osm.json'))['elements']
for e in osm:
    if 'geometry' in e: e['p']=[tuple(round(v-o,2) for v,o in zip(utm(g['lat'],g['lon']),(OX,OY))) for g in e['geometry'] if g]
    elif 'lat' in e: e['p']=[tuple(round(v-o,2) for v,o in zip(utm(e['lat'],e['lon']),(OX,OY)))]
houses=[]
for f in glob.glob('64*.json'): houses+=json.load(open(f))
