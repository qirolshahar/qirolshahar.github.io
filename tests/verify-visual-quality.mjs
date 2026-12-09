import { chromium } from 'playwright';
import { mkdir } from 'node:fs/promises';

await mkdir('artifacts', { recursive: true });
const pageErrors = [];
const failedQualityRequests = [];
const browser = await chromium.launch({
  headless: true,
  args: ['--no-sandbox', '--use-gl=swiftshader', '--enable-webgl',
    '--ignore-gpu-blocklist', '--enable-unsafe-swiftshader']
});

try {
  const page = await browser.newPage({
    viewport: { width: 1600, height: 900 },
    deviceScaleFactor: 1
  });
  page.on('pageerror', error => pageErrors.push(error.message));
  /* Use local fallback fonts in CI; remote web fonts can leave document.fonts.ready pending forever. */
  await page.route(/fonts\\.(googleapis|gstatic)\\.com/, route => route.abort());
  page.on('requestfailed', request => {
    if (request.url().includes('/assets/tex/') ||
        request.url().includes('/assets/vehicles/openx/')) {
      failedQualityRequests.push(request.url() + ': ' +
        (request.failure()?.errorText || 'request failed'));
    }
  });

  const response = await page.goto('http://127.0.0.1:4173/?q=ultra&smoke=1&visual-check=1', {
    waitUntil: 'domcontentloaded',
    timeout: 30000
  });
  if (!response?.ok()) throw new Error('Game returned HTTP ' + response?.status());

  await page.waitForFunction(
    () => window.__game && typeof window.__visualQualityStats === 'function',
    null,
    { timeout: 45000 }
  );
  const initialStats = await page.evaluate(() => window.__visualQualityStats());
  if (!initialStats.ultra) throw new Error('The test did not enter ULTRA mode.');
  if (initialStats.bufferWidth < 3840 || initialStats.bufferHeight < 2160) {
    throw new Error('ULTRA did not initially request a 3840x2160 drawing buffer: ' +
      JSON.stringify(initialStats));
  }

  await page.waitForFunction(
    () => window.__pilotCityReady === true &&
      window.__pilotCityStats?.loaded === 552 &&
      window.__pilotCityStats?.failed === 0,
    null,
    { timeout: 180000 }
  );
  await page.waitForFunction(() => window.__realAssetsReady === true, null, { timeout: 120000 });
  await page.waitForFunction(() => {
    const stats = window.__visualQualityStats?.();
    return stats && stats.surfaceMaps &&
      stats.surfaceMaps.asphaltColor > 0 &&
      stats.surfaceMaps.asphaltNormal > 0 &&
      stats.surfaceMaps.pavingColor > 0 &&
      stats.surfaceMaps.pavingNormal > 0;
  }, null, { timeout: 60000 });
  await page.waitForFunction(() => window.__qualityEnvReady === true, null, { timeout: 60000 });

  const detail = await page.evaluate(() => {
    const game = window.__game;
    const stats = window.__visualQualityStats();
    const hero = game.CARS.find(car => car.heroShowcase);
    let paint = null, glass = null, shadowMeshes = 0, carMeshes = 0;
    if (hero?.m?.group) {
      hero.m.group.traverse(node => {
        if (!node.isMesh) return;
        carMeshes++;
        if (node.castShadow) shadowMeshes++;
        const materials = Array.isArray(node.material) ? node.material : [node.material];
        for (const material of materials) {
          if (!material) continue;
          const name = material.name || '';
          if (!paint && /Body/.test(name) && !/Glass/.test(name)) {
            paint = { roughness: material.roughness, metalness: material.metalness,
              hasMap: !!material.map };
          }
          if (!glass && /Glass/.test(name)) {
            glass = { roughness: material.roughness, metalness: material.metalness,
              opacity: material.opacity, transparent: material.transparent };
          }
        }
      });
    }
    return {
      stats,
      heroCarModel: hero?.m?.vehId || null,
      heroCarIsDetailed: !!hero?.m?.real,
      carMeshes,
      shadowMeshes,
      paint,
      glass,
      pbrSurfaceMaps: stats.surfaceMaps,
      city: game.__pilotCityStats || window.__pilotCityStats
    };
  });

  if (!detail.stats.shadows) throw new Error('ULTRA shadow map is disabled.');
  if (!detail.heroCarModel || detail.carMeshes < 1) {
    throw new Error('The hero car did not load its real OpenX 3D model.');
  }
  if (detail.shadowMeshes < 1) throw new Error('The nearby hero car has no shadow-casting meshes.');
  if (!detail.paint || detail.paint.roughness < 0.3 || detail.paint.roughness > 0.7) {
    throw new Error('Car paint material is not using the new realistic roughness range: ' +
      JSON.stringify(detail.paint));
  }
  if (!detail.glass || detail.glass.roughness < 0.1 || detail.glass.metalness > 0.25) {
    throw new Error('Car glazing did not receive the more natural glass material settings: ' +
      JSON.stringify(detail.glass));
  }
  if (detail.pbrSurfaceMaps.asphaltNormal < 256 ||
      detail.pbrSurfaceMaps.pavingNormal < 256 ||
      detail.pbrSurfaceMaps.pavingColor < 256) {
    throw new Error('The asphalt/paving PBR maps are missing or too small: ' +
      JSON.stringify(detail.pbrSurfaceMaps));
  }
  if (pageErrors.length) throw new Error('JavaScript page errors: ' + pageErrors.join(' | '));
  if (failedQualityRequests.length) {
    throw new Error('Texture or vehicle model requests failed: ' + failedQualityRequests.join(' | '));
  }

  await page.screenshot({ path: 'artifacts/visual-quality-ultra-menu.png' });
  if (await page.locator('#menu').isVisible()) {
    if (await page.locator('#nick').count()) await page.locator('#nick').fill('VisualCheck');
    await page.locator('#go').click({ timeout: 15000, force: true, noWaitAfter: true });
    await page.waitForFunction(() => window.__game?.S?.state === 'play', null, { timeout: 25000 });
    await page.waitForTimeout(1800);
    await page.screenshot({ path: 'artifacts/visual-quality-ultra-gameplay.png' });
  }

  const finalStats = await page.evaluate(() => window.__visualQualityStats());
  console.log('PASS: full-city GLBs, high-resolution PBR ground maps, realistic car materials/shadows, and measured ULTRA render verified.');
  console.log(JSON.stringify({
    initialStats,
    finalStats,
    heroCarModel: detail.heroCarModel,
    heroCarIsDetailed: detail.heroCarIsDetailed,
    carMeshes: detail.carMeshes,
    shadowMeshes: detail.shadowMeshes,
    paint: detail.paint,
    glass: detail.glass,
    pbrSurfaceMaps: detail.pbrSurfaceMaps
  }, null, 2));
} finally {
  await browser.close();
}
