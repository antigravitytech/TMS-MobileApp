import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/environment.dart';
import '../../../l10n/network_failure_localization.dart';
import '../../../router/tms_routes.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../../../shared/widgets/tms_confirm_dialog.dart';
import '../../attendance/application/attendance_controller.dart';
import '../../authentication/domain/account.dart';
import '../../authentication/presentation/widgets/sign_out.dart';
import '../../projects/application/project_detail_controller.dart';
import '../../settings/application/settings_controller.dart';
import '../application/voice_handoff.dart';
import '../application/voice_targets.dart';
import '../data/voice_repository.dart';
import '../domain/voice_catalog.dart';
import '../domain/voice_command.dart';

/// Carries out a checked voice command: opens its page with what was said,
/// asks before anything that changes data, and says what happened.
///
/// Voice never deletes, pays, removes anyone or signs out on its own: an
/// action that changes data either asks first here, waits on its page for
/// the person to finish (a message to send), or just opens the page.
Future<void> runVoiceCommand(
  BuildContext context,
  WidgetRef ref,
  VoiceCommand command,
) async {
  // Opening a tab can dispose the page that asked, so what follows the
  // navigation uses the root navigator and the app's providers.
  final host = Navigator.of(context, rootNavigator: true).context;
  final providers = ProviderScope.containerOf(context, listen: false);
  try {
    // The sheet loaded the catalog to check the answer.
    final catalog = providers.read(voiceCatalogProvider).value;
    final place = catalog?.destinations[command.destination];
    if (catalog != null && place == null) {
      return await _runGlobal(context, ref, command);
    }
    final route = TmsRoute.values.asNameMap()[place?.route];
    if (place == null || route == null) {
      return designToast(host, host.tr('voice.no_match'));
    }

    if ((route, command.text('query')) case (TmsRoute.search, final q?)) {
      unawaited(
        context.router.push(NamedRoute<String>(TmsRoute.search.name, args: q)),
      );
      return;
    }

    final step = await _prepare(providers, place, route, command);
    if (!context.mounted) return;
    await _open(
      context,
      step.route,
      step.route == route ? place.query : const {},
    );
    if (!host.mounted) return;

    switch ((place.key, command.action)) {
      case ('attendance', final action?)
          when action == 'clock_in' || action == 'clock_out':
        return await _clock(host, providers, clockIn: action == 'clock_in');
      case ('settings', 'set_theme'):
        return await _theme(host, providers, command);
    }
    final action = place.actions[command.action];
    final String? note;
    if (step.missing case final name?) {
      note = host.tr('voice.not_found', namedArgs: {'name': name});
    } else if (step.handedOff && command.action == 'send_message') {
      note = host.tr('voice.message_ready');
    } else if (action?.requiresConfirmation == true && !step.handedOff) {
      note = host.tr('voice.finish_here');
    } else {
      note = command.reply;
    }
    if (note != null) designToast(host, note);
  } catch (error) {
    if (host.mounted) designToast(host, voiceErrorText(host, error));
  }
}

/// The failure copy for a voice request that couldn't be carried out.
String voiceErrorText(BuildContext context, Object error) =>
    error is AccountFailure
    ? error.type.localizedMessage(context)
    : context.tr('voice.failed');

typedef _Step = ({TmsRoute route, String? missing, bool handedOff});

