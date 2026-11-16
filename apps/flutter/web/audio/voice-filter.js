// Metadata only crosses into Flutter. The raw microphone remains SDK-owned.
window.berilyonVoiceFilter = {
  async create(track, autoGainControl, strong = false, revision = 0, onError = null) {
    if (!window.AudioWorkletNode) throw new Error('AudioWorklet unavailable.');
    const echoCancellation = track.getConstraints().echoCancellation
      ?? track.getSettings().echoCancellation ?? false;
    await track.applyConstraints({noiseSuppression: false, echoCancellation,
      autoGainControl, voiceIsolation: false, channelCount: 1});
    const context = new AudioContext({sampleRate: 48000, latencyHint: 'interactive'});
    let source, node, destination, closed = false, started = false, rejectStartup, pendingDiagnostics;
    let snapshot = {state: 'starting', revision, strong, successfulBlocks: 0};
    const fail = (message) => {
      if (closed || snapshot.error) return;
      snapshot = {...snapshot, state: 'fault', error: message,
        runtimeErrors: (snapshot.runtimeErrors || 0) + 1};
      pendingDiagnostics?.resolve(snapshot); pendingDiagnostics = null;
      rejectStartup?.(new Error(message));
      // This handler remains installed after the startup promise resolves.
      if (started && onError) onError(message);
    };
    const processorFailed = () => fail('AudioWorklet processor runtime error.');
    const ended = () => fail('Microphone track ended.');
    const stateChanged = () => {
      if (started && context.state !== 'running') fail('Voice filter audio context stopped.');
    };
    const destroy = async () => {
      if (closed) return;
      closed = true;
      pendingDiagnostics?.resolve({...snapshot, state: 'stopped'});
      pendingDiagnostics = null;
      track.removeEventListener('ended', ended);
      context.removeEventListener('statechange', stateChanged);
      if (node) {
        node.removeEventListener('processorerror', processorFailed);
        node.port.onmessage = null;
        node.port.postMessage('close'); node.disconnect(); node.port.close();
      }
      source?.disconnect();
      if (destination) for (const t of destination.stream.getTracks()) t.stop();
      if (context.state !== 'closed') await context.close();
    };
    try {
      await context.audioWorklet.addModule(new URL('audio/voice-worklet.js', document.baseURI));
      source = context.createMediaStreamSource(new MediaStream([track]));
      node = new AudioWorkletNode(context, 'berilyon-voice', {
        numberOfInputs: 1, numberOfOutputs: 1, outputChannelCount: [1],
        channelCount: 1, channelCountMode: 'explicit', processorOptions: {strong, revision},
      });
      await new Promise((resolve, reject) => {
        const timeout = setTimeout(() => fail('Voice filter startup timed out.'), 10000);
        rejectStartup = (error) => { clearTimeout(timeout); reject(error); };
        node.port.onmessage = ({data}) => {
          if (data === 'ready') { clearTimeout(timeout); rejectStartup = null; resolve(); }
          else if (data?.type === 'diagnostics' || data?.type === 'fault') {
            if (!snapshot.error) snapshot = data;
            pendingDiagnostics?.resolve(snapshot); pendingDiagnostics = null;
            if (data.type === 'fault') {
              // Preserve DSP counters and relay the failure even after startup.
              const message = data.error || 'Voice DSP failed.';
              rejectStartup?.(new Error(message));
              if (started && onError) onError(message);
            }
          }
        };
        node.addEventListener('processorerror', processorFailed);
      });
      destination = context.createMediaStreamDestination();
      destination.channelCount = 1;
      source.connect(node).connect(destination);
      await context.resume();
      if (context.state !== 'running') throw new Error('Voice filter audio context suspended.');
      started = true;
      track.addEventListener('ended', ended);
      context.addEventListener('statechange', stateChanged);
      const readDiagnostics = () => {
        if (closed || snapshot.error) return Promise.resolve(snapshot);
        if (pendingDiagnostics) return pendingDiagnostics.promise;
        let resolve;
        const promise = new Promise(done => {resolve = done;});
        pendingDiagnostics = {resolve, promise};
        // Read a fresh audio-thread snapshot rather than treating a throttled
        // main-thread polling cache as evidence that DSP blocks have stopped.
        node.port.postMessage('diagnostics');
        return promise;
      };
      return {track: destination.stream.getAudioTracks()[0], destroy, readDiagnostics,
        get snapshot() { return snapshot; }};
    } catch (error) { await destroy(); throw error; }
  },
};
