import 'image_editor_dialog.dart';
import 'package:flutter/material.dart';

import '../../../ui/core/avatar.dart';
import '../view_models/profile_view_model.dart';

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

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.model,
    builder: (context, _) => AlertDialog(
      title: const Text('Profilim'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Avatar(person: widget.model.preview, size: 72),
              Wrap(
                alignment: WrapAlignment.center,
                children: [
                  TextButton(
                    onPressed: widget.model.busy
                        ? null
                        : () => widget.model.pickImage(
                            edit: (bytes) => showImageEditor(context, bytes),
                          ),
                    child: const Text('Fotoğraf seç'),
                  ),
                  TextButton(
                    onPressed: widget.model.busy
                        ? null
                        : widget.model.removeImage,
                    child: const Text('Fotoğrafı kaldır'),
                  ),
                ],
              ),
              const Text(
                'En fazla 1 MB • Görsel 512 piksele küçültülür.',
                style: TextStyle(fontSize: 12),
              ),
              if (widget.model.imageChanged)
                Text(
                  widget.model.hasImage
                      ? 'Fotoğraf hazır'
                      : 'Fotoğraf kaldırılacak.',
                ),
              const SizedBox(height: 16),
              TextField(
                controller: _name,
                maxLength: 60,
                decoration: const InputDecoration(labelText: 'Görünen ad'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _bio,
                maxLength: 500,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(labelText: 'Hakkımda'),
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
                      ),
                    ),
                  ),
                  const Padding(padding: EdgeInsets.all(12), child: Text('#')),
                  SizedBox(
                    width: 90,
                    child: TextField(
                      controller: _discriminator,
                      maxLength: 4,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Etiket'),
                    ),
                  ),
                ],
              ),
              if (widget.model.busy) const LinearProgressIndicator(),
              if (widget.model.error != null)
                Text(
                  widget.model.error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: widget.model.busy ? null : () => Navigator.pop(context),
          child: const Text('Vazgeç'),
        ),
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
                  if (context.mounted && saved) Navigator.pop(context);
                },
          child: const Text('Kaydet'),
        ),
      ],
    ),
  );
}
