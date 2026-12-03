(function (root) {
  'use strict';

  var D = root.DATA, U = root.U;
  var UI = {};
  var game = null;

  var ICONS = {};
  function iconURL(name) {
    if (ICONS[name]) return ICONS[name];
    var cv = root.Art.icon(name);
    ICONS[name] = cv.toDataURL();
    return ICONS[name];
  }

  var SPRITES = {};
  function spriteURL(key) {
    if (SPRITES[key]) return SPRITES[key];
    var parts = key.split(':');
    var cv = null;
    if (parts[0] === 'b') cv = root.Art.building(parts[1], parseInt(parts[2], 10));
    else if (parts[0] === 'u') cv = root.Art.unit(parts[1], parts[2] || 'atk', parseInt(parts[3] || '0', 10));
    else if (parts[0] === 'hero') cv = root.Art.unit('swordsman', 'def', 0, parts[1]);
    else if (parts[0] === 'icon') return iconURL(parts[1]);
    if (!cv) return '';
    SPRITES[key] = cv.toDataURL();
    return SPRITES[key];
  }

  function img(src, cls) {
    return '<img src="' + src + '" class="' + (cls || '') + '" alt="">';
  }

  function ico(name) { return '<img class="cico" src="' + iconURL(name) + '" alt="">'; }

  function costHTML(cost, st) {
    var out = [];
    for (var k in cost) {
      if (!cost[k]) continue;
      var ok = st ? (st.res[k] || 0) >= cost[k] : true;
      out.push('<span class="cost ' + (ok ? 'yes' : 'no') + '">' + ico(D.RES_ICON[k] || 'coin') + U.fmt(cost[k]) + '</span>');
    }
    return out.join('');
  }

  function esc(s) { return String(s).replace(/[&<>"]/g, function (c) { return ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' })[c]; }); }

  UI.init = function (g) {
    game = g;
    document.addEventListener('click', onClick, false);
    var bCont = document.getElementById('btn-continue');
    var bNew = document.getElementById('btn-new');
    bCont.addEventListener('click', function () { if (!bCont.disabled) game.boot(true); });
    bNew.addEventListener('click', function () { game.requestNew(); });
    document.getElementById('btn-howto').addEventListener('click', function () {
      document.getElementById('boot-help').classList.toggle('open');
    });
    document.getElementById('btn-sound').addEventListener('click', function () {
      game.setSound(!game.soundOn);
      UI.bootLabels();
    });
    document.getElementById('btn-full').addEventListener('click', function () {
      game.toggleFullscreen();
      setTimeout(UI.bootLabels, 120);
    });
    var reload = document.getElementById('fatal-reload');
    if (reload) reload.addEventListener('click', function () { location.reload(); });
    document.addEventListener('contextmenu', function (e) {
      if (game.buildMode) { e.preventDefault(); game.cancelBuild(); }
    });
    UI.paintIcons(document);
  };

  UI.hideBoot = function () {
    document.getElementById('boot').classList.add('hidden');
    document.body.classList.add('playing');
  };
  UI.showBoot = function () {
    document.getElementById('boot').classList.remove('hidden');
    document.body.classList.remove('playing');
    UI.bootLabels();
  };
  UI.setBootContinue = function (has, level) {
    var b = document.getElementById('btn-continue');
    b.disabled = !has;
    b.textContent = has ? ('CONTINUE' + (level ? ' · LV ' + level : '')) : 'NO SAVE YET';
    b.classList.toggle('primary', !!has);
  };
  UI.bootLabels = function () {
    var s = document.getElementById('btn-sound');
    if (s && game) s.textContent = 'SOUND: ' + (game.soundOn ? 'ON' : 'OFF');
    var f = document.getElementById('btn-full');
    if (f) {
      var on = !!(document.fullscreenElement || document.webkitFullscreenElement);
      f.textContent = on ? 'EXIT FULLSCREEN' : 'FULLSCREEN';
    }
  };

  function onClick(e) {
    var el = e.target.closest ? e.target.closest('[data-act]') : null;
    if (!el) return;
    var act = el.getAttribute('data-act');
    var arg = el.getAttribute('data-arg');
    e.preventDefault();
    e.stopPropagation();
    UI.act(act, arg, el);
  }

  UI.act = function (act, arg) {
    var st = game.state;
    switch (act) {
      case 'panel': UI.open(arg); break;
      case 'close': UI.close(); break;
      case 'build': game.startBuild(arg); UI.close(); break;
      case 'collect': game.collect(arg); break;
      case 'collectAll': game.collectAll(); break;
      case 'upgrade': game.upgrade(arg); UI.refresh(); break;
      case 'speedup': game.speedup(arg); UI.refresh(); break;
      case 'train': game.train(arg); UI.refresh(); break;
      case 'train5': for (var i = 0; i < 5; i++) game.train(arg); UI.refresh(); break;
      case 'cancelTrain': game.cancelTrain(parseInt(arg, 10)); UI.refresh(); break;
      case 'recruit': game.recruitHero(arg); UI.refresh(); break;
      case 'levelHero': game.upgradeHero(arg); UI.refresh(); break;
      case 'heroRole': {
        var p = arg.split(':'); game.setHeroRole(p[0], p[1]); UI.refresh(); break;
      }
      case 'research': game.research(arg); UI.refresh(); break;
      case 'speedResearch': game.speedResearch(); UI.refresh(); break;
      case 'gift': game.diplo(arg, 'gift'); UI.refresh(); break;
      case 'pact': game.diplo(arg, 'pact'); UI.refresh(); break;
      case 'tribute': game.diplo(arg, 'tribute'); UI.refresh(); break;
      case 'provoke': game.diplo(arg, 'provoke'); UI.refresh(); break;
      case 'raidStart': game.startRaid(parseInt(arg, 10)); UI.close(); break;
      case 'rescout': game.scout(); UI.refresh(); break;
      case 'select': game.selectBuilding(parseInt(arg, 10)); UI.close(); break;
      case 'inspClose': game.selectBuilding(null); break;
      case 'deploy': game.setDeploy(arg); break;
      case 'cast': game.setSpell(arg); break;
      case 'endBattle': game.surrender(); break;
      case 'result': UI.close(); game.afterBattle(); break;
      case 'reset': game.resetKingdom(); UI.close(); break;
      case 'mute': game.toggleMute(); UI.refresh(); break;
      case 'save': game.saveNow(true); break;
      case 'help': UI.open('help'); break;
      default: break;
    }
  };

  UI.toast = function (text, kind) {
    var host = document.getElementById('toasts');
    var d = document.createElement('div');
    d.className = 'toast ' + (kind || '');
    d.textContent = text;
    host.appendChild(d);
    setTimeout(function () {
      d.style.transition = 'opacity .3s';
      d.style.opacity = '0';
      setTimeout(function () { d.remove(); }, 320);
    }, 1700);
  };

  UI.logLine = function (entry) {
    var host = document.getElementById('log');
    var d = document.createElement('div');
    d.className = entry.kind || 'info';
    d.textContent = '» ' + entry.text;
    host.insertBefore(d, host.firstChild);
    while (host.children.length > 4) host.removeChild(host.lastChild);
  };

  UI.paintIcons = function (scope) {
    var nodes = scope.querySelectorAll('[data-icon]');
    for (var i = 0; i < nodes.length; i++) {
      var n = nodes[i];
      if (n.dataset.painted) continue;
      n.innerHTML = img(iconURL(n.getAttribute('data-icon')));
      n.dataset.painted = '1';
    }
    var sprites = scope.querySelectorAll('[data-sprite]');
    for (var j = 0; j < sprites.length; j++) {
      var s = sprites[j];
      if (s.dataset.painted) continue;
      var url = spriteURL(s.getAttribute('data-sprite'));
      if (url) s.innerHTML = img(url);
      s.dataset.painted = '1';
    }
  };

  UI.hideInspector = function () {
    var box = document.getElementById('inspector');
    UI._inspSig = null;
    if (box) { box.classList.remove('on'); box.innerHTML = ''; }
  };

  UI.close = function () {
    UI.current = null;
    UI._panelSig = null;
    var pr = document.getElementById('panel-root');
    pr.innerHTML = '';
    pr.classList.remove('open');
  };

  UI.open = function (name) {
    if (UI.current === name) { UI.close(); return; }
    UI.current = name;
    UI.renderPanel();
  };

  UI.renderPanel = function (force) {
    var pr = document.getElementById('panel-root');
    if (!UI.current) { pr.innerHTML = ''; pr.classList.remove('open'); return; }
    if (game && game.pointerDown) return;
    var prevScroll = 0;
    var sb = pr.querySelector('.panel-body');
    if (sb) prevScroll = sb.scrollTop;
    if (!UI.current) { pr.innerHTML = ''; pr.classList.remove('open'); return; }
    var st = game.state;
    var builders = '<span class="sub">BUILDERS ' + (root.State.totalBuilders(st) - root.State.busyBuilders(st)) + '/' + root.State.totalBuilders(st) + '</span>';
    var html = '', title = '', sub = '', narrow = false;
    if (UI.current === 'build') { title = 'CONSTRUCTION'; sub = builders; html = panelBuild(st); }
    else if (UI.current === 'army') { title = 'THE ARMY'; sub = ''; html = panelArmy(st); }
    else if (UI.current === 'heroes') { title = 'HALL OF HEROES'; sub = ''; html = panelHeroes(st); }
    else if (UI.current === 'magic') { title = 'ARCANE LIBRARY'; sub = ''; html = panelMagic(st); }
    else if (UI.current === 'diplomacy') { title = 'DIPLOMACY'; sub = ''; html = panelDiplo(st); }
    else if (UI.current === 'raid') { title = 'RAID THE ASHEN HORDE'; sub = ''; html = panelRaid(st); }
    else if (UI.current === 'settings') { title = 'MENU'; sub = ''; html = panelSettings(st); narrow = true; }
    else if (UI.current === 'help') { title = 'HOW TO RULE'; sub = ''; html = panelHelp(st); }
    else if (UI.current === 'result') { title = game.resultTitle || 'BATTLE REPORT'; sub = ''; html = game.resultHTML || ''; narrow = true; }

    var sig = UI.current + '|' + html;
    if (!force && sig === UI._panelSig && pr.classList.contains('open')) return;
    UI._panelSig = sig;
    pr.classList.add('open');
    pr.innerHTML = '<div class="scrim" data-act="close"></div>' +
      '<div class="panel' + (narrow ? ' narrow' : '') + '">' +
      '<div class="panel-head"><h2>' + title + '</h2>' + sub +
      '<div class="spacer"></div>' +
      '<button class="btn small" data-act="close">X</button></div>' +
      '<div class="panel-body">' + html + '</div></div>';
    UI.paintIcons(pr);
    var nb = pr.querySelector('.panel-body');
    if (nb && prevScroll) nb.scrollTop = prevScroll;
  };

  UI.refresh = function () { UI.renderPanel(true); };

  function panelBuild(st) {
    var kl = root.State.keepLevel(st);
    var out = '<div class="tiny muted mb6">Every structure levels up with your Great Keep. Upgrades take a builder.</div><div class="grid3">';
    D.BUILD_ORDER.forEach(function (type) {
      var def = D.BUILDINGS[type];
      var owned = root.State.countOf(st, type);
      var limit = D.buildingLimit(type, kl);
      var unlocked = D.isUnlocked(type, kl);
      var cost = D.buildCost(type, 1);
      var can = root.State.canBuild(st, type);
      var isKeep = type === 'keep';
      var btn;
      if (isKeep) btn = '<button class="btn small wide" data-act="select" data-arg="' + findKeepId(st) + '">MANAGE</button>';
      else if (!unlocked) btn = '<button class="btn small wide" disabled>KEEP LV ' + D.keepReqFor(type) + '</button>';
      else if (owned >= limit) btn = '<button class="btn small wide" disabled>LIMIT REACHED</button>';
      else if (!can.ok) btn = '<button class="btn small wide" disabled>' + (can.why || 'LOCKED').toUpperCase() + '</button>';
      else btn = '<button class="btn small wide primary" data-act="build" data-arg="' + type + '">PLACE</button>';
      out += '<div class="card' + (unlocked ? '' : ' locked') + '">' +
        '<div class="card-row"><span class="ico-lg" data-sprite="b:' + type + ':1"></span>' +
        '<div style="min-width:0"><h3>' + def.name + '</h3><div class="tiny muted">' + def.w + 'x' + def.h +
        ' · ' + (def.dmg ? 'DEFENCE' : (def.prod ? 'PRODUCES ' + def.prod.toUpperCase() : (def.store ? 'STORAGE' : def.cat.toUpperCase()))) + '</div></div></div>' +
        '<div class="desc">' + def.desc + '</div>' +
        '<div class="statline"><span>OWNED</span><b>' + owned + ' / ' + limit + '</b></div>' +
        '<div class="costs">' + (isKeep ? '<span class="tiny muted">UPGRADE VIA THE KEEP</span>' : costHTML(cost, st) + '<span class="tiny muted">' + U.timeStr(D.buildTime(type, 1)) + '</span>') + '</div>' +
        btn + '</div>';
    });
    out += '</div>';
    return out;
  }

  function findKeepId(st) {
    for (var i = 0; i < st.buildings.length; i++) if (st.buildings[i].type === 'keep') return st.buildings[i].id;
    return 0;
  }

  function panelArmy(st) {
    var used = root.State.armySpaceUsed(st), cap = root.State.armyCap(st);
    var kl = root.State.keepLevel(st);
    var out = '<div class="row mb6"><span class="tiny">ARMY SPACE</span><div class="bar" style="flex:1"><i style="width:' + Math.round(used / cap * 100) + '%"></i></div><span class="tiny">' + used + ' / ' + cap + '</span></div>';
    out += '<div class="grid3">';
    D.UNIT_ORDER.forEach(function (unit) {
      var d = D.UNITS[unit];
      var locked = kl < d.keepReq;
      var count = st.army[unit] || 0;
      out += '<div class="card' + (locked ? ' locked' : '') + '">' +
        '<div class="row"><span class="uport" style="width:34px;height:34px" data-sprite="u:' + unit + ':atk:0"></span>' +
        '<div><h3>' + d.name + '</h3><div class="tiny muted">SPACE ' + d.space + ' · ' + (d.flying ? 'FLYING' : (d.pref === 'wall' ? 'WALL BREAKER' : (d.pref === 'def' ? 'TARGETS DEFENCES' : 'GROUND'))) + '</div></div></div>' +
        '<div class="desc">' + d.desc + '</div>' +
        '<div class="statline"><span>HP / DMG</span><b>' + Math.round(d.hp) + ' / ' + Math.round(d.dmg) + '</b></div>' +
        '<div class="statline"><span>IN ARMY</span><b>' + count + '</b></div>' +
        '<div class="costs">' + costHTML(d.cost, st) + '<span class="tiny muted">' + d.time + 's</span></div>' +
        (locked
          ? '<button class="btn small wide" disabled>KEEP LV ' + d.keepReq + '</button>'
          : '<div class="row"><button class="btn small primary" style="flex:1" data-act="train" data-arg="' + unit + '">TRAIN</button>' +
          '<button class="btn small" data-act="train5" data-arg="' + unit + '">+5</button></div>') +
        '</div>';
    });
    out += '</div>';

    out += '<div class="section-title">TRAINING QUEUE</div>';
    if (!st.queue.length) out += '<div class="tiny muted">Nothing in training. The barracks is idle.</div>';
    else {
      st.queue.forEach(function (q, idx) {
        var d = D.UNITS[q.unit];
        var left = Math.max(0, (q.end - U.now()) / 1000);
        var total = d.time * root.State.trainTimeMult(st);
        var pct = total > 0 ? Math.max(0, Math.min(100, 100 - left / total * 100)) : 100;
        out += '<div class="queue-row"><span class="tiny" style="width:86px">' + d.name.toUpperCase() + '</span>' +
          '<div class="bar" style="flex:1"><i style="width:' + pct.toFixed(0) + '%"></i></div>' +
          '<span class="tiny" style="width:44px;text-align:right">' + U.timeStr(left) + '</span>' +
          '<button class="btn small danger" data-act="cancelTrain" data-arg="' + idx + '">X</button></div>';
      });
    }
    out += '<div class="section-title">GARRISON</div><div class="tiny muted">Trained troops defend your walls automatically during an invasion. They are also the army you deploy when raiding.</div>';
    return out;
  }

  function panelHeroes(st) {
    var kl = root.State.keepLevel(st);
    var out = '';
    if (root.State.countOf(st, 'herohall') === 0) {
      out += '<div class="card"><h3>HALL OF HEROES REQUIRED</h3><div class="desc">Raise the Hall of Heroes (Great Keep level 2) to recruit named champions.</div></div>';
    }
    out += '<div class="tiny muted mb6">Heroes fight on their own. Set them to DEFEND your kingdom, or RAID with you.</div><div class="grid2">';
    D.HERO_ORDER.forEach(function (id) {
      var def = D.HEROES[id];
      var have = st.heroes[id];
      var lv = have ? have.level : 1;
      var cost = D.heroCost(id, have ? have.level + 1 : 1);
      var locked = kl < def.keepReq;
      var body = '<div class="card hero-card' + (locked ? ' locked' : '') + '">' +
        '<span class="hero-port" data-sprite="hero:' + id + '"></span>' +
        '<div class="hero-meta">' +
        '<div class="hero-name">' + def.name + (have ? ' · ' + U.roman(have.level) : '') + '</div>' +
        '<div class="hero-title">' + def.cls.toUpperCase() + ' — ' + def.title.toUpperCase() + '</div>' +
        '<div class="statline"><span>HP</span><b>' + U.fmt(D.heroHp(id, lv)) + '</b><span>DMG</span><b>' + U.fmt(D.heroDmg(id, lv)) + '</b><span>RANGE</span><b>' + def.range.toFixed(1) + '</b></div>' +
        '<div class="desc">' + def.traitText + '</div>';
      if (have) {
        body += '<div class="row wrap"><span class="tag ' + (have.role === 'defend' ? 'good' : 'gold') + '">' + (have.role === 'defend' ? 'DEFENDING' : 'RAIDING') + '</span>' +
          '<button class="btn small" data-act="heroRole" data-arg="' + id + ':defend">DEFEND</button>' +
          '<button class="btn small" data-act="heroRole" data-arg="' + id + ':raid">RAID</button></div>' +
          '<div class="costs">' + costHTML(cost, st) + '</div>' +
          '<button class="btn small gold wide" data-act="levelHero" data-arg="' + id + '"' + (have.level >= D.HERO_MAX_LEVEL ? ' disabled' : '') + '>' +
          (have.level >= D.HERO_MAX_LEVEL ? 'MAX LEVEL' : 'LEVEL UP') + '</button>';
      } else if (locked) {
        body += '<button class="btn small wide" disabled>KEEP LV ' + def.keepReq + '</button>';
      } else {
        body += '<div class="costs">' + costHTML(cost, st) + '</div>' +
          '<button class="btn small primary wide" data-act="recruit" data-arg="' + id + '">RECRUIT</button>';
      }
      body += '</div></div>';
      out += body;
    });
    out += '</div>';
    return out;
  }

  function panelMagic(st) {
    var out = '';
    var libOk = root.State.countOf(st, 'library') > 0;
    if (!libOk) out += '<div class="card mb6"><h3>ARCANE LIBRARY REQUIRED</h3><div class="desc">Build the Arcane Library (Great Keep level 3) to research spells.</div></div>';
    if (st.research) {
      var left = Math.max(0, (st.research.end - U.now()) / 1000);
      var total = D.spellTime(st.research.spell, st.research.level);
      out += '<div class="card mb6"><div class="row"><b class="hero-name">RESEARCHING ' + D.SPELLS[st.research.spell].name.toUpperCase() + ' ' + U.roman(st.research.level) + '</b>' +
        '<span class="spacer"></span><span class="tiny">' + U.timeStr(left) + '</span></div>' +
        '<div class="bar magic" style="margin:6px 0"><i style="width:' + Math.max(2, 100 - left / total * 100).toFixed(0) + '%"></i></div>' +
        '<button class="btn small gold" data-act="speedResearch">FINISH NOW · ' + Math.max(1, Math.ceil(left / 45)) + ' ' + ico('crown') + '</button></div>';
    }
    out += '<div class="grid3">';
    D.SPELL_ORDER.forEach(function (id) {
      var def = D.SPELLS[id];
      var lv = root.State.spellLevel(st, id);
      var maxed = lv >= D.SPELL_MAX_LEVEL;
      var cost = D.spellCost(id, lv + 1);
      var can = root.State.canResearch(st, id);
      var locked = root.State.keepLevel(st) < def.keepReq;
      var desc = def.desc;
      var p = lv > 0 ? D.spellPower(id, lv) : null;
      if (p) {
        if (p.dmg) desc += ' Damage ' + Math.round(p.dmg) + '.';
        if (p.heal) desc += ' Heals ' + Math.round(p.heal) + '.';
        if (p.casts) desc += ' Casts per battle: ' + p.casts + '.';
        if (p.per) desc += ' Bonus ' + Math.round(p.per * 100) + '%.';
      }
      out += '<div class="card' + (locked ? ' locked' : '') + (lv > 0 ? ' sel' : '') + '">' +
        '<div class="row"><span class="ico-lg" data-sprite="icon:book"></span><div><h3>' + def.name + '</h3>' +
        '<div class="tiny muted">' + (lv > 0 ? 'LEVEL ' + U.roman(lv) : 'UNKNOWN') + '</div></div></div>' +
        '<div class="desc">' + desc + '</div>';
      if (maxed) out += '<button class="btn small wide" disabled>MASTERED</button>';
      else if (locked) out += '<button class="btn small wide" disabled>KEEP LV ' + def.keepReq + '</button>';
      else {
        out += '<div class="costs">' + costHTML(cost, st) + '<span class="tiny muted">' + U.timeStr(D.spellTime(id, lv + 1)) + '</span></div>' +
          '<button class="btn small magic wide" data-act="research" data-arg="' + id + '"' + (can.ok ? '' : ' disabled') + '>' +
          (can.ok ? 'RESEARCH' : (can.why || '').toUpperCase()) + '</button>';
      }
      out += '</div>';
    });
    out += '</div>';
    return out;
  }

  function panelDiplo(st) {
    var out = '';
    if (root.State.countOf(st, 'embassy') === 0) {
      out += '<div class="card mb6"><h3>EMBASSY REQUIRED</h3><div class="desc">Build the Embassy (Great Keep level 3) to treat with the free peoples.</div></div>';
    }
    D.FACTION_ORDER.forEach(function (f) {
      var def = D.FACTIONS[f];
      var rep = st.diplo[f];
      var lvl = D.diploLevel(rep);
      var pct = (rep + 100) / 200 * 100;
      var giftCost = root.State.diploGiftCost(st, f);
      var tiers = rep >= 80 ? 3 : (rep >= 55 ? 2 : (rep >= 30 ? 1 : 0));
      out += '<div class="card mb6">' +
        '<div class="row"><h3 style="color:' + def.color + '">' + def.name.toUpperCase() + '</h3><span class="spacer"></span>' +
        '<span class="tag" style="border-color:' + def.color + ';color:' + def.color + '">' + lvl.name.toUpperCase() + '</span></div>' +
        '<div class="desc">' + def.flavor + '</div>' +
        '<div class="row"><span class="tiny" style="width:56px">' + Math.round(rep) + ' REP</span>' +
        '<div class="rep-bar"><span class="zero"></span><i style="' + (rep >= 0 ? 'left:50%;width:' + (pct - 50).toFixed(1) + '%' : 'right:50%;width:' + (50 - pct).toFixed(1) + '%') +
        ';background:' + (rep >= 0 ? '#4f8ad0' : '#e8574a') + '"></i></div></div>' +
        '<div class="statline"><span>PERK</span><b>' + def.perkText + ' (tier ' + tiers + ')</b></div>' +
        '<div class="row wrap mt8">' +
        '<button class="btn small" data-act="gift" data-arg="' + f + '">GIFT · ' + U.fmt(giftCost) + ' G</button>' +
        (f === 'horde'
          ? '<button class="btn small gold" data-act="tribute" data-arg="' + f + '">TRIBUTE · ' + U.fmt(Math.round(300 * (1 + st.wave * 0.3))) + ' G</button>'
          : '<button class="btn small primary" data-act="pact" data-arg="' + f + '">TRADE PACT</button>') +
        '<button class="btn small danger" data-act="provoke" data-arg="' + f + '">PROVOKE</button>' +
        '</div></div>';
    });
    out += '<div class="tiny muted">Reputation decays slowly. Pacts at Cordial or better boost production; Alliances send wardens to your walls.</div>';
    return out;
  }

  function panelRaid(st) {
    var army = 0;
    D.UNIT_ORDER.forEach(function (u) { army += st.army[u] || 0; });
    var heroes = root.State.heroesFor(st, 'raid');
    var out = '<div class="row mb6"><span class="tiny">ARMY READY: ' + army + ' TROOPS</span><span class="spacer"></span>' +
      '<span class="tiny">RAID HEROES: ' + (heroes.length || 'NONE') + '</span>' +
      '<button class="btn small" data-act="rescout">SCOUT AGAIN</button></div>';
    if (army === 0) {
      out += '<div class="card"><h3>NO TROOPS</h3><div class="desc">Train troops in the Barracks first. A raid without an army is just a long walk.</div></div>';
    }
    out += '<div class="grid3">';
    (game.raidTargets || []).forEach(function (t, idx) {
      out += '<div class="card">' +
        '<div class="card-row"><span class="ico-lg" data-sprite="b:keep:' + t.level + '"></span><div><h3>' + t.name + '</h3>' +
        '<div class="tiny muted">KEEP LV ' + t.level + ' · ' + t.diff + '</div></div></div>' +
        '<div class="statline"><span>GOLD</span><b>' + U.fmt(t.loot.gold) + '</b></div>' +
        '<div class="statline"><span>MANA</span><b>' + U.fmt(t.loot.mana) + '</b></div>' +
        '<div class="statline"><span>DEFENCES</span><b>' + t.towers + ' TOWERS</b></div>' +
        '<button class="btn small danger wide" data-act="raidStart" data-arg="' + idx + '"' + (army === 0 ? ' disabled' : '') + '>ATTACK</button>' +
        '</div>';
    });
    out += '</div>';
    out += '<div class="tiny muted mt8">Deploy troops on the outer ring of the enemy camp. Destroy 50% for a star, 75% for two, 100% for three. Loot is paid in proportion to the damage you do. Every troop you deploy is committed and leaves your barracks afterwards, so choose the target before you commit.</div>';
    return out;
  }

  function panelSettings(st) {
    return '<div class="help-list">' +
      '<div class="help-item"><b>SAVE</b><span>Progress saves automatically to this browser every few seconds.</span></div>' +
      '<div class="help-item"><b>SOUND</b><span><button class="btn small" data-act="mute">' + (st.muted ? 'UNMUTE' : 'MUTE') + '</button> ' +
      '<button class="btn small" data-act="save">SAVE NOW</button></span></div>' +
      '<div class="help-item"><b>REALM</b><span>Level ' + st.level + ' · Wave ' + st.wave + ' · ' + st.stats.raids + ' raids · ' + st.stats.waves + ' invasions survived</span></div>' +
      '<div class="help-item"><b>DANGER</b><span><button class="btn small danger" data-act="reset">ABANDON REALM</button></span></div>' +
      '</div>';
  }

  function panelHelp(st) {
    return '<div class="help-list">' +
      '<div class="help-item"><b>GOAL</b><span>Grow a kingdom that survives the Ashen Horde. Every invasion is stronger than the last. Raid them back for loot.</span></div>' +
      '<div class="help-item"><b>ECONOMY</b><span>Gold Mines and Mana Wells fill up on their own. Click a building to collect. Vaults raise how much you can hold. Mana pays for troops and magic; gold pays for buildings.</span></div>' +
      '<div class="help-item"><b>BUILDERS</b><span>You have limited builders. A structure under construction does not produce and its defences are offline, so upgrade the things you can spare.</span></div>' +
      '<div class="help-item"><b>ARMY</b><span>Train troops in the Barracks. They form your standing garrison: they defend your walls when the Horde comes, and they are what you deploy when you raid.</span></div>' +
      '<div class="help-item"><b>HEROES</b><span>Named champions from the Hall of Heroes. Set them to DEFEND or RAID. Level them up with gold, mana and crowns.</span></div>' +
      '<div class="help-item"><b>MAGIC</b><span>The Arcane Library researches battle spells (fireball, frost, heal, rage, lightning) and passive works that boost loot and building health.</span></div>' +
      '<div class="help-item"><b>DIPLOMACY</b><span>The Embassy lets you gift, sign pacts and pay tribute. Pacts boost production; alliances send wardens; tribute delays the Horde.</span></div>' +
      '<div class="help-item"><b>RAIDING</b><span>Pick a target, then click a troop and click the glowing outer ring to deploy. Spells are cast by selecting one and clicking anywhere. 50/75/100% destruction gives 1/2/3 stars.</span></div>' +
      '<div class="help-item"><b>CONTROLS</b><span>Drag to pan · wheel to zoom · click a building to inspect · ESC closes panels or cancels building.</span></div>' +
      '</div>';
  }

  UI.inspector = function (b) {
    var box = document.getElementById('inspector');
    if (!b || game.mode !== 'village') { UI.hideInspector(); return; }
    var st = game.state;
    var def = D.BUILDINGS[b.type];
    var info = root.State.upgradeInfo(st, b);
    var html = '<div class="panel-head"><h2>' + def.name + '</h2><span class="sub">' + (b.level > 0 ? 'LV ' + U.roman(b.level) : 'BUILDING') + '</span>' +
      '<div class="spacer"></div><button class="btn small" data-act="inspClose">X</button></div><div class="panel-body">';

    if (b.upgrading) {
      var left = Math.max(0, (b.upgrading.end - U.now()) / 1000);
      html += '<div class="tiny mb6">UPGRADING TO LEVEL ' + b.upgrading.level + ' · <b id="insp-timer">' + U.timeStr(left) + '</b></div>';
      html += '<button class="btn small gold wide" data-act="speedup" data-arg="' + b.id + '">FINISH · ' + root.State.speedupCost(st, b) + ' ' + ico('crown') + '</button>';
    }

    if (def.prod && b.level > 0) {
      var cap = D.prodCap(b.type, b.level);
      html += '<div class="statline"><span>STORED</span><b>' + U.fmt(b.stored) + ' / ' + U.fmt(cap) + '</b></div>' +
        '<div class="bar ' + (def.prod === 'gold' ? 'gold' : 'mana') + '" style="margin:4px 0 8px"><i style="width:' + Math.min(100, b.stored / cap * 100).toFixed(0) + '%"></i></div>' +
        '<div class="statline"><span>RATE</span><b>' + Math.round(D.prodRate(b.type, b.level) * (def.prod === 'gold' ? root.State.prodMult(st, 'gold') : root.State.prodMult(st, 'mana'))) + ' / MIN</b></div>' +
        '<button class="btn small primary wide mt8" data-act="collect" data-arg="' + b.id + '">COLLECT ' + U.fmt(b.stored) + '</button>';
    }
    if (def.store) {
      html += '<div class="statline"><span>CAPACITY</span><b>' + U.fmt(D.storeCap(b.type, b.level)) + '</b></div>';
    }
    if (def.dmg) {
      html += '<div class="statline"><span>DAMAGE</span><b>' + Math.round(D.defDmg(b.type, b.level)) + ' / ' + (def.cd || 1) + 's</b></div>' +
        '<div class="statline"><span>RANGE</span><b>' + D.defRange(b.type, b.level).toFixed(1) + '</b></div>';
    }
    html += '<div class="statline"><span>INTEGRITY</span><b>' + Math.round(b.hp) + ' / ' + Math.round(b.hpMax) + '</b></div>';

    if (!info.maxed) {
      html += '<div class="section-title">UPGRADE TO LEVEL ' + info.next + '</div>';
      if (info.prodNext) html += '<div class="statline"><span>RATE</span><b>' + Math.round(info.prodNow) + ' <span class="up">→ ' + Math.round(info.prodNext) + '</span></b></div>';
      if (info.storeNext) html += '<div class="statline"><span>CAPACITY</span><b>' + U.fmt(info.storeNow) + ' <span class="up">→ ' + U.fmt(info.storeNext) + '</span></b></div>';
      if (info.dmgNext) html += '<div class="statline"><span>DAMAGE</span><b>' + Math.round(info.dmgNow) + ' <span class="up">→ ' + Math.round(info.dmgNext) + '</span></b></div>';
      html += '<div class="costs mt8">' + costHTML(info.cost, st) + '<span class="tiny muted">' + U.timeStr(info.time) + '</span></div>';
      var can = root.State.canUpgrade(st, b);
      html += '<button class="btn small ' + (can.ok ? 'primary' : '') + ' wide" data-act="upgrade" data-arg="' + b.id + '"' + (can.ok ? '' : ' disabled') + '>' +
        (can.ok ? 'UPGRADE' : (can.why || '').toUpperCase()) + '</button>';
    } else {
      html += '<div class="tiny muted">Fully upgraded.</div>';
    }
    html += '</div>';
    var sig = b.id + '|' + b.level + '|' + Math.round(b.stored || 0) + '|' + Math.round(b.hp) +
      '|' + (b.upgrading ? Math.ceil((b.upgrading.end - U.now()) / 1000) : 0) + '|' + st.res.gold + '|' + st.res.mana + '|' + st.res.crowns;
    if (sig === UI._inspSig && box.classList.contains('on')) return;
    UI._inspSig = sig;
    box.innerHTML = html;
    box.classList.add('on');
    UI.paintIcons(box);
  };

  UI.tick = function () {
    var st = game && game.state;
    if (!st) return;
    var goldCap = root.State.capacity(st, 'gold'), manaCap = root.State.capacity(st, 'mana');
    document.getElementById('val-gold').textContent = U.fmt(st.res.gold) + '/' + U.fmt(goldCap);
    document.getElementById('val-mana').textContent = U.fmt(st.res.mana) + '/' + U.fmt(manaCap);
    document.getElementById('val-crowns').textContent = U.fmt(st.res.crowns);
    document.getElementById('val-builders').textContent = (root.State.totalBuilders(st) - root.State.busyBuilders(st)) + '/' + root.State.totalBuilders(st);
    document.getElementById('val-level').textContent = 'LV ' + st.level;
    var need = D.xpForLevel(st.level);
    document.getElementById('xpfill').style.width = Math.min(100, st.xp / need * 100) + '%';

    var rate = 0;
    st.buildings.forEach(function (b) {
      var d = D.BUILDINGS[b.type];
      if (d && d.prod === 'gold' && b.level > 0 && !b.upgrading) rate += D.prodRate(b.type, b.level) * root.State.prodMult(st, 'gold');
    });
    var rateM = 0;
    st.buildings.forEach(function (b) {
      var d = D.BUILDINGS[b.type];
      if (d && d.prod === 'mana' && b.level > 0 && !b.upgrading) rateM += D.prodRate(b.type, b.level) * root.State.prodMult(st, 'mana');
    });
    document.getElementById('rate-gold').textContent = rate ? '+' + Math.round(rate) + '/m' : '';
    document.getElementById('rate-mana').textContent = rateM ? '+' + Math.round(rateM) + '/m' : '';

    var wb = document.getElementById('wavebar');
    if (game.mode === 'battle') { wb.style.display = 'none'; }
    else {
      wb.style.display = 'flex';
      document.getElementById('wave-time').textContent = U.timeStr(Math.ceil(st.waveTimer));
      document.getElementById('wave-num').textContent = 'WAVE ' + (st.wave + 1);
      var total = D.invasionInterval(st.wave);
      document.getElementById('wave-fill').style.width = Math.max(0, Math.min(100, (1 - st.waveTimer / total) * 100)) + '%';
      if (st.waveTimer < 30) wb.classList.add('urgent'); else wb.classList.remove('urgent');
      document.getElementById('wave-label').textContent = st.waveTimer < 30 ? 'INVASION INCOMING' : 'NEXT INVASION';
    }

    if (document.getElementById('inspector').classList.contains('on')) {
      var b2 = game.selectedBuilding;
      if (b2 && !root.State.byId(st, b2.id)) { UI.hideInspector(); game.selectedBuilding = null; }
      else if (b2 && !game.pointerDown) { UI.inspector(b2); }
    }

    if (UI.current && UI.current !== 'result' && UI.current !== 'help' && UI.current !== 'settings' && !game.pointerDown) {
      UI.refresh();
    }

    var btn = document.getElementById('collect-btn');
    if (btn) {
      var any = 0;
      st.buildings.forEach(function (b) {
        var d = D.BUILDINGS[b.type];
        if (d && d.prod && b.level > 0 && !b.upgrading) any += (b.stored || 0);
      });
      if (any >= 1 && game.mode === 'village') {
        btn.style.display = 'flex';
        btn.querySelector('span').textContent = 'COLLECT ' + U.fmt(any);
      } else btn.style.display = 'none';
    }
  };

  UI.battleHUD = function () {
    var host = document.getElementById('battle-root');
    var w = game.world;
    if (!w) { host.innerHTML = ''; return; }
    var pct = root.Combat.destructionPct(w);
    var stars = root.Combat.starsFor(pct);
    var timeLeft = Math.max(0, w.duration - w.time);
    var html = '<div id="battle-top">' +
      '<div class="bstat"><b>' + U.timeStr(timeLeft) + '</b><span>TIME</span></div>' +
      '<div class="bstat"><b>' + Math.round(pct * 100) + '%</b><span>DESTROYED</span></div>' +
      '<div class="bstat"><b>' + '★★★'.slice(0, stars) + '<span style="color:#2e3a40">' + '★★★'.slice(stars) + '</span>' + '</b><span>STARS</span></div>' +
      '<div class="bstat"><b>' + U.fmt(w.result ? w.result.gold : Math.round(w.lootPool.gold * pct)) + '</b><span>GOLD</span></div>' +
      '<div class="bstat"><b>' + U.fmt(w.result ? w.result.mana : Math.round(w.lootPool.mana * pct)) + '</b><span>MANA</span></div>' +
      '</div>';

    html += '<div class="battle-bar">';
    if (w.mode === 'raid') {
      D.UNIT_ORDER.forEach(function (kind) {
        var n = w.deployable[kind] || 0;
        html += '<button class="troop-btn' + (game.deployKind === kind ? ' sel' : '') + (n <= 0 ? ' empty' : '') + '" data-act="deploy" data-arg="' + kind + '">' +
          '<img src="' + spriteURL('u:' + kind + ':atk:0') + '" alt="">' +
          '<span class="cnt">' + n + '</span><span class="lbl">' + D.UNITS[kind].name.slice(0, 7) + '</span></button>';
      });
      w.heroesAvailable.forEach(function (id) {
        var h = game.state.heroes[id];
        html += '<button class="troop-btn" data-act="deploy" data-arg="hero:' + id + '">' +
          '<img src="' + spriteURL('hero:' + id) + '" alt="">' +
          '<span class="cnt">' + U.roman(h ? h.level : 1) + '</span><span class="lbl">' + D.HEROES[id].name.split(' ').pop().slice(0, 7) + '</span></button>';
      });
    } else {
      html += '<div class="bstat"><b>DEFEND</b><span>YOUR WALLS</span></div>';
    }
    D.SPELL_ORDER.forEach(function (id) {
      var casts = w.spells[id] || 0;
      if (!casts) return;
      html += '<button class="spell-btn' + (game.spellKind === id ? ' sel' : '') + '" data-act="cast" data-arg="' + id + '">' +
        '<span data-sprite="icon:' + (id === 'fireball' ? 'book' : (id === 'heal' ? 'shield' : 'book')) + '"></span>' +
        '<span class="cnt">' + casts + '</span><span class="lbl" style="font-size:6px;color:#b8a8d0">' + D.SPELLS[id].name.split(' ')[0] + '</span></button>';
    });
    html += '<button class="btn small danger" data-act="endBattle">END</button>';
    html += '</div>';
    host.innerHTML = html;
    var imgs = host.querySelectorAll('.troop-btn img');
    if (imgs.length) UI.paintIcons(host);
  };

  UI.showResult = function (title, html) {
    game.resultTitle = title;
    game.resultHTML = html;
    UI.current = 'result';
    UI.renderPanel();
  };

  root.UI = UI;
})(typeof window !== 'undefined' ? window : globalThis);
