(() => {
  'use strict';
  const Engine = window.ExpressionGameEngine;
  if (!Engine) throw new Error('ExpressionGameEngine 未加载');
  let session = Engine.createSession('hothead');
  let firstAction = true;
  const $ = id => document.getElementById(id);
  const els = {
    face:$('npcFace'), name:$('npcName'), intro:$('npcIntro'), line:$('npcLine'), status:$('statusLine'), badge:$('stateBadge'),
    turn:$('turnLabel'), chain:$('chain'), preference:$('preference'), interpretation:$('interpretation'), belief:$('belief'), discovery:$('discovery'), history:$('history'),
    expressions:document.querySelector('.expressions'), end:$('endBtn'), again:$('againBtn'), reset:$('resetBtn')
  };
  function escapeHtml(s){return String(s).replaceAll('&','&amp;').replaceAll('<','&lt;').replaceAll('>','&gt;')}
  function render(result){
    els.face.textContent=result.face; els.name.textContent=result.npcName; els.intro.textContent=Engine.NPC_PROFILES[result.npcId].intro;
    els.line.textContent=result.line; els.status.textContent=firstAction?'':result.status; els.badge.textContent=result.stateName; els.turn.textContent=`第 ${session.turn} 次`;
    els.chain.textContent=result.chain.length?result.chain.join(' → '):'还没有';
    els.preference.textContent=result.dominant?`${Engine.EXPRESSIONS[result.dominant].label} · ${result.meaning}`:'正在观察';
    els.interpretation.textContent=result.interpretationText; els.belief.textContent=result.hypothesis?result.hypothesis.text:result.beliefText;
    els.face.classList.remove('pulse'); requestAnimationFrame(()=>els.face.classList.add('pulse'));
    els.history.innerHTML=session.history.slice(0,4).map(x=>`<div>${escapeHtml(x)}</div>`).join('');
    if(session.turn>=4) els.end.textContent='这一局先这样';
  }
  function showDiscovery(result){
    const current=session.discoveries.at(-1); if(!current)return;
    els.discovery.classList.remove('hidden');
    if(result?.hypothesisEvent==='overturned' && result.personalDiscovery){
      els.discovery.innerHTML=`<strong>等一下……刚才不一样</strong><br>${escapeHtml(result.personalDiscovery.text)}<br><small>回想刚才的步骤，再换一次最后的表达。</small>`;
    } else if(result?.hypothesisEvent==='countered'){
      els.discovery.innerHTML=`<strong>它记住了。</strong><br>“这招我见过。”`;
    } else {
      els.discovery.innerHTML=`<strong>你刚才发现了点什么：</strong> ${escapeHtml(current)}`;
    }
    clearTimeout(showDiscovery.timer); showDiscovery.timer=setTimeout(()=>els.discovery.classList.add('hidden'),2600);
  }
  function choose(id){
    const previousDiscoveryCount=session.discoveries.length;
    const result=Engine.choose(session,id);
    render(result);
    if(firstAction){firstAction=false;els.status.textContent=result.status}
    const hasNewDiscovery=session.discoveries.length>previousDiscoveryCount;
    const hasMeaningfulEvent=result?.hypothesisEvent==='overturned'||result?.hypothesisEvent==='countered';
    if(hasNewDiscovery||hasMeaningfulEvent) showDiscovery(result);
  }
  function reset(npcId=session.npcId){
    session=Engine.createSession(npcId); firstAction=true; els.discovery.classList.add('hidden'); els.again.classList.add('hidden'); els.expressions.classList.remove('hidden');
    els.end.classList.remove('hidden'); els.end.disabled=false; els.end.textContent='这一局先这样'; els.line.textContent='“你瞅啥？”'; els.status.textContent='点下面任意一个表达，看看它会怎么理解你。';
    els.badge.textContent=Engine.STATE_NAMES.calm; els.turn.textContent='第 0 次'; els.face.textContent=Engine.STATE_FACES.calm; els.name.textContent=Engine.NPC_PROFILES[npcId].name; els.intro.textContent=Engine.NPC_PROFILES[npcId].intro;
    els.chain.textContent='还没有'; els.preference.textContent='正在观察'; els.interpretation.textContent='还没有形成明确判断。'; els.belief.textContent='它还没有形成明确判断。'; els.history.innerHTML='';
    document.querySelectorAll('.npc-tab').forEach(b=>b.classList.toggle('active',b.dataset.npc===npcId));
  }
  document.querySelectorAll('.expressions button').forEach(btn=>btn.addEventListener('click',()=>choose(btn.dataset.id)));
  document.querySelectorAll('.npc-tab').forEach(btn=>btn.addEventListener('click',()=>reset(btn.dataset.npc)));
  els.reset.addEventListener('click',()=>reset());
  els.end.addEventListener('click',()=>{if(session.turn<4){els.status.textContent='再试一个表达吧。至少让这一局留下一个变化。';return;}els.expressions.classList.add('hidden');els.end.classList.add('hidden');els.again.classList.remove('hidden');els.status.textContent=session.hypothesis?'它已经对你有了点印象。':'它至少记住了你刚才的反应。';});
  els.again.addEventListener('click',()=>reset());
  reset();
})();
