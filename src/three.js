// Loads the right Three.js build at runtime.
// WebGPU is the primary target, but `three/webgpu` accesses WebCodecs (VideoFrame)
// at module-evaluation time, so it must only be imported when the browser really
// supports it. Otherwise we fall back to the standard WebGL 2 build.
let T = null;
let info = { webgpu: false, reason: 'not initialised' };

export const THREE = new Proxy({}, {
  get(_, prop) {
    if (!T) throw new Error('[three] initThree() must finish before using THREE');
    return T[prop];
  },
});

export function threeInfo() { return info; }

export async function initThree() {
  const hasGPU = typeof navigator !== 'undefined' && !!navigator.gpu;
  const hasVideoFrame = typeof VideoFrame !== 'undefined';

  if (hasGPU && hasVideoFrame) {
    try {
      // Make sure an adapter is actually available before committing to WebGPU.
      let adapter = null;
      try { adapter = await navigator.gpu.requestAdapter(); } catch { adapter = null; }
      if (adapter) {
        const mod = await import('three/webgpu');
        if (mod.WebGPURenderer) {
          T = mod;
          info = { webgpu: true, reason: 'WebGPU' };
          return info;
        }
      }
      info = { webgpu: false, reason: 'No WebGPU adapter — using WebGL 2' };
    } catch (err) {
      console.warn('[three] WebGPU build failed to load, falling back to WebGL 2:', err);
      info = { webgpu: false, reason: 'WebGPU build unavailable — using WebGL 2' };
    }
  } else {
    info = {
      webgpu: false,
      reason: !hasGPU ? 'WebGPU not supported in this browser' : 'WebCodecs unavailable — using WebGL 2',
    };
  }

  const mod = await import('three');
  T = mod;
  return info;
}
