// Quizzy – Browser-Mitspieler (z. B. iPhone in Safari). Spricht dasselbe
// Protokoll wie die App (lib/features/multiplayer/transport/net_message.dart).
// Texte und Abläufe der Mitspieler-Ansichten folgen der App 1:1
// (lib/features/multiplayer/net_room_screen.dart, lib/core/strings.dart).
(() => {
  'use strict';

  // The seat token is kept per host in localStorage, so the seat survives a
  // reload, a tab that Safari discarded in the background and a new scan of
  // the QR code.
  const TOKEN_KEY = `quizzy.token@${location.host}`;
  const NAME_KEY = 'quizzy.name';
  const GIVE_UP_MS = 10 * 60 * 1000;
  const PING_MS = 3000;
  const SILENT_MS = 10000;
  const CONNECT_TIMEOUT_MS = 5000;
  const JOKER_POINTS = 2;

  const store = {
    get(key) {
      try { return localStorage.getItem(key) || sessionStorage.getItem(key) || ''; } catch (_) { return ''; }
    },
    set(key, value) {
      try { localStorage.setItem(key, value); } catch (_) {
        try { sessionStorage.setItem(key, value); } catch (_) { /* private mode */ }
      }
    },
    remove(key) {
      try { localStorage.removeItem(key); sessionStorage.removeItem(key); } catch (_) { /* ignore */ }
    },
  };
  const MODE_LABEL = { duel: 'Duell', party: 'Party' };
  const RULE_LABEL = {
    tournament: 'Turnier', team: 'Team-Modus', blitz: 'Blitzrunde', survival: 'Survival', bet: 'Wetteinsatz',
  };
  // Rounds in which the app shows "Runde x von y" as the title.
  const ROUND_PHASES = ['choose', 'waitCat', 'joker', 'waitJoker', 'play', 'waitRes', 'roundend'];

  const $ = (id) => document.getElementById(id);
  const views = ['join', 'lobby', 'wait', 'choose', 'roundend', 'joker', 'play', 'result', 'error'];

  let ws = null;
  let pingTimer = null;
  let retryTimer = null;
  let lostAt = 0;
  let outbox = [];
  let view = 'join';
  let selfId = '';
  let lobbyPlayers = [];
  let mode = 'duel';
  let rule = 'classic';
  let roundNo = 0;
  let roundTotal = 0;
  // Seconds per question come from the host; the browser runs the clock.
  let questionSeconds = 20;
  let questionTimer = null;
  let tickTimer = null;
  let estimateLine = null;
  // Wetteinsatz: the bet per question index, set before the question shows.
  const bets = {};
  let questions = [];
  let index = 0;
  let answered = false;
  let shownAt = 0;
  let finished = false;
  let lastSeen = 0;
  let attempts = 0;
  let errorAction = 'reload';
  let progressCounts = [];
  // Correct value of each answered Schätzfrage, by question id (for the review).
  const estimateCorrect = {};

  // ---------------------------------------------------------------- views

  function show(name) {
    view = name;
    for (const v of views) $('view-' + v).hidden = v !== name;
    if (name === 'join' || name === 'error') setTitle('');
    window.scrollTo(0, 0);
  }

  // The title mirrors the app bar of the native screen.
  function titleFor(p) {
    if (p === 'lobby') return rule === 'classic' ? 'Lobby' : (RULE_LABEL[rule] || 'Lobby');
    if (roundTotal > 1 && ROUND_PHASES.includes(p)) return `Runde ${roundNo} von ${roundTotal}`;
    switch (p) {
      case 'choose': return 'Kategorie wählen';
      case 'joker':
      case 'waitJoker': return 'Gegnerfrage';
      case 'play': return 'Frage';
      case 'roundend': return 'Runde beendet';
      case 'result': return 'Auswertung';
      default: return rule === 'classic' ? (MODE_LABEL[mode] || '') : (RULE_LABEL[rule] || '');
    }
  }

  function setTitle(text) {
    const el = $('screen-title');
    el.textContent = text || '';
    el.hidden = !text;
  }

  // Shows a view and sets its title; p names the phase for the title.
  function screen(name, p) {
    show(name);
    setTitle(p ? titleFor(p) : '');
  }

  function rememberRound(d) {
    if (Number.isInteger(d.round)) roundNo = d.round;
    if (Number.isInteger(d.rounds)) roundTotal = d.rounds;
  }

  function setStatus(text) {
    const el = $('status');
    el.hidden = !text;
    el.textContent = text || '';
  }

  function wait(text, sub, p) {
    $('wait-text').textContent = text;
    $('wait-sub').textContent = sub || '';
    screen('wait', p);
  }

  function el(tag, className, text) {
    const node = document.createElement(tag);
    if (className) node.className = className;
    if (text !== undefined) node.textContent = text;
    return node;
  }

  // ------------------------------------------------------------ transport

  function connect() {
    if (ws && (ws.readyState === WebSocket.OPEN || ws.readyState === WebSocket.CONNECTING)) return;
    clearTimeout(retryTimer);
    const scheme = location.protocol === 'https:' ? 'wss' : 'ws';
    let socket;
    try {
      socket = new WebSocket(`${scheme}://${location.host}/ws`);
    } catch (_) {
      scheduleRetry();
      return;
    }
    ws = socket;
    // A connect that hangs (e.g. right after unlocking the phone) is given up.
    const opening = setTimeout(() => {
      if (socket.readyState !== WebSocket.OPEN) socket.close();
    }, CONNECT_TIMEOUT_MS);
    socket.onopen = () => {
      clearTimeout(opening);
      lastSeen = Date.now();
      raw('join', { name: store.get(NAME_KEY), token: store.get(TOKEN_KEY) });
      clearInterval(pingTimer);
      pingTimer = setInterval(beat, PING_MS);
    };
    socket.onmessage = (event) => {
      lastSeen = Date.now();
      let message;
      try { message = JSON.parse(event.data); } catch (_) { return; }
      if (message && typeof message.t === 'string') handle(message.t, message.d || {});
    };
    socket.onerror = () => {};
    socket.onclose = () => {
      clearTimeout(opening);
      if (ws !== socket) return;
      clearInterval(pingTimer);
      ws = null;
      if (!finished) lost();
    };
  }

  function raw(type, data) {
    if (ws && ws.readyState === WebSocket.OPEN) {
      try {
        ws.send(JSON.stringify({ t: type, d: data }));
        return true;
      } catch (_) {
        return false;
      }
    }
    return false;
  }

  // Answers and picks made while the connection is down are sent again
  // once the host has taken the seat back ('synced').
  function send(type, data) {
    if (!raw(type, data)) outbox.push({ t: type, d: data });
  }

  function flushOutbox() {
    const queued = outbox;
    outbox = [];
    for (const m of queued) {
      if (!raw(m.t, m.d)) outbox.push(m);
    }
  }

  // The host pings every 3 seconds. Silence means the socket is dead even if
  // the browser still calls it open (typical for Safari after a lock).
  function beat() {
    if (!ws || ws.readyState !== WebSocket.OPEN) return;
    if (Date.now() - lastSeen > SILENT_MS) {
      drop();
      return;
    }
    raw('ping', {});
  }

  function drop() {
    const socket = ws;
    ws = null;
    clearInterval(pingTimer);
    if (socket) {
      socket.onclose = null;
      try { socket.close(); } catch (_) { /* already closed */ }
    }
    if (!finished) lost();
  }

  function lost() {
    lostAt = lostAt || Date.now();
    setStatus('Verbindung unterbrochen. Verbinde neu …');
    scheduleRetry();
  }

  function scheduleRetry() {
    clearTimeout(retryTimer);
    const delay = attempts < 3 ? 500 : 2000;
    attempts += 1;
    retryTimer = setTimeout(retry, delay);
  }

  function retry() {
    if (finished) return;
    if (Date.now() - lostAt > GIVE_UP_MS) {
      offerRetry();
      return;
    }
    connect();
  }

  // Back in the foreground (unlocked, tab or app switched back, network
  // back): check the connection at once instead of waiting for a timer.
  function wake() {
    if (finished || view === 'join' || !store.get(NAME_KEY)) return;
    if (ws && ws.readyState === WebSocket.CONNECTING) return;
    if (ws && ws.readyState === WebSocket.OPEN) {
      const asked = Date.now();
      raw('ping', {});
      setTimeout(() => {
        if (ws && ws.readyState === WebSocket.OPEN && lastSeen < asked) drop();
      }, PING_MS + 500);
      return;
    }
    lostAt = lostAt || Date.now();
    attempts = 0;
    connect();
  }

  document.addEventListener('visibilitychange', () => {
    if (document.visibilityState === 'visible') wake();
  });
  window.addEventListener('pageshow', wake);
  window.addEventListener('online', wake);
  window.addEventListener('focus', wake);

  // No host for a long time: the player decides to try again.
  function offerRetry() {
    clearTimeout(retryTimer);
    setStatus('');
    errorAction = 'retry';
    $('error-title').textContent = 'Keine Verbindung zum Host';
    $('error-text').textContent = 'Prüfe, ob du im selben WLAN oder Hotspot bist und der Host die App offen hat.';
    $('error-again').textContent = 'Erneut verbinden';
    show('error');
  }

  // The match is over for good (aborted by the host or refused).
  function ended(text) {
    finished = true;
    stopTimer();
    clearTimeout(retryTimer);
    clearInterval(pingTimer);
    store.remove(TOKEN_KEY);
    if (ws) {
      ws.onclose = null;
      ws.close();
      ws = null;
    }
    setStatus('');
    errorAction = 'reload';
    $('error-title').textContent = 'Das Spiel ist beendet';
    $('error-text').textContent = text;
    $('error-again').textContent = 'Neu starten';
    show('error');
  }

  // ------------------------------------------------------------- messages

  function handle(type, d) {
    switch (type) {
      case 'welcome':
        selfId = d.id || '';
        mode = d.mode || mode;
        rule = d.rule || rule;
        if (d.token) store.set(TOKEN_KEY, d.token);
        lostAt = 0;
        attempts = 0;
        setStatus('');
        send('sets', { categories: [] });
        break;
      case 'synced':
        flushOutbox();
        break;
      case 'lobby':
        mode = d.mode || mode;
        rule = d.rule || rule;
        roundNo = 0;
        roundTotal = 0;
        lobbyPlayers = Array.isArray(d.players) ? d.players : [];
        renderPlayers(lobbyPlayers);
        screen('lobby', 'lobby');
        break;
      case 'choose_category':
        renderCategories(d.options || []);
        screen('choose', 'choose');
        break;
      case 'wait_category':
        rememberRound(d);
        wait(`${d.chooser || 'Ein Mitspieler'} wählt die Kategorie …`, '', 'waitCat');
        break;
      case 'round_end':
        rememberRound(d);
        renderRoundEnd(d);
        break;
      case 'estimate_result':
        showEstimateResult(d);
        break;
      case 'loading':
        wait('Fragen werden vorbereitet …', '', 'loading');
        break;
      case 'round':
        renderJoker(d);
        screen('joker', 'joker');
        break;
      case 'wait_joker':
        wait('Warte, bis alle ihre Gegnerfrage gewählt haben …', '', 'waitJoker');
        break;
      case 'match_start':
        rememberRound(d);
        questionSeconds = Number.isInteger(d.seconds) ? d.seconds : 20;
        questions = Array.isArray(d.questions) ? d.questions : [];
        index = Number.isInteger(d.qi) ? d.qi : 0;
        answered = false;
        // Bets belong to one match: a rematch asks again.
        for (const key of Object.keys(bets)) delete bets[key];
        renderQuestion();
        screen('play', 'play');
        break;
      case 'verdict':
        if (d.qi === index) showVerdict(d);
        break;
      case 'progress':
        progressCounts = Array.isArray(d.counts) ? d.counts : [];
        break;
      case 'wait_results':
        wait('Warte auf die anderen Spieler …', progressText(), 'waitRes');
        break;
      case 'result':
        // The seat stays: the host can start a rematch in the same lobby.
        stopTimer();
        renderResult(d);
        screen('result', 'result');
        setStatus('');
        break;
      case 'error':
        ended(d.message || 'Das Spiel wurde beendet.');
        break;
      default:
        break;
    }
  }

  function progressText() {
    return progressCounts.length ? `Beantwortet: ${progressCounts.join(' · ')}` : '';
  }

  // ------------------------------------------------------------- rendering

  function renderPlayers(players) {
    const list = $('players');
    list.replaceChildren();
    players.forEach((p, i) => {
      const li = el('li');
      li.append(el('span', '', p.name || ''));
      const tags = [];
      if (i === 0) tags.push('Host');
      if (p.id === selfId) tags.push('(du)');
      if (tags.length) li.append(el('span', 'badge', tags.join(' · ')));
      list.append(li);
    });
  }

  function renderCategories(options) {
    const grid = $('categories');
    grid.replaceChildren();
    for (const o of options) {
      const b = el('button', '');
      b.type = 'button';
      // The icon is a Material icon key (e.g. „restaurant“), not text: only the name is shown, as in the app.
      b.append(el('span', '', o.name || ''));
      b.append(el('small', '', `${o.count || 0} Fragen`));
      b.addEventListener('click', () => {
        b.disabled = true;
        send('pick_category', { id: o.id });
        wait('Fragen werden vorbereitet …', '', 'loading');
      });
      grid.append(b);
    }
  }

  function renderJoker(d) {
    const target = d.target || 'deinen Gegner';
    $('joker-title').textContent = `Wähle eine Gegnerfrage für ${target}`;
    $('joker-sub').textContent = `Richtig beantwortet bringt sie ${JOKER_POINTS} Punkte.`;
    const box = $('joker-options');
    box.replaceChildren();
    for (const o of d.options || []) {
      const b = el('button', '', o.text || '');
      b.type = 'button';
      b.addEventListener('click', () => {
        send('joker_pick', { key: o.k });
        wait('Warte, bis alle ihre Gegnerfrage gewählt haben …', '', 'waitJoker');
      });
      box.append(b);
    }
  }

  function stopTimer() {
    clearTimeout(questionTimer);
    clearInterval(tickTimer);
    questionTimer = null;
    tickTimer = null;
  }

  // The countdown runs in the browser; the host decides the time-out too.
  function startTimer() {
    stopTimer();
    const total = questionSeconds * 1000;
    const bar = $('play-timer');
    bar.style.width = '100%';
    questionTimer = setTimeout(timeUp, total);
    tickTimer = setInterval(() => {
      const left = Math.max(0, 1 - (Date.now() - shownAt) / total);
      bar.style.width = `${left * 100}%`;
    }, 200);
  }

  function renderQuestion() {
    const q = questions[index];
    if (!q) return;
    answered = false;
    shownAt = Date.now();
    startTimer();
    const total = questions.length;
    $('play-count').textContent = `Frage ${index + 1} von ${total}`;
    $('play-category').textContent = q.category || '';
    $('play-tag').hidden = !q.joker;
    $('play-question').textContent = q.text || '';
    $('play-next').hidden = true;
    $('timer-bar').hidden = false;
    $('play-hint').hidden = !!q.estimate;
    $('estimate-rule').hidden = !q.estimate;
    const box = $('play-answers');
    box.replaceChildren();
    if (rule === 'bet' && !(index in bets)) {
      renderBetPicker(box);
      return;
    }
    renderAnswers(q, box);
  }

  // The answers of a question (or the input of a Schätzfrage).
  function renderAnswers(q, box) {
    if (q.estimate) {
      renderEstimateInput(box, q.unit || '');
      return;
    }
    (q.answers || []).forEach((text, i) => {
      const b = el('button', '', text);
      b.type = 'button';
      b.dataset.index = String(i);
      b.addEventListener('click', () => answer(i));
      box.append(b);
    });
  }

  // Wetteinsatz: the bet is set before the question is shown.
  function renderBetPicker(box) {
    // The clock runs during the bet, as in the app.
    $('play-hint').hidden = true;
    $('estimate-rule').hidden = true;
    box.append(el('h2', 'section', 'Wie viel setzt du?'));
    box.append(el('p', 'muted small',
      'Richtig bringt dir der Einsatz Punkte, falsch zieht er sie ab. Bei der Gegnerfrage zählt er doppelt.'));
    for (let bet = 1; bet <= 3; bet++) {
      const b = el('button', '', `${bet} ${bet === 1 ? 'Punkt' : 'Punkte'}`);
      b.type = 'button';
      b.addEventListener('click', () => {
        bets[index] = bet;
        const box = $('play-answers');
        box.replaceChildren();
        renderAnswers(questions[index], box);
      });
      box.append(b);
    }
  }

  // Schätzfrage: a typed number. Comma and dot are both accepted.
  function renderEstimateInput(box, unit) {
    const input = document.createElement('input');
    input.type = 'text';
    input.inputMode = 'decimal';
    input.autocomplete = 'off';
    input.id = 'estimate-input';
    const row = el('div', 'estimate-row', '');
    const label = el('span', 'estimate-unit', unit);
    const submit = el('button', 'estimate-submit', 'Schätzung senden');
    submit.type = 'button';
    const send_ = () => answerEstimate(input.value);
    submit.addEventListener('click', send_);
    input.addEventListener('keydown', (e) => { if (e.key === 'Enter') send_(); });
    row.append(input, label);
    box.append(row, submit);
    input.focus();
  }

  function fmtNum(v) {
    if (v === null || v === undefined || Number.isNaN(Number(v))) return '';
    const n = Number(v);
    const text = Number.isInteger(n) ? String(n) : String(Number(n.toFixed(2)));
    return text.replace('.', ',');
  }

  // Time is up: send "no answer"; the host's verdict then shows the result.
  function timeUp() {
    if (answered || !questions[index]) return;
    answered = true;
    stopTimer();
    $('play-hint').hidden = true;
    for (const b of $('play-answers').children) b.disabled = true;
    send('answer', { qi: index, chosen: null, t: questionSeconds * 1000, bet: bets[index] || 1 });
  }

  function answerEstimate(raw) {
    if (answered || !questions[index]) return;
    const text = String(raw || '').trim();
    const value = Number(text.replace(',', '.'));
    if (text === '' || !Number.isFinite(value)) return;
    answered = true;
    stopTimer();
    $('play-hint').hidden = true;
    const t = Math.max(0, Math.min(600000, Date.now() - shownAt));
    for (const b of $('play-answers').children) b.disabled = true;
    send('answer', { qi: index, chosen: null, t, value, bet: bets[index] || 1 });
  }

  function answer(chosen) {
    if (answered || !questions[index]) return;
    stopTimer();
    answered = true;
    $('play-hint').hidden = true;
    const t = Math.max(0, Math.min(600000, Date.now() - shownAt));
    for (const b of $('play-answers').children) b.disabled = true;
    const picked = $('play-answers').children[chosen];
    if (picked) picked.classList.add('dim');
    send('answer', { qi: index, chosen, t, bet: bets[index] || 1 });
  }

  // Standings after a tournament round, sorted by points like the app.
  function renderRoundEnd(d) {
    const names = Array.isArray(d.names) ? d.names : [];
    const points = Array.isArray(d.points) ? d.points : [];
    const ranked = names
      .map((name, i) => ({ name, points: points[i] || 0 }))
      .sort((a, b) => b.points - a.points);
    $('round-title').textContent = `Runde ${d.round} von ${d.rounds} ist vorbei`;
    const list = $('round-list');
    list.replaceChildren();
    ranked.forEach((r, i) => {
      const row = el('div', 'card score');
      row.style.marginTop = '0';
      row.append(el('span', '', `${i + 1}. ${r.name}`), el('strong', '', `${r.points} Punkte`));
      list.append(row);
    });
    $('round-wait').textContent = 'Warte, bis der Host die nächste Runde startet …';
    screen('roundend', 'roundend');
  }

  function unitOf(i) {
    return (questions[i] && questions[i].unit) || '';
  }

  // Schätzfrage: the own guess and the correct value once the host answered.
  function showEstimateVerdict(d) {
    const unit = unitOf(index);
    const box = $('play-answers');
    box.replaceChildren();
    box.append(
      el('div', 'estimate-verdict', d.value === null || d.value === undefined
        ? 'Keine Antwort'
        : `Deine Schätzung: ${fmtNum(d.value)} ${unit}`),
      el('div', 'estimate-verdict', `Richtig: ${fmtNum(d.correctValue)} ${unit}`),
    );
    if (questions[index]) estimateCorrect[questions[index].k] = d.correctValue;
    estimateLine = el('div', 'estimate-verdict muted', 'Auswertung, sobald alle geantwortet haben …');
    box.append(estimateLine);
    showNext();
  }

  // Once every player has answered: whether this player was the closest,
  // and what the others guessed.
  function showEstimateResult(d) {
    if (!estimateLine || d.qi !== index) return;
    const own = seatOf(selfId);
    const won = own >= 0 && Array.isArray(d.won) && d.won[own] === true;
    const unit = unitOf(index);
    estimateLine.textContent = won ? 'Am nächsten dran: +1 Punkt' : 'Nicht am nächsten';
    const guesses = Array.isArray(d.guesses) ? d.guesses : [];
    let anchor = estimateLine;
    lobbyPlayers.forEach((p, i) => {
      if (i === own) return;
      const g = guesses[i];
      const text = g === null || g === undefined ? 'Keine Antwort' : `${fmtNum(g)} ${unit}`;
      const line = el('div', 'estimate-verdict muted', `${p.name}: ${text}`);
      anchor.after(line);
      anchor = line;
    });
    estimateLine = null;
  }

  function seatOf(id) {
    return lobbyPlayers.findIndex((p) => p.id === id);
  }

  function showNext() {
    const next = $('play-next');
    next.textContent = 'Weiter';
    next.hidden = false;
    next.onclick = () => {
      if (index + 1 < questions.length) {
        index += 1;
        renderQuestion();
      } else {
        wait('Warte auf die anderen Spieler …', progressText(), 'waitRes');
      }
    };
  }

  function showVerdict(d) {
    answered = true;
    stopTimer();
    $('play-hint').hidden = true;
    if (d.estimate) {
      showEstimateVerdict(d);
      return;
    }
    const buttons = $('play-answers').children;
    for (const b of buttons) b.disabled = true;
    const correct = d.correct;
    const chosen = d.chosen;
    for (let i = 0; i < buttons.length; i++) {
      buttons[i].classList.remove('dim');
      if (i === correct) buttons[i].classList.add('right');
      else if (i === chosen) buttons[i].classList.add('wrong');
      else buttons[i].classList.add('dim');
    }
    showNext();
  }

  function renderResult(d) {
    const names = Array.isArray(d.names) ? d.names : [];
    const scores = Array.isArray(d.scores) ? d.scores : [];
    const order = names.map((_, i) => i).sort((a, b) => {
      const pa = scores[a] || {}, pb = scores[b] || {};
      if ((pb.points || 0) !== (pa.points || 0)) return (pb.points || 0) - (pa.points || 0);
      return (pa.time || 0) - (pb.time || 0);
    });
    const first = scores[order[0]] || {};
    const second = order.length > 1 ? (scores[order[1]] || {}) : null;
    const draw = second !== null
      && (first.points || 0) === (second.points || 0)
      && (first.time || 0) === (second.time || 0);
    $('winner').textContent = draw ? 'Unentschieden' : `${names[order[0]] || ''} gewinnt`;

    const board = $('scoreboard');
    board.replaceChildren();
    order.forEach((seat, rank) => {
      const s = scores[seat] || {};
      const row = el('div', 'card score');
      row.style.marginTop = '0';
      const left = el('div', '');
      left.append(el('div', '', `${rank + 1}. ${names[seat] || ''}`));
      left.append(el('div', 'muted small', `${s.correct || 0} richtig · ${s.wrong || 0} falsch`));
      row.append(left, el('strong', '', `${s.points || 0} Punkte`));
      board.append(row);
    });

    const review = $('review');
    review.replaceChildren();
    (Array.isArray(d.answers) ? d.answers : []).forEach((list, seat) => {
      review.append(el('h2', 'section', names[seat] || ''));
      for (const a of list || []) {
        const card = el('div', 'review');
        card.append(el('div', 'muted small', `${a.categoryName || ''}${a.isJoker ? ' · Gegnerfrage' : ''}`));
        card.append(el('div', '', a.questionText || ''));
        if (a.unit !== undefined && a.unit !== null) {
          const unit = a.unit || '';
          const guess = a.guess === null || a.guess === undefined ? 'Keine Antwort' : `${fmtNum(a.guess)} ${unit}`;
          card.append(el('div', '', `Gewählt: ${guess}`));
          const correct = estimateCorrect[a.questionId];
          if (correct !== undefined) card.append(el('div', 'ok', `Richtig: ${fmtNum(correct)} ${unit}`));
          card.append(el('div', a.estimateWon ? 'ok' : 'no',
            a.estimateWon ? 'Am nächsten dran: +1 Punkt' : 'Nicht am nächsten'));
        } else {
          const shown = Array.isArray(a.shownAnswers) ? a.shownAnswers : [];
          const right = shown[a.correctIndex] ?? '';
          const chosen = a.chosenIndex == null ? 'Keine Antwort (Zeit abgelaufen)' : (shown[a.chosenIndex] ?? '');
          const ok = a.chosenIndex === a.correctIndex;
          if (!ok) card.append(el('div', 'no', `Gewählt: ${chosen}`));
          card.append(el('div', 'ok', `Richtig: ${right}`));
        }
        review.append(card);
      }
    });
    review.hidden = true;
    $('show-review').hidden = false;
    $('result-wait').hidden = false;
  }

  // ------------------------------------------------------------------ start

  $('join-form').addEventListener('submit', (event) => {
    event.preventDefault();
    const name = $('name').value.trim().slice(0, 20);
    if (!name) return;
    store.set(NAME_KEY, name);
    wait('Verbinde mit dem Host …', '');
    connect();
  });

  $('show-review').addEventListener('click', () => {
    const review = $('review');
    review.hidden = !review.hidden;
  });

  $('result-home').addEventListener('click', () => {
    store.remove(TOKEN_KEY);
    location.reload();
  });

  $('error-again').addEventListener('click', () => {
    if (errorAction === 'retry') {
      lostAt = Date.now();
      attempts = 0;
      wait('Verbinde mit dem Host …', '');
      setStatus('Verbinde neu …');
      connect();
    } else {
      location.reload();
    }
  });

  // A reload during a game keeps the seat, so an open tab is resumed at once.
  const savedName = store.get(NAME_KEY);
  if (savedName) $('name').value = savedName;
  if (store.get(TOKEN_KEY) && savedName) {
    wait('Verbinde mit dem Host …', '');
    connect();
  } else {
    show('join');
  }
})();
