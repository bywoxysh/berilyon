import 'dart:typed_data';
import 'package:flutter/widgets.dart';

import '../../core/network/api_transport.dart';
import '../../data/services/profile_image_cache.dart';
import 'data_image.dart';

class ProfileImagesScope extends StatefulWidget {
  const ProfileImagesScope({
    super.key,
    required this.transport,
    required this.account,
    required this.child,
  });
  final ApiTransport transport;
  final String? account;
  final Widget child;
  @override
  State<ProfileImagesScope> createState() => _ProfileImagesScopeState();
}

class _ProfileImagesScopeState extends State<ProfileImagesScope> {
  late ProfileImageCache cache = ProfileImageCache(widget.transport);
  @override
  void didUpdateWidget(ProfileImagesScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.account != oldWidget.account ||
        widget.transport != oldWidget.transport) {
      cache.clear();
      cache = ProfileImageCache(widget.transport);
    }
  }

  @override
  void dispose() {
    cache.clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _Images(cache: cache, child: widget.child);
}

class _Images extends InheritedWidget {
  const _Images({required this.cache, required super.child});
  final ProfileImageCache cache;
  @override
  bool updateShouldNotify(_Images oldWidget) => cache != oldWidget.cache;
}

/// Inline images and negotiated API links share the existing bounded GIF/image
/// renderer. Downloads go through the transport service, never widget HTTP.
class ProfileImageBytes extends StatefulWidget {
  const ProfileImageBytes({
    super.key,
    required this.value,
    required this.builder,
    this.banner = false,
  });
  final String? value;
  final bool banner;
  final Widget Function(BuildContext, Uint8List?) builder;
  @override
  State<ProfileImageBytes> createState() => _ProfileImageBytesState();
}

class _ProfileImageBytesState extends State<ProfileImageBytes> {
  String? _source;
  bool? _banner;
  ProfileImageCache? _cache;
  Uint8List? _inline;
  Future<Uint8List?>? _future;
  @override
  Widget build(BuildContext context) {
    final cache = context.dependOnInheritedWidgetOfExactType<_Images>()?.cache;
    if (_source != widget.value ||
        _cache != cache ||
        _banner != widget.banner) {
      _source = widget.value;
      _cache = cache;
      _banner = widget.banner;
      _inline = widget.banner
          ? decodeBannerImage(widget.value)
          : decodeDataImage(widget.value);
      _future = ProfileImageCache.accepts(widget.value)
          ? cache?.load(widget.value!)
          : null;
    }
    if (_future == null) return widget.builder(context, _inline);
    return FutureBuilder<Uint8List?>(
      key: ValueKey((cache, _source)),
      future: _future,
      builder: (context, snapshot) => widget.builder(context, snapshot.data),
    );
  }
}
