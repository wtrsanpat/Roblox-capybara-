import { THREE } from './three.js';
import { RoundedBoxGeometry } from 'three/addons/geometries/RoundedBoxGeometry.js';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';
import { tierDef } from './config.js';

// ---------------------------------------------------------------------------
// Shared material for all merged, vertex-coloured low-poly geometry
// ---------------------------------------------------------------------------
export const vertexMat = new THREE.MeshStandardMaterial({
  vertexColors: true,
  roughness: 0.84,
  metalness: 0.02,
});

const geoCache = new Map();
const cached = (key, make) => {
  let g = geoCache.get(key);
  if (!g) { g = make(); geoCache.set(key, g); }
  return g;
};

export const roundedBox = (w, h, d, r = 0.15, seg = 2) =>
  cached(`rb:${w},${h},${d},${r},${seg}`, () => new RoundedBoxGeometry(w, h, d, seg, Math.min(r, Math.min(w, h, d) * 0.49)));
export const sphere = (r, ws = 10, hs = 8) => cached(`sp:${r},${ws},${hs}`, () => new THREE.SphereGeometry(r, ws, hs));
export const cyl = (rt, rb, h, seg = 10) => cached(`cy:${rt},${rb},${h},${seg}`, () => new THREE.CylinderGeometry(rt, rb, h, seg));
export const cone = (r, h, seg = 8) => cached(`co:${r},${h},${seg}`, () => new THREE.ConeGeometry(r, h, seg));
export const box = (w, h, d) => cached(`bx:${w},${h},${d}`, () => new THREE.BoxGeometry(w, h, d));
export const ico = (r, det = 0) => cached(`ic:${r},${det}`, () => new THREE.IcosahedronGeometry(r, det));
export const torus = (r, t, rs = 8, ts = 20, arc = Math.PI * 2) => cached(`to:${r},${t},${rs},${ts},${arc}`, () => new THREE.TorusGeometry(r, t, rs, ts, arc));

// P = part description: { geo, color, pos:[x,y,z], rot:[x,y,z], scale:n|[sx,sy,sz], flat:bool }
export const P = (geo, color, pos, rot, scale, flat) => ({ geo, color, pos, rot, scale, flat });

export function mergeParts(parts) {
  const geos = [];
  for (const part of parts) {
    let g = part.geo.index ? part.geo.toNonIndexed() : part.geo.clone();
    if (part.pos || part.rot || part.scale !== undefined) {
      const p = part.pos ? new THREE.Vector3(...part.pos) : new THREE.Vector3();
      const q = new THREE.Quaternion().setFromEuler(new THREE.Euler(...(part.rot || [0, 0, 0])));
      const s = part.scale === undefined
        ? new THREE.Vector3(1, 1, 1)
        : (Array.isArray(part.scale) ? new THREE.Vector3(...part.scale) : new THREE.Vector3(part.scale, part.scale, part.scale));
      g.applyMatrix4(new THREE.Matrix4().compose(p, q, s));
    }
    if (part.flat) g.computeVertexNormals();
    const n = g.attributes.position.count;
    const arr = new Float32Array(n * 3);
    const c = new THREE.Color(part.color);
    for (let i = 0; i < n; i++) { arr[i * 3] = c.r; arr[i * 3 + 1] = c.g; arr[i * 3 + 2] = c.b; }
    g.setAttribute('color', new THREE.BufferAttribute(arr, 3));
    for (const name of Object.keys(g.attributes)) {
      if (name !== 'position' && name !== 'normal' && name !== 'color') g.deleteAttribute(name);
    }
    geos.push(g);
  }
  const merged = mergeGeometries(geos, false);
  for (const g of geos) g.dispose();
  if (!merged) {
    console.warn('[models] mergeGeometries failed; returning first part');
    return parts[0]?.geo?.clone() || new THREE.BufferGeometry();
  }
  return merged;
}

export function shade(color, amt) {
  const c = new THREE.Color(color);
  if (amt >= 0) c.lerp(new THREE.Color(0xffffff), amt);
  else c.lerp(new THREE.Color(0x000000), -amt);
  return c.getHex();
}

// ---------------------------------------------------------------------------
// Capybara
// ---------------------------------------------------------------------------
const capyTemplates = new Map();

