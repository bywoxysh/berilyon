import 'package:flutter/material.dart';

import '../../../ui/core/accessible_selectable_text.dart';

import '../../../data/models/person.dart';
import '../view_models/message_search_view_model.dart';

class MessageSearchDialog extends StatefulWidget {
  const MessageSearchDialog({
    super.key,
    required this.model,
    required this.people,
  });
  final MessageSearchViewModel model;
  final Map<String, Person> people;
  @override
  State<MessageSearchDialog> createState() => _MessageSearchDialogState();
}

class _MessageSearchDialogState extends State<MessageSearchDialog> {
  final _query = TextEditingController();
  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.model,
    builder: (context, _) {
      final model = widget.model;
      return AlertDialog(
        title: const Text('Mesajlarda ara'),
        content: SizedBox(
          width: 560,
          height: MediaQuery.sizeOf(context).height * .55,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _query,
                autofocus: true,
                maxLength: 100,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => model.search(_query.text),
                decoration: InputDecoration(
                  labelText: 'Sohbette aranacak metin',
                  suffixIcon: IconButton(
                    tooltip: 'Ara',
                    onPressed: () => model.search(_query.text),
                    icon: const Icon(Icons.search),
                  ),
                ),
              ),
              if (model.busy) const LinearProgressIndicator(),
              if (model.error != null)
                Text(
                  model.error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              if (model.searched)
                Text(
                  model.results.length == 50
                      ? 'İlk 50 sonuç'
                      : '${model.results.length} sonuç',
                ),
              Expanded(
                child: ListView.builder(
                  itemCount: model.results.length,
                  itemBuilder: (context, index) {
                    final message = model.results[index];
                    final date = message.createdAt.toLocal();
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${widget.people[message.authorId]?.name ?? 'Kullanıcı'} · ${date.day}.${date.month}.${date.year}',
                            style: Theme.of(context).textTheme.labelMedium,
                          ),
                          const SizedBox(height: 4),
                          AccessibleSelectableText(message.text),
                        ],
                      ),
                    );
                  },
                ),
              ),
              if (model.searched && model.results.isEmpty)
                const Text('Bu metinle eşleşen mesaj yok.'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Kapat'),
          ),
        ],
      );
    },
  );
}
