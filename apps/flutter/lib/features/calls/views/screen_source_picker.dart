import 'dart:math';
import 'package:flutter/material.dart';
import '../view_models/call_view_model.dart';

class ScreenSourcePicker extends StatefulWidget {
  const ScreenSourcePicker({super.key, required this.model});
  final CallViewModel model;
  @override
  State<ScreenSourcePicker> createState() => _ScreenSourcePickerState();
}

class _ScreenSourcePickerState extends State<ScreenSourcePicker> {
  String? _selected;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.model.refreshScreenSources();
    });
  }

  @override
  Widget build(BuildContext context) => Dialog(
    insetPadding: const EdgeInsets.all(16),
    child: SizedBox(
      width: 760,
      height: min(600, MediaQuery.sizeOf(context).height - 48),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: ListenableBuilder(
          listenable: widget.model,
          builder: (context, _) {
            final model = widget.model;
            final selectedExists = model.screenSources.any(
              (s) => s.id == _selected,
            );
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Paylaşılacak ekran veya pencere',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Listeyi yenile',
                      onPressed: model.screenSourcesBusy
                          ? null
                          : model.refreshScreenSources,
                      icon: const Icon(Icons.refresh),
                    ),
                  ],
                ),
                if (model.screenSourcesBusy) const LinearProgressIndicator(),
                if (model.screenSourcesError != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      model.screenSourcesError!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                Expanded(
                  child: model.screenSources.isEmpty
                      ? Center(
                          child: Text(
                            model.screenSourcesBusy
                                ? 'Ekran ve pencereler aranıyor…'
                                : 'Paylaşılabilecek ekran veya pencere bulunamadı.',
                          ),
                        )
                      : GridView.builder(
                          gridDelegate:
                              const SliverGridDelegateWithMaxCrossAxisExtent(
                                maxCrossAxisExtent: 260,
                                childAspectRatio: 1.45,
                                crossAxisSpacing: 8,
                                mainAxisSpacing: 8,
                              ),
                          itemCount: model.screenSources.length,
                          itemBuilder: (context, index) {
                            final source = model.screenSources[index];
                            final chosen = source.id == _selected;
                            final icon = Icon(
                              source.isScreen
                                  ? Icons.desktop_windows
                                  : Icons.web_asset,
                              size: 40,
                            );
                            return Semantics(
                              selected: chosen,
                              button: true,
                              child: Card(
                                color: chosen
                                    ? Theme.of(
                                        context,
                                      ).colorScheme.secondaryContainer
                                    : null,
                                clipBehavior: Clip.antiAlias,
                                child: InkWell(
                                  key: ValueKey('screen-source-${source.id}'),
                                  onTap: model.screenSourcesBusy
                                      ? null
                                      : () => setState(
                                          () => _selected = source.id,
                                        ),
                                  child: Padding(
                                    padding: const EdgeInsets.all(8),
                                    child: Column(
                                      children: [
                                        Expanded(
                                          child:
                                              source.thumbnail == null ||
                                                  source.thumbnail!.isEmpty
                                              ? Center(child: icon)
                                              : Image.memory(
                                                  source.thumbnail!,
                                                  fit: BoxFit.contain,
                                                  gaplessPlayback: true,
                                                  errorBuilder:
                                                      (_, error, stack) =>
                                                          Center(child: icon),
                                                ),
                                        ),
                                        const SizedBox(height: 4),
                                        Row(
                                          children: [
                                            Icon(
                                              chosen
                                                  ? Icons.check_circle
                                                  : (source.isScreen
                                                        ? Icons.desktop_windows
                                                        : Icons.web_asset),
                                              size: 16,
                                            ),
                                            const SizedBox(width: 6),
                                            Expanded(
                                              child: Text(
                                                source.name,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Yalnızca seçtiğin görüntü paylaşılır. Sistem sesi paylaşılmaz.',
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Vazgeç'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: !model.screenSourcesBusy && selectedExists
                          ? () => Navigator.pop(context, _selected)
                          : null,
                      child: const Text('Paylaş'),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    ),
  );
}