function buildCapybaraTemplate(tier) {
  const def = tierDef(tier);
  const body = def.color;
  const dark = shade(body, -0.28);
  const light = shade(body, 0.16);
  const belly = shade(body, 0.30);
  const eyeCol = 0x1c140e;
  const scale = 0.78 + (tier - 1) * 0.034;

  // ---- body (local origin at the ground)
  const bodyParts = [
    P(roundedBox(1.34, 0.94, 0.9, 0.3), body, [0, 0.66, 0]),
    P(roundedBox(1.06, 0.52, 0.9, 0.24), belly, [0, 0.46, 0.04]),
    P(roundedBox(0.5, 0.3, 0.5, 0.12), shade(body, -0.1), [0, 0.9, -0.38]),
  ];
  // Lego-style studs on the back
  for (const sx of [-0.42, 0, 0.42]) {
    for (const sz of [-0.28, 0.02]) {
      bodyParts.push(P(cyl(0.065, 0.075, 0.055, 8), light, [sx, 1.15, sz]));
    }
  }
  const bodyGeo = mergeParts(bodyParts);

  // ---- head (local origin at the neck joint)
  const headParts = [
    P(roundedBox(0.64, 0.6, 0.58, 0.22), body, [0, 0.08, 0.08]),
    P(roundedBox(0.54, 0.4, 0.36, 0.17), light, [0, -0.05, 0.42]),
    P(roundedBox(0.3, 0.2, 0.16, 0.07), shade(body, -0.14), [0, 0.14, 0.36]),
    // eyes
    P(sphere(0.068, 8, 6), eyeCol, [0.2, 0.2, 0.37]),
    P(sphere(0.068, 8, 6), eyeCol, [-0.2, 0.2, 0.37]),
    P(sphere(0.024, 6, 5), 0xffffff, [0.18, 0.235, 0.43]),
    P(sphere(0.024, 6, 5), 0xffffff, [-0.22, 0.235, 0.43]),
    // nostrils
    P(sphere(0.033, 6, 5), eyeCol, [0.11, 0.0, 0.6]),
    P(sphere(0.033, 6, 5), eyeCol, [-0.11, 0.0, 0.6]),
    // ears
    P(roundedBox(0.15, 0.17, 0.1, 0.05), dark, [0.24, 0.42, -0.03]),
    P(roundedBox(0.15, 0.17, 0.1, 0.05), dark, [-0.24, 0.42, -0.03]),
    P(roundedBox(0.08, 0.1, 0.05, 0.03), light, [0.24, 0.42, 0.02]),
    P(roundedBox(0.08, 0.1, 0.05, 0.03), light, [-0.24, 0.42, 0.02]),
    // blush
    P(roundedBox(0.13, 0.075, 0.04, 0.03), 0xf08f8f, [0.3, 0.0, 0.3]),
    P(roundedBox(0.13, 0.075, 0.04, 0.03), 0xf08f8f, [-0.3, 0.0, 0.3]),
    // smile
    P(roundedBox(0.14, 0.032, 0.04, 0.015), 0x4a2c1c, [0, -0.19, 0.52]),
  ];

  // ---- tier accessories (worn on the head)
  const acc = [];
  const gold = 0xffcf3d, goldDark = 0xe0a91c;
  if (tier === 2) {
    acc.push(P(cyl(0.36, 0.38, 0.05, 14), 0x59c45a, [0.02, 0.43, 0.0], [0, 0, 0.08]));
    acc.push(P(sphere(0.07, 8, 6), 0xfff4fb, [0.12, 0.48, 0.06]));
    acc.push(P(sphere(0.03, 6, 5), 0xffd95a, [0.12, 0.54, 0.06]));
  } else if (tier === 3) {
    for (let i = 0; i < 5; i++) {
      const a = (i / 5) * Math.PI * 2;
      const x = Math.cos(a) * 0.14, z = Math.sin(a) * 0.14;
      acc.push(P(cyl(0.022, 0.03, 0.42, 6), 0xc8a35c, [x, 0.48, z], [Math.sin(a) * 0.14, 0, -Math.cos(a) * 0.14]));
      acc.push(P(sphere(0.045, 6, 5), 0x8a5a2b, [x * 1.55, 0.7, z * 1.55]));
    }
  } else if (tier === 4) {
    acc.push(P(sphere(0.075, 7, 6), 0xffd95a, [0.26, 0.56, 0.02]));
    for (let i = 0; i < 5; i++) {
      const a = (i / 5) * Math.PI * 2;
      acc.push(P(roundedBox(0.11, 0.07, 0.11, 0.035), 0xff8fc7, [0.26 + Math.cos(a) * 0.11, 0.57, 0.02 + Math.sin(a) * 0.11]));
    }
    acc.push(P(roundedBox(0.1, 0.06, 0.1, 0.03), 0x59c45a, [-0.16, 0.42, -0.12]));
  } else if (tier === 5) {
    acc.push(P(cyl(0.3, 0.33, 0.12, 12), gold, [0, 0.47, 0.0]));
    acc.push(P(cyl(0.27, 0.3, 0.02, 12), goldDark, [0, 0.545, 0.0]));
    for (let i = 0; i < 6; i++) {
      const a = (i / 6) * Math.PI * 2;
      acc.push(P(cone(0.06, 0.17, 6), gold, [Math.cos(a) * 0.26, 0.62, Math.sin(a) * 0.26]));
    }
    acc.push(P(sphere(0.055, 7, 6), 0xff4d6d, [0, 0.5, 0.31]));
  } else if (tier === 6) {
    for (let i = 0; i < 8; i++) {
      const a = (i / 8) * Math.PI * 2;
      acc.push(P(roundedBox(0.14, 0.05, 0.24, 0.03), i % 2 ? 0xffb3e0 : 0xff8fc7,
        [Math.cos(a) * 0.16, 0.5, Math.sin(a) * 0.16], [0, -a + Math.PI / 2, 0.32]));
    }
    acc.push(P(sphere(0.1, 8, 6), 0xffe066, [0, 0.52, 0]));
    acc.push(P(sphere(0.08, 7, 6), 0x6fe3c2, [-0.26, 0.48, -0.06]));
  } else if (tier === 7) {
    acc.push(P(cyl(0.31, 0.34, 0.16, 12), gold, [0, 0.48, 0.0]));
    for (let i = 0; i < 5; i++) {
      const a = (i / 5) * Math.PI * 2;
      acc.push(P(cone(0.07, 0.24, 6), gold, [Math.cos(a) * 0.26, 0.66, Math.sin(a) * 0.26]));
      acc.push(P(sphere(0.045, 6, 5), 0xb98cff, [Math.cos(a) * 0.26, 0.79, Math.sin(a) * 0.26]));
    }
    acc.push(P(sphere(0.08, 8, 6), 0xb98cff, [0, 0.5, 0.32]));
    acc.push(P(roundedBox(0.2, 0.1, 0.06, 0.03), 0x7a4bff, [-0.3, 0.05, 0.28]));
  } else if (tier === 8) {
    acc.push(P(torus(0.32, 0.05, 8, 22), 0x8fe8ff, [0, 0.78, 0.0], [Math.PI / 2, 0, 0]));
    acc.push(P(sphere(0.09, 8, 6), 0xffffff, [-0.26, 0.5, -0.1]));
    acc.push(P(sphere(0.09, 8, 6), 0xffffff, [0.26, 0.5, -0.1]));
    for (let i = 0; i < 4; i++) {
      const a = (i / 4) * Math.PI * 2 + 0.4;
      acc.push(P(cone(0.055, 0.16, 6), 0xfff0a8, [Math.cos(a) * 0.2, 0.56, Math.sin(a) * 0.2]));
    }
  }

  const headGeo = mergeParts([...headParts, ...acc]);

  // ---- leg (pivot at the top)
  const legParts = [
    P(roundedBox(0.27, 0.46, 0.3, 0.12), shade(body, -0.1), [0, -0.23, 0]),
    P(roundedBox(0.3, 0.14, 0.36, 0.08), dark, [0, -0.39, 0.03]),
  ];
  const legGeo = mergeParts(legParts);

  return { bodyGeo, headGeo, legGeo, scale, def };
}

