// Draws one Addon Overlap window from dump.lua's JSON (UI.BuildBlocks output), the way UI.lua's Create / Render /
// Confirm / ShowCopy lay it out. CSS pixels are the game's UI units; make.sh shoots the page at device scale 1.2, the
// UI scale of the screenshots the pictures in assets/ were cut from. The font is the chat font the window uses.
const W = 860, H = 670;
const ACCENT = [0.2, 0.8, 1], GRAY = [0.55, 0.55, 0.55], WHITE = [1, 1, 1];
const STATUS = { conflict: [1, 0.36, 0.36], maybe: [1, 0.64, 0.12], similar: [1, 0.82, 0.3], single: [0.35, 0.84, 0.35],
  off: GRAY, none: GRAY };
const FONTS = { Title: [20, [0.2, 0.8, 1]], Section: [16, [0.2, 0.8, 1]], Head: [15, [1, 1, 1]], Name: [14, [1, 1, 1]],
  Body: [14, [0.92, 0.92, 0.92]], Detail: [13, [0.85, 0.85, 0.85]], Small: [13, [0.72, 0.72, 0.72]],
  Chip: [22, [1, 1, 1]], Code: [12, [0.86, 0.9, 0.97], 'JBM'], CodeDim: [12, [0.6, 0.62, 0.66], 'JBM'] };
const TEX = { 'Interface\\COMMON\\Indicator-Red': 'dot_red', 'Interface\\COMMON\\Indicator-Yellow': 'dot_yellow',
  'Interface\\COMMON\\Indicator-Green': 'dot_green', 'Interface\\COMMON\\Indicator-Gray': 'dot_gray',
  'Interface\\Buttons\\UI-PlusButton-Up': 'fold_plus', 'Interface\\Buttons\\UI-MinusButton-Up': 'fold_minus' };
const PX = 1 / 1.2; // one screen pixel in units
const HF = 1.06; // a font string's height in the game, per line, for its size

// text colors as the game showed them in the screenshots (sampled there); others by a curve fit to them
const SHOWN = { '33ccff': [0, 226, 255], 'ff5c5c': [255, 85, 95], 'ffffff': [236, 236, 236], 'b8b8b8': [212, 212, 212],
  '8c8c8c': [160, 160, 161], '5ad75a': [32, 255, 96], 'ff7070': [255, 115, 124], 'ffd200': [255, 237, 0],
  'ffd100': [255, 236, 0], '7fb8ff': [118, 204, 255], 'c0a0ff': [219, 174, 255], 'dbe6f7': [214, 229, 251],
  'ff7373': [255, 119, 128], '999ea8': [179, 185, 199], 'ffd24d': [255, 236, 77], 'ffa31f': [255, 178, 24],
  'ffa21f': [255, 178, 24], 'ff9050': [255, 152, 84], '73ff73': [96, 255, 120], '66ff66': [84, 255, 110] };
const CURVE = [[0, 0], [92, 90], [112, 118], [140, 160], [154, 179], [184, 212], [204, 226], [210, 237], [216, 236],
  [255, 236]];
function curve(v) {
  for (let i = 1; i < CURVE.length; i++) {
    const [x0, y0] = CURVE[i - 1], [x1, y1] = CURVE[i];
    if (v <= x1) return Math.round(y0 + (y1 - y0) * (v - x0) / (x1 - x0));
  }
  return 236;
}
function shown(hex) {
  hex = hex.toLowerCase();
  if (SHOWN[hex]) return SHOWN[hex];
  const c = [0, 2, 4].map(i => parseInt(hex.substr(i, 2), 16));
  const gray = Math.max(...c) - Math.min(...c) < 8;
  return gray ? c.map(curve) : c.map(v => v >= 250 ? 255 : curve(v));
}
const hex2 = c => c.map(v => Math.round(v * 255).toString(16).padStart(2, '0')).join('');
const rgb = (c, a) => `rgba(${Math.round(c[0] * 255)},${Math.round(c[1] * 255)},${Math.round(c[2] * 255)},${a == null ? 1 : a})`;
const trgb = c => { const v = shown(hex2(c)); return `rgb(${v[0]},${v[1]},${v[2]})`; };
const esc = s => s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');

