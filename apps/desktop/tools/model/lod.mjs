import {readFileSync, writeFileSync} from 'node:fs';
import {MeshoptSimplifier as opt} from 'meshoptimizer';

await opt.ready;
const data = readFileSync(new URL('../../generated/models/dense.bin', import.meta.url));
if (data.toString('ascii',0,4) !== 'CLAY') throw Error('Expected a CLAY model');
const header = data.subarray(0,8+1024*1024*4);
let cursor = header.length;
function take(Type, count) {
    const end = cursor + count*Type.BYTES_PER_ELEMENT;
    const result = new Type(data.buffer.slice(data.byteOffset+cursor,data.byteOffset+end));
    cursor = end;
    return result;
}
const meshes = {};
for (let i=0; i<data.readUInt32LE(4); ++i) {
    const name = Buffer.from(take(Uint8Array,12)).toString().trim();
    const [n,m] = take(Uint32Array,2);
    meshes[name] = {n, pos:take(Float32Array,n*3), uv:take(Float32Array,n*2),
        color:take(Uint8Array,n*3), index:take(Uint32Array,m)};
}
if (cursor !== data.length || meshes.grip.n !== meshes.palm.n) throw Error('Invalid source model');

// Ratios refer to one seated figure with its desk and active wardrobe.
const share = {shirt:480,pencil:142,grip:345};
const deskBudget = {5000:590,15000:1900,50000:7700};
// The atlas gives each parametric patch its own padded rectangle. Sample
// closed forms by rings: a global error metric can erase eyes, soles or petals.
function patches({uv,n}) {
    const result=[];
    let start=0;
    for (let i=1;i<=n;i++) {
        const dy=Math.round(1024*(uv[2*i+1]-uv[2*i-1]));
        const dx=Math.round(1024*(uv[2*i]-uv[2*i-2]));
        if (i===n || dy<0 || dy>1 || (!dy && dx!==1)) {
            const rows=Math.round(1024*(uv[2*i-1]-uv[2*start+1]))+1;
            const cols=Math.ceil((i-start)/rows);
            // The first and last rows can each omit one collapsed pole.
            if (![0,1,2].includes(rows*cols-(i-start))) throw Error('Unexpected atlas layout');
            let offset=0;
            for(let j=start;j<i;j++) offset=Math.min(offset,Math.round(1024*(uv[j*2]-uv[start*2])));
            result.push({start,end:i,rows,cols,offset});
            start=i;
        }
    }
    return result;
}

function rings(mesh, patch, height, width, scale) {
    const {start,end,rows,cols,offset}=patch;
    const h=Math.min(rows-1,Math.round(height*scale));
    const w=Math.min(cols-1,Math.round(width*scale));
    const lookup=new Int32Array(rows*cols).fill(-1);
    for (let i=start;i<end;i++) {
        const x=Math.round(1024*(mesh.uv[i*2]-mesh.uv[start*2]))-offset;
        const y=Math.round(1024*(mesh.uv[i*2+1]-mesh.uv[start*2+1]));
        if(x>=cols || y>=rows) throw Error('Unexpected atlas coordinates');
        lookup[y*cols+x]=i;
    }
    const at=(j,i)=>{
        const y=Math.round(j*(rows-1)/h);
        const x=Math.round(i*(cols-1)/w);
        const id=lookup[y*cols+x];
        if(id!==-1) return id;
        // Triangles at a collapsed pole lack one vertex on the UV seam.
        if(y===0 || y===rows-1) return lookup[y*cols+Math.floor(cols/2)];
        throw Error('Non-rectangular patch');
    };
    const out=[];
    for(let y=0;y<h;y++) for(let x=0;x<w;x++){
        const a=at(y,x),b=at(y,x+1),c=at(y+1,x),d=at(y+1,x+1);
        if(y!==0 || end-start===rows*cols) out.push(a,b,c);
        if(y!==h-1 || end-start===rows*cols) out.push(b,d,c);
    }
    return out;
}

