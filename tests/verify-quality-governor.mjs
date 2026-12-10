import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';

const html = await readFile('index.html', 'utf8');
const marker = 'function updateAdaptiveQuality(frameElapsed){';
const start = html.indexOf(marker);
const end = html.indexOf('\nlet qLevel=', start);
assert.ok(start >= 0 && end > start, 'Adaptive quality governor must remain in the renderer.');

const functionSource = html.slice(start, end);

function createGovernor(config) {
  let resizeCount = 0;
  let applyCount = 0;
  const renderer = { pixelRatio: 0, setPixelRatio(value) { this.pixelRatio = value; } };
  const factory = new Function(
    'config', 'renderer', 'resize', 'applyQLevel',
    [
      'const MAX_DPR = config.maxDpr;',
      'const DPR_FLOOR = config.floor;',
      'const ULTRA = config.ultra;',
      'let adaptiveDPR = config.startDpr;',
      'let adaptiveQTime = 0, slowTime = 0, fastTime = 0;',
      'let dprHold = 0, dprUp = 0, qLevel = config.startQLevel ?? 0, qCalm = 0, qFloor = config.qualityFloor ?? 0, shadowSkip = 1;',
      functionSource,
      'return {',
      '  step: updateAdaptiveQuality,',
      '  state: () => ({ adaptiveDPR, qLevel, shadowSkip, adaptiveQTime, slowTime, fastTime }),',
      '  metrics: () => ({ resizeCount, applyCount })',
      '};'
    ].join('\n')
  );
  const governor = factory(config, renderer, () => { resizeCount++; }, () => { applyCount++; });
  return { ...governor, metrics: () => ({ resizeCount, applyCount }) };
}

const slow = createGovernor({ maxDpr: 2.8, startDpr: 2.8, floor: 1, ultra: true });
for (let frame = 0; frame < 400 && slow.state().qLevel < 2; frame++) slow.step(.1);
assert.ok(slow.state().adaptiveDPR <= 1.001, 'Severe 10 FPS load should reduce render scale to its floor.');
assert.equal(slow.state().qLevel, 2, 'Ultra mode should reduce secondary scene load after render scale reaches its floor.');
assert.ok(slow.metrics().resizeCount > 0, 'Changing render scale must resize the renderer.');
assert.ok(slow.metrics().applyCount >= 2, 'The governor should apply both Ultra scene quality reductions.');

const extremeSlow = createGovernor({ maxDpr: 2.8, startDpr: 2.8, floor: 1, ultra: true });
for (let frame = 0; frame < 80 && extremeSlow.state().qLevel < 2; frame++) extremeSlow.step(.4);
assert.equal(extremeSlow.state().qLevel, 2, 'Sustained 2.5 FPS must still trigger quality reduction.');

const beforeWake = slow.state().adaptiveDPR;
const beforeWakeLevel = slow.state().qLevel;
slow.step(1.5);
assert.equal(slow.state().adaptiveDPR, beforeWake, 'Returning after a long background pause must not reduce render scale.');
assert.equal(slow.state().qLevel, beforeWakeLevel, 'Returning after a long background pause must not reduce scene quality.');

const fast = createGovernor({ maxDpr: 2, startDpr: 1, floor: 1, ultra: false, startQLevel: 2 });
for (let frame = 0; frame < 1800; frame++) fast.step(1 / 60);
assert.ok(fast.state().adaptiveDPR > 1.05, 'A sustained fast frame rate should gradually restore render resolution.');
assert.equal(fast.state().qLevel, 0, 'A sustained fast frame rate should restore the scene quality levels.');
assert.ok(fast.metrics().applyCount >= 2, 'Scene quality restoration should invoke the quality applier.');

console.log('PASS: adaptive quality handles 10 FPS and 2.5 FPS, ignores long tab wake-ups, and recovers gradually.');
