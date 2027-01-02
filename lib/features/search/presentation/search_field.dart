import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../domain/search_repository.dart';

/// Tells [onSearch] what to look for once the student stops typing, or at once
/// when they press the search key or clear it.
class SearchField extends StatefulWidget {
  const SearchField({
    super.key,
    required this.controller,
    required this.hint,
    required this.onSearch,
    this.onSubmitted,
    this.autofocus = true,
  });
  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onSearch;
  final ValueChanged<String>? onSubmitted;
  final bool autofocus;

  @override
  State<SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<SearchField> {
  Timer? _typing;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_changed);
  }

  @override
  void dispose() {
    _typing?.cancel();
    widget.controller.removeListener(_changed);
    super.dispose();
  }

  void _changed() => setState(() {});

  void _now(String text) {
    _typing?.cancel();
    widget.onSearch(text.trim());
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: widget.controller,
    autofocus: widget.autofocus,
    autocorrect: false,
    maxLength: 60,
    textInputAction: TextInputAction.search,
    decoration: InputDecoration(
      hintText: widget.hint,
      hintMaxLines: 1,
      counterText: '',
      prefixIcon: const Icon(Icons.search),
      suffixIcon: widget.controller.text.isEmpty
          ? null
          : IconButton(
              tooltip: AppLocalizations.of(context).searchClear,
              icon: const Icon(Icons.close),
              onPressed: () {
                widget.controller.clear();
                _now('');
              },
            ),
    ),
    onChanged: (text) {
      _typing?.cancel();
      _typing = Timer(const Duration(milliseconds: 350), () => _now(text));
    },
    onSubmitted: (text) {
      _now(text);
      widget.onSubmitted?.call(text);
    },
  );
}

/// [text] with the words of [query] marked.
class MarkedText extends StatelessWidget {
  const MarkedText(
    this.text,
    this.query, {
    super.key,
    this.style,
    this.maxLines = 1,
  });
  final String text;
  final String query;
  final TextStyle? style;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    final yellow = CampusColors.of(context).lamplight;
    final mark = TextStyle(backgroundColor: yellow.tint, color: yellow.color);
    final parts = <TextSpan>[];
    var at = 0;
    for (final (start, end) in matchesIn(text, query)) {
      parts
        ..add(TextSpan(text: text.substring(at, start)))
        ..add(TextSpan(text: text.substring(start, end), style: mark));
      at = end;
    }
    parts.add(TextSpan(text: text.substring(at)));
    return Text.rich(
      TextSpan(children: parts),
      style: style,
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
    );
  }
}
