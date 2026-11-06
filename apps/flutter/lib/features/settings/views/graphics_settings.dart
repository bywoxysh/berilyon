import 'package:flutter/material.dart';

import '../../../data/services/window/graphics_service.dart';

class GraphicsSettings extends StatefulWidget {
  const GraphicsSettings({super.key, this.service = const GraphicsService()});
  final GraphicsService service;
  @override
  State<GraphicsSettings> createState() => _GraphicsSettingsState();
}

class _GraphicsSettingsState extends State<GraphicsSettings> {
  GraphicsState? _state;
  bool _busy = true;
  String? _error;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final state = await widget.service.read();
      if (mounted) setState(() => _state = state);
    } catch (_) {
      if (mounted) setState(() => _error = 'Grafik ayarları okunamadı.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _change(bool enabled) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final state = await widget.service.setEnabled(enabled);
      if (mounted) setState(() => _state = state);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Ayar kaydedilemedi. Yeniden dene.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.service.available) return const SizedBox.shrink();
    final state = _state;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text(
            'Donanım ivmesi',
            style: TextStyle(color: Colors.white),
          ),
          subtitle: Text(
            state?.supported == true
                ? 'Arayüz çiziminde ekran kartını kullanır. Kapatmak CPU yükünü artırabilir. Kamera ve ekran paylaşımının video kodlayıcısını değiştirmez.'
                : 'Bu Windows paketi donanım ivmesi kontrolünü desteklemiyor.',
            style: const TextStyle(color: Color(0xff949ba4)),
          ),
          value: state?.enabled ?? true,
          onChanged: !_busy && state?.supported == true ? _change : null,
        ),
        if (state?.restartRequired == true)
          const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: Text(
              'Değişiklik yeniden başlatınca uygulanacak. Görüşmeni bitirdikten sonra tepsi menüsünden QubeCord’dan çıkıp yeniden aç. Pencereyi kapatmak yeterli olmayabilir.',
              style: TextStyle(color: Color(0xff949ba4)),
            ),
          ),
        if (_busy) const LinearProgressIndicator(),
        if (_error != null)
          Text(_error!, style: const TextStyle(color: Colors.redAccent)),
      ],
    );
  }
}
