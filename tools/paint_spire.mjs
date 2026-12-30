// The painted route behind the climb: six floating islands under the moon. Regenerate with Node 22+ from any directory.
// The islands stand where Painting.PLACES says. Change both or none.
import { deflateSync, crc32 } from "node:zlib";
import { writeFileSync } from "node:fs";

let w=352, h=240, pixels=Buffer.alloc((1+w*4)*h);
let seed=7391;
const rnd=()=> (seed=(Math.imul(1664525,seed)+1013904223)>>>0)/4294967296;
function save(name) {
  function chunk(id,data) {
    const bytes=Buffer.concat([Buffer.from(id),data]), out=Buffer.alloc(bytes.length+8);
    out.writeUInt32BE(data.length); bytes.copy(out,4); out.writeUInt32BE(crc32(bytes),out.length-4);
    return out;
  }
  const header=Buffer.alloc(13);
  header.writeUInt32BE(w); header.writeUInt32BE(h,4); header.set([8,6],8);
  writeFileSync(new URL("../ui/"+name+".png",import.meta.url),Buffer.concat([
    Buffer.from([137,80,78,71,13,10,26,10]),chunk("IHDR",header),chunk("IDAT",deflateSync(pixels)),chunk("IEND",Buffer.alloc(0))]));
}
const dot=(x,y,c)=>{
  x=Math.round(x); y=Math.round(y);
  if(x>=0&&x<w&&y>=0&&y<h) pixels.writeUInt32BE(parseInt(c+"ff",16),(1+w*4)*y+1+x*4);
};
function box(x,y,a,b,c) {for(let j=0;j<b;j++)for(let i=0;i<a;i++)dot(x+i,y+j,c);}
function line(x,y,u,v,c) {
  let steps=Math.max(Math.abs(u-x),Math.abs(v-y),1);
  for(let i=0;i<=steps;i++)dot(x+(u-x)*i/steps,y+(v-y)*i/steps,c);
}
function poly(c,...points) {
  for(let y=0;y<h;y++) {
    const xs=[];
    for(let j=0;j<points.length;j+=2) {
      const a=points[j],b=points[j+1],e=points[(j+2)%points.length],f=points[(j+3)%points.length];
      if((y>=b)!=(y>=f))xs.push(a+(e-a)*(y-b)/(f-b));
    }
    xs.sort((a,b)=>a-b);
    for(let i=0;i<xs.length;i+=2)for(let x=Math.ceil(xs[i]);x<xs[i+1];x++)dot(x,y,c);
  }
}
function ring(x,y,rx,ry,c,angle=0){
  for(let i=0;i<300;i++){
    let a=rx*Math.cos(i*0.021),b=ry*Math.sin(i*0.021);
    dot(x+a*Math.cos(angle)-b*Math.sin(angle),y+a*Math.sin(angle)+b*Math.cos(angle),c);
  }
}
function disc(x,y,r,c){
  for(let i=-r;i<=r;i++)for(let j=-r;j<=r;j++)if(i*i+j*j<=r*r)dot(x+i,y+j,c);
}
const ink="130f25", shade="2b2038", mid="48344a", face="725368", brass="bb734d", gold="ffc768", light="fff4ae";
function pine(x,y,n,c) {
  line(x,y-n,x,y,c);
  for(let i=2;i<n;i++) {
    let wide=Math.floor(i*0.29*(i%3===0?0.6:1));
    line(x-wide,y-n+i,x+wide,y-n+i,c);
  }
}
const twilight=["161235","1e1b48","29255e","352e78","514592","7654a0","a563a1","d97397","f58e89","ffad85","ffd08a"];
for(let y=0;y<h;y++)for(let x=0;x<w;x++){
  const t=(y+5*Math.sin(x/68)+((x+y)%2)*2)/20;
  dot(x,y,twilight[Math.max(0,Math.min(10,Math.floor(t)))]);
}
for(let i=0;i<310;i++){
  let x=rnd()*w,y=rnd()*145;
  dot(x,y,["a29fe4","b677cb","ffe4ce"][i%3]);
  if(i%14===0){line(x,y-2,x,y+2,"c395d4");line(x-1,y,x+1,y,"fff0c0");}
}
const moon="ffd9ac";
for(let r=38;r<46;r+=5)ring(78,59,r,r,"a28bd9");
for(let r=0;r<2;r++)ring(78,59,67+r,8,"e3a1c1",-0.38);
disc(78,59,34,"eea4c4");disc(78,59,32,moon);disc(86,52,26,"fdefcf");
for(let i=0;i<86;i++){
  let x=rnd()*400-28,y=42+rnd()*151;
  const c=twilight[Math.min(10,Math.floor(y/20)+1)];
  box(x,y,11+rnd()*41,1+rnd()*2,c);
  box(x+2,y-2,3+rnd()*25,3,c);
  box(x+8,y-4,4+rnd()*8,4,c);
  if(i%2)box(x+6,y+4,2+rnd()*28,1,c);
}
for(let i=0;i<3;i++){
  const col=["8961a2","514584","30305c"][i], hi=["be79ab","9663a2","614e92"][i];
  let x=-34;
  while(x<w){
    let t=120+35*i+rnd()*45+20*Math.sin(x*0.03);
    poly(col,x-65,240,x-9,t+3,x,t-6,x+44,240);
    poly(hi,x-42,t+60,x-9,t+3,x,t-6,x-14,t+36,x-13,t+19);
    x+=12+rnd()*48;
  }
}
for(let i=0;i<70;i++){
  const x=rnd()*w,y=220-28*Math.cos(x/58)+rnd()*8;
  line(x,y,x,h,ink);
  pine(x,243,6+Math.floor(rnd()*29+16*Math.cos(x/58)),ink);
}
const route=[[216,213],[92,181],[212,149],[100,116],[222,84],[160,47]], last=route.length-1;
for(let i=0;i<last;i++){
  const [x,y]=route[i],[u,v]=route[i+1];
  for(let j=0;j<26;j++){
    const t=j/26, px=x+(u-x)*t, py=y+(v-y)*t+6*Math.sin(t*Math.PI);
    box(px-2,py,6,3,shade);box(px-2,py,6,1,"e3a075");
    if(j%4===1)box(px-1,py-4,2,2,light);
  }
}
for(const [i,[x,y]] of route.entries()){
  const size=i===last?46:32;
  for(let a=-size;a<=size;a++){
    let b=Math.round(6+Math.cos(6*a/size)*2+17*(1-Math.abs(a)/size)+rnd()*6);
    line(x+a,y,x+a,y+b,ink);
    line(x+a,y,x+a,y+b*0.55,a%10<5?mid:shade);
    line(x+a,y,x+a,y+b*0.27,a%5===0?brass:face);
    box(x+a,y-1-rnd()*2,1,3,i===last?brass:"338d86");
    if(rnd()<0.3)dot(x+a,y-3,i===last?gold:"afe895");
  }
  box(x-size+2,y,2*size-4,1,i===last?gold:"74d6bc");
  if(i<last){
    for(let k=0;k<8;k++){
      let a=(k%2?1:-1)*(13+rnd()*17);
      pine(x+a,y-1,6+Math.floor(rnd()*14),k%3===0?"284459":ink);
    }
    const stream=x+(i%2?23:-23);
    for(let j=0;j<5;j++)line(stream+j,y,stream+j,y+10+rnd()*22,j%2?"73cacd":"3a9ebb");
    for(let j=0;j<12;j++)dot(stream+rnd()*6,y+17+rnd()*20,"a1f8ea");
  }
  const towers=i===last?7:3;
  for(let j=0;j<towers;j++){
    const a=j-(towers-1)/2,cx=x+a*9,top=y-(i===last?34:17)+5*Math.abs(a);
    box(cx-5,top,11,y-top,shade);box(cx-5,top,3,y-top,face);
    poly(ink,cx-7,top,cx,top-11,cx+7,top);
    line(cx-7,top,cx,top-11,gold);box(cx-5,top,11,1,brass);
    for(let n=top+3;n<y-3;n+=6)box(cx-1,n,2,3,light);
  }
}
save("spire");
