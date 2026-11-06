import 'package:flutter/material.dart';

class ParticipantVolumeControl extends StatefulWidget {
  const ParticipantVolumeControl({
    super.key,
    required this.volume,
    required this.onChanged,
    this.maximumVolume = 1,
  });
  final double volume;
  final double maximumVolume;
  final Future<void> Function(double) onChanged;
  @override
  State<ParticipantVolumeControl> createState() =>
      _ParticipantVolumeControlState();
}

class _ParticipantVolumeControlState extends State<ParticipantVolumeControl> {
  double? _preview;
  bool _busy = false;
  Future<void> _save(double value) async {
    setState(() {
      _busy = true;
      _preview = value;
    });
    try {
      await widget.onChanged(value);
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _preview = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final value = _preview ?? widget.volume;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Sadece senin duyduğun ses',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        Row(
          children: [
            Icon(value == 0 ? Icons.volume_off : Icons.volume_up, size: 20),
            Expanded(
              child: Slider(
                max: widget.maximumVolume,
                value: value,
                divisions: (widget.maximumVolume * 100).round(),
                label: '%${(value * 100).round()}',
                semanticFormatterCallback: (v) =>
                    'Ses seviyesi yüzde ${(v * 100).round()}',
                onChanged: _busy ? null : (v) => setState(() => _preview = v),
                onChangeEnd: _busy ? null : _save,
              ),
            ),
            SizedBox(width: 48, child: Text('%${(value * 100).round()}')),
            IconButton(
              tooltip: 'Ses seviyesini %100 yap',
              onPressed: _busy || value == 1 ? null : () => _save(1),
              icon: const Icon(Icons.restart_alt, size: 20),
            ),
          ],
        ),
      ],
    );
  }
}
