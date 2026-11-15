import '../../../ui/core/person_context_menu.dart';
import 'package:flutter/material.dart';

import '../../../data/models/person.dart';
import '../../../data/models/chat_message.dart';
import '../../../ui/core/avatar.dart';
import '../../../ui/core/group_avatar.dart';
import '../../../ui/core/bounded_memory_image.dart';
import '../../../ui/core/draft_edit.dart';
import '../../../ui/core/emoji_text.dart';
import '../../../ui/core/theme/berilyon_style.dart';
import '../../calls/view_models/call_view_model.dart';
import '../../groups/views/group_header.dart';
import '../view_models/workspace_view_model.dart';
import 'widgets/message_bubble.dart';
import 'widgets/message_composer.dart';
import 'widgets/emoji_picker_dialog.dart';

class ChatView extends StatefulWidget {
  const ChatView({
    super.key,
    required this.model,
    required this.calls,
    required this.me,
    required this.onBack,
    this.onInvite,
    this.onSettings,
    this.onSearch,
    this.onProfile,
  });
  final WorkspaceViewModel model;
  final CallViewModel calls;
  final Person me;
  final VoidCallback onBack;
  final VoidCallback? onInvite, onSettings;
  final VoidCallback? onSearch;
  final void Function(Person)? onProfile;
  @override
  State<ChatView> createState() => _ChatViewState();
}

class _ChatViewState extends State<ChatView> {
  final _draft = EmojiTextEditingController(), _scroll = ScrollController();
  final _draftFocus = FocusNode();
  ChatMessage? _reply;
  @override
  void dispose() {
    _draft.dispose();
    _scroll.dispose();
    _draftFocus.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    // Enter ve Gönder düğmesi alanı odaktan çıkarır; art arda yazabilmek için
    // odak yazı alanında kalır.
    _draftFocus.requestFocus();
    final text = _draft.text;
    final reply = _reply;
    final accepted = await widget.model.sendDraft(
      text,
      reply: reply == null
          ? null
          : MessageReply(
              id: reply.id,
              authorId: reply.authorId,
              text: reply.text,
            ),
    );
    if (!mounted) return;
    if (accepted) {
      if (_draft.text == text) _draft.clear();
      if (identical(_reply, reply)) setState(() => _reply = null);
    }
    _draftFocus.requestFocus();
  }

