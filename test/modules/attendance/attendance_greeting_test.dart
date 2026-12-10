import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sabi_pipu_tms/app/tms_app.dart';
import 'package:sabi_pipu_tms/core/config/environment.dart';
import 'package:sabi_pipu_tms/core/network/network_calls_repository.dart';
import 'package:sabi_pipu_tms/modules/admin/application/admin_controller.dart';
import 'package:sabi_pipu_tms/modules/attendance/data/attendance_repository.dart';
import 'package:sabi_pipu_tms/modules/attendance/domain/attendance.dart';
import 'package:sabi_pipu_tms/modules/authentication/application/account_session.dart';
import 'package:sabi_pipu_tms/modules/authentication/application/current_name.dart';
import 'package:sabi_pipu_tms/modules/authentication/domain/account.dart';
import 'package:sabi_pipu_tms/modules/home/application/live_home.dart';
import 'package:sabi_pipu_tms/modules/workspace/application/active_workspace_kind.dart';
import 'package:sabi_pipu_tms/modules/workspace/domain/workspace_kind.dart';
import 'package:sabi_pipu_tms/router/router_config.dart';
import 'package:sabi_pipu_tms/router/tms_routes.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/english_catalog.dart';

const _account = Account(
  id: 'me',
  email: 'me@example.test',
  firstName: 'Ari',
  lastName: 'Lee',
  verified: true,
);

final _live = environmentProvider.overrideWithValue(
  const AppEnvironment(source: DataSource.live),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late EnglishCatalog catalog;
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    catalog = await EnglishCatalog.preload();
  });

  group('current name', () {
    test('live mode uses the signed-in account', () {
      final c = ProviderContainer.test(overrides: [_live]);
      c.read(accountSessionProvider.notifier).update(_account);
      final name = c.read(currentNameProvider);
      expect((name.first, name.full), ('Ari', 'Ari Lee'));
    });

    test('live mode never falls back to the preview person', () {
      final c = ProviderContainer.test(overrides: [_live]);
      expect(c.read(currentNameProvider).full, isEmpty);
    });

    test('mock mode uses the preview person', () {
      final c = ProviderContainer.test();
      expect(c.read(currentNameProvider).full, 'Chioma Okafor');
    });
  });

  testWidgets('live attendance greets the signed-in person', (tester) async {
    await tester.binding.setSurfaceSize(const Size(430, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final container = ProviderContainer.test(
      overrides: [
        _live,
        networkCallsRepositoryProvider.overrideWith(
          (_) => throw StateError('No network in this test'),
        ),
        attendanceRepositoryProvider.overrideWithValue(_Attendance()),
        activeLiveWorkspaceProvider.overrideWithValue(
          AccountWorkspace.fromJson({
            'id': 'ws',
            'name': 'Acme',
            'kind': 'business',
            'approval_status': 'approved',
          }),
        ),
        activeWorkspaceKindProvider.overrideWithValue(WorkspaceKind.business),
        canManageWorkspaceProvider.overrideWithValue(false),
      ],
    );
    container.read(accountSessionProvider.notifier).update(_account);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: TmsApp(assetLoader: catalog),
      ),
    );
    await tester.pump();
    container.read(routerConfigProvider).replaceAll([
      NamedRoute(TmsRoute.attendance.name),
    ]).ignore();
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }

    expect(find.textContaining(RegExp(r'^Good \w+, Ari$')), findsOneWidget);
    expect(find.textContaining('Chioma'), findsNothing);
    expect(find.text('•  Main gate'), findsOneWidget);
  });
}

class _Attendance implements AttendanceRepository {
  final _today = AttendanceToday(
    date: DateTime.now(),
    status: DayStatus.notClockedIn,
    enabled: true,
    place: 'Main gate',
  );

  @override
  Future<AttendanceToday> today() async => _today;

  @override
  Future<AttendanceStats> month() async => const AttendanceStats(
    early: 0,
    onTime: 0,
    late: 0,
    absent: 0,
    punctuality: 0,
    minutesWorked: 0,
    days: [],
  );

  @override
  Future<List<AttendanceRecord>> history() async => const [];

  @override
  Future<List<BoardEntry>> board() async => const [];

  @override
  Future<Weather?> weather(AttendanceToday today) async => null;

  @override
  Future<AttendanceToday> clockIn() async => _today;

  @override
  Future<AttendanceToday> clockOut() async => _today;
}
