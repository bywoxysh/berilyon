import 'package:flutter/material.dart';

import '../../../data/models/conversation.dart';
import '../../../ui/core/bounded_memory_image.dart';
import '../../../ui/core/profile_image_bytes.dart';
import '../../../ui/core/group_avatar.dart';
import '../../../ui/core/theme/berilyon_style.dart';
import '../../profile/views/image_editor_dialog.dart';
import '../view_models/group_settings_view_model.dart';

class GroupSettingsDialog extends StatefulWidget {
  const GroupSettingsDialog({super.key, required this.model});

  final GroupSettingsViewModel model;

  @override
  State<GroupSettingsDialog> createState() => _GroupSettingsDialogState();
}

class _GroupSettingsDialogState extends State<GroupSettingsDialog> {
  late final _name = TextEditingController(text: widget.model.group.name ?? '');
  late final _about = TextEditingController(
    text: widget.model.group.description,
  );

  @override
  void dispose() {
    _name.dispose();
    _about.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final saved = await widget.model.save(
      name: _name.text,
      description: _about.text,
    );
    if (mounted && saved != null) Navigator.pop<Conversation>(context, saved);
  }

  @override
  Widget build(BuildContext context) {
    final style = BerilyonStyle.of(context);
    final model = widget.model;
    final group = model.group;
    final label = TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w600,
      color: style.text2,
    );
    return Dialog(
      backgroundColor: style.panel,
      shape: RoundedRectangleBorder(borderRadius: style.borderRadius),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: ListenableBuilder(
          listenable: Listenable.merge([model, _name]),
          builder: (context, _) {
            return SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Grup ayarları',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: style.text,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text('Banner', style: label),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: style.borderRadius,
                    child: AspectRatio(
                      aspectRatio: 5,
                      child: ProfileImageBytes(
                        value: model.banner,
                        banner: true,
                        builder: (context, bannerBytes) => bannerBytes != null
                            ? BoundedMemoryImage(
                                bytes: bannerBytes,
                                fit: BoxFit.cover,
                                width: double.infinity,
                                height: double.infinity,
                                playback: GifPlayback.always,
                                fallback: const SizedBox.shrink(),
                              )
                            : ColoredBox(
                                color: style.panelAlt,
                                child: Center(
                                  child: Text(
                                    'Banner yok',
                                    style: TextStyle(
                                      color: style.text2,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                              ),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      TextButton(
                        onPressed: model.busy
                            ? null
                            : () => model.pickBanner(
                                edit: (bytes) => showImageEditor(
                                  context,
                                  bytes,
                                  aspect: 5,
                                  outputWidth: 1200,
                                  title: 'Banner Düzenle',
                                  subtitle:
                                      "Grup banner'ını kırp, yakınlaştır ve ayarla.",
                                ),
                              ),
                        child: const Text('Banner değiştir'),
                      ),
                      TextButton(
                        onPressed: model.busy || model.banner == null
                            ? null
                            : model.removeBanner,
                        child: const Text('Kaldır'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text('Grup resmi', style: label),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      GroupAvatar(
                        size: 72,
                        playback: GifPlayback.always,
                        group: Conversation(
                          id: group.id,
                          kind: 'group',
                          members: group.members,
                          createdAt: group.createdAt,
                          name: _name.text.trim().isEmpty
                              ? group.name
                              : _name.text.trim(),
                          icon: model.icon,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Wrap(
                          children: [
                            TextButton(
                              onPressed: model.busy
                                  ? null
                                  : () => model.pickIcon(
                                      edit: (bytes) => showImageEditor(
                                        context,
                                        bytes,
                                        title: 'Grup Resmi Düzenle',
                                        subtitle:
                                            'Grup resmini kırp, yakınlaştır ve ayarla.',
                                      ),
                                    ),
                              child: const Text('Resmi değiştir'),
                            ),
                            TextButton(
                              onPressed: model.busy || model.icon == null
                                  ? null
                                  : model.removeIcon,
                              child: const Text('Kaldır'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _name,
                    maxLength: 80,
                    decoration: const InputDecoration(labelText: 'Grup adı'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _about,
                    maxLines: 3,
                    maxLength: 500,
                    decoration: const InputDecoration(labelText: 'Açıklama'),
                  ),
                  if (model.error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      model.error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                        fontSize: 13,
                      ),
                    ),
                  ],
                  if (model.busy) ...[
                    const SizedBox(height: 16),
                    const LinearProgressIndicator(),
                  ],
                  const SizedBox(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: model.busy
                            ? null
                            : () => Navigator.pop(context),
                        child: const Text('Vazgeç'),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: model.busy ? null : _save,
                        child: const Text('Kaydet'),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
