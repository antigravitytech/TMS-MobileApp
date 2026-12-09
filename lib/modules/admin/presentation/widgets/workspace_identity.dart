import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/services/media_service.dart';
import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/kit/kit.dart';
import '../../../../shared/widgets/tms_text_field.dart';
import '../../../tasks/presentation/tasks_screen.dart' show taskErrorMessage;
import '../../application/admin_controller.dart';
import '../../domain/admin.dart';

/// The workspace's logo and name. Owners and admins can change both.
class WorkspaceIdentity extends ConsumerStatefulWidget {
  const WorkspaceIdentity({
    super.key,
    required this.settings,
    required this.manage,
  });
  final WorkspaceSettings settings;
  final bool manage;
  @override
  ConsumerState<WorkspaceIdentity> createState() => _WorkspaceIdentityState();
}

class _WorkspaceIdentityState extends ConsumerState<WorkspaceIdentity> {
  var _uploading = false;

  String t(String key) => context.tr('admin.settings.$key');

  Future<void> _logo() async {
    final file = await MediaService.pickLocalImage();
    if (file == null || !mounted) return;
    if (logoError(file.name) case final error?) {
      return designToast(context, context.tr(error));
    }
    setState(() => _uploading = true);
    try {
      await ref
          .read(workspaceSettingsProvider.notifier)
          .setLogo(file.path, file.name);
      if (mounted) designToast(context, t('logo_saved'));
    } catch (error) {
      if (mounted) designToast(context, taskErrorMessage(context, error));
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _rename() async {
    final input = TextEditingController(text: widget.settings.name);
    String? error;
    final name = await designSheet<String>(
      context,
      title: t('rename'),
      builder: (sheet) => StatefulBuilder(
        builder: (sheet, update) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: DesignSpace.field,
          children: [
            TmsTextField(label: t('name'), controller: input, errorText: error),
            DesignButton(
              t('save'),
              onPressed: () {
                final problem = workspaceNameError(input.text);
                if (problem != null) {
                  return update(() => error = sheet.tr(problem));
                }
                Navigator.pop(sheet, input.text.trim());
              },
            ),
          ],
        ),
      ),
    );
    input.dispose();
    if (name == null || name == widget.settings.name || !mounted) return;
    try {
      await ref.read(workspaceSettingsProvider.notifier).rename(name);
      if (mounted) designToast(context, t('renamed'));
    } catch (error) {
      if (mounted) designToast(context, taskErrorMessage(context, error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.settings;
    final logo = s.logo;
    final initials = s.name.trim().isEmpty
        ? '?'
        : s.name.trim().split(RegExp(r'\s+')).take(2).map((w) => w[0]).join();
    Widget fallback() => Center(
      child: Text(
        initials.toUpperCase(),
        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
      ),
    );
    return DesignCard(
      child: Row(
        spacing: 14,
        children: [
          Container(
            width: 64,
            height: 64,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: context.raised,
              borderRadius: BorderRadius.circular(18),
            ),
            child: _uploading
                ? const Center(child: CircularProgressIndicator())
                : logo == null
                ? fallback()
                : logo.startsWith('http')
                ? Image.network(
                    logo,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => fallback(),
                  )
                : Image.file(
                    File(logo),
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => fallback(),
                  ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 6,
              children: [
                Text(
                  s.name,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (widget.manage)
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      KitMiniButton(t('rename'), onPressed: _rename),
                      KitMiniButton(
                        t(logo == null ? 'add_logo' : 'change_logo'),
                        onPressed: _uploading ? null : _logo,
                      ),
                    ],
                  )
                else
                  DesignLabel(t('name')),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
