import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../authentication/application/account_session.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_kind.dart';
import '../domain/church_care.dart';
import 'church_controller.dart';
import 'church_services.dart';

/// Member names by user ID, for rosters, givers and follow-up.
final churchMemberNamesProvider = Provider.autoDispose
    .family<Map<String, String>, String>(
      (ref, workspaceId) => {
        for (final m
            in ref.watch(churchMembersProvider(workspaceId)).value ??
                const <({String id, String name})>[])
          m.id: m.name,
      },
    );

/// The Church API payload as the Church views read it: services, funds,
/// units, prayers (named, with my support) and first-timers as records.
/// Null until the church has loaded.
/// [args] are the workspace's ID and name.
final churchLiveViewProvider = Provider.autoDispose
    .family<ChurchView?, (String, String)>((ref, args) {
      final (id, name) = args;
      final church = ref.watch(churchServicesProvider(id)).value?.snapshot;
      if (church == null) return null;
      final names = ref.watch(churchMemberNamesProvider(id));
      final me = ref.watch(accountSessionProvider)?.id;
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      return ChurchView(
        LocalWorkspace(
          id: id,
          kind: WorkspaceKind.church,
          name: name,
          records: [
            for (final service in church.services) service.toRecord(names),
            for (final fund in church.funds) fund.toRecord(church.gifts, names),
            for (final unit in church.units) unit.toRecord(names, me, today),
            for (final prayer in church.prayers)
              resolveChurchPrayer(prayer, names, me),
            for (final row in church.firstTimers)
              ?churchFirstTimerRecord(row, names),
            // The congregation's size, for the hero's member count.
            if (names.isNotEmpty)
              WorkspaceRecord(
                id: 'congregation',
                section: WorkspaceSection.congregation,
                title: name,
                points: 0,
                fields: {'size': '${names.length}'},
              ),
          ],
        ),
        now,
      );
    });
