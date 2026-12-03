(function (root) {
  'use strict';

  var A = {};
  var TW = 24, TH = 12, SCALE = 2;
  A.TW = TW; A.TH = TH; A.SCALE = SCALE;

  A.pal = {
    grass: ['#3f6b32', '#477a37', '#52893d', '#5d9744', '#37602c'],
    dirt: ['#6f5535', '#836443', '#95744d'],
    stone: ['#6e747e', '#868d99', '#9ba3b0', '#b9c1cd'],
    darkstone: ['#4a4f58', '#5b626c', '#6e757f'],
    wood: ['#5a3c22', '#7a5230', '#96683c', '#b08050'],
    gold: ['#b8860b', '#e0b02a', '#f5d258', '#fff0a0'],
    mana: ['#1f7f96', '#2fb2c8', '#59dcef', '#a8f4ff'],
    roof: ['#7e2f2c', '#a8433a', '#c9584a', '#e07a68'],
    blue: ['#2a4a7a', '#3a6aa8', '#4f8ad0', '#8fc0f0'],
    purple: ['#4a2a6a', '#6a3f96', '#8f5ec4', '#b98ee8'],
    red: ['#7a2020', '#a83030', '#cc4a3a'],
    green: ['#2f5a2a', '#3f7a36', '#57a04a'],
    skin: ['#c88a5a', '#e0a878', '#f0c098'],
    bone: ['#d8d0b8', '#f0e8d0'],
    shadow: 'rgba(0,0,0,0.28)'
  };

  function mk(w, h) {
    var c = document.createElement('canvas');
    c.width = Math.max(1, Math.ceil(w));
    c.height = Math.max(1, Math.ceil(h));
    var g = c.getContext('2d');
    g.imageSmoothingEnabled = false;
    return { c: c, g: g, w: c.width, h: c.height };
  }

  function fr(o, x, y, w, h, col) {
    o.g.fillStyle = col;
    o.g.fillRect(Math.round(x), Math.round(y), Math.round(w), Math.round(h));
  }

  function poly(o, pts, col) {
    o.g.fillStyle = col;
    o.g.beginPath();
    o.g.moveTo(pts[0][0], pts[0][1]);
    for (var i = 1; i < pts.length; i++) o.g.lineTo(pts[i][0], pts[i][1]);
    o.g.closePath();
    o.g.fill();
  }

  function clipPoly(o, pts) {
    o.g.beginPath();
    o.g.moveTo(pts[0][0], pts[0][1]);
    for (var i = 1; i < pts.length; i++) o.g.lineTo(pts[i][0], pts[i][1]);
    o.g.closePath();
    o.g.clip();
  }

  function dither(o, x, y, w, h, c1, c2, density, rnd) {
    for (var j = 0; j < h; j++) {
      for (var i = 0; i < w; i++) {
        if (rnd() < density) fr(o, x + i, y + j, 1, 1, c2);
        else if (c1) fr(o, x + i, y + j, 1, 1, c1);
      }
    }
  }

  function par(o, x, y, ux, uy, u0, u1, v0, v1, col) {
    var ax = x + ux * u0, ay = y + uy * u0;
    var bx = x + ux * u1, by = y + uy * u1;
    poly(o, [[ax, ay - v0], [bx, by - v0], [bx, by - v1], [ax, ay - v1]], col);
  }

  function isoBox(o, w, h, hz, cfg, ox, oy) {
    var a = TW / 2, b = TH / 2;
    ox = ox || 0; oy = oy || 0;
    var T = [ox + h * a, oy];
    var E = [ox + (w + h) * a, oy + w * b];
    var S = [ox + w * a, oy + (w + h) * b];
    var W = [ox, oy + h * b];
    var left = [[W[0], W[1] - hz], [S[0], S[1] - hz], [S[0], S[1]], [W[0], W[1]]];
    var right = [[S[0], S[1] - hz], [E[0], E[1] - hz], [E[0], E[1]], [S[0], S[1]]];
    poly(o, left, cfg.left);
    poly(o, right, cfg.right);
    if (cfg.faceShade !== false) {
      o.g.save();
      clipPoly(o, left);
      fr(o, 0, S[1] - hz * 0.35, o.w, hz * 0.35 + 2, 'rgba(0,0,0,0.13)');
      o.g.restore();
      o.g.save();
      clipPoly(o, right);
      fr(o, 0, S[1] - hz * 0.22, o.w, hz * 0.22 + 2, 'rgba(0,0,0,0.07)');
      o.g.restore();
    }
    var top = [[T[0], T[1] - hz], [E[0], E[1] - hz], [S[0], S[1] - hz], [W[0], W[1] - hz]];
    poly(o, top, cfg.top);
    return { T: T, E: E, S: S, W: W, top: top, hz: hz, a: a, b: b };
  }

  function outlineBox(o, box, col) {
    o.g.strokeStyle = col;
    o.g.lineWidth = 1;
    var t = box.top;
    o.g.beginPath();
    o.g.moveTo(t[0][0] + 0.5, t[0][1] + 0.5);
    for (var i = 1; i < 4; i++) o.g.lineTo(t[i][0] + 0.5, t[i][1] + 0.5);
    o.g.closePath();
    o.g.stroke();
  }

  function shadowDiamond(o, w, h, ox, oy, alpha) {
    var a = TW / 2, b = TH / 2;
    poly(o, [
      [ox + h * a, oy], [ox + (w + h) * a, oy + w * b],
      [ox + w * a, oy + (w + h) * b], [ox, oy + h * b]
    ], alpha || 'rgba(0,0,0,0.22)');
  }

  function pyramidRoof(o, box, rise, cols) {
    var t = box.top;
    var cx = (t[0][0] + t[2][0]) / 2;
    var cy = (t[0][1] + t[2][1]) / 2;
    var apex = [cx, cy - rise];
    poly(o, [t[3], t[2], apex], cols[0]);
    poly(o, [t[2], t[1], apex], cols[1]);
    poly(o, [t[0], t[3], apex], cols[1]);
    poly(o, [t[0], t[1], apex], cols[2] || cols[1]);
    fr(o, apex[0] - 1, apex[1] - 1, 2, 2, cols[3] || cols[1]);
    return apex;
  }

  function crenellate(o, box, col, col2) {
    var t = box.top;
    var edges = [[t[3], t[2]], [t[2], t[1]]];
    edges.forEach(function (e) {
      var len = Math.hypot(e[1][0] - e[0][0], e[1][1] - e[0][1]);
      var steps = Math.max(2, Math.floor(len / 6));
      for (var i = 0; i < steps; i++) {
        if (i % 2) continue;
        var x = e[0][0] + (e[1][0] - e[0][0]) * (i / steps);
        var y = e[0][1] + (e[1][1] - e[0][1]) * (i / steps);
        fr(o, x, y - 3, 3, 3, col);
        fr(o, x, y - 3, 3, 1, col2 || col);
      }
    });
  }

  function flag(o, x, y, len, col, wave) {
    fr(o, x, y - len, 1, len, '#6a5436');
    for (var i = 0; i < len * 0.7; i++) {
      var wdt = Math.max(1, Math.round(len * 0.55 - i * 0.25));
      var off = wave ? (i % 3 === 0 ? 1 : 0) : 0;
      fr(o, x + 1 + off, y - len + i, wdt, 1, col);
    }
    fr(o, x + 1, y - len, 1, 1, '#ffffff');
  }

  function windowPane(o, x, y, ux, uy, u, v, ww, hh, glow) {
    par(o, x, y, ux, uy, u, u + ww, v, v + hh, glow || '#f7e08a');
    par(o, x, y, ux, uy, u + ww / 2 - 0.5, u + ww / 2 + 0.5, v, v + hh, '#3a2a18');
  }

  A.building = function (type, level, opts) {
    opts = opts || {};
    var def = root.DATA.BUILDINGS[type];
    var w = def.w, h = def.h;
    var a = TW / 2, b = TH / 2;
    var hz = 10 + Math.min(16, level * 2.2);
    if (type === 'wall') hz = 8 + level * 0.6;
    if (type === 'archertower') hz = 16 + level * 2.2;
    if (type === 'wizardtower') hz = 20 + level * 2.4;
    if (type === 'keep') hz = 20 + level * 2.4;
    var rise = type === 'archertower' ? 16 : (type === 'wizardtower' ? 22 : (type === 'keep' ? 6 : 10));
    var pad = 8;
    var W = (w + h) * a + pad * 2;
    var H = (w + h) * b + hz + rise + pad * 2 + 8;
    var o = mk(W, H);
    var ox = pad + h * a;
    var oy = pad + rise + 6;
    var rnd = root.U.seed(root.U.hash(type) + level * 37 + 11);
    var L = level >= 1 ? level : 1;

    shadowDiamond(o, w, h, ox, oy + 2, 'rgba(0,0,0,0.20)');

    var box;

    if (type === 'wall') {
        box = isoBox(o, w, h, hz, { top: A.pal.stone[2], left: A.pal.stone[1], right: A.pal.stone[0] }, ox, oy);
      crenellate(o, box, A.pal.stone[3], A.pal.stone[3]);
      for (var wi = 0; wi < 3; wi++) {
        var yy = oy + b * 0.6 + wi * 3;
        fr(o, ox + 2 + wi * 5, yy, 4, 1, A.pal.stone[0]);
      }
      if (L >= 5) fr(o, ox + w * a - 2, oy + hz * 0.4, 2, 2, A.pal.gold[2]);
      return o.c;
    }

    if (type === 'goldmine') {
      box = isoBox(o, w, h, hz, { top: A.pal.wood[2], left: A.pal.wood[1], right: A.pal.wood[0] }, ox, oy);
      var Sx = box.S[0], Sy = box.S[1];
      par(o, Sx, Sy, 2, 1, -14, -4, 3, 9, '#231a10');
      par(o, Sx, Sy, 2, 1, -12, -6, 2, 7, '#3a2a18');
      par(o, Sx, Sy, -2, 1, 4, 14, 3, 9, '#2a1e12');
      fr(o, Sx - 14, Sy - 12, 12, 1, A.pal.wood[3]);
      fr(o, Sx - 14, Sy - 12, 1, 6, A.pal.wood[3]);
      for (var g1 = 0; g1 < 5; g1++) {
        fr(o, Sx - 10 + g1 * 3, Sy - 4 + (g1 % 2), 2, 2, A.pal.gold[2]);
      }
      fr(o, Sx - 2, Sy - 6, 4, 3, A.pal.wood[3]);
      var cart = [[Sx - 18, Sy - 2], [Sx - 10, Sy + 2], [Sx - 14, Sy + 5], [Sx - 22, Sy + 1]];
      poly(o, cart, A.pal.wood[2]);
      fr(o, Sx - 18, Sy - 5, 7, 3, A.pal.gold[1]);
      fr(o, Sx - 18, Sy - 5, 7, 1, A.pal.gold[2]);
      flag(o, box.T[0] + 2, box.T[1] - 1, 8, '#e0c060');
      if (L >= 4) fr(o, ox + 4, oy + hz, 3, 2, A.pal.gold[3]);
      return o.c;
    }

    if (type === 'manawell') {
      box = isoBox(o, w, h, 6, { top: A.pal.stone[1], left: A.pal.darkstone[1], right: A.pal.darkstone[0] }, ox, oy);
      var ct = box.top;
      var ccx = (ct[0][0] + ct[2][0]) / 2, ccy = (ct[0][1] + ct[2][1]) / 2;
      poly(o, [[ccx - 12, ccy], [ccx, ccy + 6], [ccx + 12, ccy], [ccx, ccy - 6]], A.pal.stone[2]);
      poly(o, [[ccx - 9, ccy], [ccx, ccy + 4.5], [ccx + 9, ccy], [ccx, ccy - 4.5]], A.pal.mana[1]);
      poly(o, [[ccx - 6, ccy], [ccx, ccy + 3], [ccx + 6, ccy], [ccx, ccy - 3]], A.pal.mana[2]);
      for (var mi = 0; mi < 4; mi++) {
        fr(o, ccx - 3 + rnd() * 6, ccy - 2 + rnd() * 4, 1, 1, A.pal.mana[3]);
      }
      fr(o, ccx - 1, ccy - 10 - L, 2, 10 + L, 'rgba(120,240,255,0.30)');
      fr(o, ccx - 1, ccy - 12 - L * 1.4, 2, 4, 'rgba(160,250,255,0.65)');
      fr(o, ccx - 8, ccy - 14, 2, 10, A.pal.wood[1]);
      fr(o, ccx + 6, ccy - 14, 2, 10, A.pal.wood[1]);
      fr(o, ccx - 8, ccy - 15, 16, 2, A.pal.wood[2]);
      return o.c;
    }

    if (type === 'goldvault') {
      box = isoBox(o, w, h, hz, { top: A.pal.stone[3], left: A.pal.stone[2], right: A.pal.stone[0] }, ox, oy);
      var vx = box.S[0], vy = box.S[1];
      par(o, vx, vy, 2, 1, -16, -4, 4, 13, '#4a4436');
      par(o, vx, vy, 2, 1, -14, -6, 5, 12, A.pal.gold[1]);
      par(o, vx, vy, 2, 1, -12, -8, 6, 11, A.pal.gold[2]);
      fr(o, vx - 11, vy - 9, 2, 4, A.pal.gold[0]);
      par(o, vx, vy, -2, 1, 5, 15, 4, 12, '#4a4436');
      par(o, vx, vy, -2, 1, 7, 13, 5, 11, A.pal.stone[3]);
      crenellate(o, box, A.pal.stone[3], A.pal.stone[3]);
      for (var gv = 0; gv < 3; gv++) {
        fr(o, vx - 20 + gv * 5, vy - 4 + (gv % 2) * 2, 3, 2, A.pal.gold[2]);
      }
      flag(o, box.T[0] + 4, box.T[1] - 2, 9, '#e8c850');
      return o.c;
    }

    if (type === 'manasilo') {
      box = isoBox(o, w, h, hz - 2, { top: A.pal.stone[2], left: A.pal.darkstone[1], right: A.pal.darkstone[0] }, ox, oy);
      var sx = box.S[0], sy = box.S[1];
      par(o, sx, sy, 2, 1, -16, -3, 3, 12, A.pal.mana[0]);
      par(o, sx, sy, 2, 1, -14, -5, 4, 11, A.pal.mana[1]);
      par(o, sx, sy, 2, 1, -12, -7, 5, 10, A.pal.mana[2]);
      par(o, sx, sy, -2, 1, 4, 15, 3, 11, A.pal.mana[0]);
      par(o, sx, sy, -2, 1, 6, 13, 4, 10, A.pal.mana[1]);
      fr(o, sx - 12, sy - 14, 2, 2, A.pal.mana[3]);
      fr(o, sx - 6, sy - 16, 2, 2, A.pal.mana[3]);
      fr(o, sx - 1, sy - 18 - L, 2, 8 + L, 'rgba(90,220,240,0.20)');
      flag(o, box.T[0] + 4, box.T[1] - 2, 8, '#59dcef');
      return o.c;
    }

    if (type === 'barracks') {
      box = isoBox(o, w, h, hz - 2, { top: A.pal.wood[2], left: '#6b4a2c', right: '#553820' }, ox, oy);
      var rb = [[box.T[0], box.T[1] - box.hz], [box.E[0], box.E[1] - box.hz], [box.S[0], box.S[1] - box.hz], [box.W[0], box.W[1] - box.hz]];
      var rmx = (rb[0][0] + rb[2][0]) / 2, rmy = (rb[0][1] + rb[2][1]) / 2;
      var apex = [rmx, rmy - 12];
      poly(o, [rb[3], rb[2], apex], A.pal.roof[1]);
      poly(o, [rb[2], rb[1], apex], A.pal.roof[0]);
      fr(o, apex[0] - 1, apex[1], 2, 2, A.pal.roof[2]);
      for (var rs = 0; rs < 4; rs++) {
        poly(o, [[rb[3][0] + rs * 4, rb[3][1] - rs * 2], [rb[3][0] + rs * 4 + 2, rb[3][1] - rs * 2 - 1], [apex[0] - 2, apex[1] + rs * 1.2], [apex[0] - 4, apex[1] + rs * 1.2]], 'rgba(0,0,0,0.12)');
      }
      var bx2 = box.S[0], by2 = box.S[1];
      par(o, bx2, by2, 2, 1, -18, -10, 2, 10, '#2a1c10');
      par(o, bx2, by2, 2, 1, -16, -12, 3, 9, '#412a18');
      par(o, bx2, by2, -2, 1, 3, 10, 2, 9, '#2a1c10');
      for (var sp = 0; sp < 3; sp++) {
        fr(o, bx2 + 6 + sp * 4, by2 - 12 - sp, 1, 10, A.pal.wood[3]);
        fr(o, bx2 + 5 + sp * 4, by2 - 14 - sp, 3, 2, A.pal.stone[3]);
      }
      flag(o, box.T[0] + 3, box.T[1] - 1, 10, '#c9584a', true);
      if (L >= 3) flag(o, box.W[0] + 3, box.W[1] - 1, 8, '#e8c850', true);
      return o.c;
    }

    if (type === 'herohall') {
      box = isoBox(o, w, h, hz, { top: A.pal.stone[3], left: A.pal.stone[2], right: A.pal.stone[1] }, ox, oy);
      var hx = box.S[0], hy = box.S[1];
      for (var col = 0; col < 4; col++) {
        par(o, hx, hy, 2, 1, -22 + col * 5, -20 + col * 5, 2, hz - 2, A.pal.bone[1]);
        par(o, hx, hy, 2, 1, -22 + col * 5, -21 + col * 5, 2, hz - 2, A.pal.bone[0]);
      }
      for (var col2 = 0; col2 < 3; col2++) {
        par(o, hx, hy, -2, 1, 4 + col2 * 5, 6 + col2 * 5, 2, hz - 2, A.pal.bone[1]);
      }
      pyramidRoof(o, box, 12, [A.pal.blue[1], A.pal.blue[0], A.pal.blue[2], A.pal.gold[2]]);
      flag(o, box.T[0] + 6, box.T[1] - 10, 12, '#f0d060', true);
      fr(o, hx - 2, hy - hz - 4, 6, 4, A.pal.gold[1]);
      fr(o, hx - 1, hy - hz - 3, 4, 2, A.pal.gold[3]);
      return o.c;
    }

    if (type === 'library') {
      box = isoBox(o, w, h, hz + 2, { top: A.pal.stone[2], left: A.pal.purple[1], right: A.pal.purple[0] }, ox, oy);
      var lx = box.S[0], ly = box.S[1];
      for (var bk = 0; bk < 3; bk++) {
        par(o, lx, ly, 2, 1, -20 + bk * 6, -16 + bk * 6, 4, 12, A.pal.purple[3]);
        par(o, lx, ly, 2, 1, -19 + bk * 6, -18 + bk * 6, 5, 11, A.pal.gold[2]);
      }
      par(o, lx, ly, -2, 1, 5, 12, 3, 11, A.pal.bone[1]);
      var lb = box.top;
      var lcx = (lb[0][0] + lb[2][0]) / 2, lcy = (lb[0][1] + lb[2][1]) / 2;
      poly(o, [[lcx - 11, lcy], [lcx - 7, lcy - 9], [lcx + 7, lcy - 9], [lcx + 11, lcy], [lcx, lcy + 6]], A.pal.purple[2]);
      poly(o, [[lcx - 9, lcy - 1], [lcx - 6, lcy - 8], [lcx + 6, lcy - 8], [lcx + 9, lcy - 1], [lcx, lcy + 4]], A.pal.purple[3]);
      fr(o, lcx - 2, lcy - 14, 4, 5, A.pal.purple[3]);
      fr(o, lcx - 1, lcy - 20 - L, 2, 8, 'rgba(180,140,240,0.45)');
      return o.c;
    }

    if (type === 'embassy') {
      box = isoBox(o, w, h, hz, { top: A.pal.bone[1], left: A.pal.stone[2], right: A.pal.stone[1] }, ox, oy);
      var ex = box.S[0], ey = box.S[1];
      par(o, ex, ey, 2, 1, -16, -8, 3, 12, '#3a2a18');
      par(o, ex, ey, 2, 1, -14, -10, 4, 11, A.pal.wood[2]);
      for (var fl = 0; fl < 3; fl++) {
        var fx = ex - 18 + fl * 7;
        fr(o, fx, ey - 26, 1, 14, A.pal.wood[3]);
        fr(o, fx + 1, ey - 26, 5, 4, ['#f06858', '#59dcef', '#8ef0a8'][fl]);
      }
      crenellate(o, box, A.pal.bone[1], A.pal.bone[1]);
      return o.c;
    }

    if (type === 'cannon') {
      box = isoBox(o, w, h, hz - 4, { top: A.pal.darkstone[2], left: A.pal.darkstone[1], right: A.pal.darkstone[0] }, ox, oy);
      var cx2 = box.S[0], cy2 = box.S[1];
      for (var sb = 0; sb < 4; sb++) {
        fr(o, cx2 - 18 + sb * 4, cy2 - 8 + (sb % 2) * 3, 4, 3, A.pal.wood[2]);
        fr(o, cx2 - 18 + sb * 4, cy2 - 8 + (sb % 2) * 3, 4, 1, A.pal.wood[3]);
      }
      var bx3 = box.top;
      var bcx = (bx3[0][0] + bx3[2][0]) / 2, bcy = (bx3[0][1] + bx3[2][1]) / 2;
      poly(o, [[bcx - 9, bcy + 1], [bcx - 4, bcy - 4], [bcx + 9, bcy - 9], [bcx + 11, bcy - 6], [bcx - 2, bcy + 2]], '#3a3f48');
      poly(o, [[bcx - 9, bcy + 1], [bcx - 4, bcy - 4], [bcx + 9, bcy - 9], [bcx + 8, bcy - 11], [bcx - 4, bcy - 6]], '#5d646e');
      fr(o, bcx + 8, bcy - 9, 3, 3, '#20242a');
      fr(o, bcx - 7, bcy - 2, 3, 3, '#2a2e34');
      fr(o, bcx - 1, bcy + 2, 6, 2, A.pal.wood[1]);
      return o.c;
    }

    if (type === 'archertower') {
      box = isoBox(o, w, h, hz, { top: A.pal.stone[2], left: A.pal.stone[1], right: A.pal.stone[0] }, ox, oy);
      var tx = box.S[0], ty = box.S[1];
      par(o, tx, ty, 2, 1, -12, -6, 4, 12, '#3a2a18');
      par(o, tx, ty, -2, 1, 4, 10, 4, 12, '#3a2a18');
      crenellate(o, box, A.pal.stone[3], A.pal.stone[3]);
      var tbx = box.top;
      var tcx = (tbx[0][0] + tbx[2][0]) / 2, tcy = (tbx[0][1] + tbx[2][1]) / 2;
      poly(o, [[tcx - 10, tcy - 4], [tcx, tcy + 2], [tcx + 10, tcy - 4], [tcx, tcy - 9]], A.pal.roof[1]);
      poly(o, [[tcx - 10, tcy - 4], [tcx, tcy + 2], [tcx, tcy - 6], [tcx - 5, tcy - 8]], A.pal.roof[0]);
      fr(o, tcx - 1, tcy - 18, 1, 10, A.pal.wood[3]);
      fr(o, tcx - 1, tcy - 13, 6, 4, '#e8e0d0');
      fr(o, tcx - 1, tcy - 13, 6, 1, '#c8c0b0');
      return o.c;
    }

    if (type === 'wizardtower') {
      box = isoBox(o, w, h, hz + 4, { top: A.pal.purple[1], left: A.pal.purple[1], right: A.pal.purple[0] }, ox, oy);
      var wx = box.S[0], wy = box.S[1];
      for (var wz = 0; wz < 3; wz++) {
        par(o, wx, wy, 2, 1, -14 + wz * 5, -12 + wz * 5, 6 + wz * 3, 10 + wz * 3, A.pal.mana[1]);
        par(o, wx, wy, 2, 1, -13 + wz * 5, -13 + wz * 5, 7 + wz * 3, 9 + wz * 3, A.pal.mana[2]);
      }
      pyramidRoof(o, box, 20, [A.pal.purple[1], A.pal.purple[0], A.pal.purple[2], A.pal.purple[3]]);
      var wb = box.top;
      var wcx = (wb[0][0] + wb[2][0]) / 2, wcy = (wb[0][1] + wb[2][1]) / 2;
      var orbY = wcy - 22;
      poly(o, [[wcx - 3, orbY - 4], [wcx + 3, orbY - 4], [wcx + 4, orbY], [wcx, orbY + 4], [wcx - 4, orbY], [wcx - 3, orbY - 4]], A.pal.mana[2]);
      fr(o, wcx - 1, orbY - 3, 2, 2, A.pal.mana[3]);
      fr(o, wcx - 4, orbY - 8 - L * 0.6, 8, 3, 'rgba(150,220,255,0.18)');
      return o.c;
    }

    box = isoBox(o, w, h, hz, { top: A.pal.stone[2], left: A.pal.stone[1], right: A.pal.stone[0] }, ox, oy);
    var kx = box.S[0], ky = box.S[1];
    par(o, kx, ky, 2, 1, -20, -8, 3, 13, '#2a2018');
    par(o, kx, ky, 2, 1, -17, -11, 4, 12, A.pal.wood[1]);
    for (var kw = 0; kw < 3; kw++) {
      windowPane(o, kx, ky, 2, 1, -24 + kw * 5, -20 + kw * 5, 3, 4);
    }
    par(o, kx, ky, -2, 1, 6, 14, 3, 12, '#2a2018');
    for (var kw2 = 0; kw2 < 3; kw2++) {
      windowPane(o, kx, ky, -2, 1, 16 + kw2 * 5, 19 + kw2 * 5, 3, 4);
    }
    crenellate(o, box, A.pal.stone[3], A.pal.stone[3]);
    var kb = box.top;
    var kcx = (kb[0][0] + kb[2][0]) / 2, kcy = (kb[0][1] + kb[2][1]) / 2;
    poly(o, [[kcx - 14, kcy - 2], [kcx - 10, kcy - 12], [kcx + 10, kcy - 12], [kcx + 14, kcy - 2], [kcx, kcy + 5]], A.pal.blue[1]);
    poly(o, [[kcx - 14, kcy - 2], [kcx - 10, kcy - 12], [kcx, kcy - 12], [kcx, kcy + 5]], A.pal.blue[0]);
    poly(o, [[kcx - 10, kcy - 12], [kcx + 10, kcy - 12], [kcx + 8, kcy - 15], [kcx - 8, kcy - 15]], A.pal.blue[2]);
    for (var ke = 0; ke < 4; ke++) {
      fr(o, kcx - 12 + ke * 8, kcy - 4 + (ke < 2 ? 1 : -1), 2, 2, A.pal.gold[2]);
    }
    flag(o, kcx - 1, kcy - 20, 14, '#e8443a', true);
    flag(o, kb[0][0] + 3, kb[0][1] - 2, 9, '#3a6aa8', true);
    flag(o, kb[1][0] - 4, kb[1][1] - 2, 9, '#3a6aa8', true);

    if (L >= 3) {
      fr(o, kx - 22, ky - 2, 3, 2, A.pal.gold[2]);
      fr(o, kx + 8, ky - 2, 3, 2, A.pal.gold[2]);
    }
    if (L >= 6) {
      fr(o, kcx - 2, kcy - 24, 4, 4, A.pal.gold[2]);
      fr(o, kcx - 1, kcy - 23, 2, 2, A.pal.gold[3]);
    }
    return o.c;
  };

  A.scaffold = function (type) {
    var def = root.DATA.BUILDINGS[type];
    var w = def.w, h = def.h, a = TW / 2, b = TH / 2;
    var pad = 8, hz = 12;
    var o = mk((w + h) * a + pad * 2, (w + h) * b + hz + pad * 2 + 10);
    var ox = pad + h * a, oy = pad + 12;
    shadowDiamond(o, w, h, ox, oy + 2, 'rgba(0,0,0,0.16)');
    var box = isoBox(o, w, h, 3, { top: '#6b5a44', left: '#54462f', right: '#443823' }, ox, oy);
    var t = box.top;
    for (var i = 0; i < 4; i++) {
      var p = t[i];
      fr(o, p[0] - 1, p[1] - 12, 2, 12, '#b08050');
      fr(o, p[0] - 1, p[1] - 12, 2, 1, '#d0a070');
    }
    fr(o, t[3][0], t[3][1] - 9, t[2][0] - t[3][0], 1, '#b08050');
    fr(o, t[3][0], t[3][1] - 9, 1, 9, '#b08050');
    o.g.globalAlpha = 0.55;
    var tmp = A.building(type, 1);
    o.g.drawImage(tmp, (o.w - tmp.width) / 2, o.h - tmp.height - 2);
    o.g.globalAlpha = 1;
    fr(o, ox + w * a - 3, oy + hz + 2, 2, 6, '#8a8a96');
    fr(o, ox + w * a - 6, oy + hz, 8, 3, '#9ba3b0');
    return o.c;
  };

  A.unit = function (kind, side, frame, heroId) {
    var o = mk(16, 22);
    var trim = side === 'atk' ? (heroId ? '#f0d060' : '#c94a3a') : '#3a7ad8';
    var cloth = side === 'atk' ? '#8a3a30' : '#2a4a7a';
    var skin = A.pal.skin[1];
    var bob = frame === 1 ? 1 : 0;
    var y = 6 + bob;
    var screw = kind;
    if (heroId) {
      var hero = root.DATA.HEROES[heroId];
      screw = hero.cls.toLowerCase();
      if (screw.indexOf('knight') >= 0 || screw.indexOf('paladin') >= 0 || screw.indexOf('warden') >= 0) screw = 'knight';
      else if (screw.indexOf('mage') >= 0 || screw.indexOf('elementalist') >= 0) screw = 'mage';
      else if (screw.indexOf('cleric') >= 0) screw = 'cleric';
      else if (screw.indexOf('ranger') >= 0) screw = 'archer';
      else if (screw.indexOf('assassin') >= 0 || screw.indexOf('trickster') >= 0) screw = 'rogue';
      else screw = 'barb';
      trim = '#f0d060';
    }
    fr(o, 5, 16 + bob, 2, 4, '#2a2a30');
    fr(o, 9, 16 + bob, 2, 4, '#2a2a30');
    if (frame === 1) { fr(o, 4, 17 + bob, 2, 3, '#2a2a30'); fr(o, 10, 17 + bob, 2, 3, '#2a2a30'); }
    fr(o, 5, y + 4, 6, 7, cloth);
    fr(o, 5, y + 4, 6, 2, trim);
    fr(o, 5, y + 9, 6, 2, cloth);
    fr(o, 5, y + 4, 1, 7, 'rgba(0,0,0,0.15)');
    fr(o, 6, y + 1, 4, 4, skin);
    fr(o, 6, y + 4, 4, 1, 'rgba(0,0,0,0.20)');
    if (screw === 'archer') {
      fr(o, 5, y, 6, 2, '#3a5a2a');
      fr(o, 6, y - 1, 4, 1, '#4a6a34');
      fr(o, 11, y + 2, 1, 9, '#8a5a2a');
      fr(o, 12, y + 2, 1, 9, '#a0703a');
      fr(o, 11, y + 2, 1, 1, '#d0d0d0');
    } else if (screw === 'mage' || screw === 'cleric') {
      fr(o, 5, y - 1, 6, 2, trim);
      fr(o, 6, y - 2, 4, 1, trim);
      fr(o, 12, y, 1, 12, '#7a5a3a');
      fr(o, 11, y - 2, 3, 3, screw === 'mage' ? '#8ff0ff' : '#f0e8a0');
      fr(o, 12, y - 1, 1, 1, '#ffffff');
      fr(o, 4, y + 5, 8, 1, '#f0e8a0');
    } else if (screw === 'knight') {
      fr(o, 6, y - 1, 4, 3, '#9ba3b0');
      fr(o, 5, y, 6, 1, '#b9c1cd');
      fr(o, 3, y + 3, 2, 6, '#8a8a96');
      fr(o, 3, y + 3, 2, 1, '#b9c1cd');
      fr(o, 11, y + 3, 1, 7, '#c0c8d4');
      fr(o, 11, y + 3, 1, 1, '#ffffff');
      fr(o, 13, y + 2, 1, 3, '#8a8a96');
    } else if (screw === 'paladin') {
      fr(o, 6, y - 1, 4, 3, '#e8d070');
      fr(o, 5, y, 6, 1, '#f0e8a0');
      fr(o, 3, y + 3, 2, 7, '#e8d070');
      fr(o, 11, y + 2, 2, 8, '#f0e8a0');
      fr(o, 11, y + 2, 2, 2, '#ffffff');
    } else if (screw === 'rogue') {
      fr(o, 5, y - 1, 6, 2, '#2a2030');
      fr(o, 6, y + 1, 2, 1, '#f0d060');
      fr(o, 11, y + 3, 1, 6, '#d0d8e0');
      fr(o, 10, y + 8, 2, 1, '#d0d8e0');
    } else if (screw === 'raider') {
      fr(o, 6, y - 1, 4, 3, '#4a3a2a');
      fr(o, 11, y + 3, 3, 3, '#2a2a30');
      fr(o, 12, y + 2, 1, 1, '#f0a030');
      fr(o, 13, y + 1, 1, 1, '#f0d060');
    } else if (screw === 'drake') {
      fr(o, 3, y + 2, 5, 6, '#5a2a6a');
      fr(o, 8, y + 2, 5, 6, '#5a2a6a');
      fr(o, 2, y, 4, 3, '#7a3a8a');
      fr(o, 10, y, 4, 3, '#7a3a8a');
      fr(o, 6, y + 1, 4, 4, '#3a1a4a');
      fr(o, 6, y + 5, 4, 2, '#8a5aa0');
      fr(o, 12, y + 6, 2, 2, '#a060c0');
      fr(o, 11, y + 8, 2, 2, '#a060c0');
    } else {
      fr(o, 6, y - 1, 4, 2, '#6a5a4a');
      fr(o, 11, y + 2, 1, 8, '#c0c8d4');
      fr(o, 10, y + 8, 3, 1, '#8a8a96');
      fr(o, 3, y + 5, 1, 5, '#8a8a96');
    }
    return o.c;
  };

  A.flagSprite = function (col) {
    var o = mk(10, 12);
    fr(o, 1, 1, 1, 11, '#6a5436');
    for (var i = 0; i < 5; i++) fr(o, 2, 1 + i, 6 - (i > 2 ? i - 2 : 0), 1, col);
    return o.c;
  };

  var terrainCache = {};
  A.terrainCache = terrainCache;

  A.terrain = function (state) {
    var gw = root.DATA.GRID.w, gh = root.DATA.GRID.h;
    var a = TW / 2, b = TH / 2;
    var ox = gh * a + 24, oy = 24;
    var W = (gw + gh) * a + 48, H = (gw + gh) * b + 96;
    var o = mk(W, H);
    var rnd = root.U.seed(9182);
    var occupied = {};
    state.buildings.forEach(function (bd) {
      var def = root.DATA.BUILDINGS[bd.type];
      for (var i = 0; i < def.w; i++) for (var j = 0; j < def.h; j++) occupied[(bd.x + i) + ',' + (bd.y + j)] = 1;
    });

    for (var y = 0; y < gh; y++) {
      for (var x = 0; x < gw; x++) {
        var cxs = ox + (x - y) * a;
        var cys = oy + (x + y) * b;
        var col = A.pal.grass[1];
        var r = rnd();
        if (r < 0.18) col = A.pal.grass[0];
        else if (r < 0.34) col = A.pal.grass[2];
        else if (r < 0.4) col = A.pal.grass[3];
        poly(o, [[cxs, cys - b], [cxs + a, cys], [cxs, cys + b], [cxs - a, cys]], col);
        if (rnd() < 0.10) {
          var gx = cxs - a * 0.5 + rnd() * a;
          var gy = cys - b * 0.5 + rnd() * b;
          fr(o, gx, gy, 1, 1, A.pal.grass[4]);
          fr(o, gx + 1, gy - 1, 1, 1, A.pal.grass[3]);
        }
        if (rnd() < 0.045) {
          fr(o, cxs - 1 + rnd() * 2, cys - 1 + rnd() * 2, 1, 1, ['#e8d060', '#e888a0', '#f0f0f0'][(x + y) % 3]);
        }
      }
    }

    for (var yy = 0; yy < gh; yy++) {
      for (var xx = 0; xx < gw; xx++) {
        if (occupied[xx + ',' + yy]) continue;
        var edge = Math.min(xx, yy, gw - 1 - xx, gh - 1 - yy);
        var inRing = edge <= 2;
        var treeRoll = rnd();
        var cx2 = ox + (xx - yy) * a;
        var cy2 = oy + (xx + yy) * b;
        if (inRing && treeRoll < 0.30) {
          drawTree(o, cx2, cy2, rnd);
        } else if (inRing && treeRoll < 0.38) {
          drawRock(o, cx2, cy2, rnd);
        } else if (!inRing && treeRoll < 0.02) {
          drawBush(o, cx2, cy2, rnd);
        }
      }
    }
    return o.c;
  };

  function drawTree(o, x, y, rnd) {
    fr(o, x - 1, y - 7, 2, 8, '#5a3c22');
    fr(o, x - 1, y - 7, 1, 8, '#6e4a2c');
    var g = ['#2f5a2a', '#3f7a36', '#4a8a3e', '#57a04a'];
    poly(o, [[x - 7, y - 8], [x - 3, y - 15], [x + 3, y - 15], [x + 7, y - 8], [x, y - 3]], g[1]);
    poly(o, [[x - 7, y - 8], [x - 3, y - 15], [x, y - 15], [x, y - 3]], g[0]);
    poly(o, [[x - 4, y - 12], [x - 1, y - 18], [x + 3, y - 16], [x + 1, y - 11]], g[2]);
    fr(o, x - 2, y - 17, 2, 1, g[3]);
  }

  function drawRock(o, x, y, rnd) {
    poly(o, [[x - 5, y], [x - 3, y - 5], [x + 2, y - 6], [x + 5, y - 1], [x + 3, y + 2], [x - 3, y + 2]], A.pal.stone[1]);
    poly(o, [[x - 5, y], [x - 3, y - 5], [x - 1, y - 4], [x - 1, y + 2], [x - 3, y + 2]], A.pal.stone[0]);
    fr(o, x, y - 5, 2, 1, A.pal.stone[3]);
  }

  function drawBush(o, x, y, rnd) {
    poly(o, [[x - 4, y], [x - 2, y - 4], [x + 2, y - 4], [x + 4, y], [x, y + 2]], A.pal.grass[2]);
    fr(o, x - 1, y - 3, 2, 1, A.pal.grass[3]);
  }

  A.icon = function (name) {
    var o = mk(14, 14);
    if (name === 'coin') {
      poly(o, [[7, 1], [12, 4], [12, 9], [7, 12], [2, 9], [2, 4]], A.pal.gold[1]);
      poly(o, [[7, 3], [10, 5], [10, 8], [7, 10], [4, 8], [4, 5]], A.pal.gold[2]);
      fr(o, 6, 4, 2, 5, A.pal.gold[0]);
      fr(o, 5, 5, 4, 1, A.pal.gold[0]);
    } else if (name === 'crystal') {
      poly(o, [[7, 1], [11, 5], [9, 12], [5, 12], [3, 5]], A.pal.mana[1]);
      poly(o, [[7, 1], [7, 12], [5, 12], [3, 5]], A.pal.mana[2]);
      fr(o, 6, 3, 1, 5, A.pal.mana[3]);
    } else if (name === 'crown') {
      fr(o, 2, 9, 10, 3, A.pal.gold[1]);
      fr(o, 2, 9, 10, 1, A.pal.gold[2]);
      poly(o, [[2, 9], [2, 3], [5, 6], [7, 2], [9, 6], [12, 3], [12, 9]], A.pal.gold[2]);
      fr(o, 6, 6, 2, 2, '#e8443a');
      fr(o, 2, 10, 1, 1, '#ffffff');
    } else if (name === 'star') {
      poly(o, [[7, 1], [9, 5], [13, 6], [10, 9], [11, 13], [7, 11], [3, 13], [4, 9], [1, 6], [5, 5]], A.pal.gold[2]);
      fr(o, 6, 5, 2, 3, '#fff8d0');
    } else if (name === 'hammer') {
      fr(o, 6, 5, 2, 8, A.pal.wood[2]);
      fr(o, 2, 2, 10, 4, A.pal.stone[2]);
      fr(o, 2, 2, 10, 1, A.pal.stone[3]);
    } else if (name === 'sword') {
      fr(o, 6, 1, 2, 9, '#c0c8d4');
      fr(o, 6, 1, 1, 9, '#e8f0f8');
      fr(o, 4, 10, 6, 1, A.pal.gold[1]);
      fr(o, 6, 11, 2, 2, A.pal.wood[1]);
    } else if (name === 'book') {
      fr(o, 2, 2, 10, 10, '#4a2a6a');
      fr(o, 3, 3, 8, 8, '#f0e8d0');
      fr(o, 6, 4, 1, 6, '#8a8a96');
      fr(o, 2, 2, 10, 1, '#6a3f96');
    } else if (name === 'scroll') {
      fr(o, 3, 2, 8, 10, '#e8dcb8');
      fr(o, 2, 1, 10, 2, A.pal.wood[2]);
      fr(o, 2, 11, 10, 2, A.pal.wood[2]);
      fr(o, 4, 5, 6, 1, '#8a7a5a');
      fr(o, 4, 7, 6, 1, '#8a7a5a');
      fr(o, 4, 9, 4, 1, '#8a7a5a');
    } else if (name === 'shield') {
      poly(o, [[2, 2], [12, 2], [12, 8], [7, 12], [2, 8]], A.pal.blue[2]);
      poly(o, [[3, 3], [11, 3], [11, 8], [7, 11], [3, 8]], A.pal.blue[3]);
      fr(o, 6, 4, 2, 6, A.pal.gold[2]);
      fr(o, 4, 6, 6, 2, A.pal.gold[2]);
    } else if (name === 'speech') {
      fr(o, 2, 2, 10, 8, '#e8dcb8');
      fr(o, 3, 3, 8, 6, '#c8b890');
      poly(o, [[4, 10], [8, 10], [4, 13]], '#e8dcb8');
      fr(o, 4, 5, 6, 1, '#4a4030');
      fr(o, 4, 7, 4, 1, '#4a4030');
    } else if (name === 'keep') {
      fr(o, 3, 4, 8, 9, A.pal.stone[2]);
      fr(o, 3, 4, 8, 1, A.pal.stone[3]);
      poly(o, [[2, 5], [7, 1], [12, 5]], A.pal.blue[1]);
      fr(o, 6, 7, 2, 6, '#3a2a18');
    } else if (name === 'wall') {
      fr(o, 2, 6, 10, 6, A.pal.stone[2]);
      fr(o, 2, 6, 10, 1, A.pal.stone[3]);
      fr(o, 4, 3, 2, 3, A.pal.stone[2]);
      fr(o, 8, 3, 2, 3, A.pal.stone[2]);
      fr(o, 6, 8, 1, 1, A.pal.stone[0]);
      fr(o, 9, 9, 1, 1, A.pal.stone[0]);
    } else if (name === 'tower') {
      fr(o, 5, 4, 4, 9, A.pal.stone[2]);
      fr(o, 5, 4, 1, 9, A.pal.stone[1]);
      fr(o, 3, 2, 8, 3, A.pal.roof[1]);
      fr(o, 6, 6, 2, 2, '#f7e08a');
    } else if (name === 'wizard') {
      fr(o, 5, 4, 4, 9, A.pal.purple[1]);
      poly(o, [[3, 5], [7, 0], [11, 5]], A.pal.purple[2]);
      fr(o, 6, 6, 2, 3, A.pal.mana[2]);
    } else if (name === 'mine') {
      fr(o, 2, 8, 10, 5, A.pal.wood[1]);
      poly(o, [[2, 4], [7, 0], [12, 4]], A.pal.wood[2]);
      fr(o, 5, 9, 3, 4, '#2a1c10');
      fr(o, 9, 9, 2, 2, A.pal.gold[2]);
    } else if (name === 'well') {
      fr(o, 3, 7, 8, 6, A.pal.stone[2]);
      fr(o, 4, 8, 6, 3, A.pal.mana[2]);
      fr(o, 5, 8, 1, 2, A.pal.mana[3]);
      fr(o, 2, 3, 2, 6, A.pal.wood[1]);
      fr(o, 10, 3, 2, 6, A.pal.wood[1]);
      fr(o, 2, 2, 10, 2, A.pal.wood[2]);
    } else if (name === 'vault') {
      fr(o, 2, 3, 10, 10, A.pal.stone[1]);
      fr(o, 3, 4, 8, 8, A.pal.stone[2]);
      fr(o, 5, 6, 4, 5, A.pal.gold[1]);
      fr(o, 6, 7, 2, 2, '#3a2a18');
    } else {
      fr(o, 3, 3, 8, 8, '#8a8a96');
    }
    return o.c;
  };

  var GLYPHS = {
    A: '01110,10001,10001,11111,10001,10001,10001',
    B: '11110,10001,10001,11110,10001,10001,11110',
    C: '01110,10001,10000,10000,10000,10001,01110',
    D: '11110,10001,10001,10001,10001,10001,11110',
    E: '11111,10000,10000,11110,10000,10000,11111',
    F: '11111,10000,10000,11110,10000,10000,10000',
    G: '01110,10001,10000,10111,10001,10001,01111',
    H: '10001,10001,10001,11111,10001,10001,10001',
    I: '11111,00100,00100,00100,00100,00100,11111',
    J: '00111,00010,00010,00010,00010,10010,01100',
    K: '10001,10010,10100,11000,10100,10010,10001',
    L: '10000,10000,10000,10000,10000,10000,11111',
    M: '10001,11011,10101,10101,10001,10001,10001',
    N: '10001,11001,10101,10011,10001,10001,10001',
    O: '01110,10001,10001,10001,10001,10001,01110',
    P: '11110,10001,10001,11110,10000,10000,10000',
    Q: '01110,10001,10001,10001,10101,10010,01101',
    R: '11110,10001,10001,11110,10100,10010,10001',
    S: '01111,10000,10000,01110,00001,00001,11110',
    T: '11111,00100,00100,00100,00100,00100,00100',
    U: '10001,10001,10001,10001,10001,10001,01110',
    V: '10001,10001,10001,10001,10001,01010,00100',
    W: '10001,10001,10001,10101,10101,11011,10001',
    X: '10001,10001,01010,00100,01010,10001,10001',
    Y: '10001,10001,01010,00100,00100,00100,00100',
    Z: '11111,00001,00010,00100,01000,10000,11111',
    '0': '01110,10001,10011,10101,11001,10001,01110',
    '1': '00100,01100,00100,00100,00100,00100,01110',
    '2': '01110,10001,00001,00010,00100,01000,11111',
    '3': '11110,00001,00001,01110,00001,00001,11110',
    '4': '00010,00110,01010,10010,11111,00010,00010',
    '5': '11111,10000,11110,00001,00001,10001,01110',
    '6': '00110,01000,10000,11110,10001,10001,01110',
    '7': '11111,00001,00010,00100,01000,01000,01000',
    '8': '01110,10001,10001,01110,10001,10001,01110',
    '9': '01110,10001,10001,01111,00001,00010,01100',
    '+': '00000,00100,00100,11111,00100,00100,00000',
    '-': '00000,00000,00000,11111,00000,00000,00000',
    '%': '11001,11010,00100,01000,10110,00110,00000',
    '!': '00100,00100,00100,00100,00100,00000,00100',
    '.': '00000,00000,00000,00000,00000,00000,00100',
    ':': '00000,00100,00000,00000,00000,00100,00000',
    '/': '00001,00010,00010,00100,01000,01000,10000',
    ' ': '00000,00000,00000,00000,00000,00000,00000',
    "'": '00100,00100,00000,00000,00000,00000,00000',
    ',': '00000,00000,00000,00000,00100,00100,01000',
    '(': '00010,00100,01000,01000,01000,00100,00010',
    ')': '01000,00100,00010,00010,00010,00100,01000',
    '?': '01110,10001,00001,00110,00100,00000,00100',
    'x': '00000,10001,01010,00100,01010,10001,00000'
  };

  var glyphCache = {};
  A.glyph = function (ch) {
    var key = ch;
    if (glyphCache[key]) return glyphCache[key];
    var data = GLYPHS[ch] || GLYPHS[ch.toUpperCase()];
    if (!data) data = GLYPHS['?'];
    var rows = data.split(',');
    var o = mk(5, 7);
    for (var y = 0; y < 7; y++) {
      for (var x = 0; x < 5; x++) {
        if (rows[y] && rows[y][x] === '1') fr(o, x, y, 1, 1, '#ffffff');
      }
    }
    glyphCache[key] = o.c;
    return o.c;
  };

  function glyphColored(ch, color) {
    var key = ch + '|' + color;
    if (glyphCache[key]) return glyphCache[key];
    var base = A.glyph(ch);
    var o = mk(5, 7);
    o.g.drawImage(base, 0, 0);
    o.g.globalCompositeOperation = 'source-in';
    o.g.fillStyle = color;
    o.g.fillRect(0, 0, 5, 7);
    glyphCache[key] = o.c;
    return o.c;
  }

  A.text = function (ctx, str, x, y, scale, color, shadow, align) {
    str = String(str).toUpperCase();
    scale = scale || 1;
    var adv = 6 * scale;
    var w = str.length * adv - scale;
    var sx = x;
    if (align === 'center') sx = x - w / 2;
    else if (align === 'right') sx = x - w;
    sx = Math.round(sx);
    var sy = Math.round(y);
    var gw = 5 * scale, gh = 7 * scale;
    if (shadow) {
      for (var i2 = 0; i2 < str.length; i2++) {
        var c2 = str[i2];
        if (c2 === ' ') continue;
        ctx.drawImage(glyphColored(c2, shadow), sx + i2 * adv + scale, sy + scale, gw, gh);
      }
    }
    for (var i = 0; i < str.length; i++) {
      var ch = str[i];
      if (ch === ' ') continue;
      ctx.drawImage(glyphColored(ch, color || '#ffffff'), sx + i * adv, sy, gw, gh);
    }
    return w;
  };

  A.textWidth = function (str, scale) {
    return String(str).length * 6 * (scale || 1) - (scale || 1);
  };

  A.bpCanvas = function (w, h) { return mk(w, h); };
  A.fr = fr;
  A.poly = poly;
  A.dither = dither;
  A.isoBox = isoBox;

  root.Art = A;
})(typeof window !== 'undefined' ? window : globalThis);
