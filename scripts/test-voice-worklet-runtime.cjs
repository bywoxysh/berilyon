// Deterministic production-worklet failure paths; no browser/npm dependency.
const {readFileSync} = require('node:fs');
const {runInNewContext} = require('node:vm');
const {test} = require('node:test');
const assert = require('node:assert/strict');
const source = readFileSync(require('node:path').join(__dirname,
  '../apps/flutter/web/audio/voice-worklet.js'), 'utf8').replace(/^import .*;\n/, '');
function fixture() {
  let Processor, destroyed = 0, freed = 0, broken = false;
  const messages = [];
  const module = {HEAPF32: new Float32Array(1024), _rnnoise_create: () => 1,
    _malloc: () => 4, _rnnoise_destroy: () => destroyed++, _free: () => freed++,
    _rnnoise_process_frame: () => { if (broken) throw new Error('WASM trap'); return .1; }};
  runInNewContext(source, {sampleRate: 48000, createModule: () => module,
    AudioWorkletProcessor: class { constructor() {this.port = {postMessage: m => messages.push(structuredClone(m))};} },
    registerProcessor: (name, type) => {Processor = type;},
  });
  const processor = new Processor({processorOptions: {strong: true, revision: 9}});
  const input = [[new Float32Array(128).fill(.1)]];
  const output = [[new Float32Array(128)]];
  return {processor, messages, input, output, breakDsp: () => {broken = true;},
    released: () => ({destroyed, freed})};
}
test('real block telemetry is bounded and normalized; no invented callback CPU timing', () => {
  const f = fixture();
  for (let i = 0; i < 400; i++) assert.equal(f.processor.process(f.input, f.output), true);
  assert.equal(f.messages.length, 1); // Only startup; no allocations/messages per render callback.
  f.processor.port.onmessage({data: 'diagnostics'});
  const data = f.messages.filter(m => m.type === 'diagnostics');
  assert.equal(data.length, 1);
  const last = data.at(-1);
  assert.equal(last.successfulBlocks, 106);
  assert.equal(last.revision, 9); assert.equal(last.strong, true);
  assert.ok(Math.abs(last.inputRms - .1) < 1e-6);
  assert.equal(last.vad, .1); assert.equal(last.gateOpen, false);
  assert.ok(last.gateGain < .02);
  assert.equal(last.callbackMicros, null);
});
test('runtime WASM failure silences block, reports fault and releases state', () => {
  const f = fixture();
  for (let i = 0; i < 4; i++) f.processor.process(f.input, f.output);
  f.breakDsp();
  let running = true;
  for (let i = 0; i < 4 && running; i++) running = f.processor.process(f.input, f.output);
  assert.equal(running, false);
  assert.ok(f.output[0][0].every(x => x === 0));
  const fault = f.messages.at(-1);
  assert.equal(fault.type, 'fault'); assert.equal(fault.error, 'WASM trap');
  assert.equal(fault.failedBlocks, 1); assert.equal(fault.runtimeErrors, 1);
  assert.equal(fault.successfulBlocks, 1);
  assert.deepEqual(f.released(), {destroyed: 1, freed: 1});
});
test('unsupported format and explicit shutdown are observable and release once', () => {
  const f = fixture();
  assert.equal(f.processor.process([[new Float32Array(128), new Float32Array(128)]], f.output), false);
  assert.equal(f.messages.at(-1).unsupportedFormats, 1);
  const closed = fixture();
  closed.processor.port.onmessage({data: 'close'});
  assert.equal(closed.processor.process(closed.input, closed.output), false);
  assert.deepEqual(closed.released(), {destroyed: 1, freed: 1});
});
