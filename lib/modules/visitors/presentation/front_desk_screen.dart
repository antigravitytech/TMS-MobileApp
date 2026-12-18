import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/design/design_tokens.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../../../shared/kit/kit.dart';
import '../../../shared/kit/kit_controls.dart';
import '../../../shared/widgets/tms_button.dart';
import '../../../shared/widgets/tms_qr_scanner.dart';
import 'package:flutter/foundation.dart';
import '../../../shared/widgets/tms_chip.dart';
import '../../../shared/widgets/tms_form_section.dart';
import '../../../shared/widgets/tms_text_field.dart';
import '../../../router/tms_routes.dart';
import '../../admin/application/admin_controller.dart';
import '../../tasks/presentation/tasks_screen.dart' show taskErrorMessage;
import '../application/visitors_controller.dart';
import '../../settings/application/device_settings_controller.dart';
import '../domain/visit_pass.dart';
import '../../../shared/widgets/tms_avatar.dart';

part 'widgets/desk_pass_card.dart';
part 'widgets/walk_in_sheet.dart';

enum _Tab { desk, inside, log }

/// A failed request in words; refusals use the server's sentence.
String deskError(BuildContext context, Object? error) =>
    error is VisitorRefused ? error.detail : taskErrorMessage(context, error);

/// Today's guests for the desk: find a code, check guests in and out.
class FrontDeskScreen extends ConsumerStatefulWidget {
  const FrontDeskScreen({super.key});
  @override
  ConsumerState<FrontDeskScreen> createState() => _FrontDeskScreenState();
}

class _FrontDeskScreenState extends ConsumerState<FrontDeskScreen> {
  final _code = TextEditingController();
  var _tab = _Tab.desk;
  var _finding = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _find() async {
    final code = _code.text.trim();
    if (code.isEmpty) return;
    setState(() => _finding = true);
    try {
      final pass = await ref.read(frontDeskProvider.notifier).find(code);
      if (!mounted) return;
      _code.clear();
      await designSheet<void>(
        context,
        title: '',
        builder: (_) => _DeskPassCard(id: pass.id, sheet: true),
      );
    } catch (error) {
      if (mounted) designToast(context, deskError(context, error));
    } finally {
      if (mounted) setState(() => _finding = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(frontDeskProvider, (previous, next) {
      final old = previous?.value;
      if (old == null || next.value == null) return;
      final statuses = {for (final p in old) p.id: p.status};
      if (next.value!.any(
            (p) =>
                statuses.containsKey(p.id) &&
                statuses[p.id] != p.status &&
                {'hold_over', 'admitted', 'declined'}.contains(p.status),
          ) &&
          ref.read(alertPreferencesProvider).plays('notifications')) {
        ref
            .read(alertPreferencesProvider.notifier)
            .preview('notifications')
            .catchError((Object _) {});
      }
    });
    final async = ref.watch(frontDeskProvider);
    final passes = async.value;
    bool at(VisitPass p) => const {
      'waiting',
      'admitted',
      'on_hold',
      'hold_over',
      'declined',
    }.contains(p.status);
    const priority = [
      'hold_over',
      'admitted',
      'waiting',
      'on_hold',
      'inside',
      'declined',
    ];
    final queue =
        [
          for (final p in passes ?? const <VisitPass>[])
            if (at(p)) p,
        ]..sort((a, b) {
          final order = priority
              .indexOf(a.status)
              .compareTo(priority.indexOf(b.status));
          return order == 0
              ? (b.arrivedAt ?? b.validOn).compareTo(a.arrivedAt ?? a.validOn)
              : order;
        });
    final expected = [
      for (final p in passes ?? const <VisitPass>[])
        if (p.status == 'expected') p,
    ];
    final inside = [
      for (final p in passes ?? const <VisitPass>[])
        if (p.status == 'inside') p,
    ];
    final log = [
      for (final p in passes ?? const <VisitPass>[])
        if (p.arrivedAt != null) p,
    ]..sort((a, b) => b.arrivedAt!.compareTo(a.arrivedAt!));
    Widget list(List<VisitPass> items, String empty) => items.isEmpty
        ? DesignCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
            child: DesignLabel(context.tr(empty), centered: true),
          )
        : Column(
            spacing: 10,
            children: [
              for (final p in items)
                _DeskPassCard(key: ValueKey(p.id), id: p.id),
            ],
          );
    return DesignPage(
      title: context.tr('visitors.desk.title'),
      subtitle: context.tr('visitors.desk.intro'),
      subtitleBelow: true,
      actions: [
        KitIconButton(
          icon: TmsIcons.qrCode,
          tooltip: context.tr('visitors.checkin.open'),
          onPressed: () => TmsRoute.selfCheckin.open(context),
        ),
        if (ref.watch(canManageWorkspaceProvider)) const SizedBox(width: 8),
        if (ref.watch(canManageWorkspaceProvider))
          KitIconButton(
            icon: TmsIcons.settings,
            tooltip: context.tr('visitors.setup.open'),
            onPressed: () => TmsRoute.visitorSetup.open(context),
          ),
      ],
      footer: passes == null
          ? null
          : DesignButton(
              context.tr('visitors.desk.walk_in'),
              icon: TmsIcons.addPerson,
              onPressed: () => showWalkInSheet(context),
            ),
      children: [
        if (passes == null && !async.hasError)
          const Padding(
            padding: EdgeInsets.all(40),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (passes == null) ...[
          DesignLabel(deskError(context, async.error), centered: true),
          DesignButton(
            context.tr('workspaces.try_again'),
            secondary: true,
            onPressed: () => ref.invalidate(frontDeskProvider),
          ),
        ] else ...[
          Row(
            spacing: 10,
            children: [
              Expanded(
                child: KitInput(
                  controller: _code,
                  hint: context.tr('visitors.desk.code_hint'),
                ),
              ),
              if (kIsWeb ||
                  {
                    TargetPlatform.android,
                    TargetPlatform.iOS,
                    TargetPlatform.macOS,
                  }.contains(defaultTargetPlatform))
                KitIconButton(
                  icon: TmsIcons.camera,
                  tooltip: context.tr('visitors.public.scan'),
                  onPressed: () async {
                    final result = await scanGuestCode(context);
                    if (result != null && mounted) {
                      _code.text = result;
                      await _find();
                    }
                  },
                ),
              SizedBox(
                width: 96,
                child: DesignButton(
                  context.tr('visitors.desk.find'),
                  busy: _finding,
                  onPressed: _find,
                ),
              ),
            ],
          ),
          KitSegment<_Tab>(
            values: _Tab.values,
            selected: _tab,
            label: (t) => context.tr('visitors.desk.tabs.${t.name}'),
            onChanged: (t) => setState(() => _tab = t),
          ),
          ...switch (_tab) {
            _Tab.desk => [
              _Heading(context.tr('visitors.desk.queue'), queue.length),
              list(queue, 'visitors.desk.queue_empty'),
              _Heading(context.tr('visitors.desk.expected'), expected.length),
              list(expected, 'visitors.desk.none_expected'),
            ],
            _Tab.inside => [list(inside, 'visitors.desk.inside_empty')],
            _Tab.log => [list(log, 'visitors.desk.log_empty')],
          },
        ],
      ],
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text, this.count);
  final String text;
  final int count;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Row(
      spacing: 8,
      children: [
        Text(
          text.toUpperCase(),
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 1,
            color: context.muted,
          ),
        ),
        KitCount(count),
      ],
    ),
  );
}
