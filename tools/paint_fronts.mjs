// Original campaign miniatures. Regenerate with Node 22+ from any directory.
import { deflateSync, crc32 } from "node:zlib";
import { writeFileSync } from "node:fs";

let w=180, h=64, pixels=Buffer.alloc((1+w*4)*h);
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
const ink="130f25", shade="2b2038", mid="48344a", face="725368", brass="bb734d", gold="ffc768", light="fff4ae", rose="f32685", gem="ffabd9";
const palettes=[
  ["753757","ad4c55","ea6950","ff9b58","ffcc7b","ffdf96","d35749","91384c","532039","2c172e"],
  ["17445d","1d6b7e","2b9590","5bbdab","9ddca2","ebeca4","479591","236275","173a50","102232"],
  ["313770","514a98","7971cd","a295dc","e1b5e4","f2e6ff","808aca","545b9d","37366b","211d43"]
];
function sky(k,p){
  for(let y=0;y<h;y++)for(let x=0;x<w;x++){
    const t=(y+Math.sin(x/35)*2+((x+y)%2)*1.7)/8;
    dot(x,y,p[Math.max(0,Math.min(5,Math.floor(t)))]);
  }
  const sun=[55,122,62][k];
  disc(sun,24,15,p[4]); disc(sun,24,12,k===2?"fbefff":light); ring(sun,24,17,17,p[4]);
  for(let i=0;i<38;i++){
    let x=rnd()*w,y=7+rnd()*30;
    box(x,y,2+22*rnd(),1,p[Math.min(5,Math.floor(y/8)+1)]);
    if(i%2)box(x+4,y-1,6*rnd(),1,p[Math.min(5,Math.floor(y/8)+1)]);
  }
  for(let layer=0;layer<3;layer++){
    let y=29+layer*8;
    for(let x=-6;x<w;x++){
      const slope=5*Math.sin(x/7+layer*3)+6*Math.sin(x/17+2*layer)+2*Math.sin(x/3);
      let top=y+Math.floor(slope)+rnd()*2;
      if(k===0)top=y+Math.floor(slope/6)*7;
      line(x,top,x,h,p[6+layer]);
      if(k==2&&layer<2)line(x,top,x,top+1+Math.max(0,-slope*0.5),p[layer+4]);
      if(k==0&&rnd()<0.12)line(x,top,x,top+7,p[6+Math.max(0,layer-1)]);
      if(k===1&&layer===1&&rnd()>.5) pine(x,top+3,3+Math.floor(rnd()*8),p[7]);
    }
  }
  if(k===1)for(let y=45;y<h;y++){
    const x=55+Math.sin(y/4)*11;
    box(x,y,(y-43)*2,1,p[3]);
    box(x+rnd()*(y-43),y,rnd()*12,1,light);
  }
  for(let i=0;i<70;i++)dot(rnd()*w,rnd()*44,i%2?light:p[4]);
}
function pine(x,y,n,c) {
  line(x,y-n,x,y,c);
  for(let i=2;i<n;i++) {
    let wide=Math.floor(i*0.29*(i%3===0?0.6:1));
    line(x-wide,y-n+i,x+wide,y-n+i,c);
  }
}
function stone(x,y,a,b) {
  box(x,y,a,b,ink); box(x+1,y+1,a-2,b-2,shade);
  box(x+1,y+1,a*0.28,b-3,mid); box(x+1,y,a-2,1,brass);
  box(x+1,y+1,a-2,1,face);box(x,y+1,1,b-3,face);
  for(let i=0;i<6;i++)dot(x+1+rnd()*(a-3),y+2+rnd()*(b-4),ink);
}
function jewel(x,y,r) {
  for(const [n,c] of [[r+2,ink],[r+1,brass],[r,rose],[r*0.45,gem]])
    poly(c,x,y-n,x+n,y,x,y+n,x-n,y);
  dot(x,y,light);
}
function bastion() {
  for(let i=0;i<5;i++) {
    let x=62+i*12;
    stone(x+2,15,8,10); box(x+3,15,6,2,rose);box(x+4,14,4,1,gem);
    for(let j=0;j<10;j++)dot(x+5+Math.sin(j)*2,13-rnd()*8,j%2?gold:rose);
    stone(x,23,13,31);box(x+1,23,11,3,gold);box(x+1,25,10,2,brass);
    box(x+2,31,9,4,ink);box(x+3,32,7,2,rose);box(x+4,32,4,1,gem);
    if(i===1||i===3){stone(x+1,40,12,12);box(x+2,42,10,6,brass);box(x+2,42,10,1,gold);box(x+4,44,6,3,ink);}
  }
  for(let x of [53,119]){stone(x,36,11,19);box(x,40,11,2,brass);box(x+2,45,6,3,rose);}
  stone(81,17,21,10);box(83,18,17,2,gold);jewel(91,32,5);
  box(62,53,60,5,ink);
}
function trilith() {
  for(let s of [-1,1]){
    const x=90+14*s;
    stone(x-8,21,16,37);
    for(let j=0;j<3;j++){
      stone(x-10,25+9*j,20,8);
      line(x-5,27+9*j,x,31+9*j,rose);line(x,31+9*j,x+5,27+9*j,rose);
    }
    stone(90+s*30-6,21,12,14);
    stone(90+s*31-8,32,16,15);
    box(90+s*31-5,42,10,2,rose);
    stone(x-3,7,5,15);box(x-2,8,1,8,rose);
    stone(x-9,49,18,8);
  }
  stone(65,17,51,12);
  for(let j=0;j<5;j++)stone(64+11*j,15,10,7);
  box(72,24,36,2,rose);box(83,23,14,1,gem);stone(82,17,17,17);jewel(90,25,6);
  for(let j=0;j<6;j++)dot(87+rnd()*7,34+rnd()*10,rose);
}
function orrery(){
  for(let s of [-1,1]){
    for(let j=5;j>=0;j--){
      const x=90+s*(14+j*6),y=35-j*3;
      poly(ink,x,y,x+18*s,y-15,x+13*s,y+3,x+2*s,y+8);
      poly(mid,x+s,y,x+16*s,y-12,x+7*s,y+2,x+2*s,y+4);
      line(x,y,x+16*s,y-13,gold);line(x+s,y+3,x+9*s,y-5,brass);
    }
    line(90+s*14,39,90+s*51,20,gold);line(90+s*15,40,90+s*51,21,brass);
    jewel(90+s*32,32,3);
    poly(ink,90+s*8,37,90+s*17,40,90+s*12,51);
    line(90+s*12,43,90+s*12,50,rose);
  }
  for(const [r,t] of [[21,0],[17,0],[12,0.72],[10,-0.65]]){
    let ry=t===0?r:20;
    ring(90,30,r+1,ry+1,ink,t);ring(90,30,r,ry,gold,t);ring(90,30,r-1,ry-1,shade,t);
  }
  for(let i=0;i<8;i++)disc(90+21*Math.cos(i*Math.PI/4),30+21*Math.sin(i*Math.PI/4),1,light);
  jewel(90,30,7);jewel(90,51,2);
}
for(let k=0;k<3;k++){
  const p=palettes[k];sky(k,p); [bastion,trilith,orrery][k]();
  for(let x=0;x<w;x++){
    const y=Math.round(60-9*Math.pow(Math.abs(90-x)/90,2)+1.7*Math.sin(x/7)-rnd()*2);
    line(x,y,x,h,p[9]);
    if(k&&Math.abs(x-90)>60&&rnd()<0.27)pine(x,y+3,5+Math.floor(rnd()*20),p[9]);
    if(!k&&Math.abs(x-90)>60&&rnd()<0.12)box(x,y-rnd()*13,4,16,p[9]);
  }
  for(let i=0;i<40;i++)dot(rnd()*w,51+rnd()*13,i%3?brass:gold);
  save(["bastion","trilith","orrery"][k]);
}

