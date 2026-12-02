(function (root) {
  'use strict';

  const EXPRESSIONS = Object.freeze({
    laugh: { id: 'laugh', label: '😂', tags: ['humor', 'tease'] },
    skeptic: { id: 'skeptic', label: '🤨', tags: ['question', 'skeptic'] },
    neutral: { id: 'neutral', label: '😐', tags: ['silence', 'neutral'] },
    love: { id: 'love', label: '❤️', tags: ['care', 'connection'] },
    clown: { id: 'clown', label: '🤡', tags: ['absurd', 'play'] },
    not_bro: { id: 'not_bro', label: '不是哥们', tags: ['question', 'disbelief', 'tease'] },
    continue: { id: 'continue', label: '你继续', tags: ['silence', 'refusal'] }
  });

  const STATE_NAMES = Object.freeze({
    calm: '平静', angry: '生气', shaken: '动摇', broken: '破防',
    laughing: '绷不住', give_up: '开摆', intrigued: '来劲'
  });
  const STATE_FACES = Object.freeze({
    calm: '😐', angry: '😡', shaken: '😑', broken: '😳',
    laughing: '😂', give_up: '🫠', intrigued: '😏'
  });

  const NPC_PROFILES = Object.freeze({
    hothead: Object.freeze({
      id: 'hothead', name: '暴脾气', intro: '它很在意态度，尤其记仇。', predictionRule: 'dominant',
      relationshipThresholds: { positive: 30, negative: -20 },
      interpret: Object.freeze({
        hit: ['provocation', '它觉得你越来越熟悉这套挑衅。'],
        break: ['taunt', '它没料到你会突然换招。'],
        care: ['care', '它不确定你是在认真关心，还是另有打算。'],
        neutral: ['unclear', '它暂时不知道该怎么理解你。']
      })
    }),
    bystander: Object.freeze({
      id: 'bystander', name: '冷脸旁观者', intro: '它不急着反应，更在意你有没有规律。', predictionRule: 'recent',
      relationshipThresholds: { positive: 25, negative: -10 },
      interpret: Object.freeze({
        hit: ['pattern_feed', '它觉得你在继续喂它一个规律。'],
        break: ['test', '它怀疑你是在测试它的判断。'],
        care: ['observation', '它把这次关心也当成观察样本。'],
        neutral: ['observation', '它先记下来，不急着下结论。']
      })
    })
  });

  const EXPRESSION_RELATIONSHIP = Object.freeze({
    love: 8, laugh: -1, skeptic: -1, not_bro: -1,
    neutral: 0, clown: 0, continue: 0
  });

  function createSession(npcId = 'hothead') {
    if (!NPC_PROFILES[npcId]) throw new Error(`Unknown NPC: ${npcId}`);
    return {
      npcId,
      npcState: 'calm',
      trust: 0,
      stability: 70,
      familiarity: 0,
      relationship: 0,
      chain: [],
      counts: {},
      discoveries: [],
      turn: 0,
      history: [],
      predictedExpression: null,
      predictionHits: 0,
      predictionBreaks: 0,
      expressionMeanings: {},
      interpretationKey: 'unclear',
      interpretationText: '它正在观察你。',
      beliefState: 'uncertain',
      beliefText: '它还没有形成明确判断。',
      hypothesis: null,
      hypothesisEvent: null,
      predictionSuppressed: false,
      exploitationCount: 0,
      counteredCount: 0,
      learnedTraps: [],
      lastOverturnedHypothesis: null,
      personalDiscoveries: [],
      personalDiscovery: null,
      combinedDiscoveries: [],
      combinedDiscovery: null,
      comboFeints: [],
      comboFeintCount: 0,
      hypothesisInterferenceCount: 0,
      signaturePlay: null,
      signatureBreak: null,
      anomalies: [],
      lastResult: null
    };
  }

  function dominantExpression(session) {
    return Object.entries(session.counts)
      .sort((a, b) => b[1] - a[1] || a[0].localeCompare(b[0]))[0]?.[0] || null;
  }

  function recentPrediction(session) {
    if (session.chain.length < 2) return null;
    const ids = session.chainIds || [];
    if (ids.length < 2 || ids.at(-1) !== ids.at(-2)) return null;
    return ids.at(-1);
  }

  function pushDiscovery(session, text) {
    if (text && !session.discoveries.includes(text)) session.discoveries.push(text);
  }
  function pushHistory(session, text) {
    session.history.unshift(text);
    if (session.history.length > 30) session.history.length = 30;
  }

  function updateMeaning(session, id) {
    const count = session.counts[id] || 0;
    let meaning = '陌生';
    if (count >= 5) meaning = '你的招牌';
    else if (count >= 3) meaning = '它已经习惯';
    else if (count === 2) meaning = '开始可疑';
    if (id === 'love' && count >= 3) meaning = '它分不清是真心还是套路';
    if (id === 'continue' && count >= 2) meaning = '拒绝配合';
    if (id === 'clown' && count >= 3) meaning = '主动整活';
    session.expressionMeanings[id] = meaning;
    return meaning;
  }

  function updatePrediction(session) {
    if (session.turn < 4) {
      session.predictedExpression = null;
      return;
    }
    const profile = NPC_PROFILES[session.npcId];
    if (profile.predictionRule === 'recent') {
      const recent = recentPrediction(session);
      if (recent) session.predictedExpression = recent;
      return;
    }
    const dominant = dominantExpression(session);
    session.predictedExpression = dominant && session.counts[dominant] >= 3 ? dominant : null;
  }

  function updateRelationship(session, id) {
    session.relationship += EXPRESSION_RELATIONSHIP[id] || 0;
  }

  function selectHypothesis(session) {
    const c = session.counts;
    const recent = session.chainIds || [];
    if (session.npcId === 'hothead') {
      if ((c.skeptic || 0) + (c.not_bro || 0) >= 2) return { key: 'player_intent_challenge', text: '你就是来找它麻烦的。', confidence: 0.80 };
      if ((c.continue || 0) >= 2) return { key: 'player_intent_control', text: '你故意晾着它，想看它自己脑补。', confidence: 0.82 };
      if ((c.laugh || 0) >= 2) return { key: 'player_intent_tease', text: '你就是来逗它的。', confidence: 0.82 };
    } else {
      if (session.predictionBreaks > 0) return { key: 'player_intent_pattern_test', text: '你是在测试它的判断。', confidence: 0.84 };
      if ((c.continue || 0) >= 2) return { key: 'player_intent_control', text: '你故意晾着它，想看它自己脑补。', confidence: 0.82 };
      if ((c.laugh || 0) >= 2) return { key: 'player_intent_habit', text: '你只是习惯这么表达。', confidence: 0.82 };
    }
    if (recent.includes('love')) return { key: 'player_intent_care_suspicious', text: '你可能在认真表达，但它还在观察。', confidence: 0.55 };
    return null;
  }

  function updateBelief(session) {
    const h = selectHypothesis(session);
    if (!h) {
      session.hypothesis = null;
      session.beliefState = session.turn < 2 ? 'uncertain' : 'forming';
      session.beliefText = session.turn < 2 ? '它还没有形成明确判断。' : '它开始试着给你的行为找解释。';
      return;
    }
    const sameEvidence = h.key === session.hypothesis?.key ? 1 : 0;
    const confidence = h.confidence ?? (sameEvidence ? 0.72 : 0.55);
    session.hypothesis = { ...h, confidence };
    if (session.hypothesisEvent === 'overturned') {
      session.beliefState = 'shaken';
      session.beliefText = '你突然换了个回应，它一时没接住。';
    } else if (session.hypothesisEvent === 'countered') {
      session.beliefState = 'suspicious';
      session.beliefText = '它记得你用过这一招，不再轻易相信原来的判断。';
    } else if (sameEvidence && confidence >= 0.75) {
      session.beliefState = 'convinced';
      session.beliefText = h.text;
    } else {
      session.beliefState = 'forming';
      session.beliefText = h.text;
    }
  }

  function exploitRule(npcId, hypothesisKey, expressionId) {
    const rules = {
      hothead: {
        player_intent_tease: 'love',
        player_intent_challenge: 'continue',
        player_intent_control: 'skeptic'
      },
      bystander: {
        player_intent_habit: 'neutral',
        player_intent_pattern_test: 'continue'
      }
    };
    return rules[npcId]?.[hypothesisKey] === expressionId;
  }

  function recordPersonalDiscovery(session, hypothesis, expressionId) {
    if (!hypothesis) return null;
    const trapKey = hypothesis.key;
    if (session.personalDiscoveries.some(d => d.npcId === session.npcId && d.trapKey === trapKey)) return session.personalDiscovery;
    if (session.personalDiscoveries.length >= 5) return null;
    const discovery = {
      key: `${session.npcId}:${trapKey}`,
      text: `它刚才认定“${hypothesis.text.replace(/[。]$/, '')}”，可你换了个表达，它一时没接住。`,
      sequence: [...session.chain],
      expressionId,
      npcId: session.npcId,
      trapKey
    };
    session.personalDiscoveries.push(discovery);
    session.personalDiscovery = discovery;
    return discovery;
  }

  function handleHypothesisContradiction(session, id, old, oldBeliefState) {
    session.hypothesisEvent = null;
    session.personalDiscovery = null;
    if (session.predictionSuppressed) session.predictionSuppressed = false;

    const learned = session.learnedTraps.find(t => exploitRule(session.npcId, t.key, id));
    if (learned) {
      session.hypothesisEvent = 'countered';
      session.counteredCount += 1;
      return { type: 'countered', hypothesis: { key: learned.key, text: learned.text } };
    }

    const newlyConvinced = old && session.hypothesis?.key === old.key && session.beliefState === 'convinced';
    if (!old || (oldBeliefState !== 'convinced' && !newlyConvinced) || !exploitRule(session.npcId, old.key, id)) return null;

    session.hypothesisEvent = 'overturned';
    session.predictionSuppressed = true;
    session.exploitationCount += 1;
    session.lastOverturnedHypothesis = { ...old };
    session.learnedTraps.push({
      key: old.key, npcId: session.npcId, learnedAt: session.turn,
      text: `它记住了：你曾经在“${old.text.replace(/[。]$/, '')}”的判断下换招。`
    });
    return { type: 'overturned', hypothesis: { ...old }, discovery: recordPersonalDiscovery(session, old, id) };
  }

  function deriveCombinedDiscovery(session) {
    const traps = [...new Set(session.personalDiscoveries
      .filter(d => d.npcId === session.npcId)
      .map(d => d.trapKey))];
    if (traps.length < 2) return null;
    const existing = session.combinedDiscoveries.find(d =>
      d.npcId === session.npcId && d.trapKeys.length === traps.length && d.trapKeys.every(k => traps.includes(k))
    );
    if (existing) return existing;
    const trapKeys = traps.slice(0, 2);
    const discovery = {
      key: `${session.npcId}:${trapKeys.join('+')}`,
      npcId: session.npcId,
      trapKeys,
      text: '你开始发现：它不是只会被一种套路骗到，而是会把你前后的变化一起当成线索。',
      learnedAt: session.turn
    };
    session.combinedDiscoveries.push(discovery);
    session.combinedDiscovery = discovery;
    return discovery;
  }

  function updateComboRecognition(session) {
    session.signaturePlay = null;
    if (session.personalDiscoveries.length < 2) return null;
    const traps = [...new Set(session.personalDiscoveries
      .filter(d => d.npcId === session.npcId)
      .map(d => d.trapKey))].slice(0, 2);
    if (traps.length < 2) return null;
    const comboKey = `${session.npcId}:${traps.join('+')}`;
    const prior = session.comboFeints.find(x => x.key === comboKey);
    if (!prior) {
      const recognition = {
        key: comboKey,
        npcId: session.npcId,
        trapKeys: traps,
        defendedPart: traps[0],
        count: 1,
        text: `它开始防你先用“${traps[0]}”这一半，但还没完全看懂后面的变化。`
      };
      session.comboFeints.push(recognition);
      return recognition;
    }
    return prior;
  }

  function handleComboExperiment(session, id) {
    const recognition = updateComboRecognition(session);
    if (!recognition) return null;
    const defendedExpression = Object.entries({
      player_intent_tease: 'love',
      player_intent_challenge: 'continue',
      player_intent_control: 'skeptic',
      player_intent_habit: 'neutral',
      player_intent_pattern_test: 'continue'
    }).find(([, exp]) => exp === id)?.[0];
    if (defendedExpression === recognition.defendedPart) {
      recognition.count += 1;
      return { type: 'recognized', recognition };
    }
    if (recognition.count >= 2) {
      session.comboFeintCount += 1;
      session.hypothesisInterferenceCount += 1;
      // A successful feint consumes accumulated over-defense; the NPC must rebuild it.
      recognition.count = 0;
      return { type: 'feint', recognition };
    }
    return null;
  }

  function deriveInterpretation(session, id, wasPredicted, brokePrediction) {
    const profile = NPC_PROFILES[session.npcId];
    if (id === 'love') return profile.interpret.care;
    if (wasPredicted) return profile.interpret.hit;
    if (brokePrediction) return profile.interpret.break;
    if (id === 'neutral' || id === 'continue') return profile.interpret.neutral;
    return id === 'laugh' || id === 'skeptic' || id === 'not_bro'
      ? ['provocation', '它觉得你在试探它的底线。']
      : ['unclear', '它暂时把这次表达记下来。'];
  }

  function deriveState(session, id, wasPredicted, brokePrediction) {
    const c = session.counts;
    const chain = session.chainIds || [];
    if (session.npcId === 'hothead') {
      if ((c.laugh || 0) >= 4 || (chain.includes('skeptic') && chain.includes('laugh') && chain.length >= 3)) return 'broken';
      if ((c.laugh || 0) >= 2 || (c.not_bro || 0) + (c.skeptic || 0) >= 2 || (c.continue || 0) >= 2 || (c.love || 0) >= 3) return 'shaken';
      if (id === 'laugh' || id === 'skeptic' || id === 'not_bro') return 'angry';
      if (brokePrediction) return 'intrigued';
      return 'calm';
    }
    // Bystander cares more about patterns than provocation.
    if (brokePrediction) return 'intrigued';
    if ((c.laugh || 0) >= 4 && wasPredicted) return 'laughing';
    if ((c.continue || 0) >= 2 || (c.skeptic || 0) + (c.not_bro || 0) >= 2) return 'shaken';
    if (session.predictionBreaks >= 2) return 'intrigued';
    if (session.stability <= 15) return 'give_up';
    return 'calm';
  }

  function choose(session, id) {
    if (!EXPRESSIONS[id]) throw new Error(`Unknown expression: ${id}`);
    const exp = EXPRESSIONS[id];
    const previousPrediction = session.predictedExpression;
    const wasSuppressed = session.predictionSuppressed;
    const wasPredicted = !wasSuppressed && previousPrediction === id;
    const brokePrediction = !wasSuppressed && !!(previousPrediction && previousPrediction !== id);

    session.turn += 1;
    session.familiarity += 5;
    session.counts[id] = (session.counts[id] || 0) + 1;
    session.chainIds = session.chainIds || [];
    session.chainIds.push(id);
    if (session.chainIds.length > 3) session.chainIds.shift();
    session.chain = session.chainIds.map(x => EXPRESSIONS[x].label);
    updateRelationship(session, id);
    const meaning = updateMeaning(session, id);

    if (wasPredicted) session.predictionHits += 1;
    if (brokePrediction) session.predictionBreaks += 1;

    const [interpretationKey, interpretationText] = deriveInterpretation(session, id, wasPredicted, brokePrediction);
    session.interpretationKey = interpretationKey;
    session.interpretationText = interpretationText;

    let npcLine = '“……”';
    let status = interpretationText;
    if (id === 'laugh') npcLine = session.npcId === 'hothead' ? '“笑什么？”' : '“又是这个反应。”';
    if (id === 'skeptic') npcLine = '“你在怀疑我？”';
    if (id === 'neutral') npcLine = '“你不说话是什么意思？”';
    if (id === 'love') npcLine = '“你突然对我好干什么？”';
    if (id === 'clown') npcLine = '“……你这是干嘛？”';
    if (id === 'not_bro') npcLine = '“不是哥们，你有事吗？”';
    if (id === 'continue') npcLine = '“你还真就继续看着？”';
    if (wasPredicted) { npcLine = '“我就知道你会来这个。”'; status = '它已经把这件事当成你的习惯。'; }
    if (brokePrediction) { npcLine = `“……你这次居然没用${EXPRESSIONS[previousPrediction].label}？”`; status = '它原本的预测被你打破了。'; }

    if (id === 'laugh') session.stability -= 7;
    else if (id === 'skeptic' || id === 'not_bro') session.stability -= id === 'not_bro' ? 8 : 5;
    else if (id === 'neutral' || id === 'continue') session.stability -= 2;
    else if (id === 'clown') session.stability -= 4;
    if (id === 'love') session.trust += 10;

    if (session.npcId === 'hothead' && id === 'laugh' && session.counts.laugh >= 4) npcLine += ' “你……能不能别一直笑？”';
    if (session.npcId === 'hothead' && id === 'continue' && session.counts.continue >= 2) npcLine += ' “你就继续看着？？”';
    if (session.npcId === 'bystander' && brokePrediction) npcLine = '“哦？你是在测试我。”';

    updatePrediction(session);
    const oldHypothesis = session.hypothesis ? { ...session.hypothesis } : null;
    const oldBeliefState = session.beliefState;
    updateBelief(session);
    const contradiction = handleHypothesisContradiction(session, id, oldHypothesis, oldBeliefState);
    if (contradiction?.type === 'overturned') {
      npcLine = '“……等等。”';
      status = '你突然换了个回应，它一时没接住。';
      pushDiscovery(session, '等一下……刚才不一样');
    } else if (contradiction?.type === 'countered') {
      npcLine = '“这招我见过。”';
      status = '它记得你上次怎么骗过它。';
    }
    if (contradiction?.type === 'overturned') {
      const combined = deriveCombinedDiscovery(session);
      if (combined) {
        npcLine = '“等等……你是不是在换着骗我？”';
        status = '你发现它会把前后两次变化连起来看了。';
      }
    }
    const comboEvent = handleComboExperiment(session, id);
    if (comboEvent?.type === 'recognized') {
      npcLine = '“这半招我已经看出来了。”';
      status = '它开始防着你了，但只猜中了前半截。';
    } else if (comboEvent?.type === 'feint') {
      npcLine = '“……你这次怎么又不是那样？”';
      status = '它以为你又要来那一套，结果这次猜错了。';
    }
    if (wasSuppressed) session.predictionSuppressed = false;
    const previousState = session.npcState;
    session.npcState = deriveState(session, id, wasPredicted, brokePrediction);
    if (previousState === 'calm' && session.npcState === 'intrigued') {
      pushDiscovery(session, '你这次没按它想的来，它反而开始认真看你了。');
    }
    if (wasPredicted) pushDiscovery(session, '你常用的表达，它已经记住了。');
    if (brokePrediction) pushDiscovery(session, '这次你没按老样子来，它的反应也变了。');
    if (session.npcState === 'shaken') pushDiscovery(session, '你总这样回应，它开始猜你到底想干什么。');
    if (session.npcState === 'broken') pushDiscovery(session, '你一直这么逗它，它真的有点绷不住了。');

    if (!contradiction) session.hypothesisEvent = session.hypothesis ? 'forming' : null;
    pushHistory(session, `${exp.label} → ${STATE_NAMES[session.npcState]}：${npcLine}`);

    const result = {
      npcId: session.npcId,
      npcName: NPC_PROFILES[session.npcId].name,
      expression: exp,
      state: session.npcState,
      stateName: STATE_NAMES[session.npcState],
      face: STATE_FACES[session.npcState],
      line: npcLine,
      status,
      chain: [...session.chain],
      dominant: dominantExpression(session),
      meaning,
      relationship: session.relationship,
      interpretationKey: session.interpretationKey,
      interpretationText: session.interpretationText,
      beliefState: session.beliefState,
      beliefText: session.beliefText,
      hypothesis: session.hypothesis ? { ...session.hypothesis } : null,
      hypothesisEvent: session.hypothesisEvent,
      predictionSuppressed: wasSuppressed,
      exploitationCount: session.exploitationCount,
      counteredCount: session.counteredCount,
      learnedTraps: session.learnedTraps.map(x => ({ ...x })),
      lastOverturnedHypothesis: session.lastOverturnedHypothesis ? { ...session.lastOverturnedHypothesis } : null,
      personalDiscovery: session.personalDiscovery ? { ...session.personalDiscovery, sequence: [...session.personalDiscovery.sequence] } : null,
      personalDiscoveries: session.personalDiscoveries.map(x => ({ ...x, sequence: [...x.sequence] })),
      combinedDiscovery: session.combinedDiscovery ? { ...session.combinedDiscovery, trapKeys: [...session.combinedDiscovery.trapKeys] } : null,
      combinedDiscoveries: session.combinedDiscoveries.map(x => ({ ...x, trapKeys: [...x.trapKeys] })),
      comboFeintCount: session.comboFeintCount,
      hypothesisInterferenceCount: session.hypothesisInterferenceCount,
      predicted: session.predictedExpression,
      predictionHit: wasPredicted,
      predictionBroken: brokePrediction,
      discoveries: [...session.discoveries]
    };
    session.lastResult = result;
    return result;
  }

  const api = { EXPRESSIONS, NPC_PROFILES, STATE_NAMES, STATE_FACES, EXPRESSION_RELATIONSHIP, createSession, choose, dominantExpression };
  root.ExpressionGameEngine = api;
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
})(typeof window !== 'undefined' ? window : globalThis);
