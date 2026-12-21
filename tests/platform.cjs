const fs=require('fs'),vm=require('vm'),assert=require('assert');
const src=fs.readFileSync(require('path').join(__dirname,'../index.html'),'utf8');
const slice=src.slice(src.indexOf('const digital='),src.indexOf('function platformView()'));
const ctx={console,shuffle:a=>a};vm.createContext(ctx);vm.runInContext(slice,ctx);
for(let g=1;g<=4;g++){
 const r=vm.runInContext('makeCourse('+g+')',ctx);assert.equal(r.objects.filter(x=>x.digital).length,4+g);
 for(let i=0;i<r.count;i++){
  const m=r.moving[i],base=r.ground[i].x;assert(m.baseY-16>=230&&m.baseY+16<=310);
  for(const phase of [0,1.5,3,4.5]){
   let t=phase;ctx.updateCourse(r,t);let p={x:m.x+m.w/2,y:390,vy:0,dir:1,checkpoint:base+42,support:r.ground[i],jumpHeld:false};
   for(let n=0;n<145;n++){t+=1/120;ctx.updateCourse(r,t);ctx.stepPlayer(p,r,{jump:n===0},1/120);if(p.support===m)break}
   assert.equal(p.support,m,'must land on moving platform grade '+g+' segment '+i);
   let x=p.x,initial=m.x;for(let n=0;n<30;n++){t+=1/120;ctx.updateCourse(r,t);ctx.stepPlayer(p,r,{},1/120)}
   assert(Math.abs((p.x-x)-(m.x-initial))<.001,'must ride actual platform');
  }
  let p={x:base+340,y:390,vy:0,support:r.ground[i],dir:1,checkpoint:base+42};
  for(let n=0;n<130;n++){ctx.stepPlayer(p,r,{right:true,jump:n===0},1/120);if(p.support===r.ground[i+1]||p.support===r.moving[i+1])break}
  assert(p.support===r.ground[i+1]||p.support===r.moving[i+1],'must clear pit '+i);
 }
 console.log('grade',g,'moving platforms, carrying player, gaps, item count: OK');
}
