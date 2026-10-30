import 'package:flutter/material.dart';

import '../../../data/models/update_release.dart';
import '../view_models/update_view_model.dart';

class UpdateSettings extends StatelessWidget {
  const UpdateSettings({super.key, required this.model});
  final UpdateViewModel model;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: model,
    builder: (context, _) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Güncellemeler', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        Text('Sürüm: ${model.currentVersion} · ${model.channel}'),
        const SizedBox(height: 8),
        Semantics(liveRegion: true, child: Text(model.status)),
        if (model.phase == UpdatePhase.downloading) ...[
          const SizedBox(height: 8),
          LinearProgressIndicator(value: model.progress),
          Text('%${(model.progress * 100).round()}'),
        ],
        if (model.enabled) ...[
          const SizedBox(height: 8),
          if (model.phase == UpdatePhase.ready)
            FilledButton.icon(
              onPressed: model.blocked ? null : model.install,
              icon: const Icon(Icons.restart_alt),
              label: const Text('Güncelle ve yeniden başlat'),
            )
          else
            OutlinedButton.icon(
              onPressed:
                  [
                    UpdatePhase.checking,
                    UpdatePhase.downloading,
                    UpdatePhase.installing,
                  ].contains(model.phase)
                  ? null
                  : model.check,
              icon: const Icon(Icons.system_update_alt),
              label: const Text('Güncellemeleri kontrol et'),
            ),
        ],
      ],
    ),
  );
}
