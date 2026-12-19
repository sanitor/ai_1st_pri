"""Generate the original seated study and bake diffuse occlusion on the mesh."""
import sys
import numpy as np
from shirt import shirt_mesh
from embreex.rtcore_scene import EmbreeScene
from embreex.mesh_construction import TriangleMesh

parts = []
patches = []
group = 'desk'
# Each parametric patch supplies its own topology budget.

pi = np.pi
sin, cos = np.sin, np.cos


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-10)


def grid(p, n, color, wrap=False, lod=None):
    rows, cols = p.shape[:2]
    a = np.arange((rows-1)*cols).reshape(rows-1, cols)
    b = np.roll(a, -1, axis=1)
    if not wrap:
        a, b = a[:, :-1], b[:, :-1]
    f = np.stack((a, b, a+cols, b, b+cols, a+cols), -1).reshape(-1, 3)
    patches.append((group,rows,cols,wrap,lod))
    rgb = np.array(list(bytes.fromhex(color))) / 255.
    parts.append((p.reshape(-1,3), n.reshape(-1,3), rgb, f))


def box(c, size, r, color):
    half = np.array(size)*.5
    inner = half - r
    for i in range(3):
        j, k = (i+1)%3, (i+2)%3
        def axis(d):
            return np.unique(np.r_[np.linspace(-half[d], -inner[d], 6),
                                    np.linspace(-inner[d], inner[d], 29),
                                    np.linspace(inner[d], half[d], 6)])
        for sign in (-1,1):
            u, v = np.meshgrid(axis(j), axis(k))
            x = np.zeros(u.shape+(3,))
            x[..., i], x[..., j], x[..., k] = sign*half[i], u, v
            q = x.clip(-inner,inner)
            n = unit(x-q)
            # Keep both sides of each rounded edge on every adjacent face.
            edge = [0,5,33,38]
            if color == wood and size[0] > 2:
                edge = [0,3,5,33,35,38]
            grid(q+n*r+c,n,color,lod=(edge,edge))


def sole(x):
    u, v = np.meshgrid(np.arange(52)*2*pi/52, np.linspace(-pi/2,pi/2,37))
    def point(u,v):
        return np.stack([x+.502*rounded(cos(u),.71)*rounded(cos(v),.48),
                         .151+.146*rounded(sin(v),.54),
                         1.016+.643*rounded(sin(u),.71)*rounded(cos(v),.48)],-1)
    n = unit(np.cross(point(u,v+.001)-point(u,v-.001),point(u+.001,v)-point(u-.001,v)))
    grid(point(u,v),n,'f5d09b',True,(5,14))


