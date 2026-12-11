part of 'church_controller.dart';

/// First-timer follow-up: adding people from the welcome card, moving them
/// through the stages, assigning who follows up and keeping notes. Live
/// workspaces use the Church API; previews change the local records.
extension ChurchFollowUp on ChurchController {
  /// Moves a first-timer to the next stage; unassigned ones go to [me].
  Future<bool> advance(WorkspaceRecord f, String me) async {
    final next = (f.stage + 1).clamp(0, firstTimerStages.length - 1);
    if (_live case final live?) {
      final myId = _myId;
      return _try(() async {
        await live.setFirstTimerStage(f.id, next);
        if ((f.fields['followUpId'] ?? '').isEmpty && myId != null) {
          await live.assignFirstTimer(f.id, myId);
        }
      });
    }
    return _setStageLocally(f, next, followsUp: me);
  }

  /// Moves a first-timer straight to [stage].
  Future<bool> setStage(WorkspaceRecord f, int stage) => switch (_live) {
    final live? => _try(() => live.setFirstTimerStage(f.id, stage)),
    null => _setStageLocally(f, stage),
  };

  Future<bool> _setStageLocally(
    WorkspaceRecord f,
    int stage, {
    String followsUp = '',
  }) => _update(f, (r) {
    final next = stage.clamp(0, firstTimerStages.length - 1);
    return r.copyWith(
      status: next == firstTimerStages.length - 1
          ? WorkspaceStatus.done
          : WorkspaceStatus.pending,
      fields: {
        ...r.fields,
        'stage': '$next',
        if ((r.fields['followsUp'] ?? '').isEmpty && followsUp.isNotEmpty)
          'followsUp': followsUp,
      },
    );
  });

  /// Assigns who follows up: a member's [id] and [name], or nobody.
  Future<bool> assignFollowUp(WorkspaceRecord f, String? id, String name) =>
      switch (_live) {
        final live? => _try(() => live.assignFirstTimer(f.id, id)),
        null => _update(
          f,
          (r) => r.copyWith(
            fields: {
              ...r.fields,
              'followsUp': id == null ? '' : name,
              'followUpId': ?id,
            }..removeWhere((key, _) => key == 'followUpId' && id == null),
          ),
        ),
      };

  /// Adds a note to a first-timer's follow-up timeline.
  Future<bool> addFollowUpNote(WorkspaceRecord f, String text, String? me) {
    final body = text.trim();
    if (body.isEmpty) return Future.value(false);
    if (_live case final live?) {
      return _try(() => live.addFirstTimerNote(f.id, body));
    }
    return _update(f, (r) {
      final notes = [
        for (final n in firstTimerNotes(r))
          {'at': n.at?.toUtc().toIso8601String(), 'text': n.text, 'by': n.byId},
        {
          'at': DateTime.now().toUtc().toIso8601String(),
          'text': body,
          'by': me,
        },
      ];
      return r.copyWith(fields: {...r.fields, 'notes': jsonEncode(notes)});
    });
  }

  /// Adds a first-timer from the welcome card. They start as New.
  Future<bool> addFirstTimer(FirstTimerDraft draft) {
    final who = draft.name.trim();
    if (who.isEmpty) return Future.value(false);
    if (_live case final live?) return _try(() => live.addFirstTimer(draft));
    String text(String value) => value.trim();
    return _try(
      () => _directory.saveRecord(
        _id,
        WorkspaceRecord(
          id: '',
          section: WorkspaceSection.firstTimers,
          title: who,
          date: draft.firstVisit ?? DateTime.now(),
          notes: text(draft.interest),
          points: 0,
          status: WorkspaceStatus.pending,
          fields: {
            'stage': '0',
            'followsUp': '',
            if (text(draft.phone).isNotEmpty) 'phone': text(draft.phone),
            if (text(draft.email).isNotEmpty) 'email': text(draft.email),
            if (text(draft.cameWith).isNotEmpty)
              'cameWith': text(draft.cameWith),
          },
        ),
      ),
    );
  }
}

/// One first-timer, kept current while their details sheet is open.
final churchFirstTimerProvider = Provider.autoDispose
    .family<WorkspaceRecord?, (String, String)>((ref, args) {
      final (workspaceId, id) = args;
      if (!ref.watch(environmentProvider).isLive) {
        return ref
            .watch(churchViewProvider(workspaceId))
            ?.firstTimers
            .where((r) => r.id == id)
            .firstOrNull;
      }
      final names = {
        for (final m
            in ref.watch(churchMembersProvider(workspaceId)).value ??
                const <({String id, String name})>[])
          m.id: m.name,
      };
      final row = ref
          .watch(churchServicesProvider(workspaceId))
          .value
          ?.snapshot
          .firstTimers
          .where((r) => '${r['id']}' == id)
          .firstOrNull;
      return row == null ? null : churchFirstTimerRecord(row, names);
    });

/// Whether I run the church: always in previews, `can_manage` when live.
final churchCanManageProvider = Provider.autoDispose.family<bool, String>(
  (ref, workspaceId) => !ref.watch(environmentProvider).isLive
      ? true
      : ref
                .watch(churchServicesProvider(workspaceId))
                .value
                ?.snapshot
                .canManage ==
            true,
);
