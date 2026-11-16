import 'package:flutter/material.dart';

import '../../../data/models/call.dart';
import '../../../data/models/media_participant.dart';
import '../../../data/models/person.dart';
import '../../../ui/core/avatar.dart';
import '../../../ui/core/theme/berilyon_style.dart';
import '../view_models/call_view_model.dart';
import 'call_controls.dart';
import 'call_stream_viewer.dart';
import 'call_widgets.dart';
import 'participant_volume_control.dart';
import '../../../ui/core/person_context_menu.dart';

const _maxTiles = 16;

/// Arama ekranı.
///
/// [stage] açıkken Discord'daki gibi açık sohbetin üstünde büyük katılımcı
/// kutuları ve alt ortada yuvarlak düğmeler çizer; yalnızca aramanın ait olduğu
/// sohbet ([openConversationId]) açıkken görünür. [stage] kapalıyken gelen arama
/// kartını ve başka bir sayfadayken alttaki ince arama çubuğunu çizer.
class CallView extends StatefulWidget {
  const CallView({
    super.key,
    required this.model,
    required this.people,
    this.openConversationId,
    this.onGoToChat,
    this.hideAudioControlsInDock = false,
    this.stage = false,
  });
  final CallViewModel model;
  final Map<String, Person> people;
  final String? openConversationId;
  final void Function(String conversationId)? onGoToChat;
  final bool hideAudioControlsInDock;
  final bool stage;
  @override
  State<CallView> createState() => _CallViewState();
}

class _CallViewState extends State<CallView> {
  String? _screenId;
  String _name(MediaParticipant p) =>
      p.local ? 'Sen' : widget.people[p.id]?.name ?? 'Katılımcı';

