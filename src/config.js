// Game data and layout — everything tunable lives here.

export const WORLD = {
  farm: { x0: -24, x1: 24, z0: -22, z1: 22 },
  island: { x: 0, z: -49, r: 12 },
  farmBridge: { x0: -1.6, x1: 1.6, z0: -37.2, z1: -22 },
  // Neighbour farms used for multiplayer visits (max 3 remote players get one each)
  neighbours: [
    { key: 'east', label: 'East', x: 30, z: -49, path: 'a', bridge: { x0: 12, x1: 19, z0: -50.6, z1: -47.4 }, sign: 0 },
    { key: 'west', label: 'West', x: -30, z: -49, path: 'a', bridge: { x0: -19, x1: -12, z0: -50.6, z1: -47.4 }, sign: 1 },
    { key: 'north', label: 'North', x: 0, z: -79, path: 'b', bridge: { x0: -1.6, x1: 1.6, z0: -68, z1: -61 }, sign: 2 },
  ],
  neighbourHalf: 11,
};

// Capybara tiers. Capybaras mainly eat grasses + aquatic vegetation.
export const TIERS = [
  { tier: 1, name: 'Capybara',      food: 'Fresh Grass',    value: 1,     interval: 5.0, price: 7,       color: 0xb98a5a, accent: 0x7ccf52 },
  { tier: 2, name: 'Meadow Capybara', food: 'Water Lily',   value: 4,     interval: 5.5, price: 40,      color: 0xc59a68, accent: 0x8fe06a },
  { tier: 3, name: 'River Capybara',  food: 'Reeds',         value: 16,    interval: 6.0, price: 240,     color: 0xa97f55, accent: 0x5fbf6a },
  { tier: 4, name: 'Marsh Capybara',  food: 'Sedge Bundle',  value: 70,    interval: 6.5, price: 1400,    color: 0x9c7348, accent: 0x49a85f },
  { tier: 5, name: 'Golden Capybara', food: 'Golden Grass',  value: 300,   interval: 7.0, price: 8000,    color: 0xd9a94a, accent: 0xffd34d },
  { tier: 6, name: 'Lily Capybara',   food: 'Lotus Bloom',   value: 1300,  interval: 7.5, price: 48000,   color: 0xc98f7a, accent: 0xff8fc7 },
  { tier: 7, name: 'Royal Capybara',  food: 'Royal Reed',    value: 5500,  interval: 8.0, price: 280000,  color: 0xa98be0, accent: 0xb98cff },
  { tier: 8, name: 'Mythic Capybara', food: 'Mythic Bloom',  value: 24000, interval: 9.0, price: 1600000, color: 0xe9e4f5, accent: 0x8fe8ff },
];

// Capybaras bought in total (lifetime) to unlock each tier — merging does not slow it down.
export const TIER_UNLOCK = [0, 3, 10, 25, 60, 150, 350, 800];

export const tierDef = (t) => TIERS[Math.max(0, Math.min(TIERS.length - 1, t - 1))];

// ---- Farm layout (x, z on the farm platform) ----
export const SLOTS_PER_ROW = 40;
export const MAX_CAPYS = 120;
export const SLOT_X0 = -22.5;
export const SLOT_DX = 1.15;
export const ROW_A = { z: -13.9, y: 0 };
export const ROW_B = { z: -17.0, y: 0.7 };
export const ROW_C = { z: -19.0, y: 0.7 };
export const TERRACE = { x0: -24, x1: 24, z0: -20.9, z1: -15.3, y: 0.7 };

export function slotPos(i) {
  if (i < SLOTS_PER_ROW) return { x: SLOT_X0 + i * SLOT_DX, y: ROW_A.y, z: ROW_A.z };
  if (i < SLOTS_PER_ROW * 2) {
    const k = i - SLOTS_PER_ROW;
    return { x: SLOT_X0 + k * SLOT_DX, y: ROW_B.y, z: ROW_B.z };
  }
  const k = i - SLOTS_PER_ROW * 2;
  return { x: SLOT_X0 + k * SLOT_DX, y: ROW_C.y, z: ROW_C.z };
}

export const BELT = {
  feederZ: -12.2,
  feederY: 0.32,
  x0: -23.4,
  x1: 23.4,
  centralZ0: -12.2,
  centralZ1: -3.5,
  halfW: 1.0,
  speed: 3.6,
  maxItems: 90,
};

export const PILE = { x: 0, z: -1.5, r: 2.9, max: 400 };

export const POS = {
  spawn: { x: 0, z: 5.6 },
  pile: { x: PILE.x, z: PILE.z, r: PILE.r },
  merge: { x: 9.2, z: -2.6, r: 2.7 },
  upgradeTier: { x: -9.2, z: -3.0, r: 2.6 },
  barn: { x: 0, z: 8.8, r: 3.2 },
  barnBuilding: { x: 0, z: 14.2 },
  board: { x: -7.8, z: 10.2, r: 2.8 },
  autoCollect: { x: 5.8, z: 8.4, r: 2.3 },
  // Buy pads row (left to right)
  buyPads: [
    { id: 'buy1', count: 1, x: -13.4, z: 3.0, r: 2.1 },
    { id: 'buy5', count: 5, x: -8.9, z: 3.0, r: 2.1 },
    { id: 'autoloot', count: 0, x: -4.4, z: 3.0, r: 2.1, premium: 'autoLoot' },
    { id: 'buy25', count: 25, x: 4.4, z: 3.0, r: 2.1 },
    { id: 'buy100', count: 100, x: 8.9, z: 3.0, r: 2.1 },
  ],
  pond: { x: -14, z: -28.2, rx: 10, rz: 4.6 },
};

