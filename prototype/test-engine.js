'use strict';
// Phase 4.2: regression coverage for player-facing feedback and combo feints.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const Engine = require('./engine.js');
function seq(npc, ids) { const s=Engine.createSession(npc); const results=ids.map(id=>Engine.choose(s,id)); return {s,results}; }
let passed=0;
function test(name, fn){ fn(); passed++; console.log(`PASS ${passed}: ${name}`); }

test('7 expressions are defined',()=>assert.deepEqual(Object.keys(Engine.EXPRESSIONS),['laugh','skeptic','neutral','love','clown','not_bro','continue']));
test('hothead session defaults are stable',()=>{const s=Engine.createSession(); assert.equal(s.npcId,'hothead'); assert.equal(s.npcState,'calm'); assert.equal(s.relationship,0); assert.equal(s.beliefState,'uncertain');});
test('bystander is data-driven',()=>{const s=Engine.createSession('bystander'); assert.equal(s.npcId,'bystander'); assert.equal(Engine.NPC_PROFILES.bystander.name,'冷脸旁观者');});
test('unknown NPC fails fast',()=>assert.throws(()=>Engine.createSession('x'),/Unknown NPC/));
test('unknown expression fails fast',()=>assert.throws(()=>Engine.choose(Engine.createSession(),'x'),/Unknown expression/));
test('first laugh provokes hothead',()=>{const {results}=seq('hothead',['laugh']); assert.equal(results[0].stateName,'生气'); assert.equal(results[0].interpretationKey,'provocation');});
test('neutral is not provocation',()=>{const {results}=seq('hothead',['neutral']); assert.equal(results[0].stateName,'平静'); assert.equal(results[0].interpretationKey,'unclear');});
test('love has +8 relationship but is not a victory',()=>{const {s}=seq('hothead',['love']); assert.equal(s.relationship,8); assert.equal(s.npcState,'calm');});
test('laugh/skeptic/not_bro relationship is -1',()=>{const {s}=seq('hothead',['laugh','skeptic','not_bro']); assert.equal(s.relationship,-3);});
test('clown and continue have zero relationship',()=>{const {s}=seq('hothead',['clown','continue']); assert.equal(s.relationship,0);});
test('chain keeps latest 3 expression ids',()=>{const {s}=seq('hothead',['laugh','love','clown','continue']); assert.deepEqual(s.chain,['❤️','🤡','你继续']); assert.deepEqual(s.chainIds,['love','clown','continue']);});
test('history is capped at 30',()=>{const {s}=seq('hothead',Array(40).fill('laugh')); assert.equal(s.turn,40); assert.ok(s.history.length<=30);});
test('hothead repeated laugh moves toward broken',()=>{const {s}=seq('hothead',['laugh','laugh','laugh','laugh']); assert.equal(s.npcState,'broken');});
test('continue creates uncertainty then shaken',()=>{const {results}=seq('hothead',['continue','continue']); assert.equal(results.at(-1).stateName,'动摇'); assert.equal(results.at(-1).interpretationKey,'unclear');});
test('skeptic + not_bro creates challenge hypothesis',()=>{const {s}=seq('hothead',['skeptic','not_bro']); assert.equal(s.hypothesis.key,'player_intent_challenge'); assert.equal(s.beliefState,'forming');});
test('repeated laugh forms and strengthens tease hypothesis',()=>{const {s}=seq('hothead',['laugh','laugh','laugh']); assert.equal(s.hypothesis.key,'player_intent_tease'); assert.equal(s.beliefState,'convinced');});
test('continued evidence can convince',()=>{const {s}=seq('hothead',['laugh','laugh','laugh','laugh']); assert.equal(s.hypothesis.key,'player_intent_tease'); assert.equal(s.beliefState,'convinced');});
test('love is interpreted as care, not expression meaning',()=>{const {s,results}=seq('hothead',['love']); assert.equal(results[0].interpretationKey,'care'); assert.equal(s.expressionMeanings.love,'陌生');});
test('meaning and interpretation are distinct',()=>{const {s,results}=seq('hothead',['laugh','laugh']); assert.equal(results.at(-1).meaning,'开始可疑'); assert.equal(results.at(-1).interpretationKey,'provocation');});
test('prediction starts only after turn 4 and dominant count 3',()=>{const {s}=seq('hothead',['laugh','laugh','neutral','laugh']); assert.equal(s.turn,4); assert.equal(s.predictedExpression,'laugh');});
test('prediction hit is explicit',()=>{const {s,results}=seq('hothead',['laugh','laugh','neutral','laugh','laugh']); assert.equal(s.predictionHits,1); assert.equal(results.at(-1).predictionHit,true);});
test('prediction break is explicit',()=>{const {s,results}=seq('hothead',['laugh','laugh','neutral','laugh','clown']); assert.equal(s.predictionBreaks,1); assert.equal(results.at(-1).predictionBroken,true);});
test('bystander prediction uses recent repeated pattern',()=>{const {s}=seq('bystander',['laugh','laugh','clown','clown']); assert.equal(s.predictedExpression,'clown'); const r=Engine.choose(s,'laugh'); assert.equal(r.predictionBroken,true);});
test('bystander prediction persists when recent pattern disappears',()=>{const {s}=seq('bystander',['laugh','laugh','clown','clown']); assert.equal(s.predictedExpression,'clown'); Engine.choose(s,'love'); assert.equal(s.predictedExpression,'clown');});
test('bystander becomes intrigued after breaking prediction',()=>{const {s}=seq('bystander',['laugh','laugh','clown','clown','laugh']); assert.equal(s.npcState,'intrigued');});
test('bystander forms habit hypothesis from repeated laugh',()=>{const {s}=seq('bystander',['laugh','laugh','laugh']); assert.equal(s.hypothesis.key,'player_intent_habit');});
test('bystander forms pattern-test hypothesis after break',()=>{const {s}=seq('bystander',['laugh','laugh','clown','clown','laugh']); assert.equal(s.hypothesis.key,'player_intent_pattern_test');});
test('all expressions can be chosen independently',()=>{for(const id of Object.keys(Engine.EXPRESSIONS)){const s=Engine.createSession(); Engine.choose(s,id); assert.equal(s.turn,1,id);}});
test('relationship accumulates across session',()=>{const {s}=seq('hothead',['love','love','laugh']); assert.equal(s.relationship,15);});
test('relationship is not rendered as a game score by engine result contract',()=>{const {results}=seq('hothead',['love']); assert.equal(typeof results[0].relationship,'number'); assert.ok(!('score' in results[0]));});
test('state faces exist for every state',()=>{for(const key of Object.keys(Engine.STATE_NAMES)) assert.ok(Engine.STATE_FACES[key]);});
test('discoveries deduplicate',()=>{const {s}=seq('hothead',['laugh','laugh','laugh','laugh','laugh']); const n=s.discoveries.length; Engine.choose(s,'laugh'); assert.equal(s.discoveries.filter(x=>x.includes('你常用的表达')).length,1); assert.ok(s.discoveries.length>=n);});
test('result contains three information layers',()=>{const {results}=seq('hothead',['laugh','laugh','laugh','neutral']); const r=results.at(-1); assert.ok(r.status); assert.ok(r.interpretationText); assert.ok(Array.isArray(r.discoveries));});
test('history contains actual state and NPC line',()=>{const {s}=seq('hothead',['laugh']); assert.match(s.history[0],/😂 → 生气/);});
test('20-turn spam remains stable',()=>{const {s}=seq('hothead',Array(20).fill('laugh')); assert.equal(s.turn,20); assert.ok(s.history.length<=30); assert.ok(s.npcState);});
test('NPC profile does not mutate during play',()=>{const before=JSON.stringify(Engine.NPC_PROFILES); seq('hothead',['laugh','laugh','neutral']); assert.equal(JSON.stringify(Engine.NPC_PROFILES),before);});
test('separate sessions do not share temporary state',()=>{const a=seq('hothead',['laugh','laugh','laugh']); const b=Engine.createSession(); assert.equal(b.turn,0); assert.equal(b.relationship,0); assert.equal(b.predictedExpression,null); assert.equal(b.hypothesis,null);});

