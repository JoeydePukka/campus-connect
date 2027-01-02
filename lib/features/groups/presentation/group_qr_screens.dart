import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';
import 'package:qr/qr.dart';

import '../../../core/config/app_config.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/app_header.dart';
import '../../../shared/widgets/common.dart';
import '../domain/groups_repository.dart';
import '../domain/qr.dart';
import 'group_content.dart';
import 'group_dialogs.dart';
import 'groups_providers.dart';

/// Opens the scanner, and then the group whose code it read.
Future<void> scanGroupCode(BuildContext context, WidgetRef ref) async {
  final l = AppLocalizations.of(context);
  await runAction(context, () async {
    final scanned = await ref.read(qrDeviceProvider).scan((
      title: l.groupScan,
      hint: l.groupScanHint,
      close: l.groupScanClose,
      album: l.groupScanAlbum,
      nothing: l.groupScanNothing,
      noCamera: l.groupScanNoCamera,
      rtl: Directionality.of(context) == TextDirection.rtl,
    ));
    if (scanned == null || !context.mounted) return;
    if (groupCodeIn(scanned) case final code?) {
      context.go('/join/$code');
    } else {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l.groupScanOther)));
    }
  });
}

/// The code that lets others into a group, to show, save or send.
class GroupQrScreen extends ConsumerStatefulWidget {
  const GroupQrScreen(this.id, {super.key});
  final String id;

  @override
  ConsumerState<GroupQrScreen> createState() => _GroupQrScreenState();
}

class _GroupQrScreenState extends ConsumerState<GroupQrScreen> {
  final _picture = GlobalKey();

  void _refresh() {
    ref.invalidate(groupProvider(widget.id));
    ref.invalidate(groupCodeProvider(widget.id));
  }

  Future<void> _share() => runAction(context, () async {
    final shown =
        _picture.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await shown.toImage(pixelRatio: 3);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    await ref
        .read(qrDeviceProvider)
        .share(png!.buffer.asUint8List(), 'campus-connect-group.png');
  });

