const fs = require('fs');
const path = require('path');
const vm = require('vm');

const ROOT = path.join(__dirname, '..');
const FILES = ['js/util.js', 'js/data.js', 'js/state.js', 'js/combat.js'];

let clock = 1700000000000;
const sandbox = { console, Math, JSON, Date: { now: () => clock, parse: Date.parse, UTC: Date.UTC }, performance: { now: () => 0 } };
sandbox.globalThis = sandbox;
sandbox.window = sandbox;
vm.createContext(sandbox);

for (const f of FILES) {
  const code = fs.readFileSync(path.join(ROOT, f), 'utf8');
  vm.runInContext(code, sandbox, { filename: f });
}

const { U, DATA, State, Combat } = sandbox;

let pass = 0, fail = 0;
const failures = [];
function check(name, cond, extra) {
  if (cond) { pass++; }
  else { fail++; failures.push(name + (extra ? ' :: ' + extra : '')); console.log('FAIL  ' + name + (extra ? ' :: ' + extra : '')); }
}
function eq(name, a, b) { check(name + ' (' + a + ' === ' + b + ')', a === b); }
function near(name, a, b, tol) { check(name + ' (' + a + ' ~ ' + b + ')', Math.abs(a - b) <= tol); }

console.log('=== world / economy ===');
let st = State.create();
eq('start buildings', st.buildings.length, 8);
eq('starting garrison', st.army.swordsman, 3);
eq('keep level', State.keepLevel(st), 1);
eq('builders total', State.totalBuilders(st), 2);
eq('free builders', State.freeBuilders(st), 2);
eq('gold capacity', State.capacity(st, 'gold'), DATA.BASE_VAULT.gold + DATA.storeCap('goldvault', 1));
eq('army cap at keep1', State.armyCap(st), DATA.ARMY_BASE_CAP + 10 + 12);
check('goldmine buildable at keep1', State.canBuild(st, 'goldmine').ok, JSON.stringify(State.canBuild(st, 'goldmine')));
check('herohall locked at keep1', !State.canBuild(st, 'herohall').ok);

const mine = st.buildings.find(b => b.type === 'goldmine');
check('goldmine stored is number', typeof mine.stored === 'number', String(mine.stored));
clock += 60000;
State.tick(st, 60);
near('goldmine produced ~32 after 60s', mine.stored, 32, 1.5);

const before = st.res.gold;
const got = State.collect(st, mine);
check('collect gives gold', got > 0 && st.res.gold === before + got, `${before} -> ${st.res.gold}, got ${got}`);
near('mine emptied after collect', mine.stored, 0, 1.5);

console.log('=== placement ===');
check('reject overlap with keep', !State.canPlace(st, 'goldmine', 12, 12));
check('accept empty tile', State.canPlace(st, 'goldmine', 2, 2));
const pl = State.place(st, 'goldmine', 2, 2);
check('place goldmine ok', pl.ok, JSON.stringify(pl));
eq('building count after place', st.buildings.length, 9);
eq('new building level 0', pl.building.level, 0);
eq('busy builders', State.busyBuilders(st), 1);
check('upgrade blocked by builders? no, 1 free', State.freeBuilders(st) === 1);
check('new building upgrading', !!pl.building.upgrading);

console.log('=== upgrade chain ===');
check('keep upgrade has a real cost', DATA.buildCost('keep', 2).gold > 0, JSON.stringify(DATA.buildCost('keep', 2)));
check('byId accepts string id', State.byId(st, String(State.keep(st).id)).type === 'keep');
check('byId accepts number id', State.byId(st, State.keep(st).id).type === 'keep');
st.res.gold = 100000; st.res.mana = 100000;
const k = State.keep(st);
const up = State.upgrade(st, k);
check('keep upgrade accepted', up.ok, JSON.stringify(up));
check('gold spent', st.res.gold < 100000, String(st.res.gold));
clock += 1000 * 60 * 60;
State.tick(st, 1);
eq('keep now level 2', State.keepLevel(st), 2);
st.res.gold = 100000;
check('herohall unlocked at keep2', State.canBuild(st, 'herohall').ok, JSON.stringify(State.canBuild(st, 'herohall')));

console.log('=== training ===');
State.keep(st).level = 5;
st.res.mana = 100000;
st.res.gold = 100000;
const t1 = State.train(st, 'swordsman');
check('train swordsman', t1.ok, JSON.stringify(t1));
eq('queue length', st.queue.length, 1);
near('train time halved-ish by 1 barracks', (st.queue[0].end - clock) / 1000, DATA.UNITS.swordsman.time * State.trainTimeMult(st), 0.01);
clock += 30000;
State.tick(st, 1);
eq('swordsman trained', st.army.swordsman, 4);
eq('queue empty', st.queue.length, 0);

