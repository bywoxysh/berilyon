enum NotificationCue {
  message,
  incomingCall,
  outgoingCall,
  callJoined,
  callLeft,
}

enum NotificationTone { classic, soft, bright }

class SoundPreferences {
  const SoundPreferences({
    this.enabled = true,
    this.messages = true,
    this.incomingCalls = true,
    this.outgoingCalls = true,
    this.callEvents = true,
    this.volume = 0.6,
    this.tone = NotificationTone.classic,
  });

  final bool enabled, messages, incomingCalls, outgoingCalls, callEvents;
  final double volume;
  final NotificationTone tone;

  bool allows(NotificationCue cue) =>
      enabled &&
      volume > 0 &&
      switch (cue) {
        NotificationCue.message => messages,
        NotificationCue.incomingCall => incomingCalls,
        NotificationCue.outgoingCall => outgoingCalls,
        NotificationCue.callJoined || NotificationCue.callLeft => callEvents,
      };

  SoundPreferences copyWith({
    bool? enabled,
    bool? messages,
    bool? incomingCalls,
    bool? outgoingCalls,
    bool? callEvents,
    double? volume,
    NotificationTone? tone,
  }) => SoundPreferences(
    enabled: enabled ?? this.enabled,
    messages: messages ?? this.messages,
    incomingCalls: incomingCalls ?? this.incomingCalls,
    outgoingCalls: outgoingCalls ?? this.outgoingCalls,
    callEvents: callEvents ?? this.callEvents,
    volume: volume ?? this.volume,
    tone: tone ?? this.tone,
  );

  Map<String, Object> toJson() => {
    'enabled': enabled,
    'messages': messages,
    'incomingCalls': incomingCalls,
    'outgoingCalls': outgoingCalls,
    'callEvents': callEvents,
    'volume': volume,
    'tone': tone.name,
  };

  factory SoundPreferences.fromJson(Object? raw) {
    if (raw is! Map) return const SoundPreferences();
    const defaults = SoundPreferences();
    bool flag(String key, bool fallback) =>
        raw[key] is bool ? raw[key] as bool : fallback;
    final volume = raw['volume'];
    return SoundPreferences(
      enabled: flag('enabled', defaults.enabled),
      messages: flag('messages', defaults.messages),
      incomingCalls: flag('incomingCalls', defaults.incomingCalls),
      outgoingCalls: flag('outgoingCalls', defaults.outgoingCalls),
      callEvents: flag('callEvents', defaults.callEvents),
      volume: volume is num && volume.isFinite
          ? volume.toDouble().clamp(0, 1)
          : defaults.volume,
      tone: NotificationTone.values.firstWhere(
        (tone) => tone.name == raw['tone'],
        orElse: () => defaults.tone,
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SoundPreferences &&
      enabled == other.enabled &&
      messages == other.messages &&
      incomingCalls == other.incomingCalls &&
      outgoingCalls == other.outgoingCalls &&
      callEvents == other.callEvents &&
      volume == other.volume &&
      tone == other.tone;

  @override
  int get hashCode => Object.hash(
    enabled,
    messages,
    incomingCalls,
    outgoingCalls,
    callEvents,
    volume,
    tone,
  );
}