def ball(c, radii, color, tilt=0, res=32):
    u, v = np.meshgrid(np.arange(res)*2*pi/res, np.linspace(-pi/2,pi/2,res//2+1))
    d = np.stack([cos(v)*cos(u),sin(v),cos(v)*sin(u)], -1)
    a = np.radians(tilt)
    rot = np.array([[cos(a),sin(a),0],[-sin(a),cos(a),0],[0,0,1]])
    rings = (4,8)
    if max(radii)<.09 or color == '69843d':
        rings = (3,6)
    if color == '53301d':
        # Aim the pole of the oval at the camera so the rim stays round.
        d = d[:,:,[0,2,1]]
        rings = ([0,5,8,12,16],16)
    if color == '884923':
        rings = (7,12)
    grid((d*radii)@rot+c, unit(d/radii)@rot,color,True,rings)


def sweep(points, radius, color, depth=1, end=0, power=.45, taper=0, res=24, axis=(0,0,1)):
    """Quadratic Bezier spine with round or tapered cross sections."""
    a,b,c = np.array(points)
    t = (.5-.5*cos(np.linspace(.001,pi-.001,res+1)))[:,None]
    center = a*(1-t)**2 + 2*b*t*(1-t) + c*t*t
    direction = unit((b-a)*(1-t)+(c-b)*t)
    side = unit(np.cross(direction,axis))
    front = np.cross(side,direction)
    u = np.arange(res)*2*pi/res
    ring = side[:,None,:]*cos(u)[None,:,None] + depth*front[:,None,:]*sin(u)[None,:,None]
    width = radius*(end+(1-end)*sin(pi*t)**power)*(1+taper*(.5-t))
    p = center[:,None,:]+ring*width[:,None,:]
    n = unit(np.cross(np.gradient(p,axis=0),np.roll(p,-1,axis=1)-np.roll(p,1,axis=1)))
    rings = (6,8) if res >= 36 else (5,8) if radius >= .2 else (4,6)
    if res >= 36:
        # Distribute samples more evenly along the visible middle of each lock.
        rings = ([0,6,10,15,20,25,30,34,40],8) if res==40 else ([0,6,11,16,20,25,30,36],8)
        if color in ('b16b38','ac6435'):
            rings = ([0,6,10,14,18,22,26,30,36],8)
        if a[2] < -.1:
            rings = ([0,6,12,18,24,30,36],7)
    if color == '804523':
        # Follow the actual cheek surface to keep brows and smile seated in profile.
        x,y = center[:,:1],center[:,1:2]
        surface = face_front(x,y)
        p[:,:,2] += surface-center[:,2:3]+.010
        rings = ([0,3,6,9,12,15,18,21,24],6)
    if color == '908331':
        rings = (1,4)
    if color == cream:
        rings = (3,4)
    if color == skin and res==18:
        rings = ([0,4,7,10,13,16,18],8)
    if end == 1:
        rings = (1,9)
    grid(p,n,color,True,rings)


def rod(a,b,r,color,ratio=1):
    a,b = np.array(a),np.array(b)
    axis = (0,1,0) if abs(unit(b-a)[2])>.9 else (0,0,1)
    sweep([a,(a+b)/2,b],r*(1+ratio)/2,color,end=1,taper=2*(1-ratio)/(1+ratio),axis=axis)


def rounded(v, power):
    return np.sign(v)*np.abs(v)**power


def sculpt(c, size, color, exponents=(.8,.8), lod=(7,12), res=40):
    # Soft rounded forms for the hands, sleeves, shoes and trouser hems.
    u,v = np.meshgrid(np.arange(res)*2*pi/res,np.linspace(-pi/2,pi/2,res//2+1))
    a,b = exponents
    def point(u,v):
        return c + np.stack((rounded(cos(u),a)*rounded(cos(v),b),
                             rounded(sin(v),b),
                             rounded(sin(u),a)*rounded(cos(v),b)),-1)*size
    n = unit(np.cross(point(u,v+.001)-point(u,v-.001),point(u+.001,v)-point(u-.001,v)))
    grid(point(u,v),n,color,True,lod)


def ear(side):
    # A broad rolled C opens towards the face. The front edge recedes
    # into the temple instead of closing the rim around a central dimple.
    u,v = np.meshgrid(np.arange(64)*2*pi/64,np.linspace(-pi/2,pi/2,41))
    out = np.array([.8*side,0,.6])
    along = np.array([-.6*side,0,.8])
    z,y = cos(v)*cos(u),cos(v)*sin(u)
    front = np.maximum(sin(v),0)**2
    arc = np.hypot((z-.38)/.98,(y-.04)/.87)
    rim = np.exp(-((arc-.87)/.42)**2)
    inset = np.exp(-((z-.48)/.68)**2-((y-.015)/.58)**2)
    depth = .175*sin(v)+front*(.068*rim-.081*inset)
    points = (np.array([side*1.338,4.956,-.19])+depth[...,None]*out
              + (.330*z-.031*y)[...,None]*along)
    points[...,1] += .371*y
    points[...,0] += side*(.105*y-.047*np.maximum(z,0)**2)
    points[...,2] += .065*np.maximum(-y,0)**2
    du = np.roll(points,-1,axis=1)-np.roll(points,1,axis=1)
    normals = side*unit(np.cross(np.gradient(points,axis=0),du))
    normals[0],normals[-1] = -out,unit(normals[-2].mean(axis=0))
    grid(points,normals,skin,True,(12,20))


def face_profile(y):
    # Full cheeks, with a shorter, forward-set chin and a distinct nape.
    t = (y-5.345)/1.411
    cv = np.sqrt(np.maximum(0,1-np.abs(t)**3.08))
    # Keep the cheek wide down to the smile, then roll into the chin.
    # Both halves join with a vertical tangent at the widest latitude.
    lower = np.clip((4.82-y)/.886,0,1)
    upper = np.clip((y-4.82)/1.936,0,1)
    width = (1.204 - .042*np.exp(-((y-4.46)/.265)**2)
             + .055*np.exp(-((y-4.048)/.151)**2))
    rx = width*np.sqrt(np.maximum(0,1-lower**2.66-upper**2.7))
    # Round the cheeks without pushing the lips forward.
    cheek = .064*np.exp(-((y-4.46)/.255)**2)
    center = -.01-.246*np.minimum(0,t)**3 + .183*np.minimum(0,t)**6
    return rx, (1.396+cheek)*cv**.96, center


def brow_volume(x,y):
    # Round only the forehead, fading laterally before the temples.
    return .087*np.exp(-((y-5.38)/.55)**2-(x/.89)**4)


def face_front(x,y):
    rx,rz,z = face_profile(y)
    return z+rz*np.sqrt(np.maximum(0,1-(x/rx)**2)) + brow_volume(x,y) - socket(x,y)


def socket(x,y):
    # Spread the recess over the cheek to avoid a hollow under each eye.
    return .155*(1-np.exp(-(x/.38)**2))*np.exp(-((y-4.81)/.54)**2)


def cheeks():
    u,v = np.meshgrid(np.arange(288)*2*pi/288,np.linspace(-pi/2,pi/2,145))
    def point(u,v):
        y = 5.345+1.411*sin(v)
        rx,rz,z = face_profile(y)
        x = rx*cos(u)
        # Compress the rear hemisphere progressively so the normal stays
        # continuous at the cheek. Fade facial relief before the UV seam.
        front = sin(u)
        depth = rz*front*(1-.395*np.minimum(front,0)**2)
        relief = (brow_volume(x,y)-socket(x,y))*np.clip(front*3,0,1)**2
        return np.stack((x,y,z+depth+relief),axis=-1)
    n = unit(np.cross(point(u,v+.001)-point(u,v-.001),point(u+.001,v)-point(u-.001,v)))
    grid(point(u,v),n,skin,True,(16,28))


def sleeve_path():
    # Continuous shoulder/elbow/forearm, with a rounded shoulder cap.
    path = np.array([[.412,3.642,-.29],[.773,3.576,-.19],[1.074,3.302,-.045],
                     [1.206,3.18,.24],[1.205,3.172,.535],[1.187,3.176,.775]])
    tangents = np.gradient(path,axis=0)
    lengths = np.linalg.norm(tangents,axis=1)
    tangents *= np.array([.38,.39,.31,.296,.311,.305])[:,None]/lengths[:,None]
    t = np.linspace(0,1,10,endpoint=False)[:,None]
    center = np.concatenate([(1-3*t*t+2*t**3)*a + (3*t*t-2*t**3)*b +
                             t*(1-t)**2*da + t*t*(t-1)*db
                             for a,b,da,db in zip(path,path[1:],tangents,tangents[1:])])
    radius = np.interp(np.arange(len(center)),[0,1,2,4,7,10,22,31,38,49],
                       [.001,.142,.222,.292,.334,.354,.363,.35,.338,.305])
    return center,radius


wood, rail, cream = 'ecaa51','da923d','ffe2af'
skin, hair, shirt = 'ffca91','a45c2d','9c8b29'
shoe, pants = '714429','955c36'
# Desk, nameplate, chair
box((0,2.586,1.264),(4.22,.499,2.7),.224,wood)
# Leave knee clearance between the two side aprons.
box((0,2.075,2.29),(3.29,.872,.23),.09,rail)
for side in (-1,1):
    box((side*1.51,2.035,1.314),(.186,.826,1.89),.074,rail)
box((0,2.05,2.45),(1.22,.43,.105),.05,cream)
box((0,1.43,-.227),(2.47,.38,2.158),.14,wood)
box((0,2.973,-1.10),(2.38,1.10,.44),.21,wood)
for s in [-1,1]:
    group = "desk"
    for z in [.184,2.225]:
        box((s*1.644,1.32,z),(.43,2.64,.46),.17,wood)
    box((s*.812,1.56,-1.241),(.345,3.12,.35),.158,rail)
    box((s*.812,.74,-.253),(.345,1.48,.35),.158,rail)
    box((s*.812,.52,-.717),(.205,.188,1.062),.087,rail)
    group = "body"
    # Bent legs and loafers
    x=s*.495
    # One bent trouser leg. Each horizontal section spans calf or seat to knee.
    levels = np.array([
        [.53,.798,.829,.01],[.55,.373,1.289,.425],[.61,.318,1.345,.495],
        [.703,.294,1.331,.516],[1.19,.147,1.178,.533],[1.434,.05,1.139,.538],
        [1.535,-.187,1.117,.541],[1.598,-.704,1.105,.547],
        [1.669,-.877,1.088,.551],[1.819,-.935,1.042,.551],
        [1.958,-.932,.911,.549],[2.069,-.886,.611,.533],
        [2.157,-.738,.192,.464],[2.202,-.56,-.048,.301],[2.23,-.31,-.308,.001]])
    y,back,front,rx = levels.T[:,:,None]
    u = np.arange(56)*2*pi/56
    points = np.stack((x+rx*rounded(cos(u),.74),y+0*u,
                       (back+front)/2+(front-back)/2*rounded(sin(u),.74)),-1)
    normals = unit(np.cross(np.gradient(points,axis=0),np.roll(points,-1,axis=1)-np.roll(points,1,axis=1)))
    grid(points,normals,pants,True,(14,14))
    sole(x)
    sculpt((x,.397,1.016),(.505,.378,.643),shoe,(.80,.73),lod=(8,16))
    for z in [1.335,1.47]:
        sweep([(x-.221,.735,z),(x,.835,z),(x+.221,.735,z)],.031,cream,end=.83,res=12)

# Fitted body, slightly leaning toward the writing surface.
# Shirt sections run from the hem up to the neckline. The back continues
# into the shoulder rather than ending in a round cap underneath the sleeve.
sections = np.array([
    [2.038,.01,-.368,-.366],[2.047,.837,-.97,.235],
    [2.102,.99,-1.056,.327],[2.22,1.079,-1.088,.371],
    [2.66,1.044,-1.016,.472],[3.03,.988,-.957,.598],
    [3.32,.934,-.872,.604],[3.52,.895,-.791,.586],
    [3.67,.865,-.732,.538],[3.78,.823,-.675,.442],
    [3.87,.765,-.614,.313],[3.938,.68,-.553,.221],
    [3.977,.601,-.465,.13],[3.982,.002,-.186,-.184]])
pos,normals,triangles = shirt_mesh(sections,*sleeve_path())
parts.append((pos,normals,np.array(list(bytes.fromhex(shirt)))/255.,triangles))
patches.append(("shirt",(len(pos)+383)//384,384,False,None))
group = "neck"
sculpt((0,4.078,.074),(.473,.56,.47),skin,(.91,.62),lod=(6,12))
group = "collar"
sweep([(0,3.68,.568),(0,3.34,.608),(0,3.06,.591)],.014,'908331',end=.55)
ball((0,3.394,.608),(.088,.086,.044),'bf9f39')


def collar_strip(half, color, roll, smoothing=5):
    # One continuous sweep from the front opening around the nape and back.
    # Each station pairs the neckline with the outer hem of the collar.
    half = np.asarray(half)
    stations = np.vstack((half[:0:-1]*[-1,1,1,-1,1,1],half))
    t = np.linspace(0,len(stations)-1,145)
    curve = np.stack([np.interp(t,np.arange(len(stations)),v) for v in stations.T],1)
    for _ in range(smoothing):
        curve[1:-1] = (curve[:-2]+2*curve[1:-1]+curve[2:])*.25
    inner,outer = curve[:,:3],curve[:,3:]
    normal = unit(np.cross(np.gradient((inner+outer)/2,axis=0),outer-inner))
    normal[[0,-1]] = normal[[1,-2]]
    u = np.arange(32)[None,:,None]*2*pi/32
    thickness = np.minimum(roll,np.linalg.norm(outer-inner,axis=1)*.51)
    points = (inner+outer)[:,None]/2 + (outer-inner)[:,None]*rounded(cos(u),.73)/2
    points += normal[:,None]*thickness[:,None,None]*rounded(sin(u),.68)
    normals = unit(np.cross(np.roll(points,-1,axis=1)-np.roll(points,1,axis=1),np.gradient(points,axis=0)))
    normals[[0,-1]] = normals[[1,-2]]
    grid(points,normals,color,True,(32,12))


def folded_collar():
    collar_strip([
        [0,4.307,-.486, 0,3.963,-.623],
        [.313,4.298,-.431, .421,3.967,-.602],
        [.464,4.242,-.23, .635,3.963,-.381],
        [.493,4.159,.026, .673,3.946,-.033],
        [.429,4.098,.29, .624,3.816,.352],
        [.318,4.011,.418, .529,3.552,.573],
        [.248,3.951,.451, .468,3.539,.594],
        [.17,3.866,.504, .215,3.706,.614],
        [.026,3.698,.563, .039,3.628,.613],
        [-.019,3.617,.608, -.019,3.617,.608]],'998628',.055)


def peter_pan_collar():
    # A broad back band flows into two rounded leaves above the bow.
    collar_strip([
        [0,4.242,-.438, 0,3.865,-.693],
        [.235,4.238,-.398, .335,3.874,-.659],
        [.415,4.207,-.268, .588,3.899,-.508],
        [.486,4.167,-.097, .717,3.913,-.252],
        [.492,4.122,.089, .745,3.894,.027],
        [.446,4.064,.273, .725,3.803,.333],
        [.357,3.988,.413, .672,3.674,.506],
        [.257,3.907,.491, .568,3.561,.579],
        [.163,3.837,.536, .412,3.512,.614],
        [.084,3.777,.563, .239,3.526,.637],
        [.036,3.722,.591, .097,3.581,.647],
        [.012,3.666,.617, .025,3.621,.642],
        [.006,3.641,.633, .006,3.641,.633]],'fff2d4',.069,22)


folded_collar()
for s in [-1,1]:
    group = "arm" if s < 0 else "body"
    # Keep the band centred on its pivot. The right band tilts at runtime.
    sculpt((s*1.175,3.176,.919),(.303,.299,.151),'a28d28',(.74,.88),lod=(6,12))
book_start = len(parts)
group = "book"
# Open notebook
box((0,2.956,2.035),(2.77,.067,1.68),.031,'c48d53')
for s in [-1,1]:
    u,z = np.meshgrid(np.linspace(0,1,41), np.linspace(1.215,2.85,29))
    h = 3.035+.070*sin(pi*u)**.78
    pages = np.stack((s*(.003+1.35*u),h,z),-1)
    grid(pages,unit(np.stack((-s*.17*cos(pi*u),np.ones_like(u),u*0),-1)),'fff2d7',lod=(1,10))
    page_end = np.copy(pages)
    page_end[:,:,1] = 2.978+(h-2.978)*(z-1.215)/1.635
    page_end[:,:,2] = 2.85
    grid(page_end,np.broadcast_to([0,0,1],page_end.shape),'f9dfb6',lod=(1,10))

group = "body"
hand_folds = {}


def hand(center, radii, digits, wrist, on_page=True):
    # Sample a single soft union radially around the palm. The same grid
    # spans the knuckles and fingertips so there are no separate joint caps.
    u,v = np.meshgrid(np.arange(200)*2*pi/200,np.linspace(-pi/2,pi/2,109))
    direction = np.stack((cos(v)*cos(u),sin(v),cos(v)*sin(u)),-1)
    center = np.array(center)
    # The fleshy heel continues into the cuff in both morph targets.
    stem = np.subtract(wrist,center)
    def join(a,b,width):
        return np.minimum(a,b)-np.maximum(width-abs(a-b),0)**2/(4*width)
    # Use the nearest point on a quadratic arc, avoiding cylindrical joints.
    arcs = [(np.array(a),2*np.subtract(b,a),np.subtract(a,b)+np.subtract(c,b),r)
            for a,b,c,r in digits]

    def surface(p, folds=False):
        distance = (np.linalg.norm((p-center)/radii,axis=-1)-1)*min(radii)
        along = np.clip(((p-center)@stem)/(stem@stem),0,1)
        heel = np.linalg.norm(p-center-along[...,None]*stem,axis=-1)
        distance = join(distance,heel-(.184+.042*along),.085)
        fingers = 1.
        crease = 0.
        for a,b,c,r in arcs:
            d = p-a
            chord = b+c
            t = np.clip((d@chord)/(chord@chord),0,1)[...,None]
            for _ in range(3):
                tangent = b+2*t*c
                delta = t*(b+t*c)-d
                slope = np.sum(tangent*delta,axis=-1,keepdims=True)
                curvature = np.sum(tangent*tangent+2*c*delta,axis=-1,keepdims=True)
                t = np.clip(t-slope/np.maximum(curvature,.025),0,1)
            digit = np.linalg.norm(t*(b+t*c)-d,axis=-1)-r
            if folds:
                # Local occlusion in the crease fades toward the palm.
                seam = np.exp(-((digit-fingers)/.022)**2)
                crease = np.maximum(crease,seam*np.clip(1-digit/.05,0,1))
            fingers = join(fingers,digit,.014)
        if folds:
            return crease*np.clip((distance+.01)/.092,0,1)
        return join(distance,fingers,.102)
    lo,hi = np.zeros_like(u),.84
    for _ in range(16):
        radius = (lo+hi)/2
        inside = surface(center+direction*radius[...,None]) < 0
        lo,hi = np.where(inside,radius,lo),np.where(inside,hi,radius)
    points = center+direction*lo[...,None]
    hand_folds[len(parts)] = surface(points,folds=True).ravel()
    # Shape the underside against the curved page in the contact pose.
    if on_page:
        x,y,_ = points.transpose(2,0,1)
        page = 3.035+.070*sin(pi*(abs(x)-.003)/1.35)**.78
        y[:] = page-.004 + np.logaddexp(0,(y-page+.004)*68)/68
    normals = unit(np.cross(np.gradient(points,axis=0),np.roll(points,-1,axis=1)-np.roll(points,1,axis=1)))
    normals[[0,-1]] = direction[[0,-1]]
    grid(points,normals,skin,True,(22,40))


# Relaxed fingers fan out and bend onto the open page.
hand([.799,3.275,1.711],[.442,.283,.384],[
    ([.603,3.35,1.83],[.419,3.302,1.979],[.322,3.205,2.011],.107),
    ([.679,3.414,1.941],[.523,3.369,2.146],[.429,3.188,2.149],.112),
    ([.847,3.407,1.973],[.722,3.373,2.173],[.615,3.19,2.19],.112),
    ([1.008,3.36,1.927],[.927,3.352,2.155],[.81,3.184,2.195],.109),
    ([1.085,3.317,1.86],[1.061,3.272,1.965],[1.019,3.171,1.983],.106)],
    wrist=[1.126,3.263,1.535])

group = "pencil"
# Pencil shaft and writing hand
tip=np.array([-.291,3.035+.070*sin(pi*(.291-.003)/1.35)**.78,2.15])
v=unit(np.array([-.689,.91,-.45]))
rod(tip,tip+v*.23,.008,'e7b16a',13)
rod(tip,tip+v*.078,.006,'493228',5.2)
rod(tip+v*.23,tip+v*1.31,.103,'eda52c')
rod(tip+v*1.184,tip+v*1.276,.108,'f6c46a')
ball(tip+v*1.31,(.103,.103,.103),'69843d')
group = 'grip'
# Thumb opposes the curled fingers behind the shaft.
hand([-.868,3.314,1.751],[.349,.291,.341],[
    ([-.83,3.455,1.75],[-.598,3.462,1.792],[-.51,3.407,1.824],.136),
    ([-.948,3.497,1.974],[-.758,3.47,2.158],[-.557,3.286,2.084],.113),
    ([-.986,3.365,2.005],[-.834,3.282,2.176],[-.665,3.173,2.107],.102),
    ([-1.007,3.221,1.986],[-.936,3.141,2.127],[-.83,3.148,2.073],.098)],
    wrist=[-1.126,3.263,1.535])

# Align book and writing hand with the elbow in profile.
for pts,ns,_,_ in parts[book_start:]:
    pts[:,2] -= .548
    # Cover underside 2.956 - .067/2 - .087 meets the desktop at 2.8355.
    pts[:,1] -= .087

group = 'head'
face_start = len(parts)
cheeks()
for s in [-1,1]:
    ear(s)

    group = "eyes"
    ball((s*.514,4.705,0),(.133,.164,.047),'53301d',s*2)
    eye,normal,_,_ = parts[-1]
    eye[:,2] += face_front(eye[:,0],eye[:,1])+.009
    group = "head"
    sweep([(s*.297,5.329,1.471),(s*.503,5.48,1.394),(s*.784,5.228,1.158)],.071,'804523',power=.25)
# Follow the jaw so the smile turns away at the corners.
sweep([(-.27,4.389,0),(0,4.182,0),(.27,4.389,0)],.029,'834323',power=.18)
lip,n,_,_ = parts[-1]
lip[:,2] += face_front(lip[:,0],lip[:,1])-.016
for axis in (0,1):
    dx,dy = (.001,0) if axis==0 else (0,.001)
    x,y = lip[:,:2].T
    slope = (face_front(x+dx,y+dy)-face_front(x-dx,y-dy))/.002
    n[:,axis] -= n[:,2]*slope
n[:] = unit(n)
group = "hair"
head_start = len(parts)
# Dome and tapered locks wrap around the skull. Side locks use a lateral
# section plane, so their profiles read from the side as well as the front.
ball((0,5.776,-.233),(1.529,1.445,1.265),'904f26',res=64)
ball((0,5.57,-1.063),(1.322,1.321,.918),'935027',res=64)
for s in [-1,1]:
    ball((s*1.231,5.508,.187),(.188,.646,.281),hair,-s*9)
    sweep([(s*.15,7.138,-.07),(s*1.401,6.85,-.421),(s*1.46,5.516,-.21)],.357,'ac6435',1.42,taper=.08,res=36)
    sweep([(s*1.083,6.924,-.175),(s*1.499,6.06,-1.088),(s*.805,4.545,-.809)],.45,'9d5527',.8,taper=.04,res=36,axis=(1,0,0))
    sweep([(s*.44,6.802,-1.093),(s*1.274,5.346,-1.847),(s*.358,4.284,-.965)],.616,'965126',taper=.04,res=36)
    sweep([(s*1.03,7.008,-.060),(s*1.562,5.789,-.194),(s*1.373,5.391,-.714)],.422,'a96130',.69,res=36,axis=(1,0,0))
    sweep([(s*.994,7.062,-.056),(s*1.79,6.145,.816),(s*1.404,5.331,.384)],.437,'a15b2c',.76,res=36,axis=(1,0,0))
    sweep([(s*.978,7.048,-.039),(s*1.86,6.343,-.522),(s*1.412,5.729,-1.344)],.391,'b16835',.75,res=36,axis=(1,0,0))
# The part is swept toward the model's right.
for pts,r,tint in [
    ([(.54,7.04,-.66),(-.818,7.103,-1.58),(-1.365,5.54,-1.148)],.395,'ae642f'),
    ([(.38,6.928,-.82),(-.43,5.61,-2.316),(-.04,4.258,-1.294)],.732,'955126'),
    ([(.44,7.026,-.994),(-.54,6.139,-2.50),(.012,4.59,-1.899)],.577,'a2592a'),
    ([(.49,7.058,-.94),(-.47,6.812,-2.47),(-1.075,5.566,-1.56)],.427,'ad6030'),
    ([(.45,7.022,-1.064),(1.309,6.211,-1.876),(.987,5.153,-1.29)],.432,'a45a2a'),
    ([(.466,7.091,-.988),(.94,6.588,-2.38),(.521,5.28,-1.96)],.405,'b46934')]:
    sweep(pts,r,tint,.84,taper=.12,res=36)
sweep([(-.76,6.95,.54),(-.082,7.48,.18),(1.22,7.032,.16)],.312,'b16b38',1.76,res=36)
for pts,r,tint in [
    ([(-.64,6.81,.69),(-1.817,6.379,.746),(-1.524,5.30,.69)],.322,'a95e30'),
    ([(-.553,6.86,.794),(-1.127,6.169,1.314),(-1.263,5.325,.95)],.392,'ab612f'),
    ([(-.55,6.85,.868),(-.86,5.91,1.58),(.29,5.504,1.403)],.366,'955026'),
    ([(-.58,6.845,.775),(.822,7.273,.865),(1.485,6.04,.795)],.36,'b86e39'),
    ([(-.553,6.82,.922),(.81,6.533,1.55),(1.244,5.59,.88)],.476,'a95e30'),
    ([(-.559,6.884,.997),(-.15,6.04,1.80),(.79,5.73,1.407)],.405,'b56a36')]:
    sweep(pts,r,tint,1.04,taper=.50,power=.58,res=40)


# Preserve cheek volume but raise the underside behind the jaw. This leaves
# a visible neck above the shirt when viewed from the back.
pts,ns,_,_ = parts[face_start]
z = pts[:,2]
t = np.clip((.32-z)/1.08,0,1)
factor = t*t*(3-2*t)
lower = np.clip((4.91-pts[:,1]),0,1)
pts[:,1] += .269*factor*lower
ns[:,2] += .269*lower*6*t*(1-t)*ns[:,1]/1.08
ns[:] = unit(ns)
for pts,ns,_,_ in parts[head_start:]:
    neg = np.minimum(pts[:,2],0.)
    # Round the nape inward and remove the ledge behind the crown.
    nape = np.clip((5.72-pts[:,1])/1.33,0,1)
    crown = np.clip((pts[:,1]-6.16)/.88,0,1)
    depth = .659-.218*nape*nape-.092*crown*crown
    pts[:,2] += (depth-1)*neg
    ns[:,1] -= ns[:,2]*neg*(.436*nape/1.33-.184*crown/.88)/depth
    pts[:,1] -= np.clip((pts[:,1]-5.94)/1.38,0,1)*.142
    pts[:,1] += np.maximum(-neg-.45,0)*np.clip(5.05-pts[:,1],0,1)*.051
    # Pull the crown in over a fuller ring at ear height.
    h = np.clip((pts[:,1]-5.47)/1.47,0,1)
    width = .986-.236*h*h
    ns[:,1] += ns[:,0]*pts[:,0]*.472*h*(h<1)/(1.47*width)
    pts[:,0] *= width
    # Fill out the lower sides behind the ears, rounding the nape.
    lower = np.clip((5.72-pts[:,1])/1.42,0,1)
    pts[:,0] *= 1+.106*lower*np.clip(-pts[:,2]*2,0,1)
    pts[:,2] += .159*np.clip(pts[:,2]-.32,0,1)*np.clip((6.347-pts[:,1])/.65,0,1)
    # Ease the tips into the hairline; keep a wide, rounded crown.
    pts[:,1] += .115*np.clip(pts[:,1]-5.52,0,1)*np.clip(pts[:,2],0,1)
    pts[:,1] += .112*np.clip(pts[:,1]-5.78,0,1)*np.clip(-pts[:,2]+.22,0,1)
    # Keep the ends above the temples clear of the ear.
    pts[:,1] += .038*np.clip(pts[:,0]**2-1.2,0,1)*np.clip(6.1-pts[:,1],0,1)
    # Lift the side fringe out of the eyebrow line and keep its crown rounded.
    pts[:,1] += .087*np.clip(abs(pts[:,0])-.31,0,1)*np.clip(pts[:,2]-.02,0,1)*np.clip(6.78-pts[:,1],0,1)
    pts[:,1] -= .13*np.maximum(0,pts[:,1]-6.45)*np.clip(-pts[:,2]+.35,0,1)
    ns[:,2] *= np.where(neg<0,1/depth,1)
    ns[:,0] /= width
    ns[:] = unit(ns)


def wardrobe():
    # Optional meshes share the character's coordinates. Add them after baking
    # so an inactive accessory never casts a shadow onto the original outfit.
    global group
    group = "buns"
    for s in [-1,1]:
        ball((s*1.364,6.386,-.44),(.574,.592,.604),'503333',s*17,res=48)
        for j in range(3):
            ball((s*(1.384+.14*j),6.586-.16*j,-.168),
                 (.452,.32,.362),'593935',s*(34+j*8))
    group = "flower"
    for j in range(5):
        a = j*2*pi/5
        ball((.99+.171*sin(a),6.11+.176*cos(a),1.62-.096*sin(a)-.02*cos(a)),
             (.109,.166,.108),'fff2d4',-j*72)
    ball((1.025,6.125,1.712),(.128,.128,.107),'ffb635')
    group = "blouse"
    peter_pan_collar()
    for s in [-1,1]:
        ball((s*.157,3.555,.677),(.162,.118,.084),'c95148',s*18)
    ball((0,3.555,.723),(.092,.092,.078),'f07a55')
    for y in [3.29,3.075]:
        ball((0,y,.61),(.06,.06,.043),'ffd8a5')


def build(samples):
    global group
    starts = np.cumsum([0]+[len(p) for p,_,_,_ in parts])
    verts = np.concatenate([p for p,_,_,_ in parts]).astype('f')
    norms = np.concatenate([n for _,n,_,_ in parts]).astype('f')
    faces = np.concatenate([f+offset for offset,(_,_,_,f) in zip(starts,parts)]).astype('i')
    # Face winding for the Godot renderer
    a,b,c = verts[faces].transpose(1,0,2)
    flip = (np.cross(b-a,c-a)*norms[faces[:,0]]).sum(1)>0
    faces[flip] = faces[flip,::-1]
    # The lifted pen and hand must not leave fixed shadows on the paper,
    # chin or desk. Keep their mutual occlusion and the fold at the cuff.
    moving = np.repeat([p[0] in ("arm","grip","pencil") for p in patches],np.diff(starts))
    cuff = np.repeat([p[0]=="shirt" for p in patches],np.diff(starts))
    cuff &= (verts[:,0]<-.72) & (verts[:,2]>.36)
    full = EmbreeScene()
    static = EmbreeScene()
    full_mesh = TriangleMesh(full,verts,faces)
    static_mesh = TriangleMesh(static,verts,faces[~moving[faces[:,0]]])
    receivers = moving | cuff

    orig = verts + norms*.009
    ao = np.zeros(len(verts))
    total = np.zeros(len(verts))
    for i in range(samples):
        y = (i+.5)*2/samples-1
        r = np.sqrt(1-y*y)
        d = np.array([r*cos(2.4*i),y,r*sin(2.4*i)],dtype='f')
        weight = (norms*d).sum(1).clip(0,1) * (1+.64*y)
        for scene,include in ((full,receivers),(static,~receivers)):
            mask = (weight>0) & include
            dist = scene.run(orig[mask],np.tile(d,(mask.sum(),1)),output=1)['tfar']
            ao[mask] += weight[mask]/(1+dist*1.36)
        total += weight
    ao /= np.maximum(total,1e-6)
    # Diffuse occlusion softly across neighbours of each component.
    source, target = faces.ravel(), faces[:,[1,2,0]].ravel()
    degree = np.bincount(source,minlength=len(ao)).clip(1)
    for _ in range(3):
        ao = .40*ao+.60*np.bincount(source,weights=ao[target],minlength=len(ao))/degree
    for index,folds in hand_folds.items():
        ao[starts[index]:starts[index+1]] += .38*folds
    # Same radial grid as the grip. Keep the alternate pose out of the
    # writing pose's occlusion bake. Match the right grip's thumb on +X,
    # palm on -Y and fingers along +Z so opening does not invert the wrist.
    group = 'palm'
    hand([0,0,0],[.323,.158,.329],[
        ([.21,0,-.11],[.34,-.034,.016],[.357,-.061,.172],.104),
        ([.201,0,.12],[.236,-.013,.35],[.213,-.067,.543],.099),
        ([.055,0,.15],[.068,-.012,.4],[.05,-.07,.595],.103),
        ([-.095,0,.14],[-.108,-.008,.363],[-.119,-.059,.537],.098),
        ([-.215,0,.09],[-.249,-.004,.296],[-.263,-.044,.419],.091)
    ],wrist=[0,0,-.285],on_page=False)
    ao = np.concatenate([ao,.38*hand_folds[len(parts)-1]])
    wardrobe()
    starts = np.cumsum([0]+[len(p) for p,_,_,_ in parts])
    ao = np.pad(ao,(0,starts[-1]-len(ao)))
    from export import export
    export(parts, patches, starts, ao)


if __name__ == '__main__':
    build(int(sys.argv[1]) if len(sys.argv)>1 else 128)
