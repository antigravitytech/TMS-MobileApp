import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sabi_pipu_tms/app/tms_app.dart';
import 'package:sabi_pipu_tms/core/network/network_calls_repository.dart';
import 'package:sabi_pipu_tms/modules/projects/application/project_detail_controller.dart';
import 'package:sabi_pipu_tms/modules/projects/domain/project_detail.dart';
import 'package:sabi_pipu_tms/router/router_config.dart';
import 'package:sabi_pipu_tms/router/tms_routes.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/english_catalog.dart';

/// The whole app over the preview's data. Any network call fails the test.
class ProjectApp {
  ProjectApp._(this.tester, this.container);
  final WidgetTester tester;
  final ProviderContainer container;

  static late EnglishCatalog _catalog;
  static Future<void> prepare() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    _catalog = await EnglishCatalog.preload();
  }

  /// Opens [route] on a narrow phone, tall enough to build a whole page.
  static Future<ProjectApp> open(
    WidgetTester tester,
    TmsRoute route, {
    double height = 5000,
    void Function(ProviderContainer c)? before,
  }) async {
    await tester.binding.setSurfaceSize(Size(360, height));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    SharedPreferences.setMockInitialValues({});
    final container = ProviderContainer.test(
      overrides: [
        networkCallsRepositoryProvider.overrideWith(
          (_) => fail('The preview contacted the network'),
        ),
      ],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: TmsApp(assetLoader: _catalog),
      ),
    );
    await tester.pump();
    before?.call(container);
    final router = container.read(routerConfigProvider);
    await router.replaceAll([NamedRoute(TmsRoute.projects.name)]);
    if (route != TmsRoute.projects) {
      unawaited(router.push(NamedRoute(route.name)));
    }
    final app = ProjectApp._(tester, container);
    await app.settle();
    return app;
  }

  static Future<ProjectApp> project(
    WidgetTester tester,
    String id, {
    double height = 5000,
    String? deliverable,
  }) => open(
    tester,
    TmsRoute.project,
    height: height,
    before: (c) => c
        .read(openedProjectProvider.notifier)
        .open(id, id, deliverable: deliverable),
  );

  ProjectDetail detail(String id) =>
      container.read(projectDetailProvider(id)).requireValue;

  /// Lets the page finish, then checks it: nothing thrown or overflowing,
  /// and no catalog key shown in place of its text.
  Future<void> settle([String? where]) async {
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: where);
    final key = RegExp(r'^(project|projects|common|workspaces)(\.\w+)+$');
    final raw = [
      for (final t in tester.widgetList<Text>(find.byType(Text)))
        if (t.data ?? t.textSpan?.toPlainText() ?? '' case final text
            when key.hasMatch(text) || text.contains(RegExp(r'\{\w*\}')))
          text,
    ];
    expect(raw, isEmpty, reason: where);
  }

  Future<void> tap(Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await settle('after tapping $finder');
  }

  Future<void> tapText(String text) => tap(find.text(text).last);

  Future<void> type(String label, String text) async {
    final field = find.descendant(
      of: find
          .ancestor(of: find.text(label), matching: find.byType(Column))
          .first,
      matching: find.byType(EditableText),
    );
    await tester.enterText(field.first, text);
    await settle('after typing $text');
  }

  /// Closes whatever a tap opened, until [page] can be used again.
  Future<void> closeSheets(Finder page) async {
    for (var i = 0; i < 4; i++) {
      if (page.hitTestable().evaluate().isNotEmpty) return;
      await tester.binding.handlePopRoute();
      await settle('after closing');
    }
    expect(page.hitTestable(), findsWidgets);
  }

  /// Runs out toasts and the draft's save timer.
  Future<void> finish() async {
    await tester.pump(const Duration(seconds: 12));
    await tester.pumpAndSettle();
  }
}