function capyTemplate(tier) {
  let t = capyTemplates.get(tier);
  if (!t) { t = buildCapybaraTemplate(tier); capyTemplates.set(tier, t); }
  return t;
}

export function createCapybara(tier, opts = {}) {
  const tpl = capyTemplate(tier);
  const root = new THREE.Group();
  const bodyGroup = new THREE.Group();
  root.add(bodyGroup);

  const bodyMesh = new THREE.Mesh(tpl.bodyGeo, vertexMat);
  bodyMesh.castShadow = true;
  bodyGroup.add(bodyMesh);

  const head = new THREE.Group();
  head.position.set(0, 1.0, 0.5);
  bodyGroup.add(head);
  const headMesh = new THREE.Mesh(tpl.headGeo, vertexMat);
  headMesh.castShadow = true;
  head.add(headMesh);

  const legs = [];
  const legPositions = [[0.4, 0.46, 0.27], [-0.4, 0.46, 0.27], [0.4, 0.46, -0.28], [-0.4, 0.46, -0.28]];
  for (const [x, y, z] of legPositions) {
    const leg = new THREE.Mesh(tpl.legGeo, vertexMat);
    leg.position.set(x, y, z);
    leg.castShadow = true;
    bodyGroup.add(leg);
    legs.push(leg);
  }

  root.scale.setScalar(tpl.scale);

  let aura = null;
  if (tier >= 5) {
    const auraMat = new THREE.MeshBasicMaterial({
      color: tpl.def.accent, transparent: true, opacity: 0.55, depthWrite: false, fog: false,
    });
    aura = new THREE.Mesh(torus(0.78, 0.06, 6, 26), auraMat);
    aura.rotation.x = Math.PI / 2;
    aura.position.y = 0.05;
    root.add(aura);
  }

  const obj = {
    root, bodyGroup, head, legs, aura, tier, def: tpl.def,
    phase: Math.random() * Math.PI * 2,
    eat: 0, baseY: 0,
    setTier(newTier) { // cheap re-skin in place
      const nt = capyTemplate(newTier);
      bodyMesh.geometry = nt.bodyGeo;
      headMesh.geometry = nt.headGeo;
      for (const leg of legs) leg.geometry = nt.legGeo;
      root.scale.setScalar(nt.scale);
      obj.tier = newTier;
      obj.def = nt.def;
    },
  };
  return obj;
}

export function animateCapybara(obj, dt, time, o = {}) {
  const { moving = false, eating = false, swim = false } = o;
  const ph = obj.phase;
  const r = obj.root;
  if (swim) {
    r.position.y = obj.baseY + Math.sin(time * 1.5 + ph) * 0.07;
    obj.bodyGroup.rotation.z = Math.sin(time * 1.1 + ph) * 0.06;
    obj.bodyGroup.rotation.x = Math.sin(time * 0.9 + ph * 2) * 0.03;
  } else {
    r.position.y = obj.baseY;
    obj.bodyGroup.rotation.z = 0;
    obj.bodyGroup.rotation.x = 0;
    obj.bodyGroup.position.y = Math.sin(time * 2 + ph) * 0.018;
  }
  if (moving) {
    for (let i = 0; i < 4; i++) {
      const off = (i === 0 || i === 3) ? 0 : Math.PI;
      obj.legs[i].rotation.x = Math.sin(time * 11 + ph + off) * 0.6;
    }
    obj.bodyGroup.position.y += Math.abs(Math.sin(time * 11 + ph)) * 0.045;
  } else {
    for (const leg of obj.legs) leg.rotation.x *= Math.max(0, 1 - dt * 10);
  }
  if (eating) {
    obj.head.rotation.x = 0.55 + Math.sin(time * 20) * 0.14;
    obj.head.rotation.z = Math.sin(time * 10) * 0.06;
  } else {
    obj.head.rotation.x = Math.sin(time * 1.6 + ph) * 0.06;
    obj.head.rotation.z = Math.sin(time * 1.1 + ph) * 0.03;
  }
  if (obj.aura) obj.aura.rotation.z += dt * 1.2;
}

