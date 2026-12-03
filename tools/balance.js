const fs = require('fs');
const path = require('path');
const vm = require('vm');

const ROOT = path.join(__dirname, '..');
let clock = 1700000000000;
const sandbox = { console, Math, JSON, Date: { now: () => clock }, performance: { now: () => 0 } };
sandbox.globalThis = sandbox; sandbox.window = sandbox;
vm.createContext(sandbox);
for (const f of ['js/util.js', 'js/data.js', 'js/state.js', 'js/combat.js']) {
  vm.runInContext(fs.readFileSync(path.join(ROOT, f), 'utf8'), sandbox, { filename: f });
}
const { DATA, State, Combat, U } = sandbox;

function makeBase(level) {
  const st = State.create();
  State.keep(st).level = level;
  st.buildings = st.buildings.filter(b => ['keep', 'goldmine', 'manawell', 'goldvault', 'manasilo', 'barracks'].includes(b.type));
  st.buildings.forEach(b => { b.level = level; b.hpMax = DATA.hpAt(b.type, level); b.hp = b.hpMax; });
  const add = (type, x, y, lv) => {
    const b = State.addBuilding(st, type, x, y, lv || level, true);
    b.hpMax = DATA.hpAt(type, lv || level); b.hp = b.hpMax;
    st.buildings.push(b);
  };
  add('goldmine', 3, 6); add('manawell', 3, 15); add('manawell', 20, 4);
  add('cannon', 10, 4); add('cannon', 17, 18); add('cannon', 4, 10);
  if (level >= 2) add('archertower', 18, 8);
  if (level >= 2) add('archertower', 8, 19);
  if (level >= 4) add('wizardtower', 16, 4);
  if (level >= 5) add('wizardtower', 6, 13);
  if (level >= 3) add('barracks', 21, 21);
  const keep = State.keep(st);
  const x0 = keep.x - 2, y0 = keep.y - 2;
  for (let i = 0; i < 8; i++) {
    const spots = [[x0 + i, y0], [x0 + i, y0 + 7], [x0, y0 + i], [x0 + 7, y0 + i]];
    for (const [x, y] of spots) {
      if (x >= 0 && y >= 0 && x < DATA.GRID.w && y < DATA.GRID.h && State.canPlace(st, 'wall', x, y)) {
        add('wall', x, y, level);
      }
    }
  }
  st.army = { swordsman: 0, archer: 0, raider: 0, mage: 0, paladin: 0, drake: 0 };
  return st;
}

function armyFor(level) {
  const a = { swordsman: 0, archer: 0, raider: 0, mage: 0, paladin: 0, drake: 0 };
  if (level <= 2) { a.swordsman = 8; a.archer = 4; }
  else if (level <= 4) { a.swordsman = 10; a.archer = 6; a.raider = 2; a.mage = 2; }
  else { a.swordsman = 12; a.archer = 8; a.raider = 2; a.mage = 4; a.paladin = 2; a.drake = 1; }
  return a;
}

function simRaid(keepLevel, wave, seedShuffle) {
  const st = makeBase(keepLevel);
  st.army = armyFor(keepLevel);
  st.wave = wave;
  const world = Combat.createRaid(st, {});
  const spots = [];
  for (let x = 1; x < 25; x++) spots.push([x, 24.5], [x, 1.5]);
  for (let y = 1; y < 25; y++) spots.push([1.5, y], [24.5, y]);
  for (const kind of DATA.UNIT_ORDER) {
    const n = world.deployable[kind] || 0;
    for (let i = 0; i < n; i++) {
      const s = spots[(Math.random() * spots.length) | 0];
      Combat.deploy(world, kind, s[0], s[1]);
    }
  }
  let steps = 0;
  while (!world.over && steps < 6000) { Combat.updateWorld(world, 0.05); steps++; }
  return { pct: world.result ? world.result.pct : 0, stars: world.result ? world.result.stars : 0, time: world.time, reason: world.result ? world.result.reason : 'none', units: world.units.length };
}

function simDefense(keepLevel, wave, heroes) {
  const st = makeBase(keepLevel);
  st.wave = wave - 1;
  st.army = armyFor(keepLevel);
  st.heroes = {};
  for (let i = 0; i < heroes; i++) {
    const id = DATA.HERO_ORDER[i];
    st.heroes[id] = { level: Math.max(1, Math.min(8, keepLevel)), role: 'defend' };
  }
  const world = Combat.createDefense(st);
  let steps = 0;
  while (!world.over && steps < 8000) { Combat.updateWorld(world, 0.05); steps++; }
  return { pct: world.result ? world.result.pct : 0, win: world.result ? world.result.win : false, time: world.time, reason: world.result ? world.result.reason : 'none' };
}

function avg(a) { return a.reduce((x, y) => x + y, 0) / a.length; }

console.log('=== RAIDS: offense vs same-level village (12 trials) ===');
for (const kl of [1, 2, 3, 4, 5, 6]) {
  const res = [];
  for (let i = 0; i < 12; i++) res.push(simRaid(kl, i % 3));
  const pcts = res.map(r => r.pct);
  const times = res.map(r => r.time);
  const stars = res.map(r => r.stars);
  console.log(`keep ${kl}: avg destruction ${(avg(pcts) * 100).toFixed(0)}%  stars ${avg(stars).toFixed(2)}  time ${avg(times).toFixed(0)}s  razed ${res.filter(r => r.reason === 'razed').length}/12  wiped ${res.filter(r => r.reason === 'wiped').length}/12`);
}

console.log('\n=== DEFENCE: invasion waves vs fortified base (10 trials each) ===');
for (const kl of [1, 2, 3, 4, 5, 6]) {
  const line = [];
  for (const wave of [1, 3, 5, 8, 10, 14]) {
    const res = [];
    for (let i = 0; i < 10; i++) res.push(simDefense(kl, wave, Math.min(6, kl)));
    line.push(`w${wave}: ${(avg(res.map(r => r.pct)) * 100).toFixed(0)}% ${res.filter(r => r.win).length}/10W`);
  }
  console.log(`keep ${kl}: ` + line.join('  '));
}

console.log('\n=== TIMING: single-building DPS sanity ===');
for (const k of DATA.UNIT_ORDER) {
  const d = DATA.UNITS[k];
  const dps = d.dmg / d.cd;
  const hp1 = DATA.hpAt('cannon', 3);
  console.log(`${d.name.padEnd(10)} dps ${dps.toFixed(1)}  seconds to kill a lvl3 tower (${hp1} hp): ${(hp1 / dps).toFixed(1)}s`);
}
const wallHp = DATA.hpAt('wall', 3);
console.log(`wall lvl3 hp ${wallHp}; raider charge does ${(wallHp * 0.3).toFixed(0)} (30%)`);
