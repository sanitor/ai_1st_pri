"""Share a baked object-space normal and occlusion atlas across all mesh groups."""
from collections import defaultdict
from pathlib import Path
import numpy as np

SIZE = 1024
PAD = 3
ROOT = Path(__file__).resolve().parents[2] / "generated/models"


def mesh_grid(rows, cols, wrap, lod, dense):
    width = cols+int(wrap)
    if dense:
        return np.arange(rows), np.arange(width)
    def choose(n, segments):
        if isinstance(segments, list):
            return np.array(segments)
        return np.rint(np.linspace(0,n-1,segments+1)).astype(int)
    return choose(rows,lod[0]), choose(width,lod[1])


def visible(pos, indices, occluders):
    """Cull buried triangles only within one rigid assembly.

    Cover the full sphere, sampling near all corners, edges and triangle centres.
    Any exposure retains the whole triangle. Never use another moving part as
    an occluder.
    """
    from embreex.rtcore_scene import EmbreeScene
    from embreex.mesh_construction import TriangleMesh
    scene = EmbreeScene()
    mesh = TriangleMesh(scene, np.concatenate([pos[indices]] + occluders).astype('f'))
    faces = pos[indices]
    center = faces.mean(1,keepdims=True)
    probes = np.concatenate((faces,(faces+np.roll(faces,1,axis=1))*.5,center),axis=1)
    probes = (.997*probes+.003*center).astype('f')
    keep = np.zeros(len(indices),dtype=bool)
    for i in range(96):
        y = (i+.5)/48-1
        r = np.sqrt(1-y*y)
        direction = np.array([r*np.cos(i*2.4),y,r*np.sin(i*2.4)],dtype='f')
        selected = np.flatnonzero(~keep)
        if not len(selected):
            break
        points = probes[selected].reshape(-1,3)
        hits = scene.run(points+direction*.0001,np.tile(direction,(len(points),1)))
        keep[selected] = (hits.reshape(-1,7)<0).any(1)
    return indices[keep]


def export(parts, patches, starts, ao, *, dense=True):
    atlas = np.zeros((SIZE,SIZE,4),dtype=np.uint8)
    x = y = row_height = 0
    offsets = []
    for (_, normals, _, _), (_, rows, cols, wrap, _), start in zip(parts,patches,starts):
        tex = np.column_stack((normals*.5+.5,ao[start:start+len(normals)]))
        if len(tex) < rows*cols:
            tex = np.pad(tex,((0,rows*cols-len(tex)),(0,0)))
        tex = tex.reshape(rows,cols,4)
        if wrap:
            tex = np.concatenate((tex,tex[:,:1]),axis=1)
        tex = np.pad(tex,((PAD,PAD),(PAD,PAD),(0,0)),mode="edge")
        h,w = tex.shape[:2]
        if x+w>SIZE:
            x,y,row_height = 0,y+row_height,0
        assert y+h <= SIZE
        atlas[y:y+h,x:x+w] = np.rint(tex.clip(0,1)*255)
        offsets.append((x+PAD+.5,y+PAD+.5))
        x += w
        row_height = max(row_height,h)
    groups = defaultdict(list)
    for part,patch,offset in zip(parts,patches,offsets):
        p,n,c,_ = part
        group,rows,cols,wrap,lod = patch
        if group == "shirt":
            # The unstructured surface has one texel per vertex. It is
            # sampled before interpolation in the vertex shader.
            ids = np.arange(len(p))
            uv = (np.column_stack((ids%cols,ids//cols))+offset)/SIZE
            groups[group].append((p,uv,np.tile(c,(len(p),1)),part[3]))
            continue
        yy,xx = mesh_grid(rows,cols,wrap,lod,dense)
        u,v = np.meshgrid(xx,yy)
        ids = (v*cols+u%cols).ravel()
        pos = p[ids]
        uv = (np.stack((u,v),-1).reshape(-1,2)+offset)/SIZE
        k = len(xx)
        a = np.arange(u.size).reshape(u.shape)[:-1,:-1]
        f = np.stack((a,a+1,a+k,a+1,a+k+1,a+k),-1).reshape(-1,3)
        a,b,d = pos[f].transpose(1,0,2)
        cross = np.cross(b-a,d-a)
        flip = (cross*n[ids[f[:,0]]]).sum(1)>0
        f[flip] = f[flip,::-1]
        f = f[np.linalg.norm(cross,axis=1)>1e-9]
        groups[group].append((pos,uv,np.tile(c,(len(pos),1)),f))
    name = "dense.bin" if dense else "study.bin"
    ROOT.mkdir(parents=True, exist_ok=True)
    with (ROOT/name).open("wb") as out:
        out.write(b"CLAY")
        out.write(len(groups).to_bytes(4,'little'))
        atlas.tofile(out)
        counts = {}
        for key, pieces in groups.items():
            p,uv,c,f = zip(*pieces)
            pos = np.concatenate(p)
            offsets_by_piece = np.cumsum([0]+[len(a) for a in p])
            indices = np.concatenate([a+b for a,b in zip(f,offsets_by_piece)])
            if not dense and key in ("body","hair","arm","desk","head"):
                # Head and hair share exactly the same transform. Rebuild
                # visibility for a new haircut before using that variant.
                other = {"head":"hair", "hair":"head"}.get(key)
                blockers = [v[f] for v,_,_,f in groups.get(other,[])]
                indices = visible(pos,indices,blockers)
            used, remap = np.unique(indices.ravel(),return_inverse=True)
            pos = pos[used]
            indices = remap.reshape(-1,3)
            counts[key] = len(indices)
            out.write(key.encode().ljust(12,b' '))
            np.array([len(pos),indices.size],dtype='<u4').tofile(out)
            pos.astype('<f4').tofile(out)
            np.concatenate(uv)[used].astype('<f4').tofile(out)
            np.rint(np.concatenate(c)[used]*255).astype('u1').tofile(out)
            indices.astype('<u4').tofile(out)
        total = sum(counts.values())
        character = sum(counts[k] for k in ('arm','grip','body','eyes','head','hair','shirt','collar','neck'))
        if not dense and character > 5000:
            print(f"Above initial study budget by {character-5000} triangles")
        print(name,counts,'character',character,'total',total)