// the game's text markup: |cffRRGGBB … |r colors, |Tpath:w:h|t pictures
function wow(s) {
  let out = '', depth = 0, i = 0;
  while (i < s.length) {
    if (s[i] === '|') {
      const n = s[i + 1];
      if (n === 'c' && /^[0-9a-fA-F]{8}$/.test(s.substr(i + 2, 8))) {
        const v = shown(s.substr(i + 4, 6)); out += `<span style="color:rgb(${v[0]},${v[1]},${v[2]})">`; depth++; i += 10; continue;
      }
      if (n === 'r') { if (depth > 0) { out += '</span>'; depth--; } i += 2; continue; }
      if (n === 'T') {
        const j = s.indexOf('|t', i), spec = s.substring(i + 2, j).split(':'), name = TEX[spec[0]];
        const a = ASSETS[name];
        out += `<img class="ico" src="${a.src}" style="width:${a.w * PX}px;height:${a.h * PX}px">`;
        i = j + 2; continue;
      }
      if (n === '|') { out += '|'; i += 2; continue; }
    }
    out += esc(s[i]); i++;
  }
  while (depth-- > 0) out += '</span>';
  return out;
}

function box(parent, x, y, w, h, css) {
  const d = document.createElement('div');
  d.style.cssText = `position:absolute;left:${x}px;top:${y}px;width:${w}px;height:${h}px;` + (css || '');
  parent.appendChild(d);
  return d;
}
function img(parent, name, x, y, alpha) {
  const a = ASSETS[name], d = document.createElement('img');
  d.src = a.src;
  d.style.cssText = `position:absolute;left:${x}px;top:${y}px;width:${a.w * PX}px;height:${a.h * PX}px;`
    + (alpha != null ? `opacity:${alpha};` : '');
  parent.appendChild(d);
  return d;
}

// a font string: w = 0 is one line as wide as its text. Returns its height as the game counts it, and its width.
function T(parent, font, x, y, w, text, o) {
  o = o || {};
  const [size, color, fam] = FONTS[font], sp = o.spacing == null ? 3 : o.spacing;
  const d = document.createElement('div');
  d.className = 't';
  d.style.cssText = `left:${x}px;top:${y - sp / 2}px;font-size:${fam ? size * 1.05 : size}px;line-height:${size * HF + sp}px;`
    + `color:${o.color ? trgb(o.color) : trgb(color)};font-family:${fam || 'Chat'};`
    + (w > 0 ? `width:${w}px;` : 'white-space:pre;')
    + (o.justify === 'RIGHT' ? 'text-align:right;' : o.justify === 'CENTER' ? 'text-align:center;' : '')
    + (o.nonSpace ? 'overflow-wrap:anywhere;' : '')
    + (o.alpha != null ? `opacity:${o.alpha};` : '');
  d.innerHTML = wow(text);
  parent.appendChild(d);
  const lines = text === '' ? 1 : Math.max(1, Math.round(d.offsetHeight / (size * HF + sp)));
  return { h: lines * size * HF + (lines - 1) * sp, w: Math.ceil(d.getBoundingClientRect().width) + 1, el: d };
}

// UIPanelButtonTemplate, from the screenshots: frame x, y, w, h; the picture sits a pixel or two inside
function Button(parent, kind, x, y, w, label, color) {
  const h = kind === 'top' ? 24 : 22;
  const ins = kind === 'top' ? [1.2, 2.2, 0, 1.2] : [0.3, 0, 0.3, 1.7]; // top right bottom left
  const f = box(parent, x, y, w, h);
  box(f, ins[3], ins[0], w - ins[1] - ins[3], h - ins[0] - ins[2],
    `border-style:solid;border-width:0 ${10 * PX}px;border-image:url(${ASSETS['btn_' + kind].src}) 0 10 fill / 0 ${10 * PX}px stretch;box-sizing:border-box;`);
  const t = T(f, 'Body', 0, 0, w, label, { color, justify: 'CENTER', spacing: 0 });
  t.el.style.fontSize = '13px'; t.el.style.lineHeight = '13px';
  t.el.style.top = ((h - 13) / 2 - 0.4) + 'px';
  return f;
}

