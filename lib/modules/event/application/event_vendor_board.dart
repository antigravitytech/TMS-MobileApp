import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_response.dart';
import '../../authentication/application/account_session.dart';
import '../../authentication/domain/account.dart';
import '../../home/application/live_home.dart';
import '../../workspace/domain/local_workspace.dart';
import '../../workspace/domain/workspace_amount.dart';
import '../../workspace/domain/workspace_kind.dart';
import '../data/event_repository.dart';

const eventVendorCategories = [
  'venue',
  'catering',
  'decor',
  'photo',
  'music',
  'mc',
  'cake',
  'attire',
  'beauty',
  'transport',
  'security',
  'other',
];
const eventVendorStatuses = [
  'enquiry',
  'quoted',
  'booked',
  'paid',
  'cancelled',
];

enum EventVendorError implements Exception {
  name,
  quote,
  time,
  rating,
  option,
  payment,
  changed,
}

typedef EventVendorDraft = ({
  String name,
  String category,
  String status,
  String contact,
  String phone,
  String email,
  String quote,
  DateTime? due,
  String arrival,
  String notes,
  String rating,
});

typedef EventVendorState = ({EventVendorSnapshot snapshot, bool saving});

final eventVendorBoardProvider = AsyncNotifierProvider.autoDispose
    .family<EventVendorBoard, EventVendorState, String>(
      EventVendorBoard.new,
      retry: (_, _) => null,
    );

class EventVendorBoard extends AsyncNotifier<EventVendorState> {
  EventVendorBoard(this.workspaceId);

  final String workspaceId;

  @override
  Future<EventVendorState> build() async {
    ref.watch(accountSessionProvider.select((account) => account?.id));
    final repo = ref.watch(eventRepositoryProvider);
    final snapshot = await guardSession(
      ref,
      () => repo.loadVendors(workspaceId),
    );
    return (snapshot: snapshot, saving: false);
  }

  Future<void> save(EventVendorDraft draft, {WorkspaceRecord? original}) async {
    final name = draft.name.trim();
    if (name.isEmpty) throw EventVendorError.name;
    if (!eventVendorCategories.contains(draft.category) ||
        !eventVendorStatuses.contains(draft.status)) {
      throw EventVendorError.option;
    }
    final quote = draft.quote.trim().isEmpty ? null : _amount(draft.quote);
    if (draft.quote.trim().isNotEmpty && quote == null) {
      throw EventVendorError.quote;
    }
    final time = draft.arrival.trim();
    if (time.isNotEmpty &&
        !RegExp(r'^([01]\d|2[0-3]):[0-5]\d(?::[0-5]\d)?$').hasMatch(time)) {
      throw EventVendorError.time;
    }
    final rating = int.tryParse(draft.rating.trim());
    if (draft.rating.trim().isNotEmpty &&
        (rating == null || rating < 1 || rating > 5)) {
      throw EventVendorError.rating;
    }
    await _write((repo, latest) {
      if (original != null) {
        final vendor = _current(latest, original);
        if (!mapEquals(vendor.fields, original.fields) ||
            vendor.notes != original.notes ||
            vendor.date != original.date) {
          throw EventVendorError.changed;
        }
      }
      return repo.saveVendor(workspaceId, {
        'id': original?.id,
        'name': name,
        'category': draft.category,
        'status': draft.status,
        'contact_name': _optional(draft.contact),
        'phone': _optional(draft.phone),
        'email': _optional(draft.email),
        'quote': quote == null ? 0 : _naira(quote),
        'next_due': draft.due?.toIso8601String().split('T').first,
        'arrival_time': _optional(time),
        'notes': _optional(draft.notes),
        'rating': rating ?? 0,
      });
    });
  }

  Future<int> pay(WorkspaceRecord original, String amount, String note) async {
    final kobo = _amount(amount);
    if (kobo == null || kobo <= 0) throw EventVendorError.payment;
    await _write((repo, latest) {
      final vendor = _current(latest, original);
      if (kobo > vendor.outstanding || vendor.fields['stage'] == 'cancelled') {
        throw EventVendorError.payment;
      }
      final comment = _optional(note);
      return repo.vendorAction(workspaceId, vendor.id, 'pay', {
        'amount': _naira(kobo),
        'note': ?comment,
      });
    });
    return kobo;
  }

  Future<void> remove(WorkspaceRecord original) => _write((repo, latest) {
    final vendor = _current(latest, original);
    return repo.vendorAction(workspaceId, vendor.id, 'delete');
  });

  WorkspaceRecord _current(
    EventVendorSnapshot snapshot,
    WorkspaceRecord quote,
  ) {
    final vendor = snapshot.workspace
        .items(WorkspaceSection.vendors)
        .where((item) => item.id == quote.id)
        .firstOrNull;
    if (vendor == null ||
        vendor.title != quote.title ||
        vendor.amount != quote.amount ||
        vendor.paid != quote.paid ||
        vendor.fields['stage'] != quote.fields['stage']) {
      throw EventVendorError.changed;
    }
    return vendor;
  }

  Future<void> _write(
    Future<EventVendorSnapshot> Function(EventRepository, EventVendorSnapshot)
    action,
  ) async {
    final current = state.asData?.value;
    if (current == null || state.isLoading || current.saving) {
      throw const AccountFailure(NetworkFailureType.conflict);
    }
    final active = ref.read(activeLiveWorkspaceProvider);
    if (active == null ||
        active.id != workspaceId ||
        active.subtype != 'event') {
      throw const AccountFailure(NetworkFailureType.forbidden);
    }
    final repo = ref.read(eventRepositoryProvider);
    final keepAlive = ref.keepAlive();
    state = AsyncData((snapshot: current.snapshot, saving: true));
    bool stillActive() =>
        ref.mounted && ref.read(activeLiveWorkspaceProvider) == active;
    try {
      final latest = await guardSession(
        ref,
        () => repo.loadVendors(workspaceId),
      );
      if (!stillActive()) {
        throw const AccountFailure(NetworkFailureType.forbidden);
      }
      final result = await guardSession(ref, () => action(repo, latest));
      if (stillActive()) {
        state = AsyncData((snapshot: result, saving: false));
        ref.invalidate(liveHomeProvider(active));
      }
    } on Exception {
      if (stillActive()) {
        ref.invalidate(liveHomeProvider(active));
        final reloaded = await AsyncValue.guard(
          () => guardSession(ref, () => repo.loadVendors(workspaceId)),
        );
        if (stillActive()) {
          state = reloaded.whenData(
            (snapshot) => (snapshot: snapshot, saving: false),
          );
        }
      }
      rethrow;
    } finally {
      if (stillActive() && state.value?.saving == true) {
        state = AsyncData(current);
      }
      keepAlive.close();
    }
  }
}

String? _optional(String value) => value.trim().isEmpty ? null : value.trim();
int? _amount(String value) {
  final text = value.replaceAll('₦', '').trim();
  final grouped = RegExp(r'^\d{1,3}(,\d{3})+(\.\d{1,2})?$').hasMatch(text);
  return parseWorkspaceAmount(grouped ? text.replaceAll(',', '') : text);
}

num _naira(int kobo) => kobo % 100 == 0 ? kobo ~/ 100 : kobo / 100;
