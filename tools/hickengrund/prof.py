from geo import *
import math
def ll(p): # Umkehrung per Newton
    a,o=50.72,8.12
    for _ in range(4):
        x,y=utm(a,o); a+=(p[1]+OY-y)/111230; o+=(p[0]+OX-x)/(111320*math.cos(math.radians(a)))
    return a,o
R=json.load(open('runde.json')); X=R+R[:1]; S=[];s=0
for a,b in zip(X,X[1:]):
    d=math.dist(a,b); n=max(1,round(d/20))
    for i in range(n): S.append((s+d*i/n,a[0]+(b[0]-a[0])*i/n,a[1]+(b[1]-a[1])*i/n))
    s+=d
Z=[hoehe(*ll(q[1:])) for q in S]
def gl(Z,k): n=len(Z); return [sum(Z[(i+j)%n] for j in range(-k,k+1))/(2*k+1) for i in range(n)]
Z2=gl(gl(Z,5),5)
json.dump([(round(a,1),round(x,1),round(y,1),round(z,1)) for (a,x,y),z in zip(S,Z2)],open('profil.json','w'))
print(round(s),round(min(Z2)),round(max(Z2)))
g=[(Z2[(i+8)%len(S)]-Z2[i])/max(1,(S[(i+8)%len(S)][0]-S[i][0])%s)*100 for i in range(len(S))]
print('Steigung',round(min(g),1),round(max(g),1))
print([(round(S[i][0]),round(Z2[i])) for i in range(0,len(S),50)])
