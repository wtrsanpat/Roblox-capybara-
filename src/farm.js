import { THREE } from './three.js';
import { BELT, PILE, POS, slotPos, tierDef } from './config.js';
import { createCapybara, animateCapybara, createFood } from './models.js';
import { store } from './store.js';
import { sfx } from './audio.js';

class Particles {
  constructor(scene) {
    this.items = [];
    const geo = new THREE.IcosahedronGeometry(0.13, 0);
    for (let i = 0; i < 90; i++) {
      const mat = new THREE.MeshBasicMaterial({ color: 0xffffff, transparent: true, opacity: 1, fog: false });
      const mesh = new THREE.Mesh(geo, mat);
      mesh.visible = false;
      scene.add(mesh);
      this.items.push({ mesh, mat, vx: 0, vy: 0, vz: 0, life: 0, maxLife: 1, spin: 0 });
    }
  }

  burst(x, y, z, color, count = 14, power = 4, up = 4) {
    let spawned = 0;
    for (const p of this.items) {
      if (p.life > 0) continue;
      const a = Math.random() * Math.PI * 2;
      const r = 0.4 + Math.random() * 0.8;
      p.mesh.position.set(x + Math.cos(a) * r * 0.4, y + Math.random() * 0.5, z + Math.sin(a) * r * 0.4);
      p.vx = Math.cos(a) * r * power;
      p.vz = Math.sin(a) * r * power;
      p.vy = (0.5 + Math.random()) * up;
      p.life = 0.55 + Math.random() * 0.5;
      p.maxLife = p.life;
      p.spin = (Math.random() - 0.5) * 10;
      p.mesh.scale.setScalar(0.7 + Math.random() * 0.8);
      p.mat.color.setHex(color);
      p.mat.opacity = 1;
      p.mesh.visible = true;
      if (++spawned >= count) break;
    }
  }

  update(dt) {
    for (const p of this.items) {
      if (p.life <= 0) continue;
      p.life -= dt;
      if (p.life <= 0) { p.mesh.visible = false; continue; }
      p.vy -= 14 * dt;
      p.mesh.position.x += p.vx * dt;
      p.mesh.position.y += p.vy * dt;
      p.mesh.position.z += p.vz * dt;
      if (p.mesh.position.y < 0.1) { p.mesh.position.y = 0.1; p.vy = Math.abs(p.vy) * 0.35; }
      p.mesh.rotation.x += p.spin * dt;
      p.mesh.rotation.y += p.spin * dt * 0.7;
      p.mat.opacity = Math.min(1, p.life / (p.maxLife * 0.5));
    }
  }
}

export class Farm {
  constructor(scene, labels) {
    this.scene = scene;
    this.labels = labels;
    this.group = new THREE.Group();
    scene.add(this.group);

    this.capys = new Map();   // uid -> entry
    this.items = [];          // food moving on the conveyor
    this.pileGroup = new THREE.Group();
    this.group.add(this.pileGroup);
    this.pileSig = '';
    this.pileVisible = [];

    this.particles = new Particles(scene);
    this.mergeCooldown = 0;
    this.spawnAccum = 0;
    this.pileLabel = labels.add('', 'pad-label', { x: PILE.x, y: 2.6, z: PILE.z });
  }

