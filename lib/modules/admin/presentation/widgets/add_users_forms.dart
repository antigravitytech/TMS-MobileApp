import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/services/media_service.dart';
import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/widgets/tms_button.dart';
import '../../../../shared/widgets/tms_confirm_dialog.dart';
import '../../../../shared/widgets/tms_text_field.dart';
import '../../../tasks/presentation/tasks_screen.dart' show taskErrorMessage;
import '../../application/onboarding_controller.dart';
import '../../domain/admin.dart';
import 'admin_ui.dart';

/// How many invites went out, and why the others didn't.
class _Result extends StatelessWidget {
  const _Result(this.result);
  final BulkResult result;
  @override
  Widget build(BuildContext context) {
    final r = result;
    final title = r.skipped.isEmpty
        ? context.plural('admin.bulk.sent', r.invited.length)
        : r.invited.isEmpty
        ? context.tr('admin.bulk.result_none')
        : context.tr(
            'admin.bulk.result_some',
            namedArgs: {
              'sent': '${r.invited.length}',
              'count': '${r.skipped.length}',
            },
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        if (r.skipped.isNotEmpty)
          DesignSection(
            children: [
              for (final s in r.skipped)
                DesignTile(
                  icon: TmsIcons.warning,
                  color: DesignColor.amber,
                  title: s.email.isEmpty
                      ? context.tr(
                          'admin.bulk.row',
                          namedArgs: {'n': '${s.row ?? ''}'},
                        )
                      : s.email,
                  subtitle: s.reason,
                ),
            ],
          ),
        DesignButton(
          context.tr('admin.bulk.done'),
          onPressed: () => Navigator.pop(context),
        ),
      ],
    );
  }
}

/// Many emails at once, pasted from a spreadsheet.
class BulkInviteForm extends ConsumerStatefulWidget {
  const BulkInviteForm({super.key});
  @override
  ConsumerState<BulkInviteForm> createState() => _BulkInviteFormState();
}

class _BulkInviteFormState extends ConsumerState<BulkInviteForm> {
  final _emails = TextEditingController();
  var _admin = false;
  var _busy = false;
  String? _error;
  BulkResult? _result;

  @override
  void dispose() {
    _emails.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final invites = [
      for (final e in _emails.text.split(RegExp(r'[,;\s]+')))
        if (e.trim().isNotEmpty)
          (
            firstName: '',
            lastName: '',
            email: e.trim(),
            jobTitle: '',
            role: _admin ? MemberRole.admin : MemberRole.member,
          ),
    ];
    final error = bulkInviteError(invites);
    if (error != null) return setState(() => _error = context.tr(error));
    setState(() => _busy = true);
    try {
      final result = await ref.read(bulkInvitesProvider).invite(invites);
      if (mounted) setState(() => _result = result);
    } catch (e) {
      if (mounted) designToast(context, taskErrorMessage(context, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_result case final r?) return _Result(r);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.field,
      children: [
        TmsTextField(
          label: context.tr('admin.bulk.emails'),
          hint: 'bola@company.com, yemi@company.com',
          controller: _emails,
          keyboardType: TextInputType.multiline,
          errorText: _error,
        ),
        DesignLabel(context.tr('admin.bulk.emails_hint')),
        DesignSection(
          children: [
            AdminSwitch(
              title: context.tr('admin.bulk.admin'),
              subtitle: context.tr('admin.members.admin_access_body'),
              value: _admin,
              onChanged: (v) => setState(() => _admin = v),
            ),
          ],
        ),
        TmsButton(
          label: context.tr('admin.bulk.send'),
          busy: _busy,
          onPressed: _send,
        ),
      ],
    );
  }
}

/// A CSV upload, with the template to fill in.
class CsvInviteForm extends ConsumerStatefulWidget {
  const CsvInviteForm({super.key});
  @override
  ConsumerState<CsvInviteForm> createState() => _CsvInviteFormState();
}

class _CsvInviteFormState extends ConsumerState<CsvInviteForm> {
  ({String name, String path, int size})? _file;
  var _busy = false;
  BulkResult? _result;

