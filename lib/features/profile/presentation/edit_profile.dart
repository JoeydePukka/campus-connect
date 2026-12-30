import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../backend/backend_providers.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/models/person.dart';
import '../../../shared/widgets/common.dart';
import '../../photos/presentation/photo_providers.dart';
import 'person_picture.dart';

/// Changes the name and the picture. True when something was saved.
Future<bool> showEditProfile(BuildContext context, Person person) async {
  var changed = false;
  await showDialog<void>(
    context: context,
    builder: (_) => _EditProfile(person, onChanged: () => changed = true),
  );
  return changed;
}

class _EditProfile extends ConsumerStatefulWidget {
  const _EditProfile(this.person, {required this.onChanged});
  final Person person;
  final VoidCallback onChanged;

  @override
  ConsumerState<_EditProfile> createState() => _EditProfileState();
}

class _EditProfileState extends ConsumerState<_EditProfile> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.person.name);
  late String _savedName = widget.person.name;

  /// Chosen but not uploaded.
  Uint8List? _picture;
  bool _remove = false;
  bool _busy = false;
  String? _problem;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _choose() async {
    final l = AppLocalizations.of(context);
    List<Uint8List?> picked;
    try {
      picked = await ref.read(photoDeviceProvider).pickAvatar();
    } catch (_) {
      picked = [null];
    }
    if (!mounted || picked.isEmpty) return;
    setState(() {
      _problem = picked.first == null ? l.errorPhotoUnreadable : null;
      if (picked.first case final picture?) {
        _picture = picture;
        _remove = false;
      }
    });
  }

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    final l = AppLocalizations.of(context);
    final profiles = ref.read(backendProvider).profiles;
    setState(() {
      _busy = true;
      _problem = null;
    });
    var nameSaved = false;
    try {
      final name = _name.text.trim();
      if (name != _savedName) {
        await profiles.updateDisplayName(name);
        _savedName = name;
        nameSaved = true;
        widget.onChanged();
      }
      if (_picture case final picture?) {
        await profiles.uploadAvatar(picture);
        widget.onChanged();
      } else if (_remove) {
        await profiles.removeAvatar();
        widget.onChanged();
      }
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (!mounted) return;
      // The choices stay, so that saving again is enough.
      setState(() {
        _busy = false;
        _problem = [
          if (nameSaved) l.avatarNotSaved,
          AppFailure.from(error).message(l),
        ].join(' ');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final quiet = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    // The usual fill is the colour of the dialog itself.
    final fill = theme.colorScheme.surface;
    const radius = 44.0;
    final initial = PersonAvatar(_savedName, radius: radius);
    final canChoose = ref.watch(photoDeviceProvider).isSupported;
    final hasPicture =
        _picture != null || (widget.person.avatar != null && !_remove);
    return PopScope(
      // Until the upload is done, it is unknown what was saved.
      canPop: !_busy,
      child: AlertDialog(
        title: Text(l.editProfile),
        scrollable: true,
        content: SizedBox(
          width: 360,
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.md,
              children: [
                Center(
                  child: Semantics(
                    label: l.avatar,
                    image: true,
                    child: switch (_picture) {
                      final picture? => RoundPicture(picture, radius, initial),
                      null when _remove => initial,
                      null => PersonPicture(widget.person, radius: radius),
                    },
                  ),
                ),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    if (canChoose)
                      OutlinedButton.icon(
                        onPressed: _busy ? null : _choose,
                        icon: const Icon(Icons.image_outlined, size: 18),
                        label: Text(l.avatarChoose),
                      ),
                    if (hasPicture)
                      TextButton.icon(
                        onPressed: _busy
                            ? null
                            : () => setState(() {
                                _picture = null;
                                _remove = widget.person.avatar != null;
                                _problem = null;
                              }),
                        icon: const Icon(Icons.delete_outline, size: 18),
                        label: Text(l.avatarRemove),
                      ),
                  ],
                ),
                Text(l.avatarNotice, style: quiet),
                TextFormField(
                  controller: _name,
                  enabled: !_busy,
                  maxLength: 40,
                  decoration: InputDecoration(
                    labelText: l.displayName,
                    fillColor: fill,
                  ),
                  validator: (v) =>
                      (v ?? '').trim().isEmpty ? l.fieldRequired : null,
                ),
                if (widget.person.username case final username?)
                  InputDecorator(
                    decoration: InputDecoration(
                      labelText: l.username,
                      fillColor: fill,
                      helperText: l.usernameLocked,
                      helperMaxLines: 3,
                      suffixIcon: const Icon(Icons.lock_outline),
                    ),
                    child: Text(atUsername(username)),
                  ),
                if (_problem case final problem?)
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      problem,
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                  ),
                if (_busy) const LinearProgressIndicator(),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _busy ? null : () => Navigator.pop(context),
            child: Text(l.cancel),
          ),
          FilledButton(onPressed: _busy ? null : _save, child: Text(l.save)),
        ],
      ),
    );
  }
}
