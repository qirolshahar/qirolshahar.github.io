import { chromium } from 'playwright';
import { mkdir } from 'node:fs/promises';

await mkdir('artifacts', { recursive: true });

const pageErrors = [];
const modelRequestFailures = [];
const browser = await chromium.launch({
  headless: true,
  args: ['--no-sandbox', '--use-gl=swiftshader', '--enable-webgl', '--ignore-gpu-blocklist', '--enable-unsafe-swiftshader']
});

try {
  const page = await browser.newPage({ viewport: { width: 1600, height: 1000 }, deviceScaleFactor: 1 });
  page.on('pageerror', error => pageErrors.push(error.message));
  // Remote web fonts may never finish in headless CI; use local fallback fonts for screenshots.
  await page.route(/fonts\.(googleapis|gstatic)\.com/, route => route.abort());
  page.on('requestfailed', request => {
    if (request.url().includes('/assets/models/modern-city/')) {
      modelRequestFailures.push(request.url() + ': ' + (request.failure()?.errorText || 'request failed'));
    }
  });

  const response = await page.goto('http://127.0.0.1:4173/?modern-city-test=1', {
    waitUntil: 'domcontentloaded',
    timeout: 30000
  });
  if (!response?.ok()) throw new Error('Game returned HTTP ' + response?.status());

  await page.waitForFunction(
    () => window.__game && window.__pilotCityReady === true,
    null,
    { timeout: 180000 }
  );

  const result = await page.evaluate(() => {
    const stats = window.__pilotCityStats || null;
    const scene = window.__game?.scene;
    const models = [];
    let totalMeshes = 0;
    let texturedMeshes = 0;
    if (scene) {
      scene.traverse(object => {
        if (!object.userData?.realisticCityAsset) return;
        let meshCount = 0;
        let texturedCount = 0;
        let uvCount = 0;
        let triangleCount = 0;
        object.traverse(child => {
          if (!child.isMesh) return;
          meshCount++;
          totalMeshes++;
          const position = child.geometry?.attributes?.position;
          const index = child.geometry?.index;
          triangleCount += index ? index.count / 3 : (position ? position.count / 3 : 0);
          if (child.geometry?.attributes?.uv) uvCount++;
          const materials = Array.isArray(child.material) ? child.material : [child.material];
          if (materials.some(material => !!material?.map)) {
            texturedCount++;
            texturedMeshes++;
          }
        });
        const box = new THREE.Box3().setFromObject(object);
        models.push({
          key: object.userData.realisticCityAsset,
          file: object.userData.assetFile,
          zone: object.userData.cityZone,
          meshes: meshCount,
          texturedMeshes: texturedCount,
          uvMeshes: uvCount,
          triangles: Math.round(triangleCount),
          width: +(box.max.x - box.min.x).toFixed(2),
          height: +(box.max.y - box.min.y).toFixed(2),
          depth: +(box.max.z - box.min.z).toFixed(2)
        });
      });
    }
    return {
      stats,
      modelsInScene: models.length,
      totalMeshes,
      texturedMeshes,
      uniqueFilesInScene: [...new Set(models.map(model => model.file))].sort(),
      zoneInstances: {
        down: models.filter(model => model.zone === 'down').length,
        mid: models.filter(model => model.zone === 'mid').length,
        out: models.filter(model => model.zone === 'out').length,
        special: models.filter(model => model.zone === 'special').length
      },
      invalidModels: models.filter(model =>
        model.meshes < 8 || model.triangles < 1500 || model.uvMeshes < 1 ||
        model.texturedMeshes < 1 || model.width <= 0 || model.height <= 0 || model.depth <= 0
      ).slice(0, 20)
    };
  });

  const stats = result.stats;
  if (!stats) throw new Error('City loading did not publish its stats.');
  if (stats.loaded !== 552 || stats.failed !== 0 || stats.modelInstances !== 552) {
    throw new Error('Expected all 552 city building lots to load with zero failures: ' + JSON.stringify(stats));
  }
  if (stats.regularBuildings !== 541 || stats.specialBuildings !== 8 || stats.gasStations !== 3) {
    throw new Error('Unexpected city coverage counts: ' + JSON.stringify(stats));
  }
  if (stats.uniqueAssetsLoaded !== 11 || stats.uniqueAssetsExpected !== 11) {
    throw new Error('All eleven modern architectural templates must preload: ' + JSON.stringify(stats));
  }
  if (result.modelsInScene !== 552 || result.texturedMeshes < 552 || result.invalidModels.length) {
    throw new Error('Some modern building instances are missing geometry or embedded textures: ' + JSON.stringify({
      modelsInScene: result.modelsInScene,
      texturedMeshes: result.texturedMeshes,
      invalidModels: result.invalidModels
    }));
  }
  if (result.zoneInstances.down < 1 || result.zoneInstances.mid < 1 ||
      result.zoneInstances.out < 1 || result.zoneInstances.special < 8) {
    throw new Error('The model distribution is missing one or more city zones: ' + JSON.stringify(result.zoneInstances));
  }
  if (pageErrors.length) throw new Error('Browser JavaScript errors: ' + pageErrors.join(' | '));
  if (modelRequestFailures.length) throw new Error('Modern model request failures: ' + modelRequestFailures.join(' | '));

  // Screenshot capture is optional: software-rendered CI can take longer than a test timeout.
  if (process.env.QS_CAPTURE_VISUALS === '1') {
    await page.screenshot({ path: 'artifacts/modern-city-full-map-menu.png', timeout: 120000 });
    if (await page.locator('#menu').isVisible()) {
      const nick = page.locator('#nick');
      if (await nick.count()) await nick.fill('ModernCityTest');
      await page.locator('#go').click({ timeout: 15000, force: true, noWaitAfter: true });
      await page.waitForFunction(() => window.__game?.S?.state === 'play', null, { timeout: 25000 });
      await page.waitForTimeout(1800);
      await page.screenshot({ path: 'artifacts/modern-city-in-game.png', timeout: 120000 });
    }
  }

  console.log('PASS: all 552 full-city building sites use one of eleven modern textured GLB models.');
  console.log(JSON.stringify({
    stats,
    modelsInScene: result.modelsInScene,
    totalMeshes: result.totalMeshes,
    texturedMeshes: result.texturedMeshes,
    geometrySample: result.invalidModels,
    uniqueFilesInScene: result.uniqueFilesInScene,
    zoneInstances: result.zoneInstances
  }, null, 2));
} finally {
  await browser.close();
}
