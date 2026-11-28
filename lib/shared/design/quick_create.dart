import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../router/tms_routes.dart';
import 'design_tokens.dart';
import 'quick_dial.dart';
import 'tms_icons.dart';

class QuickCreate extends StatelessWidget {
  const QuickCreate({super.key});
  static const actions = [
    (
      'common.new_task',
      TmsIcons.checkSquare,
      DesignColor.purple,
      TmsRoute.newTask,
    ),
    (
      'quick_create.log_report',
      TmsIcons.report,
      DesignColor.teal,
      TmsRoute.reports,
    ),
    ('common.clock_in', TmsIcons.login, DesignColor.blue, TmsRoute.attendance),
    ('common.new_note', TmsIcons.note, DesignColor.amber, TmsRoute.journal),
    (
      'quick_create.invite_guest',
      TmsIcons.addPerson,
      DesignColor.green,
      TmsRoute.visitors,
    ),
    (
      'common.send_a_card',
      TmsIcons.birthday,
      DesignColor.rose,
      TmsRoute.birthdays,
    ),
  ];

  @override
  Widget build(BuildContext context) => QuickDialFab<TmsRoute>(
    tooltip: context.tr('quick_create.quick_create'),
    closeLabel: context.tr('quick_create.close_quick_create'),
    eyebrow: context.tr('quick_create.quick_create'),
    title: context.tr('quick_create.whats_the_move_chioma'),
    items: (context) => [
      for (final (key, icon, color, route) in actions)
        QuickDialItem(
          label: context.tr(key),
          icon: icon,
          color: color,
          value: route,
        ),
    ],
    onSelected: (route) => route.open(context),
  );
}
