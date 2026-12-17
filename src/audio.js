// Tiny WebAudio synth for game feedback (no assets needed).
let ctx = null;
let master = null;
let enabled = true;

function ensure() {
  if (!ctx) {
    const AC = window.AudioContext || window.webkitAudioContext;
    if (!AC) return null;
    ctx = new AC();
    master = ctx.createGain();
    master.gain.value = 0.18;
    master.connect(ctx.destination);
  }
  if (ctx.state === 'suspended') ctx.resume().catch(() => {});
  return ctx;
}

export function setAudioEnabled(v) { enabled = v; }
export function isAudioEnabled() { return enabled; }

function tone(freq, dur, type = 'sine', vol = 1, slideTo = null, delay = 0) {
  if (!enabled) return;
  const c = ensure();
  if (!c) return;
  const t0 = c.currentTime + delay;
  const osc = c.createOscillator();
  const gain = c.createGain();
  osc.type = type;
  osc.frequency.setValueAtTime(freq, t0);
  if (slideTo) osc.frequency.exponentialRampToValueAtTime(slideTo, t0 + dur);
  gain.gain.setValueAtTime(0.0001, t0);
  gain.gain.exponentialRampToValueAtTime(vol, t0 + 0.012);
  gain.gain.exponentialRampToValueAtTime(0.0001, t0 + dur);
  osc.connect(gain); gain.connect(master);
  osc.start(t0); osc.stop(t0 + dur + 0.03);
}

export const sfx = {
  buy() { tone(440, 0.12, 'triangle', 0.9, 880); tone(660, 0.12, 'triangle', 0.5, 990, 0.06); },
  coin() { tone(988, 0.09, 'square', 0.35); tone(1319, 0.16, 'square', 0.3, null, 0.06); },
  collect() { tone(520, 0.08, 'triangle', 0.8, 760); },
  deposit() { tone(392, 0.1, 'triangle', 0.8, 523); tone(523, 0.14, 'triangle', 0.7, 784, 0.07); },
  merge() { tone(523, 0.1, 'triangle', 0.8); tone(659, 0.1, 'triangle', 0.8, null, 0.07); tone(784, 0.18, 'triangle', 0.9, 1046, 0.14); },
  error() { tone(180, 0.16, 'sawtooth', 0.5, 120); },
  mount() { tone(300, 0.12, 'sine', 0.8, 520); },
  unlock() { tone(523, 0.1, 'triangle', 0.8); tone(659, 0.1, 'triangle', 0.8, null, 0.08); tone(784, 0.1, 'triangle', 0.8, null, 0.16); tone(1046, 0.25, 'triangle', 0.9, null, 0.24); },
};