/// Finds what the command named and leaves its values for the page. When a
/// named task, project, team or person isn't found, the list opens instead.
Future<_Step> _prepare(
  ProviderContainer ref,
  VoiceDestination place,
  TmsRoute route,
  VoiceCommand command,
) async {
  final targets = ref.read(voiceTargetsProvider);
  _Step opened(TmsRoute to, {bool handedOff = false}) =>
      (route: to, missing: null, handedOff: handedOff);
  Future<_Step> find(
    String? name,
    Future<bool> Function(String) open, {
    required TmsRoute found,
    required TmsRoute list,
  }) async {
    if (name == null) return opened(list);
    return await open(name)
        ? opened(found)
        : (route: list, missing: name, handedOff: false);
  }

  _Step handOff() {
    ref
        .read(voiceHandoffProvider.notifier)
        .hand(route.name, action: command.action, params: command.params);
    return opened(route, handedOff: true);
  }

  switch ((place.key, command.action)) {
    case ('task', _):
      return find(
        command.text('task'),
        targets.openTask,
        found: route,
        list: TmsRoute.tasks,
      );
    case ('project', _):
      // Only live projects have their own page; the preview opens the list.
      if (!ref.read(environmentProvider).isLive) {
        return opened(TmsRoute.projects);
      }
      final section = ProjectSection.values
          .asNameMap()[command.text('section')];
      return find(
        command.text('project'),
        (name) => targets.openProject(name, section: section),
        found: route,
        list: TmsRoute.projects,
      );
    case ('team', _):
      return find(
        command.text('team'),
        targets.openTeam,
        found: route,
        list: TmsRoute.teams,
      );
    case ('conversation', final action):
      final step = await find(
        command.text('conversation'),
        targets.openConversation,
        found: route,
        list: TmsRoute.chat,
      );
      return step.route == route && step.missing == null && action != null
          ? handOff()
          : step;
    case ('chat', 'new_conversation'):
      return find(
        command.text('person'),
        targets.openConversation,
        found: TmsRoute.conversation,
        list: TmsRoute.chat,
      );
    case ('tasks', _) || ('new_task', _) || ('journal', 'new_note'):
      return handOff();
  }
  return opened(route);
}

/// Opens [route] and waits until it's on top, so a confirmation or message
/// that follows shows over the new page rather than under it.
Future<void> _open(
  BuildContext context,
  TmsRoute route,
  Map<String, String> query,
) async {
  final root = context.router.root;
  if (query.isEmpty) {
    route.open(context);
  } else {
    unawaited(
      context.router.pushPath(
        Uri(path: route.path, queryParameters: query).toString(),
      ),
    );
  }
  for (var wait = 0; wait < 60 && root.topRoute.name != route.name; wait++) {
    await Future<void>.delayed(const Duration(milliseconds: 16));
  }
  await WidgetsBinding.instance.endOfFrame;
}

Future<void> _runGlobal(
  BuildContext context,
  WidgetRef ref,
  VoiceCommand command,
) async {
  switch (command.action) {
    case 'go_back':
      await context.router.maybePop();
    case 'sign_out':
      await confirmSignOut(context, ref);
  }
}

/// "Clock me in": asks first, then clocks in on the Attendance page.
Future<void> _clock(
  BuildContext context,
  ProviderContainer ref, {
  required bool clockIn,
}) async {
  final sure = await showTmsConfirmDialog(
    context,
    title: context.tr(
      clockIn ? 'voice.clock_in_title' : 'voice.clock_out_title',
    ),
    message: context.tr(
      clockIn ? 'voice.clock_in_message' : 'voice.clock_out_message',
    ),
    confirmLabel: context.tr(clockIn ? 'voice.clock_in' : 'voice.clock_out'),
    icon: TmsIcons.clock,
  );
  if (!sure || !context.mounted) return;
  final today = await ref.read(attendanceTodayProvider.future);
  if (!context.mounted) return;
  final blocked = clockIn
      ? (today.clockedIn || today.clockedOut
            ? 'voice.already_clocked_in'
            : null)
      : (today.clockedIn ? null : 'voice.not_clocked_in');
  if (blocked != null) return designToast(context, context.tr(blocked));
  final attendance = ref.read(attendanceTodayProvider.notifier);
  await (clockIn ? attendance.clockIn() : attendance.clockOut());
  if (context.mounted) {
    designToast(
      context,
      context.tr(clockIn ? 'attendance.clocked_in' : 'voice.clocked_out'),
    );
  }
}

/// "Switch to dark mode": saves the theme as the Appearance setting does.
Future<void> _theme(
  BuildContext context,
  ProviderContainer ref,
  VoiceCommand command,
) async {
  final mode = ThemeMode.values.asNameMap()[command.text('theme')];
  if (mode == null) return;
  await ref.read(settingsActionsProvider).saveTheme(mode);
  if (context.mounted) {
    designToast(context, command.reply ?? context.tr('voice.theme_changed'));
  }
}
