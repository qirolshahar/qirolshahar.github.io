import { chromium } from 'playwright';
import { mkdir } from 'node:fs/promises';

await mkdir('artifacts', { recursive: true });

const errors = [];
const failedRequests = [];
const browser = await chromium.launch({
  headless: true,
  args: ['--no-sandbox', '--use-gl=swiftshader', '--enable-webgl', '--ignore-gpu-blocklist', '--enable-unsafe-swiftshader']
});

try {
  const page = await browser.newPage({ viewport: { width: 1440, height: 900 } });
  page.on('pageerror', error => errors.push(error.message));
  page.on('requestfailed', request => {
    const url = request.url();
    if (url.includes('/assets/models/city-pilot/')) {
      failedRequests.push(url + ': ' + (request.failure()?.errorText || 'request failed'));
    }
  });

  const response = await page.goto('http://127.0.0.1:4173/?smoke=1', {
    waitUntil: 'domcontentloaded',
    timeout: 30000
  });
  if (!response?.ok()) throw new Error('Game page returned HTTP ' + response?.status());

  await page.waitForFunction(
    () => window.__game && window.__pilotCityReady === true,
    null,
    { timeout: 150000 }
  );

  const result = await page.evaluate(() => {
    const stats = window.__pilotCityStats || null;
    const game = window.__game;
    const anchors = [];
    game.scene.traverse(object => {
      if (!object.userData?.realisticCityAsset) return;
      const box = new THREE.Box3().setFromObject(object);
      let meshes = 0, mapped = 0;
      object.traverse(child => {
        if (!child.isMesh) return;
        meshes++;
        const mats = Array.isArray(child.material) ? child.material : [child.material];
        if (mats.some(material => !!material?.map)) mapped++;
      });
      anchors.push({
        key: object.userData.realisticCityAsset,
        visible: object.visible,
        meshes,
        mappedMaterials: mapped,
        width: +(box.max.x - box.min.x).toFixed(2),
        height: +(box.max.y - box.min.y).toFixed(2),
        depth: +(box.max.z - box.min.z).toFixed(2)
      });
    });
    return { stats, anchors };
  });

  const expected = [
    'modern_apartment',
    'brick_apartment',
    'apartment_tower',
    'korean_villa',
    'barber_shop',
    'large_city_hospital',
    'modern_gas_station'
  ];
  if (!result.stats || result.stats.loaded !== 7 || result.stats.failed !== 0) {
    throw new Error('Expected 7 loaded GLB models with zero failures: ' + JSON.stringify(result.stats));
  }
  const keys = result.anchors.map(model => model.key).sort();
  if (keys.length !== expected.length || expected.some(key => !keys.includes(key))) {
    throw new Error('Not all seven model groups are present in the live Three.js scene: ' + JSON.stringify(keys));
  }
  for (const model of result.anchors) {
    if (!model.visible || model.meshes < 1 || model.mappedMaterials < 1 ||
        model.width <= 0 || model.height <= 0 || model.depth <= 0) {
      throw new Error('Invalid or untextured model in scene: ' + JSON.stringify(model));
    }
  }
  if (errors.length) throw new Error('Browser JavaScript errors: ' + errors.join(' | '));
  if (failedRequests.length) throw new Error('Failed city-pilot model requests: ' + failedRequests.join(' | '));

  await page.screenshot({ path: 'artifacts/realistic-city-pilot-menu.png' });
  console.log('PASS: seven textured CC0 GLB models loaded into the live game scene.');
  console.log(JSON.stringify(result, null, 2));
} finally {
  await browser.close();
}