// ---------------------------------------------------------------------------
// Player avatar (blocky low-poly farmer with a red cap)
// ---------------------------------------------------------------------------
export function createAvatar(colorIdx) {
  const shirt = [0x3b82f6, 0xef4444, 0x22c55e, 0xf59e0b, 0xa855f7, 0xec4899, 0x14b8a6, 0xf97316][colorIdx % 8] || 0x3b82f6;
  const red = 0xe23b3b;
  const skin = 0xf1c27d;
  const pants = 0x394a7a;
  const dark = 0x201812;

  const upperGeo = mergeParts([
    P(roundedBox(0.74, 0.8, 0.42, 0.1), shirt, [0, 1.18, 0]),
    P(roundedBox(0.78, 0.1, 0.44, 0.05), shade(shirt, -0.25), [0, 0.8, 0]),
    P(roundedBox(0.56, 0.54, 0.52, 0.14), skin, [0, 1.86, 0]),
    // cap
    P(cyl(0.3, 0.32, 0.18, 12), red, [0, 2.16, 0]),
    P(roundedBox(0.6, 0.07, 0.44, 0.04), red, [0, 2.08, 0.26]),
    // face
    P(sphere(0.048, 6, 5), dark, [0.13, 1.9, 0.28]),
    P(sphere(0.048, 6, 5), dark, [-0.13, 1.9, 0.28]),
    P(roundedBox(0.16, 0.035, 0.04, 0.02), dark, [0, 1.76, 0.29]),
    P(roundedBox(0.5, 0.34, 0.08, 0.04), 0x27467e, [0, 1.2, 0.21]),
  ]);

  const armGeo = mergeParts([
    P(roundedBox(0.26, 0.72, 0.3, 0.1), shirt, [0, -0.32, 0]),
    P(roundedBox(0.24, 0.18, 0.28, 0.08), skin, [0, -0.72, 0]),
  ]);
  const legGeo = mergeParts([
    P(roundedBox(0.34, 0.7, 0.36, 0.1), pants, [0, -0.33, 0]),
    P(roundedBox(0.36, 0.16, 0.46, 0.07), dark, [0, -0.72, 0.04]),
  ]);

  const root = new THREE.Group();
  const upper = new THREE.Mesh(upperGeo, vertexMat);
  upper.castShadow = true;
  root.add(upper);

  const mk = (geo, x, y, z) => {
    const m = new THREE.Mesh(geo, vertexMat);
    m.position.set(x, y, z);
    m.castShadow = true;
    root.add(m);
    return m;
  };
  const armL = mk(armGeo, -0.52, 1.54, 0);
  const armR = mk(armGeo, 0.52, 1.54, 0);
  const legL = mk(legGeo, -0.2, 0.8, 0);
  const legR = mk(legGeo, 0.2, 0.8, 0);

  return { root, upper, armL, armR, legL, legR, phase: Math.random() * 6.28 };
}

export function animateAvatar(av, dt, time, moving, riding = false) {
  if (riding) {
    av.armL.rotation.x = -0.9; av.armR.rotation.x = -0.9;
    av.legL.rotation.x = -1.15; av.legR.rotation.x = -1.15;
    av.armL.rotation.z = 0.25; av.armR.rotation.z = -0.25;
    av.upper.position.y = Math.sin(time * 9) * 0.02;
    return;
  }
  av.armL.rotation.z = 0; av.armR.rotation.z = 0;
  if (moving) {
    const s = Math.sin(time * 11 + av.phase);
    av.armL.rotation.x = s * 0.75;
    av.armR.rotation.x = -s * 0.75;
    av.legL.rotation.x = -s * 0.7;
    av.legR.rotation.x = s * 0.7;
    av.upper.position.y = Math.abs(Math.sin(time * 11 + av.phase)) * 0.045;
  } else {
    const k = Math.max(0, 1 - dt * 10);
    av.armL.rotation.x *= k; av.armR.rotation.x *= k;
    av.legL.rotation.x *= k; av.legR.rotation.x *= k;
    av.upper.position.y = Math.sin(time * 2 + av.phase) * 0.012;
  }
}

// ---------------------------------------------------------------------------
// Capybara food items (replaces carrots)
// ---------------------------------------------------------------------------
const foodGeos = new Map();

