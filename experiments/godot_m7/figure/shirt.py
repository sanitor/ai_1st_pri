"""A continuous shirt surface, including both shoulders and bent sleeves."""
import numpy as np


def shirt_mesh(sections, path, radii):
    # Use a regular lattice to join the sleeve and body before baking AO.
    step = .024
    origin = np.array([-1.68, 1.94, -1.2])
    x,y,z = np.ogrid[:141,:90,:102]
    x,y,z = [q*step+a for q,a in zip((x,y,z),origin)]
    x = abs(x)
    levels = sections[:,0]
    rx,back,front = (np.interp(y,levels,s) for s in sections.T[1:])
    rz = (front-back)/2
    power = 2/.84
    radial = ((x/rx)**power + abs((z-(front+back)/2)/rz)**power)**(1/power)
    body = np.maximum((radial-1)*rz, np.maximum(levels[0]-y,y-levels[-1]))

    # Ease out the elbow's inward lean before the circular wrist band.
    t = np.clip((z+.09)/.41,0,1)
    h = .5*(y-3.117+np.hypot(y-3.117,.087))
    sx = x+t*t*(3-2*t)*np.clip((.78-z)/.34,0,1)*(.12*h+.23*h*h)
    sleeve = np.full_like(body,1.)
    for (a,b,c),radius in zip(path,radii):
        # Evaluate only the narrow band containing this section.
        i,j,k = np.rint((np.array([a,b,c])-origin)/step).astype(int)
        box = tuple(slice(max(0,v-26),v+27) for v in (i,j,k))
        distance = np.sqrt((sx[box]-a)**2+(y[:,box[1]]-b)**2+(z[:,:,box[2]]-c)**2)-radius
        sleeve[box] = np.minimum(sleeve[box],distance)
    mid = len(sleeve)//2
    sleeve[:mid] = sleeve[:mid:-1]
    # Wider blend at the shoulder cap, tighter fold at the armpit.
    width = .088+.172*np.clip((y-3.24)/.48,0,1)
    field = np.minimum(body,sleeve)-np.maximum(width-abs(body-sleeve),0)**2/(4*width)
    return surface_nets(field,origin,step)


def surface_nets(field,origin,step):
    """One shared vertex per surface cell and one quad per crossing edge."""
    shape = np.array(field.shape)-1
    inside = field < 0
    if any(np.take(inside,[0,-1],axis=d).any() for d in range(3)):
        raise ValueError("Increase shirt lattice bounds before extracting the surface")
    crossings = [np.argwhere(np.diff(inside,axis=d)) for d in range(3)]
    cells,points = [],[]
    basis = np.eye(3,dtype=int)
    for axis,edge in enumerate(crossings):
        along,u,v = np.roll(basis,-axis,axis=0)
        neighbours = edge[:,None,:]-np.array([[0,0,0],u,u+v,v])
        lo = field[tuple(edge.T)]
        hi = field[tuple((edge+along).T)]
        points.append(edge+along*(lo/(lo-hi))[:,None])
        neighbours[lo>0] = neighbours[lo>0,::-1]
        cells.append(np.ravel_multi_index(tuple(neighbours.transpose(2,0,1)),shape))
    _,idx = np.unique(np.concatenate(cells).ravel(),return_inverse=True)
    quads = idx.reshape(-1,4)
    vertices = np.zeros((idx.max()+1,3))
    np.add.at(vertices,idx,np.repeat(np.concatenate(points),4,axis=0))
    vertices /= np.bincount(idx)[:,None]
    # Relax the small irregular cells without moving the silhouette appreciably.
    neighbours = np.roll(quads,1,axis=1).ravel()
    degree = np.bincount(idx)[:,None]
    for _ in range(3):
        total = np.zeros_like(vertices)
        np.add.at(total,idx,vertices[neighbours])
        vertices = .5*(vertices+total/degree)
    vertices = vertices*step+origin
    a,b,c,d = vertices[quads].transpose(1,0,2)
    normals = np.zeros_like(vertices)
    np.add.at(normals,idx,np.repeat(np.cross(c-a,d-b),4,axis=0))
    normals /= np.maximum(np.linalg.norm(normals,axis=1,keepdims=True),1e-10)
    faces = quads[:,[0,2,1,0,3,2]].reshape(-1,3)
    return vertices,normals,faces
