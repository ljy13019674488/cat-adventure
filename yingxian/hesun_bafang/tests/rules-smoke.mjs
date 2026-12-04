import assert from 'node:assert/strict';
import {Game} from '../src/rules.js';
const g=new Game();
let moves=0,boons=0;
while(g.state.mode!=='won'&&moves<250){
 if(g.state.mode==='boon'){assert.equal(g.boon('stock'),true);boons++;continue;}
 const i=g.state.cards.findIndex(c=>g.legal(c.kind).length);
 assert.ok(i>=0,'At least one playable card must exist');
 g.select(i);
 const s=g.legal(g.state.cards[i].kind)[0];
 while(g.state.angle!==s)g.rotate(1);
 assert.equal(g.place(s).error,undefined);
 moves++;
}
assert.equal(g.state.mode,'won');
assert.equal(Object.keys(g.state.placed).length,193);
assert.equal(boons,24);
const restored=Game.load(g.save());
assert.ok(restored);
assert.deepEqual(restored.state,g.state);
assert.equal(restored.undo(),true);
assert.equal(Object.keys(restored.state.placed).length,192);
assert.equal(restored.state.mode,'play');
console.log(JSON.stringify({type:'rules-only smoke',moves,boons,completedParts:193,undoParts:192,saveRestore:true}));
