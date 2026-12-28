/* The map: a blank canvas you can drag and zoom. Every reel is a photo with its steps wired below it. */
(() => {
  'use strict';
  const COL = 236, TILE_W = 148, TILE_H = 184, STEP_H = 92, FIRST = 44, MIN_Z = .45, MAX_Z = 1.6;
  const clamp = (v, a, b) => Math.max(a, Math.min(b, v));

  function layout(reels) {
    return reels.map((r, c) => {
      const x = c * COL, y = c % 2 ? 34 : 0;
      const steps = (r.steps || []).map((s, i) => ({ s, i, x: x + (i % 2 ? 16 : -4), y: y + TILE_H + FIRST + i * STEP_H }));
      return { r, x, y, steps };
    });
  }
  const wire = (x1, y1, x2, y2) => `M${x1} ${y1} C${x1} ${(y1 + y2) / 2} ${x2} ${(y1 + y2) / 2} ${x2} ${y2}`;

  function html(reels, h) {
    const cols = layout(reels);
    const wires = cols.map(({ r, x, y, steps }) => {
      const pts = [[x + 102, y + TILE_H], ...steps.map(s => [s.x + 102, s.y])];
      if (!r.steps) return `<path class="w dash" d="${wire(x + 102, y + TILE_H, x + 102, y + TILE_H + 36)}"/>`;
      return steps.map((s, i) => { const a = i ? [pts[i][0], pts[i][1] + 66] : pts[0]; return `<path class="w${s.s.done ? ' done' : ''}${r.fresh ? ' draw' : ''}" pathLength="1" style="--i:${i}" d="${wire(a[0], a[1], pts[i + 1][0], pts[i + 1][1])}"/>`; }).join('');
    }).join('');
    const nodes = cols.map(({ r, x, y, steps }) => {
      const cur = (r.steps || []).find(s => !s.done);
      return `<button class="reel${r.isNew ? ' new' : ''}${r.steps ? '' : ' held'}" style="left:${x + 28}px;top:${y}px" data-a="reel" data-v="${r.id}"><img src="photos/${r.photo}.jpg" alt="" draggable="false"><span><b>${h.esc(r.note)}</b><small>${r.host}</small></span></button>`
        + (r.steps ? '' : `<button class="unlock" style="left:${x + 28}px;top:${y + TILE_H + 36}px" data-a="plan" data-v="${r.id}">${h.ic('sparkles', 16)} Make a plan</button>`)
        + steps.map(({ s, i, x: sx, y: sy }) => `<button class="step${s.done ? ' done' : s === cur ? ' cur' : ' later'}${r.fresh ? ' fresh' : ''}" style="left:${sx}px;top:${sy}px;--i:${i}" data-a="step" data-v="${r.id}:${i}"><span class="tick">${s.done ? h.ic('check', 12) : i + 1}</span><span><b>${h.esc(s.t)}</b><small>${s.done ? 'Done' : s.min + ' min'}</small></span></button>`).join('');
    }).join('');
    return `<div class="canvas" tabindex="0" aria-label="Map of your reels. Drag to move, use the buttons to zoom."><div class="world"><svg class="wires" width="1" height="1" aria-hidden="true">${wires}</svg>${nodes}</div></div>`;
  }

  const view = { x: 0, y: 0, z: 1, set: false };
  function mount(root, onTap) {
    const canvas = root.querySelector('.canvas'); if (!canvas) return;
    const world = canvas.querySelector('.world'), pts = new Map(); let moved = 0, gap = 0;
    const apply = ease => { world.classList.toggle('ease', !!ease); world.style.transform = `translate(${view.x}px,${view.y}px) scale(${view.z})`; canvas.style.backgroundPosition = `${view.x}px ${view.y}px`; canvas.style.backgroundSize = `${24 * view.z}px ${24 * view.z}px`; };
    const zoomAt = (z, cx, cy, ease) => { const n = clamp(z, MIN_Z, MAX_Z), k = n / view.z; view.x = cx - (cx - view.x) * k; view.y = cy - (cy - view.y) * k; view.z = n; apply(ease); };
    if (!view.set) { view.x = Math.max(12, (canvas.clientWidth - 204) / 2); view.y = 18; view.z = 1; view.set = true; }
    apply();
    canvas.addEventListener('pointerdown', e => { pts.set(e.pointerId, [e.clientX, e.clientY]); if (pts.size === 1) moved = 0; gap = 0; });
    canvas.addEventListener('pointermove', e => {
      const p = pts.get(e.pointerId); if (!p) return;
      const dx = e.clientX - p[0], dy = e.clientY - p[1]; pts.set(e.pointerId, [e.clientX, e.clientY]); moved += Math.hypot(dx, dy);
      if (moved > 6 && !canvas.hasPointerCapture(e.pointerId)) canvas.setPointerCapture(e.pointerId);
      if (pts.size === 1) { view.x += dx; view.y += dy; apply(); return; }
      const [a, b] = [...pts.values()], g = Math.hypot(a[0] - b[0], a[1] - b[1]), r = canvas.getBoundingClientRect();
      if (gap) zoomAt(view.z * g / gap, (a[0] + b[0]) / 2 - r.left, (a[1] + b[1]) / 2 - r.top); gap = g;
    });
    const up = e => { pts.delete(e.pointerId); gap = 0; };
    canvas.addEventListener('pointerup', up); canvas.addEventListener('pointercancel', up);
    canvas.addEventListener('click', e => { if (moved > 6) { e.stopPropagation(); e.preventDefault(); moved = 0; } }, true);
    canvas.addEventListener('wheel', e => { e.preventDefault(); const r = canvas.getBoundingClientRect(); zoomAt(view.z * (e.deltaY < 0 ? 1.08 : .92), e.clientX - r.left, e.clientY - r.top); }, { passive: false });
    canvas.addEventListener('keydown', e => { const d = { ArrowLeft: [40, 0], ArrowRight: [-40, 0], ArrowUp: [0, 40], ArrowDown: [0, -40] }[e.key]; if (d && e.target === canvas) { view.x += d[0]; view.y += d[1]; apply(true); } });
    return { zoom: k => zoomAt(view.z * k, canvas.clientWidth / 2, canvas.clientHeight / 2, true) };
  }
  window.QMap = { html, mount, home() { view.set = false; } };
})();
