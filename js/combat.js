(function (root) {
  'use strict';

  var D = root.DATA, U = root.U;
  var C = {};

  var WALLISH = function (u) { return u.flying || u.trait === 'assassin'; };

  C.newStructure = function (side, type, x, y, level, bonusHp) {
    var def = D.BUILDINGS[type];
    var hp = D.hpAt(type, level) * (1 + (bonusHp || 0));
    var s = {
      kind: 'struct',
      id: U.uid('s'),
      side: side,
      type: type,
      name: def.name,
      level: level,
      x: x, y: y, w: def.w, h: def.h,
      hp: hp, hpMax: hp,
      dmg: D.defDmg(type, level),
      range: D.defRange(type, level),
      cd: def.cd || 0,
      atkCd: 0.4 + Math.random() * 0.6,
      target: null,
      isDef: !!def.dmg,
      cat: def.cat,
      destroyed: false,
      slowT: 0,
      stunT: 0,
      hitT: 0
    };
    s.cx = x + def.w / 2;
    s.cy = y + def.h / 2;
    return s;
  };

  C.unitStats = function (kind, level, scale) {
    var def = D.UNITS[kind];
    var s = (scale || 1) * Math.pow(1.14, (level || 1) - 1);
    return {
      hp: Math.round(def.hp * s),
      dmg: def.dmg * s,
      range: def.range,
      speed: def.speed,
      cd: def.cd,
      splash: def.splash || 0,
      pref: def.pref,
      flying: !!def.flying,
      suicide: def.suicide ? def.suicide * s : 0,
      name: def.name,
      kind: kind
    };
  };

  C.newUnit = function (side, kind, x, y, stats) {
    stats = stats || C.unitStats(kind, 1, 1);
    return {
      kind: 'unit',
      id: U.uid('u'),
      side: side,
      troop: kind,
      name: stats.name,
      role: 'troop',
      x: x, y: y,
      hp: stats.hp, hpMax: stats.hp,
      dmg: stats.dmg,
      range: stats.range,
      speed: stats.speed,
      cd: stats.cd,
      atkCd: 0.2 + Math.random() * 0.4,
      splash: stats.splash || 0,
      pref: stats.pref || 'any',
      flying: !!stats.flying,
      suicide: stats.suicide || 0,
      targetId: null,
      retargetT: 0,
      slowT: 0,
      buffT: 0,
      stunT: 0,
      dead: false,
      hitT: 0,
      face: 1,
      walk: Math.random() * 6.28,
      trait: null,
      healCd: 0
    };
  };

  C.newHero = function (side, id, level) {
    var def = D.HEROES[id];
    var u = C.newUnit(side, 'swordsman', 0, 0, {
      hp: D.heroHp(id, level),
      dmg: D.heroDmg(id, level),
      range: def.range,
      speed: def.speed,
      cd: def.cd,
      splash: def.splash || 0,
      pref: def.pref,
      name: def.name
    });
    u.role = 'hero';
    u.heroId = id;
    u.level = level;
    u.trait = def.trait;
    u.name = def.name;
    u.face = 1;
    return u;
  };

  C.createWorld = function (opts) {
    var w = {
      mode: opts.mode,
      side: opts.side,
      grid: opts.grid || { w: D.GRID.w, h: D.GRID.h },
      structures: opts.structures || [],
      units: [],
      proj: [],
      fx: [],
      time: 0,
      duration: opts.duration || 150,
      over: false,
      result: null,
      loot: opts.loot || { gold: 0, mana: 0 },
      lootPool: opts.loot || { gold: 0, mana: 0 },
      spells: opts.spells || {},
      deployable: opts.deployable || {},
      heroesAvailable: opts.heroes || [],
      spawnQueue: opts.spawnQueue || [],
      spawnTimer: 0,
      destroyed: 0,
      totalStruct: (opts.structures || []).filter(function (s) { return s.type !== 'wall'; }).length,
      wallGrid: {},
      stats: { deployed: 0, kills: 0, lost: 0 },
      unitScale: opts.unitScale || 1,
      name: opts.name || 'Enemy Camp',
      seed: opts.seed || 1,
      enemyLevel: opts.enemyLevel || 1,
      stars: 0
    };
    C.rebuildWalls(w);
    return w;
  };

  C.rebuildWalls = function (w) {
    w.wallGrid = {};
    for (var i = 0; i < w.structures.length; i++) {
      var s = w.structures[i];
      if (s.type === 'wall' && !s.destroyed) w.wallGrid[s.x + ',' + s.y] = s;
    }
  };

  C.wallAt = function (w, x, y) {
    return w.wallGrid[Math.floor(x) + ',' + Math.floor(y)] || null;
  };

  C.distToStruct = function (u, s) {
    var nx = U.clamp(u.x, s.x, s.x + s.w);
    var ny = U.clamp(u.y, s.y, s.y + s.h);
    return Math.sqrt((u.x - nx) * (u.x - nx) + (u.y - ny) * (u.y - ny));
  };

  C.pickTarget = function (w, u) {
    var best = null, bestD = 1e9;
    var pool = [];
    var i, s;
    for (i = 0; i < w.structures.length; i++) {
      s = w.structures[i];
      if (s.destroyed || s.side === u.side) continue;
      pool.push(s);
    }
    if (!pool.length) return null;
    var filtered = pool;
    if (u.pref === 'wall') {
      filtered = pool.filter(function (p) { return p.type === 'wall'; });
      if (!filtered.length) filtered = pool;
    } else if (u.pref === 'def') {
      filtered = pool.filter(function (p) { return p.isDef; });
      if (!filtered.length) filtered = pool.filter(function (p) { return p.type !== 'wall'; });
      if (!filtered.length) filtered = pool;
    } else if (u.pref === 'res') {
      filtered = pool.filter(function (p) { return p.cat === 'res' || p.cat === 'store'; });
      if (!filtered.length) filtered = pool;
    } else {
      filtered = pool.filter(function (p) { return p.type !== 'wall'; });
      if (!filtered.length) filtered = pool;
    }
    for (i = 0; i < filtered.length; i++) {
      s = filtered[i];
      var d = C.distToStruct(u, s);
      if (d < bestD) { bestD = d; best = s; }
    }
    return best;
  };

  C.structById = function (w, id) {
    for (var i = 0; i < w.structures.length; i++) if (w.structures[i].id === id) return w.structures[i];
    return null;
  };

  C.unitById = function (w, id) {
    for (var i = 0; i < w.units.length; i++) if (w.units[i].id === id) return w.units[i];
    return null;
  };

  C.livingUnits = function (w, side) {
    var out = [];
    for (var i = 0; i < w.units.length; i++) {
      var u = w.units[i];
      if (!u.dead && (!side || u.side === side)) out.push(u);
    }
    return out;
  };

  C.fx = function (w, type, x, y, opts) {
    var f = { type: type, x: x, y: y, t: 0, dur: 0.5 };
    if (opts) for (var k in opts) f[k] = opts[k];
    w.fx.push(f);
    if (w.fx.length > 220) w.fx.splice(0, 40);
  };

  C.damageStruct = function (w, s, dmg, byUnit) {
    if (s.destroyed) return;
    s.hp -= dmg;
    s.hitT = 0.18;
    if (s.hp <= 0) {
      s.hp = 0;
      s.destroyed = true;
      if (s.type === 'wall') C.rebuildWalls(w);
      w.occDirty = true;
      if (s.type !== 'wall') w.destroyed++;
      C.fx(w, 'boom', s.cx, s.cy, { dur: 0.7, size: Math.max(s.w, s.h) * 0.7 });
      if (byUnit && byUnit.side === w.side) w.stats.kills++;
      C.fx(w, 'text', s.cx, s.cy, { text: '+' + Math.round(dmg), color: '#ffd76a', dur: 0.8, kind: 'dmg' });
    }
  };

  C.allyAura = function (w, u) {
    var best = 1;
    for (var i = 0; i < w.units.length; i++) {
      var a = w.units[i];
      if (a.dead || a.side !== u.side || a.trait !== 'aura') continue;
      if (U.dist(a.x, a.y, u.x, u.y) < 3) best = Math.min(best, 0.8);
    }
    return best;
  };

  C.damageUnit = function (w, u, dmg, from) {
    if (u.dead) return;
    var mult = 1;
    if (u.role !== 'hero') mult = C.allyAura(w, u);
    u.hp -= dmg * mult;
    u.hitT = 0.15;
    if (u.hp <= 0) {
      u.hp = 0;
      u.dead = true;
      C.fx(w, 'boom', u.x, u.y, { dur: 0.45, size: 0.5 });
      if (u.side !== w.side) w.stats.kills++;
      else w.stats.lost++;
      if (from && from.trait === 'slow') { }
    }
  };

  C.splashDamage = function (w, side, x, y, radius, dmg, from, unitOnly) {
    var i;
    for (i = 0; i < w.units.length; i++) {
      var u = w.units[i];
      if (u.dead || u.side === side) continue;
      var d = U.dist(x, y, u.x, u.y);
      if (d <= radius) C.damageUnit(w, u, dmg * (1 - 0.35 * (d / radius)), from);
    }
    if (unitOnly) return;
    for (i = 0; i < w.structures.length; i++) {
      var s = w.structures[i];
      if (s.destroyed || s.side === side) continue;
      var nx = U.clamp(x, s.x, s.x + s.w), ny = U.clamp(y, s.y, s.y + s.h);
      var dd = U.dist(x, y, nx, ny);
      if (dd <= radius) C.damageStruct(w, s, dmg * (1 - 0.35 * (dd / radius)), from);
    }
  };

  C.attackStruct = function (w, u, s) {
    var dmg = u.dmg;
    if (u.suicide && s.type === 'wall') dmg = Math.max(u.suicide, s.hpMax * 0.3);
    if (u.splash) {
      C.splashDamage(w, u.side, U.clamp(u.x, s.x, s.x + s.w), U.clamp(u.y, s.y, s.y + s.h), u.splash, dmg, u, false);
    } else {
      C.damageStruct(w, s, dmg, u);
    }
    if (u.trait === 'stun' && s.isDef) s.stunT = Math.max(s.stunT, 1.2);
    if (u.suicide && s.type === 'wall') {
      C.damageStruct(w, s, u.suicide * 0.5, u);
      u.hp = 0; u.dead = true;
      C.fx(w, 'boom', u.x, u.y, { dur: 0.6, size: 1.2 });
      return;
    }
    C.fx(w, 'slash', U.clamp(u.x, s.x, s.x + s.w), U.clamp(u.y, s.y, s.y + s.h), { dur: 0.22 });
  };

  C.attackUnit = function (w, u, t) {
    if (u.splash) {
      C.splashDamage(w, u.side, t.x, t.y, u.splash, u.dmg, u, true);
    } else {
      C.damageUnit(w, t, u.dmg, u);
      if (u.trait === 'slow') { t.slowT = Math.max(t.slowT, 2.2); }
    }
    C.fx(w, 'slash', t.x, t.y, { dur: 0.2 });
  };

  C.fireTower = function (w, s, t) {
    C.damageUnit(w, t, s.dmg, null);
    if (s.type === 'wizardtower') {
      C.splashDamage(w, s.side, t.x, t.y, 1.1, s.dmg * 0.5, null, true);
    }
    var c = s.type === 'wizardtower' ? '#8ff0ff' : (s.type === 'archertower' ? '#ffe0a0' : '#ffb060');
    w.proj.push({ x: s.cx, y: s.cy, tx: t.x, ty: t.y, t: 0, dur: 0.16 + U.dist(s.cx, s.cy, t.x, t.y) * 0.035, color: c });
  };

  C.updateTowers = function (w, dt) {
    for (var i = 0; i < w.structures.length; i++) {
      var s = w.structures[i];
      if (s.destroyed || !s.isDef) continue;
      if (s.stunT > 0) { s.stunT -= dt; continue; }
      if (s.hitT > 0) s.hitT -= dt;
      s.atkCd -= dt;
      if (s.atkCd > 0) continue;
      var best = null, bestD = s.range;
      var list = C.livingUnits(w, s.side === 'def' ? 'atk' : 'def');
      for (var j = 0; j < list.length; j++) {
        var u = list[j];
        if (u.flying && s.type === 'cannon') continue;
        var d = U.dist(s.cx, s.cy, u.x, u.y);
        if (d < bestD) { bestD = d; best = u; }
      }
      if (best) {
        s.atkCd = s.cd;
        C.fireTower(w, s, best);
      } else {
        s.atkCd = 0.2;
      }
    }
  };

  C.updateHeroAuras = function (w, dt) {
    for (var i = 0; i < w.units.length; i++) {
      var u = w.units[i];
      if (u.dead || u.role !== 'hero') continue;
      if (u.trait === 'heal') {
        u.healCd -= dt;
        if (u.healCd <= 0) {
          u.healCd = 1.0;
          var healed = 0;
          for (var j = 0; j < w.units.length; j++) {
            var a = w.units[j];
            if (a.dead || a.side !== u.side || a === u) continue;
            if (U.dist(u.x, u.y, a.x, a.y) > 3.2) continue;
            if (a.hp >= a.hpMax) continue;
            a.hp = Math.min(a.hpMax, a.hp + 40);
            healed++;
          }
          if (healed) {
            C.fx(w, 'heal', u.x, u.y, { dur: 1.0, r: 3.2 });
            C.fx(w, 'text', u.x, u.y - 0.5, { text: 'HEAL', color: '#9cf07a', dur: 0.8, kind: 'heal' });
          }
        }
      }
    }
  };

  C.buildOcc = function (w) {
    var gw = w.grid.w, gh = w.grid.h;
    var occ = new Array(gw * gh);
    for (var i = 0; i < w.structures.length; i++) {
      var s = w.structures[i];
      if (s.destroyed) continue;
      for (var x = s.x; x < s.x + s.w; x++) {
        for (var y = s.y; y < s.y + s.h; y++) {
          if (x < 0 || y < 0 || x >= gw || y >= gh) continue;
          occ[y * gw + x] = s;
        }
      }
    }
    w.occ = occ;
    w.occDirty = false;
  };

  C.occAt = function (w, x, y) {
    if (!w.occ) C.buildOcc(w);
    var gw = w.grid.w, gh = w.grid.h;
    var ix = Math.floor(x), iy = Math.floor(y);
    if (ix < 0 || iy < 0 || ix >= gw || iy >= gh) return null;
    return w.occ[iy * gw + ix] || null;
  };

  function heapPush(heap, node) {
    heap.push(node);
    var i = heap.length - 1;
    while (i > 0) {
      var p = (i - 1) >> 1;
      if (heap[p].f <= heap[i].f) break;
      var t = heap[p]; heap[p] = heap[i]; heap[i] = t;
      i = p;
    }
  }

  function heapPop(heap) {
    var top = heap[0];
    var last = heap.pop();
    if (heap.length) {
      heap[0] = last;
      var i = 0;
      for (;;) {
        var l = i * 2 + 1, r = l + 1, m = i;
        if (l < heap.length && heap[l].f < heap[m].f) m = l;
        if (r < heap.length && heap[r].f < heap[m].f) m = r;
        if (m === i) break;
        var t = heap[m]; heap[m] = heap[i]; heap[i] = t;
        i = m;
      }
    }
    return top;
  }

  C.findPath = function (w, sx, sy, target, allowWalls) {
    if (!w.occ || w.occDirty) C.buildOcc(w);
    var gw = w.grid.w, gh = w.grid.h;
    var occ = w.occ;
    var startX = U.clamp(Math.floor(sx), 0, gw - 1);
    var startY = U.clamp(Math.floor(sy), 0, gh - 1);
    var goals = {};
    var gx0 = 1e9, gy0 = 1e9;
    for (var tx = target.x; tx < target.x + target.w; tx++) {
      for (var ty = target.y; ty < target.y + target.h; ty++) {
        if (tx < 0 || ty < 0 || tx >= gw || ty >= gh) continue;
        goals[ty * gw + tx] = 1;
        if (Math.abs(tx - startX) + Math.abs(ty - startY) < Math.abs(gx0 - startX) + Math.abs(gy0 - startY)) {
          gx0 = tx; gy0 = ty;
        }
      }
    }
    if (gx0 > 1e8) return null;
    function h(idx) {
      var x = idx % gw, y = (idx / gw) | 0;
      return Math.abs(x - target.cx) + Math.abs(y - target.cy);
    }
    var gScore = {}, came = {}, closed = {};
    var startIdx = startY * gw + startX;
    gScore[startIdx] = 0;
    var heap = [];
    heapPush(heap, { i: startIdx, f: h(startIdx) });
    var found = -1, guard = 0;
    while (heap.length && guard++ < 2200) {
      var cur = heapPop(heap);
      var idx = cur.i;
      if (closed[idx]) continue;
      closed[idx] = 1;
      if (goals[idx]) { found = idx; break; }
      var cx = idx % gw, cy = (idx / gw) | 0;
      for (var d = 0; d < 4; d++) {
        var nx = cx + (d === 0 ? 1 : d === 1 ? -1 : 0);
        var ny = cy + (d === 2 ? 1 : d === 3 ? -1 : 0);
        if (nx < 0 || ny < 0 || nx >= gw || ny >= gh) continue;
        var nIdx = ny * gw + nx;
        if (closed[nIdx]) continue;
        var st = occ[nIdx];
        var step = 1;
        if (st && !goals[nIdx]) {
          if (st.type === 'wall') step = allowWalls ? 7 : Infinity;
          else step = allowWalls ? 26 : Infinity;
        }
        if (!isFinite(step)) continue;
        var ng = gScore[idx] + step;
        if (gScore[nIdx] === undefined || ng < gScore[nIdx]) {
          gScore[nIdx] = ng;
          came[nIdx] = idx;
          heapPush(heap, { i: nIdx, f: ng + h(nIdx) * 0.9 });
        }
      }
    }
    if (found < 0) return null;
    var path = [];
    var node = found;
    var safety = 0;
    while (node !== startIdx && safety++ < 400) {
      path.push({ x: (node % gw) + 0.5, y: ((node / gw) | 0) + 0.5, idx: node });
      node = came[node];
      if (node === undefined) break;
    }
    path.reverse();
    return path;
  };

  C.clearLine = function (w, ax, ay, bx, by) {
    var steps = Math.ceil(U.dist(ax, ay, bx, by) * 3);
    for (var i = 1; i <= steps; i++) {
      var t = i / steps;
      var s = C.occAt(w, U.lerp(ax, bx, t), U.lerp(ay, by, t));
      if (s && s.type !== undefined) return false;
    }
    return true;
  };

  function steer(u, tx, ty, speed, dt) {
    var vx = tx - u.x, vy = ty - u.y;
    var vil = Math.sqrt(vx * vx + vy * vy);
    if (vil < 0.0001) return;
    u.x += (vx / vil) * speed * dt;
    u.y += (vy / vil) * speed * dt;
    u.face = vx >= 0 ? 1 : -1;
    u.walk += dt * 7;
  }

  C.nearestEnemyUnit = function (w, u) {
    var best = null, bestD = 1e9;
    for (var i = 0; i < w.units.length; i++) {
      var e = w.units[i];
      if (e.dead || e.side === u.side) continue;
      var d = U.dist(u.x, u.y, e.x, e.y);
      if (d < bestD) { bestD = d; best = e; }
    }
    return best;
  };

  C.updateUnits = function (w, dt) {
    var i, j, u;
    for (i = 0; i < w.units.length; i++) {
      u = w.units[i];
      if (u.dead) continue;
      if (u.hitT > 0) u.hitT -= dt;
      if (u.slowT > 0) u.slowT -= dt;
      if (u.buffT > 0) u.buffT -= dt;
      var slowMult = u.slowT > 0 ? 0.5 : 1;
      var buffMult = u.buffT > 0 ? 1.6 : 1;

      u.atkCd -= dt * slowMult * buffMult;
      u.retargetT -= dt;

      var target = u.targetId ? C.structById(w, u.targetId) : null;
      if (!target || target.destroyed) {
        target = C.pickTarget(w, u);
        u.targetId = target ? target.id : null;
        u.path = null;
        u.retargetT = 0.6 + Math.random() * 0.4;
      }

      var sp = u.speed * slowMult * buffMult;

      if (!target) {
        var foe = C.nearestEnemyUnit(w, u);
        if (!foe) continue;
        var fd = U.dist(u.x, u.y, foe.x, foe.y);
        var fReach = Math.max(u.range, 0.9) + 0.25;
        if (fd > fReach) {
          steer(u, foe.x, foe.y, sp, dt);
          if (u.path) u.path = null;
        }
      } else {
        var reach = u.range + (u.role === 'hero' ? 0.45 : 0.3);
        var dist = C.distToStruct(u, target);

        if (dist <= reach) {
          if (u.atkCd <= 0) {
            u.atkCd = u.cd / buffMult;
            if (u.trait === 'rage') u.atkCd *= U.lerp(1, 0.55, 1 - u.hp / u.hpMax);
            C.attackStruct(w, u, target);
          }
        } else if (u.flying || u.trait === 'assassin') {
          var ax = U.clamp(u.x, target.x, target.x + target.w);
          var ay = U.clamp(u.y, target.y, target.y + target.h);
          steer(u, ax, ay, sp, dt);
        } else {
          u.pathT = (u.pathT || 0) - dt;
          if (!u.path || u.pathTarget !== target.id || u.pathT <= 0) {
            u.path = C.findPath(w, u.x, u.y, target, false);
            u.breaking = false;
            if (!u.path) {
              u.path = C.findPath(w, u.x, u.y, target, true);
              u.breaking = true;
            }
            u.pathTarget = target.id;
            u.pathT = 1.2 + Math.random() * 0.7;
            u.wp = 0;
          }
          var moved = false;
          if (u.path && u.path.length) {
            while (u.wp < u.path.length && U.dist(u.x, u.y, u.path[u.wp].x, u.path[u.wp].y) < 0.42) u.wp++;
            var skipTo = u.wp;
            for (var k = Math.min(u.path.length - 1, u.wp + 4); k > u.wp; k--) {
              if (C.clearLine(w, u.x, u.y, u.path[k].x, u.path[k].y)) { skipTo = k; break; }
            }
            u.wp = skipTo;
            if (u.wp >= u.path.length) {
              steer(u, U.clamp(u.x, target.x, target.x + target.w), U.clamp(u.y, target.y, target.y + target.h), sp, dt);
              moved = true;
            } else {
              var wp = u.path[u.wp];
              var occStruct = C.occAt(w, wp.x, wp.y);
              if (occStruct && !occStruct.destroyed && occStruct.side !== u.side && occStruct.type === 'wall') {
                u.targetId = occStruct.id;
                u.path = null;
              } else {
                steer(u, wp.x, wp.y, sp, dt);
                moved = true;
              }
            }
          }
          if (!moved) {
            var blocked = C.occAt(w, u.x + Math.sign(target.cx - u.x) * 0.6, u.y + Math.sign(target.cy - u.y) * 0.6);
            if (blocked && !blocked.destroyed && blocked.side !== u.side && blocked !== target) {
              u.targetId = blocked.id;
              u.path = null;
            } else {
              steer(u, U.clamp(u.x, target.x, target.x + target.w), U.clamp(u.y, target.y, target.y + target.h), sp, dt);
            }
          }
        }
      }

      if (u.lastX !== undefined) {
        var movedDist = Math.abs(u.x - u.lastX) + Math.abs(u.y - u.lastY);
        if (movedDist < 0.004) {
          u.stuck = (u.stuck || 0) + dt;
          if (u.stuck > 0.9) {
            u.stuck = 0;
            u.path = null;
            u.targetId = null;
            u.retargetT = 0;
          }
        } else u.stuck = 0;
      }
      u.lastX = u.x;
      u.lastY = u.y;

      for (j = 0; j < w.units.length; j++) {
        var o = w.units[j];
        if (o === u || o.dead || o.side !== u.side) continue;
        var ddx = u.x - o.x, ddy = u.y - o.y;
        var d2 = ddx * ddx + ddy * ddy;
        if (d2 > 0.0001 && d2 < 0.34) {
          var dd = Math.sqrt(d2);
          var push = (0.58 - dd) * dt * 1.5;
          u.x += (ddx / dd) * push;
          u.y += (ddy / dd) * push;
        }
      }
      u.x = U.clamp(u.x, 0.05, w.grid.w - 0.05);
      u.y = U.clamp(u.y, 0.05, w.grid.h - 0.05);
    }

    for (i = 0; i < w.units.length; i++) {
      u = w.units[i];
      if (u.dead) continue;
      var tgt = null, td = 1e9;
      for (j = 0; j < w.units.length; j++) {
        var e = w.units[j];
        if (e.dead || e.side === u.side) continue;
        var d3 = U.dist(u.x, u.y, e.x, e.y);
        if (d3 < td && d3 <= Math.max(u.range, 1.1)) { td = d3; tgt = e; }
      }
      if (tgt && u.atkCd <= 0) {
        u.atkCd = u.cd;
        C.attackUnit(w, u, tgt);
      }
    }
  };

  C.addSpawning = function (w, dt) {
    if (!w.spawnQueue.length) return;
    w.spawnTimer -= dt;
    if (w.spawnTimer > 0) return;
    w.spawnTimer = 0.9;
    var next = w.spawnQueue.shift();
    if (!next) return;
    var stats = C.unitStats(next.unit, 1, next.scale || 1);
    var u = C.newUnit(next.side, next.unit, next.x, next.y, stats);
    w.units.push(u);
    C.fx(w, 'spawn', next.x, next.y, { dur: 0.6 });
  };

  C.updateWorld = function (w, dt) {
    if (w.over) return;
    w.time += dt;
    C.updateUnits(w, dt);
    C.updateTowers(w, dt);
    C.updateHeroAuras(w, dt);
    C.addSpawning(w, dt);

    for (var i = w.proj.length - 1; i >= 0; i--) {
      var p = w.proj[i];
      p.t += dt;
      if (p.t >= p.dur) w.proj.splice(i, 1);
    }
    for (var f = w.fx.length - 1; f >= 0; f--) {
      w.fx[f].t += dt;
      if (w.fx[f].t >= w.fx[f].dur) w.fx.splice(f, 1);
    }
    if (w.units.length > 90) {
      w.units = w.units.filter(function (u) { return !u.dead; });
    }
    C.checkEnd(w);
  };

  C.destructionPct = function (w) {
    if (!w.totalStruct) return 0;
    return Math.min(1, w.destroyed / w.totalStruct);
  };

  C.starsFor = function (pct) {
    if (pct >= 0.999) return 3;
    if (pct >= 0.75) return 2;
    if (pct >= 0.5) return 1;
    return 0;
  };

  C.checkEnd = function (w) {
    if (w.over) return;
    var pct = C.destructionPct(w);
    var atk = C.livingUnits(w, 'atk');
    var def = C.livingUnits(w, 'def');
    var reason = null;
    var canDeployMore = false;
    for (var k in w.deployable) if (w.deployable[k] > 0) canDeployMore = true;
    if (w.heroesAvailable && w.heroesAvailable.length) canDeployMore = true;
    if (pct >= 0.999) reason = 'razed';
    else if (w.time >= w.duration) reason = 'timeout';
    else if (!atk.length && !w.spawnQueue.length) {
      if (w.mode === 'defense') reason = 'wiped';
      else if (w.stats.deployed > 0 && !canDeployMore) reason = 'wiped';
    }
    if (reason) C.finish(w, reason);
  };

  C.finish = function (w, reason) {
    if (w.over) return;
    w.over = true;
    var pct = C.destructionPct(w);
    w.stars = C.starsFor(pct);
    w.result = {
      reason: reason,
      pct: pct,
      stars: w.stars,
      gold: Math.round(w.lootPool.gold * pct),
      mana: Math.round(w.lootPool.mana * pct),
      kills: w.stats.kills,
      lost: w.stats.lost,
      deployed: w.stats.deployed
    };
    w.result.win = w.side === 'atk' ? pct >= 0.5 : pct < 0.5;
    w.result.surrender = reason === 'surrender';
    w.loot = { gold: w.result.gold, mana: w.result.mana };
  };

  C.deploy = function (w, kind, x, y) {
    if (w.over) return { ok: false, why: 'Battle is over' };
    if (!w.deployable[kind] || w.deployable[kind] <= 0) return { ok: false, why: 'None left' };
    var ok = C.validDeploySpot(w, x, y);
    if (!ok) return { ok: false, why: 'Deploy in the outer ring' };
    w.deployable[kind] -= 1;
    var stats = C.unitStats(kind, 1, w.unitScale || 1);
    var u = C.newUnit(w.side, kind, x, y, stats);
    w.units.push(u);
    w.stats.deployed++;
    C.fx(w, 'spawn', x, y, { dur: 0.5 });
    return { ok: true, unit: u };
  };

  C.validDeploySpot = function (w, x, y) {
    var m = 4;
    if (x < 0 || y < 0 || x > w.grid.w || y > w.grid.h) return false;
    var edge = Math.min(x, y, w.grid.w - x, w.grid.h - y);
    return edge <= m;
  };

  C.deployHero = function (w, heroId, level, x, y) {
    if (w.over) return { ok: false, why: 'Battle is over' };
    var idx = w.heroesAvailable.indexOf(heroId);
    if (idx < 0) return { ok: false, why: 'Hero not in this battle' };
    if (!C.validDeploySpot(w, x, y)) return { ok: false, why: 'Deploy in the outer ring' };
    w.heroesAvailable.splice(idx, 1);
    var u = C.newHero(w.side, heroId, level);
    u.x = x; u.y = y;
    w.units.push(u);
    w.stats.deployed++;
    C.fx(w, 'spawn', x, y, { dur: 0.8, big: true });
    return { ok: true, unit: u };
  };

  C.castSpell = function (w, id, level, x, y) {
    if (w.over) return { ok: false, why: 'Battle is over' };
    if (!w.spells[id] || w.spells[id] <= 0) return { ok: false, why: 'No casts left' };
    var p = D.spellPower(id, level);
    var enemySide = w.side === 'atk' ? 'def' : 'atk';
    w.spells[id] -= 1;
    if (id === 'fireball' || id === 'lightning' || id === 'frost') {
      C.splashDamage(w, w.side, x, y, p.radius, p.dmg, null, false);
      if (id === 'frost') {
        for (var i = 0; i < w.units.length; i++) {
          var u = w.units[i];
          if (u.dead || u.side === w.side) continue;
          if (U.dist(x, y, u.x, u.y) <= p.radius) u.slowT = Math.max(u.slowT, p.slowTime);
        }
        for (var k = 0; k < w.structures.length; k++) {
          var s = w.structures[k];
          if (!s.destroyed && s.side !== w.side && U.dist(x, y, s.cx, s.cy) <= p.radius) s.stunT = Math.max(s.stunT, 2);
        }
      }
      C.fx(w, id === 'lightning' ? 'bolt' : (id === 'frost' ? 'frost' : 'fire'), x, y, { dur: 1.0, r: p.radius });
    } else if (id === 'heal') {
      for (var a = 0; a < w.units.length; a++) {
        var v = w.units[a];
        if (v.dead || v.side !== w.side) continue;
        if (U.dist(x, y, v.x, v.y) > p.radius) continue;
        v.hp = Math.min(v.hpMax, v.hp + p.heal);
      }
      C.fx(w, 'heal', x, y, { dur: 1.2, r: p.radius });
    } else if (id === 'rage') {
      for (var b = 0; b < w.units.length; b++) {
        var q = w.units[b];
        if (q.dead || q.side !== w.side) continue;
        if (U.dist(x, y, q.x, q.y) > p.radius) continue;
        q.buffT = Math.max(q.buffT, p.buffTime);
      }
      C.fx(w, 'rage', x, y, { dur: 1.2, r: p.radius });
    }
    return { ok: true };
  };

  C.generateVillage = function (keepLevel, wave, seed) {
    var rnd = U.seed(seed || (keepLevel * 7919 + wave * 104729 + 13));
    var g = { w: D.GRID.w, h: D.GRID.h };
    var occ = {};
    var list = [];
    var level = U.clamp(keepLevel, 1, 8);
    var scale = 1 + (level - 1) * 0.075 + wave * 0.012;

    function fits(x, y, w, h) {
      if (x < 2 || y < 2 || x + w > g.w - 2 || y + h > g.h - 2) return false;
      for (var i = 0; i < w; i++) for (var j = 0; j < h; j++) {
        if (occ[(x + i) + ',' + (y + j)]) return false;
      }
      return true;
    }
    var M = 4;
    function put(type) {
      var def = D.BUILDINGS[type];
      for (var tries = 0; tries < 120; tries++) {
        var x = M + Math.floor(rnd() * (g.w - def.w - M * 2));
        var y = M + Math.floor(rnd() * (g.h - def.h - M * 2));
        if (Math.abs(x + def.w / 2 - g.w / 2) < 3 && Math.abs(y + def.h / 2 - g.h / 2) < 3 && type !== 'keep') {
          if (rnd() < 0.7) continue;
        }
        if (!fits(x, y, def.w, def.h)) continue;
        for (var i = 0; i < def.w; i++) for (var j = 0; j < def.h; j++) occ[(x + i) + ',' + (y + j)] = 1;
        var s = C.newStructure('def', type, x, y, level, 0);
        s.scale = scale;
        s.hp = Math.round(s.hpMax * scale);
        s.hpMax = s.hp;
        s.dmg *= scale * 0.95;
        list.push(s);
        return s;
      }
      return null;
    }

    put('keep');
    var nTowers = 2 + Math.min(4, Math.floor(level / 2));
    for (var i = 0; i < nTowers; i++) {
      var t = rnd() < 0.55 ? 'cannon' : (level >= 4 && rnd() < 0.35 ? 'wizardtower' : 'archertower');
      put(t);
    }
    for (var r = 0; r < 2 + Math.floor(level / 2); r++) put(rnd() < 0.5 ? 'goldmine' : 'manawell');
    for (var v = 0; v < 1 + Math.floor(level / 3); v++) put(rnd() < 0.5 ? 'goldvault' : 'manasilo');
    put('barracks');
    if (level >= 3) put('herohall');
    if (level >= 4) put('library');

    var keep = list.filter(function (s) { return s.type === 'keep'; })[0];
    if (keep) {
      for (var ring = 0; ring < 2; ring++) {
        var pad = 2 + ring;
        for (var x = keep.x - pad; x < keep.x + keep.w + pad; x++) {
          for (var y = keep.y - pad; y < keep.y + keep.h + pad; y++) {
            var inside = x >= keep.x - pad + 1 && x < keep.x + keep.w + pad - 1 && y >= keep.y - pad + 1 && y < keep.y + keep.h + pad - 1;
            if (inside) continue;
            if (x < 1 || y < 1 || x >= g.w - 1 || y >= g.h - 1) continue;
            if (rnd() < 0.42) continue;
            if (!fits(x, y, 1, 1)) continue;
            occ[x + ',' + y] = 1;
            var wl = C.newStructure('def', 'wall', x, y, level, 0);
            wl.hp = Math.round(wl.hpMax * scale);
            wl.hpMax = wl.hp;
            list.push(wl);
          }
        }
      }
    }
    return { structures: list, level: level };
  };

  C.createRaid = function (st, opts) {
    opts = opts || {};
    var wave = st.wave || 0;
    var kl = root.State.keepLevel(st);
    var seedVal = opts.seed || ((Math.random() * 1e9) | 0);
    var targetLevel = U.clamp(opts.level || kl, 1, 8);
    var village = C.generateVillage(targetLevel, wave, seedVal);
    var loot = D.raidLoot(targetLevel, wave);
    var mult = root.State.lootMult(st);
    loot.gold = Math.round(loot.gold * mult * (0.85 + Math.random() * 0.4));
    loot.mana = Math.round(loot.mana * mult * (0.85 + Math.random() * 0.4));

    var deployable = {};
    D.UNIT_ORDER.forEach(function (u) { deployable[u] = st.army[u] || 0; });
    var heroes = root.State.heroesFor(st, 'raid');
    var spells = {};
    D.SPELL_ORDER.forEach(function (id) {
      var lv = root.State.spellLevel(st, id);
      var p = lv > 0 ? D.spellPower(id, lv) : null;
      if (p && p.casts > 0) spells[id] = p.casts;
    });

    var world = C.createWorld({
      mode: 'raid',
      side: 'atk',
      structures: village.structures,
      loot: loot,
      unitScale: 1 + 0.12 * (kl - 1),
      deployable: deployable,
      heroes: heroes,
      spells: spells,
      duration: 165,
      name: (['Ashen Camp', 'Blackroot Hold', 'Rustmarch Outpost', 'Ember Watch', 'Grimhollow'])[seedVal % 5] + ' ' + U.roman(wave + 1),
      seed: seedVal,
      enemyLevel: village.level
    });
    world.initialDeployable = Object.assign({}, deployable);
    return world;
  };

  C.createDefense = function (st) {
    var wave = st.wave + 1;
    var kl = root.State.keepLevel(st);
    var stoneBonus = root.State.passiveBonus(st, 'hp');
    var tideBonus = st.diplo.tide >= 55 ? 0.08 : 0;
    var structures = [];
    st.buildings.forEach(function (b) {
      if (b.level <= 0) return;
      var s = C.newStructure('def', b.type, b.x, b.y, b.level, stoneBonus + tideBonus);
      s.hp = s.hp * U.clamp(b.hp / (b.hpMax || 1), 0.35, 1);
      s.hpMax = D.hpAt(b.type, b.level) * (1 + stoneBonus + tideBonus);
      s.buildingId = b.id;
      if (s.hp <= 0) { s.hp = 1; }
      structures.push(s);
    });

    var comp = D.invasionComp(wave);
    var power = D.invasionPower(wave);
    var queue = [];
    var i;
    for (var kind in comp) {
      for (i = 0; i < comp[kind]; i++) {
        var edge = Math.floor(Math.random() * 4);
        var x, y;
        if (edge === 0) { x = 0.5 + Math.random() * 2; y = 1 + Math.random() * (D.GRID.h - 2); }
        else if (edge === 1) { x = D.GRID.w - 0.5 - Math.random() * 2; y = 1 + Math.random() * (D.GRID.h - 2); }
        else if (edge === 2) { x = 1 + Math.random() * (D.GRID.w - 2); y = 0.5 + Math.random() * 2; }
        else { x = 1 + Math.random() * (D.GRID.w - 2); y = D.GRID.h - 0.5 - Math.random() * 2; }
        queue.push({ unit: kind, side: 'atk', x: x, y: y, scale: power * 0.92 });
      }
    }
    queue = U.shuffle(Math.random, queue);

    var garrisonHeroes = root.State.heroesFor(st, 'defend');
    var spells = {};
    D.SPELL_ORDER.forEach(function (id) {
      var lv = root.State.spellLevel(st, id);
      var p = lv > 0 ? D.spellPower(id, lv) : null;
      if (p && p.casts > 0) spells[id] = p.casts;
    });

    var world = C.createWorld({
      mode: 'defense',
      side: 'def',
      structures: structures,
      loot: { gold: st.res.gold * 0.22, mana: st.res.mana * 0.22 },
      spells: spells,
      spawnQueue: queue,
      duration: 170,
      name: 'Invasion ' + U.roman(wave),
      enemyLevel: 1,
      seed: wave * 977 + 5
    });

    garrisonHeroes.forEach(function (id, idx) {
      var h = st.heroes[id];
      var u = C.newHero('def', id, h ? h.level : 1);
      var keep = structures.filter(function (s) { return s.type === 'keep'; })[0] || structures[0];
      var ang = (idx / Math.max(1, garrisonHeroes.length)) * Math.PI * 2;
      u.x = U.clamp((keep ? keep.cx : D.GRID.w / 2) + Math.cos(ang) * 1.8, 0.5, D.GRID.w - 0.5);
      u.y = U.clamp((keep ? keep.cy : D.GRID.h / 2) + Math.sin(ang) * 1.8, 0.5, D.GRID.h - 0.5);
      world.units.push(u);
    });

    var militia = [];
    D.UNIT_ORDER.forEach(function (kind) {
      var n = Math.min(st.army[kind] || 0, kind === 'drake' ? 1 : 6);
      for (var i2 = 0; i2 < n; i2++) militia.push(kind);
    });
    var keepS = structures.filter(function (s) { return s.type === 'keep'; })[0] || structures[0];
    militia.slice(0, 18).forEach(function (kind, idx) {
      var stats = C.unitStats(kind, 1, 1.05 * (1 + 0.12 * (kl - 1)));
      var ang = (idx / 18) * Math.PI * 2;
      var u = C.newUnit('def', kind, U.clamp((keepS ? keepS.cx : 13) + Math.cos(ang) * 2.4, 0.5, D.GRID.w - 0.5),
        U.clamp((keepS ? keepS.cy : 13) + Math.sin(ang) * 2.4, 0.5, D.GRID.h - 0.5), stats);
      world.units.push(u);
    });

    world.wave = wave;
    return world;
  };

  C.applyBattleResult = function (st, world) {
    var res = world.result;
    if (!res) return { gold: 0, mana: 0, crowns: 0, xp: 0 };
    if (world.resultApplied) return world.appliedResult;
    world.resultApplied = true;
    var out = { gold: 0, mana: 0, crowns: 0, xp: 0, pct: res.pct, stars: res.stars, surrender: !!res.surrender };
    var State = root.State;
    if (world.mode === 'raid') {
      st.stats.raids++;
      out.gold = root.State.gain(st, 'gold', res.gold);
      out.mana = root.State.gain(st, 'mana', res.mana);
      st.stats.goldLooted += res.gold;
      st.stats.manaLooted += res.mana;
      out.xp = Math.round(40 * (res.pct + 0.2));
      if (res.stars >= 1) {
        st.stats.raidsWon++;
        out.crowns = res.stars >= 3 ? 3 : 1;
        st.res.crowns += out.crowns;
        st.wave = Math.max(st.wave, st.wave + 0);
      }
      st.wave += res.stars >= 2 ? 1 : 0;
      var spent = {};
      if (world.initialDeployable) {
        D.UNIT_ORDER.forEach(function (kind) {
          var used = (world.initialDeployable[kind] || 0) - (world.deployable[kind] || 0);
          if (used > 0) {
            st.army[kind] = Math.max(0, (st.army[kind] || 0) - used);
            spent[kind] = used;
          }
        });
      }
      out.spent = spent;
      out.survivors = world.units.filter(function (u) { return !u.dead && u.side === 'atk'; }).length;
      root.State.log(st, 'Raid on ' + world.name + ': ' + Math.round(res.pct * 100) + '% razed, ' +
        U.fmt(out.gold) + ' gold, ' + U.fmt(out.mana) + ' mana.', res.stars >= 1 ? 'good' : 'warn');
    } else {
      st.stats.waves++;
      var stolen = { gold: 0, mana: 0 };
      if (res.pct > 0) {
        var frac = Math.min(0.3, res.pct * 0.22);
        stolen.gold = Math.floor(st.res.gold * frac);
        stolen.mana = Math.floor(st.res.mana * frac);
        st.res.gold -= stolen.gold;
        st.res.mana -= stolen.mana;
      }
      if (res.surrender) {
        st.waveTimer = Math.max(60, D.invasionInterval(st.wave) * 0.6);
        out.xp = 5;
        out.stolen = stolen;
        root.State.log(st, 'You abandoned the walls. The Horde looted what it could.', 'bad');
      } else if (res.win) {
        out.crowns = res.pct === 0 ? 3 : 1;
        st.res.crowns += out.crowns;
        out.gold = Math.round(400 * (1 + st.wave * 0.25) * root.State.lootMult(st));
        out.mana = Math.round(400 * (1 + st.wave * 0.25) * root.State.lootMult(st));
        st.res.gold = Math.min(root.State.capacity(st, 'gold'), st.res.gold + out.gold);
        st.res.mana = Math.min(root.State.capacity(st, 'mana'), st.res.mana + out.mana);
        out.xp = 55 + st.wave * 8;
        st.wave += 1;
        st.waveTimer = D.invasionInterval(st.wave);
        root.State.log(st, 'Invasion ' + world.wave + ' repelled. The bards will sing of it.', 'epic');
      } else {
        st.waveTimer = Math.max(60, D.invasionInterval(st.wave) * 0.9);
        out.xp = 25;
        out.stolen = stolen;
        root.State.log(st, 'The village burned. ' + U.fmt(stolen.gold) + ' gold and ' + U.fmt(stolen.mana) + ' mana stolen.', 'bad');
      }
      st.buildings.forEach(function (b) {
        if (b.level > 0) b.hp = Math.max(Math.round(b.hpMax * 0.4), Math.round(b.hp));
      });
    }
    root.State.addXp(st, out.xp);
    world.appliedResult = out;
    return out;
  };

  root.Combat = C;
})(typeof window !== 'undefined' ? window : globalThis);
