export const NAMES=['柱架','联枋','铺作','屋盖','暗层','塔刹'];
export const DESCRIPTIONS=['先立内外两圈柱，给梁枋留下支点。','联枋连接两侧柱架，两端都有柱才能落下。','铺作层层出挑，将屋盖的重量传给柱头。','相邻铺作承托出檐，八面合围成一圈屋盖。','暗层连接上下明层，闭合后才能继续向上营造。','五明四暗齐备，安放塔刹，合塔封顶。'];
export const BASE=[4.4,19.8,30.6,40.4,49.6], TOP=[14.2,23.1,33.8,43.5,52.9], EAVE=[15.7,26.1,36.7,46.4,55.9], DARK=[17.9,28.8,38.6,47.8], SIDE=[9.553,9.148,8.8,8.439,8.004], INNER=[6.05,5.8,5.55,5.3,5.05], ROOF=[15.6,14.6,13.8,13,12.3];
export const outer=l=>SIDE[l]/(2*Math.tan(Math.PI/8));
export const key=(l,k,s)=>`${l}:${k}:${s}`;
const clone=x=>JSON.parse(JSON.stringify(x));
export class Game {
 constructor(seed=24681357){this.state={version:1,seed,placed:{},score:0,stock:42,combo:0,boost:0,stamps:0,stampArmed:false,rerolls:2,cards:[],selected:0,angle:0,rotated:false,boons:0,mode:'play',free:false,moves:0};this.history=[];this.deal();}
 random(){let x=this.state.seed|0;x^=x<<13;x^=x>>>17;x^=x<<5;this.state.seed=x>>>0;return (x>>>0)/4294967296;}
 has(l,k,s){return !!this.state.placed[key(l,k,(s+8)%8)];}
 count(l,k){return Array.from({length:k===5?1:8},(_,s)=>this.has(l,k,s)).filter(Boolean).length;}
 level(){for(let l=0;l<5;l++)for(let k=0;k<(l===4?4:5);k++)if(this.count(l,k)<8)return l;return 5;}
 reason(l,k,s,angle=s){
  if(!Number.isInteger(l)||!Number.isInteger(k)||!Number.isInteger(s)||l<0||l>5||s<0||s>7||k<0||k>5||(l===5?(k!==5||s!==0):k>=(l===4?4:5)))return '接口无效';
  if(this.has(l,k,s))return '这里已经接好了，换一个空接口';
  if(l!==this.level())return '先完成下方这一层的连接';
  if(k!==5&&((angle%8)+8)%8!==s)return '榫向未对齐，转到接口所示的方向再落榫';
  if(k===1&&(!this.has(l,0,s)||!this.has(l,0,s+1)))return '联枋两端都需要柱架';
  if(k===2&&(!this.has(l,1,s)||!this.has(l,1,s-1)))return '先接好柱头两侧的联枋';
  if(k===3&&(!this.has(l,2,s)||!this.has(l,2,s+1)))return '出檐需要相邻两处铺作承托';
  if(k===4&&this.count(l,3)<8)return '先让八面屋盖合围，再接暗层';
  return '';
 }
 legal(k){const l=this.level();return Array.from({length:k===5?1:8},(_,s)=>s).filter(s=>!this.reason(l,k,s));}
 available(){return NAMES.map((_,k)=>k).filter(k=>this.legal(k).length);}
 deal(){const kinds=this.available();if(!kinds.length){this.state.cards=[];return;}this.state.cards=Array.from({length:3},(_,i)=>({kind:i<2?kinds[Math.floor(this.random()*kinds.length)]:(this.level()===5?5:Math.floor(this.random()*(this.level()===4?4:5))),angle:Math.floor(this.random()*8)}));this.select(0);}
 select(i){if(!this.state.cards[i])return;this.state.selected=i;this.state.angle=this.state.cards[i].angle;this.state.rotated=false;}
 rotate(d){this.state.angle=(this.state.angle+d+8)%8;this.state.rotated=true;}
 checkpoint(){this.history.push(clone(this.state));if(this.history.length>220)this.history.shift();}
 place(s){
  const a=this.state,c=a.cards[a.selected];if(a.mode!=='play'||!c)return {error:'先完成当前选择'};
  const l=this.level(), k=c.kind,reason=this.reason(l,k,s,a.angle);if(reason)return {error:reason};
  if(a.stock<=0&&!a.free){a.mode='stalled';return {error:'木料用完了，可以继续自由营造'};}
  this.checkpoint();const before=this.count(l,k);let gain=[80,110,140,160,180,1000][k],labels=[];
  const opposite=k!==5&&this.has(l,k,s+4),neighbor=k!==5&&(this.has(l,k,s+1)||this.has(l,k,s-1));
  a.combo=neighbor?Math.min(a.combo+1,6):0;
  if(opposite){gain+=Math.round(gain*.5*(1+a.boost));labels.push('对角配平');}
  if(neighbor){gain+=Math.round([80,110,140,160,180,1000][k]*.25*(1+a.boost)*(1+a.combo*.25));labels.push('相邻成势');}
  if(!a.rotated){gain+=20;labels.push('一次对准');}
  a.placed[key(l,k,s)]={l,k,s,manual:true};a.stock--;a.moves++;
  let added=[s];if(a.stampArmed&&a.stamps>0&&k!==5){a.stamps--;a.stampArmed=false;for(const t of [(s+4)%8,(s+1)%8,(s+7)%8])if(!this.reason(l,k,t)){a.placed[key(l,k,t)]={l,k,s:t,manual:false};added.push(t);}}
  let closed=k!==5&&before<8&&this.count(l,k)===8;
  if(closed){gain+=400;a.stock+=6;a.boons++;labels.push('八角合箍');}
  a.score+=gain;
  if(this.level()>l&&l<4){a.stock+=16;a.rerolls=2;labels.push('晋升明层');}
  if(k===5){a.mode='won';labels.push('合塔封顶');}
  else if(a.boons)a.mode='boon';else if(a.stock<=0&&!a.free)a.mode='stalled';
  this.deal();return {l,k,added,gain,labels,closed};
 }
 boon(which){if(this.state.mode!=='boon'||!['stamp','stock','boost'].includes(which))return false;
  const a=this.state;if(which==='stamp')a.stamps++;if(which==='stock'){a.stock+=10;a.rerolls++;}if(which==='boost')a.boost+=.3;a.boons--;a.mode=a.boons?'boon':(a.stock<=0&&!a.free?'stalled':'play');return true;}
 reroll(){if(this.state.mode!=='play'||this.state.rerolls<=0)return false;this.checkpoint();this.state.rerolls--;this.deal();return true;}
 undo(){if(!this.history.length)return false;this.state=this.history.pop();return true;}
 continueFree(){this.state.free=true;this.state.mode='play';}
 save(){return JSON.stringify({state:this.state,history:this.history});}
 static load(text){try{const d=JSON.parse(text);if(d.state?.version!==1||!Array.isArray(d.history)||d.history.length>220)return null;
  const valid=a=>{if(!a||a.version!==1||!Number.isFinite(a.seed)||!a.placed||Array.isArray(a.placed)||!['play','boon','won','stalled'].includes(a.mode)||!Array.isArray(a.cards)||a.cards.length>3)return false;
   if(!['score','stock','combo','boost','stamps','rerolls','boons','moves','angle','selected'].every(k=>Number.isFinite(a[k])&&a[k]>=0))return false;
   if(!a.cards.every(c=>Number.isInteger(c.kind)&&c.kind>=0&&c.kind<6&&Number.isInteger(c.angle)&&c.angle>=0&&c.angle<8))return false;
   const g=new Game();for(const [id,p]of Object.entries(a.placed)){if(!p||id!==key(p.l,p.k,p.s)||g.reason(p.l,p.k,p.s))return false;g.state.placed[id]=p;}
   if(a.mode==='won'&&!g.has(5,5,0))return false;return true;};
  if(!valid(d.state)||!d.history.every(valid))return null;const g=new Game();g.state=d.state;g.history=d.history;return g;}catch{return null;}}
}