  Future<void> _reset() async {
    final l = AppLocalizations.of(context);
    if (await confirmGroupAction(
          context,
          title: l.groupQrReset,
          body: l.groupQrResetBody,
          action: l.groupQrReset,
        ) &&
        mounted &&
        await runAction(
          context,
          () => ref.read(groupsRepositoryProvider).resetCodes(widget.id),
        )) {
      _refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final group = ref.watch(groupProvider(widget.id)).value;
    return Scaffold(
      appBar: AppHeader(
        section: AppSection.groups,
        title: l.groupQr,
        leading: BackButton(
          onPressed: () => context.go('/groups/${widget.id}'),
        ),
      ),
      body: ContentWidth(
        child: AsyncBody(
          value: ref.watch(groupCodeProvider(widget.id)),
          onRetry: _refresh,
          builder: (code) {
            final link = groupCodeLink(code.code).toString();
            return ListView(
              padding: pagePadding(context),
              children: [
                Center(
                  child: RepaintBoundary(
                    key: _picture,
                    child: _CodeCard(
                      name: group?.name ?? '',
                      link: link,
                      until: l.groupQrUntil(
                        DateFormat.yMMMd(
                          Localizations.localeOf(context).toString(),
                        ).format(code.until),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                  child: Text(l.groupQrRule, textAlign: TextAlign.center),
                ),
                if (ref.watch(qrDeviceProvider).isSupported)
                  FilledButton.icon(
                    onPressed: _share,
                    icon: const Icon(Icons.ios_share),
                    label: Text(l.groupQrShare),
                  ),
                const SizedBox(height: AppSpacing.sm),
                OutlinedButton.icon(
                  onPressed: () => runAction(context, () async {
                    final messenger = ScaffoldMessenger.of(context);
                    await Clipboard.setData(ClipboardData(text: link));
                    messenger.showSnackBar(
                      SnackBar(content: Text(l.groupQrCopied)),
                    );
                  }),
                  icon: const Icon(Icons.link),
                  label: Text(l.groupQrCopy),
                ),
                if (group?.role?.manages ?? false)
                  TextButton(onPressed: _reset, child: Text(l.groupQrReset)),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Always dark on white, also in the dark theme: many scanners need that.
class _CodeCard extends StatelessWidget {
  const _CodeCard({
    required this.name,
    required this.link,
    required this.until,
  });
  final String name;
  final String link;
  final String until;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    const ink = Color(0xFF17141F);
    return Container(
      constraints: const BoxConstraints(maxWidth: 340),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.all(Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            name,
            textAlign: TextAlign.center,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: text.titleLarge?.copyWith(color: ink),
          ),
          Semantics(
            image: true,
            label: l.groupQr,
            child: AspectRatio(
              aspectRatio: 1,
              child: CustomPaint(painter: QrPainter(link, ink)),
            ),
          ),
          Text(
            l.groupQrHint,
            textAlign: TextAlign.center,
            style: text.titleSmall?.copyWith(color: ink),
          ),
          Text(
            '${AppConfig.appName} · $until',
            textAlign: TextAlign.center,
            style: text.bodySmall?.copyWith(color: const Color(0xFF5C5768)),
          ),
        ],
      ),
    );
  }
}

class QrPainter extends CustomPainter {
  QrPainter(this.text, this.color)
    : _code = QrImage(
        QrCode(
          payload: QrPayload.fromString(text),
          errorCorrectLevel: QrErrorCorrectLevel.medium,
        ),
      );
  final String text;
  final Color color;
  final QrImage _code;

  /// The empty edge that scanners need, in squares.
  static const _edge = 4;

  @override
  void paint(Canvas canvas, Size size) {
    final count = _code.moduleCount;
    final side = size.shortestSide / (count + 2 * _edge);
    final squares = Path();
    for (var row = 0; row < count; row++) {
      for (var column = 0; column < count; column++) {
        if (!_code.isDark(row, column)) continue;
        squares.addRect(
          Rect.fromLTWH(
            (column + _edge) * side,
            (row + _edge) * side,
            side,
            side,
          ),
        );
      }
    }
    // One path, so no light lines appear between the squares.
    canvas.drawPath(squares, Paint()..color = color);
  }

  @override
  bool shouldRepaint(QrPainter old) => old.text != text || old.color != color;
}

/// What a scanned code opens: the group, and the button to join it.
class JoinGroupScreen extends ConsumerWidget {
  const JoinGroupScreen(this.code, {super.key});
  final String code;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final found = ref.watch(scannedGroupProvider(code));
    void enter(String group) {
      ref.invalidate(groupProvider(group));
      ref.invalidate(groupsProvider);
      ref.invalidate(discoverProvider);
      context.go('/groups/$group');
    }

    // Already a member: straight in, as in WeChat.
    ref.listen(scannedGroupProvider(code), (_, now) {
      if (now.value case Group(role: _?, :final id) when !now.isLoading) {
        enter(id);
      }
    });

    return Scaffold(
      appBar: AppHeader(
        section: AppSection.groups,
        title: l.navGroups,
        leading: BackButton(onPressed: () => context.go('/groups')),
      ),
      body: switch (found) {
        AsyncValue(error: AppFailure(code: FailureCode.gone)) => ListView(
          children: [EmptyState(icon: Icons.qr_code_2, text: l.groupQrDead)],
        ),
        _ => AsyncBody<Group>(
          value: found,
          onRetry: () => ref.invalidate(scannedGroupProvider(code)),
          builder: (group) => group.role != null
              ? const Center(child: CircularProgressIndicator())
              : GroupFromOutside(
                  group,
                  onJoin: () async {
                    String? joined;
                    final done = await runAction(context, () async {
                      joined = await ref
                          .read(groupsRepositoryProvider)
                          .joinByCode(code);
                    });
                    if (!context.mounted) return;
                    if (done) {
                      enter(joined!);
                    } else {
                      // It may have stopped working since the page opened.
                      ref.invalidate(scannedGroupProvider(code));
                    }
                  },
                ),
        ),
      },
    );
  }
}