export function foodGeometry(tier) {
  let g = foodGeos.get(tier);
  if (g) return g;
  const def = tierDef(tier);
  const c = def.accent;
  const base = 0x8a5a2b;
  const parts = [];
  if (tier === 1) {
    for (let i = 0; i < 5; i++) {
      const a = (i / 5) * Math.PI * 2;
      parts.push(P(cone(0.075, 0.44, 5), i % 2 ? 0x62c94b : 0x4bb03c, [Math.cos(a) * 0.08, 0.22, Math.sin(a) * 0.08], [Math.sin(a) * 0.35, 0, -Math.cos(a) * 0.35]));
    }
    parts.push(P(cyl(0.11, 0.13, 0.08, 8), base, [0, 0.04, 0]));
  } else if (tier === 2) {
    parts.push(P(cyl(0.34, 0.34, 0.05, 12), 0x4fbf58, [0, 0.04, 0]));
    for (let i = 0; i < 6; i++) {
      const a = (i / 6) * Math.PI * 2;
      parts.push(P(roundedBox(0.12, 0.08, 0.22, 0.04), 0xfff4fb, [Math.cos(a) * 0.09, 0.14, Math.sin(a) * 0.09], [0.5, -a, 0]));
    }
    parts.push(P(sphere(0.08, 8, 6), 0xffe066, [0, 0.16, 0]));
  } else if (tier === 3) {
    for (let i = 0; i < 4; i++) {
      const a = (i / 4) * Math.PI * 2 + 0.5;
      const x = Math.cos(a) * 0.07, z = Math.sin(a) * 0.07;
      parts.push(P(cyl(0.035, 0.045, 0.62, 6), 0xc8a35c, [x, 0.33, z], [Math.sin(a) * 0.1, 0, -Math.cos(a) * 0.1]));
      parts.push(P(cyl(0.05, 0.06, 0.2, 6), 0x8a5a2b, [x * 1.5, 0.72, z * 1.5]));
    }
  } else if (tier === 4) {
    for (let i = 0; i < 6; i++) {
      const a = (i / 6) * Math.PI * 2;
      parts.push(P(cone(0.075, 0.5, 5), i % 2 ? 0x3f9b4b : 0x2f7d3c, [Math.cos(a) * 0.1, 0.26, Math.sin(a) * 0.1], [Math.sin(a) * 0.4, 0, -Math.cos(a) * 0.4]));
    }
    parts.push(P(cyl(0.14, 0.17, 0.1, 8), base, [0, 0.05, 0]));
  } else if (tier === 5) {
    for (let i = 0; i < 6; i++) {
      const a = (i / 6) * Math.PI * 2;
      parts.push(P(cone(0.07, 0.55, 5), i % 2 ? 0xffd94a : 0xffb300, [Math.cos(a) * 0.09, 0.29, Math.sin(a) * 0.09], [Math.sin(a) * 0.35, 0, -Math.cos(a) * 0.35]));
    }
    parts.push(P(cyl(0.13, 0.16, 0.09, 8), 0xe0a91c, [0, 0.05, 0]));
    parts.push(P(sphere(0.07, 7, 6), 0xfff3b0, [0, 0.5, 0]));
  } else if (tier === 6) {
    for (let i = 0; i < 7; i++) {
      const a = (i / 7) * Math.PI * 2;
      parts.push(P(roundedBox(0.13, 0.07, 0.3, 0.035), i % 2 ? 0xffb3e0 : 0xff7fc0, [Math.cos(a) * 0.12, 0.22, Math.sin(a) * 0.12], [0.55, -a + Math.PI / 2, 0]));
    }
    parts.push(P(sphere(0.11, 8, 6), 0xffe066, [0, 0.2, 0]));
    parts.push(P(cyl(0.24, 0.26, 0.05, 12), 0x4fbf58, [0, 0.04, 0]));
  } else if (tier === 7) {
    for (let i = 0; i < 5; i++) {
      const a = (i / 5) * Math.PI * 2;
      const x = Math.cos(a) * 0.09, z = Math.sin(a) * 0.09;
      parts.push(P(cyl(0.04, 0.05, 0.68, 6), 0x9a6fe0, [x, 0.36, z], [Math.sin(a) * 0.12, 0, -Math.cos(a) * 0.12]));
      parts.push(P(cone(0.07, 0.2, 6), 0xffcf3d, [x * 1.35, 0.78, z * 1.35]));
    }
    parts.push(P(torus(0.24, 0.035, 6, 16), 0xb98cff, [0, 0.04, 0], [Math.PI / 2, 0, 0]));
  } else {
    for (let i = 0; i < 8; i++) {
      const a = (i / 8) * Math.PI * 2;
      parts.push(P(roundedBox(0.13, 0.07, 0.32, 0.035), i % 2 ? 0xffffff : 0xa8ecff, [Math.cos(a) * 0.12, 0.24, Math.sin(a) * 0.12], [0.5, -a + Math.PI / 2, 0]));
    }
    parts.push(P(sphere(0.12, 8, 6), 0x8fe8ff, [0, 0.22, 0]));
    parts.push(P(torus(0.3, 0.03, 6, 18), 0x8fe8ff, [0, 0.52, 0], [Math.PI / 2, 0, 0]));
    parts.push(P(cyl(0.2, 0.22, 0.05, 12), 0x4fbf58, [0, 0.04, 0]));
  }
  g = mergeParts(parts);
  foodGeos.set(tier, g);
  return g;
}

export function createFood(tier) {
  const m = new THREE.Mesh(foodGeometry(tier), vertexMat);
  m.castShadow = false;
  m.scale.setScalar(0.72);
  return m;
}

// ---------------------------------------------------------------------------
// Environment props
// ---------------------------------------------------------------------------
const propCache = new Map();
const cachedProp = (key, make) => {
  let g = propCache.get(key);
  if (!g) { g = make(); propCache.set(key, g); }
  return g;
};

export function treeGeometry(kind = 0) {
  return cachedProp('tree' + kind, () => {
    const parts = [];
    const trunk = 0x8a5a36;
    const greens = [[0x5fbf4b, 0x4aa83f, 0x79d35d], [0x4fae5a, 0x3f9550, 0x67c46b], [0x8dcf4a, 0x74b83c, 0xa4e05e]][kind % 3];
    parts.push(P(cyl(0.45, 0.62, 3.4, 8), trunk, [0, 1.7, 0]));
    parts.push(P(ico(2.1, 0), greens[0], [0, 4.6, 0], [0.2, 0.5, 0], [1.25, 0.95, 1.2], true));
    parts.push(P(ico(1.55, 0), greens[1], [1.3, 3.9, 0.6], [0.6, 1.1, 0], undefined, true));
    parts.push(P(ico(1.4, 0), greens[2], [-1.2, 4.15, -0.7], [1.1, 0.2, 0.3], undefined, true));
    parts.push(P(ico(1.25, 0), greens[2], [0.2, 5.9, -0.3], [0.3, 0.9, 0.6], undefined, true));
    return mergeParts(parts);
  });
}

export function bushGeometry() {
  return cachedProp('bush', () => mergeParts([
    P(ico(0.75, 0), 0x4fae4f, [0, 0.55, 0], [0.2, 0.4, 0], [1.2, 0.9, 1.1], true),
    P(ico(0.55, 0), 0x67c45e, [0.55, 0.42, 0.2], [0.5, 1.2, 0.2], undefined, true),
    P(ico(0.5, 0), 0x3f9a48, [-0.5, 0.4, -0.25], [0.8, 0.3, 0.5], undefined, true),
  ]));
}

