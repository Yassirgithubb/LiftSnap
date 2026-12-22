import numpy as np
def load(path='/tmp/mh/base.obj'):
    V=[];F=[];grp=None;G=[]
    for line in open(path):
        if line.startswith('v '):
            V.append([float(x) for x in line.split()[1:4]])
        elif line.startswith('g '):
            grp=line.split()[1]
        elif line.startswith('f '):
            idx=[int(t.split('/')[0])-1 for t in line.split()[1:]]
            F.append(idx);G.append(grp)
    return np.array(V),F,G
def target(path):
    D={}
    for line in open(path):
        if line.startswith('#') or not line.strip(): continue
        p=line.split(); D[int(p[0])]=np.array([float(x) for x in p[1:4]])
    return D
def apply(V,path,w=1.0):
    V=V.copy()
    for i,d in target(path).items(): V[i]+=w*d
    return V
