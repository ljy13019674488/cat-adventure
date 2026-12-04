import * as T from 'three';
import {BASE,TOP,EAVE,DARK,SIDE,INNER,ROOF,outer} from './rules.js';
const v=(x,y,z)=>new T.Vector3(x,y,z),up=v(0,1,0),tan=Math.tan(Math.PI/8);
class Builder{
 constructor(){this.data=Array.from({length:6},()=>[]);}
 tri(a,b,c,m){this.data[m].push(...a,...b,...c);}
 quad(a,b,c,d,m){this.tri(a,b,c,m);this.tri(a,c,d,m);}
 beam(a,b,w,d,m=0){a=v(...a);b=v(...b);const axis=b.clone().sub(a).normalize(),x=axis.clone().cross(Math.abs(axis.y)<.95?up:v(0,0,1)).normalize(),z=axis.clone().cross(x).normalize(),ps=[[-w/2,-d/2],[w/2,-d/2],[w/2,d/2],[-w/2,d/2]].map(([u,t])=>x.clone().multiplyScalar(u).addScaledVector(z,t));
 for(let i=0;i<4;i++){const p=ps[i],q=ps[(i+1)%4];this.quad(a.clone().add(p),b.clone().add(p),b.clone().add(q),a.clone().add(q),m);}this.quad(...ps.map(p=>a.clone().add(p)).reverse(),m);this.quad(...ps.map(p=>b.clone().add(p)),m);}
 box(p,s,m=0){this.beam([p[0],p[1]-s[1]/2,p[2]],[p[0],p[1]+s[1]/2,p[2]],s[0],s[2],m);}
 cylinder(a,b,r,m=0,sides=10,scale=1){a=v(...a);b=v(...b);const axis=b.clone().sub(a).normalize(),x=axis.clone().cross(Math.abs(axis.y)<.95?up:v(0,0,1)).normalize(),z=axis.clone().cross(x).normalize();
 for(let i=0;i<sides;i++){const p=x.clone().multiplyScalar(Math.cos(i*2*Math.PI/sides)*r).addScaledVector(z,Math.sin(i*2*Math.PI/sides)*r),q=x.clone().multiplyScalar(Math.cos((i+1)*2*Math.PI/sides)*r).addScaledVector(z,Math.sin((i+1)*2*Math.PI/sides)*r);this.quad(a.clone().add(p),b.clone().add(p.clone().multiplyScalar(scale)),b.clone().add(q.clone().multiplyScalar(scale)),a.clone().add(q),m);this.tri(a,a.clone().add(q),a.clone().add(p),m);this.tri(b,b.clone().add(p.clone().multiplyScalar(scale)),b.clone().add(q.clone().multiplyScalar(scale)),m);}}
 roofPoint(t,u,out,inside,y,rise){const ap=out+(inside-out)*t;return [u*ap*tan,y+rise*t**1.55+.65*Math.abs(u)**5*(1-t)**2,ap];}
 roof(out,inside,y,rise){const p=(t,u)=>this.roofPoint(t,u,out,inside,y,rise);
 for(let i=0;i<12;i++)for(let j=0;j<18;j++)this.quad(p(i/12,-1+j/9),p((i+1)/12,-1+j/9),p((i+1)/12,-1+(j+1)/9),p(i/12,-1+(j+1)/9),j%3?2:3);
 for(let j=0;j<25;j++)for(let i=0;i<8;i++){const a=p(i/8,-1+j/12),b=p((i+1)/8,-1+j/12);a[1]+=.08;b[1]+=.08;this.cylinder(a,b,.065,3,5);if(j%3===0){a[1]-=.3;b[1]-=.3;this.cylinder(a,b,.105,1,5);}}
 for(const u of [-1,1])for(let i=0;i<12;i++){const a=p(i/12,u),b=p((i+1)/12,u);a[1]+=.15;b[1]+=.15;this.cylinder(a,b,.16,3,6);}
 this.beam(p(0,-1),p(0,1),.25,.3,1);}
 bracket(x,z,y,scale=1){for(let tier=0;tier<4;tier++){const cy=y+tier*.37*scale,cz=z+tier*.4*scale,half=(.66+tier*.2)*scale;this.box([x,cy,cz],[.66*scale,.32*scale,.66*scale],1);this.beam([x-half,cy+.27*scale,cz],[x+half,cy+.27*scale,cz],.25*scale,.35*scale);this.beam([x,cy+.29*scale,cz-.42*scale],[x,cy+.29*scale,cz+.78*scale],.3*scale,.3*scale,1);for(const sign of [-1,1])this.box([x+half*sign,cy+.47*scale,cz],[.36*scale,.22*scale,.36*scale],1);}}
 geometries(){return this.data.map(a=>{if(!a.length)return null;const g=new T.BufferGeometry();g.setAttribute('position',new T.Float32BufferAttribute(a,3));g.computeVertexNormals();return g;});}
}
const mats=['#8e522c','#c5985c','#485e5a','#687d70','#97998a','#c39a54'].map(c=>new T.MeshStandardMaterial({color:c,roughness:.86,side:T.DoubleSide}));
const cache=new Map();
export function anchor(l,k,s){if(k===5)return v(0,61.7,0);let y=[BASE[l]+2,TOP[l]-.55,TOP[l]+.6,EAVE[l]+.4,DARK[Math.min(l,3)]+.5][k],r=(outer(l)+INNER[l])*.5;if(k===3)r=ROOF[l]-1;const a=s*Math.PI/4;return v(Math.sin(a)*r,y,Math.cos(a)*r);}
export function module(l,k,ghost=false){const id=l+':'+k;if(!cache.has(id)){
 const b=new Builder();if(k===5){b.cylinder([0,61.3,0],[0,63,0],1,2,16,.55);b.cylinder([0,62,0],[0,67.3,0],.16,1,12,.2);for(let i=0;i<7;i++)b.cylinder([0,62.8+i*.46,0],[0,62.98+i*.46,0],.85-i*.085,1,16,.72);}
 else{const o=outer(l),inner=INNER[l],side=SIDE[l],base=BASE[l],top=TOP[l],xs=[-side/2,-side/6,side/6];
 if(k===0){for(const x of xs){b.cylinder([x,base,o],[x,base+.32,o],.48,4,10);b.cylinder([x,base+.2,o],[x,top,o],.32,0,10,.9);b.box([x,top+.18,o],[.22,.38,.25],1);}b.cylinder([-inner*tan,base,inner],[-inner*tan,top,inner],.36,0,10,.94);if(l===0)for(const x of [-17*tan,0])b.cylinder([x,base,17],[x,9.45,17],.27,0,10,.92);}
 if(k===1){for(const [z,h]of [[o,side/2],[inner,inner*tan]]){b.beam([-h,top-.5,z],[h,top-.5,z],.45,.62);b.beam([-h,top-1.22,z],[h,top-1.22,z],.27,.32,1);}b.beam([-side/2,top-.45,o],[-inner*tan,top-.45,inner],.45,.65,1);if(l===0)b.beam([-17*tan,9.3,17],[17*tan,9.3,17],.35,.45);if(l>0){for(let i=0;i<11;i++){let x=-side/2+side*i/10;b.beam([x,base+.1,o+.42],[x,base+1.04,o+.42],.12,.12,1);}b.beam([-side/2,base+1.04,o+.42],[side/2,base+1.04,o+.42],.16,.18);}}
 if(k===2){for(const x of xs)b.bracket(x,o,top,(EAVE[l]-top)/1.65);b.bracket(-inner*tan,inner,top,.85);if(l===0)for(const x of [-17*tan,0])b.bracket(x,17,9.4,.7);}
 if(k===3){b.roof(ROOF[l],l<4?outer(l+1)-.15:.65,EAVE[l],[3.6,3.8,3.4,3,5.8][l]);if(l===0)b.roof(18.6,o-.15,10.65,3.6);}
 if(k===4){let y=DARK[l],upper=BASE[l+1];for(const z of [o,inner]){let h=z*tan;b.beam([-h,y,z],[h,y,z],.43,.5);b.beam([-h,upper-.25,z],[h,upper-.25,z],.43,.5,1);for(const x of [-h,0])b.cylinder([x,y,z],[x,upper,z],.25);b.beam([-h,y+.1,z],[-.2,upper-.35,z],.23,.26,1);b.beam([.2,upper-.35,z],[h,y+.1,z],.23,.26,1);}b.beam([-side/2,upper-.2,o],[-inner*tan,upper-.2,inner],.35,.42);}}
 cache.set(id,b.geometries());}
 const group=new T.Group();cache.get(id).forEach((g,i)=>{if(!g)return;const m=new T.Mesh(g,ghost?ghostMat:mats[i]);m.castShadow=!ghost;m.receiveShadow=true;group.add(m);});return group;
}
export const ghostMat=new T.MeshBasicMaterial({color:'#f0cf8d',wireframe:true,transparent:true,opacity:.26,depthWrite:false});
export function foundation(){const b=new Builder();for(let i=0;i<4;i++)b.cylinder([0,i*1.1,0],[0,(i+1)*1.1,0],23.4-i*.8,4,8);const g=new T.Group();b.geometries().forEach((geo,i)=>{if(geo){const m=new T.Mesh(geo,mats[i]);m.receiveShadow=true;g.add(m);}});return g;}
