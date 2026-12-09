import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';

const html = await readFile('index.html', 'utf8');
const marker = 'function updateAdaptiveQuality(frameElapsed){';
const start = html.indexOf(marker);
const end = html.indexOf('\nlet qLevel=', start);
assert.ok(start >= 0 && end > start, 'Adaptive quality governor must remain in the renderer.');

const functionSource = html.slice(start, end);
const renderer = { pixelRatio: 0, setPixelRatio(value) { this.pixelRatio = value; } };
let resizeCount = 0;
let applyCount = 0;

function createGovernor(config) {
  const factory = new Function(
    'config', 'renderer', 'resize', 'applyQLevel',
    [
      'const MAX_DPR = config.maxDpr;',
      'const DPR_FLOOR = config.floor;',
      'const ULTRA = config.ultra;',
      'let adaptiveDPR = config.startDpr;',
      'let adaptiveQTime = 0, slowTime = 0, fastTime = 0;',
      'let dprHold = 0, dprUp = 0, qLevel = 0, qCalm = 0, qFloor = 0, shadowSkip = 1;',
      functionSource,
      'return {',
      '  step: updateAdaptiveQuality,',
      '  state: () => ({ adaptiveDPR, qLevel, shadowSkip, adaptiveQTime, slowTime, fastTime })',
      '};'
    ].join('\n')
  );
  return factory(config, renderer, () => { resizeCount++; }, () => { applyCount++; });
}

const slow = createGovernor({ maxDpr: 2.8, startDpr: 2.8, floor: 1, ultra: true });
for (let frame = 0; frame < 400 && slow.state().qLevel < 2; frame++) slow.step(.1);
assert.ok(slow.state().adaptiveDPR <= 1.001, 'Severe 10 FPS load should reduce render scale to its floor.');
assert.equal(slow.state().qLevel, 2, 'Ultra mode should reduce secondary scene load after render scale reaches its floor.');
assert.ok(resizeCount > 0, 'Changing render scale must resize the renderer.');

const beforeWake = slow.state().adaptiveDPR;
slow.step(.8);
assert.equal(slow.state().adaptiveDPR, beforeWake, 'Returning from a background tab must not be mistaken for GPU slowdown.');

const fast = createGovernor({ maxDpr: 2, startDpr: 1, floor: 1, ultra: false });
for (let frame = 0; frame < 1800; frame++) fast.step(1 / 60);
assert.ok(fast.state().adaptiveDPR > 1.05, 'A sustained fast frame rate should gradually restore render resolution.');
assert.ok(applyCount > 0, 'The governor should also be able to restore scene quality levels.');

console.log('PASS: Ultra quality reacts to real frame intervals, handles severe stalls, ignores tab wake-ups, and recovers gradually.');
