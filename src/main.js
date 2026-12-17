import { initThree, threeInfo } from './three.js';

// Entry point: choose the renderer build BEFORE any game module (and three) is
// evaluated, then load the game itself.
async function start() {
  const loadingText = document.getElementById('loading-text');
  if (loadingText) loadingText.textContent = 'Checking your graphics…';

  const info = await initThree();
  console.log('[boot] renderer:', info.reason);
  if (loadingText) {
    loadingText.textContent = info.webgpu
      ? 'Starting WebGPU renderer…'
      : `${info.reason} — loading the farm…`;
  }

  try {
    const game = await import('./game.js');
    await game.boot();
  } catch (err) {
    console.error('[boot] failed', err);
    if (loadingText) {
      loadingText.textContent = 'Could not start the game — see the console for details.';
    }
  }
}

start();
