import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Fold Turkish dotted/dotless I and accents for forgiving search.
String emojiSearchKey(String text) {
  var result = text.replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase();
  for (final pair in const [
    ('ı', 'i'),
    ('ş', 's'),
    ('ğ', 'g'),
    ('ü', 'u'),
    ('ö', 'o'),
    ('ç', 'c'),
    ('â', 'a'),
    ('î', 'i'),
    ('û', 'u'),
    ('é', 'e'),
  ]) {
    result = result.replaceAll(pair.$1, pair.$2);
  }
  return result.trim();
}

class EmojiEntry {
  EmojiEntry(this.text, this.group, this.label, String keywords)
    : searchKey = emojiSearchKey('$text $keywords');

  final String text, label, searchKey;
  final int group;
}

class EmojiCatalog {
  EmojiCatalog._(this.version, this.groups, this.entries);

  factory EmojiCatalog.fromJson(Map<String, dynamic> data) => EmojiCatalog._(
    data['version'] as String,
    List<String>.unmodifiable(data['groups'] as List),
    List<EmojiEntry>.unmodifiable(
      (data['entries'] as List).map((dynamic row) {
        final fields = row as List;
        return EmojiEntry(
          fields[0] as String,
          fields[1] as int,
          fields[2] as String,
          fields[3] as String,
        );
      }),
    ),
  );

  final String version;
  final List<String> groups;
  final List<EmojiEntry> entries;
  static Future<EmojiCatalog>? _cached;
  static EmojiCatalog? _loaded;

  /// Bundled data only: opening the picker never requires a network request.
  static Future<EmojiCatalog> load() {
    final loaded = _loaded;
    if (loaded != null) return SynchronousFuture(loaded);
    return _cached ??= _read().then((value) => _loaded = value).onError<Object>(
      (error, stack) {
        _cached = null;
        Error.throwWithStackTrace(error, stack);
      },
    );
  }

  static Future<EmojiCatalog> _read() async => EmojiCatalog.fromJson(
    jsonDecode(await rootBundle.loadString('assets/emoji/catalog.json'))
        as Map<String, dynamic>,
  );

  List<EmojiEntry> search(String query, {int? group}) {
    final words = emojiSearchKey(query).split(RegExp(r'\s+'));
    return entries
        .where(
          (entry) =>
              (group == null || entry.group == group) &&
              words.every(entry.searchKey.contains),
        )
        .toList(growable: false);
  }
}
