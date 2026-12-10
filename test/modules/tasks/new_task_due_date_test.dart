import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/app/tms_app.dart';
import 'package:sabi_pipu_tms/modules/tasks/application/tasks_controller.dart';
import 'package:sabi_pipu_tms/modules/tasks/domain/task.dart';
import 'package:sabi_pipu_tms/modules/tasks/presentation/task_forms.dart';
import 'package:sabi_pipu_tms/router/router_config.dart';
import 'package:sabi_pipu_tms/router/tms_routes.dart';
import 'package:sabi_pipu_tms/shared/design/tms_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/english_catalog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late EnglishCatalog catalog;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    catalog = await EnglishCatalog.preload();
  });

  testWidgets(
    'New task shows a confirmed custom due date until a preset is picked',
    (tester) async {
      final container = ProviderContainer.test(
        overrides: [
          taskOptionsProvider.overrideWith(
            (ref) async => const TaskOptions(
              me: TaskPerson('fixture-user', 'Test User'),
              people: [],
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

      final localizations = MaterialLocalizations.of(
        tester.element(find.byType(NewTaskScreen)),
      );
      final pickDate = find.text('Pick a date');
      // Centre it in the list so the footer button doesn't take the tap.
      await tester.ensureVisible(pickDate);
      await tester.drag(find.byType(ListView).first, const Offset(0, -120));
      await tester.pumpAndSettle();
      await tester.tap(pickDate);
      await tester.pumpAndSettle();

      final date = DateUtils.addDaysToDate(DateTime.now(), 14);
      final dialog = find.byType(DatePickerDialog);
      await tester.tap(find.byIcon(TmsIcons.keyboard));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(of: dialog, matching: find.byType(TextField)),
        localizations.formatCompactDate(date),
      );
      await tester.tap(find.text(localizations.okButtonLabel));
      await tester.pumpAndSettle();

      final selectedDate = find.text(localizations.formatShortDate(date));
      expect(selectedDate, findsOneWidget);
      expect(pickDate, findsNothing);

      await tester.tap(selectedDate);
      await tester.pumpAndSettle();
      expect(tester.widget<DatePickerDialog>(dialog).initialDate, date);
      await tester.tap(find.text(localizations.cancelButtonLabel));
      await tester.pumpAndSettle();
      expect(selectedDate, findsOneWidget);

      await tester.tap(find.text('Today'));
      await tester.pumpAndSettle();
      expect(selectedDate, findsNothing);
      expect(pickDate, findsOneWidget);
    },
  );
}
