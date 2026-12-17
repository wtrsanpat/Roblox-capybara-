import { THREE, threeInfo } from './three.js';

export async function createRenderer(container) {
  const useGPU = threeInfo().webgpu;
  let renderer;
  let isWebGPU = false;

  if (useGPU) {
    try {
      renderer = new THREE.WebGPURenderer({ antialias: true });
      await renderer.init();
      isWebGPU = !renderer.backend?.isWebGLBackend;
    } catch (err) {
      console.warn('[renderer] WebGPU init failed, falling back to WebGL 2:', err);
      try { renderer?.dispose?.(); } catch { /* ignore */ }
      renderer = null;
    }
  }
  if (!renderer) {
    renderer = new THREE.WebGLRenderer({ antialias: true, powerPreference: 'high-performance' });
    isWebGPU = false;
    renderer.outputColorSpace = THREE.SRGBColorSpace;
  }

  renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 2));
  renderer.setSize(window.innerWidth, window.innerHeight);
  renderer.shadowMap.enabled = true;
  renderer.shadowMap.type = THREE.PCFSoftShadowMap;
  renderer.toneMapping = THREE.ACESFilmicToneMapping;
  renderer.toneMappingExposure = 1.05;
  renderer.domElement.style.display = 'block';
  renderer.domElement.style.width = '100%';
  renderer.domElement.style.height = '100%';
  container.appendChild(renderer.domElement);

  const scene = new THREE.Scene();
  scene.background = new THREE.Color(0x9fdcff);
  scene.fog = new THREE.Fog(0xbdeaff, 110, 320);

  const camera = new THREE.PerspectiveCamera(52, window.innerWidth / window.innerHeight, 0.1, 900);
  camera.position.set(0, 16, 22);

  // Sky dome with a soft vertical gradient.
  const skyCanvas = document.createElement('canvas');
  skyCanvas.width = 16; skyCanvas.height = 256;
  const sctx = skyCanvas.getContext('2d');
  const grad = sctx.createLinearGradient(0, 0, 0, 256);
  grad.addColorStop(0.0, '#4fb7f5');
  grad.addColorStop(0.42, '#7fd0ff');
  grad.addColorStop(0.72, '#c9efff');
  grad.addColorStop(1.0, '#ffe9f4');
  sctx.fillStyle = grad;
  sctx.fillRect(0, 0, 16, 256);
  const skyTex = new THREE.CanvasTexture(skyCanvas);
  skyTex.colorSpace = THREE.SRGBColorSpace;
  const sky = new THREE.Mesh(
    new THREE.SphereGeometry(520, 24, 16),
    new THREE.MeshBasicMaterial({ map: skyTex, side: THREE.BackSide, fog: false, depthWrite: false }),
  );
  sky.frustumCulled = false;
  scene.add(sky);

  const hemi = new THREE.HemisphereLight(0xe6f6ff, 0x7aa65a, 1.5);
  scene.add(hemi);

  const sun = new THREE.DirectionalLight(0xfff3d6, 2.6);
  sun.position.set(46, 70, 34);
  sun.target.position.set(0, 0, -10);
  sun.castShadow = true;
  sun.shadow.mapSize.set(2048, 2048);
  sun.shadow.camera.left = -62;
  sun.shadow.camera.right = 62;
  sun.shadow.camera.top = 62;
  sun.shadow.camera.bottom = -62;
  sun.shadow.camera.near = 1;
  sun.shadow.camera.far = 240;
  sun.shadow.bias = -0.0007;
  sun.shadow.normalBias = 0.025;
  scene.add(sun);
  scene.add(sun.target);

  const fill = new THREE.DirectionalLight(0xbfe4ff, 0.55);
  fill.position.set(-40, 30, -50);
  scene.add(fill);

  function resize() {
    const w = window.innerWidth, h = window.innerHeight;
    camera.aspect = w / h;
    camera.updateProjectionMatrix();
    renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 2));
    renderer.setSize(w, h);
  }
  window.addEventListener('resize', resize);

  return { renderer, scene, camera, sun, sky, isWebGPU, resize };
}
