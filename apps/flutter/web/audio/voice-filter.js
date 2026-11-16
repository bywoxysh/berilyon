// No audio leaves the device here. Only the processed MediaStreamTrack is
// returned to LiveKit; the original microphone track remains SDK-owned.
window.berilyonVoiceFilter = {
  async create(track, autoGainControl, strong = false) {
    if (!window.AudioWorkletNode) throw new Error('AudioWorklet unavailable.');
    // Reapplying constraints can reset omitted flags to browser defaults.
    const echoCancellation = track.getConstraints().echoCancellation
      ?? track.getSettings().echoCancellation ?? false;
    await track.applyConstraints({
      // Echo cancellation is owned by the independent capture preference.
      // Preserve the input track's current setting when adding RNNoise.
      noiseSuppression: false,
      echoCancellation,
      autoGainControl, voiceIsolation: false, channelCount: 1,
    });
    const context = new AudioContext({sampleRate: 48000, latencyHint: 'interactive'});
    let source, node, destination;
    const destroy = async () => {
      if (node) { node.port.postMessage('close'); node.disconnect(); node.port.close(); }
      if (source) source.disconnect();
      if (destination) for (const t of destination.stream.getTracks()) t.stop();
      if (context.state !== 'closed') await context.close();
    };
    try {
      await context.audioWorklet.addModule(new URL('audio/voice-worklet.js', document.baseURI));
      source = context.createMediaStreamSource(new MediaStream([track]));
      node = new AudioWorkletNode(context, 'berilyon-voice', {
        numberOfInputs: 1, numberOfOutputs: 1, outputChannelCount: [1],
        channelCount: 1, channelCountMode: 'explicit',
        processorOptions: {strong},
      });
      await new Promise((resolve, reject) => {
        const timeout = setTimeout(() => reject(new Error('Voice filter startup timed out.')), 10000);
        node.port.onmessage = ({data}) => {
          if (data === 'ready') { clearTimeout(timeout); resolve(); }
        };
        node.onprocessorerror = () => { clearTimeout(timeout); reject(new Error('Voice filter failed.')); };
      });
      destination = context.createMediaStreamDestination();
      destination.channelCount = 1;
      source.connect(node).connect(destination);
      await context.resume();
      if (context.state !== 'running') throw new Error('Voice filter audio context suspended.');
      return {track: destination.stream.getAudioTracks()[0], destroy};
    } catch (error) { await destroy(); throw error; }
  },
};
