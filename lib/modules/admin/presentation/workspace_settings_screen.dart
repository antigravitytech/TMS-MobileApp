import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../router/tms_routes.dart';
import '../../../shared/design/design_tokens.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../../../shared/kit/kit_controls.dart';
import '../../../shared/widgets/tms_button.dart';
import '../../../shared/widgets/tms_chip.dart';
import '../../../shared/widgets/tms_form_section.dart';
import '../../../shared/widgets/tms_picker_box.dart';
import '../../tasks/presentation/tasks_screen.dart' show taskErrorMessage;
import '../../workspace/domain/workspace_kind.dart';
import '../application/admin_controller.dart';
import '../domain/admin.dart';
import 'widgets/admin_ui.dart';

const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _industries = [
  'Technology',
  'Financial services',
  'Healthcare',
  'Public sector',
  'Education',
  'Retail',
  'Manufacturing',
  'Other',
];
const _timezones = [
  'Africa/Lagos',
  'Africa/Nairobi',
  'Africa/Johannesburg',
  'Africa/Accra',
  'Europe/London',
  'Europe/Berlin',
  'America/New_York',
  'America/Los_Angeles',
  'Asia/Dubai',
  'UTC',
];

/// How the workspace runs: hours, days and defaults.
class WorkspaceSettingsScreen extends ConsumerStatefulWidget {
  const WorkspaceSettingsScreen({super.key});
  @override
  ConsumerState<WorkspaceSettingsScreen> createState() =>
      _WorkspaceSettingsScreenState();
}

