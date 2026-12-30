import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../backend/backend_providers.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/models/content.dart';
import '../../../shared/widgets/common.dart';

/// When something was written, and whether its author changed it since.
String writtenAt(BuildContext context, DateTime time, UserContent content) => [
  formatTimestamp(context, time),
  if (content.edited) AppLocalizations.of(context).edited,
].join(' · ');

/// Edit and delete, on the reader's own posts and comments.
class OwnContentMenu extends ConsumerWidget {
  const OwnContentMenu({
    super.key,
    required this.content,
    required this.onEdited,
    required this.onDeleted,
    this.style,
  });

  final UserContent content;
  final VoidCallback onEdited;
  final VoidCallback onDeleted;

  /// Of the button that opens it.
  final ButtonStyle? style;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return PopupMenuButton<VoidCallback>(
      tooltip: l.more,
      style: style,
      icon: const Icon(Icons.more_horiz),
      onSelected: (action) => action(),
      // Runs on opening, so the time left is up to date.
      itemBuilder: (_) => [
        // A photo or sticker on its own has no words to change.
        if (content.text.isNotEmpty)
          PopupMenuItem(
            value: () => editContent(context, content, onEdited),
            enabled: content.canEdit,
            child: content.canEdit
                ? Text(l.edit)
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(l.edit),
                      Text(l.editWindow, style: theme.textTheme.bodySmall),
                    ],
                  ),
          ),
        PopupMenuItem(
          value: () => deleteContent(context, ref, content, onDeleted),
          child: Text(
            l.delete,
            style: TextStyle(color: theme.colorScheme.error),
          ),
        ),
      ],
    );
  }
}

Future<void> editContent(
  BuildContext context,
  UserContent content,
  VoidCallback onEdited,
) async {
  final saved = await showDialog<bool>(
    context: context,
    builder: (_) => _EditDialog(content),
  );
  if (saved == true && context.mounted) onEdited();
}

/// Asks first.
Future<void> deleteContent(
  BuildContext context,
  WidgetRef ref,
  UserContent content,
  VoidCallback onDeleted,
) async {
  final l = AppLocalizations.of(context);
  final authoring = ref.read(backendProvider).authoring;
  final (title, scope) = switch (content.ref.type) {
    ContentType.post => (l.deletePostTitle, l.deletePostScope),
    ContentType.anonymousThread => (l.deleteThreadTitle, l.deleteThreadScope),
    _ => (l.deleteCommentTitle, l.deleteCommentScope),
  };
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(scope),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(l.cancel),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: Theme.of(context).colorScheme.error,
            foregroundColor: Theme.of(context).colorScheme.onError,
          ),
          onPressed: () => Navigator.pop(context, true),
          child: Text(l.delete),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;
  if (await runAction(context, () => authoring.delete(content.ref)) &&
      context.mounted) {
    onDeleted();
  }
}

/// Stays open when saving fails, so that nothing typed is lost.
class _EditDialog extends ConsumerStatefulWidget {
  const _EditDialog(this.content);
  final UserContent content;

  @override
  ConsumerState<_EditDialog> createState() => _EditDialogState();
}

class _EditDialogState extends ConsumerState<_EditDialog> {
  late final _text = TextEditingController(text: widget.content.text);
  bool _saving = false;
  AppFailure? _failure;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final navigator = Navigator.of(context);
    setState(() {
      _saving = true;
      _failure = null;
    });
    try {
      await ref
          .read(backendProvider)
          .authoring
          .edit(widget.content.ref, _text.text.trim());
      if (mounted) navigator.pop(true);
    } catch (error) {
      debugPrint('$error');
      if (!mounted) return;
      setState(() {
        _saving = false;
        _failure = AppFailure.from(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final text = _text.text.trim();
    final isPost = switch (widget.content.ref.type) {
      ContentType.post || ContentType.anonymousThread => true,
      _ => false,
    };
    return AlertDialog(
      title: Text(l.edit),
      scrollable: true,
      content: SizedBox(
        width: 480,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSpacing.sm,
          children: [
            Text(l.editWindow, style: Theme.of(context).textTheme.bodySmall),
            TextField(
              controller: _text,
              autofocus: true,
              enabled: !_saving,
              minLines: 1,
              maxLines: 8,
              maxLength: isPost ? 2000 : 1000,
              decoration: InputDecoration(
                errorText: _failure?.message(l),
                errorMaxLines: 4,
              ),
              onChanged: (_) => setState(() {}),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(l.cancel),
        ),
        FilledButton(
          onPressed: _saving || text.isEmpty || text == widget.content.text
              ? null
              : _save,
          child: Text(l.save),
        ),
      ],
    );
  }
}
