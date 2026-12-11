import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/kit/dated_row.dart';
import '../../../../shared/kit/kit_visuals.dart';
import '../../../bills/presentation/widgets/bills_widgets.dart' show naira;
import '../../../home/data/live_dashboard_data.dart';
import '../../../specials/presentation/widgets/special_live_workers.dart';
import '../../../specials/presentation/widgets/special_widgets.dart';
import '../../../workspace/domain/workspace_kind.dart';
import '../../application/event_controller.dart';
import 'event_details_form.dart';
import 'event_hero.dart';
import 'event_overview.dart';
import 'event_share_sheet.dart';

/// Live event Home, as on the web planner's overview: the hero with
/// share, guest page and edit, seats, replies, budget and what's next,
/// RSVP progress, meal choices, payments due and today's summaries.
class LiveEventOverview extends StatelessWidget {
  const LiveEventOverview({
    super.key,
    required this.view,
    required this.data,
    required this.onTab,
  });

  final EventView view;
  final LiveHomeData data;
  final ValueChanged<EventTab> onTab;

  @override
  Widget build(BuildContext c) {
    final space = view.space;
    final event = data.object('event');
    final locale = c.locale.toString();
    final date = dashboardDate(event['date']);
    final days = date == null ? null : daysUntil(date, view.today);
    String text(String key) => dashboardText(event[key]);
    final time = _clock(c, text('start_time'));
    final deadline = dashboardDate(event['rsvp_deadline']);
    final capacity = space.eventCapacity;
    final budget = space.eventBudget;
    final awaiting =
        view.count(WorkspaceStatus.pending) +
        view.count(WorkspaceStatus.notInvited);
    final next = _nextUp(data.rows('programme'));
    final meals = <String, int>{};
    for (final guest in data.rows('guests')) {
      final meal = dashboardText(guest['meal']);
      if (guest['rsvp'] != 'attending' || meal.isEmpty) continue;
      meals[meal] =
          (meals[meal] ?? 0) +
          dashboardInteger(
            guest['attending_count'] ?? guest['party_size'] ?? 1,
          ).clamp(1, 100);
    }
    Widget heading(String key) => Padding(
      padding: const EdgeInsets.fromLTRB(0, 18, 0, 10),
      child: Text(
        c.tr(key).toUpperCase(),
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          letterSpacing: 1,
          color: c.muted,
        ),
      ),
    );

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 14, 20, DesignSpace.fabClearance),
      children: [
        DesignEntrance(
          child: EventHero(
            days: days != null && days > 0 ? days : null,
            status: c.tr(switch (days) {
              null => 'event.live.no_date_hero',
              0 => 'event.live.today',
              _ => 'event.live.past',
            }),
            hosts: text('hosts'),
            title: text('name').isEmpty ? space.name : text('name'),
            line: [
              if (date != null) DateFormat.MMMEd(locale).format(date),
              ?time,
              if (text('venue').isNotEmpty) text('venue'),
            ].join(' · '),
            style: [
              text('tagline'),
              text('dress_code'),
            ].where((part) => part.isNotEmpty).join(' · '),
            onShare: () => showEventShareSheet(c, space.id),
            onGuestPage: () => openEventGuestPage(c, text('share_token')),
            onEdit: () => showEventDetailsForm(c, space.id),
          ),
        ),
        const SizedBox(height: DesignSpace.item),
        DesignEntrance(
          order: 1,
          child: Column(
            spacing: 10,
            children: [
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 10,
                  children: [
                    EventStat(
                      label: c.tr('event.seats_confirmed'),
                      value: '${view.seatsConfirmed}',
                      suffix: capacity > 0 ? ' / $capacity' : '',
                      sub: capacity > 0
                          ? c.tr(
                              'event.live.of_capacity',
                              namedArgs: {
                                'percent':
                                    '${(view.seatsConfirmed * 100 / capacity).round()}',
                              },
                            )
                          : c.tr('event.live.no_capacity'),
                      onTap: () => onTab(EventTab.guests),
                    ),
                    EventStat(
                      label: c.tr('event.live.awaiting_replies'),
                      value: '$awaiting',
                      sub: deadline == null
                          ? c.tr('event.live.invitations')
                          : c.tr(
                              'event.live.rsvp_deadline',
                              namedArgs: {
                                'date': DateFormat.MMMd(
                                  locale,
                                ).format(deadline),
                              },
                            ),
                      onTap: () => onTab(EventTab.guests),
                    ),
                  ],
                ),
              ),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 10,
                  children: [
                    EventStat(
                      label: c.tr('event.budget_used'),
                      value: budget == 0
                          ? '–'
                          : '${(view.committed * 100 / budget).round()}%',
                      sub: budget == 0
                          ? c.tr('event.live.no_budget')
                          : c.tr(
                              'event.budget_line',
                              namedArgs: {
                                'committed': specialMoney(c, view.committed),
                                'budget': specialMoney(c, budget),
                                'paid': specialMoney(c, view.paid),
                              },
                            ),
                      onTap: () => onTab(EventTab.vendors),
                    ),
                    EventStat(
                      label: c.tr('event.live.next_up'),
                      value: next == null
                          ? '–'
                          : _clock(c, dashboardText(next['start'])) ?? '–',
                      sub: next == null
                          ? c.tr('event.live.nothing_next')
                          : dashboardText(next['title']),
                      onTap: () => onTab(EventTab.programme),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: DesignSpace.item),
        DesignEntrance(order: 2, child: EventRsvpCard(view: view)),
        heading('event.live.meals'),
        KitCard(
          child: meals.isEmpty
              ? DesignLabel(c.tr('event.live.no_meals'))
              : Column(
                  spacing: 8,
                  children: [
                    for (final MapEntry(key: meal, value: n)
                        in meals.entries.toList()
                          ..sort((a, b) => b.value.compareTo(a.value)))
                      Row(
                        children: [
                          Expanded(child: Text(meal)),
                          Text(
                            '$n',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                  ],
                ),
        ),
        heading('event.due_soon'),
        if (view.dueSoon.isEmpty)
          KitCard(child: DesignLabel(c.tr('event.live.none_due')))
        else
          KitList(
            children: [
              for (final vendor in view.dueSoon)
                DatedRow(
                  key: ValueKey(vendor.id),
                  date: vendor.date!,
                  title: vendor.title,
                  trailing: Text(
                    naira(c, vendor.outstanding),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onTap: () => onTab(EventTab.vendors),
                ),
            ],
          ),
        const SizedBox(height: DesignSpace.item),
        SpecialLiveWorkers(data: data, title: 'event.live.workers'),
      ],
    );
  }
}

/// "14:00" as the locale's time, or null when blank or malformed.
String? _clock(BuildContext c, String value) {
  final match = RegExp(r'^([01]\d|2[0-3]):([0-5]\d)').firstMatch(value);
  if (match == null) return null;
  final time = DateTime(2000, 1, 1, int.parse(match[1]!), int.parse(match[2]!));
  return DateFormat.jm(c.locale.toString()).format(time).toLowerCase();
}

/// The live programme item, else the first one still pending, else the
/// first, as the web's "Next on the programme" picks it.
DashboardJson? _nextUp(List<DashboardJson> items) {
  final sorted = [...items]
    ..sort(
      (a, b) => dashboardText(a['start']).compareTo(dashboardText(b['start'])),
    );
  return sorted.where((item) => item['status'] == 'live').firstOrNull ??
      sorted.where((item) => item['status'] == 'pending').firstOrNull ??
      sorted.firstOrNull;
}