const GOLD = [1, 0.82, 0], DANGER = [1, 0.45, 0.45], GOOD = [0.45, 1, 0.45];
const BTN_COLOR = { primary: GOLD, danger: DANGER, good: GOOD };

// a check box with its label, right of x
function Check(parent, x, cy, label, on) {
  const cb = { x, y: cy - 12 };
  // the picture: the box's center at the frame's center
  img(parent, on ? 'check_on' : 'check_off', cb.x + 12 - 14 * PX, cb.y + 12 - 18.5 * PX);
  const t = T(parent, 'Body', cb.x + 24 + 2, cy - 7, 0, label);
  return cb.x + 24 + 2 + t.w - 1;
}

function ScrollBar(parent, x, yTop, yBottom, frac, scrolls) {
  const upOn = scrolls && frac > 0.001, downOn = scrolls && frac < 0.999;
  img(parent, upOn ? 'scroll_up_on' : 'scroll_up_off', x, yTop);
  img(parent, downOn ? 'scroll_down_on' : 'scroll_down_off', x, yBottom);
  const t0 = yTop + 31 * PX, t1 = yBottom - 24 * PX;
  img(parent, 'scroll_thumb', x + 3 * PX, t0 + (scrolls ? frac : 0) * (t1 - t0) - 4 * PX);
}

// ------------------------------------------------------------------------------------------------ the list
const PAD_X = 14, PAD_R = 12, CARD_GAP = 10, ACT_W = 96, ACT_H = 22, ACT_GAP = 4, ACTIONS_W = 2 * ACT_W + 10 + 8;
const CODE_PAD = 5, CODE_H = 18;

function codeTokens(code) {
  const out = []; let start = 0;
  while (start < code.length) {
    const m = /[.,]/.exec(code.slice(start));
    if (!m) { out.push(code.slice(start)); break; }
    let e = start + m.index + 1;
    while (code[e] === ' ') e++;
    out.push(code.slice(start, e));
    start = e;
  }
  return out;
}