  void _participants() {
    final callId = widget.model.active?.id;
    final personMenus = PersonMenuScope.maybeOf(context);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListenableBuilder(
          listenable: widget.model,
          builder: (context, _) => widget.model.active?.id != callId
              ? const Center(child: Text('Görüşme sona erdi.'))
              : ListView.builder(
                  itemCount: widget.model.participants.length,
                  itemBuilder: (context, index) {
                    final p = widget.model.participants[index];
                    return Column(
                      children: [
                        PersonContextTarget(
                          person: widget.people[p.id],
                          scope: personMenus,
                          child: ListTile(
                            leading: Avatar(
                              person: widget.people[p.id],
                              label: _name(p),
                              size: 36,
                            ),
                            title: Text(_name(p)),
                            subtitle: Icon(
                              p.microphone ? Icons.mic : Icons.mic_off,
                              size: 16,
                              color: p.microphone ? null : callRed,
                            ),
                            trailing: p.speaking
                                ? const Icon(
                                    Icons.graphic_eq,
                                    color: callGreen,
                                    semanticLabel: 'Konuşuyor',
                                  )
                                : null,
                          ),
                        ),
                        if (!p.local)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 0, 12, 8),
                            child: ParticipantVolumeControl(
                              key: ValueKey('voice-volume-${p.id}'),
                              volume: widget.model.participantVolume(p.id),
                              maximumVolume:
                                  widget.model.maximumParticipantVolume,
                              onChanged: (value) =>
                                  widget.model.setParticipantVolume(
                                    p.id,
                                    value,
                                    expectedCallId: callId,
                                  ),
                            ),
                          ),
                        const Divider(height: 1),
                      ],
                    );
                  },
                ),
        ),
      ),
    );
  }

  void _expand(MediaParticipant p) {
    showDialog<void>(
      context: context,
      useSafeArea: false,
      builder: (_) => CallStreamViewer(
        model: widget.model,
        participantId: p.id,
        title: _name(p),
      ),
    );
  }

  String get _phaseText => switch (widget.model.phase) {
    'calling' => 'Arama başlatılıyor…',
    'joining' => 'Bağlanıyor…',
    'ringing' => 'Aranıyor…',
    _ => 'Görüşmedesin',
  };

  Widget _incomingCard(Call call) {
    final model = widget.model;
    return Material(
      color: Theme.of(context).colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Wrap(
          spacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Icon(Icons.ring_volume),
            Text(
              '${widget.people[call.initiatorId]?.name ?? 'Bir arkadaşın'} arıyor',
            ),
            FilledButton(
              onPressed: () => model.accept(call),
              child: const Text('Kabul et'),
            ),
            TextButton(
              onPressed: () => model.decline(call),
              child: const Text('Reddet'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _outgoingCard(BerilyonStyle style) => Material(
    color: style.panel,
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Wrap(
        spacing: 12,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          const Icon(Icons.phone_forwarded_outlined),
          Semantics(
            liveRegion: true,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_phaseText),
                if (widget.model.phase == 'ringing')
                  const Text('Karşı tarafın yanıtı bekleniyor.'),
              ],
            ),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: callRed,
              foregroundColor: Colors.white,
            ),
            onPressed: widget.model.leave,
            icon: const Icon(Icons.call_end),
            label: const Text('Aramayı iptal et'),
          ),
        ],
      ),
    ),
  );

  Widget _dock(BerilyonStyle style) {
    final model = widget.model;
    return Material(
      color: style.panel,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: style.border)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: LayoutBuilder(
                builder: (context, box) {
                  final status = Row(
                    children: [
                      const Icon(Icons.graphic_eq, size: 18, color: callGreen),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Semantics(
                          liveRegion: true,
                          child: Text(
                            _phaseText,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: style.text),
                          ),
                        ),
                      ),
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          foregroundColor: style.text2,
                        ),
                        onPressed: _participants,
                        icon: const Icon(Icons.people_outline, size: 18),
                        label: Text('${model.participants.length} kişi'),
                      ),
                    ],
                  );
                  final controls = Wrap(
                    alignment: WrapAlignment.end,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      CallControls(
                        model: model,
                        size: 36,
                        leave: false,
                        includeAudioControls: !widget.hideAudioControlsInDock,
                      ),
                      if (model.active?.conversationId != null &&
                          model.active?.conversationId !=
                              widget.openConversationId)
                        FilledButton.tonalIcon(
                          style: FilledButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                          ),
                          onPressed: () {
                            final cid = model.active?.conversationId;
                            if (cid != null) widget.onGoToChat?.call(cid);
                          },
                          icon: const Icon(Icons.chat_bubble_outline, size: 16),
                          label: const Text('Sohbete Git'),
                        ),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: callRed,
                          foregroundColor: Colors.white,
                          visualDensity: VisualDensity.compact,
                        ),
                        onPressed: model.leave,
                        icon: const Icon(Icons.call_end, size: 18),
                        label: const Text('Ayrıl'),
                      ),
                    ],
                  );
                  if (box.maxWidth < 620) {
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [status, controls],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(child: status),
                      const SizedBox(width: 12),
                      controls,
                    ],
                  );
                },
              ),
            ),
            if (model.error != null) _error(model.error!),
          ],
        ),
      ),
    );
  }

  Widget _error(String message) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
    child: Text(
      message,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(color: Color(0xFFFF8A8A)),
    ),
  );

  Widget _tile(
    MediaParticipant p, {
    bool screen = false,
    bool compact = false,
  }) => CallTile(
    key: ValueKey('${p.id}${screen ? ':screen' : ''}'),
    participant: p,
    name: _name(p),
    person: widget.people[p.id],
    screen: screen,
    compact: compact,
  );

  Widget _stageBody(List<MediaParticipant> all, MediaParticipant? screen) {
    if (screen != null) {
      final screens = all.where((p) => p.screenHandle != null).toList();
      return Column(
        children: [
          if (screens.length > 1)
            Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(16),
              ),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.live_tv, size: 14, color: callGreen),
                    const SizedBox(width: 6),
                    const Text(
                      'Yayındakiler:',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: Colors.white70,
                      ),
                    ),
                    const SizedBox(width: 6),
                    for (final p in screens) ...[
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: ChoiceChip(
                          visualDensity: VisualDensity.compact,
                          label: Text(
                            _name(p),
                            style: TextStyle(
                              fontSize: 11,
                              color: p.id == screen.id
                                  ? Colors.white
                                  : Colors.white70,
                              fontWeight: p.id == screen.id
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                            ),
                          ),
                          selected: p.id == screen.id,
                          onSelected: (_) => setState(() => _screenId = p.id),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(child: _tile(screen, screen: true)),
                Positioned(
                  top: 6,
                  right: 6,
                  child: Row(
                    children: [
                      if (screens.length > 1)
                        PopupMenuButton<String>(
                          tooltip: 'İzlenen yayını seç',
                          icon: const Icon(Icons.swap_horiz),
                          onSelected: (id) => setState(() => _screenId = id),
                          itemBuilder: (_) => [
                            for (final p in screens)
                              PopupMenuItem(value: p.id, child: Text(_name(p))),
                          ],
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 84,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: all.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (_, i) => AspectRatio(
                aspectRatio: 16 / 10,
                child: _tile(all[i], compact: true),
              ),
            ),
          ),
        ],
      );
    }
    final shown = all.length > _maxTiles ? _maxTiles - 1 : all.length;
    final tiles = <Widget>[
      for (final p in all.take(shown)) _tile(p),
      if (all.length > shown) _MoreTile(count: all.length - shown),
    ];
    final columns = tiles.length <= 1
        ? 1
        : tiles.length <= 4
        ? 2
        : tiles.length <= 9
        ? 3
        : 4;
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: columns * 520.0),
        child: CallGrid(tiles: tiles),
      ),
    );
  }

  Widget _stage(BerilyonStyle style) {
    final model = widget.model;
    final media = MediaQuery.sizeOf(context);
    final height = (media.height * .42)
        .clamp(200.0, 420.0)
        .clamp(0.0, media.height * .6)
        .toDouble();
    final all = model.participants;
    final screens = all.where((p) => p.screenHandle != null).toList();
    final screen =
        screens.where((p) => p.id == _screenId).firstOrNull ??
        screens.firstOrNull;
    return Material(
      color: Color.lerp(style.appBg, Colors.black, .35),
      child: SizedBox(
        height: height + (model.error != null ? 40 : 0),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
          child: Column(
            children: [
              SizedBox(
                height: 32,
                child: Row(
                  children: [
                    Expanded(
                      child: Semantics(
                        liveRegion: true,
                        child: Text(
                          _phaseText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: style.text2, fontSize: 13),
                        ),
                      ),
                    ),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        foregroundColor: style.text2,
                        visualDensity: VisualDensity.compact,
                      ),
                      onPressed: _participants,
                      icon: const Icon(Icons.people_outline, size: 18),
                      label: Text('${all.length} kişi'),
                    ),
                  ],
                ),
              ),
              Expanded(child: _stageBody(all, screen)),
              if (model.error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    model.error!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Color(0xFFFF8A8A)),
                  ),
                ),
              const SizedBox(height: 10),
              LayoutBuilder(
                builder: (context, box) {
                  final wide = box.maxWidth >= 560;
                  final fullscreen = screen == null
                      ? SizedBox(width: wide ? 48 : 0)
                      : CallRoundButton(
                          icon: Icons.fullscreen,
                          tooltip: 'Yayını büyüt',
                          background: style.panelAlt,
                          foreground: style.text,
                          onPressed: () => _expand(screen),
                        );
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      if (wide) const SizedBox(width: 48),
                      Expanded(child: CallControls(model: model)),
                      if (wide || screen != null) fullscreen,
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.model,
    builder: (context, _) {
      final model = widget.model;
      final style = BerilyonStyle.of(context);
      final outgoing = model.phase == 'calling' || model.phase == 'ringing';
      if (widget.stage) {
        final open = widget.openConversationId;
        final inStage =
            !outgoing &&
            model.phase != 'idle' &&
            open != null &&
            model.active?.conversationId == open;
        return inStage ? _stage(style) : const SizedBox.shrink();
      }
      if (model.incoming case final Call call) return _incomingCard(call);
      if (outgoing) return _outgoingCard(style);
      if (model.phase == 'idle') {
        return model.error == null
            ? const SizedBox.shrink()
            : Padding(
                padding: const EdgeInsets.all(8),
                child: Text(
                  model.error!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              );
      }
      final open = widget.openConversationId;
      final shownInStage = open != null && model.active?.conversationId == open;
      return shownInStage ? const SizedBox.shrink() : _dock(style);
    },
  );
}

class _MoreTile extends StatelessWidget {
  const _MoreTile({required this.count});
  final int count;
  @override
  Widget build(BuildContext context) {
    final style = BerilyonStyle.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Color.lerp(style.panel, Colors.black, .2),
        borderRadius: BorderRadius.circular(style.radius.clamp(8.0, 16.0)),
      ),
      child: Center(
        child: Text(
          '+$count',
          style: TextStyle(
            color: style.text2,
            fontSize: 22,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
