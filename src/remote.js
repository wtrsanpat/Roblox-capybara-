import { THREE } from './three.js';
import { WORLD, tierDef } from './config.js';
import { createAvatar, animateAvatar, createCapybara, animateCapybara, vertexMat, mergeParts, P, box } from './models.js';

// Renders every other connected player: their avatar and their farm on one of the
// neighbour platforms around the central island.
export class RemoteWorld {
  constructor(scene, labels) {
    this.scene = scene;
    this.labels = labels;
    this.byId = new Map();      // remoteId -> entry
    this.slots = new Map();     // neighbour key -> remoteId | null
    this.farms = new Map();     // neighbour key -> { nb, group, capys, label, sig }
    for (const nb of WORLD.neighbours) {
      this.slots.set(nb.key, null);
      const group = new THREE.Group();
      group.position.set(nb.x, 0, nb.z);
      scene.add(group);
      const label = labels.add('', 'pad-label big farm-label', { x: nb.x, y: 8.2, z: nb.z, maxDist: 62, hidden: true });
      this.farms.set(nb.key, { nb, group, capys: [], label, sig: '', remoteId: null });
    }
  }

  neighbourDefByKey(key) {
    return WORLD.neighbours.find(n => n.key === key) || null;
  }

  slotOf(remoteId) {
    for (const nb of WORLD.neighbours) if (this.slots.get(nb.key) === remoteId) return nb;
    return null;
  }

  isOccupied(key) { return !!this.slots.get(key); }

  buildFarm(nbKey, remote) {
    const farm = this.farms.get(nbKey);
    for (const c of farm.capys) farm.group.remove(c.root);
    farm.capys.length = 0;
    const owned = Array.isArray(remote.owned) ? [...remote.owned].sort((a, b) => b - a).slice(0, 10) : [];
    owned.forEach((tier, i) => {
      const obj = createCapybara(tier);
      const x = -5.0 + (i % 5) * 2.5;
      const z = i < 5 ? -3.4 : 1.2;
      obj.root.position.set(x, 0, z);
      obj.baseY = 0;
      obj.phase = Math.random() * 6.28;
      farm.group.add(obj.root);
      farm.capys.push(obj);
    });
    // little hay + water trough details so their farm feels lived-in
    if (!farm.decor) {
      farm.decor = new THREE.Mesh(mergeParts([
        P(box(1.4, 0.7, 1.0), 0xf2c14e, [-7, 0.35, 3.6]),
        P(box(1.0, 0.5, 0.8), 0xffd95a, [-7, 0.85, 3.6]),
        P(box(2.2, 0.5, 1.2), 0x6b4a2f, [6.6, 0.25, 3.8]),
        P(box(1.9, 0.36, 0.9), 0x4fb3f0, [6.6, 0.56, 3.8]),
      ]), vertexMat);
      farm.decor.castShadow = true;
      farm.group.add(farm.decor);
    }
    farm.label.setText(`<span class="lbl-title">${escapeHtml(remote.name)}'s Farm</span>`);
    farm.label.setVisible(true);
  }

  removeEntry(id) {
    const e = this.byId.get(id);
    if (!e) return;
    this.scene.remove(e.avatar.root);
    if (e.label) e.label.remove();
    for (const [key, rid] of this.slots) {
      if (rid === id) {
        this.slots.set(key, null);
        const farm = this.farms.get(key);
        for (const c of farm.capys) farm.group.remove(c.root);
        farm.capys.length = 0;
        farm.sig = '';
        farm.remoteId = null;
        farm.label.setVisible(false);
      }
    }
    this.byId.delete(id);
  }

  worldPosFor(remote, myId) {
    const isl = WORLD.island;
    const px = Number(remote.px) || 0;
    const pz = Number(remote.pz) || 0;
    if (remote.area === 'island') return { x: isl.x + px, z: isl.z + pz };
    if (remote.area === 'visiting') {
      if (remote.visiting === myId) return { x: px, z: pz };
      const slotRemote = this.byId.get(remote.visiting);
      const slotNb = slotRemote ? this.slotOf(remote.visiting) : null;
      if (slotNb) return { x: slotNb.x + px, z: slotNb.z + pz };
      return { x: isl.x + px, z: isl.z + pz };
    }
    // remote.area === 'farm'
    const nb = this.slotOf(remote.id);
    if (nb) return { x: nb.x + px, z: nb.z + pz };
    return { x: isl.x + px, z: isl.z + pz };
  }

  update(remotes, myId, dt, time) {
    const list = remotes.filter(r => r.id !== myId);
    const wanted = new Map(list.map(r => [r.id, r]));

    // drop players who left
    for (const id of [...this.byId.keys()]) {
      if (!wanted.has(id)) this.removeEntry(id);
    }

    // assign free neighbour platforms to new players (stable by player id)
    const free = WORLD.neighbours.filter(nb => !this.slots.get(nb.key));
    for (const r of list) {
      if (this.slots.get('east') === r.id || this.slots.get('west') === r.id || this.slots.get('north') === r.id) continue;
      // already assigned?
      let has = false;
      for (const nb of WORLD.neighbours) if (this.slots.get(nb.key) === r.id) { has = true; break; }
      if (has) continue;
      const nb = free.shift();
      if (!nb) break;
      this.slots.set(nb.key, r.id);
      const farm = this.farms.get(nb.key);
      farm.remoteId = r.id;
      farm.sig = '';
      this.buildFarm(nb.key, r);
    }

    for (const r of list) {
      let e = this.byId.get(r.id);
      if (!e) {
        const avatar = createAvatar(r.color ?? 0);
        this.scene.add(avatar.root);
        const label = this.labels.add(escapeHtml(r.name || 'Friend'), 'name-label', { maxDist: 70, y: 2.9 });
        e = { id: r.id, avatar, label, name: r.name };
        this.byId.set(r.id, e);
      }
      if (e.name !== r.name) { e.name = r.name; e.label.setText(escapeHtml(r.name || 'Friend')); }

      const pos = this.worldPosFor(r, myId);
      e.avatar.root.position.set(pos.x, 0, pos.z);
      const heading = (typeof r.heading === 'number' && Number.isFinite(r.heading)) ? r.heading : 0;
      e.avatar.root.rotation.y = heading;
      animateAvatar(e.avatar, dt, time + r.id, !!r.moving, false);
      e.label.setPos(pos.x, 3.05, pos.z);
      e.label.setText(
        (r.area === 'visiting' && r.visiting === myId)
          ? `${escapeHtml(r.name || 'Friend')} <span class="lbl-small">(visiting you)</span>`
          : escapeHtml(r.name || 'Friend'),
      );
      e.label.setVisible(true);

      // refresh their farm visuals when their capybara list changes
      for (const nb of WORLD.neighbours) {
        if (this.slots.get(nb.key) !== r.id) continue;
        const farm = this.farms.get(nb.key);
        const sig = (r.owned || []).join(',');
        if (sig !== farm.sig) {
          farm.sig = sig;
          this.buildFarm(nb.key, r);
        }
        for (const c of farm.capys) animateCapybara(c, dt, time, {});
      }
    }
  }
}

function escapeHtml(s) {
  return String(s ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
}
