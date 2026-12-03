(function (root) {
  'use strict';

  var D = root.DATA, U = root.U;
  var S = {};

  S.create = function () {
    var st = {
      version: D.SAVE_VERSION,
      created: U.now(),
      lastTick: U.now(),
      playTime: 0,
      res: { gold: D.START_RES.gold, mana: D.START_RES.mana, crowns: D.START_RES.crowns },
      xp: 0,
      level: 1,
      wave: 0,
      waveTimer: D.WAVES.firstDelay,
      buildings: [],
      nextBid: 1,
      army: {},
      queue: [],
      heroes: {},
      spells: {},
      research: null,
      diplo: { elves: 0, dwarves: 0, tide: 10, horde: -40 },
      log: [],
      stats: { raids: 0, raidsWon: 0, waves: 0, goldLooted: 0, manaLooted: 0, destroyed: 0 },
      tutorial: 0,
      muted: false
    };
    D.UNIT_ORDER.forEach(function (u) { st.army[u] = 0; });
    var keep = S.addBuilding(st, 'keep', D.GRID.w / 2 - 1, D.GRID.h / 2 - 1, 1, true);
    st.buildings.push(keep);
    st.army.swordsman = 3;
    var layout = [
      ['goldmine', 8, 8], ['manawell', 8, 14],
      ['goldvault', 14, 7], ['manasilo', 14, 16],
      ['barracks', 5, 16], ['cannon', 17, 12], ['cannon', 12, 20]
    ];
    layout.forEach(function (l) {
      st.buildings.push(S.addBuilding(st, l[0], l[1], l[2], 1, true));
    });
    S.log(st, 'The Last Kingdom awaits, my lord.', 'good');
    return st;
  };

  S.addBuilding = function (st, type, x, y, level, finished) {
    var def = D.BUILDINGS[type];
    var hp = D.hpAt(type, level);
    var b = {
      id: st.nextBid++,
      type: type,
      x: x,
      y: y,
      level: level,
      hp: hp,
      hpMax: hp,
      stored: def.prod ? 0 : null,
      lastProd: U.now(),
      upgrading: null
    };
    if (!finished) {
      b.level = 0;
      b.hp = Math.max(20, Math.round(D.hpAt(type, 1) * 0.25));
      b.hpMax = b.hp;
      b.upgrading = { end: U.now() + D.buildTime(type, 1) * 1000, level: 1 };
    }
    return b;
  };

  S.log = function (st, text, kind) {
    st.log.unshift({ t: U.now(), text: text, kind: kind || 'info' });
    if (st.log.length > 60) st.log.length = 60;
    if (S.onLog) S.onLog(st.log[0]);
  };

  S.keep = function (st) {
    for (var i = 0; i < st.buildings.length; i++) {
      if (st.buildings[i].type === 'keep') return st.buildings[i];
    }
    return null;
  };

  S.keepLevel = function (st) {
    var k = S.keep(st);
    return k ? Math.max(1, k.level) : 1;
  };

  S.byId = function (st, id) {
    for (var i = 0; i < st.buildings.length; i++) {
      if (String(st.buildings[i].id) === String(id)) return st.buildings[i];
    }
    return null;
  };

  S.countOf = function (st, type) {
    var n = 0;
    for (var i = 0; i < st.buildings.length; i++) if (st.buildings[i].type === type) n++;
    return n;
  };

  S.busyBuilders = function (st) {
    var n = 0;
    for (var i = 0; i < st.buildings.length; i++) if (st.buildings[i].upgrading) n++;
    return n;
  };

  S.totalBuilders = function (st) {
    return D.BUILDER_BASE + Math.floor(S.keepLevel(st) / 3);
  };

  S.freeBuilders = function (st) {
    return Math.max(0, S.totalBuilders(st) - S.busyBuilders(st));
  };

  S.capacity = function (st, res) {
    var cap = D.BASE_VAULT[res] || 0;
    for (var i = 0; i < st.buildings.length; i++) {
      var b = st.buildings[i];
      var def = D.BUILDINGS[b.type];
      if (def && def.store === res && b.level > 0) cap += D.storeCap(b.type, b.level);
    }
    return Math.round(cap);
  };

  S.gain = function (st, res, amount, capability) {
    var cap = S.capacity(st, res);
    var before = st.res[res];
    st.res[res] = Math.min(cap, st.res[res] + amount);
    var got = st.res[res] - before;
    if (got > 0 && capability) capability(res, got);
    return got;
  };

  S.canAfford = function (st, cost) {
    for (var k in cost) if ((st.res[k] || 0) < cost[k]) return false;
    return true;
  };

  S.spend = function (st, cost) {
    if (!S.canAfford(st, cost)) return false;
    for (var k in cost) st.res[k] -= cost[k];
    return true;
  };

  S.missingText = function (st, cost) {
    var out = [];
    for (var k in cost) {
      if ((st.res[k] || 0) < cost[k]) out.push((cost[k] - st.res[k]) + ' ' + k);
    }
    return out.join(', ');
  };

  S.canPlace = function (st, type, x, y) {
    var def = D.BUILDINGS[type];
    if (!def) return false;
    if (x < 0 || y < 0 || x + def.w > D.GRID.w || y + def.h > D.GRID.h) return false;
    for (var i = 0; i < st.buildings.length; i++) {
      var b = st.buildings[i], bd = D.BUILDINGS[b.type];
      if (!bd) continue;
      if (x < b.x + bd.w && x + def.w > b.x && y < b.y + bd.h && y + def.h > b.y) return false;
    }
    return true;
  };

  S.canBuild = function (st, type) {
    var keepLv = S.keepLevel(st);
    if (!D.isUnlocked(type, keepLv)) return { ok: false, why: 'Requires Great Keep level ' + D.keepReqFor(type) };
    var limit = D.buildingLimit(type, keepLv);
    if (S.countOf(st, type) >= limit) return { ok: false, why: 'Limit ' + limit + ' at this keep level' };
    if (S.freeBuilders(st) <= 0) return { ok: false, why: 'All builders are busy' };
    var cost = D.buildCost(type, 1);
    if (!S.canAfford(st, cost)) return { ok: false, why: 'Need ' + S.missingText(st, cost) };
    return { ok: true };
  };

  S.place = function (st, type, x, y) {
    var chk = S.canBuild(st, type);
    if (!chk.ok) return { ok: false, why: chk.why };
    if (!S.canPlace(st, type, x, y)) return { ok: false, why: 'Cannot build there' };
    var cost = D.buildCost(type, 1);
    if (!S.spend(st, cost)) return { ok: false, why: 'Not enough resources' };
    var b = S.addBuilding(st, type, x, y, 1, false);
    st.buildings.push(b);
    S.log(st, 'Building ' + D.BUILDINGS[type].name + ' for ' + U.timeStr(D.buildTime(type, 1)) + '.', 'info');
    return { ok: true, building: b };
  };

  S.upgradeInfo = function (st, b) {
    var def = D.BUILDINGS[b.type];
    var next = b.level + 1;
    return {
      next: next,
      cost: D.buildCost(b.type, next),
      time: D.buildTime(b.type, next),
      hp: D.hpAt(b.type, next),
      maxed: next > def.maxLevel,
      keepBlocked: b.type !== 'keep' && next > S.keepLevel(st),
      prodNow: D.prodRate(b.type, b.level),
      prodNext: D.prodRate(b.type, next),
      storeNow: D.storeCap(b.type, b.level),
      storeNext: D.storeCap(b.type, next),
      dmgNow: D.defDmg(b.type, b.level),
      dmgNext: D.defDmg(b.type, next),
      rangeNow: D.defRange(b.type, b.level),
      rangeNext: D.defRange(b.type, next)
    };
  };

  S.canUpgrade = function (st, b) {
    var info = S.upgradeInfo(st, b);
    if (b.upgrading) return { ok: false, why: 'Already under construction' };
    if (info.maxed) return { ok: false, why: 'Fully upgraded' };
    if (info.keepBlocked) return { ok: false, why: 'Upgrade the Great Keep first' };
    if (S.freeBuilders(st) <= 0) return { ok: false, why: 'All builders are busy' };
    if (!S.canAfford(st, info.cost)) return { ok: false, why: 'Need ' + S.missingText(st, info.cost) };
    return { ok: true, info: info };
  };

  S.upgrade = function (st, b) {
    var chk = S.canUpgrade(st, b);
    if (!chk.ok) return chk;
    S.spend(st, chk.info.cost);
    b.upgrading = { end: U.now() + chk.info.time * 1000, level: chk.info.next };
    S.log(st, D.BUILDINGS[b.type].name + ' upgrading to level ' + chk.info.next + '.', 'info');
    return { ok: true };
  };

  S.speedupCost = function (st, b) {
    if (!b.upgrading) return 0;
    var left = (b.upgrading.end - U.now()) / 1000;
    return Math.max(1, Math.ceil(left / 45));
  };

  S.speedup = function (st, b) {
    if (!b.upgrading) return false;
    var c = S.speedupCost(st, b);
    if (st.res.crowns < c) return false;
    st.res.crowns -= c;
    b.upgrading.end = U.now();
    S.resolveUpgrades(st);
    return true;
  };

  S.resolveUpgrades = function (st) {
    var now = U.now();
    for (var i = 0; i < st.buildings.length; i++) {
      var b = st.buildings[i];
      if (b.upgrading && b.upgrading.end <= now) {
        b.level = b.upgrading.level;
        b.hpMax = D.hpAt(b.type, b.level);
        b.hp = b.hpMax;
        b.upgrading = null;
        if (D.BUILDINGS[b.type].prod && b.stored === null) b.stored = 0;
        b.lastProd = now;
        S.log(st, D.BUILDINGS[b.type].name + ' finished. Level ' + b.level + '.', 'good');
        if (b.type === 'keep') S.log(st, 'The Keep grows. New works may be raised.', 'epic');
      }
    }
  };

  S.collect = function (st, b) {
    var def = D.BUILDINGS[b.type];
    if (!def || !def.prod || b.level <= 0) return 0;
    var amount = Math.floor(b.stored || 0);
    if (amount <= 0) return 0;
    var got = S.gain(st, def.prod, amount);
    b.stored -= got;
    return got;
  };

  S.collectAll = function (st) {
    var total = { gold: 0, mana: 0 };
    st.buildings.forEach(function (b) {
      var def = D.BUILDINGS[b.type];
      if (!def || !def.prod) return;
      var g = S.collect(st, b);
      if (g > 0) total[def.prod] += g;
    });
    return total;
  };

  S.armySpaceUsed = function (st) {
    var used = 0;
    for (var u in st.army) used += (st.army[u] || 0) * (D.UNITS[u] ? D.UNITS[u].space : 0);
    st.queue.forEach(function (q) { used += (D.UNITS[q.unit] || { space: 0 }).space; });
    return used;
  };

  S.armyCap = function (st) {
    var cap = D.ARMY_BASE_CAP + S.keepLevel(st) * D.ARMY_CAP_PER_KEEP;
    st.buildings.forEach(function (b) {
      if (b.type === 'barracks' && b.level > 0) cap += b.level * D.ARMY_CAP_PER_BARRACKS;
    });
    return cap;
  };

  S.trainTimeMult = function (st) {
    var n = 0;
    st.buildings.forEach(function (b) {
      if (b.type === 'barracks' && b.level > 0 && !b.upgrading) n += 1 + (b.level - 1) * 0.12;
    });
    if (n <= 0) return 4;
    return 1 / n;
  };

  S.train = function (st, unit) {
    var def = D.UNITS[unit];
    if (!def) return { ok: false, why: 'Unknown unit' };
    if (S.keepLevel(st) < def.keepReq) return { ok: false, why: 'Requires Keep ' + def.keepReq };
    if (S.countOf(st, 'barracks') === 0) return { ok: false, why: 'Build a barracks first' };
    if (S.armySpaceUsed(st) + def.space > S.armyCap(st)) return { ok: false, why: 'Army is full' };
    if (!S.spend(st, def.cost)) return { ok: false, why: 'Need ' + S.missingText(st, def.cost) };
    st.queue.push({ unit: unit, end: U.now() + def.time * 1000 * S.trainTimeMult(st) });
    return { ok: true };
  };

  S.cancelTrain = function (st, index) {
    var q = st.queue[index];
    if (!q) return false;
    var def = D.UNITS[q.unit];
    for (var k in def.cost) st.res[k] = Math.min(S.capacity(st, k), st.res[k] + def.cost[k]);
    st.queue.splice(index, 1);
    return true;
  };

  S.recruitHero = function (st, id) {
    var def = D.HEROES[id];
    if (!def) return { ok: false, why: 'Unknown hero' };
    if (st.heroes[id]) return { ok: false, why: 'Already recruited' };
    if (S.keepLevel(st) < def.keepReq) return { ok: false, why: 'Requires Keep ' + def.keepReq };
    if (S.countOf(st, 'herohall') === 0) return { ok: false, why: 'Build the Hall of Heroes' };
    var cost = D.heroCost(id, 1);
    if (!S.canAfford(st, cost)) return { ok: false, why: 'Need ' + S.missingText(st, cost) };
    S.spend(st, cost);
    st.heroes[id] = { level: 1, role: 'defend' };
    S.log(st, def.name + ' swears fealty. ' + def.title + '.', 'epic');
    return { ok: true };
  };

  S.upgradeHero = function (st, id) {
    var h = st.heroes[id];
    if (!h) return { ok: false, why: 'Not recruited' };
    if (h.level >= D.HERO_MAX_LEVEL) return { ok: false, why: 'Maximum level' };
    var cost = D.heroCost(id, h.level + 1);
    if (!S.canAfford(st, cost)) return { ok: false, why: 'Need ' + S.missingText(st, cost) };
    S.spend(st, cost);
    h.level += 1;
    S.log(st, D.HEROES[id].name + ' reaches level ' + h.level + '.', 'good');
    return { ok: true };
  };

  S.setHeroRole = function (st, id, role) {
    if (st.heroes[id]) st.heroes[id].role = role;
  };

  S.heroesFor = function (st, role) {
    var out = [];
    D.HERO_ORDER.forEach(function (id) {
      var h = st.heroes[id];
      if (h && h.role === role) out.push(id);
    });
    return out;
  };

  S.spellLevel = function (st, id) {
    return st.spells[id] ? st.spells[id].level : 0;
  };

  S.spellCostNow = function (st, id) {
    var lv = S.spellLevel(st, id);
    return D.spellCost(id, lv + 1);
  };

  S.canResearch = function (st, id) {
    var def = D.SPELLS[id];
    if (!def) return { ok: false, why: 'Unknown spell' };
    if (S.countOf(st, 'library') === 0) return { ok: false, why: 'Build the Arcane Library' };
    if (S.keepLevel(st) < def.keepReq) return { ok: false, why: 'Requires Keep ' + def.keepReq };
    var lv = S.spellLevel(st, id);
    if (lv >= D.SPELL_MAX_LEVEL) return { ok: false, why: 'Mastered' };
    if (st.research) return { ok: false, why: 'Library is busy' };
    var cost = D.spellCost(id, lv + 1);
    if (!S.canAfford(st, cost)) return { ok: false, why: 'Need ' + S.missingText(st, cost) };
    return { ok: true, level: lv + 1, cost: cost, time: D.spellTime(id, lv + 1) };
  };

  S.research = function (st, id) {
    var chk = S.canResearch(st, id);
    if (!chk.ok) return chk;
    S.spend(st, chk.cost);
    st.research = { spell: id, end: U.now() + chk.time * 1000, level: chk.level };
    S.log(st, 'Researching ' + D.SPELLS[id].name + ' ' + U.roman(chk.level) + '.', 'magic');
    return { ok: true };
  };

  S.speedupResearch = function (st) {
    if (!st.research) return false;
    var left = (st.research.end - U.now()) / 1000;
    var c = Math.max(1, Math.ceil(left / 45));
    if (st.res.crowns < c) return false;
    st.res.crowns -= c;
    st.research.end = U.now();
    return true;
  };

  S.resolveResearch = function (st) {
    if (st.research && st.research.end <= U.now()) {
      var id = st.research.spell, lv = st.research.level;
      st.spells[id] = { level: lv };
      st.research = null;
      S.log(st, D.SPELLS[id].name + ' mastered at level ' + lv + '.', 'magic');
    }
  };

  S.passiveBonus = function (st, key) {
    var total = 0;
    D.SPELL_ORDER.forEach(function (id) {
      var def = D.SPELLS[id];
      if (def.passive === key && st.spells[id]) {
        total += D.spellPower(id, st.spells[id].level).per;
      }
    });
    return total;
  };

  S.diploGiftCost = function (st, faction) {
    return Math.round(D.FACTIONS[faction].gift * (1 + Math.max(0, st.diplo[faction]) / 120));
  };

  S.diplo = function (st, faction, action) {
    var def = D.FACTIONS[faction];
    if (!def) return { ok: false, why: 'Unknown faction' };
    if (S.countOf(st, 'embassy') === 0) return { ok: false, why: 'Build the Embassy' };
    var rep = st.diplo[faction];
    if (action === 'gift') {
      var cost = S.diploGiftCost(st, faction);
      if (st.res.gold < cost) return { ok: false, why: 'Need ' + cost + ' gold' };
      st.res.gold -= cost;
      var gain = D.DIPLO.giftGain * (1 - Math.max(0, rep) / 160);
      st.diplo[faction] = U.clamp(rep + gain, -100, 100);
      S.log(st, 'Gift sent to the ' + def.name + '. Relations improve.', 'good');
      return { ok: true };
    }
    if (action === 'pact') {
      if (rep < 55) return { ok: false, why: 'Needs a Cordial or better standing' };
      var pcost = S.diploGiftCost(st, faction) * 3;
      if (st.res.gold < pcost) return { ok: false, why: 'Need ' + pcost + ' gold' };
      st.res.gold -= pcost;
      st.diplo[faction] = U.clamp(rep + 18, -100, 100);
      S.log(st, 'A trade pact is signed with the ' + def.name + '.', 'epic');
      return { ok: true };
    }
    if (action === 'tribute') {
      if (faction !== 'horde') return { ok: false, why: 'Only the Horde takes tribute' };
      var tcost = Math.round(300 * (1 + st.wave * 0.3));
      if (st.res.gold < tcost) return { ok: false, why: 'Need ' + tcost + ' gold' };
      st.res.gold -= tcost;
      st.waveTimer += 60;
      S.log(st, 'Tribute paid. The Horde waits a little longer.', 'warn');
      return { ok: true };
    }
    if (action === 'provoke') {
      st.diplo[faction] = U.clamp(rep - D.DIPLO.provokeLoss, -100, 100);
      st.res.gold += 120 + st.wave * 20;
      S.log(st, 'You raid the ' + def.name + " border. They will remember.", 'warn');
      return { ok: true };
    }
    return { ok: false, why: 'Unknown action' };
  };

  S.allyCount = function (st) {
    var n = 0;
    D.FACTION_ORDER.forEach(function (f) {
      if (f !== 'horde' && st.diplo[f] >= 55) n++;
    });
    return n;
  };

  S.prodMult = function (st, res) {
    var m = 1;
    var elfTiers = st.diplo.elves >= 80 ? 3 : (st.diplo.elves >= 55 ? 2 : (st.diplo.elves >= 30 ? 1 : 0));
    var dwarfTiers = st.diplo.dwarves >= 80 ? 3 : (st.diplo.dwarves >= 55 ? 2 : (st.diplo.dwarves >= 30 ? 1 : 0));
    if (res === 'mana') m += elfTiers * 0.12;
    if (res === 'gold') m += dwarfTiers * 0.12;
    if (res === 'gold') m += S.passiveBonus(st, 'loot') * 0.5;
    return m;
  };

  S.lootMult = function (st) {
    return 1 + S.passiveBonus(st, 'loot') + S.allyCount(st) * 0.03;
  };

  S.tick = function (st, dt) {
    if (dt <= 0) return;
    st.playTime += dt;
    var now = U.now();
    S.resolveUpgrades(st);
    S.resolveResearch(st);

    var goldMult = S.prodMult(st, 'gold');
    var manaMult = S.prodMult(st, 'mana');
    for (var i = 0; i < st.buildings.length; i++) {
      var b = st.buildings[i];
      var def = D.BUILDINGS[b.type];
      if (!def || !def.prod || b.level <= 0 || b.upgrading) continue;
      var rate = D.prodRate(b.type, b.level) / 60;
      rate *= (def.prod === 'gold' ? goldMult : manaMult);
      b.stored = Math.min(D.prodCap(b.type, b.level), (b.stored || 0) + rate * dt);
      b.lastProd = now;
    }

    for (var q = 0; q < st.queue.length; q++) {
      if (st.queue[q].end <= now) {
        var unit = st.queue[q].unit;
        st.army[unit] = (st.army[unit] || 0) + 1;
        st.queue.splice(q, 1);
        q--;
      }
    }

    if (st.buildings.some(function (x) { return x.type === 'embassy' && x.level > 0; })) {
      var dec = D.DIPLO.decayPerMin * dt / 60;
      D.FACTION_ORDER.forEach(function (f) {
        var r = st.diplo[f];
        if (r > 0) st.diplo[f] = Math.max(0, r - dec);
        else if (r < -20) st.diplo[f] = Math.min(0, r + dec * 0.5);
      });
    }

    st.waveTimer -= dt;
    if (st.waveTimer <= 0) st.waveTimer = 0;
  };

  S.waveReady = function (st) { return st.waveTimer <= 0; };

  S.addXp = function (st, amount) {
    st.xp += amount;
    while (st.xp >= D.xpForLevel(st.level)) {
      st.xp -= D.xpForLevel(st.level);
      st.level += 1;
      var crowns = 1 + Math.floor(st.level / 3);
      st.res.crowns += crowns;
      S.log(st, 'Kingdom level ' + st.level + '! +' + crowns + ' crowns.', 'epic');
    }
  };

  S.serialize = function (st) {
    var copy = JSON.parse(JSON.stringify(st));
    copy.lastTick = U.now();
    return copy;
  };

  S.save = function (st) {
    try {
      if (typeof localStorage === 'undefined') return false;
      localStorage.setItem(D.SAVE_KEY, JSON.stringify(S.serialize(st)));
      return true;
    } catch (e) { return false; }
  };

  S.load = function () {
    try {
      if (typeof localStorage === 'undefined') return null;
      var raw = localStorage.getItem(D.SAVE_KEY);
      if (!raw) return null;
      return S.hydrate(JSON.parse(raw));
    } catch (e) { return null; }
  };

  S.clearSave = function () {
    try { if (typeof localStorage !== 'undefined') localStorage.removeItem(D.SAVE_KEY); } catch (e) {}
  };

  S.hydrate = function (st) {
    var fresh = S.create();
    var merged = Object.assign(fresh, st);
    merged.res = Object.assign({ gold: 0, mana: 0, crowns: 0 }, st.res || {});
    merged.army = Object.assign({}, st.army || {});
    D.UNIT_ORDER.forEach(function (u) { if (typeof merged.army[u] !== 'number') merged.army[u] = 0; });
    merged.diplo = Object.assign({ elves: 0, dwarves: 0, tide: 0, horde: -40 }, st.diplo || {});
    merged.stats = Object.assign({ raids: 0, raidsWon: 0, waves: 0, goldLooted: 0, manaLooted: 0, destroyed: 0 }, st.stats || {});
    merged.buildings = (st.buildings || fresh.buildings).map(function (b) {
      var def = D.BUILDINGS[b.type] || D.BUILDINGS.wall;
      b.hpMax = b.hpMax || D.hpAt(b.type, Math.max(1, b.level));
      b.hp = Math.min(b.hpMax, typeof b.hp === 'number' ? b.hp : b.hpMax);
      if (def.prod && b.stored === null) b.stored = 0;
      return b;
    });
    merged.log = (st.log || []).slice(0, 60);
    merged.queue = st.queue || [];
    merged.heroes = st.heroes || {};
    merged.spells = st.spells || {};
    merged.research = st.research || null;
    merged.lastTick = st.lastTick || U.now();
    return merged;
  };

  S.applyOffline = function (st) {
    var now = U.now();
    var elapsed = Math.max(0, (now - (st.lastTick || now)) / 1000);
    var capped = Math.min(elapsed, D.OFFLINE_CAP_HOURS * 3600);
    if (capped < 5) { st.lastTick = now; return { seconds: 0 }; }
    var gained = { gold: 0, mana: 0 };
    st.buildings.forEach(function (b) {
      var def = D.BUILDINGS[b.type];
      if (!def || !def.prod || b.level <= 0 || b.upgrading) return;
      var rate = D.prodRate(b.type, b.level) / 60 * (def.prod === 'gold' ? S.prodMult(st, 'gold') : S.prodMult(st, 'mana'));
      var add = Math.min(D.prodCap(b.type, b.level) - (b.stored || 0), rate * capped);
      if (add > 0) { b.stored = (b.stored || 0) + add; gained[def.prod] += add; }
    });
    st.queue.forEach(function (q) { q.end = Math.min(q.end, now); });
    if (st.research && st.research.end > now) st.research.end -= capped * 1000;
    st.lastTick = now;
    S.resolveUpgrades(st);
    S.resolveResearch(st);
    var parts = [];
    if (gained.gold >= 1) parts.push(U.fmt(gained.gold) + ' gold');
    if (gained.mana >= 1) parts.push(U.fmt(gained.mana) + ' mana');
    if (parts.length) S.log(st, 'While you were away: ' + parts.join(', ') + ' waiting in mines and wells.', 'good');
    return { seconds: capped, gained: gained };
  };

  root.State = S;
})(typeof window !== 'undefined' ? window : globalThis);
