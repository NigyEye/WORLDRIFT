"""Give thin relief a real clearance from near-parallel facets.
Units are Roblox studs. Never move a bank, a prism, or a waterfall lip.
Applied before both the game and Blender export so the results agree.
"""
import numpy as np
from scipy.spatial import cKDTree

def separate(art, layers, guard=.0025, limit=.039):
    ids=np.concatenate([np.full(len(o["f"]),i,dtype="i") for i,o in enumerate(art.objects)])
    allowed=np.array([o["layer"] in layers for o in art.objects])
    tri=np.concatenate([o["p"][o["f"]] for o in art.objects])
    centers=tri.mean(axis=1)
    edges=np.roll(tri,1,axis=1)-tri
    normals=np.cross(edges[:,1],edges[:,2])
    normals/=np.maximum(1e-14,np.linalg.norm(normals,axis=1)[:,None])
    change=np.zeros_like(centers[:len(art.objects)])
    # Broad-phase neighbours by centre, sorted into size bands to avoid
    # comparing a two-millimetre mineral line with a whole mountain range.
    radii=np.linalg.norm(tri-centers[:,None,:],axis=2).max(axis=1)
    m=np.where(allowed[ids])[0]
    pairs=[]
    for band in np.unique(np.floor(np.log2(np.maximum(.001,radii)))):
        i=np.where((radii>=2.**band)&(radii<2.**(band+1)))[0]
        if len(i)==0: continue
        tree=cKDTree(centers[i])
        found=tree.query_ball_point(centers[m],radii[m]+limit*2+2**(band+1))
        a=np.repeat(m,[len(item) for item in found])
        b=i[np.concatenate(found).astype(int)]
        keep=(ids[a]!=ids[b])&((ids[a]>ids[b])|~allowed[ids[b]])
        keep&=np.abs(np.einsum("ij,ij->i",normals[a],normals[b]))>.997
        pairs.append(np.array([a[keep],b[keep]]))
    a,b=np.concatenate(pairs,axis=1)
    for repeat in range(10):
        left=tri[a]+change[ids[a],None]
        right=tri[b]+change[ids[b],None]
        hit=np.ones(len(a),dtype=bool)
        for src,planes,idx in ((left,right,b),(right,left,a)):
            gap=np.einsum("ijk,ik->ij",src-planes[:,:1],normals[idx])
            hit&=(gap.min(axis=1)<guard)&(gap.max(axis=1)>-guard)
        # Intersections along the projected separating axes. A thin gap is
        # fine when the projected areas are disjoint.
        active=np.flatnonzero(hit)
        for idx in (a,b):
            axes=np.cross(edges[idx[active]],normals[idx[active],None,:])
            u=np.einsum("ijk,imk->ijm",axes,left[active])
            v=np.einsum("ijk,imk->ijm",axes,right[active])
            active=active[((u.max(axis=2)>v.min(axis=2))&(v.max(axis=2)>u.min(axis=2))).all(axis=1)]
        if len(active)==0: break
        moved=set()
        for ia,ib in zip(a[active],b[active]):
            ob=ids[ia]
            if ob in moved or ids[ib] in moved:continue
            n=normals[ib]
            delta=(tri[ia]+change[ob]-tri[ib,0]-change[ids[ib]])@n
            lift=guard*1.35-min(delta) if delta.mean()>=0 else -guard*1.35-max(delta)
            candidate=change[ob]+n*lift
            if np.linalg.norm(candidate)<limit:
                change[ob]=candidate
                moved.add(ob)
        if not moved:break
    for i,shift in enumerate(change):
        if shift.any():art.objects[i]["p"]+=shift
    return np.count_nonzero(np.linalg.norm(change,axis=1))
