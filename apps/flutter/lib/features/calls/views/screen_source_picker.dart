import 'dart:math';

import 'package:flutter/material.dart';

import '../../../data/models/screen_source.dart';
import '../../../data/models/stream_quality.dart';
import '../../../ui/core/theme/berilyon_style.dart';
import '../view_models/call_view_model.dart';

/// Paylaşılacak ekran veya pencereyi seçtiren pencere: üstte ekranlar, altta
/// pencereler; her kutuda önizleme, altında ad.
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

  static const _grid = SliverGridDelegateWithMaxCrossAxisExtent(
    maxCrossAxisExtent: 230,
    mainAxisExtent: 156,
    crossAxisSpacing: 12,
    mainAxisSpacing: 12,
  );

  Widget _section(BerilyonStyle style, String title, int count) => Padding(
    padding: const EdgeInsets.only(top: 8, bottom: 10),
    child: Text(
      '$title · $count',
      style: TextStyle(
        color: style.text2,
        fontSize: 12,
        fontWeight: FontWeight.w700,
        letterSpacing: .6,
      ),
    ),
  );

  Widget _tile(BerilyonStyle style, ScreenSource source, bool busy) {
    final chosen = source.id == _selected;
    final fallback = Center(
      child: Icon(
        source.isScreen ? Icons.desktop_windows : Icons.web_asset,
        size: 36,
        color: style.text2,
      ),
    );
    final thumb = source.thumbnail;
    return Semantics(
      selected: chosen,
      button: true,
      label: source.name,
      child: Material(
        color: chosen
            ? style.accent.withValues(alpha: .16)
            : style.panelAlt.withValues(alpha: .6),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: chosen ? style.accent : style.border,
            width: chosen ? 2 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey('screen-source-${source.id}'),
          onTap: busy ? null : () => setState(() => _selected = source.id),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.black,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: thumb == null || thumb.isEmpty
                          ? fallback
                          : Image.memory(
                              thumb,
                              fit: BoxFit.contain,
                              gaplessPlayback: true,
                              errorBuilder: (_, error, stack) => fallback,
                            ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(
                      chosen
                          ? Icons.check_circle
                          : (source.isScreen
                                ? Icons.desktop_windows
                                : Icons.web_asset),
                      size: 15,
                      color: chosen ? style.accent : style.text2,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        source.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: style.text, fontSize: 13),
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
  }

  @override
  Widget build(BuildContext context) {
    final style = BerilyonStyle.of(context);
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      backgroundColor: style.panel,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 820,
          maxHeight: min(640, MediaQuery.sizeOf(context).height - 48),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
          child: ListenableBuilder(
            listenable: widget.model,
            builder: (context, _) {
              final model = widget.model;
              final sources = model.screenSources;
              final screens = sources.where((s) => s.isScreen).toList();
              final windows = sources.where((s) => !s.isScreen).toList();
              final selectedExists = sources.any((s) => s.id == _selected);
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
                    child: sources.isEmpty
                        ? Center(
                            child: Text(
                              model.screenSourcesBusy
                                  ? 'Ekran ve pencereler aranıyor…'
                                  : 'Paylaşılabilecek ekran veya pencere bulunamadı.',
                            ),
                          )
                        : CustomScrollView(
                            slivers: [
                              if (screens.isNotEmpty) ...[
                                SliverToBoxAdapter(
                                  child: _section(
                                    style,
                                    'EKRANLAR',
                                    screens.length,
                                  ),
                                ),
                                SliverGrid.builder(
                                  gridDelegate: _grid,
                                  itemCount: screens.length,
                                  itemBuilder: (_, i) => _tile(
                                    style,
                                    screens[i],
                                    model.screenSourcesBusy,
                                  ),
                                ),
                              ],
                              if (windows.isNotEmpty) ...[
                                SliverToBoxAdapter(
                                  child: _section(
                                    style,
                                    'PENCERELER',
                                    windows.length,
                                  ),
                                ),
                                SliverGrid.builder(
                                  gridDelegate: _grid,
                                  itemCount: windows.length,
                                  itemBuilder: (_, i) => _tile(
                                    style,
                                    windows[i],
                                    model.screenSourcesBusy,
                                  ),
                                ),
                              ],
                              SliverToBoxAdapter(
                                child: Padding(
                                  padding: const EdgeInsets.only(top: 8, bottom: 4),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.high_quality, size: 16),
                                      const SizedBox(width: 6),
                                      Text(
                                        'Yayın Kalitesi:',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: style.text2,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Wrap(
                                          spacing: 4,
                                          runSpacing: 2,
                                          children: [
                                            for (final preset
                                                in StreamQualityPreset.values)
                                              ChoiceChip(
                                                visualDensity:
                                                    VisualDensity.compact,
                                                materialTapTargetSize:
                                                    MaterialTapTargetSize.shrinkWrap,
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 4,
                                                ),
                                                label: Text(
                                                  preset.label,
                                                  style: const TextStyle(
                                                    fontSize: 10,
                                                  ),
                                                ),
                                                selected: model.quality == preset,
                                                onSelected: (selected) {
                                                  if (selected) {
                                                    model.setQuality(preset);
                                                  }
                                                },
                                              ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SliverToBoxAdapter(
                                child: SizedBox(height: 8),
                              ),
                            ],
                          ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Yalnızca seçtiğin görüntü paylaşılır. Sistem sesi paylaşılmaz.',
                          style: TextStyle(color: style.text2, fontSize: 12),
                        ),
                      ),
                      const SizedBox(width: 12),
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
}
