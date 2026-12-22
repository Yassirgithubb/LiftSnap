import numpy as np
REGIONS = ['upperChest','midChest','lowerChest','frontDelts','sideDelts','rearDelts',
           'biceps','forearms','tricepsLong','tricepsOuter',
           'upperTraps','lats','midBack','lowerBack','abs','obliques',
           'glutes','hipAbductors','quads','rectusFemoris','adductors','hamstrings','calves']
NONE='none'
def seg(P,a,b):
    a=np.array(a);b=np.array(b);d=b-a;L=np.dot(d,d)
    t=np.clip(((P-a)@d)/L,0,1)
    Q=a+t[:,None]*d
    return np.linalg.norm(P-Q,axis=1),t
def classify(C,N,J):
    """C: face centroids (n,3); N: face normals. returns list of region names"""
    x=np.abs(C[:,0]); y=C[:,1]; z=C[:,2]
    P=np.stack([x,y,z],1)
    nx=N[:,0]*np.sign(C[:,0]+1e-9); ny=N[:,1]; nz=N[:,2]
    sh=J['shoulder']; el=J['elbow']; wr=J['hand']; hip=J['upper-leg']; kn=J['knee']; an=J['ankle']
    d_ua,t_ua=seg(P,sh,el); d_fa,t_fa=seg(P,el,wr)
    d_th,t_th=seg(P,hip,kn); d_sh,t_sh=seg(P,kn,an)
    out=np.array([NONE]*len(C),dtype=object)
    # --- arms (beyond the armpit)
    arm = (x > sh[0]-0.15) & (y > 2.0) & (np.minimum(d_ua,d_fa) < 0.9) & ~((x<2.0)&(y<4.9)&(d_ua>0.55))
    fore = arm & (d_fa < d_ua) & (t_fa < 0.97)
    arm = arm & ~((d_fa < d_ua) & (t_fa >= 0.97))
    out[fore]='forearms'
    upper = arm & ~fore
    # frame around the upper arm axis
    ax=(np.array(el)-np.array(sh)); ax/=np.linalg.norm(ax)
    front=np.array([0,0,1.0]); front-=ax*front.dot(ax); front/=np.linalg.norm(front)
    side=np.cross(ax,front)   # points away from body? check sign below
    if side[1] < 0: side=-side   # make 'side' point up/out (lateral-superior)
    rel=P-np.array(sh); rel-= (rel@ax)[:,None]*ax
    ang=np.degrees(np.arctan2(rel@side, rel@front))  # 0 = front, +90 = lateral/up, -90 = medial/down, 180 = back
    delt = upper & (t_ua < 0.38)
    out[delt & (np.abs(ang) <= 60)]='frontDelts'
    out[delt & (ang > 60) & (ang <= 120)]='sideDelts'
    out[delt & ((ang > 120) | (ang < -120))]='rearDelts'
    out[delt & (ang < -60) & (ang >= -120)]='frontDelts'
    ua = upper & (t_ua >= 0.38)
    out[ua & (np.abs(ang) <= 90)]='biceps'
    out[ua & (ang > 90)]='tricepsLong'
    out[ua & (ang < -90)]='tricepsOuter'
    # --- legs
    leg = (y < hip[1]-0.1) & ~arm & ~((x < 0.45) & (y > hip[1]-1.3))
    thigh = leg & (y > kn[1]+0.2)
    shin = leg & (y <= kn[1]+0.35) & (y > an[1]+0.4)
    medial = nx < -0.5
    out[thigh & (nz > 0.15) & ~medial]='quads'
    out[thigh & (nz > 0.45) & (np.abs(x + 0.3*(1-np.clip((hip[1]-y)/(hip[1]-kn[1]),0,1)) - (hip[0]+ (kn[0]-hip[0])*np.clip((hip[1]-y)/(hip[1]-kn[1]),0,1))) < 0.3) & (y > kn[1]+0.8)]='rectusFemoris'
    out[thigh & (nz <= 0.15) & ~medial & (nx > 0.6)]='quads'
    out[thigh & medial & (nz > -0.6) & (y > kn[1]+1.7)]='adductors'
    out[thigh & medial & (nz > -0.6) & (y <= kn[1]+1.7)]='quads'
    out[thigh & (nz < -0.35) & ~(medial & (nz > -0.6))]='hamstrings'
    out[thigh & (nz <= 0.15) & (nz >= -0.35) & ~medial & (nx <= 0.6)]='hamstrings'
    out[shin & (nz < 0.1) & (y < kn[1]-0.3)]='calves'
    # glutes: back of hips, from below the waist to the gluteal fold
    gl = (~arm) & (y < 2.0) & (y > -0.55) & (nz < -0.25) & (x < 1.9)
    out[gl]='glutes'
    out[(~arm) & (y < 2.1) & (y > 0.6) & (nx > 0.55) & (nz > -0.6) & (nz < 0.35) & (x > 1.0)]='hipAbductors'
    # --- torso
    tor = (~arm) & (y >= 1.6) & (y < 6.6) & (np.isin(out, [NONE]))
    fr = nz > 0.2; bk = nz < -0.2
    chest = tor & fr & (y > 4.3) & (y < 6.0) & (x < 1.75 - np.clip(4.9-y,0,1)*0.6) & (x > 0.06)
    out[chest & (y >= 5.4)]='upperChest'
    out[chest & (y < 5.4) & (y >= 4.85)]='midChest'
    out[chest & (y < 4.85)]='lowerChest'
    out[(~arm) & (y>=1.0) & (y<6.6) & fr & (y <= 4.3) & (y > 1.25) & (x < 0.72)]='abs'
    out[tor & (y <= 4.3) & (y > 1.8) & (x >= 0.75) & (nz > -0.35)]='obliques'
    out[tor & bk & (y > 5.35)]='upperTraps'
    out[(~arm) & (y >= 6.0) & (y < 6.9) & (nz < 0.3) & (x > 0.35) & (x < 1.7) & (ny > 0.1)]='upperTraps'
    out[tor & bk & (y <= 5.35) & (y > 3.9) & (x < 0.95)]='midBack'
    out[tor & (y <= 5.35) & (y > 2.7) & (x >= 0.95) & (nz < 0.2)]='lats'
    out[tor & bk & (y <= 3.9) & (y > 1.9) & (x < 0.8)]='lowerBack'
    hand = (np.linalg.norm(P - np.array(wr), axis=1) < 0.55) | (x > wr[0] - 0.05) | ((x > 2.6) & (y < 2.9))
    out[hand] = NONE
    return out

def smooth(R, faces, iters=2):
    import collections
    edge=collections.defaultdict(list)
    for i,f in enumerate(faces):
        for k in range(len(f)):
            e=tuple(sorted((f[k],f[(k+1)%len(f)]))); edge[e].append(i)
    nb=[[] for _ in faces]
    for e,fs in edge.items():
        for a in fs:
            for b in fs:
                if a!=b: nb[a].append(b)
    R=R.copy()
    for _ in range(iters):
        new=R.copy()
        for i in range(len(R)):
            c=collections.Counter(R[j] for j in nb[i])
            top,n=c.most_common(1)[0]
            if top!=R[i] and n>=3: new[i]=top
        R=new
    return R
