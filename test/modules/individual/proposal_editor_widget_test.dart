import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/modules/individual/data/proposal_documents_repository.dart';
import 'package:sabi_pipu_tms/modules/individual/domain/proposal_document.dart';
import 'package:sabi_pipu_tms/modules/individual/presentation/widgets/live_proposal_sheet.dart';
import 'package:sabi_pipu_tms/modules/workspace/domain/local_workspace.dart';
import 'package:sabi_pipu_tms/modules/workspace/domain/workspace_kind.dart';
import 'package:sabi_pipu_tms/theme/tms_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/english_catalog.dart';

void main() {
  testWidgets(
    'formats existing HTML and saves custom margins from the proposal sheet',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      late EnglishCatalog catalog;
      await tester.runAsync(() async {
        SharedPreferences.setMockInitialValues({});
        await EasyLocalization.ensureInitialized();
        catalog = await EnglishCatalog.preload();
      });
      final repository = _ProposalRepository();
      final navigator = GlobalKey<NavigatorState>();
      const proposal = WorkspaceRecord(
        id: 'p',
        title: 'Scope',
        section: WorkspaceSection.proposals,
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            proposalDocumentsRepositoryProvider.overrideWithValue(repository),
          ],
          child: EasyLocalization(
            supportedLocales: const [Locale('en')],
            fallbackLocale: const Locale('en'),
            path: 'assets/translations',
            saveLocale: false,
            assetLoader: catalog,
            child: Builder(
              builder: (context) => MaterialApp(
                navigatorKey: navigator,
                theme: TmsTheme.dark,
                locale: context.locale,
                supportedLocales: context.supportedLocales,
                localizationsDelegates: context.localizationDelegates,
                home: Scaffold(
                  body: Builder(
                    builder: (context) => TextButton(
                      onPressed: () =>
                          showLiveProposal(context, 'studio', record: proposal),
                      child: const Text('Open proposal'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open proposal'));
      await tester.pumpAndSettle();

      final editor = tester
          .widget<TextField>(find.byType(TextField))
          .controller!;
      final start = editor.text.indexOf('Delivery');
      editor.selection = TextSelection(
        baseOffset: start,
        extentOffset: start + 'Delivery'.length,
      );
      await tester.tap(find.byTooltip('Underline'));
      expect(editor.text, contains('<li><u>Delivery</u></li>'));
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();

      final margins = find.text('PDF margins (mm)');
      await tester.ensureVisible(margins);
      await tester.tap(margins);
      await tester.pumpAndSettle();
      final top = find.byWidgetPredicate(
        (widget) =>
            widget is TextField && widget.decoration?.labelText == 'Top',
      );
      await tester.enterText(top, '12.5');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apply margins'));
      await tester.pumpAndSettle();

      final preview = find.text('Preview document').last;
      await tester.ensureVisible(preview);
      await tester.tap(preview);
      await tester.pumpAndSettle();
      expect(find.text('1. Delivery', findRichText: true), findsOneWidget);
      navigator.currentState!.pop();
      await tester.pumpAndSettle();

      final save = find.text('Save');
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(
        repository.saved?.html,
        contains('<ol><li><u>Delivery</u></li></ol>'),
      );
      expect(repository.saved?.layout['margin_mm'], containsPair('top', 12.5));
    },
  );
}

class _ProposalRepository extends MockProposalDocumentsRepository {
  ProposalDocument? saved;

  @override
  Future<ProposalDocument> open(
    String workspaceId,
    WorkspaceRecord record,
  ) async => const ProposalDocument(
    html: '<h2>Schedule</h2><ol><li>Delivery</li></ol>',
    layout: {'size': 'a4', 'orientation': 'portrait', 'margins': 'normal'},
  );

  @override
  Future<ProposalDocument> save(
    String workspaceId,
    WorkspaceRecord record,
    ProposalDocument document,
  ) async {
    saved = document;
    return document;
  }
}
