import { THREE } from './three.js';

// DOM labels anchored to 3D points (bold outlined text floating in the world).
export class WorldLabels {
  constructor(container) {
    this.container = container;
    this.items = [];
    this._v = new THREE.Vector3();
    this._w = new THREE.Vector3();
  }

  add(text = '', cls = '', opts = {}) {
    const items = this.items;
    const el = document.createElement('div');
    el.className = 'wlabel ' + cls;
    el.innerHTML = text;
    if (opts.hidden) el.style.display = 'none';
    this.container.appendChild(el);
    const item = {
      el,
      x: opts.x ?? 0, y: opts.y ?? 0, z: opts.z ?? 0,
      maxDist: opts.maxDist ?? 120,
      minDist: opts.minDist ?? 0,
      show: opts.hidden ? false : true,
      _visibleNow: true,
      setText(html) { if (el.innerHTML !== html) el.innerHTML = html; },
      setClass(c) { el.className = 'wlabel ' + c; },
      setPos(x, y, z) { item.x = x; item.y = y; item.z = z; },
      setVisible(v) { item.show = v; },
      remove() {
        el.remove();
        const i = items.indexOf(item);
        if (i >= 0) items.splice(i, 1);
      },
    };
    this.items.push(item);
    return item;
  }

  update(camera, width, height) {
    const v = this._v;
    for (const it of this.items) {
      if (!it.el.isConnected) continue;
      if (!it.show) {
        if (it._visibleNow) { it.el.style.display = 'none'; it._visibleNow = false; }
        continue;
      }
      v.set(it.x, it.y, it.z);
      const dist = camera.position.distanceTo(v);
      v.project(camera);
      const onScreen = v.z < 1 && v.z > -1 && dist < it.maxDist && dist > it.minDist
        && Math.abs(v.x) < 1.2 && Math.abs(v.y) < 1.2;
      if (!onScreen) {
        if (it._visibleNow) { it.el.style.display = 'none'; it._visibleNow = false; }
        continue;
      }
      const sx = (v.x * 0.5 + 0.5) * width;
      const sy = (-v.y * 0.5 + 0.5) * height;
      // hide labels that would sit under the HUD bar or off the screen edge
      if (sy < 104 || sy > height - 60 || sx < 30 || sx > width - 30) {
        if (it._visibleNow) { it.el.style.display = 'none'; it._visibleNow = false; }
        continue;
      }
      if (!it._visibleNow) { it.el.style.display = ''; it._visibleNow = true; }
      it.el.style.transform = `translate(-50%, -50%) translate(${sx.toFixed(1)}px, ${sy.toFixed(1)}px)`;
      // fade with distance for far-away labels
      const fade = Math.min(1, Math.max(0.55, 1 - (dist / it.maxDist) * 0.5));
      it.el.style.opacity = fade.toFixed(2);
    }
  }
}