export function flowerGeometry(color = 0xff8fc7) {
  return mergeParts([
    P(cyl(0.02, 0.025, 0.34, 5), 0x4fae4f, [0, 0.17, 0]),
    P(sphere(0.075, 7, 6), color, [0, 0.36, 0]),
    P(sphere(0.035, 6, 5), 0xffe066, [0, 0.41, 0]),
  ]);
}

export function lilyPadGeometry() {
  return cachedProp('lily', () => mergeParts([
    P(cyl(0.55, 0.55, 0.05, 12), 0x4fbf58, [0, 0.03, 0]),
    P(roundedBox(0.16, 0.05, 0.34, 0.02), 0x3da84a, [0.25, 0.06, 0.1], [0, 0.5, 0]),
    P(sphere(0.12, 8, 6), 0xfff0fa, [-0.1, 0.12, -0.08], undefined, [1, 0.7, 1]),
    P(sphere(0.05, 6, 5), 0xffe066, [-0.1, 0.17, -0.08]),
  ]));
}

export function reedGeometry() {
  return cachedProp('reed', () => {
    const parts = [];
    for (let i = 0; i < 5; i++) {
      const a = i * 1.3;
      const x = Math.cos(a) * 0.28, z = Math.sin(a) * 0.28;
      const h = 2.2 + (i % 3) * 0.5;
      parts.push(P(cyl(0.04, 0.06, h, 5), 0x6aa84f, [x, h / 2, z], [Math.sin(a) * 0.12, 0, -Math.cos(a) * 0.12]));
      if (i % 2 === 0) parts.push(P(cyl(0.075, 0.075, 0.34, 6), 0x7a4a22, [x * 1.2, h + 0.1, z * 1.2]));
    }
    return mergeParts(parts);
  });
}

export function barnGeometry() {
  return cachedProp('barn', () => {
    const wood = 0xb9773f, woodDark = 0x8f5a2c, roof = 0xd8443c, roofDark = 0xb2332c, trim = 0xf4e3c1;
    const parts = [];
    // body
    parts.push(P(box(7.2, 4.2, 6.4), wood, [0, 2.1, 0]));
    // plank detail lines
    for (let i = 0; i < 5; i++) parts.push(P(box(0.14, 4.2, 6.5), woodDark, [-2.8 + i * 1.4, 2.1, 0]));
    // gable roof (two slabs)
    parts.push(P(box(4.4, 0.5, 7.0), roof, [-1.85, 5.3, 0], [0, 0, 0.78]));
    parts.push(P(box(4.4, 0.5, 7.0), roof, [1.85, 5.3, 0], [0, 0, -0.78]));
    // gable front/back triangles approximated by stepped boxes
    parts.push(P(box(2.2, 1.4, 0.4), woodDark, [0, 4.8, 3.2]));
    parts.push(P(box(3.6, 1.0, 0.4), woodDark, [0, 4.35, 3.2]));
    parts.push(P(box(2.2, 1.4, 0.4), woodDark, [0, 4.8, -3.2]));
    parts.push(P(box(3.6, 1.0, 0.4), woodDark, [0, 4.35, -3.2]));
    // door frame
    parts.push(P(box(3.1, 3.5, 0.3), woodDark, [0, 1.75, 3.25]));
    parts.push(P(box(2.5, 3.2, 0.2), 0x4b2e18, [0, 1.6, 3.38]));
    parts.push(P(box(0.16, 3.2, 0.24), trim, [0, 1.6, 3.42]));
    // hay pile inside the doorway
    parts.push(P(roundedBox(1.9, 1.1, 1.0, 0.2), 0xf2c14e, [0, 0.6, 2.9]));
    parts.push(P(roundedBox(1.1, 0.6, 0.8, 0.15), 0xffd95a, [0.7, 1.2, 2.8], [0, 0, 0.4]));
    // side windows
    parts.push(P(box(1.4, 1.2, 0.2), 0x2b1a10, [-3.62, 2.9, 0.8]));
    parts.push(P(box(1.4, 1.2, 0.2), 0x2b1a10, [3.62, 2.9, 0.8]));
    parts.push(P(box(1.6, 0.16, 0.24), trim, [-3.62, 2.9, 0.8]));
    parts.push(P(box(1.6, 0.16, 0.24), trim, [3.62, 2.9, 0.8]));
    // lantern posts either side of the door
    for (const x of [-2.1, 2.1]) {
      parts.push(P(box(0.22, 2.2, 0.22), woodDark, [x, 1.1, 3.65]));
      parts.push(P(box(0.5, 0.6, 0.5), 0x2b1a10, [x, 2.5, 3.7]));
      parts.push(P(box(0.4, 0.45, 0.4), 0xffe08a, [x, 2.46, 3.72]));
      parts.push(P(cone(0.42, 0.3, 4), roof, [x, 2.95, 3.7]));
    }
    // sign board above the door: "capybara food -> barn" icon plate
    parts.push(P(box(3.0, 1.2, 0.18), trim, [0, 4.6, 3.45]));
    parts.push(P(box(3.0, 0.14, 0.22), woodDark, [0, 5.2, 3.45]));
    parts.push(P(roundedBox(0.8, 0.7, 0.1, 0.12), 0xa87643, [-0.6, 4.55, 3.56]));
    parts.push(P(roundedBox(0.34, 0.3, 0.12, 0.08), 0xc79a62, [-0.42, 4.5, 3.62]));
    parts.push(P(sphere(0.05, 6, 5), 0x2a1b12, [-0.48, 4.58, 3.68]));
    parts.push(P(sphere(0.05, 6, 5), 0x2a1b12, [-0.36, 4.58, 3.68]));
    parts.push(P(cone(0.16, 0.42, 5), 0x59c45a, [0.55, 4.55, 3.56], [0, 0, 0.6]));
    return mergeParts(parts);
  });
}

