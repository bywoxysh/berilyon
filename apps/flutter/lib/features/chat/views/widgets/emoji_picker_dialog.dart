import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../data/models/emoji_catalog.dart';

/// All standard Unicode emoji, including skin tones, ZWJ sequences and flags.
/// This palette inserts text; custom uploaded emotes require their own API.
class EmojiPickerDialog extends StatefulWidget {
  const EmojiPickerDialog({super.key});

  @override
  State<EmojiPickerDialog> createState() => _EmojiPickerDialogState();
}

class _EmojiPickerDialogState extends State<EmojiPickerDialog> {
  late Future<EmojiCatalog> _catalog = EmojiCatalog.load();
  final _query = TextEditingController();
  final _scroll = ScrollController();
  int? _group;

  @override
  void dispose() {
    _query.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _filterChanged() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    title: const Text('Emoji seç'),
    content: SizedBox(
      width: 440,
      height: math.max(
        120,
        math.min(
          440,
          MediaQuery.sizeOf(context).height -
              MediaQuery.viewInsetsOf(context).bottom -
              180,
        ),
      ),
      child: FutureBuilder<EmojiCatalog>(
        future: _catalog,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: TextButton(
                onPressed: () => setState(() => _catalog = EmojiCatalog.load()),
                child: const Text('Emojiler yüklenemedi. Yeniden dene'),
              ),
            );
          }
          final catalog = snapshot.data;
          if (catalog == null) {
            return const Center(child: CircularProgressIndicator());
          }
          final items = catalog.search(_query.text, group: _group);
          return Column(
            children: [
              TextField(
                controller: _query,
                onChanged: (_) => _filterChanged(),
                decoration: InputDecoration(
                  labelText: 'Emoji ara',
                  hintText: 'Türkçe, English veya emoji',
                  isDense: true,
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _query.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Aramayı temizle',
                          onPressed: () {
                            _query.clear();
                            _filterChanged();
                          },
                          icon: const Icon(Icons.close),
                        ),
                ),
              ),
              const SizedBox(height: 8),
              DropdownButton<int>(
                value: _group ?? -1,
                isExpanded: true,
                menuMaxHeight: 320,
                borderRadius: BorderRadius.circular(12),
                items: [
                  const DropdownMenuItem(
                    value: -1,
                    child: Text('Tüm emojiler'),
                  ),
                  for (var i = 0; i < catalog.groups.length; i++)
                    DropdownMenuItem(
                      value: i,
                      child: Text(
                        catalog.groups[i],
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (value) {
                  _group = value == -1 ? null : value;
                  _filterChanged();
                },
              ),
              Expanded(
                child: items.isEmpty
                    ? const Center(child: Text('Emoji bulunamadı'))
                    : Scrollbar(
                        controller: _scroll,
                        thumbVisibility: true,
                        child: GridView.builder(
                          controller: _scroll,
                          padding: const EdgeInsets.only(right: 12),
                          gridDelegate:
                              SliverGridDelegateWithMaxCrossAxisExtent(
                                maxCrossAxisExtent: math.max(
                                  56,
                                  MediaQuery.textScalerOf(context).scale(40),
                                ),
                              ),
                          itemCount: items.length,
                          itemBuilder: (context, index) {
                            final item = items[index];
                            void choose() => Navigator.pop(context, item.text);
                            return Tooltip(
                              message: item.label,
                              excludeFromSemantics: true,
                              child: Semantics(
                                label: item.label,
                                button: true,
                                excludeSemantics: true,
                                onTap: choose,
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(12),
                                  onTap: choose,
                                  child: Center(
                                    child: Text(
                                      item.text,
                                      style: const TextStyle(
                                        fontSize: 28,
                                        fontFamily: 'BerilyonEmoji',
                                        fontFamilyFallback: ['Segoe UI Emoji'],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
              ),
            ],
          );
        },
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Kapat'),
      ),
    ],
  );
}
