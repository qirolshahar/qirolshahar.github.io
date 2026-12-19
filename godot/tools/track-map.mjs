// Tileable 4K macro/micro surface map. Keep the desktop asset reproducible
// without shipping a binary in the web install or requiring a native codec.
import fs from 'node:fs';
import {deflateSync, crc32} from 'node:zlib';

function chunk(id, data) {
  const b = Buffer.alloc(data.length + 12);
  b.writeUInt32BE(data.length);
  b.write(id,4);
  data.copy(b,8);
  b.writeUInt32BE(crc32(b.subarray(4,-4)),b.length-4);
  return b;
}
export function trackMap(dir) {
  const size = 4096, dst = dir + '/track_grain.png';
  fs.mkdirSync(dir,{recursive:true});
  let seed = 341643;
  const rand = () => (seed = (Math.imul(1664525,seed) + 1013904223) >>> 0) / 4294967296;
  const field = new Float32Array(size * size);
  const ease = n => n*n*(3-2*n);
  // Continuous seams across the entire mip chain, coarse damp patches to fine sand.
  for (const [n, weight] of [[8,81],[16,62],[32,55],[64,37],[128,24],[256,19],[512,15],[1024,13]]) {
    const grid = Float32Array.from({length:n*n},()=>weight*(rand()-0.5));
    const stride = size / n;
    const w = Float32Array.from({length:stride},(_,i)=>ease(i/stride));
    for(let y=0;y<size;y++){
      const row = Math.floor(y/stride), t=w[y%stride];
      const row0=row*n, row1=((row+1)%n)*n;
      for(let x=0;x<n;x++){
        const next=(x+1)%n;
        const a=grid[row0+x]*(1-t)+grid[row1+x]*t;
        const b=grid[row0+next]*(1-t)+grid[row1+next]*t;
        const j=y*size+x*stride;
        for(let k=0;k<stride;k++) field[j+k]+=a+(b-a)*w[k];
      }
    }
  }
  const scan=Buffer.alloc(size*(size+1));
  for(let i=0;i<field.length;i++){
    const grit=(rand()+rand()-1)*35, pit=rand()<0.025?-52:0;
    scan[i+1+Math.floor(i/size)] = Math.max(0,Math.min(255,131+field[i]+grit+pit));
  }
  const head=Buffer.alloc(13);
  head.writeUInt32BE(size);head.writeUInt32BE(size,4);head[8]=8;
  fs.writeFileSync(dst,Buffer.concat([Buffer.from('89504e470d0a1a0a','hex'),chunk('IHDR',head),
    chunk('IDAT',deflateSync(scan,{level:1})),chunk('IEND',Buffer.alloc(0))]));
}
