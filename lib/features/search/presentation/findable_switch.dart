import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/common.dart';
import 'search_providers.dart';

/// Whether others can find the student by name or username.
class FindableSwitch extends ConsumerStatefulWidget {
  const FindableSwitch({super.key});

  @override
  ConsumerState<FindableSwitch> createState() => _FindableSwitchState();
}

class _FindableSwitchState extends ConsumerState<FindableSwitch> {
  /// Shown while it is being saved.
  bool? _saving;

  Future<void> _set(bool value) async {
    setState(() => _saving = value);
    await runAction(
      context,
      () => ref.read(searchRepositoryProvider).setFindable(value),
    );
    if (!mounted) return;
    // What the server has, also when saving failed.
    ref.invalidate(findableProvider);
    await runAction(context, () => ref.read(findableProvider.future));
    if (mounted) setState(() => _saving = null);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final saved = ref.watch(findableProvider).value;
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(l.findableTitle),
      subtitle: Text(l.findableHint),
      value: _saving ?? saved ?? true,
      // Not before it is known what was chosen.
      onChanged: saved == null || _saving != null ? null : _set,
    );
  }
}