const spaceBefore = State.armySpaceUsed(st);
State.train(st, 'paladin');
eq('paladin uses 6 space', State.armySpaceUsed(st) - spaceBefore, 6);

console.log('=== spells ===');
State.keep(st).level = 5;
eq('spell locked without library', State.canResearch(st, 'fireball').ok, false);
st.buildings.push(State.addBuilding(st, 'library', 2, 20, 4, true));
check('research fireball', State.research(st, 'fireball').ok);
clock += 1000 * 300;
State.tick(st, 1);
eq('fireball level 1', State.spellLevel(st, 'fireball'), 1);
const pow = DATA.spellPower('fireball', 1);
check('fireball has casts', pow.casts > 0 && pow.dmg > 0);

console.log('=== diplomacy ===');
eq('gift blocked without embassy', State.diplo(st, 'elves', 'gift').ok, false);
st.buildings.push(State.addBuilding(st, 'embassy', 20, 20, 1, true));
const g = State.diplo(st, 'elves', 'gift');
check('gift accepted', g.ok, JSON.stringify(g));
check('rep rose', st.diplo.elves > 0);
eq('diplo level neutral-ish', DATA.diploLevel(st.diplo.elves).key, 'neutral');
st.diplo.elves = 60;
eq('pact level', DATA.diploLevel(st.diplo.elves).key, 'pact');
check('pact spell perk works', State.prodMult(st, 'mana') >= 1.2, String(State.prodMult(st, 'mana')));

console.log('=== raid simulation ===');
st = State.create();
st.res.mana = 50000;
st.res.gold = 50000;
st.buildings.push(State.addBuilding(st, 'library', 2, 20, 4, true));
st.spells.fireball = { level: 2 };
st.heroes.aldric = { level: 3, role: 'raid' };
st.heroes.ysolde = { level: 2, role: 'raid' };
for (const u of ['swordsman', 'archer', 'raider', 'mage', 'paladin']) st.army[u] = 6;
st.army.drake = 2;

let world = Combat.createRaid(st, {});
check('raid has structures', world.structures.length > 5, String(world.structures.length));
check('raid walls exist', world.structures.some(s => s.type === 'wall'));
check('raid has loot', world.lootPool.gold > 0);
check('totalStruct counts non-walls', world.totalStruct === world.structures.filter(s => s.type !== 'wall').length);

let spots = 0;
for (let i = 0; i < 200; i++) {
  const x = Math.random() * DATA.GRID.w, y = Math.random() * DATA.GRID.h;
  if (Combat.validDeploySpot(world, x, y)) spots++;
}
check('some deploy spots valid', spots > 0, String(spots));
check('deploy outside ring rejected', !Combat.deploy(world, 'swordsman', 13, 13).ok);
const dep = Combat.deploy(world, 'swordsman', 1, 13);
check('deploy ok at edge', dep.ok, JSON.stringify(dep));
eq('deployable decremented', world.deployable.swordsman, 5);

const heroDep = Combat.deployHero(world, 'aldric', 3, 2, 13);
check('hero deploy ok', heroDep.ok, JSON.stringify(heroDep));
eq('hero removed from pool', world.heroesAvailable.length, 1);

for (const u of ['archer', 'raider', 'mage', 'paladin', 'drake']) {
  for (let i = 0; i < 3; i++) {
    const a = Math.random() * Math.PI * 2;
    const x = 13 + Math.cos(a) * 11, y = 13 + Math.sin(a) * 11;
    if (Combat.validDeploySpot(world, x, y)) Combat.deploy(world, u, x, y);
  }
}
const cast = Combat.castSpell(world, 'fireball', 2, 13, 13);
check('fireball cast', cast.ok, JSON.stringify(cast));
eq('fireball cast consumed', world.spells.fireball, DATA.spellPower('fireball', 2).casts - 1);

let steps = 0;
const t0 = Date.now();
while (!world.over && steps < 4000) {
  Combat.updateWorld(world, 0.1);
  steps++;
}
const ms = Date.now() - t0;
check('raid terminated', world.over, 'steps=' + steps);
check('destruction in range', world.result.pct >= 0 && world.result.pct <= 1, String(world.result.pct));
check('stars 0..3', world.result.stars >= 0 && world.result.stars <= 3);
check('units moved toward base', world.units.some(u => !u.dead && (u.x > 3 || u.y > 3)));
console.log(`  raid: steps=${steps} pct=${(world.result.pct * 100).toFixed(0)}% stars=${world.result.stars} reason=${world.result.reason} loot=${world.result.gold}g/${world.result.mana}m simTime=${ms}ms`);

