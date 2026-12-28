/* The photo field: twelve photographs that stay on screen for the whole introduction and
   rearrange themselves to say what each slide is asking. */
(() => {
  'use strict';
  const KEYS = ['book', 'vinyl', 'cook', 'skate', 'camera', 'hike', 'guitar', 'walk', 'tea', 'type', 'stairs', 'jump'];
  const BASE_W = 108, BASE_H = 140;
  const el = document.getElementById('tiles');
  el.innerHTML = KEYS.map((k, i) => `<div class="t" style="--i:${i}"><div class="tf" style="--d:${(6 + (i * 1.7) % 4).toFixed(1)}s;--l:-${(i * 1.3).toFixed(1)}s;--a:${i % 2 ? 1 : -1}"><img src="photos/${k}.jpg" alt=""></div></div>`).join('');
  const nodes = [...el.children];

  const SCATTER = [[.11, .13], [.40, .07], [.74, .11], [.98, .17], [.24, .27], [.58, .23], [.02, .31], [.88, .285], [.05, .68], [.33, .74], [.66, .71], [.95, .66]];
  const JITTER = [-9, 6, -4, 10, 3, -7, 8, -3, 5, -10, 4, -6];
  const grid = (i, n, cols, W, top, H, gap = 10) => {
    const rows = Math.ceil(n / cols), k = Math.min((W - 48 - gap * (cols - 1)) / cols / BASE_W, (H - 12 - gap * (rows - 1)) / rows / BASE_H);
    const r = Math.floor(i / cols), c = i % cols, inRow = Math.min(cols, n - r * cols), w = BASE_W * k + gap, h = BASE_H * k + gap;
    return { x: W / 2 + (c - (inRow - 1) / 2) * w, y: top + H / 2 + (r - (rows - 1) / 2) * h, s: k };
  };

  /* Each layout returns where photo `i` goes. b is blur in px, o opacity, g grayscale 0 to 1. */
  const LAYOUTS = {
    gone: (i, { W, P }) => ({ x: W / 2 + (SCATTER[i][0] - .5) * W * 1.7, y: P * .5 + (SCATTER[i][1] - .45) * P * 1.5, s: .5, r: JITTER[i] * 2, b: 14, o: 0 }),
    scatter: (i, { W, P }) => ({ x: SCATTER[i][0] * W, y: SCATTER[i][1] * P, s: [.62, .5, .72, .56, .7, .52, .6, .66, .7, .54, .62, .58][i], r: JITTER[i], b: [0, 2, 0, 1, 0, 3, 1, 0, 0, 2, 0, 1][i] }),
    pile: (i, { W, top, H, a }) => {
      const spread = [1, .62, .3][a.sends] ?? .62, n = [12, 8, 4][a.sends] ?? 8, t = i * 2.4, s = Math.min(.92, H / 215);
      return i < n ? { x: W / 2 + Math.cos(t) * W * .27 * spread * (.4 + i / 14), y: top + H / 2 + Math.sin(t) * H * .2 * spread, s, r: JITTER[i] * 1.5, z: i } : { x: W / 2, y: top + H / 2, s: s * .8, r: 0, o: 0, b: 8 };
    },
    count: (i, { W, top, H, a }) => { const n = [2, 4, 8, 12][a.perDay] ?? 4; return i < n ? { ...grid(i, n, n <= 4 ? n : n === 8 ? 4 : 4, W, top, H), r: 0 } : { ...grid(i, 12, 4, W, top, H), s: .3, o: 0, b: 10 }; },
    acted: (i, { W, top, H, a }) => { const n = [1, 4, 9][a.acts] ?? 1, on = [5, 2, 7, 0, 9, 11, 3, 8, 6].slice(0, n).includes(i); return { ...grid(i, 12, 6, W, top, H, 8), r: 0, b: on ? 0 : 3.5, g: on ? 0 : 1, o: on ? 1 : .38 }; },
    next: (i, { W, top, H, a }) => i === 2 ? { x: W * .27, y: top + H / 2, s: Math.min(1.12, (H - 16) / BASE_H), r: -3, b: [6, 3, 0][a.knows] ?? 4, z: 3 } : LAYOUTS.gone(i, { W, P: 900 }),
    strip: (i, { W, top }) => ({ x: ((i + .5) / 12) * (W * 1.5) - W * .25, y: top + 48, s: .5, r: 0 }),
    dayline: (i, { W, top, H, a }) => { const t = a.when ?? 1, on = [1, 5, 9][t]; const d = i - on; return { x: W / 2 + d * W * .235, y: top + H / 2 + Math.abs(d) * 5, s: d === 0 ? Math.min(1.12, (H - 20) / BASE_H) : .62, r: d * 2, b: Math.min(8, Math.abs(d) * 2.4), o: Math.max(0, 1 - Math.abs(d) * .3), z: 10 - Math.abs(d) }; },
    orbit: (i, { W, top, H }) => { const t = (i / 12) * Math.PI * 2 - .4; return { x: W / 2 + Math.cos(t) * W * .47, y: top + H * .5 + Math.sin(t) * H * .39, s: .44, r: JITTER[i], b: 1.5, o: .9 }; }
  };

  function place(name, ctx) {
    nodes.forEach((n, i) => {
      const p = LAYOUTS[name](i, ctx);
      n.style.transform = `translate(${p.x - BASE_W / 2}px, ${p.y - BASE_H / 2}px) rotate(${p.r || 0}deg) scale(${p.s})`;
      n.style.opacity = p.o ?? 1;
      n.style.zIndex = p.z ?? 0;
      n.style.filter = `blur(${p.b || 0}px) grayscale(${p.g || 0})`;
    });
  }
  window.QField = { place, el };
})();