  Future<void> _emoji() async {
    final before = _draft.value;
    final emoji = await showDialog<String>(
      context: context,
      builder: (_) => const EmojiPickerDialog(),
    );
    if (!mounted || emoji == null) return;
    final current = _draft.value;
    final updated = insertDraftText(
      current.text == before.text
          ? current.copyWith(selection: before.selection)
          : current,
      emoji,
    );
    if (updated == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Mesaj en fazla 4000 karakter olabilir.')),
      );
    } else {
      _draft.value = updated;
      _draftFocus.requestFocus();
    }
  }

  Future<void> _file(Attachment a) async {
    try {
      if (!a.mime.startsWith('image/')) {
        await widget.model.saveFile(a);
        return;
      }
      final bytes = await widget.model.download(a, preview: true);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => Dialog(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000, maxHeight: 750),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  title: Text(a.name),
                  trailing: IconButton(
                    tooltip: 'Kapat',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ),
                Flexible(
                  child: InteractiveViewer(
                    child: BoundedMemoryImage(
                      bytes: bytes,
                      cacheWidth: 1536,
                      fallback: const Padding(
                        padding: EdgeInsets.all(32),
                        child: Text(
                          'Görsel önizlemesi oluşturulamadı (en fazla 4096 × 4096).',
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    } catch (e) {
      widget.model.showError(e);
    }
  }

  Future<void> _edit(ChatMessage m) async {
    final input = EmojiTextEditingController(text: m.text);
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Mesajı düzenle'),
        content: TextField(
          controller: input,
          maxLines: 5,
          maxLength: 4000,
          decoration: const InputDecoration(labelText: 'Mesaj'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, input.text),
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );
    input.dispose();
    if (result != null) {
      try {
        await widget.model.edit(m, result);
      } catch (e) {
        widget.model.showError(e);
      }
    }
  }

  Future<void> _delete(ChatMessage m) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Mesaj silinsin mi?'),
        content: const Text('Bu mesaj sohbetten kaldırılacak.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (yes == true) {
      try {
        await widget.model.delete(m);
      } catch (e) {
        widget.model.showError(e);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.model.selected;
    if (c == null) return const Center(child: Text('Bir sohbet seç.'));
    final people = {
      for (final p in c.members) p.id: p,
      widget.me.id: widget.me,
    };
    final messages = widget.model.messages;
    final pending = widget.model.pending;
    // The client ID survives acknowledgement, keeping the same list element
    // and text selection when a local message becomes a server message.
    final messageKeys = [
      for (final p in pending.reversed) ValueKey('${c.id}:${p.clientId}'),
      for (final m in messages.reversed) ValueKey('${c.id}:${m.clientId}'),
    ];
    final indices = {
      for (var i = 0; i < messageKeys.length; i++) messageKeys[i]: i,
    };
    final isGroup = c.kind == 'group';
    // The group profile is pinned above the list and never scrolls away; an
    // empty group also shows the "chat starts here" note.
    final showIntro =
        isGroup &&
        messages.isEmpty &&
        widget.model.pending.isEmpty &&
        !widget.model.hasHistory;
    final total =
        messages.length +
        widget.model.pending.length +
        (widget.model.hasHistory ? 1 : 0);
    // Aramadayken büyük grup kartı yerine ince başlık görünür; arama alanı
    // sohbetin üstünü kaplar.
    final inCall =
        widget.calls.phase != 'idle' &&
        widget.calls.active?.conversationId == c.id;
    return Column(
      children: [
        if (c.kind == 'group' && !inCall)
          GroupProfileCard(
            group: c,
            leading: MediaQuery.sizeOf(context).width < 760
                ? IconButton(
                    tooltip: 'Sohbetlere dön',
                    onPressed: widget.onBack,
                    icon: const Icon(Icons.arrow_back),
                  )
                : null,
            actions: [
              if (widget.onSettings != null)
                IconButton(
                  tooltip: 'Grup ayarları',
                  onPressed: widget.onSettings,
                  icon: const Icon(Icons.settings_outlined),
                ),
              if (widget.onSearch != null)
                IconButton(
                  tooltip: 'Mesajlarda ara',
                  onPressed: widget.onSearch,
                  icon: const Icon(Icons.search),
                ),
              const SizedBox(width: 4),
              FilledButton.tonalIcon(
                onPressed: widget.calls.phase == 'idle'
                    ? () => widget.calls.start(c)
                    : null,
                icon: const Icon(Icons.call_outlined, size: 18),
                label: const Text('Grubu ara'),
              ),
            ],
          )
        else
          Material(
            color: Theme.of(context).colorScheme.surface,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Row(
                children: [
                  if (MediaQuery.sizeOf(context).width < 760)
                    IconButton(
                      tooltip: 'Sohbetlere dön',
                      onPressed: widget.onBack,
                      icon: const Icon(Icons.arrow_back),
                    ),
                  if (c.kind == 'direct' && widget.onProfile != null)
                    IconButton(
                      tooltip: 'Kullanıcı profilini aç',
                      onPressed: () {
                        final person = c.members
                            .where((p) => p.id != widget.me.id)
                            .firstOrNull;
                        if (person != null) widget.onProfile!(person);
                      },
                      icon: Avatar(
                        person: c.members
                            .where((p) => p.id != widget.me.id)
                            .firstOrNull,
                        label: c.title(widget.me.id),
                        size: 36,
                      ),
                    )
                  else if (c.kind == 'group')
                    GroupAvatar(group: c, size: 36)
                  else
                    Avatar(label: c.title(widget.me.id), size: 36),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        PersonContextTarget(
                          person: c.kind == 'direct'
                              ? c.members
                                    .where((p) => p.id != widget.me.id)
                                    .firstOrNull
                              : null,
                          child: Text(
                            c.title(widget.me.id),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        Text(
                          c.kind == 'group'
                              ? '${c.members.length} kişi'
                              : 'Özel sohbet',
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ],
                    ),
                  ),
                  if (c.kind == 'group' && widget.onInvite != null)
                    IconButton(
                      tooltip: 'Davet bağlantısı',
                      onPressed: widget.onInvite,
                      icon: const Icon(Icons.person_add_alt),
                    ),
                  if (widget.onSearch != null)
                    IconButton(
                      tooltip: 'Mesajlarda ara',
                      onPressed: widget.onSearch,
                      icon: const Icon(Icons.search),
                    ),
                  if (c.kind == 'group' && widget.onSettings != null)
                    IconButton(
                      tooltip: 'Grup ayarları',
                      onPressed: widget.onSettings,
                      icon: const Icon(Icons.settings_outlined),
                    ),
                  IconButton.filledTonal(
                    tooltip: 'Sesli görüşme başlat veya katıl',
                    onPressed: widget.calls.phase == 'idle'
                        ? () => widget.calls.start(c)
                        : null,
                    icon: const Icon(Icons.call_outlined),
                  ),
                ],
              ),
            ),
          ),
        Expanded(
          child: messages.isEmpty && pending.isEmpty && widget.model.loading
              ? const Center(child: CircularProgressIndicator())
              : showIntro
              ? const Center(child: _EmptyChat())
              : ListView.builder(
                  controller: _scroll,
                  reverse: true,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  itemCount: total,
                  findChildIndexCallback: (key) => indices[key],
                  itemBuilder: (context, index) {
                    if (index < pending.length) {
                      final p = pending.reversed.elementAt(index);
                      return MessageBubble(
                        key: messageKeys[index],
                        message: ChatMessage(
                          id: p.clientId,
                          clientId: p.clientId,
                          conversationId: p.conversationId,
                          authorId: widget.me.id,
                          text: p.text,
                          position: '0',
                          createdAt: p.createdAt,
                          attachments: p.attachments,
                          replyToId: p.reply?.id,
                          reply: p.reply,
                        ),
                        replyAuthor: people[p.reply?.authorId]?.name,
                        author: widget.me,
                        mine: true,
                        sending: !p.failed,
                        failed: p.failed,
                        onRetry: () => widget.model.retry(p.clientId),
                        onFile: _file,
                        loadImage: (a) =>
                            widget.model.download(a, preview: true),
                        onEdit: () {},
                        onDelete: () {},
                        onProfile: widget.onProfile == null
                            ? null
                            : () => widget.onProfile!(widget.me),
                      );
                    }
                    final i = index - pending.length;
                    if (i >= messages.length) {
                      return Center(
                        child: TextButton(
                          onPressed: widget.model.loadingHistory
                              ? null
                              : widget.model.loadHistory,
                          child: Text(
                            widget.model.loadingHistory
                                ? 'Yükleniyor…'
                                : 'Önceki mesajları yükle',
                          ),
                        ),
                      );
                    }
                    final m = messages.reversed.elementAt(i);
                    return MessageBubble(
                      key: messageKeys[index],
                      message: m,
                      replyAuthor: people[m.reply?.authorId]?.name,
                      onReply: () {
                        setState(() => _reply = m);
                        _draftFocus.requestFocus();
                      },
                      author: people[m.authorId],
                      mine: m.authorId == widget.me.id,
                      onFile: _file,
                      loadImage: (a) => widget.model.download(a, preview: true),
                      onEdit: () => _edit(m),
                      onDelete: () => _delete(m),
                      onProfile:
                          people[m.authorId] == null || widget.onProfile == null
                          ? null
                          : () => widget.onProfile!(people[m.authorId]!),
                    );
                  },
                ),
        ),
        if (widget.model.error != null)
          Padding(
            padding: const EdgeInsets.all(8),
            child: Text(
              widget.model.error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        if (widget.model.draftAttachments.isNotEmpty)
          Wrap(
            spacing: 6,
            children: widget.model.draftAttachments
                .map(
                  (f) => InputChip(
                    label: Text(f.name),
                    onDeleted: () => widget.model.removeDraftAttachment(f.id),
                  ),
                )
                .toList(),
          ),
        if (_reply != null)
          Material(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            child: ListTile(
              dense: true,
              leading: const Icon(Icons.reply),
              title: Text(
                '${people[_reply!.authorId]?.name ?? 'Kullanıcı'} kişisine yanıt',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(
                _reply!.text.isEmpty ? 'Dosya eki' : _reply!.text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: IconButton(
                tooltip: 'Yanıtlamayı iptal et',
                onPressed: () => setState(() => _reply = null),
                icon: const Icon(Icons.close),
              ),
            ),
          ),
        MessageComposer(
          controller: _draft,
          focusNode: _draftFocus,
          members: c.members,
          uploading: widget.model.uploading,
          onAttach: widget.model.uploading
              ? null
              : widget.model.pickDraftAttachment,
          onEmoji: _emoji,
          onSend: _send,
        ),
      ],
    );
  }
}

class _EmptyChat extends StatelessWidget {
  const _EmptyChat();

  @override
  Widget build(BuildContext context) {
    final style = BerilyonStyle.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: style.panelAlt,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: style.border),
            ),
            child: Icon(Icons.chat_outlined, size: 30, color: style.text2),
          ),
          const SizedBox(height: 16),
          Text(
            'Sohbet burada başlıyor',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: style.text,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'İlk mesajı gönder, birlikte bir şeyler paylaş.',
            style: TextStyle(fontSize: 14, color: style.text2),
          ),
        ],
      ),
    );
  }
}
