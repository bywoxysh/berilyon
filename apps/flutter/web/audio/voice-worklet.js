import createModule from './rnnoise-sync.js';

// 48 kHz mono PCM; RNNoise consumes 480 samples while AudioWorklet supplies
// 128. Bounded rings keep their independent frame sizes from changing pitch.
class VoiceWorklet extends AudioWorkletProcessor {
  constructor(options) {
    super();
    this.strong = options?.processorOptions?.strong === true;
    if (sampleRate !== 48000) throw new Error('Voice filter requires 48 kHz.');
    this.module = createModule();
    this.state = this.module._rnnoise_create(0);
    this.buffer = this.module._malloc(480 * 4);
    if (!this.state || !this.buffer) {
      if (this.state) this.module._rnnoise_destroy(this.state);
      if (this.buffer) this.module._free(this.buffer);
      throw new Error('Cannot allocate voice filter.');
    }
    this.input = new Float32Array(2048);
    this.output = new Float32Array(2048);
    this.inputRead = 0; this.inputWrite = 0;
    this.outputRead = 0; this.outputWrite = 480;
    this.gain = 1; this.hold = 0; this.closed = false;
    this.telemetry = {type: 'diagnostics', state: 'starting',
      revision: options?.processorOptions?.revision ?? 0, strong: this.strong,
      rate: 48000, channels: 1, successfulBlocks: 0, failedBlocks: 0,
      unsupportedFormats: 0, runtimeErrors: 0, vad: 0,
      inputRms: 0, outputRms: 0, gateGain: 1, gateOpen: false,
      callbackMicros: null};
    // Some AudioWorklet globals do not expose performance.now. Report null
    // instead of presenting render-frame time as measured callback CPU time.
    this.clock = typeof performance !== 'undefined' ? performance : null;
    this.port.onmessage = ({data}) => {
      if (data === 'close') this.closed = true;
      if (data === 'diagnostics') this.port.postMessage(this.telemetry);
    };
    this.port.postMessage('ready');
  }
  release() {
    if (this.state) this.module._rnnoise_destroy(this.state);
    if (this.buffer) this.module._free(this.buffer);
    this.state = 0; this.buffer = 0;
  }
  process(inputs, outputs) {
    const started = this.clock?.now();
    try { return this.processAudio(inputs, outputs, started); }
    catch (error) {
      for (const channel of outputs[0] || []) channel.fill(0);
      this.telemetry.failedBlocks++;
      this.telemetry.runtimeErrors++;
      this.telemetry.type = 'fault'; this.telemetry.state = 'fault';
      this.telemetry.error = String(error?.message || error);
      this.port.postMessage(this.telemetry);
      this.release();
      return false;
    }
  }
  processAudio(inputs, outputs, started) {
    if (this.closed) {
      this.release();
      return false;
    }
    const input = inputs[0]?.[0];
    const output = outputs[0]?.[0];
    if (!output) return true;
    if (!input) { output.fill(0); return true; }
    if (inputs[0].length !== 1 || outputs[0].length !== 1 ||
        input.length !== output.length || output.length > 480) {
      this.telemetry.unsupportedFormats++;
      throw new Error('Unsupported AudioWorklet audio format/block.');
    }
    for (let i = 0; i < output.length; i++) {
      const value = input?.[i] ?? 0;
      this.input[this.inputWrite++ & 2047] = Number.isFinite(value) ? Math.max(-1, Math.min(1, value)) * 32768 : 0;
    }
    while (this.inputWrite - this.inputRead >= 480) {
      const offset = this.buffer >> 2;
      const heap = this.module.HEAPF32;
      let inputEnergy = 0, outputEnergy = 0;
      for (let i = 0; i < 480; i++) {
        const sample = this.input[this.inputRead++ & 2047];
        heap[offset + i] = sample;
        inputEnergy += sample * sample;
      }
      const probability = this.module._rnnoise_process_frame(this.state, this.buffer, this.buffer);
      if (!Number.isFinite(probability)) throw new Error('RNNoise returned an invalid VAD score.');
      const threshold = this.strong ? (this.hold > 0 ? 0.35 : 0.65) : 0.2;
      if (probability >= threshold) this.hold = this.strong ? 12 : 20;
      else if (this.hold > 0) this.hold--;
      const target = this.hold > 0 ? 1 : (this.strong ? 0.015 : 0.12);
      for (let i = 0; i < 480; i++) {
        this.gain += (target - this.gain) * (target > this.gain ? 0.015 : (this.strong ? 0.00025 : 0.00014));
        const sample = heap[offset + i] / 32768 * this.gain;
        const clean = Number.isFinite(sample) ? Math.max(-1, Math.min(1, sample)) : 0;
        this.output[this.outputWrite++ & 2047] = clean;
        outputEnergy += clean * clean;
      }
      const t = this.telemetry;
      t.successfulBlocks++; t.state = 'running'; t.vad = probability;
      t.inputRms = Math.sqrt(inputEnergy / 480) / 32768;
      t.outputRms = Math.sqrt(outputEnergy / 480);
      t.gateGain = this.gain; t.gateOpen = this.hold > 0;
    }
    for (let i = 0; i < output.length; i++) {
      output[i] = this.outputRead < this.outputWrite ? this.output[this.outputRead++ & 2047] : 0;
    }
    if (this.clock) this.telemetry.callbackMicros = (this.clock.now() - started) * 1000;
    // Telemetry is read via a low-frequency port event, outside Process. No
    // per-render-callback messages, objects, logs or audio-buffer allocation.
    return true;
  }
}
registerProcessor('berilyon-voice', VoiceWorklet);
