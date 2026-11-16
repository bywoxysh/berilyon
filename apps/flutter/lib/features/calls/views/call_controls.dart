import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../../../ui/core/theme/berilyon_style.dart';
import '../view_models/call_view_model.dart';
import 'call_widgets.dart';
import 'screen_source_picker.dart';

/// Arama düğmeleri: mikrofon, kulaklık, kamera, ekran paylaşımı ve (isteğe
/// bağlı) yuvarlak kırmızı "Ayrıl". Sahnede, alt çubukta ve tam ekran
/// izlemede aynı düğmeler kullanılır.
class CallControls extends StatefulWidget {
  const CallControls({
    super.key,
    required this.model,
    this.size = 48,
    this.leave = true,
    this.includeAudioControls = true,
  });

  final CallViewModel model;
  final double size;
  final bool leave;
  final bool includeAudioControls;

  @override
  State<CallControls> createState() => _CallControlsState();
}

class _CallControlsState extends State<CallControls> {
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

  @override
  Widget build(BuildContext context) {
    final style = BerilyonStyle.of(context);
    final model = widget.model;
    final size = widget.size;
    return ListenableBuilder(
      listenable: model,
      builder: (context, _) => Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: size >= 48 ? 12 : 6,
        runSpacing: 8,
        children: [
          if (widget.includeAudioControls) ...[
            CallRoundButton(
              size: size,
              icon: model.microphone ? Icons.mic : Icons.mic_off,
              tooltip: model.microphone ? 'Mikrofonu kapat' : 'Mikrofonu aç',
              background: model.microphone ? style.panelAlt : callRed,
              foreground: model.microphone ? style.text : Colors.white,
              onPressed: model.toggleMicrophone,
            ),
            CallRoundButton(
              size: size,
              icon: model.deafened ? Icons.headset_off : Icons.headset,
              tooltip: model.deafened ? 'Kulaklığı aç' : 'Kulaklığı kapat',
              background: model.deafened ? callRed : style.panelAlt,
              foreground: model.deafened ? Colors.white : style.text,
              onPressed: model.toggleDeafened,
            ),
          ],
          CallRoundButton(
            size: size,
            icon: model.camera ? Icons.videocam : Icons.videocam_off,
            tooltip: model.camera ? 'Kamerayı kapat' : 'Kamerayı aç',
            background: model.camera ? style.text : style.panelAlt,
            foreground: model.camera ? style.appBg : style.text,
            onPressed: model.toggleCamera,
          ),
          CallRoundButton(
            size: size,
            icon: model.sharing ? Icons.stop_screen_share : Icons.screen_share,
            tooltip: !model.canShareScreen
                ? 'Bu platformda ekran paylaşımı henüz kullanılamıyor.'
                : model.sharing
                ? 'Ekran paylaşımını durdur'
                : 'Ekran paylaş',
            background: model.sharing ? callGreen : style.panelAlt,
            foreground: model.sharing ? Colors.white : style.text,
            onPressed: model.canShareScreen && !_choosingScreen
                ? _toggleSharing
                : null,
          ),
          if (widget.leave)
            CallRoundButton(
              size: size,
              icon: Icons.call_end,
              tooltip: 'Ayrıl',
              background: callRed,
              foreground: Colors.white,
              onPressed: model.leave,
            ),
        ],
      ),
    );
  }
}
