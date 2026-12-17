import { THREE } from './three.js';
import {
  WORLD, POS, TERRACE, BELT, PILE, AVATAR_COLORS,
} from './config.js';
import {
  vertexMat, P, mergeParts, roundedBox, box, cyl, cone, ico, sphere, torus,
  treeGeometry, bushGeometry, flowerGeometry, lilyPadGeometry, reedGeometry,
  barnGeometry, windmillTowerGeometry, windmillBladesGeometry, hutGeometry,
  fenceRailsGeometry, signBoardGeometry, padGeometry, mergePadGeometry,
  upgradePadGeometry, pileGeometry, bridgeGeometry, rockGeometry,
  cloudGeometry, createCapybara, animateCapybara, shade,
} from './models.js';

export function buildWorld(scene) {
  const world = {
    pads: {},
    labels: [],
    water: null,
    pondSwimmers: [],
    clouds: [],
    blades: null,
    update: () => {},
  };

  // -------------------------------------------------------------------------
  // Water (ocean + pond) — shared animated low-poly plane
  // -------------------------------------------------------------------------
  const waterGeo = new THREE.PlaneGeometry(620, 620, 96, 96);
  waterGeo.rotateX(-Math.PI / 2);
  const waterBase = Float32Array.from(waterGeo.attributes.position.array);
  const waterMat = new THREE.MeshStandardMaterial({
    color: 0x3fa9e6, roughness: 0.22, metalness: 0.12, flatShading: true,
    transparent: true, opacity: 0.94,
  });
  const ocean = new THREE.Mesh(waterGeo, waterMat);
  ocean.position.set(0, -1.15, -40);
  ocean.receiveShadow = false;
  scene.add(ocean);
  world.water = waterGeo;

  // -------------------------------------------------------------------------
  // Sky: clouds + rainbow
  // -------------------------------------------------------------------------
  const cloudMat = vertexMat;
  const cloudSpots = [
    [-120, 52, -150, 1.5], [-40, 64, -210, 2.1], [60, 46, -160, 1.4], [140, 60, -90, 1.9],
    [-160, 42, 10, 1.3], [110, 58, 60, 1.7], [-60, 70, 120, 2.0], [30, 48, 150, 1.2],
    [-10, 56, -120, 1.1], [170, 54, -200, 2.2], [-180, 62, -110, 1.8],
  ];
  cloudSpots.forEach(([x, y, z, s], i) => {
    const m = new THREE.Mesh(cloudGeometry(i % 5), cloudMat);
    m.position.set(x, y, z);
    m.scale.setScalar(s * 5.2);
    m.rotation.y = i * 1.3;
    scene.add(m);
    world.clouds.push({ mesh: m, speed: 0.55 + (i % 4) * 0.18, x0: x });
  });

  // Rainbow arcs in the distance
  const rainbowCols = [0xff5a5a, 0xffa23f, 0xffe45a, 0x5fd46a, 0x4fb3f5, 0x9a7bf0];
  rainbowCols.forEach((c, i) => {
    const mesh = new THREE.Mesh(
      torus(30 + i * 1.7, 0.9, 6, 40, Math.PI),
      new THREE.MeshBasicMaterial({ color: c, fog: false, transparent: true, opacity: 0.55 }),
    );
    mesh.position.set(62, 8, -230);
    mesh.rotation.y = -0.25;
    scene.add(mesh);
  });

  // -------------------------------------------------------------------------
  // Central island (shared social hub) + bridges to every farm
  // -------------------------------------------------------------------------
  const island = WORLD.island;
  const islandGeo = mergeParts([
    P(cyl(island.r + 0.8, island.r + 1.4, 2.4, 18), 0xc9a56a, [0, -1.2, 0]),
    P(cyl(island.r, island.r + 0.7, 0.5, 18), 0x7fd45c, [0, -0.05, 0]),
    P(cyl(3.2, 3.6, 0.4, 16), 0xd9cfae, [0, 0.12, 0]),
    P(cyl(2.0, 2.2, 0.6, 16), 0xb9b3a4, [0, 0.3, 0]),
  ]);
  const islandMesh = new THREE.Mesh(islandGeo, vertexMat);
  islandMesh.position.set(island.x, 0, island.z);
  islandMesh.receiveShadow = true;
  scene.add(islandMesh);

  // island decorations: trees, flower beds, lamp posts, sign
  const islandDecor = new THREE.Group();
  islandDecor.position.set(island.x, 0, island.z);
  scene.add(islandDecor);
  const islamdTreeSpots = [[-7, 4], [6, 5], [-5, -6], [7, -4.5], [0, 8], [-8.5, -1.5]];
  islamdTreeSpots.forEach(([x, z], i) => {
    const t = new THREE.Mesh(treeGeometry(i % 3), vertexMat);
    t.position.set(x, 0, z);
    t.scale.setScalar(0.62 + (i % 2) * 0.14);
    t.castShadow = true;
    islandDecor.add(t);
  });
  /* flower ring */
  const flowerGeo = flowerGeometry();
  for (let i = 0; i < 14; i++) {
    const a = (i / 14) * Math.PI * 2;
    const fl = new THREE.Mesh(flowerGeo, vertexMat);
    fl.position.set(Math.cos(a) * 9.8, 0.25, Math.sin(a) * 9.8);
    fl.rotation.y = a * 2;
    islandDecor.add(fl);
  }
  // lamp posts around the plaza
  for (let i = 0; i < 4; i++) {
    const a = (i / 4) * Math.PI * 2 + Math.PI / 4;
    const lamp = new THREE.Mesh(mergeParts([
      P(cyl(0.12, 0.18, 3.2, 6), 0x5a3a22, [0, 1.6, 0]),
      P(box(0.55, 0.6, 0.55), 0x2f2318, [0, 3.4, 0]),
      P(box(0.42, 0.46, 0.42), 0xffe08a, [0, 3.36, 0]),
      P(cone(0.5, 0.4, 4), 0xd8443c, [0, 3.9, 0]),
    ]), vertexMat);
    lamp.position.set(Math.cos(a) * 4.6, 0, Math.sin(a) * 4.6);
    lamp.castShadow = true;
    islandDecor.add(lamp);
  }
  // wooden welcome sign at the farm side of the island
  const sign = new THREE.Mesh(signBoardGeometry(), vertexMat);
  sign.position.set(-4.6, 0, 7.4);
  sign.rotation.y = Math.PI + 0.35;
  islandDecor.add(sign);

  // Bridges
  farmBridge: {
    const b = new THREE.Mesh(bridgeGeometry(15.4, 3.2), vertexMat);
    b.position.set(0, 0.35, -29.8);
    b.castShadow = true;
    b.receiveShadow = true;
    scene.add(b);
  }
  for (const nb of WORLD.neighbours) {
    const br = nb.bridge;
    const alongX = (br.x1 - br.x0) > (br.z1 - br.z0);
    const len = alongX ? br.x1 - br.x0 : br.z1 - br.z0;
    const b = new THREE.Mesh(bridgeGeometry(len, 3.2), vertexMat);
    b.position.set((br.x0 + br.x1) / 2, 0.35, (br.z0 + br.z1) / 2);
    if (!alongX) b.rotation.y = Math.PI / 2;
    b.castShadow = true;
    b.receiveShadow = true;
    scene.add(b);
  }

  // -------------------------------------------------------------------------
  // Neighbour farm decks (content filled by remote.js when players join)
  // -------------------------------------------------------------------------
  const NH = WORLD.neighbourHalf;
  world.neighbourDecks = {};
  for (const nb of WORLD.neighbours) {
    const deck = new THREE.Mesh(mergeParts([
      P(box(NH * 2, 1.4, NH * 2), 0x9a6b40, [0, -0.72, 0]),
      P(box(NH * 2 + 0.4, 0.3, NH * 2 + 0.4), 0x8ed85a, [0, -0.12, 0]),
    ]), vertexMat);
    deck.position.set(nb.x, 0, nb.z);
    deck.receiveShadow = true;
    scene.add(deck);
    world.neighbourDecks[nb.key] = nb;
  }

  // -------------------------------------------------------------------------
  // Our farm platform
  // -------------------------------------------------------------------------
  const farmGroup = new THREE.Group();
  scene.add(farmGroup);

  const platform = new THREE.Mesh(mergeParts([
    P(box(48, 1.4, 44), 0x9a6b40, [0, -0.75, 0]),
    P(roundedBox(48.4, 0.3, 44.4, 0.08), 0x8ed85a, [0, -0.16, 0]),
  ]), vertexMat);
  platform.receiveShadow = true;
  farmGroup.add(platform);

  // Terrace for the second row of capybaras
  const terrace = new THREE.Mesh(mergeParts([
    P(box(TERRACE.x1 - TERRACE.x0, TERRACE.y, TERRACE.z1 - TERRACE.z0), 0x9a6b40,
      [0, TERRACE.y / 2, (TERRACE.z0 + TERRACE.z1) / 2]),
    P(box(TERRACE.x1 - TERRACE.x0 + 0.1, 0.12, TERRACE.z1 - TERRACE.z0 + 0.1), 0x8ed85a,
      [0, TERRACE.y + 0.01, (TERRACE.z0 + TERRACE.z1) / 2]),
  ]), vertexMat);
  terrace.receiveShadow = true;
  farmGroup.add(terrace);

  // Lego-style studs over the grass
  {
    const studGeo = new THREE.CylinderGeometry(0.13, 0.15, 0.07, 10);
    const studMat = new THREE.MeshStandardMaterial({ color: 0xa2e46e, roughness: 0.85 });
    const positions = [];
    for (let x = -23; x <= 23; x += 1) {
      for (let z = -21; z <= 21; z += 1) {
        if (z >= TERRACE.z0 && z <= TERRACE.z1) continue;
        positions.push([x, 0.005, z]);
      }
    }
    for (let x = -23; x <= 23; x += 1) {
      for (let z = Math.ceil(TERRACE.z0 + 0.5); z <= Math.floor(TERRACE.z1 - 0.5); z += 1) {
        positions.push([x, TERRACE.y + 0.07, z]);
      }
    }
    const inst = new THREE.InstancedMesh(studGeo, studMat, positions.length);
    const m = new THREE.Matrix4();
    positions.forEach(([x, y, z], i) => {
      m.makeTranslation(x, y + 0.02, z);
      inst.setMatrixAt(i, m);
    });
    inst.receiveShadow = true;
    farmGroup.add(inst);
  }

  // Grass tufts (instanced cones)
  {
    const tuftGeo = new THREE.ConeGeometry(0.1, 0.32, 4);
    tuftGeo.translate(0, 0.16, 0);
    const tuftMat = new THREE.MeshStandardMaterial({ color: 0x6fc94a, roughness: 0.9, flatShading: true });
    const count = 420;
    const inst = new THREE.InstancedMesh(tuftGeo, tuftMat, count);
    const m = new THREE.Matrix4();
    const rnd = mulberry(7);
    let placed = 0;
    let guard = 0;
    while (placed < count && guard++ < 4000) {
      const x = -23.2 + rnd() * 46.4;
      const z = -21.2 + rnd() * 42.4;
      if (z > TERRACE.z0 - 0.3 && z < TERRACE.z1 + 0.3) continue;
      if (Math.abs(z - POS.merge.z) < 3.4 && Math.abs(x - POS.merge.x) < 3.4) continue;
      if (Math.abs(z - POS.barn.z) < 3.8 && Math.abs(x - POS.barn.x) < 4.5) continue;
      if (z > 1.2 && z < 4.8 && x > -16 && x < 11) continue;
      if (z < -10.5 && z > -14 && x > BELT.x0 && x < BELT.x1) continue;
      if (z > -14 && z < -3 && Math.abs(x) < 2.2) continue;
      const s = 0.7 + rnd() * 0.8;
      m.compose(
        new THREE.Vector3(x, 0, z),
        new THREE.Quaternion().setFromEuler(new THREE.Euler(0, rnd() * 6.28, 0)),
        new THREE.Vector3(s, s, s),
      );
      inst.setMatrixAt(placed++, m);
    }
    inst.count = placed;
    farmGroup.add(inst);
  }

  // -------------------------------------------------------------------------
  // Conveyor belts (with animated chevron texture)
  // -------------------------------------------------------------------------
  const chevronTex = makeChevronTexture(false);
  const centralTex = makeChevronTexture(true);
  const beltMat = new THREE.MeshStandardMaterial({ map: chevronTex, roughness: 0.9, metalness: 0.05 });
  const centralBeltMat = new THREE.MeshStandardMaterial({ map: centralTex, roughness: 0.9, metalness: 0.05 });
  {
    // feeder belt (runs along x)
    const feederLen = BELT.x1 - BELT.x0;
    const feederGeo = new THREE.PlaneGeometry(feederLen, BELT.halfW * 2);
    feederGeo.rotateX(-Math.PI / 2);
    const feeder = new THREE.Mesh(feederGeo, beltMat);
    feeder.position.set((BELT.x0 + BELT.x1) / 2, BELT.feederY, BELT.feederZ);
    feeder.receiveShadow = true;
    farmGroup.add(feeder);
    // side rails
    for (const z of [BELT.feederZ - BELT.halfW, BELT.feederZ + BELT.halfW]) {
      const rail = new THREE.Mesh(box(feederLen + 0.4, 0.34, 0.24), vertexMat);
      rail.geometry = mergeParts([P(box(feederLen + 0.4, 0.34, 0.24), 0x6b4a2f, [0, 0, 0])]);
      rail.position.set((BELT.x0 + BELT.x1) / 2, BELT.feederY + 0.05, z);
      farmGroup.add(rail);
    }
    // central belt (runs along z)
    const centralLen = BELT.centralZ1 - BELT.centralZ0;
    const centralGeo = new THREE.PlaneGeometry(BELT.halfW * 2, centralLen);
    centralGeo.rotateX(-Math.PI / 2);
    const central = new THREE.Mesh(centralGeo, centralBeltMat);
    central.position.set(0, BELT.feederY, (BELT.centralZ0 + BELT.centralZ1) / 2);
    central.receiveShadow = true;
    farmGroup.add(central);
    for (const x of [-BELT.halfW, BELT.halfW]) {
      const railGeo = mergeParts([P(box(0.24, 0.34, centralLen + 1.2), 0x6b4a2f, [0, 0, 0])]);
      const rail = new THREE.Mesh(railGeo, vertexMat);
      rail.position.set(x, BELT.feederY + 0.05, (BELT.centralZ0 + BELT.centralZ1) / 2 - 0.3);
      farmGroup.add(rail);
    }
    // junction box
    const junction = new THREE.Mesh(mergeParts([
      P(roundedBox(BELT.halfW * 2 + 0.6, 0.3, BELT.halfW * 2 + 0.6, 0.1), 0x6b4a2f, [0, 0, 0]),
    ]), vertexMat);
    junction.position.set(0, BELT.feederY - 0.12, BELT.feederZ);
    farmGroup.add(junction);
    // little corner posts along the belt
    for (let x = -22; x <= 22; x += 4.4) {
      for (const z of [BELT.feederZ - BELT.halfW - 0.2, BELT.feederZ + BELT.halfW + 0.2]) {
        const post = new THREE.Mesh(mergeParts([P(box(0.34, 0.56, 0.34), 0x7a5433, [0, 0.28, 0])]), vertexMat);
        post.position.set(x, 0.05, z);
        farmGroup.add(post);
      }
    }
  }

  // -------------------------------------------------------------------------
  // Fence around the farm (gap for the bridge)
  // -------------------------------------------------------------------------
  {
    const segments = [
      { x: -24, z: 0, w: 0.12, d: 44 },
      { x: 24, z: 0, w: 0.12, d: 44 },
      { x: 0, z: 22, w: 48, d: 0.12 },
      { x: -12.9, z: -22, w: 22.2, d: 0.12 },
      { x: 12.9, z: -22, w: 22.2, d: 0.12 },
    ];
    const rails = new THREE.Mesh(fenceRailsGeometry(segments), vertexMat);
    rails.castShadow = true;
    farmGroup.add(rails);
    const posts = [];
    const addPosts = (x0, z0, x1, z1, step = 2) => {
      const len = Math.hypot(x1 - x0, z1 - z0);
      const n = Math.round(len / step);
      for (let i = 0; i <= n; i++) {
        const t = i / n;
        const x = x0 + (x1 - x0) * t, z = z0 + (z1 - z0) * t;
        if (Math.abs(z + 22) < 0.1 && Math.abs(x) < 2.2) continue; // bridge gap
        posts.push([x, z]);
      }
    };
    addPosts(-24, -22, -24, 22);
    addPosts(24, -22, 24, 22);
    addPosts(-24, 22, 24, 22);
    addPosts(-24, -22, -2.2, -22);
    addPosts(2.2, -22, 24, -22);
    const postGeo = new THREE.BoxGeometry(0.32, 1.35, 0.32);
    postGeo.translate(0, 0.675, 0);
    const postMat = new THREE.MeshStandardMaterial({ color: 0x8a5c34, roughness: 0.9 });
    const inst = new THREE.InstancedMesh(postGeo, postMat, posts.length);
    const m = new THREE.Matrix4();
    posts.forEach(([x, z], i) => { m.makeTranslation(x, 0, z); inst.setMatrixAt(i, m); });
    inst.castShadow = true;
    farmGroup.add(inst);
  }

  // -------------------------------------------------------------------------
  // Back pond with swimming capybaras (they love water)
  // -------------------------------------------------------------------------
  {
    const pond = POS.pond;
    const bank = new THREE.Mesh(mergeParts([
      P(cyl(pond.rx + 1.0, pond.rx + 1.8, 2.0, 20), 0xc9a56a, [0, -0.72, 0]),
      P(cyl(pond.rx + 0.5, pond.rx + 1.2, 0.3, 20), 0xdcc088, [0, 0.12, 0]),
    ]), vertexMat);
    bank.scale.set(1, 1, pond.rz / pond.rx);
    bank.position.set(pond.x, -0.1, pond.z);
    farmGroup.add(bank);

    // pond water (shares the animated water geometry)
    const pondGeo = new THREE.PlaneGeometry(pond.rx * 2, pond.rz * 2, 22, 12);
    pondGeo.rotateX(-Math.PI / 2);
    const pondBase = Float32Array.from(pondGeo.attributes.position.array);
    const pondWater = new THREE.Mesh(pondGeo, waterMat);
    pondWater.position.set(pond.x, 0.02, pond.z);
    farmGroup.add(pondWater);
    world.pondWater = { geo: pondGeo, base: pondBase };

    // lily pads + reeds
    const padGeo = lilyPadGeometry();
    for (let i = 0; i < 7; i++) {
      const a = i * 1.7 + 0.4;
      const lp = new THREE.Mesh(padGeo, vertexMat);
      lp.position.set(pond.x + Math.cos(a) * (pond.rx - 1.6), 0.12, pond.z + Math.sin(a) * (pond.rz - 1.2));
      lp.rotation.y = a * 2;
      lp.scale.setScalar(1.15 + (i % 3) * 0.25);
      farmGroup.add(lp);
    }
    const reedG = reedGeometry();
    for (let i = 0; i < 6; i++) {
      const a = i * 1.05 + 2.1;
      const r = new THREE.Mesh(reedG, vertexMat);
      r.position.set(pond.x + Math.cos(a) * (pond.rx - 0.8), 0.1, pond.z + Math.sin(a) * (pond.rz - 0.6));
      r.rotation.y = a;
      r.scale.setScalar(0.85 + (i % 2) * 0.25);
      farmGroup.add(r);
    }
    // pond rocks
    const rockG = rockGeometry();
    for (let i = 0; i < 6; i++) {
      const a = i * 1.2 + 1.2;
      const r = new THREE.Mesh(rockG, vertexMat);
      r.position.set(pond.x + Math.cos(a) * (pond.rx + 0.4), 0.1, pond.z + Math.sin(a) * (pond.rz + 0.4));
      r.scale.setScalar(0.7 + (i % 3) * 0.3);
      r.rotation.y = a * 3;
      farmGroup.add(r);
    }
    // swimming capybaras
    const swimTiers = [2, 3, 4];
    swimTiers.forEach((tier, i) => {
      const c = createCapybara(tier, { swim: true });
      c.root.position.set(pond.x, 0.05, pond.z);
      c.baseY = 0.05;
      farmGroup.add(c.root);
      world.pondSwimmers.push({ obj: c, cx: pond.x, cz: pond.z, rx: pond.rx - 3.2, rz: pond.rz - 1.8, a: i * 2.1, speed: 0.32 + i * 0.08, dir: i % 2 ? 1 : -1 });
    });
  }

  // -------------------------------------------------------------------------
  // Pads (interactables)
  // -------------------------------------------------------------------------
  const ringGeo = new THREE.TorusGeometry(1.5, 0.1, 6, 30);
  function addPad(id, x, z, geo, r, scale = 1, y = 0) {
    const g = new THREE.Group();
    g.position.set(x, y, z);
    g.scale.setScalar(scale);
    const mesh = new THREE.Mesh(geo, vertexMat);
    mesh.castShadow = true;
    mesh.receiveShadow = true;
    g.add(mesh);
    const ring = new THREE.Mesh(ringGeo, new THREE.MeshBasicMaterial({ color: 0xfff3a0, transparent: true, opacity: 0.85, depthWrite: false, fog: false }));
    ring.rotation.x = -Math.PI / 2;
    ring.position.y = 0.52 / scale;
    ring.visible = false;
    g.add(ring);
    farmGroup.add(g);
    world.pads[id] = { id, group: g, ring, x, z, r };
    return world.pads[id];
  }

  addPad('buy1', POS.buyPads[0].x, POS.buyPads[0].z, padGeometry(0xf2a03c), POS.buyPads[0].r);
  addPad('buy5', POS.buyPads[1].x, POS.buyPads[1].z, padGeometry(0xf2a03c), POS.buyPads[1].r);
  addPad('autoloot', POS.buyPads[2].x, POS.buyPads[2].z, padGeometry(0xf2a03c, true), POS.buyPads[2].r);
  addPad('buy25', POS.buyPads[3].x, POS.buyPads[3].z, padGeometry(0xf2a03c), POS.buyPads[3].r);
  addPad('buy100', POS.buyPads[4].x, POS.buyPads[4].z, padGeometry(0xf2a03c), POS.buyPads[4].r);
  addPad('merge', POS.merge.x, POS.merge.z, mergePadGeometry(), POS.merge.r, 0.82);
  addPad('upgradeTier', POS.upgradeTier.x, POS.upgradeTier.z, upgradePadGeometry(), POS.upgradeTier.r, 0.86);
  addPad('autoCollect', POS.autoCollect.x, POS.autoCollect.z, padGeometry(0xffd94a, true), POS.autoCollect.r);
  addPad('pile', PILE.x, PILE.z, pileGeometry(), PILE.r);
  // barn pad (hay landing in front of the barn)
  addPad('barn', POS.barn.x, POS.barn.z, mergeParts([
    P(roundedBox(4.6, 0.22, 4.6, 0.1), 0x8a5c34, [0, 0.11, 0]),
    P(roundedBox(4.0, 0.16, 4.0, 0.08), 0xf2c14e, [0, 0.25, 0]),
    P(roundedBox(3.2, 0.12, 3.2, 0.06), 0xffd95a, [0, 0.34, 0]),
  ]), POS.barn.r);

  // Barn building
  {
    const barn = new THREE.Mesh(barnGeometry(), vertexMat);
    barn.position.set(POS.barnBuilding.x, 0, POS.barnBuilding.z);
    barn.rotation.y = Math.PI;
    barn.scale.setScalar(0.92);
    barn.castShadow = true;
    farmGroup.add(barn);
  }

  // Sell-rate sign board
  {
    const board = new THREE.Mesh(signBoardGeometry(), vertexMat);
    board.position.set(POS.board.x, 0, POS.board.z);
    board.rotation.y = Math.PI + 0.2;
    board.scale.setScalar(0.95);
    board.castShadow = true;
    farmGroup.add(board);
  }

  // -------------------------------------------------------------------------
  // Decor outside the farm: banks, trees, windmill, huts, bushes, flowers
  // -------------------------------------------------------------------------
  const banks = [
    { x: -33.5, z: 8, r: 6.5, trees: [-2.4, 0.5, 2.8], kind: 0 },
    { x: -35, z: -11.5, r: 7.5, trees: [-3.5, 3.2], kind: 1 },
    { x: 33.5, z: 7, r: 6, trees: [-2.2, 2.4], kind: 2 },
    { x: 34.5, z: -13, r: 7.5, trees: [-3.4, 0.2, 3.6], kind: 0 },
  ];
  for (const b of banks) {
    const bank = new THREE.Mesh(mergeParts([
      P(cyl(b.r + 0.6, b.r + 1.6, 2.4, 14), 0xc9a56a, [0, -1.15, 0]),
      P(cyl(b.r, b.r + 0.7, 0.4, 14), 0x86db5e, [0, 0.12, 0]),
    ]), vertexMat);
    bank.position.set(b.x, 0, b.z);
    scene.add(bank);
    for (const tz of b.trees) {
      const t = new THREE.Mesh(treeGeometry(b.kind), vertexMat);
      t.position.set(b.x - 0.6, 0.3, b.z + tz);
      t.scale.setScalar(1.0 + ((Math.abs(tz) * 0.17) % 0.4));
      t.castShadow = true;
      scene.add(t);
    }
  }

  // Bushes and flowers around the farm edges (outside the fence)
  const bushG = bushGeometry();
  const flowerG = flowerGeometry();
  const flowerG2 = flowerGeometry(0xffd94a);
  const flowerG3 = flowerGeometry(0xb98cff);
  const outside = [
    [-27, 18], [-28.5, 12.5], [-28, -3], [-28, -19], [-26, -22.5],
    [27, 18], [28.5, 12], [28, -2], [28, -20], [26, -22.5],
  ];
  outside.forEach(([x, z], i) => {
    // little grass strip so they don't float over the sea
    const strip = new THREE.Mesh(mergeParts([
      P(roundedBox(3.2, 1.2, 3.2, 0.2), 0x86db5e, [0, -0.1, 0]),
    ]), vertexMat);
    strip.position.set(x, 0, z);
    scene.add(strip);
    const bush = new THREE.Mesh(bushG, vertexMat);
    bush.position.set(x, 0.5, z);
    bush.scale.setScalar(0.9 + (i % 3) * 0.25);
    bush.castShadow = true;
    scene.add(bush);
    const fg = i % 3 === 0 ? flowerG2 : i % 3 === 1 ? flowerG : flowerG3;
    for (let k = 0; k < 2; k++) {
      const f = new THREE.Mesh(fg, vertexMat);
      f.position.set(x + (k ? 0.9 : -0.8), 0.5, z + (k ? -0.7 : 0.6));
      scene.add(f);
    }
  });

  // Windmill
  {
    const tower = new THREE.Mesh(windmillTowerGeometry(), vertexMat);
    tower.position.set(-35.5, 0.3, -10.2);
    tower.scale.setScalar(0.72);
    tower.castShadow = true;
    scene.add(tower);
    const blades = new THREE.Mesh(windmillBladesGeometry(), vertexMat);
    blades.position.set(-35.5, 0.3 + 5.2 * 0.72, -10.2 + 2.55 * 0.72);
    blades.scale.setScalar(0.72);
    scene.add(blades);
    world.blades = blades;
  }

  // Capybara huts (habitats) replacing stables
  {
    const hut = hutGeometry();
    const h1 = new THREE.Mesh(hut, vertexMat);
    h1.position.set(33.2, 0.28, 8.6);
    h1.rotation.y = -1.15;
    h1.castShadow = true;
    scene.add(h1);
    const h2 = new THREE.Mesh(hut, vertexMat);
    h2.position.set(36.4, 0.28, -6.4);
    h2.rotation.y = -2.2;
    h2.scale.setScalar(0.92);
    h2.castShadow = true;
    scene.add(h2);
  }

  // Rocks near the shore
  const rockG = rockGeometry();
  const rocks = [[-27.5, -27.5], [-21, -35], [-6, -39], [16, -38], [27, -30], [-38, 22], [38, 20]];
  for (const [x, z] of rocks) {
    const r = new THREE.Mesh(rockG, vertexMat);
    r.position.set(x, -0.7, z);
    r.scale.setScalar(1.1 + (Math.abs(x + z) % 1));
    r.rotation.y = x * 0.7;
    r.castShadow = true;
    scene.add(r);
  }

  // -------------------------------------------------------------------------
  // World labels (anchored in 3D, rendered as DOM)
  // -------------------------------------------------------------------------
  const labelDefs = [
    { id: 'buy1', x: POS.buyPads[0].x, y: 1.5, z: POS.buyPads[0].z, cls: 'pad-label' },
    { id: 'buy5', x: POS.buyPads[1].x, y: 1.5, z: POS.buyPads[1].z, cls: 'pad-label' },
    { id: 'autoloot', x: POS.buyPads[2].x, y: 1.5, z: POS.buyPads[2].z, cls: 'pad-label' },
    { id: 'buy25', x: POS.buyPads[3].x, y: 1.5, z: POS.buyPads[3].z, cls: 'pad-label' },
    { id: 'buy100', x: POS.buyPads[4].x, y: 1.5, z: POS.buyPads[4].z, cls: 'pad-label' },
    { id: 'merge', x: POS.merge.x, y: 2.9, z: POS.merge.z, cls: 'pad-label big yellow' },
    { id: 'upgradeTier', x: POS.upgradeTier.x, y: 2.9, z: POS.upgradeTier.z, cls: 'pad-label' },
    { id: 'autoCollect', x: POS.autoCollect.x, y: 1.7, z: POS.autoCollect.z, cls: 'pad-label' },
    { id: 'barn', x: POS.barn.x, y: 1.6, z: POS.barn.z, cls: 'pad-label' },
    { id: 'board', x: POS.board.x + 0.1, y: 5.4, z: POS.board.z - 0.35, cls: 'board-label' },
    { id: 'pile', x: PILE.x, y: 1.8, z: PILE.z, cls: 'pad-label' },
    { id: 'island', x: 0, y: 4.8, z: -49, cls: 'pad-label big' },
  ];
  for (const l of labelDefs) world.labels.push(l);

  // -------------------------------------------------------------------------
  // Per-frame animation
  // -------------------------------------------------------------------------
  const wp = waterGeo.attributes.position;
  const pp = world.pondWater.geo.attributes.position;

  world.update = (dt, t) => {
    // ocean waves
    const arr = wp.array;
    for (let i = 0; i < arr.length; i += 3) {
      const x = waterBase[i], z = waterBase[i + 2];
      arr[i + 1] = Math.sin(x * 0.11 + t * 1.05) * 0.16 + Math.cos(z * 0.14 + t * 0.8) * 0.14;
    }
    wp.needsUpdate = true;

    // pond ripples
    const parr = pp.array;
    for (let i = 0; i < parr.length; i += 3) {
      const x = world.pondWater.base[i], z = world.pondWater.base[i + 2];
      parr[i + 1] = Math.sin(x * 0.6 + t * 1.8) * 0.045 + Math.cos(z * 0.8 + t * 1.3) * 0.035;
    }
    pp.needsUpdate = true;

    // chevron belts scroll
    chevronTex.offset.x = (chevronTex.offset.x + dt * 0.95) % 1;
    centralTex.offset.y = (centralTex.offset.y - dt * 0.95 + 1000) % 1;

    // clouds drift
    for (const c of world.clouds) {
      c.mesh.position.x += c.speed * dt;
      if (c.mesh.position.x > 200) c.mesh.position.x = -200;
    }

    // windmill blades
    if (world.blades) world.blades.rotation.z -= dt * 0.9;

    // pond swimmers
    for (const s of world.pondSwimmers) {
      s.a += s.speed * s.dir * dt;
      const x = s.cx + Math.cos(s.a) * s.rx;
      const z = s.cz + Math.sin(s.a) * s.rz;
      s.obj.root.position.x = x;
      s.obj.root.position.z = z;
      s.obj.root.rotation.y = Math.atan2(-Math.sin(s.a) * s.dir * s.rx, Math.cos(s.a) * s.dir * s.rz);
      animateCapybara(s.obj, dt, t, { swim: true });
    }
  };

  return world;
}

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------
function mulberry(seed) {
  let a = seed >>> 0;
  return () => {
    a |= 0; a = (a + 0x6D2B79F5) | 0;
    let t = Math.imul(a ^ (a >>> 15), 1 | a);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

function makeChevronTexture(vertical = false) {
  const c = document.createElement('canvas');
  c.width = 128; c.height = 128;
  const ctx = c.getContext('2d');
  ctx.fillStyle = '#5a3d26';
  ctx.fillRect(0, 0, 128, 128);
  ctx.strokeStyle = '#8f6a45';
  ctx.lineWidth = 16;
  ctx.lineCap = 'round';
  for (let i = 0; i < 2; i++) {
    const p = i * 64 + 20;
    ctx.beginPath();
    if (vertical) {
      // arrows pointing along +v (canvas down)
      ctx.moveTo(18, p);
      ctx.lineTo(64, p + 36);
      ctx.lineTo(110, p);
    } else {
      // arrows pointing along +u (canvas right)
      ctx.moveTo(p, 18);
      ctx.lineTo(p + 36, 64);
      ctx.lineTo(p, 110);
    }
    ctx.stroke();
  }
  // edge rails: across u (feeder) or across v (central)
  ctx.fillStyle = '#3d2918';
  if (vertical) {
    ctx.fillRect(0, 0, 7, 128);
    ctx.fillRect(121, 0, 7, 128);
  } else {
    ctx.fillRect(0, 0, 128, 7);
    ctx.fillRect(0, 121, 128, 7);
  }
  const tex = new THREE.CanvasTexture(c);
  tex.wrapS = THREE.RepeatWrapping;
  tex.wrapT = THREE.RepeatWrapping;
  tex.colorSpace = THREE.SRGBColorSpace;
  return tex;
}