  sync() {
    const s = store.state;
    const seen = new Set();
    s.owned.forEach((c, i) => {
      seen.add(c.uid);
      const p = slotPos(i);
      let e = this.capys.get(c.uid);
      if (!e) {
        const obj = createCapybara(c.tier);
        obj.root.position.set(p.x, p.y, p.z);
        obj.baseY = p.y;
        this.group.add(obj.root);
        const label = this.labels.add(`Tier ${c.tier}`, 'capy-label', { x: p.x, y: p.y + 2.35, z: p.z, maxDist: 30 });
        const def = tierDef(c.tier);
        e = {
          uid: c.uid, tier: c.tier, obj, label, slot: i,
          timer: Math.random() * def.interval * 0.7,
          eat: 0, pop: 0, baseScale: obj.root.scale.x, moving: false,
        };
        this.capys.set(c.uid, e);
      } else {
        if (e.tier !== c.tier) {
          e.obj.setTier(c.tier);
          e.tier = c.tier;
          e.baseScale = e.obj.root.scale.x;
          e.pop = 1;
          e.eat = 1.2;
          const d = tierDef(c.tier);
          this.particles.burst(p.x, p.y + 0.9, p.z, d.accent, 16, 4.2, 5);
        }
        e.slot = i;
        if (s.ridingUid !== c.uid) {
          e.obj.root.position.set(p.x, p.y, p.z);
          e.obj.baseY = p.y;
          e.obj.root.rotation.y = 0;
        }
        e.label.setPos(p.x, p.y + 2.35, p.z);
        e.label.setText(`Tier ${c.tier}`);
      }
    });
    for (const [uid, e] of this.capys) {
      if (!seen.has(uid)) {
        this.group.remove(e.obj.root);
        if (e.label) e.label.remove();
        this.capys.delete(uid);
      }
    }
  }

  spawnFood(e) {
    const tier = e.tier;
    const mesh = createFood(tier);
    const start = slotPos(e.slot);
    const from = { x: start.x, y: start.y + 0.95, z: start.z + 0.55 };
    const to = { x: start.x, y: BELT.feederY + 0.06, z: BELT.feederZ };
    mesh.position.set(from.x, from.y, from.z);
    mesh.scale.setScalar(0.01);
    this.group.add(mesh);
    this.items.push({ tier, mesh, phase: 0, t: 0, from, to, x: to.x, z: to.z, baseScale: 0.72 });
  }