const armyBefore = JSON.parse(JSON.stringify(st.army));
const applied = Combat.applyBattleResult(st, world);
check('raid result applied to state', typeof applied.gold === 'number');
check('state gold changed or capped', st.res.gold >= 0);
const deployedTotal = Object.values(world.initialDeployable).reduce((a, b) => a + b, 0) - Object.values(world.deployable).reduce((a, b) => a + b, 0);
check('deployed troops were consumed', deployedTotal > 0, String(deployedTotal));
let armyAfter = 0; Object.values(st.army).forEach(v => armyAfter += v);
let armyBeforeTotal = 0; Object.values(armyBefore).forEach(v => armyBeforeTotal += v);
check('army shrank by deployed count', armyBeforeTotal - armyAfter === deployedTotal, (armyBeforeTotal - armyAfter) + ' vs ' + deployedTotal);
const again = Combat.applyBattleResult(st, world);
check('result applied only once', again === applied);

console.log('=== defense simulation ===');
st = State.create();
st.heroes.aldric = { level: 2, role: 'defend' };
st.army.swordsman = 5;
st.army.archer = 4;
st.wave = 1;
world = Combat.createDefense(st);
check('defense world has player structures', world.structures.length === st.buildings.filter(b => b.level > 0).length);
check('defense has attackers queued', world.spawnQueue.length > 0, String(world.spawnQueue.length));
check('defense garrison hero spawned', world.units.some(u => u.role === 'hero' && u.side === 'def'));
check('defense militia spawned', world.units.some(u => u.role === 'troop' && u.side === 'def'));
steps = 0;
const t1ms = Date.now();
while (!world.over && steps < 4000) { Combat.updateWorld(world, 0.1); steps++; }
console.log(`  defense: steps=${steps} pct=${(world.result.pct * 100).toFixed(0)}% win=${world.result.win} reason=${world.result.reason} simTime=${Date.now() - t1ms}ms`);
check('defense terminated', world.over);
const dres = Combat.applyBattleResult(st, world);
check('defense result applied', typeof dres.xp === 'number');
check('defense outcome recorded', st.stats.waves === 1, String(st.stats.waves));

console.log('=== surrender ===');
st = State.create();
const surWorld = Combat.createDefense(st);
const crownsBefore = st.res.crowns;
const waveBefore = st.wave;
Combat.finish(surWorld, 'surrender');
const surRes = Combat.applyBattleResult(st, surWorld);
eq('surrender gives no crowns', st.res.crowns, crownsBefore);
eq('surrender does not advance wave', st.wave, waveBefore);
check('surrender flagged', surRes.crowns === 0 && surRes.surrender === true);

console.log('=== wave scaling ===');
for (let wv = 1; wv <= 12; wv++) {
  const comp = DATA.invasionComp(wv);
  const total = Object.values(comp).reduce((a, b) => a + b, 0);
  check('wave ' + wv + ' comp size sane', total > 0 && total <= 30, JSON.stringify(comp));
}
check('interval decreases', DATA.invasionInterval(1) > DATA.invasionInterval(10));

console.log('=== save / load ===');
st.res.gold = 4321;
st.heroes.aldric = { level: 4, role: 'raid' };
const blob = JSON.parse(JSON.stringify(State.serialize(st)));
const restored = State.hydrate(blob);
eq('gold roundtrip', restored.res.gold, 4321);
eq('hero roundtrip', restored.heroes.aldric.level, 4);
eq('buildings roundtrip', restored.buildings.length, st.buildings.length);
check('new fields defaulted', typeof restored.stats.raids === 'number');
const emptyHydrate = State.hydrate({});
check('hydrate empty does not throw', !!emptyHydrate && Array.isArray(emptyHydrate.buildings));

console.log('=== offline ===');
clock += 1000 * 60 * 60 * 3;
st.lastTick = clock - 1000 * 60 * 60 * 3;
const off = State.applyOffline(st);
check('offline produced resources', off.gained.gold > 0, JSON.stringify(off.gained));
check('offline capped', off.seconds <= DATA.OFFLINE_CAP_HOURS * 3600);

console.log('=== limits ===');
st = State.create();
st.res.gold = 1e9;
let built = 0;
for (let i = 0; i < 30; i++) {
  const spots = [];
  for (let x = 0; x < DATA.GRID.w; x++) for (let y = 0; y < DATA.GRID.h; y++) {
    if (State.canPlace(st, 'wall', x, y) && State.canBuild(st, 'wall').ok) spots.push([x, y]);
  }
  if (!spots.length) break;
  if (State.place(st, 'wall', spots[0][0], spots[0][1]).ok) built++;
  clock += 1000 * 60 * 10;
  State.tick(st, 1);
}
check('wall limit respected', State.countOf(st, 'wall') <= DATA.buildingLimit('wall', 1), String(State.countOf(st, 'wall')));

console.log('\n=== SUMMARY ===');
console.log(`pass=${pass} fail=${fail}`);
if (fail) { console.log(failures.map(f => ' - ' + f).join('\n')); process.exit(1); }
