import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../authentication/application/account_session.dart';
import '../data/admin_repository.dart';
import '../domain/admin.dart';

/// When my routines fall due, for the calendar.
final myRoutineDatesProvider = FutureProvider.autoDispose<List<RoutineDue>>(
  (ref) => guardSession(
    ref,
    () => ref.watch(adminRepositoryProvider).myRoutineDates(),
  ),
  retry: (_, _) => null,
);
