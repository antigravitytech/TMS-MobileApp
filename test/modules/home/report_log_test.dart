import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/core/network/network_calls_repository.dart';
import 'package:sabi_pipu_tms/modules/authentication/application/account_session.dart';
import 'package:sabi_pipu_tms/modules/authentication/domain/account.dart';
import 'package:sabi_pipu_tms/modules/home/application/report_log.dart';
import 'package:sabi_pipu_tms/modules/home/data/live_home_repository.dart';
import 'package:sabi_pipu_tms/modules/home/presentation/widgets/report_log_sheet.dart';

import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:sabi_pipu_tms/shared/widgets/tms_button.dart';

import '../../support/english_catalog.dart';

/// Serves one routine and records the submitted log.
class _Reports extends LiveHomeRepository {
  _Reports({this.attachments = true}) : super(_NoNetwork());

  final bool attachments;
  ({String id, String date, Map<String, Object> answers})? sent;
  List<ReportFile> sentFiles = const [];
  List<String> sentIds = const [];

  @override
  Future<DashboardJson> routine(String id) async => {
    'title': 'Daily Status Update',
    'due_time': '17:00:00',
    'allow_attachments': attachments,
    'fields': [
      {
        'id': 'blockers',
        'label': 'Any blockers?',
        'field_type': 'long',
        'position': 1,
      },
      {
        'id': 'done',
        'label': 'What did you finish today?',
        'field_type': 'long',
        'required': true,
        'position': 0,
      },
      {'id': 'hours', 'label': 'Hours', 'field_type': 'number', 'position': 2},
      {'id': 'mood', 'label': 'Mood', 'field_type': 'rating', 'position': 3},
    ],
  };

  @override
  Future<void> submitReport(
    String id,
    String date,
    Map<String, Object> answers, {
    List<ReportFile> files = const [],
    List<String> fileIds = const [],
  }) async {
    sent = (id: id, date: date, answers: answers);
    sentFiles = files;
    sentIds = fileIds;
  }
}

class _NoNetwork implements NetworkCallsRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw StateError('No request expected: ${invocation.memberName}');
}

const _me = Account(
  id: 'me',
  email: 'me@example.test',
  firstName: 'Ada',
  lastName: 'Obi',
  verified: true,
);

final _workspace = AccountWorkspace.fromJson({
  'id': 'ws',
  'name': 'Acme',
  'kind': 'business',
  'approval_status': 'approved',
});

