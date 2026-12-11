import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../authentication/application/account_session.dart';
import '../../workspace/application/local_workspaces.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_kind.dart';
import '../data/gigs_repository.dart';

export '../data/gigs_repository.dart'
    show
        GigDraft,
        GigEdit,
        GigMilestone,
        GigPlan,
        gigMilestones,
        missingMilestones;

enum MilestoneState { done, late, upcoming }

/// What happened when a gig changed, for the screen's feedback.
/// [planMissing]: a new gig exists but its stages and tasks didn't save.
enum GigOutcome { saved, failed, fromTasks, partial, planMissing, invalid }

/// Reads a gig record the way the Gigs screen shows it.
extension GigView on WorkspaceRecord {
  bool get atRisk => fields['health'] == 'risk';
  List<String> get milestones => todos.keys.toList();
  DateTime? milestoneDate(int i) => DateTime.tryParse(fields['m$i'] ?? '');

  MilestoneState milestoneState(int i) {
    final name = milestones[i];
    if (todos[name] == true) return MilestoneState.done;
    if (name == fields['next'] && atRisk) return MilestoneState.late;
    return MilestoneState.upcoming;
  }

  /// Share of milestones done, unless the record carries its own progress.
  double get tasksDone {
    final stored = int.tryParse(fields['progress'] ?? '');
    if (stored != null) return stored / 100;
    if (todos.isEmpty) return 0;
    return todos.values.where((d) => d).length / todos.length;
  }

  double get acceptedDelivery =>
      (int.tryParse(fields['accepted'] ?? '') ?? 0) / 100;

  /// When the next open milestone is due: the server's next milestone, or
  /// the first one not yet done.
  DateTime? get nextDue {
    if (DateTime.tryParse(fields['nextDue'] ?? '') case final due?) return due;
    for (final (i, name) in milestones.indexed) {
      if (todos[name] != true) return milestoneDate(i);
    }
    return null;
  }

  int get overdueTasks => int.tryParse(fields['overdue'] ?? '') ?? 0;
}

/// The gig Home asks you to watch: one at risk first, then the one with
/// the most overdue tasks, then the one whose next milestone is soonest.
/// Null when no gig is running.
WorkspaceRecord? gigToWatch(Iterable<WorkspaceRecord> gigs) {
  final running = gigs.where((g) => g.status != WorkspaceStatus.done).toList();
  if (running.isEmpty) return null;
  final later = DateTime(9999);
  int rank(WorkspaceRecord a, WorkspaceRecord b) {
    if (a.atRisk != b.atRisk) return a.atRisk ? -1 : 1;
    final overdue = b.overdueTasks.compareTo(a.overdueTasks);
    if (overdue != 0) return overdue;
    return (a.nextDue ?? later).compareTo(b.nextDue ?? later);
  }

  return running.reduce((best, g) => rank(g, best) < 0 ? g : best);
}

/// Running gigs, newest first. Loads once; starting or ticking replaces the
/// changed gig without reloading.
final gigsProvider = AsyncNotifierProvider.autoDispose
    .family<GigsController, List<WorkspaceRecord>, String>(
      GigsController.new,
      retry: (_, _) => null,
    );

class GigsController extends AsyncNotifier<List<WorkspaceRecord>> {
  GigsController(this.workspaceId);
  final String workspaceId;

  GigsRepository get _repository => ref.read(gigsRepositoryProvider);

  @override
  Future<List<WorkspaceRecord>> build() async {
    // Mock gigs live in the local store, so follow its changes.
    if (!ref.watch(environmentProvider).isLive) {
      ref.watch(localWorkspacesProvider);
    }
    final gigs = await guardSession(
      ref,
      () => ref.watch(gigsRepositoryProvider).gigs(workspaceId),
    );
    return gigs
        .where((g) => g.status != WorkspaceStatus.done)
        .toList()
        .reversed
        .toList();
  }

  Future<GigOutcome> start(GigDraft draft) async {
    try {
      final gig = await guardSession(
        ref,
        () => _repository.start(workspaceId, draft),
      );
      if (ref.mounted) state = AsyncData([gig, ...?state.value]);
      return GigOutcome.saved;
    } on GigPartlySaved catch (partial) {
      // The gig exists; show it with what's left to add.
      if (ref.mounted) state = AsyncData([partial.gig, ...?state.value]);
      return GigOutcome.partial;
    } catch (_) {
      return GigOutcome.failed;
    }
  }

  /// Creates a gig from the New gig form and shows it first.
  Future<GigOutcome> create(GigPlan plan) async {
    try {
      final gig = await guardSession(
        ref,
        () => _repository.create(workspaceId, plan),
      );
      if (ref.mounted) state = AsyncData([gig, ...?state.value]);
      return GigOutcome.saved;
    } on GigPartlySaved catch (partial) {
      if (ref.mounted) state = AsyncData([partial.gig, ...?state.value]);
      return partial.planSaved ? GigOutcome.partial : GigOutcome.planMissing;
    } catch (_) {
      return GigOutcome.failed;
    }
  }

  void _replace(WorkspaceRecord gig) {
    if (!ref.mounted) return;
    state = AsyncData([
      for (final g in state.value ?? const <WorkspaceRecord>[])
        g.id == gig.id ? gig : g,
    ]);
  }

  /// Saves a gig's details and milestones. A name and named milestones
  /// are required; due dates are optional.
  Future<GigOutcome> save(WorkspaceRecord gig, GigEdit edit) async {
    final names = [for (final m in edit.milestones) m.name.trim()];
    if (edit.name.trim().isEmpty ||
        names.any((n) => n.isEmpty) ||
        names.toSet().length != names.length) {
      return GigOutcome.invalid;
    }
    try {
      _replace(
        await guardSession(ref, () => _repository.save(workspaceId, gig, edit)),
      );
      return GigOutcome.saved;
    } on GigPartlySaved catch (partial) {
      _replace(partial.gig);
      return GigOutcome.partial;
    } catch (_) {
      return GigOutcome.failed;
    }
  }

  /// Adds the milestones a partly saved gig is still missing.
  Future<GigOutcome> recover(WorkspaceRecord gig) => save(gig, (
    name: gig.title,
    description: gig.notes,
    atRisk: gig.atRisk,
    milestones: [...gigMilestones(gig), ...missingMilestones(gig)],
  ));

  Future<GigOutcome> toggleMilestone(
    WorkspaceRecord gig,
    String milestone,
  ) async {
    try {
      final updated = await guardSession(
        ref,
        () => _repository.toggleMilestone(workspaceId, gig, milestone),
      );
      if (ref.mounted) {
        state = AsyncData([
          for (final g in state.value ?? const <WorkspaceRecord>[])
            g.id == updated.id ? updated : g,
        ]);
      }
      return GigOutcome.saved;
    } on MilestoneFromTasks {
      return GigOutcome.fromTasks;
    } catch (_) {
      return GigOutcome.failed;
    }
  }
}
