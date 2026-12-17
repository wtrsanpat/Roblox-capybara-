import { THREE } from './three.js';
import { clamp } from './config.js';

export class PlayerController {
  constructor(camera, dom) {
    this.camera = camera;
    this.dom = dom;
    this.pos = new THREE.Vector3(0, 0, 5.6);
    this.yaw = Math.PI;          // avatar facing (models face +z)
    this.camYaw = 0;              // camera orbit angle (0 = camera south, looking north)
    this.camPitch = 0.56;
    this.camDist = 15.5;
    this.keys = new Set();
    this.moving = false;
    this.riding = false;
    this.jumpY = 0;
    this.vy = 0;
    this.camLook = new THREE.Vector3(0, 1.4, 5.6);
    this.camPos = new THREE.Vector3(0, 12, 22);
    this.dragging = false;
    this._lastX = 0;
    this._lastY = 0;

    window.addEventListener('keydown', (e) => {
      if (isTyping(e)) return;
      this.keys.add(e.code);
      if (e.code === 'Space') e.preventDefault();
    });
    window.addEventListener('keyup', (e) => this.keys.delete(e.code));
    window.addEventListener('blur', () => this.keys.clear());

    dom.addEventListener('pointerdown', (e) => {
      this.dragging = true;
      this._lastX = e.clientX; this._lastY = e.clientY;
      try { dom.setPointerCapture(e.pointerId); } catch { /* ignore */ }
    });
    dom.addEventListener('pointermove', (e) => {
      if (!this.dragging) return;
      const dx = e.clientX - this._lastX;
      const dy = e.clientY - this._lastY;
      this._lastX = e.clientX; this._lastY = e.clientY;
      this.camYaw -= dx * 0.0062;
      this.camPitch = clamp(this.camPitch + dy * 0.0042, 0.14, 1.12);
    });
    const endDrag = (e) => {
      this.dragging = false;
      try { dom.releasePointerCapture(e.pointerId); } catch { /* ignore */ }
    };
    dom.addEventListener('pointerup', endDrag);
    dom.addEventListener('pointercancel', endDrag);
    dom.addEventListener('contextmenu', (e) => e.preventDefault());
    dom.addEventListener('wheel', (e) => {
      e.preventDefault();
      this.camDist = clamp(this.camDist + e.deltaY * 0.012, 8, 24);
    }, { passive: false });
  }

  reset(x, z) {
    this.pos.set(x, 0, z);
    this.yaw = Math.PI;
    this.camYaw = 0;
    this.camPitch = 0.56;
    this.jumpY = 0; this.vy = 0;
    this.snapCamera();
  }

  snapCamera() {
    this.camLook.set(this.pos.x, this.pos.y + 1.5, this.pos.z);
    const cp = Math.cos(this.camPitch), sp = Math.sin(this.camPitch);
    this.camPos.set(
      this.camLook.x + Math.sin(this.camYaw) * cp * this.camDist,
      this.camLook.y + sp * this.camDist,
      this.camLook.z + Math.cos(this.camYaw) * cp * this.camDist,
    );
    this.camera.position.copy(this.camPos);
    this.camera.lookAt(this.camLook);
  }

  update(dt, isWalkable) {
    const k = this.keys;
    let mx = 0, mz = 0;
    const fwd = (k.has('KeyW') || k.has('ArrowUp') ? 1 : 0) - (k.has('KeyS') || k.has('ArrowDown') ? 1 : 0);
    const strafe = (k.has('KeyD') || k.has('ArrowRight') ? 1 : 0) - (k.has('KeyA') || k.has('ArrowLeft') ? 1 : 0);
    // camera-relative directions
    const fx = -Math.sin(this.camYaw), fz = -Math.cos(this.camYaw);
    const rx = Math.cos(this.camYaw), rz = -Math.sin(this.camYaw);
    mx = fx * fwd + rx * strafe;
    mz = fz * fwd + rz * strafe;
    const len = Math.hypot(mx, mz);
    const moving = len > 0.01;
    this.moving = moving;
    const speed = this.riding ? 8.6 : 6.4;
    if (moving) {
      mx /= len; mz /= len;
      const step = speed * dt;
      const nx = this.pos.x + mx * step;
      const nz = this.pos.z + mz * step;
      if (isWalkable(nx, nz)) {
        this.pos.x = nx; this.pos.z = nz;
      } else if (isWalkable(nx, this.pos.z)) {
        this.pos.x = nx;
      } else if (isWalkable(this.pos.x, nz)) {
        this.pos.z = nz;
      }
      const targetYaw = Math.atan2(mx, mz);
      let d = targetYaw - this.yaw;
      while (d > Math.PI) d -= Math.PI * 2;
      while (d < -Math.PI) d += Math.PI * 2;
      this.yaw += d * Math.min(1, dt * 14);
    }

    // jump (on foot only)
    if (!this.riding) {
      if ((k.has('Space')) && this.jumpY <= 0.001) { this.vy = 7.4; }
      if (this.vy !== 0 || this.jumpY > 0) {
        this.vy -= 22 * dt;
        this.jumpY = Math.max(0, this.jumpY + this.vy * dt);
        if (this.jumpY === 0) this.vy = 0;
      }
    } else {
      this.jumpY = 0; this.vy = 0;
    }
  }

  updateCamera(dt) {
    const lookY = this.pos.y + (this.riding ? 2.15 : 1.5) + this.jumpY;
    const tx = this.pos.x, tz = this.pos.z;
    const k = Math.min(1, dt * 9);
    this.camLook.x += (tx - this.camLook.x) * k;
    this.camLook.y += (lookY - this.camLook.y) * k;
    this.camLook.z += (tz - this.camLook.z) * k;

    const cp = Math.cos(this.camPitch), sp = Math.sin(this.camPitch);
    const dx = Math.sin(this.camYaw) * cp * this.camDist;
    const dy = sp * this.camDist;
    const dz = Math.cos(this.camYaw) * cp * this.camDist;
    let wantX = this.camLook.x + dx;
    let wantY = this.camLook.y + dy;
    let wantZ = this.camLook.z + dz;
    // Don't let the camera sink into the barn: pull it in front of the door and lift it.
    if (Math.abs(wantX) < 5.8 && wantZ > 9.4 && wantZ < 20.6) {
      wantZ = 9.4;
      wantY = Math.max(wantY, 4.6);
    }
    const kc = Math.min(1, dt * 10);
    this.camPos.x += (wantX - this.camPos.x) * kc;
    this.camPos.y += (wantY - this.camPos.y) * kc;
    this.camPos.z += (wantZ - this.camPos.z) * kc;
    if (this.camPos.y < 0.9) this.camPos.y = 0.9;
    this.camera.position.copy(this.camPos);
    this.camera.lookAt(this.camLook);
  }
}

export function isTyping(e) {
  const el = document.activeElement;
  if (!el) return false;
  const tag = el.tagName;
  return tag === 'INPUT' || tag === 'TEXTAREA' || el.isContentEditable;
}