  update(dt, t, ctx = {}) {
    // ---- capybaras: production + animation
    for (const e of this.capys.values()) {
      const riding = store.state.ridingUid === e.uid;
      if (!riding) {
        const def = tierDef(e.tier);
        e.timer += dt;
        if (e.timer >= def.interval) {
          if (this.items.length < BELT.maxItems && store.state.pile.length < PILE.max) {
            e.timer = 0;
            e.eat = 1.1;
            this.spawnFood(e);
            // keep the eat animation running while the item leaves the mouth
          } else {
            e.timer = def.interval; // wait until there is room on the belt
          }
        }
        if (e.eat > 0) e.eat = Math.max(0, e.eat - dt);
        const eating = e.eat > 0;
        animateCapybara(e.obj, dt, t, { moving: false, eating });
        if (e.pop > 0) {
          e.pop = Math.max(0, e.pop - dt * 2.4);
          const k = 1 + Math.sin(e.pop * Math.PI) * 0.32;
          e.obj.root.scale.setScalar(e.baseScale * k);
        }
        // tier label visibility by proximity is handled by label maxDist
      } else {
        // ridden by the player — follow the player's world position
        if (ctx.player) {
          const py = ctx.player.y || 0;
          e.obj.root.position.set(ctx.player.x, py, ctx.player.z);
          e.obj.root.rotation.y = ctx.player.yaw || 0;
          e.obj.baseY = py;
          e.label.setPos(ctx.player.x, py + 2.6, ctx.player.z);
        }
        if (e.pop > 0) {
          e.pop = Math.max(0, e.pop - dt * 2.4);
          const k = 1 + Math.sin(e.pop * Math.PI) * 0.32;
          e.obj.root.scale.setScalar(e.baseScale * k);
        }
        animateCapybara(e.obj, dt, t, { moving: !!ctx.playerMoving, eating: false });
      }
    }

    // ---- conveyor items
    for (let i = this.items.length - 1; i >= 0; i--) {
      const it = this.items[i];
      const mesh = it.mesh;
      if (it.phase === 0) {
        it.t += dt * 3.4;
        const k = Math.min(1, it.t);
        const arc = Math.sin(k * Math.PI) * 0.55;
        mesh.position.x = it.from.x + (it.to.x - it.from.x) * k;
        mesh.position.y = it.from.y + (it.to.y - it.from.y) * k + arc;
        mesh.position.z = it.from.z + (it.to.z - it.from.z) * k;
        mesh.scale.setScalar(it.baseScale * Math.min(1, k * 1.7));
        mesh.rotation.y += dt * 4;
        if (k >= 1) { it.phase = 1; it.x = it.to.x; it.z = it.to.z; mesh.rotation.y = 0; }
      } else if (it.phase === 1) {
        // feeder belt: slide along x toward the centre
        const dir = it.x > 0 ? -1 : (it.x < 0 ? 1 : 0);
        it.x += dir * BELT.speed * dt;
        if (Math.abs(it.x) <= 0.55 || dir === 0) {
          it.x = 0; it.z = BELT.feederZ;
          it.phase = 2;
        }
        mesh.position.set(it.x, BELT.feederY + 0.06 + Math.sin(t * 5 + i) * 0.015, it.z);
      } else {
        // central belt: slide down +z into the collection pile
        it.z += BELT.speed * dt;
        mesh.position.set(0, BELT.feederY + 0.06 + Math.sin(t * 5 + i) * 0.015, it.z);
        mesh.rotation.y += dt * 0.8;
        if (it.z >= BELT.centralZ1) {
          this.group.remove(mesh);
          this.items.splice(i, 1);
          const s = store.state;
          if (s.pile.length < PILE.max) {
            s.pile.push(it.tier);
            store._dirty = true;
          }
          continue;
        }
      }
    }

    // ---- auto launder: move freshly produced items toward the pile
    // (handled above)

    // ---- pile visual
    const pile = store.state.pile;
    const sig = pile.length + '|' + (pile.length ? pile[pile.length - 1] + ',' + pile[0] : '');
    if (sig !== this.pileSig) {
      this.pileSig = sig;
      for (const m of this.pileVisible) this.pileGroup.remove(m);
      this.pileVisible.length = 0;
      const show = Math.min(pile.length, 26);
      for (let i = 0; i < show; i++) {
        const tier = pile[pile.length - 1 - i];
        const m = createFood(tier);
        const a = i * 2.4;
        const r = 0.28 + Math.sqrt(i) * 0.34;
        m.position.set(Math.cos(a) * r, 0.36 + (i % 4) * 0.045, Math.sin(a) * r);
        m.rotation.y = a;
        m.scale.setScalar(0.62);
        this.pileGroup.add(m);
        this.pileVisible.push(m);
      }
    }
    this.pileLabel.setPos(PILE.x, 1.9, PILE.z);
    const pileTxt = pile.length
      ? `<span class="lbl-small">Capybara Food</span><br><span class="lbl-number">${pile.length}</span>`
      : '';
    this.pileLabel.setText(pileTxt);

    // ---- merge pad auto-merge
    this.mergeCooldown = Math.max(0, this.mergeCooldown - dt);
    const onPad = !!ctx.onMergePad;
    if (onPad && !this._wasOnPad) {
      // fresh step onto the pad: one message allowed if nothing can merge
      this._padFailShown = false;
      this.mergeCooldown = Math.max(this.mergeCooldown, 0.3);
    }
    this._wasOnPad = onPad;
    if (onPad && this.mergeCooldown <= 0) {
      const res = store.mergeHighest();
      if (res.ok) {
        this.mergeCooldown = 0.95;
        this._padFailShown = true; // stay quiet while the player stands on the pad
        this.sync();
        sfx.merge();
        const def = tierDef(res.to);
        const p = slotPos(store.state.owned.length - 1);
        this.particles.burst(p.x, p.y + 1.0, p.z, def.accent, 20, 4.6, 5.5);
        this.particles.burst(POS.merge.x, 0.6, POS.merge.z, 0xfff3a0, 14, 3.6, 5);
        if (ctx.onMerge) ctx.onMerge(res);
      } else if (res.msg && !this._padFailShown) {
        // one message per pad visit (or after stepping back on following a merge)
        this._padFailShown = true;
        if (ctx.onMergeFail) ctx.onMergeFail(res.msg);
      }
    }

    this.particles.update(dt);
  }
}
