import 'package:flutter/material.dart';

import '../../../ui/core/theme/qube_style.dart';
import '../view_models/profile_view_model.dart';
import 'image_editor_dialog.dart';
import 'user_banner_header.dart';

class ProfileDialog extends StatefulWidget {
  const ProfileDialog({super.key, required this.model});
  final ProfileViewModel model;
  @override
  State<ProfileDialog> createState() => _ProfileDialogState();
}

class _ProfileDialogState extends State<ProfileDialog> {
  late final _name = TextEditingController(text: widget.model.person.name),
      _bio = TextEditingController(text: widget.model.person.bio),
      _username = TextEditingController(text: widget.model.person.username),
      _discriminator = TextEditingController(
        text: widget.model.person.discriminator,
      );

  @override
  void dispose() {
    _name.dispose();
    _bio.dispose();
    _username.dispose();
    _discriminator.dispose();
    super.dispose();
  }

  void _onPickBanner() {
    widget.model.pickBanner(
      edit: (bytes) => showImageEditor(
        context,
        bytes,
        aspect: 3,
        outputWidth: 1200,
        title: 'Banner Düzenle',
        subtitle: 'Profil banner’ını kırp, yakınlaştır ve ayarla.',
      ),
    );
  }

  void _onPickAvatar() {
    widget.model.pickImage(
      edit: (bytes) => showImageEditor(
        context,
        bytes,
        aspect: 1,
        outputWidth: 512,
        title: 'Profil Resmi Düzenle',
        subtitle: 'Profil görselini kırp, yakınlaştır ve ayarla.',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final style = QubeStyle.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([widget.model, _name, _username, _discriminator]),
      builder: (context, _) {
        final previewPerson = widget.model.preview;
        return Dialog(
          backgroundColor: style.panel,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          clipBehavior: Clip.antiAlias,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Discord tarzı ortalı banner + avatar önizleme başlığı
                  UserBannerHeader(
                    person: previewPerson,
                    bannerHeight: 130,
                    avatarSize: 84,
                    onEditBanner: widget.model.busy ? null : _onPickBanner,
                    onEditAvatar: widget.model.busy ? null : _onPickAvatar,
                    topTrailing: IconButton(
                      icon: const Icon(
                        Icons.close,
                        color: Colors.white70,
                        size: 20,
                      ),
                      onPressed: widget.model.busy
                          ? null
                          : () => Navigator.pop(context),
                      tooltip: 'Kapat',
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Hızlı Görsel Eylemleri (Banner & Avatar)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: style.panelAlt,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(Icons.image_outlined,
                                      size: 16, color: style.accent),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Banner & Profil Fotoğrafı',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: style.text2,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 8,
                                runSpacing: 4,
                                children: [
                                  TextButton.icon(
                                    onPressed: widget.model.busy
                                        ? null
                                        : _onPickBanner,
                                    icon: const Icon(Icons.panorama, size: 16),
                                    label: const Text('Banner Seç'),
                                  ),
                                  if (widget.model.hasBanner)
                                    TextButton(
                                      onPressed: widget.model.busy
                                          ? null
                                          : widget.model.removeBanner,
                                      child: const Text('Banner’ı Kaldır'),
                                    ),
                                  TextButton.icon(
                                    onPressed: widget.model.busy
                                        ? null
                                        : _onPickAvatar,
                                    icon: const Icon(
                                      Icons.account_circle,
                                      size: 16,
                                    ),
                                    label: const Text('Fotoğraf Seç'),
                                  ),
                                  if (widget.model.hasImage)
                                    TextButton(
                                      onPressed: widget.model.busy
                                          ? null
                                          : widget.model.removeImage,
                                      child: const Text('Fotoğrafı Kaldır'),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: _name,
                          maxLength: 60,
                          decoration: const InputDecoration(
                            labelText: 'Görünen ad',
                            filled: true,
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _bio,
                          maxLength: 500,
                          minLines: 2,
                          maxLines: 4,
                          decoration: const InputDecoration(
                            labelText: 'Hakkımda',
                            filled: true,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _username,
                                maxLength: 32,
                                decoration: const InputDecoration(
                                  labelText: 'Kullanıcı adı',
                                  filled: true,
                                ),
                              ),
                            ),
                            const Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 16,
                              ),
                              child: Text(
                                '#',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 90,
                              child: TextField(
                                controller: _discriminator,
                                maxLength: 4,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'Etiket',
                                  filled: true,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (widget.model.busy) ...[
                          const SizedBox(height: 12),
                          const LinearProgressIndicator(),
                        ],
                        if (widget.model.error != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            widget.model.error!,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                              fontSize: 13,
                            ),
                          ),
                        ],
                        const SizedBox(height: 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            TextButton(
                              onPressed: widget.model.busy
                                  ? null
                                  : () => Navigator.pop(context),
                              child: const Text('Vazgeç'),
                            ),
                            const SizedBox(width: 8),
                            FilledButton(
                              onPressed: widget.model.busy
                                  ? null
                                  : () async {
                                      final saved = await widget.model.save(
                                        name: _name.text,
                                        bio: _bio.text,
                                        username: _username.text,
                                        discriminator: _discriminator.text,
                                      );
                                      if (context.mounted && saved) {
                                        Navigator.pop(context);
                                      }
                                    },
                              child: const Text('Kaydet'),
                            ),
                          ],
                        ),
                      ],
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
}
