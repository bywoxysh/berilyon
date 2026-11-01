import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../data/services/window/window_service.dart';
import '../../../ui/core/media/video_surface.dart';
import '../view_models/call_view_model.dart';
import 'call_controls.dart';
import 'call_widgets.dart';

/// Paylaşılan ekranı tüm ekranı kaplayacak şekilde gösterir. Windows'ta
/// uygulama penceresi de tam ekrana geçer. Arama düğmeleri altta durur; fare
/// durunca aşağı doğru kayarak kapanır, fare hareket edince geri gelir. Tam
/// ekrandan çıkış düğmesi en sağ altta, Esc ile de çıkılır.
class CallStreamViewer extends StatefulWidget {
  const CallStreamViewer({
    super.key,
    required this.model,
    required this.participantId,
    required this.title,
    this.window,
  });

  final CallViewModel model;
  final String participantId, title;
  final WindowService? window;

  @override
  State<CallStreamViewer> createState() => _CallStreamViewerState();
}

class _CallStreamViewerState extends State<CallStreamViewer> {
  late final WindowService _window = widget.window ?? WindowService();
  Timer? _hide;
  bool _bar = true, _overBar = false, _closing = false;

  @override
  void initState() {
    super.initState();
    unawaited(_window.setFullScreen(true));
    widget.model.addListener(_callChanged);
    _restartTimer();
  }

  @override
  void dispose() {
    _hide?.cancel();
    widget.model.removeListener(_callChanged);
    unawaited(_window.setFullScreen(false));
    super.dispose();
  }

  // Arama bitince izleme penceresi de kapanır.
  void _callChanged() {
    if (widget.model.phase == 'idle') _close();
  }

  void _restartTimer() {
    _hide?.cancel();
    _hide = Timer(const Duration(seconds: 2), () {
      if (mounted && !_overBar) setState(() => _bar = false);
    });
  }

  void _wake() {
    if (!_bar) setState(() => _bar = true);
    _restartTimer();
  }

  void _close() {
    if (_closing || !mounted) return;
    _closing = true;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
    bindings: {const SingleActivator(LogicalKeyboardKey.escape): _close},
    child: Focus(
      autofocus: true,
      child: Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: MouseRegion(
          cursor: _bar ? MouseCursor.defer : SystemMouseCursors.none,
          onHover: (_) => _wake(),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _wake,
            child: Stack(
              children: [
                Positioned.fill(
                  child: ListenableBuilder(
                    listenable: widget.model,
                    builder: (context, _) {
                      final handle = widget.model.participants
                          .where((p) => p.id == widget.participantId)
                          .firstOrNull
                          ?.screenHandle;
                      return handle == null
                          ? const Center(
                              child: Text(
                                'Yayın sona erdi.',
                                style: TextStyle(color: Colors.white),
                              ),
                            )
                          : Center(child: VideoSurface(handle: handle));
                    },
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: IgnorePointer(
                    ignoring: !_bar,
                    child: AnimatedSlide(
                      offset: _bar ? Offset.zero : const Offset(0, 1),
                      duration: const Duration(milliseconds: 260),
                      curve: Curves.easeInOutCubic,
                      child: AnimatedOpacity(
                        opacity: _bar ? 1 : 0,
                        duration: const Duration(milliseconds: 260),
                        child: MouseRegion(
                          onEnter: (_) => _overBar = true,
                          onExit: (_) {
                            _overBar = false;
                            _restartTimer();
                          },
                          child: _bottomBar(),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  Widget _bottomBar() => DecoratedBox(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0x00000000), Color(0xE6000000)],
      ),
    ),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 36, 16, 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Align(
              alignment: Alignment.bottomLeft,
              child: Text(
                widget.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          CallControls(model: widget.model),
          Expanded(
            child: Align(
              alignment: Alignment.bottomRight,
              child: CallRoundButton(
                icon: Icons.fullscreen_exit,
                tooltip: 'Tam ekrandan çık (Esc)',
                background: Colors.white24,
                foreground: Colors.white,
                onPressed: _close,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
