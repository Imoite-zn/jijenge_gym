import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme.dart';
import 'match.dart';

/// Something the search can open or do.
class SearchItem {
  const SearchItem({
    required this.group,
    required this.title,
    required this.onSelect,
    this.detail,
    this.keywords = '',
    this.icon,
    this.image,
  });

  final String group;
  final String title;
  final String? detail;

  /// Extra words that find this item without being shown.
  final String keywords;
  final IconData? icon;
  final String? image;
  final VoidCallback onSelect;
}

/// One search box for everything in the app, after the cmdk web library.
/// Arrow keys move, Enter opens and Escape closes.
class SearchPage extends StatefulWidget {
  const SearchPage({
    super.key,
    required this.items,
    this.hint = 'Exercise, muscle or page',
    this.emptyTip = 'Try a muscle, such as quads, or a lift.',
  });

  final List<SearchItem> items;
  final String hint;

  /// Advice shown when nothing matches.
  final String emptyTip;

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final _query = TextEditingController();
  final _activeKey = GlobalKey();
  late List<SearchItem> _found = widget.items;
  int _active = 0;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _search(String query) {
    if (query.trim().isEmpty) {
      return setState(() {
        _found = widget.items;
        _active = 0;
      });
    }
    final scores = <SearchItem, double>{};
    final groups = <String, double>{};
    for (final item in widget.items) {
      final title = matchScore(item.title, query);
      final other = matchScore('${item.title} ${item.keywords}', query) * 0.7;
      final score = title > other ? title : other;
      if (score == 0) continue;
      scores[item] = score;
      if (score > (groups[item.group] ?? 0)) groups[item.group] = score;
    }
    final order = {for (final (i, item) in widget.items.indexed) item: i};
    // Groups stay whole, led by the one with the best match.
    final first = <String, int>{};
    for (final item in widget.items) {
      first.putIfAbsent(item.group, () => order[item]!);
    }
    setState(() {
      _active = 0;
      _found = scores.keys.toList()
        ..sort((a, b) {
          if (a.group != b.group) {
            final by = groups[b.group]!.compareTo(groups[a.group]!);
            return by != 0 ? by : first[a.group]!.compareTo(first[b.group]!);
          }
          final by = scores[b]!.compareTo(scores[a]!);
          return by != 0 ? by : order[a]!.compareTo(order[b]!);
        });
    });
  }

  void _move(int by) {
    if (_found.isEmpty) return;
    setState(() => _active = (_active + by) % _found.length);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final row = _activeKey.currentContext;
      if (row != null) Scrollable.ensureVisible(row, alignment: 0.5);
    });
  }

  void _select(SearchItem item) {
    Navigator.of(context).pop();
    item.onSelect();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowDown): () => _move(1),
        const SingleActivator(LogicalKeyboardKey.arrowUp): () => _move(-1),
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            Navigator.of(context).pop(),
      },
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 8, 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _query,
                            autofocus: true,
                            textInputAction: TextInputAction.go,
                            onChanged: _search,
                            onSubmitted: (_) {
                              if (_found.isNotEmpty) _select(_found[_active]);
                            },
                            decoration: InputDecoration(
                              prefixIcon: const Icon(
                                LucideIcons.search,
                                size: 20,
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                vertical: 16,
                              ),
                              hintText: widget.hint,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: const Text('Close'),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: _found.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.all(20),
                            child: Text(
                              'Nothing matches "${_query.text.trim()}". '
                              '${widget.emptyTip}',
                              style: text.bodyLarge,
                            ),
                          )
                        // Built whole: the list is short, and the arrow keys
                        // need to scroll to rows that are off screen.
                        : SingleChildScrollView(
                            padding: const EdgeInsets.only(bottom: 20),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                for (final (i, item) in _found.indexed) ...[
                                  if (i == 0 ||
                                      _found[i - 1].group != item.group)
                                    Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                        20,
                                        14,
                                        20,
                                        6,
                                      ),
                                      child: Text(
                                        item.group,
                                        style: text.bodySmall,
                                      ),
                                    ),
                                  _row(item, active: i == _active),
                                ],
                              ],
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _row(SearchItem item, {required bool active}) {
    final text = Theme.of(context).textTheme;
    final image = item.image;
    return Semantics(
      key: active ? _activeKey : null,
      button: true,
      selected: active,
      child: Material(
        color: active ? context.colors.field : Colors.transparent,
        child: InkWell(
          onTap: () => _select(item),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 7),
            child: Row(
              children: [
                if (image != null || item.icon != null) ...[
                  SizedBox(
                    width: 44,
                    height: 44,
                    child: image == null
                        ? Icon(item.icon, size: 22)
                        : Image.asset(image, excludeFromSemantics: true),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.title, style: text.titleMedium),
                      if (item.detail != null)
                        Text(item.detail!, style: text.bodySmall),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