// Sell-rate upgrades (passive income into the barn)
// The barn's sell queue converts deposited food value into cash at this rate ($/s).
export const SELL_UPGRADES = [
  { rate: 1, cost: 0, label: 'Base' },
  { rate: 2, cost: 60, label: '+1 per second' },
  { rate: 4, cost: 500, label: '+2 per second' },
  { rate: 8, cost: 4000, label: '+4 per second' },
  { rate: 16, cost: 30000, label: '+8 per second' },
  { rate: 32, cost: 200000, label: '+16 per second' },
  { rate: 64, cost: 1500000, label: '+32 per second' },
];

export const RIDE_INCOME = 2; // $ per second while riding a capybara
export const FRIEND_BOOST = 0.25; // +25% per active friend
export const FRIEND_BOOST_MAX = 1.0;

// ---- Premium features (payment integration is intentionally separate) ----
export const PREMIUM = {
  autoCollect: { label: 'Auto Collect', price: '$1.99', desc: 'Automatically collects food from the conveyor pile.' },
  autoLoot: { label: 'Auto Loot', price: '$1.99', desc: 'Automatically sells food straight from the conveyor.' },
  doubleMoney: { label: '2X Money', price: '$2.99', desc: 'Permanently doubles the value of every food deposit (sell queue and Auto Loot).' },
};

export const CASH_PACKS = [
  { id: 'pack100', amount: 100, label: '$100', price: '$0.99' },
  { id: 'pack5k', amount: 5000, label: '$5.00K', price: '$4.99' },
  { id: 'pack250k', amount: 250000, label: '$250.00K', price: '$19.99' },
];

// ---- Tutorial ----
export const TUTORIAL = [
  {
    id: 'buy1', title: 'Buy your first Capybara',
    text: 'Walk to the Buy 1 Capybara pad and press E',
    target: () => [POS.buyPads[0].x, 0.4, POS.buyPads[0].z],
    done: (s) => s.owned.length >= 1,
  },
  {
    id: 'collect', title: 'Collect Capybara Food',
    text: 'Walk to the food pile at the end of the conveyor and press E',
    target: () => [PILE.x, 0.4, PILE.z],
    progress: (s) => ` (${Math.min(3, s.tutorial.collect)}/3)`,
    done: (s) => s.tutorial.collect >= 3,
  },
  {
    id: 'sell', title: 'Sell Capybara Food',
    text: 'Carry your food to the barn and press E — it joins the sell queue',
    target: () => [POS.barn.x, 0.4, POS.barn.z],
    done: (s) => s.tutorial.sold >= 1,
  },
  {
    id: 'cash', title: 'Collect Cash from the Barn',
    text: 'Wait for the queue to sell, then press E at the barn to collect the cash',
    target: () => [POS.barn.x, 0.4, POS.barn.z],
    done: (s) => s.tutorial.barnCollected >= 1,
  },
  {
    id: 'buy2', title: 'Buy a second Capybara',
    text: 'Buy another Capybara — you need two of the same tier to merge',
    target: () => [POS.buyPads[0].x, 0.4, POS.buyPads[0].z],
    done: (s) => s.owned.length >= 2,
  },
  {
    id: 'merge', title: 'Merge two Capybaras',
    text: 'Step onto the Merge pad to combine two Capybaras into a higher tier',
    target: () => [POS.merge.x, 0.4, POS.merge.z],
    done: (s) => s.tutorial.merges >= 1,
  },
  {
    id: 'ride', title: 'Ride a Capybara',
    text: 'Walk up to a Capybara and press E to hop on — riding earns $2 per second',
    target: (s) => {
      if (s.owned.length) { const p = slotPos(0); return [p.x, 1.0, p.z]; }
      return [POS.buyPads[0].x, 0.4, POS.buyPads[0].z];
    },
    done: (s) => s.tutorial.ridden,
  },
];

// ---- Player avatar colours ----
export const AVATAR_COLORS = [0x3b82f6, 0xef4444, 0x22c55e, 0xf59e0b, 0xa855f7, 0xec4899, 0x14b8a6, 0xf97316];
export const AVATAR_NAMES = ['Blue', 'Red', 'Green', 'Orange', 'Purple', 'Pink', 'Teal', 'Amber'];

// ---- helpers ----
export function fmtMoney(n) {
  const v = Math.max(0, n);
  if (v >= 1e12) return '$' + (v / 1e12).toFixed(2) + 'T';
  if (v >= 1e9) return '$' + (v / 1e9).toFixed(2) + 'B';
  if (v >= 1e6) return '$' + (v / 1e6).toFixed(2) + 'M';
  if (v >= 100000) return '$' + (v / 1000).toFixed(1) + 'K';
  if (v >= 1000) return '$' + (v / 1000).toFixed(2) + 'K';
  return '$' + Math.floor(v);
}

export const clamp = (v, a, b) => Math.max(a, Math.min(b, v));
