const SFX=['place_wood','place_heavy','rotate','select','error','combo','ring_close','boon','reroll','undo'];
export class AudioManager{
 constructor(){this.buffers={};this.status='待启声';this.settings={bgm:.35,sfx:.7};try{Object.assign(this.settings,JSON.parse(localStorage.getItem('hesun-audio')||'{}'));}catch{} }
 async init(){if(this.ctx){await this.ctx.resume();return;}
  this.ctx=new AudioContext();this.musicGain=this.ctx.createGain();this.fxGain=this.ctx.createGain();this.musicGain.connect(this.ctx.destination);this.fxGain.connect(this.ctx.destination);this.apply();await this.ctx.resume();this.status='载入中';
  const results=await Promise.allSettled(['bgm_atelier',...SFX].map(async n=>{const r=await fetch(`${import.meta.env.BASE_URL}audio/${n==='bgm_atelier'?'':'sfx/'}${n}.mp3`);if(!r.ok)throw Error(n);this.buffers[n]=await this.ctx.decodeAudioData(await r.arrayBuffer());}));
  if(this.buffers.bgm_atelier){this.music=this.ctx.createBufferSource();this.music.buffer=this.buffers.bgm_atelier;this.music.loop=true;this.music.connect(this.musicGain);this.music.start();}this.status=results.every(r=>r.status==='fulfilled')?'就绪':'部分音频不可用';
 }
 apply(){if(this.ctx){this.musicGain.gain.value=this.settings.bgm;this.fxGain.gain.value=this.settings.sfx;}try{localStorage.setItem('hesun-audio',JSON.stringify(this.settings));}catch{} }
 set(k,v){this.settings[k]=Math.max(0,Math.min(1,Number(v)));this.apply();}
 play(n){if(!this.ctx||!this.buffers[n])return;const s=this.ctx.createBufferSource();s.buffer=this.buffers[n];s.playbackRate.value=.97+Math.random()*.06;s.connect(this.fxGain);s.start();}
}