test('hypotheses expose confidence',()=>{const {s}=seq('hothead',['laugh','laugh','laugh']); assert.ok(s.hypothesis.confidence>=0.75 && s.hypothesis.confidence<=1);});
test('hothead tease can be overturned by love',()=>{const {s,results}=seq('hothead',['laugh','laugh','laugh','love']); assert.equal(s.exploitationCount,1); assert.equal(s.hypothesisEvent,'overturned'); assert.equal(s.lastOverturnedHypothesis.key,'player_intent_tease'); assert.equal(results.at(-1).personalDiscovery.trapKey,'player_intent_tease');});
test('hothead challenge can be overturned by continue',()=>{const {s}=seq('hothead',['skeptic','not_bro','skeptic','continue']); assert.equal(s.exploitationCount,1); assert.equal(s.lastOverturnedHypothesis.key,'player_intent_challenge');});
test('hothead control can be overturned by skeptic',()=>{const {s}=seq('hothead',['continue','continue','skeptic']); assert.equal(s.exploitationCount,1); assert.equal(s.lastOverturnedHypothesis.key,'player_intent_control');});
test('bystander habit can be overturned by neutral',()=>{const {s}=seq('bystander',['laugh','laugh','laugh','neutral']); assert.equal(s.exploitationCount,1); assert.equal(s.lastOverturnedHypothesis.key,'player_intent_habit');});
test('bystander pattern test can be overturned by continue',()=>{const {s}=seq('bystander',['laugh','laugh','clown','clown','laugh','continue']); assert.equal(s.exploitationCount,1); assert.equal(s.lastOverturnedHypothesis.key,'player_intent_pattern_test');});
test('learned trap is recorded once',()=>{const {s}=seq('hothead',['laugh','laugh','laugh','love']); assert.equal(s.learnedTraps.length,1); assert.equal(s.learnedTraps[0].key,'player_intent_tease'); assert.equal(s.learnedTraps[0].npcId,'hothead');});
test('same learned trap is countered on repeat',()=>{const {s,results}=seq('hothead',['laugh','laugh','laugh','love','laugh','laugh','laugh','love']); assert.equal(s.exploitationCount,1); assert.equal(s.counteredCount,1); assert.equal(results.at(-1).line,'“这招我见过。”');});
test('prediction suppression lasts exactly one turn',()=>{const s=Engine.createSession('hothead'); ['laugh','laugh','laugh','love'].forEach(x=>Engine.choose(s,x)); assert.equal(s.predictionSuppressed,true); const first=Engine.choose(s,'laugh'); assert.equal(first.predictionSuppressed,true); assert.equal(s.predictionSuppressed,false); const second=Engine.choose(s,'laugh'); assert.equal(second.predictionSuppressed,false);});
test('personal discovery captures old hypothesis, not replacement',()=>{const {s}=seq('hothead',['laugh','laugh','laugh','love']); assert.equal(s.personalDiscovery.trapKey,'player_intent_tease'); assert.equal(s.personalDiscovery.npcId,'hothead');});
test('personal discoveries deduplicate by NPC and trap',()=>{const {s}=seq('hothead',['laugh','laugh','laugh','love']); const before=s.personalDiscoveries.length; Engine.choose(s,'laugh'); Engine.choose(s,'laugh'); Engine.choose(s,'laugh'); Engine.choose(s,'love'); assert.equal(s.personalDiscoveries.length,before);});
test('personal discovery collection caps at five',()=>{const s=Engine.createSession('hothead'); s.personalDiscoveries=Array.from({length:5},(_,i)=>({key:String(i),npcId:'hothead',trapKey:String(i),sequence:[],text:'x',expressionId:'love'})); s.hypothesis={key:'player_intent_tease',text:'你就是来逗它的。',confidence:.9}; s.beliefState='convinced'; Engine.choose(s,'love'); assert.equal(s.personalDiscoveries.length,5);});
test('learned traps are isolated by NPC',()=>{const a=seq('hothead',['laugh','laugh','laugh','love']).s; const b=seq('bystander',['laugh','laugh','laugh','neutral']).s; assert.equal(a.learnedTraps[0].npcId,'hothead'); assert.equal(b.learnedTraps[0].npcId,'bystander');});
test('two distinct personal discoveries create one combined discovery',()=>{
  const {s}=seq('hothead',['laugh','laugh','laugh','love','skeptic','not_bro','skeptic','continue']);
  assert.equal(s.personalDiscoveries.length,2);
  assert.equal(s.combinedDiscoveries.length,1);
  assert.deepEqual(s.combinedDiscoveries[0].trapKeys,['player_intent_tease','player_intent_challenge']);
});
test('combined discovery is same-NPC only',()=>{
  const hot=seq('hothead',['laugh','laugh','laugh','love','skeptic','not_bro','skeptic','continue']).s;
  const by=seq('bystander',['laugh','laugh','laugh','neutral','clown','clown','laugh','continue']).s;
  assert.equal(hot.combinedDiscoveries.length,1);
  assert.equal(by.combinedDiscoveries.length,1);
  assert.ok(by.combinedDiscoveries[0].trapKeys.every(k=>k==='player_intent_habit'||k==='player_intent_pattern_test'));
});
test('combined discovery is not duplicated by later turns',()=>{
  const {s}=seq('hothead',['laugh','laugh','laugh','love','skeptic','not_bro','skeptic','continue','love','laugh']);
  assert.equal(s.combinedDiscoveries.length,1);
});
test('NPC begins partial combo recognition instead of a hard counter',()=>{
  const {s,results}=seq('hothead',['laugh','laugh','laugh','love','skeptic','not_bro','skeptic','continue']);
  assert.equal(s.comboFeints.length,1);
  assert.equal(s.comboFeints[0].defendedPart,'player_intent_tease');
  assert.match(results.at(-1).status,/前后两次变化/);
});
test('repeated defended half can create overdefense and a feint event',()=>{
  const s=seq('hothead',['laugh','laugh','laugh','love','skeptic','not_bro','skeptic','continue']).s;
  Engine.choose(s,'love');
  const r=Engine.choose(s,'clown');
  assert.equal(s.comboFeintCount,1);
  assert.equal(s.hypothesisInterferenceCount,1);
  assert.match(r.status,/这次猜错了/);
});
test('combo recognition does not create a numeric reward or class',()=>{
  const {results}=seq('hothead',['laugh','laugh','laugh','love','skeptic','not_bro','skeptic','continue']);
  const r=results.at(-1);
  assert.ok(!('score' in r));
  assert.ok(!('class' in r));
});
test('combo feint consumes accumulated over-defense and cannot repeat immediately',()=>{
  const s=seq('hothead',['laugh','laugh','laugh','love','skeptic','not_bro','skeptic','continue']).s;
  Engine.choose(s,'love');
  const first=Engine.choose(s,'clown');
  assert.equal(first.comboFeintCount,1);
  const next=Engine.choose(s,'neutral');
  assert.equal(next.comboFeintCount,1);
});
test('combo feint can recur only after the NPC rebuilds two defended beats',()=>{
  const s=seq('hothead',['laugh','laugh','laugh','love','skeptic','not_bro','skeptic','continue']).s;
  Engine.choose(s,'love');
  Engine.choose(s,'clown');
  Engine.choose(s,'love');
  Engine.choose(s,'love');
  const next=Engine.choose(s,'clown');
  assert.equal(next.comboFeintCount,2);
});
test('player-facing discovery copy avoids internal system terminology',()=>{
  const s=seq('hothead',['laugh','laugh','laugh','love']).s;
  assert.ok(s.personalDiscovery);
  assert.doesNotMatch(s.personalDiscovery.text,/判断漏洞|hypothesis|trapKey/);
});
test('player-facing combo feedback describes the character reaction, not the mechanic',()=>{
  const {results}=seq('hothead',['laugh','laugh','laugh','love','skeptic','not_bro','skeptic','continue']);
  assert.match(results.at(-1).status,/前后两次变化/);
  assert.doesNotMatch(results.at(-1).status,/判断漏洞|hypothesis|trapKey/);
});
test('player can end a session before four expressions',()=>{
  const app=fs.readFileSync(require.resolve('./app.js'),'utf8');
  assert.match(app,/els\.end\.addEventListener\('click',\(\)=>\{els\.expressions\.classList\.add\('hidden'\)/);
  assert.doesNotMatch(app,/session\.turn\s*<\s*4/);
  assert.match(app,/session\.turn===0\?/);
});
console.log(`\nPASS: 61 Phase 1 + Phase 2 + Phase 3 + Phase 4 regression tests`);