// The painted route. The numbered seals and the selected room are live controls.
w=352; h=240; pixels=Buffer.alloc((1+w*4)*h);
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
const route=[[84,211],[212,171],[116,130],[222,89],[162,47]];
for(let i=0;i<4;i++){
  const [x,y]=route[i],[u,v]=route[i+1];
  for(let j=0;j<26;j++){
    const t=j/26, px=x+(u-x)*t, py=y+(v-y)*t+6*Math.sin(t*Math.PI);
    box(px-2,py,6,3,shade);box(px-2,py,6,1,"e3a075");
    if(j%4===1)box(px-1,py-4,2,2,light);
  }
}
for(const [i,[x,y]] of route.entries()){
  const size=i===4?46:36;
  for(let a=-size;a<=size;a++){
    let b=Math.round(6+Math.cos(6*a/size)*2+17*(1-Math.abs(a)/size)+rnd()*6);
    line(x+a,y,x+a,y+b,ink);
    line(x+a,y,x+a,y+b*0.55,a%10<5?mid:shade);
    line(x+a,y,x+a,y+b*0.27,a%5===0?brass:face);
    box(x+a,y-1-rnd()*2,1,3,i===4?brass:"338d86");
    if(rnd()<0.3)dot(x+a,y-3,i===4?gold:"afe895");
  }
  box(x-size+2,y,2*size-4,1,i===4?gold:"74d6bc");
  if(i<4){
    for(let k=0;k<8;k++){
      let a=(k%2?1:-1)*(13+rnd()*20);
      pine(x+a,y-1,6+Math.floor(rnd()*19),k%3===0?"284459":ink);
    }
    const stream=x+(i%2?23:-23);
    for(let j=0;j<5;j++)line(stream+j,y,stream+j,y+10+rnd()*22,j%2?"73cacd":"3a9ebb");
    for(let j=0;j<12;j++)dot(stream+rnd()*6,y+17+rnd()*20,"a1f8ea");
  }
  const towers=i===4?7:3;
  for(let j=0;j<towers;j++){
    const a=j-(towers-1)/2,cx=x+a*9,top=y-(i===4?34:17)+5*Math.abs(a);
    box(cx-5,top,11,y-top,shade);box(cx-5,top,3,y-top,face);
    poly(ink,cx-7,top,cx,top-11,cx+7,top);
    line(cx-7,top,cx,top-11,gold);box(cx-5,top,11,1,brass);
    for(let n=top+3;n<y-3;n+=6)box(cx-1,n,2,3,light);
  }
}
save("spire");
