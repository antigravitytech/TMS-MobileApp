import 'dart:io';

import 'package:auto_route/auto_route.dart';
import 'package:dio/dio.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/app/tms_app.dart';
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/core/network/network_calls_repository.dart';
import 'package:sabi_pipu_tms/modules/tasks/application/tasks_controller.dart';
import 'package:sabi_pipu_tms/modules/tasks/data/tasks_repository.dart';
import 'package:sabi_pipu_tms/router/router_config.dart';
import 'package:sabi_pipu_tms/router/tms_routes.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/english_catalog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late EnglishCatalog catalog;
  late Directory directory;
  late File document;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    catalog = await EnglishCatalog.preload();
    directory = await Directory.systemTemp.createTemp('task-attachment-');
    document = await File(
      '${directory.path}/review-notes.txt',
    ).writeAsString('Synthetic review notes');
  });
  tearDownAll(() => directory.delete(recursive: true));

  testWidgets('Task Files picks and uploads in place, with the real reviewer', (
    tester,
  ) async {
    final transport = _TaskTransport();
    final picker = _FixturePicker(document);
    final previousPicker = FilePickerPlatform.instance;
    FilePickerPlatform.instance = picker;
    addTearDown(() => FilePickerPlatform.instance = previousPicker);
    final container = ProviderContainer.test(
      overrides: [
        tasksRepositoryProvider.overrideWithValue(
          LiveTasksRepository(transport),
        ),
      ],
    );
    container
        .read(openedTaskProvider.notifier)
        .open(
          taskItemFromJson({
            'id': 'fixture-task',
            'reference': 'TK-12',
            'title': 'Review the rollout',
            'status': 'in_progress',
            'priority': 'medium',
            'type': 'standalone',
            'assigner': {'id': 'assigner', 'first_name': 'Dana'},
            'approver': {'id': 'approver', 'first_name': 'Ari'},
            'permissions': {'can_submit': true, 'can_upload': true},
          }),
        );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: TmsApp(assetLoader: catalog),
      ),
    );
    await tester.pump();
    final router = container.read(routerConfigProvider);
    await router.replaceAll([NamedRoute(TmsRoute.task.name)]);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Submit for review'));
    await tester.pumpAndSettle();
    expect(
      find.text('Ari will be asked to approve or return it.'),
      findsOneWidget,
    );
    expect(find.text('Note for Ari'), findsOneWidget);
    expect(find.text('Attach a file'), findsNothing);
    await router.maybePop();
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Files'));
    await tester.tap(find.text('Files'));
    await tester.pumpAndSettle();
    final attach = find.text('Attach a file');
    // Centre it so the submit toast at the bottom doesn't cover it.
    await Scrollable.ensureVisible(tester.element(attach), alignment: .5);
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(attach);
      for (var i = 0; i < 50 && transport.filename == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    });
    await tester.pumpAndSettle();

    expect(picker.calls, 1);
    expect(transport.filename, 'review-notes.txt');
    expect(router.currentPath, TmsRoute.task.path);
    expect(find.text('review-notes.txt'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class _FixturePicker extends FilePickerPlatform {
  _FixturePicker(this.file);
  final File file;
  int calls = 0;

  @override
  Future<PlatformFile?> pickFile({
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
    calls++;
    return _FixtureFile(file);
  }
}

final class _FixtureFile extends PlatformFile {
  _FixtureFile(this.file);
  final File file;

  @override
  String get name => 'review-notes.txt';

  @override
  Uri get uri => file.uri;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _TaskTransport implements NetworkCallsRepository {
  String? filename;

  @override
  Future<ApiResponse<T>> get<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    bool withToken = true,
    CancelToken? cancelToken,
    bool logResponse = false,
    void Function(int, int)? onReceiveProgress,
  }) async {
    final rows = switch (path) {
      '/task/list-activity/fixture-task/' => [
        {'kind': 'started', 'created_at': '2026-11-28T11:00:00Z'},
        {'kind': 'created', 'created_at': '2026-11-28T10:00:00Z'},
      ],
      '/task/list-attachments/fixture-task/' => [
        if (filename != null) {'file_name': filename, 'file_size': 22},
      ],
      _ => throw StateError('Unexpected task request'),
    };
    return ApiResponse<T>.success(<String, dynamic>{'items': rows} as T);
  }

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
    if (path != '/task/upload-attachment/fixture-task/' || !withToken) {
      throw StateError('Unexpected attachment request');
    }
    final field = (data as FormData).files.single;
    if (field.key != 'file') throw StateError('Unexpected multipart field');
    filename = field.value.filename;
    return ApiResponse<T>.success(<String, dynamic>{} as T);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
