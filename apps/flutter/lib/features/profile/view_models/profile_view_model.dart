import 'package:flutter/foundation.dart';

import '../../../core/network/api_problem.dart';
import '../../../data/models/person.dart';
import '../../../data/repositories/workspace_repository.dart';

class ProfileViewModel extends ChangeNotifier {
  ProfileViewModel(this._repository, this.person)
      : _avatar = person.avatar,
        _banner = person.banner;
  final WorkspaceRepository _repository;
  final Person person;
  String? _avatar, _banner, _error;
  bool _busy = false,
      _alive = true,
      _imageChanged = false,
      _bannerChanged = false;
  bool get busy => _busy;
  bool get imageChanged => _imageChanged;
  bool get bannerChanged => _bannerChanged;
  bool get hasImage => _avatar != null;
  bool get hasBanner => _banner != null;
  String? get avatar => _avatar;
  String? get banner => _banner;
  String? get error => _error;
  Person get preview => Person(
    id: person.id,
    handle: person.handle,
    username: person.username,
    discriminator: person.discriminator,
    tag: person.tag,
    name: person.name,
    bio: person.bio,
    color: person.color,
    avatar: _avatar,
    banner: _banner,
  );
  Future<void> pickImage({
    Future<Uint8List?> Function(Uint8List bytes)? edit,
  }) async {
    if (_busy) return;
    _busy = true;
    _error = null;
    _notify();
    try {
      final image = await _repository.pickProfileImage(edit: edit);
      if (_alive && image != null) {
        _avatar = image;
        _imageChanged = true;
      }
    } catch (e) {
      if (_alive) _error = readableProblem(e);
    } finally {
      _busy = false;
      _notify();
    }
  }

  void removeImage() {
    if (_busy) return;
    _avatar = null;
    _imageChanged = true;
    _notify();
  }

  Future<void> pickBanner({
    Future<Uint8List?> Function(Uint8List bytes)? edit,
  }) async {
    if (_busy) return;
    _busy = true;
    _error = null;
    _notify();
    try {
      final banner = await _repository.pickProfileBanner(edit: edit);
      if (_alive && banner != null) {
        _banner = banner;
        _bannerChanged = true;
      }
    } catch (e) {
      if (_alive) _error = readableProblem(e);
    } finally {
      _busy = false;
      _notify();
    }
  }

  void removeBanner() {
    if (_busy) return;
    _banner = null;
    _bannerChanged = true;
    _notify();
  }

  Future<bool> save({
    required String name,
    required String bio,
    required String username,
    required String discriminator,
  }) async {
    if (_busy) return false;
    if (name.trim().isEmpty ||
        name.trim().length > 60 ||
        bio.trim().length > 500 ||
        !RegExp(r'^[A-Za-z][A-Za-z0-9_]{2,31}$').hasMatch(username.trim()) ||
        !RegExp(r'^[0-9]{4}$').hasMatch(discriminator)) {
      _error = 'Adı, açıklamayı ve kullanıcı etiketini kontrol et.';
      _notify();
      return false;
    }
    _busy = true;
    _error = null;
    _notify();
    try {
      await _repository.updateProfile({
        'name': name.trim(),
        'bio': bio.trim(),
        'color': person.color,
        'username': username.trim(),
        'discriminator': discriminator,
        if (_imageChanged) 'avatar': _avatar,
        if (_bannerChanged) 'banner': _banner,
      });
      return _alive;
    } catch (e) {
      if (_alive) {
        _error = gifRefusal(e, [_avatar, _banner]) ?? readableProblem(e);
      }
      return false;
    } finally {
      _busy = false;
      _notify();
    }
  }

  void _notify() {
    if (_alive) notifyListeners();
  }

  @override
  void dispose() {
    _alive = false;
    super.dispose();
  }
}