  Future<void> _template() async {
    try {
      final bytes = await ref.read(bulkInvitesProvider).template();
      final saved = await MediaService.saveDocument(
        bytes: bytes,
        fileName: 'people-upload-template.csv',
        mimeType: 'text/csv',
      );
      if (saved != null && mounted) {
        designToast(context, context.tr('admin.csv.saved'));
      }
    } catch (e) {
      if (mounted) designToast(context, taskErrorMessage(context, e));
    }
  }

  Future<void> _pick() async {
    final file = await MediaService.pickLocalDocument();
    if (file == null || !mounted) return;
    if (!file.name.toLowerCase().endsWith('.csv')) {
      return designToast(context, context.tr('admin.csv.not_csv'));
    }
    if (file.size > 2 * 1024 * 1024) {
      return designToast(context, context.tr('admin.csv.too_big'));
    }
    setState(() => _file = file);
  }

  Future<void> _upload() async {
    final file = _file!;
    setState(() => _busy = true);
    try {
      final result = await ref
          .read(bulkInvitesProvider)
          .upload(file.path, file.name);
      if (mounted) setState(() => _result = result);
    } catch (e) {
      if (mounted) designToast(context, taskErrorMessage(context, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_result case final r?) return _Result(r);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.field,
      children: [
        DesignLabel(context.tr('admin.csv.hint')),
        DesignButton(
          context.tr('admin.csv.template'),
          icon: TmsIcons.download,
          secondary: true,
          onPressed: _template,
        ),
        DesignSection(
          children: [
            DesignTile(
              icon: TmsIcons.file,
              title: _file?.name ?? context.tr('admin.csv.pick'),
              onTap: _pick,
            ),
          ],
        ),
        TmsButton(
          label: context.tr('admin.csv.upload'),
          busy: _busy,
          onPressed: _file == null ? null : _upload,
        ),
      ],
    );
  }
}

/// The public signup link: on or off, copy and replace.
class SignupLinkForm extends ConsumerWidget {
  const SignupLinkForm({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(signupLinkProvider);
    final link = async.value;
    final controller = ref.read(signupLinkProvider.notifier);
    Future<void> run(Future<void> Function() action, [String? toast]) async {
      try {
        await action();
        if (toast != null && context.mounted) designToast(context, toast);
      } catch (e) {
        if (context.mounted) designToast(context, taskErrorMessage(context, e));
      }
    }

    if (link == null) {
      return async.hasError
          ? DesignLabel(taskErrorMessage(context, async.error))
          : const AdminLoading();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.field,
      children: [
        DesignLabel(context.tr('admin.link.hint')),
        DesignSection(
          children: [
            AdminSwitch(
              title: context.tr(
                link.enabled ? 'admin.link.on' : 'admin.link.off',
              ),
              value: link.enabled,
              onChanged: (v) => run(() => controller.setEnabled(v)),
            ),
          ],
        ),
        if (link.enabled) ...[
          SelectableText(link.url, style: TextStyle(color: context.lavender)),
          Row(
            spacing: 10,
            children: [
              Expanded(
                child: DesignButton(
                  context.tr('admin.link.copy'),
                  icon: TmsIcons.copy,
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: link.url));
                    if (context.mounted) {
                      designToast(context, context.tr('admin.link.copied'));
                    }
                  },
                ),
              ),
              Expanded(
                child: DesignButton(
                  context.tr('admin.link.regenerate'),
                  icon: TmsIcons.history,
                  secondary: true,
                  onPressed: () async {
                    if (!await showTmsConfirmDialog(
                      context,
                      title: context.tr('admin.link.regenerate_title'),
                      message: context.tr('admin.link.regenerate_body'),
                      confirmLabel: context.tr('admin.link.regenerate'),
                      icon: TmsIcons.history,
                      destructive: true,
                    )) {
                      return;
                    }
                    await run(controller.regenerate);
                  },
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