function RenderList(content, blocks, width) {
  let y = 4, card = null, dim = false;
  const marks = { cards: {}, sections: {} };
  const A = a => dim ? a * 0.5 : a;
  const tex = (x, yy, w, h, c, a) => box(content, x, yy, w, h, `background:${rgb(c, A(a))};`);
  const text = (font, x, yy, w, s, o) => T(content, font, x, yy, w, s, Object.assign({ alpha: dim ? 0.5 : null }, o));
  const place = (act, right, top) => {
    Button(content, 'act', 806 + right - ACT_W, top, ACT_W, act.label, BTN_COLOR[act.style || 'primary']);
  };
  function closeCard() {
    if (!card) return;
    const h = y - card.top;
    tex(0, card.top, width, h, WHITE, 0.045).style.zIndex = -2;
    tex(0, card.top, 3, h, card.rgb, 0.9);
    if (card.key) marks.cards[card.key].bottom = y;
    y += CARD_GAP; card = null; dim = false;
  }
  function partLine(p, x, yy, w) {
    if (!p.code) return text('Detail', x, yy, w, p.text, { spacing: 4 }).h;
    const items = [];
    if (p.label) items.push({ text: p.label });
    items.push({ code: p.code, dim: p.dim });
    if (p.tail) items.push({ text: p.tail });
    let cx = x, top = yy, lineH = CODE_H;
    for (const it of items) {
      if (it.text) {
        let t = text('Detail', cx, top, 0, it.text), tw = t.w, h = t.h;
        if (cx > x && cx + tw > x + w) { top += lineH + 4; cx = x; lineH = CODE_H; }
        t.el.remove();
        if (tw > w) { t = text('Detail', cx, top + 2, w, it.text); tw = w; h = t.h; }
        else t = text('Detail', cx, top + 2, 0, it.text);
        lineH = Math.max(lineH, h + 2);
        cx += tw + 6;
      } else {
        const font = it.dim ? 'CodeDim' : 'Code';
        let t = text(font, cx, top, 0, it.code), tw = t.w, h = t.h, boxW = tw + 2 * CODE_PAD, s = it.code;
        if (cx > x && cx + boxW > x + w) { top += lineH + 4; cx = x; lineH = CODE_H; }
        t.el.remove();
        let wrapW = 0;
        if (boxW > w) {
          boxW = w; tw = w - 2 * CODE_PAD; wrapW = tw;
          const lines = []; let cur = '';
          for (const tok of codeTokens(s)) {
            if (cur === '') { cur = tok; continue; }
            const m = text(font, 0, 0, 0, cur + tok); const mw = m.w; m.el.remove();
            if (mw > tw) { lines.push(cur.replace(/\s+$/, '')); cur = tok; } else cur += tok;
          }
          lines.push(cur); s = lines.join('\n');
        }
        const probe = text(font, 0, 0, wrapW, s, { nonSpace: !!wrapW }); h = probe.h; probe.el.remove();
        const boxH = Math.max(CODE_H, h + 6);
        tex(cx, top, boxW, boxH, WHITE, 0.16);
        box(content, cx + 1, top + 1, boxW - 2, boxH - 2, `background:rgba(21,22,24,${A(1)});`);
        text(font, cx + CODE_PAD, top + Math.floor((boxH - h) / 2), wrapW, s, { nonSpace: !!wrapW });
        lineH = Math.max(lineH, boxH);
        cx += boxW + 6;
      }
    }
    return top + lineH - yy;
  }
  blocks.forEach((b, i) => {
    if (b.kind !== 'entry') closeCard();
    if (b.kind === 'legend' || b.kind === 'empty') {
      card = { top: y, rgb: b.kind === 'legend' ? ACCENT : GRAY };
      y += 12;
      y += text(b.kind === 'legend' ? 'Detail' : 'Small', PAD_X, y, width - PAD_X - PAD_R, b.text, { spacing: 4 }).h;
      y += 12;
      closeCard();
    } else if (b.kind === 'section') {
      if (i > 0) y += 10;
      marks.sections[b.text.replace(/\s*\|c.*$/, '')] = y;
      y += text('Section', 2, y, width - 4, b.text).h + 2;
      if (b.sub) y += text('Small', 2, y, width - 4, b.sub).h;
      y += 6;
      tex(2, y, width - 4, 1, ACCENT, 0.35);
      y += 12;
    } else if (b.kind === 'head') {
      card = { top: y, rgb: STATUS[b.status] || GRAY, key: b.catKey };
      marks.cards[b.catKey] = { top: y };
      dim = !!b.dim;
      y += 12;
      let right = 110, bx = -(806 - width) - PAD_R, nHead = 0;
      for (const act of [b.mute, b.dismiss]) {
        if (act) {
          place(act, bx, y - 3);
          bx -= ACT_W + ACT_GAP;
          right += ACT_W + (nHead === 0 ? 8 : ACT_GAP);
          nHead++;
        }
      }
      const h = text('Head', PAD_X, y, width - PAD_X - PAD_R - right, b.head).h;
      if (b.count) text('Small', width - PAD_R - right, y + 2, 110, b.count, { justify: 'RIGHT' });
      y += Math.max(h, nHead > 0 ? ACT_H - 3 : 0);
      if (b.clash) { y += 4; y += text('Detail', PAD_X, y, width - PAD_X - PAD_R, b.clash).h; }
      if (b.muteNote) { y += 4; y += text('Small', PAD_X, y, width - PAD_X - PAD_R, b.muteNote).h; }
      y += 10;
    } else if (b.kind === 'entry') {
      let x;
      if (b.first) { tex(PAD_X, y, width - PAD_X - PAD_R, 1, WHITE, 0.08); y += 10; x = PAD_X; }
      else { y -= 4; x = PAD_X + 18; }
      const textW = width - x - PAD_R - ACTIONS_W;
      const name = b.first ? b.name : ('|cff8c8c8c+|r  ' + b.name);
      const h = text('Name', x, y, textW, name).h;
      let py = y + h + 4;
      for (const p of b.parts || []) py += partLine(p, x + 12, py, textW - 12) + 4;
      let rowH = py - 4 - y;
      const acts = b.actions || [];
      if (acts.length > 0) {
        let bx = -(806 - width) - PAD_R;
        for (let j = acts.length - 1; j >= 0; j--) {
          place(acts[j], bx, y - 3);
          bx -= ACT_W + (acts[j].style === 'danger' ? 10 : ACT_GAP);
        }
        if (rowH < ACT_H - 3) rowH = ACT_H - 3;
      }
      y += rowH + 10;
    }
  });
  closeCard();
  return { height: y + 8, marks };
}

