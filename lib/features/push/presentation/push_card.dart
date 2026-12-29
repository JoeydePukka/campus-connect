import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/common.dart';
import '../domain/push.dart';
import 'push_controller.dart';

/// Turns notifications for this device on and off. In the notification list
/// ([asInvitation]) it appears only while there is something to do.
class PushCard extends ConsumerStatefulWidget {
  const PushCard({super.key, this.asInvitation = false});
  final bool asInvitation;

  @override
  ConsumerState<PushCard> createState() => _PushCardState();
}

class _PushCardState extends ConsumerState<PushCard> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    await runAction(context, action);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final status = ref.watch(pushProvider).value;
    if (status == null ||
        (widget.asInvitation &&
            status != PushStatus.off &&
            status != PushStatus.install)) {
      return const SizedBox.shrink();
    }
    final push = ref.read(pushProvider.notifier);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSpacing.sm,
          children: [
            Text(l.pushTitle, style: Theme.of(context).textTheme.titleMedium),
            Text(switch (status) {
              PushStatus.on => l.pushOn,
              PushStatus.off => l.pushOff,
              PushStatus.install => l.pushInstall,
              PushStatus.blocked => l.pushBlocked,
              PushStatus.unsupported => l.pushUnsupported,
            }),
            if (status == PushStatus.off)
              FilledButton(
                onPressed: _busy ? null : () => _run(push.turnOn),
                child: Text(l.pushTurnOn),
              ),
            if (status == PushStatus.on)
              OutlinedButton(
                onPressed: _busy ? null : () => _run(push.turnOff),
                child: Text(l.pushTurnOff),
              ),
          ],
        ),
      ),
    );
  }
}