class _WorkspaceSettingsScreenState
    extends ConsumerState<WorkspaceSettingsScreen> {
  WorkspaceSettings? _edit;
  var _busy = false;

  Future<void> _time(bool start) async {
    final s = _edit!;
    final parts = (start ? s.start : s.end).split(':');
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: int.tryParse(parts.first) ?? 9,
        minute: int.tryParse(parts.elementAtOrNull(1) ?? '') ?? 0,
      ),
    );
    if (picked == null) return;
    String two(int n) => n.toString().padLeft(2, '0');
    final value = '${two(picked.hour)}:${two(picked.minute)}';
    setState(
      () => _edit = start ? s.copyWith(start: value) : s.copyWith(end: value),
    );
  }

  Future<void> _timezone() async {
    final picked = await designSheet<String>(
      context,
      title: context.tr('admin.settings.timezone'),
      builder: (sheet) => DesignSection(
        children: [
          for (final zone in _timezones)
            DesignTile(
              title: zone,
              trailing: zone == _edit!.timezone
                  ? const Icon(TmsIcons.check, color: DesignColor.purple)
                  : null,
              onTap: () => Navigator.pop(sheet, zone),
            ),
        ],
      ),
    );
    if (picked != null) {
      setState(() => _edit = _edit!.copyWith(timezone: picked));
    }
  }

  Future<void> _save() async {
    final s = _edit!;
    if (s.days.isEmpty) {
      return designToast(context, context.tr('admin.settings.need_day'));
    }
    setState(() => _busy = true);
    try {
      await ref.read(workspaceSettingsProvider.notifier).save(s);
      if (mounted) designToast(context, context.tr('admin.settings.saved'));
    } catch (error) {
      if (mounted) designToast(context, taskErrorMessage(context, error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _clock(String hhmm) {
    final parts = hhmm.split(':');
    return DateFormat.jm(context.locale.toString()).format(
      DateTime(
        2024,
        1,
        1,
        int.tryParse(parts.first) ?? 0,
        int.tryParse(parts.elementAtOrNull(1) ?? '') ?? 0,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(workspaceSettingsProvider);
    final kind = ref.watch(adminKindProvider);
    final manage = ref.watch(canManageWorkspaceProvider);
    final s = _edit ??= async.value;
    void set(WorkspaceSettings next) => setState(() => _edit = next);
    return DesignPage(
      title: context.tr('admin.settings.title'),
      subtitle: context.tr('admin.settings.intro'),
      subtitleBelow: true,
      gap: DesignSpace.section,
      footer: s == null || !manage
          ? null
          : TmsButton(
              label: context.tr('admin.settings.save'),
              busy: _busy,
              onPressed: _save,
            ),
      children: [
        if (s == null && !async.hasError)
          const AdminLoading()
        else if (s == null)
          AdminError(
            message: taskErrorMessage(context, async.error),
            onRetry: () => ref.invalidate(workspaceSettingsProvider),
          )
        else ...[
          DesignSection(
            children: [
              if (kind != WorkspaceKind.individual)
                DesignTile(
                  icon: TmsIcons.groups,
                  title: context.tr('admin.titles.${kind.name}'),
                  onTap: () => TmsRoute.members.open(context),
                ),
              DesignTile(
                icon: TmsIcons.badge,
                color: DesignColor.rose,
                title: context.tr('visitors.setup.title'),
                onTap: () => TmsRoute.visitorSetup.open(context),
              ),
              DesignTile(
                icon: TmsIcons.report,
                color: DesignColor.green,
                title: context.tr('admin.routines.title'),
                onTap: () => TmsRoute.routines.open(context),
              ),
              if (kind == WorkspaceKind.business)
                DesignTile(
                  icon: TmsIcons.board,
                  color: DesignColor.teal,
                  title: context.tr('admin.org.title'),
                  onTap: () => TmsRoute.organogram.open(context),
                ),
              if (kind == WorkspaceKind.business)
                DesignTile(
                  icon: TmsIcons.shieldTick,
                  color: DesignColor.amber,
                  title: context.tr('admin.approvals.title'),
                  onTap: () => TmsRoute.approvalTypes.open(context),
                ),
            ],
          ),
          if (!manage) DesignLabel(context.tr('admin.settings.read_only')),
          IgnorePointer(
            ignoring: !manage,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: DesignSpace.section,
              children: [
                DesignSection(
                  children: [
                    DesignTile(
                      icon: TmsIcons.building,
                      title: s.name,
                      subtitle: context.tr('admin.settings.name'),
                    ),
                  ],
                ),
                if (kind == WorkspaceKind.business)
                  TmsFormSection(
                    label: context.tr('admin.settings.industry'),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final i in _industries)
                          TmsChip(
                            label: context.tr('admin.settings.industries.$i'),
                            compact: true,
                            selected: s.industry == i,
                            onTap: () => set(s.copyWith(industry: i)),
                          ),
                      ],
                    ),
                  ),
                TmsFormSection(
                  label: context.tr('admin.settings.timezone'),
                  child: TmsPickerBox(
                    icon: TmsIcons.language,
                    text: s.timezone,
                    onTap: _timezone,
                  ),
                ),
                TmsFormSection(
                  label: context.tr('admin.settings.working_hours'),
                  child: Row(
                    spacing: 10,
                    children: [
                      Expanded(
                        child: TmsPickerBox(
                          icon: TmsIcons.clock,
                          text: _clock(s.start),
                          onTap: () => _time(true),
                        ),
                      ),
                      Text(context.tr('admin.settings.to')),
                      Expanded(
                        child: TmsPickerBox(
                          icon: TmsIcons.clock,
                          text: _clock(s.end),
                          onTap: () => _time(false),
                        ),
                      ),
                    ],
                  ),
                ),
                TmsFormSection(
                  label: context.tr('admin.settings.working_days'),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final (i, d) in _days.indexed)
                        TmsChip(
                          label: DateFormat.E(
                            context.locale.toString(),
                          ).format(DateTime(2024, 1, 1 + i)),
                          compact: true,
                          selected: s.days.contains(d),
                          onTap: () => set(
                            s.copyWith(
                              days: s.days.contains(d)
                                  ? (Set.of(s.days)..remove(d))
                                  : {...s.days, d},
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                TmsFormSection(
                  label: context.tr('admin.settings.visibility'),
                  child: KitSegment<bool>(
                    values: const [false, true],
                    selected: s.confidentialByDefault,
                    label: (v) => context.tr(
                      v
                          ? 'admin.settings.confidential'
                          : 'admin.settings.public',
                    ),
                    onChanged: (v) => set(s.copyWith(confidentialByDefault: v)),
                  ),
                ),
                TmsFormSection(
                  label: context.tr('admin.settings.defaults'),
                  child: DesignSection(
                    children: [
                      AdminSwitch(
                        title: context.tr('admin.settings.points'),
                        subtitle: context.tr('admin.settings.points_body'),
                        value: s.points,
                        onChanged: (v) => set(s.copyWith(points: v)),
                      ),
                      AdminSwitch(
                        title: context.tr('admin.settings.badges'),
                        subtitle: context.tr('admin.settings.badges_body'),
                        value: s.badges,
                        onChanged: (v) => set(s.copyWith(badges: v)),
                      ),
                      AdminSwitch(
                        title: context.tr('admin.settings.board'),
                        subtitle: context.tr('admin.settings.board_body'),
                        value: s.board,
                        onChanged: (v) => set(s.copyWith(board: v)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
