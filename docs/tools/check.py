from math import exp,log
samples=[[3,4,5],[1,4,7],[0,4,8],[3,5],[1,7],[0,8],[0,3,4,8]]
Y=[0,0,1,0,0,1,1]
for m in (0,.9):
 w=[0,0,-.25,.5,.5,.25,0,-.25,-.25,0];v=[0]*10
 for n in range(100):
  z=[sum(w[i] for i in x)+w[9] for x in samples]
  p=[1/(1+exp(-a)) for a in z]
  if all((a>0)==b for a,b in zip(z,Y)):
   print(n,[round(a,3) for a in z],-sum(log(a if b else 1-a) for a,b in zip(p,Y))/7);break
  for i in range(10):
   v[i]=m*v[i]+sum(a-b for a,b,x in zip(p,Y,samples) if i==9 or i in x)/7
   w[i]-=.05*v[i]