// ------------------------------------------------------------------------------------------------ dialogs
function Confirm(root, c) {
  const CW = 480, cw = CW - 36;
  const f = box(root, 0, 0, CW, 10, `background:rgb(26,28,33);box-sizing:border-box;`
    + `border:${PX}px solid ${rgb(c.border, c.border[3])};z-index:5;`);
  let y = 18;
  for (const b of c.blocks) {
    if (b.text != null) y += T(f, 'Body', 18, y, cw, b.text, { spacing: 4 }).h + 10;
    else if (b.code != null) {
      const probe = T(f, 'Code', 0, 0, cw - 2 * CODE_PAD - 4, b.code, { spacing: 4, nonSpace: true }); const h = probe.h;
      probe.el.remove();
      box(f, 18, y, cw, h + 10, `background:${rgb(WHITE, 0.16)};`);
      box(f, 19, y + 1, cw - 2, h + 8, `background:rgb(21,22,24);`);
      T(f, 'Code', 18 + CODE_PAD + 2, y + 5, cw - 2 * CODE_PAD - 4, b.code, { spacing: 4, nonSpace: true });
      y += h + 10 + 5;
    } else if (b.note != null) y += T(f, 'Small', 30, y, cw - 12, b.note, { spacing: 4 }).h + 10;
  }
  const FH = y + 46;
  f.style.height = FH + 'px';
  f.style.left = (W / 2 - CW / 2) + 'px';
  f.style.top = (H / 2 - 80 - FH / 2) + 'px';
  const n = c.buttons.length;
  let x = 18;
  c.buttons.forEach((b, i) => {
    let bx;
    if (i === n - 1) bx = CW - 18 - b.width;
    else { bx = x; x += b.width + 8; }
    Button(f, 'top', bx, FH - 16 - 24, b.width, b.label, GOLD);
  });
}

function CopyWindow(root, text) {
  const CW = 760, CH = 520;
  const f = box(root, W / 2 - CW / 2, H / 2 - 20 - CH / 2, CW, CH, `background:rgb(24,25,29);`
    + `box-sizing:border-box;border:${PX}px solid rgb(0,196,250);z-index:5;overflow:hidden;`);
  T(f, 'Small', 14, 12, 0, 'The text is selected: press Ctrl+C to copy it. Esc closes this window.');
  img(f, 'close', CW - 32 * PX, 1 * PX);
  const sf = box(f, 12, 36, CW - 12 - 34, CH - 36 - 12, 'overflow:hidden;');
  const t = T(sf, 'Body', 0, 0, 700, text, { spacing: 2 });
  t.el.innerHTML = t.el.innerHTML.split('\n').map(l => `<span class="sel">${l}</span>`).join('\n');
  ScrollBar(f, CW - 34 + 2.7, 36 - 2.5, CH - 12 - 18.5, 0, true);
}