String _today() => DateTime.now().toIso8601String().split('T').first;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late EnglishCatalog catalog;
  late _Reports reports;
  late ProviderContainer c;
  late ReportLogTarget target;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    catalog = await EnglishCatalog.preload();
  });

  void start({bool attachments = true}) {
    reports = _Reports(attachments: attachments);
    c = ProviderContainer.test(
      overrides: [liveHomeRepositoryProvider.overrideWithValue(reports)],
    );
    c.read(accountSessionProvider.notifier).update(_me);
    target = (workspace: _workspace, routineId: 'r1', date: _today());
    c.listen(reportLogProvider(target), (_, _) {});
  }

  setUp(start);

  test('the form keeps the routine order, due time and attachments', () async {
    final form = await c.read(reportFormProvider('r1').future);
    expect(form.title, 'Daily Status Update');
    expect(form.dueTime, '17:00');
    expect(form.allowAttachments, isTrue);
    expect(form.fields.map((f) => f.id), ['done', 'blockers', 'hours', 'mood']);
    expect(form.fields.first.required, isTrue);
    expect(form.fields.last.type, ReportFieldType.rating);
  });

  test('a missing required answer sends nothing', () async {
    final form = await c.read(reportFormProvider('r1').future);
    final log = c.read(reportLogProvider(target).notifier);
    expect(
      await log.submit(form, NumberFormat.decimalPattern('en')),
      ReportLogResult.invalid,
    );
    expect(c.read(reportLogProvider(target)).tried, isTrue);
    expect(log.missing(form), {'done'});
    expect(reports.sent, isNull);
  });

  test('submit converts numbers and ratings and skips blanks', () async {
    final form = await c.read(reportFormProvider('r1').future);
    final log = c.read(reportLogProvider(target).notifier)
      ..setAnswer('done', '  Shipped it  ')
      ..setAnswer('blockers', '   ')
      ..setAnswer('hours', '7.5')
      ..setAnswer('mood', '4');
    expect(
      await log.submit(form, NumberFormat.decimalPattern('en')),
      ReportLogResult.sent,
    );
    expect(reports.sent?.id, 'r1');
    expect(reports.sent?.date, _today());
    expect(reports.sent?.answers, {
      'done': 'Shipped it',
      'hours': 7.5,
      'mood': 4,
    });
    expect(reports.sentFiles, isEmpty);
    expect(reports.sentIds, isEmpty);
  });

  test('the repository sends files and image ids with the log', () async {
    final transport = _Recorder();
    await LiveHomeRepository(transport).submitReport(
      'r1',
      '2026-12-01',
      {'done': 'Shipped'},
      files: [(name: 'a.pdf', url: 'https://x/a', id: null)],
      fileIds: ['img-1'],
    );
    expect(transport.path, '/routine/submit-log/r1/');
    expect(transport.data, {
      'occurrence_date': '2026-12-01',
      'answers': {'done': 'Shipped'},
      'files': [
        {'name': 'a.pdf', 'url': 'https://x/a'},
      ],
      'file_ids': ['img-1'],
    });
  });

  group('sheet', () {
    Future<void> open(WidgetTester tester, {bool attachments = true}) async {
      start(attachments: attachments);
      tester.view
        ..physicalSize = const Size(1200, 2600)
        ..devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: EasyLocalization(
            supportedLocales: const [Locale('en')],
            path: 'assets/translations',
            assetLoader: catalog,
            child: Builder(
              builder: (context) => MaterialApp(
                locale: context.locale,
                localizationsDelegates: context.localizationDelegates,
                supportedLocales: context.supportedLocales,
                home: Scaffold(
                  body: Builder(
                    builder: (context) => TextButton(
                      onPressed: () => showReportLogSheet(context, target),
                      child: const Text('open'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    testWidgets('shows the routine, its questions and the actions', (
      tester,
    ) async {
      await open(tester);
      expect(find.text('Daily Status Update'), findsOneWidget);
      expect(find.textContaining('Today · due'), findsOneWidget);
      expect(find.text('Image'), findsNWidgets(2));
      expect(find.text('Attach files (optional)'), findsOneWidget);
      expect(find.text('Submit report'), findsOneWidget);
      expect(find.bySemanticsLabel('4 of 5'), findsOneWidget);
    });

    testWidgets('attachments are hidden when the routine disallows them', (
      tester,
    ) async {
      await open(tester, attachments: false);
      expect(find.text('Attach files (optional)'), findsNothing);
    });

    testWidgets('a required answer is asked for, then the report is sent', (
      tester,
    ) async {
      await open(tester);
      await tester.tap(find.byType(TmsButton));
      await tester.pumpAndSettle();
      expect(find.text('This one is required.'), findsOneWidget);
      expect(reports.sent, isNull);

      await tester.enterText(find.byType(TextFormField).first, 'Shipped');
      await tester.tap(find.bySemanticsLabel('5 of 5'));
      await tester.pump();
      await tester.tap(find.byType(TmsButton));
      await tester.pumpAndSettle();
      expect(reports.sent?.answers, {'done': 'Shipped', 'mood': 5});
      expect(find.text('Daily Status Update'), findsNothing);
    });
  });
}

class _Recorder implements NetworkCallsRepository {
  String? path;
  Object? data;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #post) {
      path = invocation.positionalArguments.single as String;
      data = invocation.namedArguments[#data];
      return Future.value(ApiResponse<Object?>.success(<String, dynamic>{}));
    }
    return super.noSuchMethod(invocation);
  }
}