export function windmillTowerGeometry() {
  return cachedProp('windmillTower', () => {
    const wall = 0xf4e6cf, roof = 0xd8443c, wood = 0xb9773f;
    return mergeParts([
      P(cyl(2.0, 2.9, 7.5, 10), wall, [0, 3.75, 0]),
      P(cyl(2.15, 2.15, 0.5, 10), wood, [0, 7.3, 0]),
      P(cone(2.6, 2.6, 10), roof, [0, 8.8, 0]),
      P(box(1.1, 2.0, 0.2), 0x5a3a20, [0, 1.2, 2.78]),
      P(box(0.7, 41.0 * 0 + 0.7, 0.22), 0x2b1a10, [0, 4.6, 2.62]),
    ]);
  });
}

export function windmillBladesGeometry() {
  return cachedProp('windmillBlades', () => {
    const wood = 0xb9773f, sail = 0xfaf0dc;
    const parts = [P(cyl(0.3, 0.34, 0.5, 8), 0x8f5a2c, [0, 0, 0], [Math.PI / 2, 0, 0])];
    for (let i = 0; i < 4; i++) {
      const a = i * Math.PI / 2;
      const dx = Math.cos(a), dy = Math.sin(a);
      parts.push(P(box(0.24, 3.6, 0.16), wood, [dx * 1.8, dy * 1.8, 0], [0, 0, a]));
      parts.push(P(box(0.7, 2.5, 0.08), sail, [dx * 2.4 + -dy * 0.35, dy * 2.4 + dx * 0.35, 0], [0, 0, a]));
    }
    return mergeParts(parts);
  });
}

export function hutGeometry() {
  return cachedProp('hut', () => {
    const post = 0x8a5c36, roof = 0xd9b36a, wall = 0xc99b5e;
    const parts = [];
    for (const x of [-1.5, 1.5]) for (const z of [-1.3, 1.3]) {
      parts.push(P(box(0.24, 2.2, 0.24), post, [x, 1.1, z]));
    }
    parts.push(P(box(3.4, 0.24, 3.0), post, [0, 2.2, 0]));
    parts.push(P(cone(2.9, 1.7, 4), roof, [0, 3.15, 0], [0, Math.PI / 4, 0]));
    parts.push(P(roundedBox(1.6, 1.0, 0.8, 0.15), 0xf2c14e, [0.55, 0.5, 0.2]));
    parts.push(P(roundedBox(1.4, 0.8, 1.0, 0.15), 0xd4a840, [-0.7, 0.4, 0.5]));
    return mergeParts(parts);
  });
}

export function fenceRailsGeometry(segments) {
  // segments: [{x, z, w, d}] rails along x or z; posts built separately as instanced
  const parts = [];
  for (const s of segments) {
    if (s.w >= s.d) {
      parts.push(P(box(s.w, 0.16, 0.12), 0x9a6a3c, [s.x, 0.85, s.z]));
      parts.push(P(box(s.w, 0.16, 0.12), 0x8a5c34, [s.x, 0.45, s.z]));
    } else {
      parts.push(P(box(0.12, 0.16, s.d), 0x9a6a3c, [s.x, 0.85, s.z]));
      parts.push(P(box(0.12, 0.16, s.d), 0x8a5c34, [s.x, 0.45, s.z]));
    }
  }
  return mergeParts(parts);
}

export function signBoardGeometry() {
  return cachedProp('signBoard', () => {
    const wood = 0x8a5c34, paper = 0xf4e3c1;
    return mergeParts([
      P(box(0.3, 3.2, 0.3), wood, [-2.2, 1.6, 0]),
      P(box(0.3, 3.2, 0.3), wood, [2.2, 1.6, 0]),
      P(box(5.2, 3.0, 0.3), wood, [0, 2.9, 0]),
      P(box(4.6, 2.4, 0.1), paper, [0, 2.9, 0.2]),
      P(box(5.4, 0.3, 0.5), wood, [0, 4.5, 0]),
    ]);
  });
}

export function padGeometry(color = 0xf2a03c, premium = false) {
  return mergeParts([
    P(roundedBox(3.2, 0.2, 3.2, 0.08), 0x6b4a2f, [0, 0.1, 0]),
    P(roundedBox(2.7, 0.14, 2.7, 0.07), premium ? 0xffd94a : color, [0, 0.22, 0]),
    P(roundedBox(2.2, 0.1, 2.2, 0.05), premium ? 0xffeaa0 : shade(color, 0.25), [0, 0.3, 0]),
  ]);
}

export function mergePadGeometry() {
  return cachedProp('mergePad', () => {
    const stone = 0x6f7480, stoneDark = 0x555a66, stoneLight = 0x8a90a0;
    const parts = [
      P(roundedBox(5.2, 0.24, 5.2, 0.1), stoneDark, [0, 0.12, 0]),
      P(roundedBox(4.4, 0.14, 4.4, 0.08), stone, [0, 0.28, 0]),
      // curved capybara face "U" like the horseshoe structure in the original
      P(torus(1.45, 0.34, 8, 26, Math.PI * 1.35), stoneLight, [0, 0.42, 0.25], [Math.PI / 2, 0, 0.6]),
      // capybara face plate in the centre
      P(roundedBox(1.9, 1.6, 0.3, 0.4), 0xb98a5a, [0, 0.46, -0.35]),
      P(roundedBox(1.0, 0.7, 0.26, 0.25), 0xd0a06c, [0, 0.34, 0.02]),
      P(sphere(0.14, 7, 6), 0x2a1b12, [0.44, 0.72, -0.16]),
      P(sphere(0.14, 7, 6), 0x2a1b12, [-0.44, 0.72, -0.16]),
      P(roundedBox(0.4, 0.4, 0.24, 0.1), 0x8a5c34, [0.62, 1.42, -0.3]),
      P(roundedBox(0.4, 0.4, 0.24, 0.1), 0x8a5c34, [-0.62, 1.42, -0.3]),
      P(sphere(0.09, 6, 5), 0x2a1b12, [0.2, 0.4, 0.16]),
      P(sphere(0.09, 6, 5), 0x2a1b12, [-0.2, 0.4, 0.16]),
      P(roundedBox(0.5, 0.08, 0.2, 0.04), 0x5a3a20, [0, 0.28, 0.12]),
    ];
    return mergeParts(parts);
  });
}

