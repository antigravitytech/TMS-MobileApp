import 'dart:convert';
import 'dart:io';

import 'package:auto_route/auto_route.dart';
import 'package:dio/dio.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:file_picker/file_picker.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/app/tms_app.dart';
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/core/network/network_calls_repository.dart';
import 'package:sabi_pipu_tms/modules/authentication/domain/account.dart';
import 'package:sabi_pipu_tms/modules/tasks/application/tasks_controller.dart';
import 'package:sabi_pipu_tms/modules/tasks/data/tasks_repository.dart';
import 'package:sabi_pipu_tms/modules/tasks/domain/task.dart';
import 'package:sabi_pipu_tms/router/router_config.dart';
import 'package:sabi_pipu_tms/router/tms_routes.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/english_catalog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late EnglishCatalog catalog;
  late Directory directory;
  late List<PlatformFile> files;
  late _Picker picker;
  late _Transport transport;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    catalog = await EnglishCatalog.preload();
    directory = await Directory.systemTemp.createTemp('new-task-files-');
    files = [
      for (final name in ['notes.txt', 'outline.txt', 'discard.txt'])
        _LocalFile(
          name,
          await File('${directory.path}/$name').writeAsString(name),
        ),
    ];
  });
  tearDownAll(() => directory.delete(recursive: true));

  setUp(() {
    picker = _Picker()..selection = files;
    transport = _Transport();
    final previous = FilePickerPlatform.instance;
    FilePickerPlatform.instance = picker;
    addTearDown(() => FilePickerPlatform.instance = previous);
  });

  Future<AppRouter> openTask(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(430, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final container = ProviderContainer.test(
      overrides: [
        taskOptionsProvider.overrideWith(
          (ref) async =>
              const TaskOptions(me: TaskPerson('me', 'Test User'), people: []),
        ),
        tasksRepositoryProvider.overrideWithValue(
          LiveTasksRepository(
            transport,
            workspace: AccountWorkspace.fromJson({
              'id': 'fixture-workspace',
              'name': 'Fixture',
              'kind': 'business',
              'approval_status': 'approved',
            }),
          ),
        ),
      ],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: TmsApp(assetLoader: catalog),
      ),
    );
    await tester.pump();
    final router = container.read(routerConfigProvider);
    await router.replaceAll([NamedRoute(TmsRoute.newTask.name)]);
    await tester.pumpAndSettle();
    return router;
  }

  Future<void> tapAttach(WidgetTester tester) async {
    final attach = find.text('Attach files');
    await tester.scrollUntilVisible(
      attach.hitTestable(),
      140,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(attach);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'Android picks documents in place and submits the retained files',
    (tester) async {
      final router = await openTask(tester);
      await tester.enterText(find.byType(TextField).first, '  Review draft  ');
      await tapAttach(tester);
      expect(router.currentPath, TmsRoute.newTask.path);
      expect(picker.types, [FileType.any]);
      expect(transport.form, isNull);
      final remove = find.byTooltip('Remove discard.txt');
      await tester.scrollUntilVisible(
        remove.hitTestable(),
        100,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(remove);
      await tester.pumpAndSettle();
      expect(find.text('discard.txt'), findsNothing);

      picker.selection = const [];
      await tapAttach(tester);
      expect(find.text('notes.txt'), findsOneWidget);
      expect(find.text('outline.txt'), findsOneWidget);

      await tester.runAsync(() async {
        await tester.tap(find.text('Create & assign to Me'));
        for (var i = 0; i < 50 && transport.form == null; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
      });
      await tester.pumpAndSettle();
      expect(transport.path, '/task/create-task-with-files/fixture-workspace/');
      final form = transport.form!;
      expect(form.fields.single.key, 'payload');
      expect(jsonDecode(form.fields.single.value)['title'], 'Review draft');
      expect(form.files.map((entry) => (entry.key, entry.value.filename)), [
        ('files', 'notes.txt'),
        ('files', 'outline.txt'),
      ]);
      expect(find.text('Task created'), findsOneWidget);
      await tester.tap(find.text('Create another'));
      await tester.pumpAndSettle();
      expect(find.text('notes.txt'), findsNothing);
    },
    variant: TargetPlatformVariant({TargetPlatform.android}),
  );

  for (final (label, type) in [
    ('Photos', FileType.image),
    ('Files', FileType.any),
  ]) {
    testWidgets(
      'iOS lets the user choose $label before opening a picker',
      (tester) async {
        final router = await openTask(tester);
        await tapAttach(tester);
        expect(find.text('Photos'), findsOneWidget);
        expect(find.text('Files'), findsOneWidget);
        expect(picker.types, isEmpty);
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
        expect(picker.types, [type]);
        expect(router.currentPath, TmsRoute.newTask.path);
        expect(find.text('notes.txt'), findsOneWidget);
      },
      variant: TargetPlatformVariant({TargetPlatform.iOS}),
    );
  }
}

final class _LocalFile extends PlatformFile {
  _LocalFile(this.name, this.file);

  @override
  final String name;
  final File file;

  @override
  Uri get uri => file.uri;

  @override
  Future<int?> length() async => name.length;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Picker extends FilePickerPlatform {
  final types = <FileType>[];
  List<PlatformFile> selection = const [];

  @override
  Future<List<PlatformFile>> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    types.add(type);
    return selection;
  }
}

class _Transport implements NetworkCallsRepository {
  String? path;
  FormData? form;

  @override
  Future<ApiResponse<T>> post<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    bool withToken = true,
    CancelToken? cancelToken,
    bool logResponse = false,
    void Function(int, int)? onSendProgress,
    void Function(int, int)? onReceiveProgress,
    ResponseType? responseType,
  }) async {
    this.path = path;
    form = data as FormData;
    return ApiResponse<T>.success(
      <dynamic>[
            {
              'id': 'fixture-task',
              'reference': 'TK-12',
              'title': 'Review draft',
              'type': 'standalone',
              'status': 'not_started',
              'priority': 'medium',
            },
          ]
          as T,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
