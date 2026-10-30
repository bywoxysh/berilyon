import 'package:flutter/foundation.dart';

import '../../../core/network/api_problem.dart';
import '../../../data/models/conversation.dart';
import '../../../data/repositories/workspace_repository.dart';

typedef ImageEditHook = Future<Uint8List?> Function(Uint8List bytes);

class GroupSettingsViewModel extends ChangeNotifier {
  GroupSettingsViewModel(this._repository, this.group)
    : icon = group.icon,
      banner = group.banner;

  final WorkspaceRepository _repository;
  final Conversation group;
  String? icon, banner, error;
  bool busy = false;
  bool _iconChanged = false, _bannerChanged = false, _alive = true;

  Future<void> pickIcon({ImageEditHook? edit}) =>
      _pick(banner: false, edit: edit);

  Future<void> pickBanner({ImageEditHook? edit}) =>
      _pick(banner: true, edit: edit);

  Future<void> _pick({required bool banner, ImageEditHook? edit}) async {
    if (busy) return;
    busy = true;
    error = null;
    notifyListeners();
    try {
      final image = await _repository.pickGroupImage(
        banner: banner,
        edit: edit,
      );
      if (image != null) {
        if (banner) {
          this.banner = image;
          _bannerChanged = true;
        } else {
          icon = image;
          _iconChanged = true;
        }
      }
    } catch (e) {
      error = readableProblem(e);
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  void removeIcon() {
    icon = null;
    _iconChanged = true;
    notifyListeners();
  }

  void removeBanner() {
    banner = null;
    _bannerChanged = true;
    notifyListeners();
  }

  /// Saves name, description and any changed picture; null on failure (the
  /// reason is in [error]).
  Future<Conversation?> save({
    required String name,
    required String description,
  }) async {
    if (busy) return null;
    final title = name.trim(), about = description.trim();
    if (title.isEmpty || title.length > 80 || about.length > 500) {
      error = 'Grup adı 1-80, açıklama en çok 500 karakter olmalı.';
      notifyListeners();
      return null;
    }
    busy = true;
    error = null;
    notifyListeners();
    try {
      final updated = await _repository.updateGroupProfile(group.id, {
        'name': title,
        'description': about,
        if (_iconChanged) 'icon': icon,
        if (_bannerChanged) 'banner': banner,
      });
      _iconChanged = _bannerChanged = false;
      return updated;
    } catch (e) {
      error = gifRefusal(e, [icon, banner]) ?? readableProblem(e);
      return null;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  @override
  void notifyListeners() {
    if (_alive) super.notifyListeners();
  }

  @override
  void dispose() {
    _alive = false;
    super.dispose();
  }
}
