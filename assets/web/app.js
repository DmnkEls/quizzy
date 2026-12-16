// Quizzy – Browser-Mitspieler (z. B. iPhone in Safari). Spricht dasselbe
// Protokoll wie die App (lib/features/multiplayer/transport/net_message.dart).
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
  const MODE_LABEL = { duel: 'Duell (2 Spieler)', party: 'Party (3–8 Spieler)' };

  const $ = (id) => document.getElementById(id);
  const views = ['join', 'lobby', 'wait', 'choose', 'joker', 'play', 'result', 'error'];

  let ws = null;
  let pingTimer = null;
  let retryTimer = null;
  let lostAt = 0;
  let outbox = [];
  let view = 'join';
  let selfId = '';
  let lobbyPlayers = [];
  // Seconds per question come from the host; the browser runs the clock.
  let questionSeconds = 20;
  let questionTimer = null;
  let estimateLine = null;
  let questions = [];
  let index = 0;
  let answered = false;
  let shownAt = 0;
  let finished = false;
  let lastSeen = 0;
  let attempts = 0;
  let errorAction = 'reload';

  // ---------------------------------------------------------------- views

  function show(name) {
    view = name;
    for (const v of views) $('view-' + v).hidden = v !== name;
    window.scrollTo(0, 0);
  }

  function setStatus(text) {
    const el = $('status');
    el.hidden = !text;
    el.textContent = text || '';
  }

  function wait(text, sub) {
    $('wait-text').textContent = text;
    $('wait-sub').textContent = sub || '';
    show('wait');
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
        $('lobby-mode').textContent = MODE_LABEL[d.mode] || '';
        lobbyPlayers = Array.isArray(d.players) ? d.players : [];
        renderPlayers(d.players || []);
        show('lobby');
        break;
      case 'choose_category':
        renderCategories(d.options || []);
        show('choose');
        break;
      case 'wait_category':
        wait(roundText(d, 'Warten auf die Kategorie'), `${d.chooser || 'Ein Mitspieler'} wählt.`);
        break;
      case 'round_end':
        renderRoundEnd(d);
        break;
      case 'estimate_result':
        showEstimateResult(d);
        break;
      case 'loading':
        wait('Fragen werden vorbereitet …', '');
        break;
      case 'round':
        renderJoker(d);
        show('joker');
        break;
      case 'wait_joker':
        wait('Warten auf die anderen', 'Die Gegnerfragen werden festgelegt.');
        break;
      case 'match_start':
        questionSeconds = Number.isInteger(d.seconds) ? d.seconds : 20;
        questions = Array.isArray(d.questions) ? d.questions : [];
        index = Number.isInteger(d.qi) ? d.qi : 0;
        answered = false;
        renderQuestion();
        show('play');
        break;
      case 'verdict':
        if (d.qi === index) showVerdict(d);
        break;
      case 'progress':
        progressCounts = Array.isArray(d.counts) ? d.counts : [];
        break;
      case 'wait_results':
        wait('Warten auf die anderen', 'Die Auswertung kommt gleich.');
        break;
      case 'result':
        renderResult(d);
        show('result');
        setStatus('');
        finished = true;
        store.remove(TOKEN_KEY);
        break;
      case 'error':
        ended(d.message || 'Das Spiel wurde beendet.');
        break;
      default:
        break;
    }
  }

  let progressCounts = [];

  // ------------------------------------------------------------- rendering

  function renderPlayers(players) {
    const list = $('players');
    list.replaceChildren();
    players.forEach((p, i) => {
      const li = el('li');
      li.append(el('span', '', p.name || ''));
      const tags = [];
      if (i === 0) tags.push('Host');
      if (p.id === selfId) tags.push('du');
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
      b.append(el('span', '', `${o.icon || ''} ${o.name || ''}`.trim()));
      b.append(el('small', '', `${o.count || 0} Fragen`));
      b.addEventListener('click', () => {
        b.disabled = true;
        send('pick_category', { id: o.id });
        wait('Kategorie gewählt', 'Die Fragen werden geladen.');
      });
      grid.append(b);
    }
  }

  function renderJoker(d) {
    $('joker-title').textContent = `Gegnerfrage für ${d.target || 'deinen Gegner'}`;
    $('joker-sub').textContent = `Kategorie: ${d.category || ''}. Wähle eine Frage für ${d.target || 'deinen Gegner'}.`;
    const box = $('joker-options');
    box.replaceChildren();
    for (const o of d.options || []) {
      const b = el('button', '', o.text || '');
      b.type = 'button';
      b.addEventListener('click', () => {
        send('joker_pick', { key: o.k });
        wait('Gegnerfrage festgelegt', 'Warten auf die anderen.');
      });
      box.append(b);
    }
  }

  function renderQuestion() {
    const q = questions[index];
    if (!q) return;
    answered = false;
    shownAt = Date.now();
    // Time runs out here too: without this the browser player would stall
    // the whole match.
    clearTimeout(questionTimer);
    questionTimer = setTimeout(timeUp, questionSeconds * 1000);
    const total = questions.length;
    $('play-count').textContent = `Frage ${index + 1} von ${total}`;
    $('play-category').textContent = q.category || '';
    $('play-bar').style.width = `${(index / total) * 100}%`;
    $('play-tag').hidden = !q.joker;
    $('play-question').textContent = q.text || '';
    $('play-next').hidden = true;
    const box = $('play-answers');
    box.replaceChildren();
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

  // Schätzfrage: a typed number. Comma and dot are both accepted.
  function renderEstimateInput(box, unit) {
    const input = document.createElement('input');
    input.type = 'text';
    input.inputMode = 'decimal';
    input.autocomplete = 'off';
    input.placeholder = 'Deine Schätzung';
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
    for (const b of $('play-answers').children) b.disabled = true;
    send('answer', { qi: index, chosen: null, t: questionSeconds * 1000 });
  }

  function answerEstimate(raw) {
    if (answered || !questions[index]) return;
    clearTimeout(questionTimer);
    const value = Number(String(raw || '').trim().replace(',', '.'));
    if (String(raw || '').trim() === '' || !Number.isFinite(value)) return;
    answered = true;
    const t = Math.max(0, Math.min(600000, Date.now() - shownAt));
    for (const b of $('play-answers').children) b.disabled = true;
    send('answer', { qi: index, chosen: null, t, value });
  }

  function answer(chosen) {
    if (answered || !questions[index]) return;
    clearTimeout(questionTimer);
    answered = true;
    const t = Math.max(0, Math.min(600000, Date.now() - shownAt));
    for (const b of $('play-answers').children) b.disabled = true;
    const picked = $('play-answers').children[chosen];
    if (picked) picked.classList.add('dim');
    send('answer', { qi: index, chosen, t });
  }

  function roundText(d, text) {
    return d.rounds > 1 ? `Runde ${d.round} von ${d.rounds}: ${text}` : text;
  }

  // Standings after a tournament round; the host starts the next one.
  function renderRoundEnd(d) {
    const names = Array.isArray(d.names) ? d.names : [];
    const points = Array.isArray(d.points) ? d.points : [];
    const sub = names
      .map((name, i) => `${name}: ${points[i] || 0} Punkte`)
      .join(' · ');
    wait(`Runde ${d.round} von ${d.rounds} ist vorbei`, sub || 'Warte auf die nächste Runde.');
  }

  function showEstimateVerdict(d) {
    const unit = (questions[index] && questions[index].unit) || '';
    const box = $('play-answers');
    box.replaceChildren();
    box.append(
      el('div', 'estimate-verdict', d.value === null || d.value === undefined
        ? 'Keine Antwort'
        : `Deine Schätzung: ${fmtNum(d.value)} ${unit}`),
      el('div', 'estimate-verdict', `Richtig: ${fmtNum(d.correctValue)} ${unit}`),
      el('div', 'estimate-verdict muted', 'Auswertung, sobald alle geantwortet haben …'),
    );
    estimateLine = box.lastChild;
    const next = $('play-next');
    next.textContent = index + 1 < questions.length ? 'Weiter' : 'Fertig';
    next.hidden = false;
    next.onclick = () => {
      if (index + 1 < questions.length) {
        index += 1;
        renderQuestion();
      } else {
        wait('Warten auf die anderen', 'Die Auswertung kommt gleich.');
      }
    };
    $('play-bar').style.width = `${((index + 1) / questions.length) * 100}%`;
  }

  // Once every player has answered: whether this player was the closest.
  function showEstimateResult(d) {
    if (!estimateLine || d.qi !== index) return;
    const own = seatOf(selfId);
    const won = own >= 0 && Array.isArray(d.won) && d.won[own];
    estimateLine.textContent = won ? 'Am nächsten dran: +1 Punkt' : 'Nicht am nächsten';
  }

  function seatOf(id) {
    return lobbyPlayers.findIndex((p) => p.id === id);
  }

  function showVerdict(d) {
    answered = true;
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
    const next = $('play-next');
    next.textContent = index + 1 < questions.length ? 'Weiter' : 'Fertig';
    next.hidden = false;
    next.onclick = () => {
      if (index + 1 < questions.length) {
        index += 1;
        renderQuestion();
      } else {
        wait('Warten auf die anderen', 'Die Auswertung kommt gleich.');
      }
    };
    $('play-bar').style.width = `${((index + 1) / questions.length) * 100}%`;
  }

  function renderResult(d) {
    const names = Array.isArray(d.names) ? d.names : [];
    const scores = Array.isArray(d.scores) ? d.scores : [];
    const order = names.map((_, i) => i).sort((a, b) => {
      const pa = scores[a] || {}, pb = scores[b] || {};
      if ((pb.points || 0) !== (pa.points || 0)) return (pb.points || 0) - (pa.points || 0);
      return (pa.time || 0) - (pb.time || 0);
    });
    const board = $('scoreboard');
    board.replaceChildren();
    order.forEach((seat, rank) => {
      const s = scores[seat] || {};
      const row = el('div', 'card score');
      row.style.marginTop = '0';
      const left = el('div', '');
      left.append(el('div', '', `${rank + 1}. ${names[seat] || ''}${seat === 0 ? ' (Host)' : ''}`));
      left.append(el('div', 'muted small', `${s.correct || 0} richtig · ${s.wrong || 0} falsch`));
      row.append(left, el('strong', '', `${s.points || 0} Pkt.`));
      board.append(row);
    });
    if (order.length >= 2) {
      const a = scores[order[0]] || {}, b = scores[order[1]] || {};
      const tie = (a.points || 0) === (b.points || 0) && (a.time || 0) === (b.time || 0);
      const line = el('p', tie ? 'muted' : 'winner', tie ? 'Unentschieden.' : `${names[order[0]]} gewinnt!`);
      board.append(line);
    }

    const review = $('review');
    review.replaceChildren();
    (Array.isArray(d.answers) ? d.answers : []).forEach((list, seat) => {
      review.append(el('h2', 'section', names[seat] || ''));
      for (const a of list || []) {
        const card = el('div', 'review');
        card.append(el('div', 'muted small', `${a.categoryName || ''}${a.isJoker ? ' · Gegnerfrage' : ''}`));
        card.append(el('div', '', a.questionText || ''));
        const shown = Array.isArray(a.shownAnswers) ? a.shownAnswers : [];
        const right = shown[a.correctIndex] ?? '';
        const chosen = a.chosenIndex == null ? 'keine Antwort' : (shown[a.chosenIndex] ?? '');
        const ok = a.chosenIndex === a.correctIndex;
        card.append(el('div', 'ok', `Richtig: ${right}`));
        if (!ok) card.append(el('div', 'no', `Gegeben: ${chosen}`));
        review.append(card);
      }
    });
  }

  // ------------------------------------------------------------------ start

  $('join-form').addEventListener('submit', (event) => {
    event.preventDefault();
    const name = $('name').value.trim().slice(0, 20);
    if (!name) return;
    store.set(NAME_KEY, name);
    show('wait');
    wait('Verbinde mit dem Host …', '');
    connect();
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