export function upgradePadGeometry() {
  return cachedProp('upgradePad', () => {
    const parts = [
      P(roundedBox(3.8, 0.22, 3.8, 0.08), 0x6b4a2f, [0, 0.11, 0]),
      P(roundedBox(3.3, 0.14, 3.3, 0.07), 0x4fb3f0, [0, 0.24, 0]),
      P(roundedBox(2.7, 0.1, 2.7, 0.05), 0x9fdcff, [0, 0.32, 0]),
      // arrow
      P(box(0.6, 0.2, 1.2), 0xffffff, [0, 0.4, 0.45]),
      P(cone(0.75, 1.0, 4), 0xffffff, [0, 0.4, -0.5], [-Math.PI / 2, 0, Math.PI / 4]),
      // little capybara statue
      P(roundedBox(0.8, 0.62, 0.7, 0.2), 0xb98a5a, [-1.05, 0.62, -1.0]),
      P(roundedBox(0.5, 0.45, 0.42, 0.15), 0xc99b62, [-1.05, 0.92, -0.72]),
      P(sphere(0.06, 6, 5), 0x2a1b12, [-0.9, 0.96, -0.52]),
      P(sphere(0.06, 6, 5), 0x2a1b12, [-1.2, 0.96, -0.52]),
      P(cone(0.28, 0.42, 5), 0xffd94a, [-1.05, 1.42, -1.0]),
      P(sphere(0.2, 7, 6), 0xffd94a, [-1.05, 1.66, -1.0]),
    ];
    return mergeParts(parts);
  });
}

export function pileGeometry() {
  return cachedProp('pile', () => {
    const parts = [
      P(roundedBox(4.4, 0.2, 4.4, 0.08), 0x6b4a2f, [0, 0.1, 0]),
      P(roundedBox(3.8, 0.14, 3.8, 0.07), 0x9fe06a, [0, 0.22, 0]),
      P(roundedBox(3.1, 0.1, 3.1, 0.05), 0x8ed85a, [0, 0.3, 0]),
      P(torus(1.8, 0.08, 6, 24), 0x63c744, [0, 0.34, 0], [Math.PI / 2, 0, 0]),
    ];
    return mergeParts(parts);
  });
}

export function bridgeGeometry(length, width = 3.2) {
  const key = `bridge:${length.toFixed(1)}:${width}`;
  return cachedProp(key, () => {
    const wood = 0xa9764a, woodDark = 0x865a34, post = 0x7a4f2c;
    const parts = [];
    const planks = Math.max(2, Math.round(length / 0.9));
    for (let i = 0; i < planks; i++) {
      const z = -length / 2 + (i + 0.5) * (length / planks);
      parts.push(P(box(width, 0.22, length / planks - 0.08), i % 2 ? wood : woodDark, [0, 0, z]));
    }
    // side beams + posts + rails
    for (const x of [-width / 2, width / 2]) {
      parts.push(P(box(0.22, 0.26, length), post, [x, -0.1, 0]));
      const n = Math.max(2, Math.round(length / 3.2));
      for (let i = 0; i <= n; i++) {
        const z = -length / 2 + (i / n) * length;
        parts.push(P(box(0.26, 1.3, 0.26), post, [x, 0.55, z]));
      }
      parts.push(P(box(0.16, 0.16, length), wood, [x, 1.05, 0]));
      parts.push(P(box(0.12, 0.12, length), woodDark, [x, 0.65, 0]));
    }
    return mergeParts(parts);
  });
}

export function rockGeometry() {
  return cachedProp('rock', () => mergeParts([
    P(ico(0.9, 0), 0x9aa0a8, [0, 0.5, 0], [0.3, 0.6, 0.2], [1.2, 0.8, 1.0], true),
    P(ico(0.6, 0), 0xb3b9c0, [0.7, 0.35, 0.3], [0.7, 0.1, 0.5], undefined, true),
  ]));
}

export function padLabelMesh() {
  // Small floating arrow used for the tutorial path.
  return cachedProp('arrow', () => {
    const shape = new THREE.Shape();
    shape.moveTo(-0.34, -0.34);
    shape.lineTo(0, 0.05);
    shape.lineTo(0.34, -0.34);
    shape.lineTo(0.34, 0.02);
    shape.lineTo(0, 0.42);
    shape.lineTo(-0.34, 0.02);
    shape.closePath();
    return new THREE.ShapeGeometry(shape);
  });
}

export function cloudGeometry(seed = 0) {
  return cachedProp('cloud' + seed, () => {
    const parts = [];
    const rng = (i) => Math.abs(Math.sin(seed * 12.9898 + i * 78.233)) ;
    for (let i = 0; i < 5; i++) {
      const x = (i - 2) * 2.6 + rng(i) * 1.4;
      const r = 2.4 + rng(i + 3) * 1.8;
      parts.push(P(ico(r, 1), 0xffffff, [x, rng(i + 6) * 1.2, rng(i + 9) * 2.4], [rng(i) * 2, rng(i + 1) * 3, 0], [1.3, 0.7, 1.1], true));
    }
    return mergeParts(parts);
  });
}
