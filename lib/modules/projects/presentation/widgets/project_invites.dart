import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/environment.dart';
import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/widgets/tms_button.dart';
import '../../../../shared/widgets/tms_chip.dart';
import '../../../../shared/widgets/tms_form_section.dart';
import '../../../../shared/widgets/tms_icon_action.dart';
import '../../../../shared/widgets/tms_text_field.dart';
import '../../../tasks/presentation/tasks_screen.dart' show taskErrorMessage;
import '../../application/project_access_controller.dart';
import '../../domain/project_members.dart';

/// Toasts that an invite went out, with Copy link when there's one.
void _sent(BuildContext context, String message, String link) => designToast(
  context,
  message,
  action: link.isEmpty ? null : context.tr('project.invites.copy_link'),
  onAction: link.isEmpty
      ? null
      : () => Clipboard.setData(ClipboardData(text: link)),
);

/// People invited by email who haven't answered, under the members, with
/// Invite by email, resend and cancel for whoever manages the project. As
/// on the web's People panel. Live projects only.
class ProjectInvitesSection extends ConsumerWidget {
  const ProjectInvitesSection({
    super.key,
    required this.projectId,
    required this.mode,
    required this.canManage,
  });
  final String projectId, mode;
  final bool canManage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!canManage || !ref.watch(environmentProvider).isLive) {
      return const SizedBox.shrink();
    }
    final invites = ref.watch(projectInvitesProvider(projectId)).value ?? [];
    final controller = ref.read(projectInvitesProvider(projectId).notifier);
    final day = DateFormat.MMMd(context.locale.toString());
    Future<void> run(Future<void> Function() action) async {
      try {
        await action();
      } catch (error) {
        if (context.mounted) {
          designToast(context, taskErrorMessage(context, error));
        }
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        DesignTitle(
          context.tr('project.invites.title'),
          action: context.tr('project.invites.invite'),
          onTap: () => designSheet<void>(
            context,
            title: context.tr('project.invites.invite'),
            builder: (_) => _InviteForm(projectId: projectId, mode: mode),
          ),
        ),
        if (invites.isEmpty)
          DesignLabel(context.tr('project.invites.none'))
        else
          DesignSection(
            children: [
              for (final i in invites)
                DesignTile(
                  icon: TmsIcons.email,
                  title: i.email,
                  subtitle: [
                    context.tr('project.members.roles.${i.role}.name'),
                    if (i.expiresAt case final at?)
                      context.tr(
                        'project.invites.expires',
                        namedArgs: {'date': day.format(at)},
                      ),
                  ].join(' · '),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TmsIconAction(
                        icon: TmsIcons.send,
                        tooltip: context.tr('project.invites.resend'),
                        onTap: () => run(() async {
                          final link = await controller.resend(i);
                          if (!context.mounted) return;
                          _sent(
                            context,
                            context.tr(
                              'project.invites.resent',
                              namedArgs: {'email': i.email},
                            ),
                            link,
                          );
                        }),
                      ),
                      TmsIconAction(
                        icon: TmsIcons.close,
                        tooltip: context.tr('project.invites.cancel'),
                        onTap: () => run(() async {
                          await controller.cancel(i);
                          if (context.mounted) {
                            designToast(
                              context,
                              context.tr('project.invites.cancelled'),
                            );
                          }
                        }),
                      ),
                    ],
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

class _InviteForm extends ConsumerStatefulWidget {
  const _InviteForm({required this.projectId, required this.mode});
  final String projectId, mode;
  @override
  ConsumerState<_InviteForm> createState() => _InviteFormState();
}

class _InviteFormState extends ConsumerState<_InviteForm> {
  final _email = TextEditingController();
  var _role = 'member';
  var _busy = false;
  var _invalid = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() {
      _busy = true;
      _invalid = false;
    });
    try {
      final link = await ref
          .read(projectInvitesProvider(widget.projectId).notifier)
          .invite(_email.text, _role);
      if (!mounted) return;
      _sent(
        context,
        context.tr(
          'project.invites.sent',
          namedArgs: {'email': _email.text.trim()},
        ),
        link,
      );
      Navigator.pop(context);
    } on FormatException {
      if (mounted) setState(() => _invalid = true);
    } catch (error) {
      if (mounted) designToast(context, taskErrorMessage(context, error));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: DesignSpace.section,
    children: [
      DesignLabel(context.tr('project.invites.body')),
      TmsTextField(
        label: context.tr('project.invites.email'),
        hint: context.tr('project.invites.email_hint'),
        controller: _email,
        keyboardType: TextInputType.emailAddress,
        autofocus: true,
        errorText: _invalid
            ? context.tr('project.invites.email_invalid')
            : null,
      ),
      TmsFormSection(
        label: context.tr('project.members.change_role'),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final role in projectRolesFor(widget.mode))
              if (role != 'project_manager')
                TmsChip(
                  label: context.tr('project.members.roles.$role.name'),
                  selected: _role == role,
                  onTap: () => setState(() => _role = role),
                ),
          ],
        ),
      ),
      TmsButton(
        label: context.tr('project.invites.send'),
        busy: _busy,
        onPressed: _send,
      ),
    ],
  );
}
