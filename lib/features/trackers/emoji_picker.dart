import 'package:flutter/material.dart';

import 'emoji_catalog.dart';

/// Hoja con buscador en español y la rejilla de emojis. También se puede
/// pegar cualquier emoji del teclado. Devuelve el elegido o `null`.
Future<String?> pickEmoji(BuildContext context) => showModalBottomSheet<String>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => const _EmojiSheet(),
);

class _EmojiSheet extends StatefulWidget {
  const _EmojiSheet();

  @override
  State<_EmojiSheet> createState() => _EmojiSheetState();
}

class _EmojiSheetState extends State<_EmojiSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final results = searchEmojis(_query);
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        bottom: MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.7,
        child: Column(
          children: [
            TextField(
              key: const ValueKey('emoji-search'),
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Buscar: café, dormir, perro…',
              ),
              onChanged: (value) => setState(() => _query = value),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const ValueKey('emoji-paste'),
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.keyboard_outlined),
                hintText: 'O pega cualquier emoji y pulsa intro',
              ),
              onSubmitted: (value) {
                final emoji = value.trim();
                if (emoji.isNotEmpty) {
                  Navigator.pop(context, emoji.characters.first);
                }
              },
            ),
            const SizedBox(height: 8),
            Expanded(
              child:
                  results.isEmpty
                      ? const Center(child: Text('Nada con ese nombre.'))
                      : GridView.builder(
                        gridDelegate:
                            const SliverGridDelegateWithMaxCrossAxisExtent(
                              maxCrossAxisExtent: 52,
                            ),
                        itemCount: results.length,
                        itemBuilder:
                            (context, i) => InkResponse(
                              key: ValueKey('emoji-${results[i].emoji}'),
                              onTap:
                                  () =>
                                      Navigator.pop(context, results[i].emoji),
                              child: Center(
                                child: Text(
                                  results[i].emoji,
                                  style: const TextStyle(fontSize: 28),
                                  semanticsLabel:
                                      results[i].words.split(' ').first,
                                ),
                              ),
                            ),
                      ),
            ),
          ],
        ),
      ),
    );
  }
}