function structured(name, budget) {
    const mesh=meshes[name];
    const scale=({5000:1,15000:1.66,50000:2.96})[budget];
    const groups=patches(mesh);
    return groups.flatMap((p,i)=>{
        let size;
        switch(name) {
        case 'body':
            size=i===11 ? [10,16] : i===10 ? [4,8] :
                [[5,8],[3,8],[4,8],[1,4],[1,4]][i%5];
            break;
        case 'head':
            size=i===0 ? [14,18] : p.rows===41 ? [5,8] : [5,4];
            break;
        case 'blouse': case 'collar':
            size=p.rows===145 ? [16,4] : p.rows===25 ? [1,4] : [3,5];
            break;
        case 'hair':
            size=i<2 ? [6,8] : p.rows===17 ? [3,5] : [4,5];
            break;
        case 'buns': size=p.rows===25 ? [4,6] : [3,5]; break;
        case 'flower': size=[3,4]; break;
        case 'eyes': size=[4,7]; break;
        case 'neck': case 'arm': size=[4,8]; break;
        case 'book':
            if (i<6) {
                const step=budget===5000 ? [0,19,38] : [0,5,33,38];
                const ids=[];
                for(let y=1;y<step.length;y++) for(let x=1;x<step.length;x++){
                    const a=p.start+step[y-1]*39+step[x-1], b=a+step[x]-step[x-1];
                    const k=39*(step[y]-step[y-1]);
                    ids.push(a,b,a+k,b,b+k,a+k);
                }
                return ids;
            }
            return rings(mesh,p,1,Math.min(40,Math.round(12*scale)),1);
        }
        return rings(mesh,p,...size,scale);
    });
}

function targetFaces(name,budget) {
    return name === "desk" ? deskBudget[budget] : Math.floor(budget*(share[name] || 0)/5000);
}

function reduce(name, target, budget) {
    const {pos,index,n} = meshes[name];
    const lock = new Uint8Array(n);
    // The first complete ring defines the pencil tip in study.gd.
    if (name === 'pencil') lock.fill(1,0,25);
    const morph = name === 'grip';
    const attr = morph ? meshes.palm.pos : new Float32Array(n);
    const weights = morph ? [1,1,1] : [0];
    if (morph) {
        let best = 0, pad = 0;
        for (let i=0;i<n;i++) {
            const [x,y,z] = attr.subarray(3*i,3*i+3);
            const score = y/Math.hypot(x,y,z);
            if (score < best) {best=score; pad=i;}
        }
        lock[pad]=1;
        // Retain samples inside the cuff in both poses. The palm is stored
        // relative to PALM_CENTER, 0.361 units in front of CUFF.
        let last=-100;
        for(let i=0;i<n;i++){
            const z=pos[i*3+2]-.919;
            if(Math.abs(z)<.052 && Math.abs(attr[i*3+2]+.361)<.055 && i-last>80) {
                lock[i]=1;
                last=i;
            }
        }
    }
    const grid = !['desk','grip','pencil','shirt'].includes(name);
    const [out] = grid ? [structured(name,budget)] : opt.simplifyWithAttributes(index,pos,3,attr,weights.length,weights,lock,
        Math.min(index.length,target*3),1,['RegularizeLight']);
    if (out.some(i=>i<0 || i>=n)) throw Error('Invalid vertex in '+name);
    const ids = [...new Set(out)].sort((a,b)=>a-b);
    const map = new Uint32Array(n);
    ids.forEach((v,i)=>map[v]=i);
    return {ids,index:Uint32Array.from(out,i=>map[i])};
}

function pack(name, topology) {
    const {ids,index} = topology;
    const src = meshes[name];
    const hdr = Buffer.alloc(20,32);
    hdr.write(name);
    hdr.writeUInt32LE(ids.length,12);
    hdr.writeUInt32LE(index.length,16);
    const parts=[hdr];
    for (const [array,stride] of [[src.pos,3],[src.uv,2],[src.color,3]]) {
        const out = new array.constructor(ids.length*stride);
        ids.forEach((id,i)=>out.set(array.subarray(id*stride,(id+1)*stride),i*stride));
        parts.push(Buffer.from(out.buffer));
    }
    parts.push(Buffer.from(index.buffer,index.byteOffset,index.byteLength));
    return parts;
}

for (const budget of [50000,15000,5000]) {
    const parts=[header], counts={};
    let hand;
    for (const name of Object.keys(meshes)) {
        const topology = name === 'palm' ? hand : reduce(name,targetFaces(name,budget),budget);
        if (name === 'grip') hand=topology;
        parts.push(...pack(name,topology));
        counts[name]=topology.index.length/3;
    }
    const total=Object.values(counts).reduce((x,y)=>x+y)-counts.palm;
    const green=total-counts.buns-counts.flower-counts.blouse;
    const blue=total-counts.collar;
    if (Math.max(green,blue)>budget) throw Error('Triangle budget exceeded: '+budget);
    console.log(budget,counts,'green',green,'blue',blue);
    writeFileSync(new URL('../../generated/models/lod'+budget+'.bin',import.meta.url),Buffer.concat(parts));
}
