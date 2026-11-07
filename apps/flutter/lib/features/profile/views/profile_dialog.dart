import 'package:flutter/material.dart';

import '../view_models/profile_view_model.dart';
import 'image_editor_dialog.dart';
import 'profile_card.dart';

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
    return ListenableBuilder(
      listenable: Listenable.merge([
        widget.model,
        _name,
        _username,
        _discriminator,
      ]),
      builder: (context, _) {
        final model = widget.model;
        final busy = model.busy;
        return Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          insetPadding: const EdgeInsets.all(16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: SingleChildScrollView(
              clipBehavior: Clip.none,
              child: ProfileCard(
                person: model.preview,
                online: true,
                onClose: busy ? null : () => Navigator.pop(context),
                // Banner'daki kalem ve avatar: tıklayınca değiştir / kaldır menüsü.
                onEditBanner: busy ? null : _onPickBanner,
                onRemoveBanner: busy ? null : model.removeBanner,
                onEditAvatar: busy ? null : _onPickAvatar,
                onRemoveAvatar: busy ? null : model.removeImage,
                children: [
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
                  if (busy) ...[
                    const SizedBox(height: 12),
                    const LinearProgressIndicator(),
                  ],
                  if (model.error != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      model.error!,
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
                        onPressed: busy ? null : () => Navigator.pop(context),
                        child: const Text('Vazgeç'),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: busy
                            ? null
                            : () async {
                                final saved = await model.save(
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
          ),
        );
      },
    );
  }
}
