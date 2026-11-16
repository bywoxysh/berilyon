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
    if (!this.state || !this.buffer) throw new Error('Cannot allocate voice filter.');
    this.input = new Float32Array(2048);
    this.output = new Float32Array(2048);
    this.inputRead = 0; this.inputWrite = 0;
    this.outputRead = 0; this.outputWrite = 480;
    this.gain = 1; this.hold = 0; this.closed = false;
    this.port.onmessage = ({data}) => {
      if (data === 'close') this.closed = true;
    };
    this.port.postMessage('ready');
  }
  process(inputs, outputs) {
    if (this.closed) {
      this.module._rnnoise_destroy(this.state);
      this.module._free(this.buffer);
      return false;
    }
    const input = inputs[0]?.[0];
    const output = outputs[0]?.[0];
    if (!output) return true;
    for (let i = 0; i < output.length; i++) {
      const value = input?.[i] ?? 0;
      this.input[this.inputWrite++ & 2047] = Number.isFinite(value) ? Math.max(-1, Math.min(1, value)) * 32768 : 0;
    }
    while (this.inputWrite - this.inputRead >= 480) {
      const offset = this.buffer >> 2;
      const heap = this.module.HEAPF32;
      for (let i = 0; i < 480; i++) heap[offset + i] = this.input[this.inputRead++ & 2047];
      const probability = this.module._rnnoise_process_frame(this.state, this.buffer, this.buffer);
      const threshold = this.strong ? (this.hold > 0 ? 0.35 : 0.65) : 0.2;
      if (probability >= threshold) this.hold = this.strong ? 12 : 20;
      else if (this.hold > 0) this.hold--;
      const target = this.hold > 0 ? 1 : (this.strong ? 0.015 : 0.12);
      for (let i = 0; i < 480; i++) {
        this.gain += (target - this.gain) * (target > this.gain ? 0.015 : (this.strong ? 0.00025 : 0.00014));
        const sample = heap[offset + i] / 32768 * this.gain;
        this.output[this.outputWrite++ & 2047] = Number.isFinite(sample) ? Math.max(-1, Math.min(1, sample)) : 0;
      }
    }
    for (let i = 0; i < output.length; i++) {
      output[i] = this.outputRead < this.outputWrite ? this.output[this.outputRead++ & 2047] : 0;
    }
    return true;
  }
}
registerProcessor('berilyon-voice', VoiceWorklet);
