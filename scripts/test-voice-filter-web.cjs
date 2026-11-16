// NODE_PATH may point to an existing Playwright install; no production npm dependency.
const {chromium} = require('playwright');
const http = require('node:http');
const fs = require('node:fs');
const path = require('node:path');
const assert = require('node:assert/strict');
const root = path.resolve(__dirname, '../apps/flutter/web');
const server = http.createServer((request, response) => {
  response.setHeader('Content-Security-Policy', "default-src 'self'; script-src 'self' 'wasm-unsafe-eval'; worker-src 'self' blob:; media-src 'self' blob:; connect-src 'self'");
  const pathname = new URL(request.url, 'http://localhost').pathname;
  if (pathname === '/') { response.end('<!doctype html><title>Voice filter test</title>'); return; }
  if (!/^\/audio\/[a-z-]+\.js$/.test(pathname)) { response.writeHead(404).end(); return; }
  response.setHeader('Content-Type', 'text/javascript');
  fs.createReadStream(path.join(root, pathname)).pipe(response);
});
(async () => {
  await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
  let browser;
  try {
    browser = await chromium.launch({headless: true,
      executablePath: process.env.PLAYWRIGHT_CHROMIUM_EXECUTABLE || undefined,
      args: [
      '--no-sandbox', '--autoplay-policy=no-user-gesture-required',
      '--use-fake-device-for-media-stream', '--use-fake-ui-for-media-stream',
    ]});
    const page = await browser.newPage();
    await page.goto(`http://127.0.0.1:${server.address().port}/`);
    await page.evaluate(() => {
      const OriginalNode = window.AudioWorkletNode;
      const OriginalContext = window.AudioContext;
      window.AudioWorkletNode = class extends OriginalNode {
        constructor(...args) { super(...args); window.testVoiceNode = this; }
      };
      window.AudioContext = class extends OriginalContext {
        constructor(...args) { super(...args); window.testVoiceContext = this; }
      };
    });
    await page.addScriptTag({url: '/audio/voice-filter.js'});
    const result = await page.evaluate(async () => {
      const ctx = new AudioContext({sampleRate: 48000});
      const buffer = ctx.createBuffer(1, 48000 * 4, 48000);
      const data = buffer.getChannelData(0);
      let seed = 42, inputEnergy = 0;
      for (let i = 0; i < data.length; i++) {
        seed = (Math.imul(seed, 1664525) + 1013904223) | 0;
        data[i] = seed / 2147483648 * 0.04 + (i % 12000 < 48 ? 0.2 * (1 - i % 12000 / 48) : 0);
        inputEnergy += data[i] * data[i];
      }
      const source = ctx.createBufferSource(); source.buffer = buffer; source.loop = true;
      const destination = ctx.createMediaStreamDestination();
      source.connect(destination); source.start(); await ctx.resume();
      const input = destination.stream.getAudioTracks()[0];
      // A generated destination is not a capture device and has no constraints.
      input.applyConstraints = async () => {};
      const readings = [];
      for (const strong of [false, true]) {
        const handle = await berilyonVoiceFilter.create(input, false, strong, strong ? 2 : 1);
        const analyser = ctx.createAnalyser(); analyser.fftSize = 4096;
        const measured = ctx.createMediaStreamSource(new MediaStream([handle.track]));
        measured.connect(analyser);
        await new Promise(resolve => setTimeout(resolve, 2000));
        // Average several actual output windows. A single scheduling-dependent
        // 85 ms FFT window made the strong/balanced comparison flaky.
        const samples = new Float32Array(4096);
        let outputEnergy = 0;
        for (let window = 0; window < 12; window++) {
          analyser.getFloatTimeDomainData(samples);
          if (!samples.every(Number.isFinite)) throw new Error('Invalid processed audio');
          outputEnergy += samples.reduce((sum, x) => sum + x * x, 0) / samples.length;
          await new Promise(resolve => setTimeout(resolve, 40));
        }
        outputEnergy /= 12;
        const attenuation = 10 * Math.log10(inputEnergy / data.length / Math.max(outputEnergy, 1e-15));
        const telemetry = await handle.readDiagnostics();
        if (telemetry.state !== 'running' || telemetry.successfulBlocks < 50 || telemetry.strong !== strong || telemetry.revision !== (strong ? 2 : 1)) {
          throw new Error(`DSP telemetry not acknowledged: ${JSON.stringify(telemetry)}`);
        }
        const live = handle.track.readyState;
        await handle.destroy();
        measured.disconnect(); analyser.disconnect();
        readings.push({attenuation, live, stopped: handle.track.readyState, original: input.readyState});
      }
      const errors = [];
      const failed = await berilyonVoiceFilter.create(input, false, true, 3, error => errors.push(error));
      const failedNode = window.testVoiceNode;
      failedNode.dispatchEvent(new Event('processorerror'));
      if (errors.length !== 1 || !failed.snapshot.error || failed.snapshot.state !== 'fault') {
        throw new Error('Post-start processorerror was not reported');
      }
      await failed.destroy();
      failedNode.dispatchEvent(new Event('processorerror'));
      if (errors.length !== 1) throw new Error('Destroyed processor reported stale failure');
      const suspended = await berilyonVoiceFilter.create(input, false, false, 4, error => errors.push(error));
      await window.testVoiceContext.suspend();
      await new Promise(resolve => setTimeout(resolve, 20));
      if (errors.length !== 2 || !suspended.snapshot.error) throw new Error('Context suspension was silently ignored');
      await suspended.destroy();
      if (input.readyState !== 'live') throw new Error('Failure cleanup stopped SDK-owned original');
      input.stop(); await ctx.close();
      // Real getUserMedia path (Chromium's virtual device), repeated like
      // mute/unmute or changing input. Start with the same modern constraints.
      const echoStates = [];
      let settings;
      for (const echo of [false, true, false]) {
        // Audio processing changes replace the capture publication in the app.
        const stream = await navigator.mediaDevices.getUserMedia({audio: {
          echoCancellation: echo, noiseSuppression: false, autoGainControl: false,
          voiceIsolation: false, channelCount: 1, sampleRate: 48000,
        }});
        const microphone = stream.getAudioTracks()[0];
        const filter = await berilyonVoiceFilter.create(microphone, false);
        settings = microphone.getSettings();
        const actualEcho = settings.echoCancellation;
        if (actualEcho !== echo) throw new Error(`RNNoise changed echo setting: expected=${echo} actual=${actualEcho}`);
        echoStates.push(actualEcho);
        if (filter.track.readyState !== 'live') throw new Error('Processed track did not start');
        await filter.destroy();
        if (microphone.readyState !== 'live') throw new Error('Filter stopped SDK-owned input');
        microphone.stop();
      }
      return {runtimeErrorsReported: errors.length, ...readings[0], strongAttenuation: readings[1].attenuation, strongStopped: readings[1].stopped, echoStates, gain: settings.autoGainControl, noise: settings.noiseSuppression};
    });
    assert.equal(result.live, 'live'); assert.equal(result.stopped, 'ended');
    assert.equal(result.original, 'live'); assert.equal(result.gain, false); assert.equal(result.noise, false);
    assert.deepEqual(result.echoStates, [false, true, false]);
    assert.ok(Number.isFinite(result.attenuation) && result.attenuation > 20, JSON.stringify(result));
    assert.equal(result.strongStopped, 'ended');
    assert.ok(result.strongAttenuation - result.attenuation > 10, JSON.stringify(result));
    console.log('Browser voice filter checks passed:', result);
  } finally { if (browser) await browser.close(); server.close(); }
})().catch(error => { console.error(error); process.exitCode = 1; server.close(); });
