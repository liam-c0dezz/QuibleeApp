(() => {
  'use strict';
  const $ = (s, r = document) => r.querySelector(s);
  const phone = $('#phone'), screen = $('#screen'), sheetEl = $('#sheet'), quib = $('#quib'), mark = $('#mark'), tilesEl = $('#tiles');
  const esc = s => String(s).replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
  const ic = (n, s = 20) => `<svg class="ic" viewBox="0 0 24 24" width="${s}" height="${s}" fill="currentColor" aria-hidden="true">${(window.ICONS || {})[n] || ''}</svg>`;
  const still = matchMedia('(prefers-reduced-motion: reduce)');
  const PLAN_LIMIT = 10, INTRO_MS = 3700, INTRO_STILL_MS = 1200, VISIT_MS = 4000, MIN_MINUTES = 2, IDLE_BLINK_MS = 4600, TAP_SLOP = 6;

  /* ---------- state ---------- */
  const fresh = () => ({ onb: 0, ans: {}, reels: [], pass: null, used: 0, billing: 'y', tab: 'map', sheet: null, nextId: 1, visit: null });
  let S = fresh(), introTimer, visitTimer, timerId, poseTimer, drift, zoomer;
  const LAST = 9, onboarded = () => S.onb > LAST;
  const current = r => (r.steps || []).find(s => !s.done);
  const todays = () => S.reels.filter(r => r.steps).flatMap(r => r.steps.filter(s => s.today).map(s => ({ r, s })));
  const find = ref => { const [id, i] = ref.split(':').map(Number), r = S.reels.find(x => x.id === id); return { r, st: r.steps[i] }; };

  /* ---------- the character: a rendered object seen from five angles ---------- */
  const POSE = { front: 'front', right: 'left', left: 'right', up: 'down', rest: 'rest' };
  let poseNow = 'front', quibShown = false;
  Object.values(POSE).forEach(p => { new Image().src = `mark/${p}.webp`; });
  function pose(p, quick) {
    if (p === poseNow) return; poseNow = p;
    const [a, b] = quib.querySelectorAll('img'), top = a.classList.contains('on') ? b : a, under = top === a ? b : a;
    top.src = `mark/${POSE[p]}.webp`; quib.classList.toggle('quick', !!quick); top.classList.add('on'); under.classList.remove('on');
  }
  function look(p, ms = 1100) { clearTimeout(poseTimer); pose(p); poseTimer = setTimeout(() => { const s = $('[data-quib]', screen); pose(s ? s.dataset.quib : 'front'); }, ms); }
  function nod(cls) { if (still.matches) return; const q = $('.q-in', quib); q.classList.remove('nod', 'lift'); void q.offsetWidth; q.classList.add(cls); }
  setInterval(() => { if (!quibShown || S.sheet || still.matches) return; const was = poseNow; if (was === 'rest') return; pose('rest', true); setTimeout(() => { if (poseNow === 'rest') pose(was, true); }, 130); }, IDLE_BLINK_MS);

  function box(el) { const p = phone.getBoundingClientRect(), r = el.getBoundingClientRect(); return { x: r.left - p.left, y: r.top - p.top, w: r.width, h: r.height }; }
  function placeQuib() {
    const slot = $('[data-quib]', screen);
    if (!slot || S.sheet) { quib.classList.add('away'); quibShown = false; return; }
    const r = box(slot), t = `translate(${r.x}px, ${r.y}px) scale(${r.w / 200})`;
    if (!quibShown) { quib.style.transition = 'none'; quib.style.transform = t; void quib.offsetWidth; quib.style.transition = ''; nod('lift'); }
    else quib.style.transform = t;
    quib.classList.remove('away'); quibShown = true; pose(slot.dataset.quib);
  }
  function visit(p) {
    S.visit = p; clearTimeout(visitTimer);
    visitTimer = setTimeout(() => { S.visit = null; const s = $('.visit', screen); if (s) s.removeAttribute('data-quib'); placeQuib(); }, VISIT_MS);
  }

  /* ---------- the icon ---------- */
  function placeMark() {
    const slot = $('.mslot', screen);
    mark.classList.toggle('hide', !(S.onb === 0 || slot));
    if (S.onb === 0) { mark.style.transform = `translate(${phone.clientWidth / 2 - 66}px, ${phone.clientHeight / 2 - 66}px)`; return; }
    if (!slot) return;
    const r = box(slot); mark.style.transform = `translate(${r.x}px, ${r.y}px) scale(${r.w / 132})`;
  }

  /* ---------- introduction ---------- */
  const Q = {
    2: { key: 'sends', title: 'Do you send yourself reels to act on later?', opts: [['All the time'], ['Now and then'], ['Rarely']] },
    3: { key: 'perDay', title: 'How many on a normal day?', cols: 2, opts: [['1 or 2'], ['3 to 5'], ['6 to 10'], ['Over 10']] },
    4: { key: 'acts', title: 'How many of those do you actually do?', opts: [['Almost none'], ['A few'], ['Most of them']] },
    5: { key: 'knows', title: 'After saving one, do you know the next step?', opts: [['No idea'], ['Roughly'], ['Yes, starting is the hard part']] },
    8: { key: 'when', title: 'When should we remind you?', opts: [['Morning', '8:00'], ['Midday', '12:30'], ['Evening', '19:00']] }
  };
  const FIELD = ['gone', 'scatter', 'pile', 'count', 'acted', 'next', 'strip', 'gone', 'dayline', 'orbit'];
  const head = () => `<header class="top"><button class="round" data-a="back" aria-label="Back">${ic('chevron-left')}</button><div class="prog" role="progressbar" aria-label="Progress" aria-valuemin="0" aria-valuemax="${LAST}" aria-valuenow="${S.onb}"><i style="transform:scaleX(${S.onb / LAST})"></i></div></header>`;
  const lines = t => t.split(' ').map((w, i) => `<span class="w" style="--i:${i}">${w}</span>`).join(' ');
  const cta = (label, ok = true) => `<button class="btn" data-a="next"${ok ? '' : ' disabled'}>${label}</button>`;
  const perch = (p, side) => `<div class="perch ${side}"><div class="slot" data-quib="${p}"></div></div>`;
  function question(n, p, side) {
    const q = Q[n], v = S.ans[q.key];
    const ghost = n === 5 ? `<div class="ghost k${v ?? 'x'}">${['Buy six ingredients', 'Cook it once', 'Again on Sunday'].map((t, i) => `<div style="--i:${i}"><span class="tick">${i + 1}</span>${t}</div>`).join('')}</div>` : '';
    return head() + `<div class="stage">${ghost}</div>${perch(p, side)}<h1>${lines(q.title)}</h1><div class="opts${q.cols ? ' two' : ''}" role="group">${q.opts.map(([b, s], i) => `<button class="opt rise${v === i ? ' on' : ''}" style="--i:${i + 3}" data-a="pick" data-v="${i}" aria-pressed="${v === i}"><b>${b}</b>${s ? `<small>${s}</small>` : ''}<i class="dot">${ic('check', 12)}</i></button>`).join('')}</div>` + cta('Continue', v != null);
  }
  function readout() {
    const a = S.ans, week = [10, 28, 56, 84][a.perDay ?? 1], share = [.05, .3, .75][a.acts ?? 0], did = Math.max(1, Math.round(week * share));
    const say = ['You save plenty. Almost none of it happens.', 'You act on some. The rest gets buried.', 'You already follow through. Let us keep it steady.'][a.acts ?? 0];
    const next = ['We write the next step for you.', 'We turn roughly into exactly.', 'We make the first step small enough to start.'][a.knows ?? 0];
    return head() + `<div class="stage short"></div><h1>${lines(say)}</h1><div class="nums"><div class="rise" style="--i:3"><b data-count="${week}">0</b><small>saved a week</small></div><div class="rise" style="--i:4"><b data-count="${did}">0</b><small>acted on</small></div></div>
      <div class="bars rise" style="--i:5" role="img" aria-label="About ${did} of ${week} reels acted on">${Array.from({ length: 28 }, (_, i) => `<i class="${i < Math.max(1, Math.round(28 * share)) ? 'on' : ''}" style="--i:${i}"></i>`).join('')}</div>
      <p class="sub rise" style="--i:6">${next} Estimated from your four answers.</p>` + cta('See how it works');
  }
  function how() {
    return head() + `<div class="demo" aria-hidden="true"><img class="d-reel" src="photos/cook.jpg" alt=""><svg viewBox="0 0 300 300" preserveAspectRatio="none"><path pathLength="1" d="M84 150 C140 150 120 50 166 50"/><path pathLength="1" d="M84 150 C130 150 130 150 166 150"/><path pathLength="1" d="M84 150 C140 150 120 250 166 250"/></svg>${['Buy the six ingredients', 'Cook it once, slowly', 'Make it again on Sunday'].map((t, i) => `<div class="d-step" style="--i:${i}"><span class="tick">${i + 1}</span><b>${t}</b></div>`).join('')}</div>
      <h1>${lines('One reel in. A few small steps out.')}</h1><p class="sub rise" style="--i:4">Share a reel, say how much it matters, and get a plan sized to your day.</p>` + cta('Continue');
  }
  const V = [
    () => `<button class="skip" data-a="next" aria-label="Quiblee. Tap to continue."></button>`,
    () => `<div class="hero"><h1 class="xl">${lines('You saved it.')} <span class="mslot"></span><br>${lines('Now go do it.')}</h1></div><p class="sub center rise" style="--i:6">Quiblee turns saved reels into steps you can finish today.</p>` + cta('Get started'),
    () => question(2, 'right', 'l'), () => question(3, 'left', 'r'), () => question(4, 'up', 'l'), () => question(5, 'left', 'r'),
    readout, how, () => question(8, 'right', 'l'),
    () => head() + `<div class="stage"></div><div class="center-slot"><div class="slot big" data-quib="front"></div></div><h1 class="center">${lines('Send your first reel.')}</h1><p class="sub center rise" style="--i:4">Paste one link to begin.</p><button class="btn" data-a="first">${ic('plus')} Add a reel</button>`
  ];
  function field() {
    const st = $('.stage', screen), b = st ? box(st) : { y: 80, h: 300 };
    QField.place(onboarded() ? 'gone' : FIELD[S.onb], { W: phone.clientWidth, P: phone.clientHeight, top: b.y, H: b.h, a: S.ans });
    tilesEl.classList.toggle('off', onboarded() || S.onb === 0);
  }
  function countUp() {
    screen.querySelectorAll('[data-count]').forEach(n => {
      const to = +n.dataset.count; if (still.matches) { n.textContent = to; return; }
      const t0 = performance.now(), go = t => { const k = Math.min(1, (t - t0) / 1200); n.textContent = Math.round(to * (1 - Math.pow(1 - k, 4))); if (k < 1 && n.isConnected) requestAnimationFrame(go); }; requestAnimationFrame(go);
    });
  }

  /* ---------- home ---------- */
  function today() {
    const t = todays();
    if (!t.length) return `<div class="empty"><p>Nothing due yet. Turn a reel into a plan and its first step shows up here.</p></div>`;
    return `<div class="float${still.matches ? ' still' : ''}">${t.map(({ r, s }) => `<button class="fcard${s.done ? ' done' : ''}" data-step="${r.id}:${r.steps.indexOf(s)}"><img src="photos/${r.photo}.jpg" alt="" draggable="false"><span><b>${esc(s.t)}</b><small>${esc(r.note)}, ${s.done ? 'done' : s.min + ' min'}</small></span></button>`).join('')}</div>`;
  }
  function week() {
    const now = (new Date().getDay() + 6) % 7, done = S.reels.reduce((n, r) => n + (r.steps || []).filter(s => s.done).length, 0), mins = S.reels.reduce((n, r) => n + (r.steps || []).filter(s => s.done).reduce((m, s) => m + s.min, 0), 0);
    return `<div class="week">${['M', 'T', 'W', 'T', 'F', 'S', 'S'].map((d, i) => `<div class="day${i === now ? ' now' : ''}"><div class="col"><i style="--i:${i};transform:scaleY(${i === now ? Math.min(1, .06 + done * .19) : .06})"></i></div><span>${d}</span></div>`).join('')}</div>
      <div class="stats"><div><b>${done}</b><small>steps done</small></div><div><b>${mins}</b><small>minutes</small></div><div><b>${S.reels.length}</b><small>reels saved</small></div></div><p class="sub">A missed day resets nothing.</p>`;
  }
  function home() {
    const t = todays(), left = t.filter(x => !x.s.done).length, waiting = S.reels.filter(r => !r.steps).length;
    const title = S.tab === 'week' ? 'This week' : left ? `${left} ${left === 1 ? 'step' : 'steps'} today` : t.length ? 'All done today' : waiting ? `${waiting} ${waiting === 1 ? 'reel' : 'reels'} waiting` : 'Your map';
    const tab = (k, l) => `<button class="${S.tab === k ? 'on' : ''}" data-a="tab" data-v="${k}" aria-pressed="${S.tab === k}">${l}</button>`;
    const body = S.tab === 'today' ? today() : S.tab === 'week' ? week() : S.reels.length ? QMap.html(S.reels, { esc, ic }) : `<div class="empty"><p>Reels you add appear here.</p></div>`;
    return `<header class="bar"><h1>${title}</h1><div class="visit"${S.visit ? ` data-quib="${S.visit}"` : ''}></div><button class="round" data-a="settings" aria-label="Settings">${ic('cog-6-tooth')}</button></header>
      <div class="body">${body}${S.tab === 'map' && S.reels.length ? `<div class="zoom"><button data-a="zoom" data-v="1.25" aria-label="Zoom in">${ic('plus', 18)}</button><button data-a="zoom" data-v="0.8" aria-label="Zoom out">${ic('minus', 18)}</button></div>` : ''}</div>
      <nav class="dock"><div class="tabs">${tab('map', 'Map')}${tab('today', 'Today')}${tab('week', 'Week')}</div><button class="add" data-a="add" aria-label="Add a reel">${ic('plus', 22)}</button></nav>`;
  }

  /* ---------- sheets ---------- */
  const PRICES = { starter: { m: '$3.99', y: '$29.99' }, unlimited: { m: '$7.99', y: '$39.99' } };
  const x = `<button class="round close" data-a="close" aria-label="Close">${ic('x-mark')}</button>`;
  const clock = t => `${Math.floor(t / 60)}:${String(t % 60).padStart(2, '0')}`;
  const IDLE_HINT = 'Saving is free. Quiblee reads the link and your words, never the video.';
  const SHEETS = {
    add: s => `<h2>${s.first ? 'Send your first reel' : 'Add a reel'}</h2><p>From Instagram, TikTok or YouTube Shorts.</p>
      <label>Link<input class="field" id="f-link" inputmode="url" autocomplete="off" placeholder="instagram.com/reel/..."></label><label>What is it about?<input class="field" id="f-note" maxlength="40" autocomplete="off" placeholder="Weeknight pasta"></label>
      <p class="hint" id="f-err" role="status">${IDLE_HINT}</p><button class="btn" id="f-save" data-a="save" disabled>Save reel</button>${s.first ? '' : x}`,
    pay: s => { const b = S.billing, sel = s.sel || 'unlimited', r = S.reels.find(q => q.id === s.id), strip = [r.photo, 'hike', 'vinyl', 'type', 'cook', 'jump', 'tea', 'camera'];
      return `<div class="reelstrip" aria-hidden="true"><div>${[...strip, ...strip].map(k => `<img src="photos/${k}.jpg" alt="">`).join('')}</div></div><h2>${s.limit ? 'You used all 10 plans this month' : 'Turn this reel into a plan'}</h2><p>${s.limit ? 'Your reels are safe. Unlimited has no monthly cap.' : 'Saving reels stays free. A pass writes the plans.'}</p>
      <div class="seg" role="group" aria-label="Billing">${[['m', 'Monthly'], ['y', 'Yearly']].map(([k, l]) => `<button class="${b === k ? 'on' : ''}" data-a="bill" data-v="${k}" aria-pressed="${b === k}">${l}</button>`).join('')}</div>
      <div class="passes">${[['starter', 'Starter', '10 plans a month'], ['unlimited', 'Unlimited', b === 'y' ? 'No cap, 7 days free' : 'No cap']].map(([k, n, d]) => `<button class="pass${sel === k ? ' on' : ''}" data-a="sel" data-v="${k}" aria-pressed="${sel === k}"><span><b>${n}</b><small>${d}</small></span><span class="price"><b>${PRICES[k][b]}</b><small>${b === 'y' ? 'a year' : 'a month'}</small></span></button>`).join('')}</div>
      <button class="btn" data-a="buy" data-v="${sel}">${sel === 'unlimited' && b === 'y' ? 'Start 7 days free' : 'Continue'}</button><button class="btn quiet" data-a="close">Not now</button><p class="hint center">Preview only. Nothing is charged.</p>`; },
    weigh: s => { const w = s.w, r = S.reels.find(q => q.id === s.id), trio = (k, arr) => `<div class="seg">${arr.map(([v, l]) => `<button class="${w[k] === v ? 'on' : ''}" data-a="weigh" data-v="${k}:${v}" aria-pressed="${w[k] === v}">${l}</button>`).join('')}</div>`;
      return `<div class="reelhead"><img src="photos/${r.photo}.jpg" alt="" style="--k:${w.size}"><div><small>${esc(r.note)}</small><h2>How much does this matter?</h2></div></div>
      <div class="scale" role="group" aria-label="Importance, 1 to 5">${[1, 2, 3, 4, 5].map(n => `<button class="${n <= w.size ? 'on' : ''}" style="--n:${n}" data-a="weigh" data-v="size:${n}" aria-label="${n} of 5" aria-pressed="${w.size === n}"><i></i></button>`).join('')}</div>
      <div class="ends"><span>Nice to have</span><span>Would change things</span></div><h3>Time per step</h3>${trio('min', [[5, '5 min'], [15, '15 min'], [30, '30 min']])}<h3>Best time</h3>${trio('when', [['morning', 'Morning'], ['midday', 'Midday'], ['evening', 'Evening']])}
      <button class="btn" data-a="write">Write my plan</button>${x}`; },
    step: s => { const { r, st } = find(s.ref); return `<div class="reelhead"><img src="photos/${r.photo}.jpg" alt=""><div><small>${esc(r.note)}</small><h2>${esc(st.t)}</h2></div></div><div class="timer" id="timer">${clock(s.left)}</div><div class="track"><i id="track" style="transform:scaleX(${1 - s.left / (st.min * 60)})"></i></div>
      <div class="pair"><button class="btn soft" data-a="timer">${ic(s.run ? 'pause' : 'play', 18)} ${s.run ? 'Pause' : 'Start'}</button><button class="btn" data-a="done">${ic('check', 18)} Done</button></div><div class="pair"><button class="btn quiet" data-a="smaller">Make it smaller</button><button class="btn quiet" data-a="close">Not today</button></div>${x}`; },
    settings: () => `<h2>Settings</h2><p>${S.pass === 'unlimited' ? 'Unlimited pass' : S.pass ? `Starter pass, ${PLAN_LIMIT - S.used} of ${PLAN_LIMIT} plans left this month` : 'No pass. Saving reels is free.'}</p><button class="row" data-a="credits">Photo credits ${ic('chevron-right', 18)}</button><button class="row" data-a="replay">Replay introduction ${ic('chevron-right', 18)}</button><button class="row" data-a="reset">Erase everything ${ic('chevron-right', 18)}</button>${x}`,
    credits: s => `<h2>Photo credits</h2><p>Photographs from Unsplash.</p><ul class="credits">${(s.list || []).map(([k, who, url]) => `<li><a href="${esc(url)}" target="_blank" rel="noopener">${esc(who)}</a><small>${esc(k)}</small></li>`).join('')}</ul><p class="hint">Icons are Heroicons, by Tailwind Labs.</p>${x}`
  };
  function renderSheet() {
    const s = S.sheet; phone.classList.toggle('sheeted', !!s); sheetEl.classList.toggle('open', !!s);
    if (!s) { sheetEl.innerHTML = ''; sheetEl.dataset.type = ''; return; }
    const same = sheetEl.dataset.type === s.type; sheetEl.dataset.type = s.type;
    if (same) { const p = $('.panel', sheetEl), top = p.scrollTop, f = document.activeElement && document.activeElement.dataset; const key = f && f.a ? `[data-a="${f.a}"][data-v="${f.v || ''}"],[data-a="${f.a}"]:not([data-v])` : null; p.innerHTML = SHEETS[s.type](s); p.classList.add('same'); p.scrollTop = top; const n = key && $(key, p); if (n) n.focus({ preventScroll: true }); return; }
    sheetEl.innerHTML = `<div class="scrim" ${s.first ? '' : 'data-a="close"'}></div><div class="panel" role="dialog" aria-modal="true" tabindex="-1">${SHEETS[s.type](s)}</div>`;
    ($('.field', sheetEl) || $('.panel', sheetEl)).focus({ preventScroll: true });
  }
  const stopTimer = () => { clearInterval(timerId); timerId = null; };
  function open(s) { stopTimer(); S.sheet = s; renderSheet(); placeQuib(); }
  function shut() { stopTimer(); S.sheet = null; renderSheet(); placeQuib(); }

  /* ---------- plans ---------- */
  const HOSTS = [[/(^|\.)instagram\.com\/(reels?|p|tv)\//i, 'Instagram'], [/(^|\.)tiktok\.com\/./i, 'TikTok'], [/(^|\.)(youtube\.com\/shorts\/|youtu\.be\/)/i, 'YouTube']];
  function readLink(v) { try { const u = new URL(/^https?:/i.test(v.trim()) ? v.trim() : 'https://' + v.trim()); const h = HOSTS.find(([re]) => re.test(u.host + u.pathname)); return h ? h[1] : null; } catch (e) { return null; } }
  const PHOTOS = [[/cook|recipe|pasta|food|meal|dinner|bake|bread/i, 'cook'], [/read|book|study|learn/i, 'book'], [/guitar|song|chord|piano/i, 'guitar'], [/music|vinyl|record|playlist/i, 'vinyl'], [/hik|trail|camp|climb/i, 'hike'], [/travel|trip|city|flight/i, 'travel'], [/walk|run|step/i, 'walk'], [/gym|workout|mobility|stretch|stairs|train/i, 'stairs'], [/writ|journal|essay|blog/i, 'type'], [/plan|note|budget|work/i, 'write'], [/photo|camera|film/i, 'camera'], [/coffee|espresso|latte/i, 'coffee'], [/tea|sleep|calm|morning|breath/i, 'tea'], [/skate|board/i, 'skate'], [/honey|sweet|dessert/i, 'honey'], [/friend|party|jump/i, 'jump']];
  const photoFor = note => (PHOTOS.find(([re]) => re.test(note)) || [0, 'cloud'])[1];
  function makeSteps(note, w) {
    const n = Math.min(5, 1 + w.size), m = w.min;
    return [['Watch it again, write down one idea', Math.min(m, 5)], ['Do the smallest version of it', m], ['Set out what you need for next time', Math.min(m, 5)], ['Do it again, a little longer', m + 5], ['Keep it as a habit, or let it go', 5]].slice(0, n).map(([t, min], i) => ({ t, min, done: false, today: i < Math.min(3, Math.ceil(n / 2)) }));
  }
  const settle = () => S.reels.forEach(r => { r.isNew = false; r.fresh = false; });

  /* ---------- actions ---------- */
  const A = {
    next() { if (S.onb <= LAST) { S.onb++; render(); } },
    back() { if (S.onb > 1) { S.onb--; render(); } },
    pick(v, el) {
      S.ans[Q[S.onb].key] = +v;
      screen.querySelectorAll('.opt').forEach(o => { const on = o === el; o.classList.toggle('on', on); o.setAttribute('aria-pressed', on); });
      const gh = $('.ghost', screen); if (gh) gh.className = 'ghost k' + v; $('.btn', screen).disabled = false; look('up', 900); nod('nod'); field();
    },
    first() { S.onb = LAST + 1; render(); open({ type: 'add', first: true }); },
    add() { open({ type: 'add' }); },
    save() {
      const host = readLink($('#f-link').value), note = $('#f-note').value.trim(); if (!host || note.length < 3) return;
      settle(); S.reels.unshift({ id: S.nextId++, host, note, photo: photoFor(note), steps: null, isNew: true }); S.tab = 'map'; QMap.home(); visit('left'); shut(); render();
    },
    reel(v) { const r = S.reels.find(q => q.id === +v); if (!r.steps) return A.plan(v); const i = r.steps.indexOf(current(r)); if (i >= 0) A.step(`${v}:${i}`); },
    plan(v) { const id = +v; if (!S.pass) return open({ type: 'pay', id }); if (S.pass === 'starter' && S.used >= PLAN_LIMIT) return open({ type: 'pay', id, limit: true }); open({ type: 'weigh', id, w: { size: 3, min: 15, when: ['morning', 'midday', 'evening'][S.ans.when ?? 0] } }); },
    bill(v) { S.billing = v; renderSheet(); }, sel(v) { S.sheet.sel = v; renderSheet(); },
    buy(v) { const id = S.sheet.id; S.pass = v; A.plan(id); },
    weigh(v) { const [k, q] = v.split(':'); S.sheet.w[k] = k === 'when' ? q : +q; renderSheet(); },
    write() { const r = S.reels.find(q => q.id === S.sheet.id); settle(); r.steps = makeSteps(r.note, S.sheet.w); r.fresh = true; S.used++; S.tab = 'map'; QMap.home(); visit('up'); shut(); render(); },
    step(v) { const { st } = find(v); if (!st.done) open({ type: 'step', ref: v, left: st.min * 60, run: false }); },
    timer() {
      const s = S.sheet, { st } = find(s.ref); s.run = !s.run; stopTimer();
      if (s.run) timerId = setInterval(() => { s.left = Math.max(0, s.left - 1); const t = $('#timer'), k = $('#track'); if (t) { t.textContent = clock(s.left); k.style.transform = `scaleX(${1 - s.left / (st.min * 60)})`; } if (!s.left) { stopTimer(); s.run = false; renderSheet(); } }, 1000);
      renderSheet();
    },
    smaller() { const s = S.sheet, { st } = find(s.ref); st.min = Math.max(MIN_MINUTES, Math.ceil(st.min / 2)); s.left = st.min * 60; s.run = false; stopTimer(); renderSheet(); },
    done() { const { st } = find(S.sheet.ref); st.done = true; settle(); visit(todays().every(q => q.s.done) ? 'rest' : 'front'); shut(); render(); },
    tab(v) { S.tab = v; render(); }, zoom(v) { if (zoomer) zoomer.zoom(+v); },
    settings() { open({ type: 'settings' }); },
    credits() { fetch('photos/credits.json').then(r => r.json()).then(list => open({ type: 'credits', list })).catch(() => open({ type: 'credits', list: [['', 'The credits list did not load. Close this and try again.', '#']] })); },
    replay() { shut(); S.onb = 0; render(); }, reset() { S = fresh(); QMap.home(); shut(); render(); },
    close() { if (S.sheet && S.sheet.first) return; shut(); }
  };
  phone.addEventListener('click', e => { const el = e.target.closest('[data-a]'); if (el && !el.disabled) A[el.dataset.a](el.dataset.v, el); });
  document.addEventListener('keydown', e => {
    if (!S.sheet) return; if (e.key === 'Escape') A.close();
    if (e.key === 'Tab') { const f = [...sheetEl.querySelectorAll('button:not(:disabled),input,a')], i = f.indexOf(document.activeElement); if (!f.length) return; if (e.shiftKey && i <= 0) { e.preventDefault(); f[f.length - 1].focus(); } else if (!e.shiftKey && i === f.length - 1) { e.preventDefault(); f[0].focus(); } }
  });
  sheetEl.addEventListener('input', () => {
    if (!S.sheet || S.sheet.type !== 'add') return;
    const link = $('#f-link').value.trim(), host = readLink(link), note = $('#f-note').value.trim();
    $('#f-save').disabled = !(host && note.length >= 3);
    $('#f-err').textContent = link && !host ? 'That is not a reel link. Use one from Instagram, TikTok or YouTube Shorts.' : host && note.length < 3 ? `${host} link found. Add a few words about it.` : host ? `${host} link found.` : IDLE_HINT;
  });

  /* ---------- today: photo cards that float and can be thrown ---------- */
  function startDrift() {
    if (drift) { cancelAnimationFrame(drift.raf); drift = null; }
    const area = $('.float:not(.still)', screen); if (!area) return;
    const W = area.clientWidth, H = area.clientHeight, me = drift = { raf: 0 };
    const B = [...area.children].map((el, i) => ({ el, w: el.offsetWidth, h: el.offsetHeight, x: i % 2 ? W - el.offsetWidth - 22 : 22, y: Math.min(H - el.offsetHeight, 10 + i * (H - 150) / Math.max(2, area.children.length)), vx: (i % 2 ? -1 : 1) * .25, vy: .18, held: false }));
    const tick = t => {
      B.forEach((b, i) => {
        if (!b.held) {
          b.vx += Math.sin(t / 1900 + i * 2) * .006; b.vy += Math.cos(t / 2300 + i) * .006;
          B.forEach((o, j) => { if (i === j) return; const dx = (b.x + b.w / 2) - (o.x + o.w / 2), dy = (b.y + b.h / 2) - (o.y + o.h / 2), d = Math.hypot(dx, dy) || 1; if (d < 245) { b.vx += dx / d * .05; b.vy += dy / d * .05; } });
          b.vx *= .975; b.vy *= .975; b.x += b.vx; b.y += b.vy;
          if (b.x < 0) { b.x = 0; b.vx = Math.abs(b.vx) * .6; } if (b.x > W - b.w) { b.x = W - b.w; b.vx = -Math.abs(b.vx) * .6; } if (b.y < 0) { b.y = 0; b.vy = Math.abs(b.vy) * .6; } if (b.y > H - b.h) { b.y = H - b.h; b.vy = -Math.abs(b.vy) * .6; }
        }
        b.el.style.transform = `translate(${b.x}px,${b.y}px) rotate(${Math.max(-9, Math.min(9, b.vx * 2.4 + (i % 2 ? 1.5 : -1.5)))}deg)`;
      });
      me.raf = requestAnimationFrame(tick);
    };
    B.forEach(b => {
      let lx, ly, moved;
      b.el.addEventListener('pointerdown', e => { b.held = true; moved = 0; lx = e.clientX; ly = e.clientY; b.vx = b.vy = 0; b.el.setPointerCapture(e.pointerId); b.el.classList.add('drag'); });
      b.el.addEventListener('pointermove', e => { if (!b.held) return; b.vx = e.clientX - lx; b.vy = e.clientY - ly; b.x += b.vx; b.y += b.vy; moved += Math.hypot(b.vx, b.vy); lx = e.clientX; ly = e.clientY; });
      b.el.addEventListener('pointerup', () => { if (!b.held) return; b.held = false; b.el.classList.remove('drag'); if (moved < TAP_SLOP) A.step(b.el.dataset.step); });
      b.el.addEventListener('pointercancel', () => { b.held = false; b.el.classList.remove('drag'); });
      b.el.addEventListener('click', e => { if (e.detail === 0) A.step(b.el.dataset.step); });
    });
    me.raf = requestAnimationFrame(tick);
  }
  screen.addEventListener('click', e => { const c = e.target.closest('.float.still .fcard'); if (c) A.step(c.dataset.step); });

  /* ---------- render ---------- */
  function render() {
    clearTimeout(introTimer);
    phone.dataset.view = onboarded() ? 'home' : 'onb'; phone.dataset.slide = S.onb;
    screen.innerHTML = onboarded() ? home() : V[S.onb]();
    if (S.onb === 0) { mark.classList.remove('play'); void mark.offsetWidth; mark.classList.add('play'); introTimer = setTimeout(() => { if (S.onb === 0) A.next(); }, still.matches ? INTRO_STILL_MS : INTRO_MS); } else mark.classList.remove('play');
    zoomer = onboarded() && S.tab === 'map' ? QMap.mount(screen) : null;
    startDrift(); countUp(); place();
  }
  function place() { field(); placeQuib(); placeMark(); }
  addEventListener('resize', place); if (document.fonts) document.fonts.ready.then(place);
  render();
  window.__quiblee = { get state() { return S; }, go(change) { change(S); render(); } };
})();
