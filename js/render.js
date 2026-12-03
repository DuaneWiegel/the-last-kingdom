(function (root) {
  'use strict';

  var D = root.DATA, U = root.U, Art = null;
  var R = {};

  var canvas = null, ctx = null;
  var VW = 1280, VH = 720;
  var A = 12, B = 6;

  R.cam = { x: 0, y: 0, zoom: 1.75, targetZoom: 1.75 };

  R.init = function (cv) {
    Art = root.Art;
    canvas = cv;
    ctx = cv.getContext('2d');
    ctx.imageSmoothingEnabled = false;
  };

  R.resize = function () {
    if (!canvas) return;
    var dpr = Math.min(2, window.devicePixelRatio || 1);
    VW = canvas.clientWidth;
    VH = canvas.clientHeight;
    canvas.width = Math.floor(VW * dpr);
    canvas.height = Math.floor(VH * dpr);
    ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
    ctx.imageSmoothingEnabled = false;
    R.dpr = dpr;
  };

  R.virtualCenterOfGrid = function (gw, gh) {
    return { x: 0, y: ((gw + gh) / 2 - 1) * B * 1.0 };
  };

  R.centerGrid = function () {
    var c = R.virtualCenterOfGrid(D.GRID.w, D.GRID.h);
    R.cam.x = c.x;
    R.cam.y = c.y;
  };

  R.tileToVirtual = function (tx, ty) {
    return { x: (tx - ty) * A, y: (tx + ty) * B };
  };

  R.virtualToTile = function (vx, vy) {
    return { x: vx / (2 * A) + vy / (2 * B), y: vy / (2 * B) - vx / (2 * A) };
  };

  R.screenToTile = function (sx, sy) {
    var vx = (sx - VW / 2) / R.cam.zoom + R.cam.x;
    var vy = (sy - VH / 2) / R.cam.zoom + R.cam.y;
    return R.virtualToTile(vx, vy);
  };

  R.tileToScreen = function (tx, ty) {
    var v = R.tileToVirtual(tx, ty);
    return { x: (v.x - R.cam.x) * R.cam.zoom + VW / 2, y: (v.y - R.cam.y) * R.cam.zoom + VH / 2 };
  };

  R.pan = function (dx, dy) {
    R.cam.x -= dx / R.cam.zoom;
    R.cam.y -= dy / R.cam.zoom;
    R.clampCam();
  };

  R.clampCam = function () {
    var gw = D.GRID.w, gh = D.GRID.h;
    var maxX = (gw + gh) * A * 0.55;
    var maxY = (gw + gh) * B * 0.62;
    R.cam.x = U.clamp(R.cam.x, -maxX, maxX);
    R.cam.y = U.clamp(R.cam.y, -B * 6, maxY);
  };

  R.zoomAt = function (sx, sy, delta) {
    var before = R.screenToTile(sx, sy);
    R.cam.zoom = U.clamp(Math.round(R.cam.zoom * (delta > 0 ? 1.15 : 0.87) * 8) / 8, 0.9, 3.0);
    var vt = R.tileToVirtual(before.x, before.y);
    R.cam.x = vt.x - (sx - VW / 2) / R.cam.zoom;
    R.cam.y = vt.y - (sy - VH / 2) / R.cam.zoom;
    R.clampCam();
  };

  function applyCam() {
    ctx.setTransform(R.dpr * R.cam.zoom, 0, 0, R.dpr * R.cam.zoom,
      R.dpr * (VW / 2 - R.cam.x * R.cam.zoom), R.dpr * (VH / 2 - R.cam.y * R.cam.zoom));
    ctx.imageSmoothingEnabled = false;
  }

  function resetTransform() {
    ctx.setTransform(R.dpr, 0, 0, R.dpr, 0, 0);
  }

  var spriteCache = {};
  function buildingSprite(type, level) {
    var key = type + ':' + level;
    if (spriteCache[key]) return spriteCache[key];
    var cv = level === 0 ? Art.scaffold(type) : Art.building(type, level);
    var def = D.BUILDINGS[type];
    var pad = 8, rise = type === 'archertower' ? 16 : (type === 'wizardtower' ? 22 : (type === 'keep' ? 6 : 10));
    cv._ax = pad + def.h * A;
    cv._ay = pad + rise + 6;
    spriteCache[key] = cv;
    return cv;
  }

  var unitCache = {};
  function unitSprite(kind, side, frame, heroId) {
    var key = kind + ':' + side + ':' + frame + ':' + (heroId || '');
    if (unitCache[key]) return unitCache[key];
    var cv = Art.unit(kind, side, frame, heroId);
    unitCache[key] = cv;
    return cv;
  }

  var terrainFor = null, terrainCanvas = null;
  R.invalidateTerrain = function () { terrainCanvas = null; };

  function drawTerrain(state) {
    if (terrainFor !== state || !terrainCanvas) {
      terrainCanvas = Art.terrain(state);
      terrainFor = state;
    }
    var gw = D.GRID.w, gh = D.GRID.h;
    var ox = gh * A + 24, oy = 24;
    ctx.drawImage(terrainCanvas, -ox, -oy);
  }

  function drawDiamond(x, y, w, h, fill, stroke) {
    ctx.beginPath();
    ctx.moveTo((x - y) * A, (x + y) * B);
    ctx.lineTo((x + w - y) * A, (x + w + y) * B);
    ctx.lineTo((x + w - y - h) * A, (x + w + y + h) * B);
    ctx.lineTo((x - y - h) * A, (x + y + h) * B);
    ctx.closePath();
    if (fill) { ctx.fillStyle = fill; ctx.fill(); }
    if (stroke) { ctx.strokeStyle = stroke; ctx.lineWidth = 1 / R.cam.zoom; ctx.stroke(); }
  }

  function hpBar(sx, sy, w, frac, col, h) {
    h = h || 3;
    var half = w / 2;
    ctx.fillStyle = 'rgba(0,0,0,0.65)';
    ctx.fillRect(sx - half - 1, sy - 1, w + 2, h + 2);
    ctx.fillStyle = '#3a2420';
    ctx.fillRect(sx - half, sy, w, h);
    ctx.fillStyle = col;
    ctx.fillRect(sx - half, sy, Math.max(0, w * frac), h);
    ctx.fillStyle = 'rgba(255,255,255,0.28)';
    ctx.fillRect(sx - half, sy, Math.max(0, w * frac), 1);
  }

  R.draw = function (view, dt) {
    if (!ctx) return;
    var state = view.state, world = view.world, mode = view.mode;
    var t = view.time || 0;
    ctx.save();
    resetTransform();
    var bg = ctx.createLinearGradient(0, 0, 0, VH);
    bg.addColorStop(0, mode === 'battle' ? '#1a1424' : '#16222c');
    bg.addColorStop(0.55, mode === 'battle' ? '#241a2e' : '#1d2c33');
    bg.addColorStop(1, '#0e1418');
    ctx.fillStyle = bg;
    ctx.fillRect(0, 0, VW, VH);

    applyCam();

    var gw = D.GRID.w, gh = D.GRID.h;
    var terr = view.terrainState || state;
    if (terr) drawTerrain(terr);

    drawDiamond(0, 0, gw, gh, null, 'rgba(0,0,0,0.35)');

    if (view.deployZone) {
      ctx.save();
      for (var dy = 0; dy < gh; dy++) {
        for (var dx = 0; dx < gw; dx++) {
          var edge = Math.min(dx, dy, gw - 1 - dx, gh - 1 - dy);
          if (edge > 4) continue;
          var pulse = 0.12 + 0.07 * Math.sin(t * 2 + (dx + dy) * 0.3);
          drawDiamond(dx, dy, 1, 1, 'rgba(90,220,240,' + (pulse * (1 - edge / 5)).toFixed(3) + ')', null);
        }
      }
      ctx.restore();
    }

    if (view.ghost && view.ghost.valid !== null) {
      var gd = D.BUILDINGS[view.ghost.type];
      drawDiamond(view.ghost.x, view.ghost.y, gd.w, gd.h,
        view.ghost.valid ? 'rgba(110,220,140,0.32)' : 'rgba(240,90,80,0.32)',
        view.ghost.valid ? 'rgba(160,255,180,0.9)' : 'rgba(255,120,110,0.9)');
      var ghostSpr = buildingSprite(view.ghost.type, 1);
      ctx.globalAlpha = 0.55;
      var gv = R.tileToVirtual(view.ghost.x, view.ghost.y);
      ctx.drawImage(ghostSpr, gv.x - ghostSpr._ax, gv.y - ghostSpr._ay);
      ctx.globalAlpha = 1;
    }

    if (view.hover && !view.ghost && view.showHover) {
      drawDiamond(view.hover.x, view.hover.y, 1, 1, null, 'rgba(255,255,255,0.25)');
    }

    var items = [];
    if (state && !world) {
      for (var i = 0; i < state.buildings.length; i++) {
        var b = state.buildings[i];
        var bd = D.BUILDINGS[b.type];
        items.push({ depth: b.x + b.y + bd.w + bd.h + 0.01, kind: 'b', b: b, d: bd });
      }
    }
    if (world) {
      for (var si = 0; si < world.structures.length; si++) {
        var s = world.structures[si];
        if (s.destroyed) { items.push({ depth: s.x + s.y + s.w + s.h + 0.005, kind: 'rubble', s: s }); continue; }
        items.push({ depth: s.x + s.y + s.w + s.h + 0.01, kind: 's', s: s });
      }
      for (var ui = 0; ui < world.units.length; ui++) {
        var u = world.units[ui];
        if (u.dead) continue;
        items.push({ depth: u.x + u.y + 0.9, kind: 'u', u: u });
      }
    }

    items.sort(function (p, q) { return p.depth - q.depth; });

    for (var k = 0; k < items.length; k++) {
      var it = items[k];
      if (it.kind === 'b') drawBuildingVillage(it.b, it.d, state, view, t);
      else if (it.kind === 's') drawStructure(it.s, view, t);
      else if (it.kind === 'rubble') drawRubble(it.s);
      else if (it.kind === 'u') drawUnit(it.u, t);
    }

    if (world) {
      drawProjectiles(world);
      drawFx(world, t);
    }

    if (view.selection && view.selection.building) {
      var sb = view.selection.building;
      var sbd = D.BUILDINGS[sb.type];
      drawDiamond(sb.x, sb.y, sbd.w, sbd.h, null, 'rgba(255,225,120,0.95)');
      drawRangeFor(sb, sbd);
    }
    if (view.selection && view.selection.tile) {
      var st = view.selection.tile;
      drawDiamond(st.x, st.y, 1, 1, null, 'rgba(255,225,120,0.8)');
    }

    resetTransform();
    ctx.restore();
  };

  function drawRangeFor(b, def) {
    var range = D.defRange(b.type, b.level);
    if (!range) return;
    var cx = b.x + def.w / 2, cy = b.y + def.h / 2;
    var v = R.tileToVirtual(cx, cy);
    ctx.save();
    ctx.strokeStyle = 'rgba(255,225,120,0.35)';
    ctx.setLineDash([4 / R.cam.zoom, 3 / R.cam.zoom]);
    ctx.lineWidth = 1 / R.cam.zoom;
    ctx.beginPath();
    ctx.ellipse(v.x, v.y, range * A, range * B, 0, 0, Math.PI * 2);
    ctx.stroke();
    ctx.restore();
  }

  function drawBuildingVillage(b, def, state, view, t) {
    var spr = buildingSprite(b.type, b.level);
    var v = R.tileToVirtual(b.x, b.y);
    var x = v.x - spr._ax, y = v.y - spr._ay;

    if (b.upgrading) {
      ctx.globalAlpha = 0.92;
    }
    ctx.drawImage(spr, Math.round(x), Math.round(y));
    ctx.globalAlpha = 1;

    if (b.upgrading) {
      var total = Math.max(1, b.upgrading.end - (b.upgrading.end - D.buildTime(b.type, b.upgrading.level) * 1000));
      var left = Math.max(0, (b.upgrading.end - U.now()) / 1000);
      var elapsed = 1 - left / Math.max(1, D.buildTime(b.type, b.upgrading.level));
      var topY = y + spr._ay - (b.type === 'wall' ? 10 : (def.w + def.h) * B * 0.2 + 26);
      var sx = v.x, sy = y + 6;
      ctx.fillStyle = 'rgba(10,12,16,0.72)';
      var label = U.timeStr(left);
      var tw = Art.textWidth(label, 1) + 8;
      ctx.fillRect(Math.round(v.x - tw / 2), Math.round(topY - 6), tw, 16);
      Art.text(ctx, label, Math.round(v.x), Math.round(topY - 2), 1, '#ffe18a', '#000000', 'center');
      ctx.fillStyle = 'rgba(0,0,0,0.55)';
      ctx.fillRect(Math.round(v.x - 14), Math.round(topY + 8), 28, 4);
      ctx.fillStyle = '#6ad06a';
      ctx.fillRect(Math.round(v.x - 13), Math.round(topY + 9), Math.round(26 * U.clamp(elapsed, 0, 1)), 2);
      var hammer = Art.icon('hammer');
      ctx.drawImage(hammer, Math.round(v.x - 7), Math.round(topY - 24), 14, 14);
    }

    var d = D.BUILDINGS[b.type];
    if (d.prod && b.level > 0 && !b.upgrading) {
      var cap = D.prodCap(b.type, b.level);
      var fill = U.clamp((b.stored || 0) / cap, 0, 1);
      if (fill > 0.02) {
        var iconName = d.prod === 'gold' ? 'coin' : 'crystal';
        var ic = Art.icon(iconName);
        var by = y + spr._ay - (b.type === 'wall' ? 14 : (def.w + def.h) * B * 0.5 + 20);
        var bob = Math.sin(t * 2.4 + b.id) * 2;
        var full = fill > 0.995;
        if (full && Math.sin(t * 6 + b.id) < -0.2) { }
        ctx.save();
        ctx.globalAlpha = 0.92;
        ctx.drawImage(ic, Math.round(v.x - 16), Math.round(by + bob - 10), 12, 12);
        Art.text(ctx, U.fmt(b.stored), Math.round(v.x - 2), Math.round(by + bob - 8), 1,
          full ? '#ffe18a' : '#e8e0d0', '#000000');
        ctx.restore();
      }
    }

    if (view.selection && view.selection.building && view.selection.building.id === b.id) {
      var sel = y + spr._ay - (def.w + def.h) * B * 0.5 - 6;
      ctx.fillStyle = 'rgba(255,225,120,0.9)';
      ctx.fillRect(Math.round(v.x - 1), Math.round(sel), 2, 6);
    }
  }

  function drawStructure(s, view, t) {
    var spr = buildingSprite(s.type, s.level);
    var v = R.tileToVirtual(s.x, s.y);
    var x = Math.round(v.x - spr._ax), y = Math.round(v.y - spr._ay);
    if (s.hitT > 0) {
      ctx.save();
      ctx.globalAlpha = 1;
      ctx.drawImage(spr, x, y);
      ctx.globalCompositeOperation = 'lighter';
      ctx.globalAlpha = U.clamp(s.hitT * 2.4, 0, 0.55);
      ctx.drawImage(spr, x, y);
      ctx.globalCompositeOperation = 'source-over';
      ctx.globalAlpha = 1;
      ctx.restore();
    } else {
      ctx.drawImage(spr, x, y);
    }
    if (s.stunT > 0) {
      ctx.fillStyle = 'rgba(120,220,255,0.35)';
      ctx.fillRect(x, y, spr.width, spr.height);
    }
    if (s.hp < s.hpMax) {
      var topY = y + 4;
      hpBar(v.x, topY, Math.max(18, (s.w + s.h) * 9), s.hp / s.hpMax, s.side === 'def' ? '#6ad06a' : '#e8574a', 3);
    }
  }

  function drawRubble(s) {
    var v = R.tileToVirtual(s.x, s.y);
    ctx.fillStyle = 'rgba(30,26,24,0.55)';
    var w = (s.w + s.h) * A * 0.45;
    ctx.fillRect(Math.round(v.x - w / 2), Math.round(v.y - 4), Math.round(w), 5);
    for (var i = 0; i < 4; i++) {
      ctx.fillStyle = i % 2 ? '#4a4038' : '#5c5048';
      ctx.fillRect(Math.round(v.x - w / 2 + i * w / 4), Math.round(v.y - 6 - (i % 2) * 2), 4, 3);
    }
  }

  function drawUnit(u, t) {
    var frame = (Math.sin(u.walk) > 0) ? 1 : 0;
    var kind = u.role === 'hero' ? u.troop : u.troop;
    var spr = unitSprite(kind, u.side, frame, u.role === 'hero' ? u.heroId : null);
    var v = R.tileToVirtual(u.x, u.y);
    var px = Math.round(v.x - 8);
    var py = Math.round(v.y - 17);
    ctx.fillStyle = 'rgba(0,0,0,0.25)';
    ctx.beginPath();
    ctx.ellipse(v.x, v.y + 1, 5, 2.4, 0, 0, Math.PI * 2);
    ctx.fill();
    ctx.save();
    if (u.face < 0) {
      ctx.translate(px + 16, py);
      ctx.scale(-1, 1);
      ctx.drawImage(spr, 0, 0);
    } else {
      ctx.drawImage(spr, px, py);
    }
    ctx.restore();
    if (u.hitT > 0) {
      ctx.fillStyle = 'rgba(255,240,200,' + (u.hitT * 2).toFixed(2) + ')';
      ctx.fillRect(px, py, 16, 22);
    }
    if (u.role === 'hero') {
      ctx.fillStyle = u.side === 'atk' ? '#f0d060' : '#8fc0f0';
      ctx.fillRect(Math.round(v.x) - 3, py - 5, 6, 2);
      hpBar(v.x, py - 3, 16, u.hp / u.hpMax, u.side === 'atk' ? '#f0d060' : '#8fc0f0', 2);
    } else if (u.hp < u.hpMax) {
      hpBar(v.x, py - 3, 12, u.hp / u.hpMax, u.side === 'atk' ? '#e8574a' : '#6ad06a', 2);
    }
    if (u.buffT > 0) {
      ctx.fillStyle = 'rgba(255,180,60,0.35)';
      ctx.beginPath();
      ctx.ellipse(v.x, v.y, 7, 3.4, 0, 0, Math.PI * 2);
      ctx.fill();
    }
  }

  function drawProjectiles(world) {
    for (var i = 0; i < world.proj.length; i++) {
      var p = world.proj[i];
      var k = U.clamp(p.t / p.dur, 0, 1);
      var x = U.lerp(p.x, p.tx, k);
      var y = U.lerp(p.y, p.ty, k) - Math.sin(k * Math.PI) * 2.2;
      var v = R.tileToVirtual(x, y);
      ctx.fillStyle = p.color;
      ctx.fillRect(Math.round(v.x) - 1, Math.round(v.y) - 1, 2, 2);
      ctx.fillStyle = 'rgba(255,255,255,0.55)';
      ctx.fillRect(Math.round(v.x), Math.round(v.y), 1, 1);
    }
  }

  function drawFx(world, t) {
    for (var i = 0; i < world.fx.length; i++) {
      var f = world.fx[i];
      var k = U.clamp(f.t / f.dur, 0, 1);
      var v = R.tileToVirtual(f.x, f.y);
      if (f.type === 'boom') {
        var rad = (0.3 + k * 1.1) * (f.size || 0.8) * 14;
        ctx.fillStyle = 'rgba(255,190,90,' + (0.7 * (1 - k)).toFixed(2) + ')';
        ctx.beginPath();
        ctx.arc(v.x, v.y - 4, rad * 0.6, 0, Math.PI * 2);
        ctx.fill();
        ctx.fillStyle = 'rgba(255,120,50,' + (0.55 * (1 - k)).toFixed(2) + ')';
        ctx.beginPath();
        ctx.arc(v.x, v.y - 4, rad, 0, Math.PI * 2);
        ctx.fill();
      } else if (f.type === 'slash') {
        ctx.strokeStyle = 'rgba(255,250,220,' + (0.9 * (1 - k)).toFixed(2) + ')';
        ctx.lineWidth = 1.4;
        ctx.beginPath();
        ctx.moveTo(v.x - 4 + k * 8, v.y - 8 + k * 6);
        ctx.lineTo(v.x + 4 - k * 2, v.y - 2 + k * 4);
        ctx.stroke();
      } else if (f.type === 'spawn') {
        ctx.strokeStyle = 'rgba(160,240,255,' + (0.8 * (1 - k)).toFixed(2) + ')';
        ctx.lineWidth = 1.5;
        ctx.beginPath();
        ctx.ellipse(v.x, v.y, (1 - k) * 14 + 2, (1 - k) * 7 + 1, 0, 0, Math.PI * 2);
        ctx.stroke();
      } else if (f.type === 'heal') {
        ctx.strokeStyle = 'rgba(150,255,140,' + (0.6 * (1 - k)).toFixed(2) + ')';
        ctx.lineWidth = 2;
        ctx.beginPath();
        ctx.ellipse(v.x, v.y, (f.r || 3) * A * (0.6 + k * 0.5), (f.r || 3) * B * (0.6 + k * 0.5), 0, 0, Math.PI * 2);
        ctx.stroke();
      } else if (f.type === 'fire' || f.type === 'frost' || f.type === 'bolt' || f.type === 'rage') {
        var cols = { fire: '255,140,60', frost: '140,230,255', bolt: '220,240,255', rage: '255,180,60' }[f.type];
        ctx.fillStyle = 'rgba(' + cols + ',' + (0.55 * (1 - k)).toFixed(2) + ')';
        ctx.beginPath();
        ctx.ellipse(v.x, v.y, (f.r || 2) * A * (0.5 + k * 0.7), (f.r || 2) * B * (0.5 + k * 0.7), 0, 0, Math.PI * 2);
        ctx.fill();
        if (f.type === 'bolt') {
          ctx.strokeStyle = 'rgba(' + cols + ',' + (0.95 * (1 - k)).toFixed(2) + ')';
          ctx.lineWidth = 3 * (1 - k) + 1;
          ctx.beginPath();
          ctx.moveTo(v.x + 6, v.y - 90);
          ctx.lineTo(v.x - 2, v.y - 40);
          ctx.lineTo(v.x + 4, v.y - 20);
          ctx.lineTo(v.x, v.y);
          ctx.stroke();
        }
      } else if (f.type === 'text') {
        ctx.save();
        ctx.globalAlpha = 1 - k * k;
        Art.text(ctx, f.text, v.x, v.y - 18 - k * 14, 1, f.color || '#fff', '#000000', 'center');
        ctx.restore();
      }
    }
  }

  R.worldToScreen = function (x, y) {
    var v = R.tileToVirtual(x, y);
    return { x: (v.x - R.cam.x) * R.cam.zoom + VW / 2, y: (v.y - R.cam.y) * R.cam.zoom + VH / 2 };
  };

  R.viewport = function () { return { w: VW, h: VH }; };

  root.Render = R;
})(typeof window !== 'undefined' ? window : globalThis);
