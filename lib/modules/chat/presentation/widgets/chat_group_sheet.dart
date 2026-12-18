import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../../../shared/kit/kit.dart';
import '../../../../shared/widgets/tms_avatar.dart';
import '../../../../shared/widgets/tms_chip.dart';
import '../../../../shared/widgets/tms_confirm_dialog.dart';
import '../../../admin/application/admin_controller.dart';
import '../../application/chat_groups.dart';
import '../../domain/chat_models.dart';
import 'chat_group_forms.dart';
import 'chat_widgets.dart';

/// A group's channels and people: join or leave it, open or add channels,
/// and, for its owners and workspace managers, edit it and its people.
Future<void> showChatGroupSheet(
  BuildContext context, {
  required String groupId,
  required ValueChanged<ChatRow> onOpen,
}) => designSheet<void>(
  context,
  title: '',
  builder: (_) => _GroupSheet(groupId, onOpen),
);

class _GroupSheet extends ConsumerWidget {
  const _GroupSheet(this.id, this.onOpen);
  final String id;
  final ValueChanged<ChatRow> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    String t(String key) => context.tr('chat.groups.$key');
    final async = ref.watch(chatGroupProvider(id));
    final g = async.value;
    if (g == null) {
      return async.hasError
          ? DesignLabel(chatErrorMessage(context, async.error!))
          : const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            );
    }
    final controller = ref.read(chatGroupProvider(id).notifier);
    final manage = g.owner || ref.watch(canManageWorkspaceProvider);
    final canAddChannel = g.member && (manage || g.allowMemberChannels);

    Future<void> run(Future<void> Function() action, [String? done]) async {
      try {
        await action();
        if (done != null && context.mounted) designToast(context, done);
      } catch (error) {
        if (context.mounted) {
          designToast(context, chatErrorMessage(context, error));
        }
      }
    }

    Future<void> close(Future<void> Function() action, String done) async {
      final navigator = Navigator.of(context);
      await run(() async {
        await action();
        navigator.pop();
      }, done);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Row(
          spacing: 12,
          children: [
            ChatAvatar(
              ChatRow(initials: g.glyph, color: g.color, name: g.name),
              size: 52,
              group: true,
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 4,
                children: [
                  Text(
                    g.name,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  DesignLabel(
                    [
                      t(g.private ? 'private_tag' : 'public_tag'),
                      context.plural('chat.groups.people', g.memberCount),
                    ].join(' · '),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (g.description.isNotEmpty) Text(g.description),
        Row(
          spacing: 8,
          children: [
            if (!g.member)
              Expanded(
                child: DesignButton(
                  t('join'),
                  onPressed: () => run(controller.join, t('joined')),
                ),
              )
            else
              Expanded(
                child: DesignButton(
                  t('leave'),
                  secondary: true,
                  onPressed: () async {
                    if (await _confirm(
                      context,
                      t('leave_title'),
                      t('leave_body'),
                      t('leave'),
                    )) {
                      await close(controller.leave, t('left'));
                    }
                  },
                ),
              ),
            if (manage) ...[
              KitIconButton(
                icon: TmsIcons.edit,
                tooltip: t('edit'),
                onPressed: () async {
                  final draft = await showGroupForm(context, group: g);
                  if (draft == null) return;
                  await run(() => controller.edit(draft), t('saved'));
                },
              ),
              KitIconButton(
                icon: TmsIcons.delete,
                tooltip: t('delete'),
                onPressed: () async {
                  if (await _confirm(
                    context,
                    t('delete_title'),
                    t('delete_body'),
                    t('delete'),
                    destructive: true,
                  )) {
                    await close(controller.delete, t('deleted'));
                  }
                },
              ),
            ],
          ],
        ),
        DesignTitle(
          t('channels'),
          action: canAddChannel ? t('new_channel') : null,
          onTap: () async {
            final draft = await showChannelForm(context);
            if (draft == null || !context.mounted) return;
            await run(() async {
              final channel = await controller.createChannel(draft);
              if (context.mounted) Navigator.pop(context);
              onOpen(channel);
            });
          },
        ),
        if (g.channels.isEmpty) DesignLabel(t('no_channels')),
        if (g.channels.isNotEmpty)
          DesignSection(
            children: [
              for (final c in g.channels)
                DesignTile(
                  icon: TmsIcons.thread,
                  title: c.name.split(' › ').last,
                  subtitle: c.preview.isEmpty ? null : c.preview,
                  trailing: c.badge.isEmpty
                      ? null
                      : KitCount(int.tryParse(c.badge) ?? 1),
                  onTap: g.member || !g.private
                      ? () {
                          Navigator.pop(context);
                          onOpen(c);
                        }
                      : null,
                ),
            ],
          ),
        DesignTitle(
          t('people_title'),
          action: manage ? t('add_people') : null,
          onTap: () async {
            final picked = await showMemberPicker(
              context,
              exclude: {for (final m in g.members) m.userId},
            );
            if (picked == null || picked.isEmpty) return;
            await run(
              () => controller.addMembers([for (final p in picked) p.id]),
              t('added'),
            );
          },
        ),
        DesignSection(
          children: [
            for (final m in g.members)
              DesignTile(
                leading: TmsAvatar(name: m.name, photo: m.photo),
                title: m.name,
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 6,
                  children: [
                    if (m.role == ChatGroupRole.owner)
                      TmsChip(label: t('owner'), compact: true),
                    if (manage)
                      PopupMenuButton<String>(
                        tooltip: t('manage_person'),
                        icon: const Icon(TmsIcons.more),
                        onSelected: (choice) => switch (choice) {
                          'role' => run(
                            () => controller.setRole(
                              m,
                              m.role == ChatGroupRole.owner
                                  ? ChatGroupRole.member
                                  : ChatGroupRole.owner,
                            ),
                            t('saved'),
                          ),
                          _ => run(() => controller.remove(m), t('removed')),
                        },
                        itemBuilder: (_) => [
                          PopupMenuItem(
                            value: 'role',
                            child: Text(
                              t(
                                m.role == ChatGroupRole.owner
                                    ? 'make_member'
                                    : 'make_owner',
                              ),
                            ),
                          ),
                          PopupMenuItem(
                            value: 'remove',
                            child: Text(t('remove')),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }

  static Future<bool> _confirm(
    BuildContext context,
    String title,
    String body,
    String action, {
    bool destructive = false,
  }) => showTmsConfirmDialog(
    context,
    title: title,
    message: body,
    confirmLabel: action,
    icon: destructive ? TmsIcons.delete : TmsIcons.logout,
    destructive: destructive,
  );
}
