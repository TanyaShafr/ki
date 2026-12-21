const fs=require('fs'),vm=require('vm'),assert=require('assert');
let h=fs.readFileSync(require('path').join(__dirname,'../index.html'),'utf8'),a=h.indexOf("const words=[['ЭКРАН'"),b=h.indexOf('function crossword(){',a),ctx={};vm.createContext(ctx);vm.runInContext(h.slice(a,b),ctx)
for(let g=0;g<4;g++){const {grid,entries}=vm.runInContext('crosswordLayout(words['+g+'])',ctx);
 const occupied=new Map();for(const e of entries){assert.equal(e.cells.length,e.w.length);for(let i=0;i<e.cells.length;i++){const k=e.cells[i],prev=occupied.get(k)||[];assert.equal(grid.get(k).ch,e.w[i]);assert(!prev.some(p=>p.dx===e.dx));occupied.set(k,[...prev,e])}assert(!grid.has((e.x-e.dx)+','+(e.y-e.dy)));assert(!grid.has((e.x+e.dx*e.w.length)+','+(e.y+e.dy*e.w.length)))}
 for(let e of entries)assert(e.cells.some(k=>occupied.get(k).length===2));
 let coords=[...grid.keys()].map(k=>k.split(',').map(Number)),xs=coords.map(c=>c[0]),ys=coords.map(c=>c[1]);assert(Math.max(...xs)-Math.min(...xs)<15);assert(Math.max(...ys)-Math.min(...ys)<15);
 console.log('grade',g+1,entries.map(e=>e.w).join(', '), 'valid grid',grid.size,'cells');}
