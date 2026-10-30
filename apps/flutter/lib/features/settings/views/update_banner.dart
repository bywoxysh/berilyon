import 'package:flutter/material.dart';

import '../../../data/models/update_release.dart';
import '../view_models/update_view_model.dart';

class UpdateBanner extends StatelessWidget {
  const UpdateBanner({super.key, required this.model});
  final UpdateViewModel model;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: model,
    builder: (context, _) {
      if (![
        UpdatePhase.ready,
        UpdatePhase.downloading,
        UpdatePhase.installing,
        UpdatePhase.failed,
      ].contains(model.phase)) {
        return const SizedBox.shrink();
      }
      return Material(
        color: Theme.of(context).colorScheme.secondaryContainer,
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Semantics(liveRegion: true, child: Text(model.status)),
                if (model.phase == UpdatePhase.downloading)
                  LinearProgressIndicator(value: model.progress),
                if (model.phase == UpdatePhase.ready)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: model.blocked ? null : model.install,
                      icon: const Icon(Icons.restart_alt),
                      label: const Text('Güncelle ve yeniden başlat'),
                    ),
                  ),
                if (model.phase == UpdatePhase.failed)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: model.check,
                      child: const Text('Yeniden dene'),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