// ------------------------------------------------------------------------------------------------ the window
function Render(shot) {
  const win = document.getElementById('win');
  // title, close button
  const title = T(win, 'Title', 16, 14, 0, 'Addon Overlap');
  T(win, 'Small', 16 + title.w - 1 + 10, 14 + 20 - 2 - 13, 0, 'addons that do the same job');
  img(win, 'close', 999 * PX, 1 * PX);
  // counts
  const labels = ['Conflicts', 'Possible', 'Similar'], st = ['conflict', 'maybe', 'similar'];
  let cx = 16;
  shot.chips.forEach((n, i) => {
    const on = n > 0, c = on ? STATUS[st[i]] : GRAY;
    const chip = box(win, cx, 46, 124, 40, `background:${rgb(c, on ? 0.14 : 0.05)};box-sizing:border-box;`
      + `border:${PX}px solid ${rgb(c, on ? 0.75 : 0.3)};`);
    const num = T(chip, 'Chip', 12 - PX, 9, 0, String(n), { color: c, spacing: 0 });
    T(chip, 'Name', 12 - PX + num.w - 1 + 8, 13 - PX, 0, labels[i], { spacing: 0 });
    cx += 124 + 8;
  });
  T(win, 'Small', cx - 8 + 18, 46 + 20 - 15, W - 16 - (3 * 124 + 16 + 16) - 18, shot.info1 + '\n' + shot.info2,
    { spacing: 4 });
  // buttons
  const row = [['Scan again', 110], ['Copy as text', 120], ['Copy report', 110], [shot.help, 100], [shot.fold, 110]];
  let bx = 14;
  row.forEach(([l, w], i) => { Button(win, 'top', bx, 98, w, l, GOLD); bx += w + 8; });
  Button(win, 'top', bx - 8 + 20, 98, 110, 'Reload UI', shot.reload ? [0.4, 1, 0.4] : GOLD);
  Button(win, 'top', W - 16 - 120, 98, 120, 'Clear history', GOLD);
  // filters
  const show = T(win, 'Small', 18, 138, 0, 'Show:');
  let x = 18 + show.w - 1 + 8;
  x = Check(win, x, 138 + 6.5, 'Only duplicates', shot.checks[0]) + 18;
  x = Check(win, x, 138 + 6.5, 'Weak hints', shot.checks[1]) + 18;
  Check(win, x, 138 + 6.5, 'Disabled addons', shot.checks[2]);
  box(win, 12, 162, W - 24, 1, `background:${rgb(ACCENT, 0.3)};`);
  // the list
  const vpW = W - 36 - 14, vpH = H - 14 - 170;
  const vp = box(win, 14, 170, vpW, vpH, 'overflow:hidden;');
  const content = box(vp, 0, 0, W - 54, 10, 'z-index:0;');
  const { height, marks } = RenderList(content, shot.blocks, W - 54 - 2);
  const max = Math.max(0, height - vpH);
  let scroll = 0;
  const s = shot.scroll;
  if (s && s.card && marks.cards[s.card]) scroll = marks.cards[s.card].top - 4;
  if (s && s.section && marks.sections[s.section] != null) scroll = marks.sections[s.section] - 4;
  if (s && s.bottom) scroll = max;
  scroll = Math.max(0, Math.min(max, scroll));
  content.style.top = -scroll + 'px';
  ScrollBar(win, 992 * PX, 201 * PX, 765 * PX, max > 0 ? scroll / max : 0, max > 0);
  // over the window
  const o = shot.overlay;
  if (o && o.confirm) Confirm(win, o.confirm);
  if (o && o.copy) CopyWindow(win, o.copy);
}

// the fonts first: text is measured as it is drawn
Promise.all([document.fonts.load('15px Chat'), document.fonts.load('12px JBM')]).then(() => {
  const i = parseInt((location.hash || '#0').slice(1), 10);
  Render(DATA.shots[i]);
});
