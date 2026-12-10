import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/network_failure_localization.dart';
import '../../../shared/design/design_tokens.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/hero_gradient.dart';
import '../../../shared/design/tms_icons.dart';
import '../../../shared/widgets/tms_button.dart';
import '../../../shared/widgets/tms_chip.dart';
import '../../../shared/widgets/tms_confirm_dialog.dart';
import '../../../shared/widgets/tms_dropdown_field.dart';
import '../../../shared/widgets/tms_form_section.dart';
import '../../../shared/widgets/tms_unsaved_guard.dart';
import '../../authentication/domain/account.dart';
import '../application/birthday_settings_controller.dart';

/// Settings › Birthday: my date of birth and who's told on the day.
class BirthdaySettingsScreen extends ConsumerWidget {
  const BirthdaySettingsScreen({super.key});

  String _date(BuildContext context, DateTime date) =>
      (context.locale.languageCode == 'en'
              ? DateFormat('d MMMM', context.locale.toString())
              : DateFormat.MMMMd(context.locale.toString()))
          .format(date);

  Future<void> _run(
    BuildContext context,
    Future<BirthdaySave> Function() action,
    bool visible,
  ) async {
    try {
      final result = await action();
      if (!context.mounted) return;
      designToast(context, switch (result) {
        BirthdaySave.saved => context.tr(
          visible
              ? 'settings.birthday.saved_public'
              : 'settings.birthday.saved_private',
        ),
        BirthdaySave.removed => context.tr('settings.birthday.removed'),
        BirthdaySave.incomplete => context.tr('settings.birthday.incomplete'),
        BirthdaySave.future => context.tr('settings.birthday.future'),
      });
    } catch (error) {
      if (context.mounted) {
        designToast(
          context,
          error is AccountFailure
              ? error.type.localizedMessage(context)
              : context.tr('network.errors.unknown'),
        );
      }
    }
  }

  Future<void> _remove(BuildContext context, BirthdaySettings notifier) async {
    final confirmed = await showTmsConfirmDialog(
      context,
      title: context.tr('settings.birthday.remove_title'),
      message: context.tr('settings.birthday.remove_body'),
      confirmLabel: context.tr('settings.birthday.remove'),
      icon: TmsIcons.birthday,
      destructive: true,
    );
    if (confirmed && context.mounted) {
      await _run(context, notifier.remove, true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draft = ref.watch(birthdaySettingsProvider);
    final stored = ref.watch(storedBirthdayProvider);
    final notifier = ref.read(birthdaySettingsProvider.notifier);
    final locale = context.locale.toString();
    final number = NumberFormat('0', locale);
    final months = DateFormat.MMMM(locale);
    final date = draft.date;
    final dirty =
        date != null &&
        (date != stored.date || draft.visible != stored.visible);
    final busy = draft.busy;
    return UnsavedChangesGuard(
      dirty: dirty && !busy,
      child: DesignPage(
        title: context.tr('common.birthday'),
        subtitle: context.tr('settings.birthday.subtitle'),
        subtitleBelow: true,
        gap: DesignSpace.section,
        footer: TmsButton(
          label: context.tr('settings.birthday.save'),
          busy: busy,
          onPressed: dirty
              ? () => _run(context, notifier.save, draft.visible)
              : null,
        ),
        children: [
          _Preview(
            title: context.tr(
              switch ((date, draft.visible)) {
                (_, false) => 'settings.birthday.preview_private',
                (null, true) => 'settings.birthday.preview_empty',
                _ => 'settings.birthday.preview_public',
              },
              namedArgs: {'date': date == null ? '' : _date(context, date)},
            ),
            body: context.tr(
              draft.visible
                  ? 'settings.birthday.preview_public_body'
                  : 'settings.birthday.preview_private_body',
            ),
          ),
          DesignLabel(context.tr('settings.birthday.intro')),
          TmsFormSection(
            label: context.tr('settings.birthday.date'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: DesignSpace.item,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: DesignSpace.item,
                  children: [
                    SizedBox(
                      width: 104,
                      child: TmsDropdownField<int>(
                        label: context.tr('settings.birthday.day'),
                        hint: context.tr('settings.birthday.day'),
                        value: draft.day,
                        options: Iterable.generate(
                          draft.daysInMonth,
                          (i) => i + 1,
                        ),
                        format: number.format,
                        onChanged: busy ? null : notifier.setDay,
                      ),
                    ),
                    Expanded(
                      child: TmsDropdownField<int>(
                        label: context.tr('settings.birthday.month'),
                        hint: context.tr('settings.birthday.month'),
                        value: draft.month,
                        options: Iterable.generate(12, (i) => i + 1),
                        format: (m) => months.format(DateTime(2000, m)),
                        onChanged: busy ? null : notifier.setMonth,
                      ),
                    ),
                  ],
                ),
                TmsDropdownField<int>(
                  label: context.tr('settings.birthday.year'),
                  hint: context.tr('settings.birthday.year'),
                  value: draft.year,
                  options: draft.years,
                  format: number.format,
                  onChanged: busy ? null : notifier.setYear,
                ),
                Row(
                  spacing: 6,
                  children: [
                    Icon(TmsIcons.lock, size: 13, color: context.muted),
                    Expanded(
                      child: DesignLabel(
                        context.tr('settings.birthday.year_private'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          TmsFormSection(
            label: context.tr('settings.birthday.who_sees'),
            helper: context.tr(
              draft.visible
                  ? 'settings.birthday.colleagues_hint'
                  : 'settings.birthday.nobody_hint',
            ),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                TmsChip(
                  label: context.tr('settings.birthday.colleagues'),
                  icon: TmsIcons.people,
                  selected: draft.visible,
                  onTap: busy ? null : () => notifier.setVisible(true),
                ),
                TmsChip(
                  label: context.tr('settings.birthday.nobody'),
                  icon: TmsIcons.lock,
                  selected: !draft.visible,
                  onTap: busy ? null : () => notifier.setVisible(false),
                ),
              ],
            ),
          ),
          if (draft.hasSaved)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: busy ? null : () => _remove(context, notifier),
                icon: const Icon(TmsIcons.delete, size: 18),
                label: Text(context.tr('settings.birthday.remove_date')),
                style: TextButton.styleFrom(
                  foregroundColor: DesignColor.red,
                  textStyle: Theme.of(
                    context,
                  ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// What colleagues will see on the day, updating as the form changes.
class _Preview extends StatelessWidget {
  const _Preview({required this.title, required this.body});
  final String title, body;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(22),
    child: CustomPaint(
      painter: const DesignHeroGradient(),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          spacing: 14,
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: const Color(0x1affffff),
                border: Border.all(color: const Color(0x2affffff)),
                borderRadius: BorderRadius.circular(15),
              ),
              child: const Icon(
                TmsIcons.birthday,
                color: Color(0xfff3f5fe),
                size: 22,
              ),
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration: DesignMotion.duration(context, DesignMotion.fast),
                child: Column(
                  key: ValueKey(title),
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 3,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: Color(0xffe9e9ed),
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        height: 1.3,
                      ),
                    ),
                    Text(
                      body,
                      style: const TextStyle(
                        color: Color(0xffc9cbe0),
                        fontSize: 13,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
