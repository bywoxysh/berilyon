import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

import '../../../data/models/person.dart';
import '../../../data/models/call.dart';
import '../../../data/models/media_participant.dart';
import '../../../ui/core/media/video_surface.dart';
import '../view_models/call_view_model.dart';
import 'screen_source_picker.dart';

class CallView extends StatefulWidget {
  const CallView({super.key, required this.model, required this.people});
  final CallViewModel model;
  final Map<String, Person> people;
  @override
  State<CallView> createState() => _CallViewState();
}

class _CallViewState extends State<CallView> {
  String? _screenId;
  bool _choosingScreen = false;
  Future<void> _toggleSharing() async {
    if (_choosingScreen) return;
    final model = widget.model;
    if (model.sharing || kIsWeb) {
      await model.toggleSharing();
      return;
    }
    final callId = model.active?.id;
    if (callId == null) return;
    setState(() => _choosingScreen = true);
    try {
      final sourceId = await showDialog<String>(
        context: context,
        builder: (_) => ScreenSourcePicker(model: model),
      );
      if (!mounted || sourceId == null) return;
      await model.toggleSharing(sourceId: sourceId, expectedCallId: callId);
    } finally {
      if (mounted) setState(() => _choosingScreen = false);
    }
  }

  String _name(MediaParticipant p) =>
      p.local ? 'Sen' : widget.people[p.id]?.name ?? 'Katılımcı';
  void _participants() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListenableBuilder(
          listenable: widget.model,
          builder: (context, _) => ListView.builder(
            itemCount: widget.model.participants.length,
            itemBuilder: (context, index) {
              final p = widget.model.participants[index];
              return ListTile(
                leading: Icon(p.microphone ? Icons.mic : Icons.mic_off),
                title: Text(_name(p)),
                trailing: p.speaking
                    ? const Icon(Icons.graphic_eq, semanticLabel: 'Konuşuyor')
                    : null,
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
      builder: (context) => Dialog.fullscreen(
        child: Scaffold(
          appBar: AppBar(
            title: Text('${_name(p)} • Ekran paylaşımı'),
            leading: IconButton(
              tooltip: 'Kapat',
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.close),
            ),
          ),
          body: ListenableBuilder(
            listenable: widget.model,
            builder: (context, _) {
              final handle = widget.model.participants
                  .where((v) => v.id == p.id)
                  .firstOrNull
                  ?.screenHandle;
              return handle == null
                  ? const Center(child: Text('Yayın sona erdi.'))
                  : ColoredBox(
                      color: Colors.black,
                      child: Center(child: VideoSurface(handle: handle)),
                    );
            },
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
      if (model.incoming case final Call call) {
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
      final screens = model.participants
          .where((p) => p.screenHandle != null)
          .toList();
      final videos = model.participants
          .where((p) => p.videoHandle != null)
          .toList();
      final screen =
          screens.where((p) => p.id == _screenId).firstOrNull ??
          screens.firstOrNull;
      final phase = model.phase == 'joining'
          ? 'Bağlanıyor…'
          : model.phase == 'ringing'
          ? 'Aranıyor…'
          : 'Görüşmedesin';
      return ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .5,
        ),
        child: Material(
          color: Theme.of(context).colorScheme.surfaceContainer,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (screen != null || videos.isNotEmpty)
                Flexible(
                  child: SizedBox(
                    height: 220,
                    child: Column(
                      children: [
                        if (screen != null)
                          SizedBox(
                            height: 36,
                            child: Row(
                              children: [
                                const SizedBox(width: 12),
                                const Icon(Icons.screen_share, size: 18),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    '${_name(screen)} • Ekran',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (screens.length > 1)
                                  PopupMenuButton<String>(
                                    tooltip: 'İzlenen yayını seç',
                                    onSelected: (id) =>
                                        setState(() => _screenId = id),
                                    itemBuilder: (_) => screens
                                        .map(
                                          (p) => PopupMenuItem(
                                            value: p.id,
                                            child: Text(_name(p)),
                                          ),
                                        )
                                        .toList(),
                                  ),
                                IconButton(
                                  tooltip: 'Yayını büyüt',
                                  onPressed: () => _expand(screen),
                                  icon: const Icon(Icons.fullscreen),
                                  iconSize: 20,
                                ),
                              ],
                            ),
                          ),
                        Expanded(
                          child: ColoredBox(
                            color: Colors.black,
                            child: Row(
                              children: [
                                if (screen != null)
                                  Expanded(
                                    child: VideoSurface(
                                      handle: screen.screenHandle!,
                                    ),
                                  ),
                                if (videos.isNotEmpty)
                                  SizedBox(
                                    width: screen == null
                                        ? min(
                                            MediaQuery.sizeOf(context).width,
                                            640,
                                          )
                                        : 120,
                                    child: ListView(
                                      scrollDirection: Axis.horizontal,
                                      children: videos
                                          .map(
                                            (p) => SizedBox(
                                              width: screen == null ? 160 : 120,
                                              child: VideoSurface(
                                                handle: p.videoHandle!,
                                              ),
                                            ),
                                          )
                                          .toList(),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    const Icon(Icons.graphic_eq, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Semantics(
                        liveRegion: true,
                        child: Text(
                          phase,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _participants,
                      icon: const Icon(Icons.people_outline, size: 18),
                      label: Text('${model.participants.length} kişi'),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    IconButton.filledTonal(
                      tooltip: model.microphone
                          ? 'Mikrofonu kapat'
                          : 'Mikrofonu aç',
                      onPressed: model.toggleMicrophone,
                      icon: Icon(model.microphone ? Icons.mic : Icons.mic_off),
                    ),
                    IconButton.filledTonal(
                      tooltip: model.camera ? 'Kamerayı kapat' : 'Kamerayı aç',
                      onPressed: model.toggleCamera,
                      icon: Icon(
                        model.camera ? Icons.videocam : Icons.videocam_off,
                      ),
                    ),
                    IconButton.filledTonal(
                      tooltip: !model.canShareScreen
                          ? 'Bu platformda ekran paylaşımı henüz kullanılamıyor.'
                          : model.sharing
                          ? 'Ekran paylaşımını durdur'
                          : 'Ekran paylaş',
                      onPressed: model.canShareScreen && !_choosingScreen
                          ? _toggleSharing
                          : null,
                      icon: Icon(
                        model.sharing
                            ? Icons.stop_screen_share
                            : Icons.screen_share,
                      ),
                    ),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: Theme.of(context).colorScheme.error,
                        foregroundColor: Theme.of(context).colorScheme.onError,
                      ),
                      onPressed: model.leave,
                      icon: const Icon(Icons.call_end),
                      label: const Text('Ayrıl'),
                    ),
                  ],
                ),
              ),
              if (model.error != null)
                Padding(
                  padding: const EdgeInsets.only(
                    left: 12,
                    right: 12,
                    bottom: 8,
                  ),
                  child: Text(
                    model.error!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );
}
