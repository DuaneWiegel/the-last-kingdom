(function (root) {
  'use strict';

  var D = root.DATA, U = root.U, State = root.State, Combat = root.Combat;
  var Render = root.Render, UI = root.UI, Art = root.Art;

  var Game = {};
  root.Game = Game;

  var canvas, lastT = 0, uiAccum = 0, saveAccum = 0;
  var ptr = { down: false, moved: false, x: 0, y: 0, lastX: 0, lastY: 0 };
  var time = 0;

  var Sfx = {
    ctx: null,
    enabled: true,
    ensure: function () {
      if (this.ctx || typeof AudioContext === 'undefined') return;
      try { this.ctx = new AudioContext(); } catch (e) { this.ctx = null; }
    },
    blip: function (freq, dur, type, gain) {
      if (!this.enabled) return;
      this.ensure();
      if (!this.ctx) return;
      var c = this.ctx;
      if (c.state === 'suspended') c.resume();
      var o = c.createOscillator();
      var g = c.createGain();
      o.type = type || 'square';
      o.frequency.value = freq;
      g.gain.value = 0;
      o.connect(g);
      g.connect(c.destination);
      var now = c.currentTime;
      g.gain.setValueAtTime(0, now);
      g.gain.linearRampToValueAtTime(gain || 0.05, now + 0.008);
      g.gain.exponentialRampToValueAtTime(0.0001, now + dur);
      o.start(now);
      o.stop(now + dur + 0.02);
    },
    click: function () { this.blip(520, 0.05, 'square', 0.035); },
    coin: function () { this.blip(880, 0.07, 'square', 0.04); var s = this; setTimeout(function () { s.blip(1180, 0.07, 'square', 0.03); }, 55); },
    build: function () { this.blip(180, 0.14, 'sawtooth', 0.05); },
    error: function () { this.blip(120, 0.12, 'square', 0.05); },
    hit: function () { this.blip(240 + Math.random() * 120, 0.05, 'square', 0.02); },
    boom: function () { this.blip(80, 0.25, 'sawtooth', 0.06); },
    win: function () { var s = this; [523, 659, 784, 1046].forEach(function (f, i) { setTimeout(function () { s.blip(f, 0.16, 'square', 0.045); }, i * 110); }); },
    lose: function () { var s = this; [392, 330, 262].forEach(function (f, i) { setTimeout(function () { s.blip(f, 0.22, 'sawtooth', 0.05); }, i * 150); }); }
  };
  Game.sfx = Sfx;

  Game.soundOn = true;
  Game.newArmed = false;
  Game.mode = 'village';
  Game.state = null;
  Game.world = null;
  Game.buildMode = null;
  Game.ghost = null;
  Game.hover = null;
  Game.selectedBuilding = null;
  Game.deployKind = null;
  Game.spellKind = null;
  Game.raidTargets = null;
  Game.didBoot = false;

  var NAMES = ['Ashen Camp', 'Blackroot Hold', 'Rustmarch Outpost', 'Ember Watch', 'Grimhollow Keep',
    'Cinder Pit', 'Sootfall Bastion', 'Redwind Stockade', 'Mournford', 'Char Hall'];

  Game.scout = function () {
    var st = Game.state;
    var kl = State.keepLevel(st);
    var list = [];
    var pool = U.shuffle(Math.random, NAMES.slice());
    for (var i = 0; i < 3; i++) {
      var lv = U.clamp(kl + (i === 0 ? -1 : (i === 1 ? 0 : 1)), 1, 8);
      var loot = D.raidLoot(lv, st.wave);
      var towers = 2 + Math.floor(lv / 2) + i;
      list.push({
        name: pool[i % pool.length],
        level: lv,
        towers: towers,
        diff: i === 0 ? 'EASY' : (i === 1 ? 'FAIR' : 'HARD'),
        loot: { gold: Math.round(loot.gold * (0.8 + i * 0.35)), mana: Math.round(loot.mana * (0.8 + i * 0.35)) },
        seed: (Math.random() * 1e9) | 0
      });
    }
    Game.raidTargets = list;
  };

  Game.hasSave = function () {
    try { return !!(typeof localStorage !== 'undefined' && localStorage.getItem(D.SAVE_KEY)); } catch (e) { return false; }
  };

  Game.setSound = function (on) {
    Game.soundOn = !!on;
    Sfx.enabled = !!on;
    if (Game.state) Game.state.muted = !on;
    try { if (typeof localStorage !== 'undefined') localStorage.setItem('tlk_sound', on ? '1' : '0'); } catch (e) {}
  };

  Game.toggleFullscreen = function () {
    var el = document.documentElement;
    var doc = document;
    var active = doc.fullscreenElement || doc.webkitFullscreenElement;
    try {
      if (active) {
        (doc.exitFullscreen || doc.webkitExitFullscreen || function () {}).call(doc);
      } else {
        (el.requestFullscreen || el.webkitRequestFullscreen || function () {}).call(el);
      }
    } catch (e) {}
  };

  Game.requestNew = function () {
    var btn = document.getElementById('btn-new');
    if (Game.hasSave() && !Game.newArmed) {
      Game.newArmed = true;
      btn.textContent = 'ERASE SAVE? CLICK AGAIN';
      btn.classList.add('danger');
      setTimeout(function () {
        Game.newArmed = false;
        btn.textContent = 'NEW KINGDOM';
        btn.classList.remove('danger');
      }, 4000);
      return;
    }
    Game.newArmed = false;
    State.clearSave();
    if (btn) { btn.textContent = 'NEW KINGDOM'; btn.classList.remove('danger'); }
    Game.boot(false);
  };

  Game.boot = function (useSave) {
    if (Sfx) Sfx.ensure();
    var loaded = useSave ? State.load() : null;
    if (loaded) {
      Game.state = loaded;
      State.applyOffline(Game.state);
      Game.setSound(!Game.state.muted);
      UI.toast('Realm restored', 'good');
    } else {
      Game.state = State.create();
      Game.state.muted = !Game.soundOn;
      Sfx.enabled = Game.soundOn;
      UI.toast('A new kingdom rises', 'epic');
    }
    Game.scout();
    Game.mode = 'village';
    Game.world = null;
    Game.didBoot = true;
    UI.hideBoot();
    Render.resize();
    Render.centerGrid();
    UI.logLine({ text: 'Your reign begins. Build, train, and hold the walls.', kind: 'epic' });
    if (!loaded) {
      setTimeout(function () { UI.open('help'); }, 500);
    }
    lastT = performance.now();
    requestAnimationFrame(frame);
  };

  Game.saveNow = function (notify) {
    if (!Game.state) return;
    var ok = State.save(Game.state);
    if (notify) UI.toast(ok ? 'Saved' : 'This browser blocks saving', ok ? 'good' : 'bad');
  };

  Game.resetKingdom = function () {
    State.clearSave();
    Game.state = State.create();
    Game.mode = 'village';
    Game.world = null;
    Game.selectedBuilding = null;
    UI.hideInspector();
    Game.scout();
    Render.invalidateTerrain();
    Render.centerGrid();
    UI.toast('The old realm is ash. A new one begins.', 'epic');
  };

  Game.toggleMute = function () {
    Game.setSound(!Game.soundOn);
    UI.toast(Game.soundOn ? 'Sound on' : 'Sound off');
  };

  Game.collect = function (id) {
    var b = State.byId(Game.state, id);
    if (!b) return;
    var got = State.collect(Game.state, b);
    var def = D.BUILDINGS[b.type];
    if (got > 0) {
      UI.toast('+' + U.fmt(got) + ' ' + def.prod, 'good');
      Sfx.coin();
      var p = Render.worldToScreen(b.x + 0.5, b.y + 0.5);
      Game.floatText(p.x, p.y - 20, '+' + U.fmt(got), def.prod === 'gold' ? '#f0c850' : '#59dcef');
    }
    UI.inspector(b);
  };

  Game.collectAll = function () {
    var st = Game.state;
    var got = State.collectAll(st);
    if (got.gold || got.mana) {
      UI.toast('+' + U.fmt(got.gold) + ' gold · +' + U.fmt(got.mana) + ' mana', 'good');
      Sfx.coin();
    } else UI.toast('Nothing to collect');
    UI.refresh();
  };

  Game.startBuild = function (type) {
    var chk = State.canBuild(Game.state, type);
    if (!chk.ok) { UI.toast(chk.why, 'bad'); Sfx.error(); return; }
    Game.buildMode = type;
    Game.selectedBuilding = null;
    UI.hideInspector();
    document.body.classList.add('cursor-build');
    UI.toast('Place the ' + D.BUILDINGS[type].name);
  };

  Game.cancelBuild = function () {
    Game.buildMode = null;
    Game.ghost = null;
    document.body.classList.remove('cursor-build');
  };

  Game.selectBuilding = function (id) {
    if (id === null) {
      Game.selectedBuilding = null;
      UI.hideInspector();
      return;
    }
    var b = State.byId(Game.state, id);
    Game.selectedBuilding = b;
    if (UI.current) { UI.close(); }
    UI.inspector(b);
  };

  Game.upgrade = function (id) {
    var b = State.byId(Game.state, id);
    if (!b) return;
    var res = State.upgrade(Game.state, b);
    if (!res.ok) { UI.toast(res.why, 'bad'); Sfx.error(); return; }
    Sfx.build();
    UI.toast('Upgrading to level ' + b.upgrading.level);
    Render.invalidateTerrain();
    UI.inspector(b);
  };

  Game.speedup = function (id) {
    var b = State.byId(Game.state, id);
    if (!b) return;
    if (State.speedup(Game.state, b)) { Sfx.build(); UI.toast('Construction rushed', 'good'); }
    else UI.toast('Not enough crowns', 'bad');
    UI.inspector(b);
  };

  Game.train = function (unit) {
    var res = State.train(Game.state, unit);
    if (!res.ok) { UI.toast(res.why, 'bad'); Sfx.error(); return false; }
    Sfx.click();
    return true;
  };

  Game.cancelTrain = function (idx) {
    State.cancelTrain(Game.state, idx);
    Sfx.click();
  };

  Game.recruitHero = function (id) {
    var res = State.recruitHero(Game.state, id);
    if (!res.ok) { UI.toast(res.why, 'bad'); Sfx.error(); return; }
    Sfx.win();
    UI.toast(D.HEROES[id].name + ' joins your court', 'epic');
  };

  Game.upgradeHero = function (id) {
    var res = State.upgradeHero(Game.state, id);
    if (!res.ok) { UI.toast(res.why, 'bad'); Sfx.error(); return; }
    Sfx.coin();
  };

  Game.setHeroRole = function (id, role) {
    State.setHeroRole(Game.state, id, role);
    Sfx.click();
  };

  Game.research = function (id) {
    var res = State.research(Game.state, id);
    if (!res.ok) { UI.toast(res.why, 'bad'); Sfx.error(); return; }
    Sfx.build();
    UI.toast('Research begun', 'magic');
  };

  Game.speedResearch = function () {
    if (State.speedupResearch(Game.state)) Sfx.build();
    else UI.toast('Not enough crowns', 'bad');
  };

  Game.diplo = function (faction, action) {
    var res = State.diplo(Game.state, faction, action);
    if (!res.ok) { UI.toast(res.why, 'bad'); Sfx.error(); return; }
    Sfx.coin();
  };

  Game.floaters = [];

  Game.floatText = function (sx, sy, text, color) {
    Game.floaters.push({ x: sx, y: sy, text: text, color: color, t: 0, dur: 1.3 });
  };

  Game.setDeploy = function (kind) {
    if (kind.indexOf('hero:') === 0) {
      Game.deployKind = kind;
    } else if ((Game.world.deployable[kind] || 0) > 0) {
      Game.deployKind = Game.deployKind === kind ? null : kind;
    } else {
      UI.toast('No ' + D.UNITS[kind].name + ' left', 'bad');
      return;
    }
    Game.spellKind = null;
    Sfx.click();
    UI.battleHUD();
  };

  Game.setSpell = function (id) {
    if ((Game.world.spells[id] || 0) <= 0) return;
    Game.spellKind = Game.spellKind === id ? null : id;
    Game.deployKind = null;
    Sfx.click();
    UI.battleHUD();
  };

  Game.startRaid = function (idx) {
    var st = Game.state;
    var target = Game.raidTargets[idx];
    var world = Combat.createRaid(st, target ? { level: target.level, seed: target.seed } : {});
    if (target) {
      world.name = target.name;
      var mult = State.lootMult(st);
      world.lootPool = { gold: Math.round(target.loot.gold * mult), mana: Math.round(target.loot.mana * mult) };
      world.loot = { gold: world.lootPool.gold, mana: world.lootPool.mana };
    }
    Game.world = world;
    Game.mode = 'battle';
    Game.deployKind = null;
    Game.spellKind = null;
    Game.selectedBuilding = null;
    Game.terrainProxy = { buildings: world.structures.map(function (s) { return { type: s.type, x: s.x, y: s.y }; }) };
    Render.invalidateTerrain();
    UI.close();
    UI.hideInspector();
    UI.toast('Raid on ' + world.name, 'epic');
    UI.battleHUD();
    Sfx.blip(320, 0.2, 'sawtooth', 0.05);
  };

  Game.startDefense = function () {
    var st = Game.state;
    var world = Combat.createDefense(st);
    Game.world = world;
    Game.mode = 'battle';
    Game.deployKind = null;
    Game.spellKind = null;
    Game.selectedBuilding = null;
    Game.terrainProxy = Game.state;
    Render.invalidateTerrain();
    UI.close();
    UI.hideInspector();
    UI.toast('INVASION ' + world.wave + ' — the Horde is at your walls', 'bad');
    UI.battleHUD();
    Sfx.blip(140, 0.4, 'sawtooth', 0.07);
    return true;
  };

  Game.deployAt = function (tx, ty) {
    var w = Game.world;
    if (!w || w.over) return;
    if (Game.spellKind) {
      var lv = State.spellLevel(Game.state, Game.spellKind);
      var res = Combat.castSpell(w, Game.spellKind, lv, tx, ty);
      if (res.ok) {
        Sfx.blip(720, 0.18, 'sine', 0.05);
        if ((w.spells[Game.spellKind] || 0) <= 0) Game.spellKind = null;
        UI.battleHUD();
      } else UI.toast(res.why, 'bad');
      return;
    }
    if (w.mode !== 'raid' || !Game.deployKind) return;
    if (Game.deployKind.indexOf('hero:') === 0) {
      var id = Game.deployKind.slice(5);
      var h = Game.state.heroes[id];
      var r = Combat.deployHero(w, id, h ? h.level : 1, tx, ty);
      if (r.ok) {
        Game.deployKind = null;
        Sfx.blip(620, 0.2, 'square', 0.05);
      } else UI.toast(r.why, 'bad');
    } else {
      var res2 = Combat.deploy(w, Game.deployKind, tx, ty);
      if (res2.ok) {
        Sfx.blip(460, 0.06, 'square', 0.03);
        if ((w.deployable[Game.deployKind] || 0) <= 0) Game.deployKind = null;
      } else UI.toast(res2.why, 'bad');
    }
    UI.battleHUD();
  };

  Game.surrender = function () {
    if (!Game.world || Game.world.over) return;
    Combat.finish(Game.world, 'surrender');
  };

  Game.afterBattle = function () {
    Game.mode = 'village';
    Game.world = null;
    Game.deployKind = null;
    Game.spellKind = null;
    Game.terrainProxy = null;
    Render.invalidateTerrain();
    Render.centerGrid();
    document.getElementById('battle-root').innerHTML = '';
    Game.scout();
    State.save(Game.state);
  };

  function endBattleFlow(world) {
    var st = Game.state;
    var res = Combat.applyBattleResult(st, world);
    var isRaid = world.mode === 'raid';
    var title = isRaid ? (res.stars >= 1 ? 'VICTORY' : 'ASSAULT FAILED')
      : (res.surrender ? 'WALLS ABANDONED' : (world.result.win ? 'INVASION REPELLED' : 'THE KINGDOM BURNED'));
    var stars = '';
    for (var i = 0; i < 3; i++) stars += '<span class="' + (i < res.stars ? 'on' : '') + '">★</span>';

    var html = '<div class="result-stars">' + stars + '</div>';
    html += '<div class="statline"><span>DESTRUCTION</span><b>' + Math.round(res.pct * 100) + '%</b></div>';
    if (isRaid) {
      html += '<div class="statline"><span>GOLD LOOTED</span><b style="color:#f0c850">+' + U.fmt(res.gold) + '</b></div>';
      html += '<div class="statline"><span>MANA LOOTED</span><b style="color:#59dcef">+' + U.fmt(res.mana) + '</b></div>';
    } else {
      if (res.stolen) {
        html += '<div class="statline"><span>GOLD STOLEN</span><b style="color:#e8574a">-' + U.fmt(res.stolen.gold) + '</b></div>';
        html += '<div class="statline"><span>MANA STOLEN</span><b style="color:#e8574a">-' + U.fmt(res.stolen.mana) + '</b></div>';
      }
      if (res.gold) {
        html += '<div class="statline"><span>TRIBUTE RECOVERED</span><b style="color:#f0c850">+' + U.fmt(res.gold) + ' gold</b></div>';
      }
    }
    html += '<div class="statline"><span>ENEMIES SLAIN</span><b>' + world.stats.kills + '</b></div>';
    if (isRaid && world.stats.deployed) {
      html += '<div class="statline"><span>TROOPS COMMITTED</span><b>' + world.stats.deployed + '</b></div>';
      html += '<div class="statline"><span>SURVIVORS SPOTTED</span><b>' + (world.units.filter(function (u) { return !u.dead && u.side === 'atk'; }).length) + '</b></div>';
    }
    html += '<div class="statline"><span>CROWNS</span><b style="color:#f0d060">+' + res.crowns + '</b></div>';
    html += '<div class="statline"><span>REALM XP</span><b>+' + res.xp + '</b></div>';
    html += '<div class="mt8"><button class="btn primary wide" data-act="result">RETURN TO THE KEEP</button></div>';

    UI.showResult(title, html);
    if (res.surrender) Sfx.lose();
    else if (res.stars >= 1 || world.result.win) Sfx.win();
    else Sfx.lose();
    UI.logLine({ text: title + ' — ' + Math.round(res.pct * 100) + '% destruction', kind: res.win ? 'good' : 'bad' });
  }

  function pickTile(sx, sy) {
    var t = Render.screenToTile(sx, sy);
    return { x: t.x, y: t.y };
  }

  function buildingAt(tx, ty) {
    var st = Game.state;
    var x = Math.floor(tx), y = Math.floor(ty);
    for (var i = 0; i < st.buildings.length; i++) {
      var b = st.buildings[i], def = D.BUILDINGS[b.type];
      if (x >= b.x && x < b.x + def.w && y >= b.y && y < b.y + def.h) return b;
    }
    return null;
  }

  function bindInput() {
    canvas.addEventListener('pointerdown', function (e) {
      canvas.setPointerCapture(e.pointerId);
      ptr.down = true;
      Game.pointerDown = true;
      setTimeout(function () { Game.pointerDown = false; }, 120);
      ptr.moved = false;
      ptr.x = e.clientX;
      ptr.y = e.clientY;
      ptr.lastX = e.clientX;
      ptr.lastY = e.clientY;
      Sfx.ensure();
    });

    canvas.addEventListener('pointermove', function (e) {
      var r = canvas.getBoundingClientRect();
      var mx = e.clientX - r.left, my = e.clientY - r.top;
      var t = pickTile(mx, my);
      Game.hover = { x: Math.floor(t.x), y: Math.floor(t.y) };
      if (ptr.down) {
        var dx = e.clientX - ptr.lastX, dy = e.clientY - ptr.lastY;
        if (Math.abs(e.clientX - ptr.x) + Math.abs(e.clientY - ptr.y) > 5) ptr.moved = true;
        if (ptr.moved) Render.pan(dx, dy);
        ptr.lastX = e.clientX;
        ptr.lastY = e.clientY;
      }
      if (Game.buildMode) {
        var def = D.BUILDINGS[Game.buildMode];
        var gx = Math.round(t.x - def.w / 2);
        var gy = Math.round(t.y - def.h / 2);
        Game.ghost = {
          type: Game.buildMode,
          x: gx,
          y: gy,
          valid: State.canPlace(Game.state, Game.buildMode, gx, gy) && State.canBuild(Game.state, Game.buildMode).ok
        };
      }
    });

    canvas.addEventListener('pointerup', function (e) {
      var wasMoved = ptr.moved;
      ptr.down = false;
      ptr.moved = false;
      if (wasMoved) return;
      var r = canvas.getBoundingClientRect();
      var mx = e.clientX - r.left, my = e.clientY - r.top;
      var t = pickTile(mx, my);
      handleClick(t.x, t.y);
    });

    canvas.addEventListener('pointercancel', function () { ptr.down = false; ptr.moved = false; });

    canvas.addEventListener('wheel', function (e) {
      e.preventDefault();
      var r = canvas.getBoundingClientRect();
      Render.zoomAt(e.clientX - r.left, e.clientY - r.top, e.deltaY);
    }, { passive: false });

    canvas.addEventListener('contextmenu', function (e) { e.preventDefault(); });

    document.addEventListener('pointerdown', function () {
      Game.pointerDown = true;
      setTimeout(function () { Game.pointerDown = false; }, 140);
    }, true);

    window.addEventListener('keydown', function (e) {
      if (e.key === 'Escape') {
        if (Game.buildMode) Game.cancelBuild();
        else if (UI.current) UI.close();
        else if (Game.selectedBuilding) Game.selectBuilding(null);
        else if (Game.deployKind || Game.spellKind) { Game.deployKind = null; Game.spellKind = null; UI.battleHUD(); }
      }
      if (Game.mode === 'village') {
        if (e.key === 'b') UI.open('build');
        if (e.key === 'a') UI.open('army');
        if (e.key === 'h') UI.open('heroes');
        if (e.key === 'm') UI.open('magic');
        if (e.key === 'd') UI.open('diplomacy');
        if (e.key === 'r') UI.open('raid');
        if (e.key === 'c') Game.collectAll();
      }
    });
  }

  function handleClick(tx, ty) {
    if (UI.current) return;
    if (Game.mode === 'battle') {
      if (Game.deployKind || Game.spellKind) Game.deployAt(tx, ty);
      return;
    }
    if (Game.buildMode) {
      var def = D.BUILDINGS[Game.buildMode];
      var gx = Math.round(tx - def.w / 2);
      var gy = Math.round(ty - def.h / 2);
      var res = State.place(Game.state, Game.buildMode, gx, gy);
      if (!res.ok) { UI.toast(res.why, 'bad'); Sfx.error(); return; }
      Sfx.build();
      UI.toast(def.name + ' under construction', 'good');
      Game.cancelBuild();
      Render.invalidateTerrain();
      UI.inspector(res.building);
      Game.selectedBuilding = res.building;
      State.save(Game.state);
      return;
    }
    var b = buildingAt(tx, ty);
    if (b) {
      Sfx.click();
      Game.selectBuilding(b.id);
      var collectible = D.BUILDINGS[b.type].prod && b.stored >= 1 && b.level > 0 && !b.upgrading;
      if (collectible && (b.stored >= D.prodCap(b.type, b.level) * 0.999)) Game.collect(b.id);
      return;
    }
    Game.selectBuilding(null);
  }

  function frame(now) {
    var dt = Math.min(0.05, (now - lastT) / 1000 || 0);
    lastT = now;
    time += dt;

    if (!Game.state) { requestAnimationFrame(frame); return; }

    var st = Game.state;

    if (Game.mode === 'village') {
      State.tick(st, dt);
      if (State.waveReady(st) && !UI.current) {
        Game.startDefense();
      }
    } else if (Game.world) {
      var before = Game.world.stats.kills;
      Combat.updateWorld(Game.world, dt);
      if (Game.world.stats.kills > before) Sfx.hit();
      if (Game.world.over && !Game.world._reported) {
        Game.world._reported = true;
        endBattleFlow(Game.world);
      }
      uiAccum += dt;
      if (uiAccum > 0.12) {
        uiAccum = 0;
        UI.battleHUD();
      }
    }

    Render.draw({
      state: st,
      world: Game.world,
      mode: Game.mode,
      ghost: Game.ghost,
      hover: Game.hover,
      showHover: !Game.buildMode,
      selection: { building: Game.selectedBuilding },
      deployZone: Game.mode === 'battle' && Game.world && Game.world.mode === 'raid' && Game.deployKind,
      time: time,
      terrainState: (Game.mode === 'battle' && Game.terrainProxy) ? Game.terrainProxy : st
    });

    drawFloaters(dt);

    uiAccum += 0;
    if (Math.floor(time * 4) !== Math.floor((time - dt) * 4)) UI.tick();

    saveAccum += dt;
    if (saveAccum > 8) { saveAccum = 0; State.save(st); }

    requestAnimationFrame(frame);
  }

  function drawFloaters(dt) {
    if (!Game.floaters.length) return;
    var ctx = canvas.getContext('2d');
    for (var i = Game.floaters.length - 1; i >= 0; i--) {
      var f = Game.floaters[i];
      f.t += dt;
      if (f.t > f.dur) { Game.floaters.splice(i, 1); continue; }
      var k = f.t / f.dur;
      ctx.save();
      ctx.setTransform(Render.dpr || 1, 0, 0, Render.dpr || 1, 0, 0);
      ctx.globalAlpha = 1 - k * k;
      Art.text(ctx, f.text, f.x, f.y - k * 26, 2, f.color || '#fff', '#000', 'center');
      ctx.restore();
    }
  }

  function fatal(msg) {
    try {
      var box = document.getElementById('fatal');
      var pre = document.getElementById('fatal-msg');
      if (pre) pre.textContent = String(msg).slice(0, 1200);
      if (box) box.classList.add('on');
      var boot = document.getElementById('boot');
      if (boot) boot.classList.add('hidden');
    } catch (e) {}
  }
  Game.fatal = fatal;

  function init() {
    window.addEventListener('error', function (e) {
      fatal((e.message || 'Script error') + (e.filename ? '\n' + e.filename + ':' + (e.lineno || 0) : ''));
    });
    window.addEventListener('unhandledrejection', function (e) {
      var r = e && e.reason;
      fatal('Unhandled rejection: ' + (r && r.message ? r.message : r));
    });
    canvas = document.getElementById('view');
    Render.init(canvas);
    Render.resize();
    Render.centerGrid();
    UI.init(Game);
    bindInput();

    try {
      var pref = localStorage.getItem('tlk_sound');
      if (pref !== null) Game.soundOn = pref === '1';
    } catch (e) {}
    var has = Game.hasSave();
    var probe = has ? State.load() : null;
    UI.setBootContinue(!!probe, probe ? probe.level : 0);
    UI.bootLabels();
    document.addEventListener('fullscreenchange', function () { UI.bootLabels(); });

    window.addEventListener('resize', function () {
      Render.resize();
    });

    document.addEventListener('visibilitychange', function () {
      if (document.hidden && Game.state) State.save(Game.state);
    });
    window.addEventListener('beforeunload', function () {
      if (Game.state) State.save(Game.state);
    });

    State.onLog = function (entry) { UI.logLine(entry); };
    requestAnimationFrame(function (t) { lastT = t; requestAnimationFrame(frame); });
  }

  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', init);
  else init();
})(typeof window !== 'undefined' ? window : globalThis);
