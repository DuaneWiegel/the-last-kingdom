(function (root) {
  'use strict';

  var D = {};

  D.GRID = { w: 26, h: 26 };
  D.SAVE_KEY = 'tlk_save_v1';
  D.SAVE_VERSION = 1;

  D.START_RES = { gold: 1400, mana: 1400, crowns: 10 };
  D.BASE_VAULT = { gold: 2200, mana: 2200 };
  D.START_BUILDERS = 2;
  D.OFFLINE_CAP_HOURS = 8;

  D.RES_ICON = { gold: 'coin', mana: 'crystal', crowns: 'crown', xp: 'star' };

  D.BUILDINGS = {
    keep: {
      name: 'Great Keep', w: 3, h: 3, cat: 'core', maxLevel: 8,
      hp: 1400, cost: { gold: 900, mana: 300 }, time: 45, keepReq: 1,
      desc: 'Heart of the kingdom. Its level caps every other building and unlocks new structures.'
    },
    goldmine: {
      name: 'Gold Mine', w: 2, h: 2, cat: 'res', maxLevel: 8,
      hp: 420, cost: { gold: 200 }, time: 25, keepReq: 1,
      prod: 'gold', perMin: 32, capMin: 40,
      desc: 'Miners dig the old seams. Generates gold over time.'
    },
    manawell: {
      name: 'Mana Well', w: 2, h: 2, cat: 'res', maxLevel: 8,
      hp: 420, cost: { gold: 200 }, time: 25, keepReq: 1,
      prod: 'mana', perMin: 32, capMin: 40,
      desc: 'A well of raw arcana. Generates mana over time.'
    },
    goldvault: {
      name: 'Gold Vault', w: 2, h: 2, cat: 'store', maxLevel: 8,
      hp: 620, cost: { gold: 500 }, time: 40, keepReq: 1,
      store: 'gold', storeCap: 2600,
      desc: 'Stores gold. Raiders steal from what is stored.'
    },
    manasilo: {
      name: 'Mana Silo', w: 2, h: 2, cat: 'store', maxLevel: 8,
      hp: 620, cost: { gold: 500 }, time: 40, keepReq: 1,
      store: 'mana', storeCap: 2600,
      desc: 'Condenses mana into safe crystal tanks.'
    },
    barracks: {
      name: 'Barracks', w: 2, h: 2, cat: 'army', maxLevel: 8,
      hp: 520, cost: { gold: 600 }, time: 50, keepReq: 1,
      desc: 'Trains the armies of the kingdom. More barracks train faster.'
    },
    herohall: {
      name: 'Hall of Heroes', w: 3, h: 3, cat: 'army', maxLevel: 8,
      hp: 900, cost: { gold: 1100 }, time: 90, keepReq: 2,
      desc: 'Where legends swear their oaths. Recruit and upgrade heroes.'
    },
    library: {
      name: 'Arcane Library', w: 3, h: 3, cat: 'magic', maxLevel: 8,
      hp: 760, cost: { gold: 900, mana: 700 }, time: 80, keepReq: 3,
      desc: 'Research spells of war. Required to learn magic.'
    },
    embassy: {
      name: 'Embassy', w: 2, h: 2, cat: 'dip', maxLevel: 8,
      hp: 700, cost: { gold: 1200 }, time: 70, keepReq: 3,
      desc: 'Halls of envoys. Opens diplomacy with the free peoples.'
    },
    cannon: {
      name: 'Cannon', w: 2, h: 2, cat: 'def', maxLevel: 8,
      hp: 520, cost: { gold: 350 }, time: 30, keepReq: 1,
      dmg: 14, range: 6.5, cd: 1.1,
      desc: 'Reliable iron. Shreds light troops at close range.'
    },
    archertower: {
      name: 'Archer Tower', w: 2, h: 2, cat: 'def', maxLevel: 8,
      hp: 460, cost: { gold: 500 }, time: 40, keepReq: 2,
      dmg: 9, range: 8.5, cd: 0.75,
      desc: 'Long sight lines. Keeps flyers and archers honest.'
    },
    wizardtower: {
      name: 'Wizard Tower', w: 2, h: 2, cat: 'def', maxLevel: 8,
      hp: 480, cost: { gold: 900, mana: 500 }, time: 60, keepReq: 4,
      dmg: 26, range: 6, cd: 1.7, splash: 1.1,
      desc: 'Splash arcane fire. Devastating against swarms.'
    },
    wall: {
      name: 'Wall', w: 1, h: 1, cat: 'def', maxLevel: 8,
      hp: 900, cost: { gold: 60 }, time: 6, keepReq: 1,
      desc: 'Stone and mortar. Attackers must break it or go around.'
    }
  };

  D.BUILD_ORDER = ['keep', 'goldmine', 'manawell', 'goldvault', 'manasilo', 'barracks',
    'herohall', 'library', 'embassy', 'cannon', 'archertower', 'wizardtower', 'wall'];

  D.LIMITS = {
    keep: 1, goldmine: 6, manawell: 6, goldvault: 4, manasilo: 4,
    barracks: 4, herohall: 1, library: 1, embassy: 1,
    cannon: 6, archertower: 5, wizardtower: 4, wall: 220
  };

  D.UNLOCK = {
    keep: 1, goldmine: 1, manawell: 1, goldvault: 1, manasilo: 1, barracks: 1, wall: 1,
    cannon: 1, herohall: 2, archertower: 2, library: 3, embassy: 3, wizardtower: 4
  };

  D.LEVEL_COST_GROWTH = 2.15;
  D.LEVEL_TIME_GROWTH = 2.05;
  D.LEVEL_HP_GROWTH = 1.36;
  D.LEVEL_PROD_GROWTH = 1.55;

  D.growth = function (base, level, factor) {
    return Math.round(base * Math.pow(factor, Math.max(0, level - 1)));
  };

  D.buildCost = function (type, level) {
    var def = D.BUILDINGS[type];
    if (!def) return { gold: 0, mana: 0 };
    var out = {};
    for (var k in def.cost) {
      out[k] = Math.round(def.cost[k] * Math.pow(D.LEVEL_COST_GROWTH, Math.max(0, level - 1)));
    }
    return out;
  };

  D.buildTime = function (type, level) {
    var def = D.BUILDINGS[type];
    if (!def) return 0;
    if (type === 'keep') return Math.round(45 * Math.pow(2.15, level - 1));
    return Math.max(4, Math.round(def.time * Math.pow(D.LEVEL_TIME_GROWTH, Math.max(0, level - 1))));
  };

  D.hpAt = function (type, level) {
    var def = D.BUILDINGS[type];
    if (!def) return 1;
    if (type === 'wall') return Math.round(600 * Math.pow(1.62, level - 1));
    return Math.round(def.hp * Math.pow(D.LEVEL_HP_GROWTH, Math.max(0, level - 1)));
  };

  D.prodRate = function (type, level) {
    var def = D.BUILDINGS[type];
    if (!def || !def.prod) return 0;
    return def.perMin * Math.pow(D.LEVEL_PROD_GROWTH, Math.max(0, level - 1));
  };

  D.prodCap = function (type, level) {
    var def = D.BUILDINGS[type];
    if (!def || !def.prod) return 0;
    return D.prodRate(type, level) * def.capMin;
  };

  D.storeCap = function (type, level) {
    var def = D.BUILDINGS[type];
    if (!def || !def.store) return 0;
    return def.storeCap * Math.pow(2.0, Math.max(0, level - 1));
  };

  D.defDmg = function (type, level) {
    var def = D.BUILDINGS[type];
    if (!def || !def.dmg) return 0;
    return def.dmg * Math.pow(1.5, Math.max(0, level - 1));
  };

  D.defRange = function (type, level) {
    var def = D.BUILDINGS[type];
    if (!def || !def.range) return 0;
    return def.range + (level - 1) * 0.22;
  };

  D.UNITS = {
    swordsman: {
      name: 'Swordsman', space: 1, cost: { mana: 45 }, time: 7, hp: 340, dmg: 19,
      range: 0.75, speed: 2.15, cd: 0.85, pref: 'any', keepReq: 1,
      desc: 'Cheap, stubborn infantry. Good against anything that is not a wall.'
    },
    archer: {
      name: 'Archer', space: 1, cost: { mana: 70 }, time: 9, hp: 200, dmg: 15,
      range: 4.6, speed: 2.2, cd: 0.75, pref: 'any', keepReq: 1,
      desc: 'Fires from behind the line. Fragile if reached.'
    },
    raider: {
      name: 'Raider', space: 1, cost: { mana: 95 }, time: 11, hp: 160, dmg: 60,
      range: 0.7, speed: 2.95, cd: 1.4, pref: 'wall', splash: 1.0, suicide: 130,
      desc: 'Carries a powder charge. Races for walls and blows a hole.'
    },
    mage: {
      name: 'Mage', space: 3, cost: { mana: 240 }, time: 22, hp: 330, dmg: 44,
      range: 3.8, speed: 1.85, cd: 1.35, pref: 'any', splash: 1.2, keepReq: 3,
      desc: 'Splash arcane bolts. Melts packed defenders.'
    },
    paladin: {
      name: 'Paladin', space: 6, cost: { mana: 430 }, time: 40, hp: 2100, dmg: 46,
      range: 0.85, speed: 1.6, cd: 1.05, pref: 'def', keepReq: 4,
      desc: 'Armoured battering ram that soaks tower fire for the army.'
    },
    drake: {
      name: 'Drake', space: 10, cost: { mana: 1000 }, time: 75, hp: 2400, dmg: 92,
      range: 2.6, speed: 2.4, cd: 1.2, pref: 'any', splash: 1.3, flying: true, keepReq: 5,
      desc: 'Flies over walls. Expensive, terrifying, worth it.'
    }
  };

  D.UNIT_ORDER = ['swordsman', 'archer', 'raider', 'mage', 'paladin', 'drake'];

  D.HEROES = {
    aldric: {
      name: 'Ser Aldric', title: 'The Bulwark', cls: 'Knight', keepReq: 2,
      hp: 4200, dmg: 58, range: 0.9, speed: 1.55, cd: 1.0, pref: 'def',
      cost: { gold: 900, mana: 400, crowns: 3 },
      trait: 'tank', traitText: '+35% HP, draws tower fire.'
    },
    brannoc: {
      name: 'Brannoc', title: 'The Red', cls: 'Berserker', keepReq: 2,
      hp: 2400, dmg: 105, range: 0.85, speed: 2.45, cd: 0.6, pref: 'any',
      cost: { gold: 800, mana: 500, crowns: 3 },
      trait: 'rage', traitText: 'Attacks faster as HP drops.'
    },
    ysolde: {
      name: 'Ysolde', title: 'Hawkeye', cls: 'Ranger', keepReq: 3,
      hp: 1800, dmg: 80, range: 6.4, speed: 1.9, cd: 1.1, pref: 'any',
      cost: { gold: 1100, mana: 700, crowns: 4 },
      trait: 'sniper', traitText: 'Outranges every tower.'
    },
    maelis: {
      name: 'Maelis', title: 'Stormcaller', cls: 'Mage', keepReq: 3,
      hp: 2100, dmg: 92, range: 4.2, speed: 1.7, cd: 1.35, pref: 'any', splash: 1.4,
      cost: { gold: 1200, mana: 1100, crowns: 5 },
      trait: 'splash', traitText: 'Chain lightning splashes.'
    },
    oswin: {
      name: 'Brother Oswin', title: 'Lightbringer', cls: 'Cleric', keepReq: 4,
      hp: 2600, dmg: 42, range: 3.0, speed: 1.7, cd: 1.2, pref: 'any',
      cost: { gold: 1500, mana: 1300, crowns: 6 },
      trait: 'heal', traitText: 'Heals nearby allies 40 HP/s.'
    },
    thistle: {
      name: 'Thistle', title: 'Quickfingers', cls: 'Trickster', keepReq: 4,
      hp: 1900, dmg: 64, range: 1.2, speed: 2.9, cd: 0.7, pref: 'res',
      cost: { gold: 1400, mana: 900, crowns: 5 },
      trait: 'looter', traitText: 'Hunts mines and vaults first.'
    },
    corvin: {
      name: 'Sir Corvin', title: 'Wall of Dawn', cls: 'Paladin', keepReq: 5,
      hp: 7000, dmg: 72, range: 1.0, speed: 1.5, cd: 1.15, pref: 'def',
      cost: { gold: 2200, mana: 1600, crowns: 8 },
      trait: 'aura', traitText: 'Allies nearby take 20% less damage.'
    },
    nix: {
      name: 'Nix', title: 'Shadowblade', cls: 'Assassin', keepReq: 5,
      hp: 2500, dmg: 132, range: 0.9, speed: 2.8, cd: 0.65, pref: 'def',
      cost: { gold: 2100, mana: 1400, crowns: 7 },
      trait: 'assassin', traitText: 'Sprints at defences, ignores walls.'
    },
    gunnhild: {
      name: 'Gunnhild', title: 'Shieldmaiden', cls: 'Warden', keepReq: 6,
      hp: 6500, dmg: 94, range: 1.1, speed: 1.7, cd: 0.95, pref: 'any',
      cost: { gold: 2800, mana: 2200, crowns: 9 },
      trait: 'stun', traitText: 'Shield slams stun towers.'
    },
    vaelen: {
      name: 'Vaelen', title: 'Frostwarden', cls: 'Elementalist', keepReq: 7,
      hp: 5000, dmg: 115, range: 3.6, speed: 1.8, cd: 1.2, pref: 'any', splash: 1.6,
      cost: { gold: 3600, mana: 3200, crowns: 12 },
      trait: 'slow', traitText: 'Frost slows everything it touches.'
    }
  };

  D.HERO_ORDER = ['aldric', 'brannoc', 'ysolde', 'maelis', 'oswin', 'thistle', 'corvin', 'nix', 'gunnhild', 'vaelen'];

  D.heroCost = function (id, level) {
    var def = D.HEROES[id];
    if (!def) return {};
    var g = Math.pow(1.85, level - 1);
    return {
      gold: Math.round(def.cost.gold * g),
      mana: Math.round(def.cost.mana * g),
      crowns: Math.round(def.cost.crowns * Math.pow(1.6, level - 1))
    };
  };

  D.heroHp = function (id, level) {
    var def = D.HEROES[id];
    var base = def.hp * Math.pow(1.28, level - 1);
    if (def.trait === 'tank') base *= 1.35;
    return Math.round(base);
  };

  D.heroDmg = function (id, level) {
    var def = D.HEROES[id];
    return Math.round(def.dmg * Math.pow(1.24, level - 1));
  };

  D.HERO_MAX_LEVEL = 10;
  D.HERO_TRAIN_TIME = 0;

  D.SPELLS = {
    fireball: {
      name: 'Fireball', level: 1, time: 40, keepReq: 3,
      cost: { mana: 600 }, dmg: 150, radius: 2.1, casts: 2,
      desc: 'Hurls flame at a point. Splash damage to troops and structures.'
    },
    frost: {
      name: 'Frost Nova', level: 1, time: 55, keepReq: 3,
      cost: { mana: 800 }, dmg: 40, radius: 3.0, slow: 0.5, slowTime: 5, casts: 2,
      desc: 'Freezes an area, halving enemy movement and attack speed.'
    },
    lightning: {
      name: 'Lightning', level: 1, time: 70, keepReq: 4,
      cost: { mana: 1100 }, dmg: 420, radius: 1.0, casts: 1,
      desc: 'A single bolt of ruin. Best saved for a wizard tower.'
    },
    heal: {
      name: 'Healing Light', level: 1, time: 65, keepReq: 4,
      cost: { mana: 1000 }, heal: 320, radius: 2.6, casts: 2,
      desc: 'Restores the health of every friendly unit in the area.'
    },
    rage: {
      name: 'Rage', level: 1, time: 90, keepReq: 5,
      cost: { mana: 1500 }, radius: 2.6, buff: 1.6, buffTime: 8, casts: 1,
      desc: 'Allies inside strike 60% harder and faster.'
    },
    bounty: {
      name: 'Bounty', level: 1, time: 60, keepReq: 3,
      cost: { mana: 900 }, passive: 'loot', per: 0.08, casts: 0,
      desc: 'Passive: +8% loot from every raid and defence.'
    },
    stoneward: {
      name: 'Stoneward', level: 1, time: 60, keepReq: 4,
      cost: { mana: 1000 }, passive: 'hp', per: 0.07, casts: 0,
      desc: 'Passive: +7% health to all your buildings.'
    }
  };

  D.SPELL_ORDER = ['fireball', 'frost', 'lightning', 'heal', 'rage', 'bounty', 'stoneward'];
  D.SPELL_MAX_LEVEL = 6;

  D.spellCost = function (id, level) {
    var def = D.SPELLS[id];
    var c = {};
    for (var k in def.cost) c[k] = Math.round(def.cost[k] * Math.pow(1.7, level - 1));
    return c;
  };

  D.spellTime = function (id, level) {
    return Math.round(D.SPELLS[id].time * Math.pow(1.45, level - 1));
  };

  D.spellPower = function (id, level) {
    var p = Math.pow(1.5, level - 1);
    var def = D.SPELLS[id];
    return {
      dmg: (def.dmg || 0) * p,
      heal: (def.heal || 0) * p,
      radius: def.radius || 1,
      slow: def.slow || 0,
      slowTime: def.slowTime || 0,
      buff: def.buff ? 1 + (def.buff - 1) * p : 1,
      buffTime: def.buffTime || 0,
      per: (def.per || 0) * level,
      casts: def.casts ? def.casts + Math.floor((level - 1) / 2) : 0
    };
  };

  D.FACTIONS = {
    elves: {
      name: 'Silverwood Elves', color: '#8ef0a8', rep: 0,
      gift: 350, perk: 'mana', perkText: '+12% mana production per pact tier',
      flavor: 'Old, patient and very good at holding a grudge.'
    },
    dwarves: {
      name: 'Ironpeak Dwarves', color: '#f0b060', rep: 0,
      gift: 350, perk: 'gold', perkText: '+12% gold production per pact tier',
      flavor: 'They will trade anything except their ale recipes.'
    },
    tide: {
      name: 'Tidecaller Court', color: '#78d8f0', rep: 10,
      gift: 400, perk: 'defense', perkText: 'Allied wardens bolster your walls',
      flavor: 'Half of them are fish. All of them are polite.'
    },
    horde: {
      name: 'Ashen Horde', color: '#f06858', rep: -40,
      gift: 500, perk: 'tribute', perkText: 'Tribute delays the next invasion',
      flavor: 'They are coming anyway. The question is when.'
    }
  };

  D.FACTION_ORDER = ['elves', 'dwarves', 'tide', 'horde'];

  D.DIPLO = {
    levels: [
      { at: -100, key: 'war', name: 'War', color: '#f06858' },
      { at: -25, key: 'hostile', name: 'Hostile', color: '#e08850' },
      { at: 10, key: 'neutral', name: 'Neutral', color: '#c8c0b0' },
      { at: 30, key: 'cordial', name: 'Cordial', color: '#a8d888' },
      { at: 55, key: 'pact', name: 'Trade Pact', color: '#88d0f0' },
      { at: 80, key: 'ally', name: 'Alliance', color: '#f0d060' }
    ],
    giftGain: 14,
    giftDecay: 0.6,
    provokeLoss: 22,
    decayPerMin: 0.05
  };

  D.diploLevel = function (rep) {
    var lv = D.DIPLO.levels, out = lv[0];
    for (var i = 0; i < lv.length; i++) if (rep >= lv[i].at) out = lv[i];
    return out;
  };

  D.WAVES = {
    firstDelay: 180,
    baseInterval: 240,
    minInterval: 95,
    tierEvery: 3
  };

  D.invasionInterval = function (wave) {
    return Math.max(D.WAVES.minInterval, D.WAVES.baseInterval - wave * 11);
  };

  D.invasionPower = function (wave) {
    return Math.pow(1.17, wave - 1);
  };

  D.invasionComp = function (wave) {
    var count = Math.min(20, 2 + Math.floor(wave * 1.1));
    var comp = {};
    var pool = [['raider', 2]];
    if (wave >= 2) pool.push(['swordsman', 3]);
    if (wave >= 3) pool.push(['archer', 3]);
    if (wave >= 5) pool.push(['mage', 2]);
    if (wave >= 7) pool.push(['paladin', 1]);
    if (wave >= 10) pool.push(['drake', 1]);
    var totalWeight = 0, i;
    for (i = 0; i < pool.length; i++) totalWeight += pool[i][1];
    for (i = 0; i < pool.length; i++) {
      var n = Math.max(pool[i][0] === 'raider' && wave < 4 ? 1 : 0,
        Math.round(count * pool[i][1] / totalWeight));
      if (n > 0) comp[pool[i][0]] = n;
    }
    return comp;
  };

  D.raidLoot = function (keepLevel, wave) {
    return {
      gold: Math.round(700 * keepLevel * (1 + wave * 0.14)),
      mana: Math.round(700 * keepLevel * (1 + wave * 0.14))
    };
  };

  D.xpForLevel = function (level) {
    return Math.round(180 * Math.pow(1.55, level - 1));
  };

  D.ARMY_BASE_CAP = 24;
  D.ARMY_CAP_PER_KEEP = 10;
  D.ARMY_CAP_PER_BARRACKS = 12;

  D.BUILDER_BASE = 2;

  D.buildingLimit = function (type, keepLevel) {
    var base = D.LIMITS[type] || 1;
    if (type === 'cannon') return Math.min(base, 1 + keepLevel);
    if (type === 'archertower') return Math.min(base, keepLevel - 1);
    if (type === 'wizardtower') return Math.min(base, keepLevel - 3);
    if (type === 'goldmine' || type === 'manawell') return Math.min(base, 2 + keepLevel);
    if (type === 'goldvault' || type === 'manasilo') return Math.min(base, 1 + Math.floor(keepLevel / 2));
    if (type === 'barracks') return Math.min(base, 1 + Math.floor(keepLevel / 2));
    if (type === 'wall') return Math.min(base, keepLevel * 28);
    return base;
  };

  D.keepReqFor = function (type) { return D.UNLOCK[type] || 1; };

  D.isUnlocked = function (type, keepLevel) {
    return keepLevel >= D.keepReqFor(type);
  };

  root.DATA = D;
})(typeof window !== 'undefined' ? window : globalThis);
