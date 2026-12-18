import 'package:easy_localization/easy_localization.dart';
import '../../../../shared/widgets/tms_chip.dart';
import 'package:material_ui/material_ui.dart';
import '../../../specials/presentation/widgets/special_widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../authentication/application/current_name.dart';
import '../../../workspace/domain/local_workspace.dart';
import '../../../workspace/domain/workspace_kind.dart';
import '../../../../shared/kit/kit.dart';
import '../../../../shared/kit/kit_visuals.dart';
import '../../../../shared/design/tms_icons.dart';
import '../../application/church_controller.dart';
import 'church_prayer_forms.dart';
import '../../../../shared/widgets/tms_avatar.dart';

export 'church_board.dart';
export 'church_first_timers.dart';

class ChurchPrayer extends ConsumerWidget {
  const ChurchPrayer({
    super.key,
    required this.view,
    required this.state,
    required this.actions,
  });
  final ChurchView view;
  final ChurchState state;
  final ChurchController actions;
  @override
  Widget build(BuildContext c, WidgetRef ref) {
    final me = ref.watch(currentNameProvider).first;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 110),
      children: [
        SpecialCompose(
          hint: c.tr('church.prayer_hint'),
          action: c.tr('church.send'),
          onSend: (text) async {
            final pastors = state.pastorsOnly;
            final ok = await actions.sharePrayer(text, me);
            if (c.mounted) {
              specialToast(
                c,
                ok,
                pastors ? 'church.sent_pastors' : 'church.shared',
              );
            }
            return ok;
          },
          options: [
            TmsChip(
              compact: true,
              label: c.tr('church.pastors_only'),
              selected: state.pastorsOnly,
              onTap: actions.togglePastorsOnly,
            ),
            TmsChip(
              compact: true,
              label: c.tr('church.hide_name'),
              selected: state.hideName,
              onTap: actions.toggleHideName,
            ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final filter in PrayerFilter.values)
              TmsChip(
                label: c.tr('church.prayer_filters.${filter.name}'),
                count: view.prayers.where((p) => _shows(p, filter)).length,
                selected: state.prayers == filter,
                onTap: () => actions.filterPrayers(filter),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (!view.prayers.any((p) => _shows(p, state.prayers)))
          DesignLabel(
            c.tr('church.prayer_empty.${state.prayers.name}'),
            centered: true,
          ),
        for (final (i, p)
            in view.prayers.where((p) => _shows(p, state.prayers)).indexed)
          Padding(
            key: ValueKey(p.id),
            padding: const EdgeInsets.only(bottom: 10),
            child: DesignEntrance(
              order: i,
              child: _PrayerCard(
                prayer: p,
                when: specialWhen(c, p.date, view.today),
                actions: actions,
                canAnswer:
                    ref.watch(churchCanManageProvider(view.space.id)) ||
                    p.flag('mine'),
              ),
            ),
          ),
      ],
    );
  }

  static bool _shows(WorkspaceRecord p, PrayerFilter filter) =>
      switch (filter) {
        PrayerFilter.open => p.status != WorkspaceStatus.done,
        PrayerFilter.answered => p.status == WorkspaceStatus.done,
        PrayerFilter.mine => p.flag('mine'),
      };
}

class _PrayerCard extends StatelessWidget {
  const _PrayerCard({
    required this.prayer,
    required this.when,
    required this.actions,
    required this.canAnswer,
  });
  final WorkspaceRecord prayer;
  final String when;
  final ChurchController actions;

  /// Managers and the request's author can mark it answered.
  final bool canAnswer;
  @override
  Widget build(BuildContext c) {
    final p = prayer;
    final anonymous = p.flag('anonymous') || p.person.isEmpty;
    final who = anonymous ? c.tr('church.someone') : p.person;
    final (initials, color) = anonymous
        ? ('SO', KitColor.avatar(8))
        : kitPerson(p.person);
    final done = p.status == WorkspaceStatus.done;
    final praying = p.flag('iPray');
    return Opacity(
      opacity: done ? .6 : 1,
      child: KitCard(
        color: done
            ? Color.alphaBlend(KitColor.done.withValues(alpha: .08), c.panel)
            : null,
        border: done ? KitColor.done.withValues(alpha: .3) : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              spacing: 10,
              children: [
                TmsAvatar(
                  name: anonymous ? null : p.person,
                  initials: anonymous ? null : initials,
                  size: 28,
                  color: color,
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        who,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        when,
                        style: TextStyle(fontSize: 12, color: c.muted),
                      ),
                    ],
                  ),
                ),
                if (p.flag('private'))
                  KitStatus(c.tr('church.private'), c.muted),
                if (done) KitStatus(c.tr('church.answered'), KitColor.done),
              ],
            ),
            const SizedBox(height: 10),
            Text(p.title, style: const TextStyle(fontSize: 13.5, height: 1.5)),
            if (done && p.notes.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: KitColor.done.withValues(alpha: .1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  spacing: 8,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      TmsIcons.celebration,
                      size: 16,
                      color: KitColor.done,
                    ),
                    Expanded(
                      child: Text(
                        p.notes,
                        style: const TextStyle(fontSize: 13, height: 1.45),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                AnimatedScale(
                  scale: praying ? 1.06 : 1,
                  duration: const Duration(milliseconds: 300),
                  curve: kitSpring,
                  child: SizedBox(
                    height: 36,
                    child: OutlinedButton(
                      onPressed: () async {
                        final on = await actions.togglePraying(p);
                        if (!c.mounted) return;
                        if (on == null) {
                          specialToast(c, false, '');
                        } else if (on) {
                          specialToast(c, true, 'church.praying_for', {
                            'name': who,
                          });
                        }
                      },
                      style: OutlinedButton.styleFrom(
                        backgroundColor: praying
                            ? DesignColor.amber.withValues(alpha: .18)
                            : c.raised,
                        foregroundColor: praying
                            ? DesignColor.amber
                            : c.foreground,
                        side: BorderSide(
                          color: praying ? DesignColor.amber : c.outline,
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(11),
                        ),
                      ),
                      child: Text(
                        c.tr(
                          praying ? 'church.praying_on' : 'church.will_pray',
                        ),
                      ),
                    ),
                  ),
                ),
                Text(
                  c.tr(
                    'church.praying_count',
                    namedArgs: {'n': '${p.field('praying')}'},
                  ),
                  style: TextStyle(fontSize: 12, color: c.muted),
                ),
                if (!done && canAnswer)
                  TextButton(
                    onPressed: () => showPrayerAnswerSheet(c, p, actions),
                    child: Text(c.tr('church.mark_answered')),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
