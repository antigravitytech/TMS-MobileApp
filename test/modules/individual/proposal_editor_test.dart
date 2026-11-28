import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:sabi_pipu_tms/core/config/environment.dart';
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/core/network/network_calls_repository.dart';
import 'package:sabi_pipu_tms/modules/authentication/domain/account.dart';
import 'package:sabi_pipu_tms/modules/files/domain/file_item.dart';
import 'package:sabi_pipu_tms/modules/home/application/live_home.dart';
import 'package:sabi_pipu_tms/modules/individual/application/proposal_document_controller.dart';
import 'package:sabi_pipu_tms/modules/individual/domain/proposal_attachment.dart';
import 'package:sabi_pipu_tms/modules/individual/domain/proposal_document.dart';
import 'package:sabi_pipu_tms/modules/individual/domain/proposal_page_layout.dart';
import 'package:sabi_pipu_tms/modules/individual/presentation/widgets/proposal_rendering.dart';
import 'package:sabi_pipu_tms/modules/workspace/domain/local_workspace.dart';
import 'package:sabi_pipu_tms/modules/workspace/domain/workspace_kind.dart';

const _imageId = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
const _imageUrl = 'https://api.example.test/file/view/$_imageId/';
const _record = WorkspaceRecord(
  id: 'proposal',
  title: 'Scope',
  section: WorkspaceSection.proposals,
);
const _pdf = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';
const _layout = {
  'size': 'letter',
  'orientation': 'landscape',
  'margins': 'normal',
};
const _margins = ProposalMargins({
  ProposalEdge.top: 10,
  ProposalEdge.right: 15,
  ProposalEdge.bottom: 25,
  ProposalEdge.left: 30,
});

void main() {
  final provider = proposalDocumentControllerProvider(('studio', _record));
  late _Transport transport;
  late ProviderContainer container;
  late Future<PickedFile?> Function() pick;

  setUp(() {
    transport = _Transport();
    pick = () async => null;
    container = ProviderContainer.test(
      overrides: [
        environmentProvider.overrideWithValue(
          const AppEnvironment(source: DataSource.live),
        ),
        networkCallsRepositoryProvider.overrideWithValue(transport),
        activeLiveWorkspaceProvider.overrideWithValue(
          AccountWorkspace.fromJson({
            'id': 'studio',
            'kind': 'individual',
            'name': 'Studio',
            'approval_status': 'approved',
          }),
        ),
        proposalImagePickerProvider.overrideWithValue(() => pick()),
      ],
    );
    container.listen(provider, (_, _) {});
  });

  test(
    'updates rich HTML, margins and attachments together and restores them on reopen',
    () async {
      await container.read(provider.future);
      final controller = container.read(provider.notifier);
      const rich =
          '<h1 style="text-align:center">Scope</h1><ol><li><u>Design</u></li></ol>';
      controller.editHtml(rich);
      controller.setMargins(_margins);

      final choices = proposalWorkspaceFilesProvider;
      container.listen(choices, (_, _) {});
      final workspaceFile = (await container.read(choices.future)).single;
      controller.attachWorkspaceFile(workspaceFile);

      final temp = await Directory.systemTemp.createTemp('proposal-image-');
      addTearDown(() => temp.delete(recursive: true));
      final image = await File(
        '${temp.path}/plan.png',
      ).writeAsBytes([137, 80, 78, 71]);
      pick = () async => (name: 'plan.png', path: image.path, size: 4);
      await controller.uploadImage();

      await controller.save(_record);
      expect(transport.reads, [
        '/home/get-proposal/studio/proposal/',
        '/file/list-files/studio/',
        '/file/upload-policy/',
      ]);
      expect(transport.uploaded, ['plan.png']);
      final saved = transport.saved!;
      expect(saved['html'], startsWith(rich));
      expect(saved['html'], contains('href="$_imageUrl"'));
      expect(saved['file_ids'], ['original-id', _pdf, _imageId]);
      expect(saved['layout'], {
        ..._layout,
        'margin_mm': {'top': 10.0, 'right': 15.0, 'bottom': 25.0, 'left': 30.0},
      });

      final reopened = await container.refresh(provider.future);
      expect(reopened.content.html, rich);
      expect(reopened.content.attachments.map((file) => file.name), [
        null,
        'Brief.pdf',
        'plan.png',
      ]);
      expect(
        ProposalMargins.fromLayout(reopened.layout)?.values,
        _margins.values,
      );
      final actions = container.read(provider.notifier);
      actions.removeAttachment(_pdf);
      await actions.save(_record);
      expect(transport.saved?['file_ids'], ['original-id', _imageId]);
    },
  );

  test(
    'rejects unsupported image, unsafe HTML and oversized margins before writes',
    () async {
      await container.read(provider.future);
      final editor = container.read(provider.notifier);
      pick = () async => (name: 'brief.pdf', path: '/unused', size: 1);
      await expectLater(
        editor.uploadImage(),
        throwsA(ProposalEditError.unsupportedImage),
      );
      pick = () async => (name: 'plan.png', path: '/unused', size: 2048);
      await expectLater(
        editor.uploadImage(),
        throwsA(ProposalEditError.imageTooLarge),
      );
      expect(
        transport.reads.where((path) => path == '/file/upload-policy/'),
        hasLength(1),
      );
      expect(transport.uploaded, isEmpty);
      expect(
        () => editor.setMargins(
          const ProposalMargins({
            ProposalEdge.top: 1000,
            ProposalEdge.right: 1000,
            ProposalEdge.bottom: 1000,
            ProposalEdge.left: 1000,
          }),
        ),
        throwsA(ProposalEditError.invalidMargins),
      );
      editor.editHtml('<a href="java&#9;script:alert(1)">Scope</a>');
      await expectLater(
        editor.save(_record),
        throwsA(ProposalEditError.unsafeHtml),
      );
      expect(transport.saved, isNull);
    },
  );

  test(
    'managed attachments preserve full HTML and recover inline image IDs',
    () {
      const html =
          '<!DOCTYPE html><html><head><style>p {color: red}</style></head>'
          '<body><p>Scope</p><img src="$_imageUrl" alt="Draft"></body></html>';
      final saved = proposalHtmlWithAttachments(html, const [
        ProposalAttachment(_pdf, name: 'Brief & notes.pdf'),
      ]);
      final split = splitProposalContent(
        ProposalDocument(html: saved, layout: _layout),
      );
      expect(split.html, html);
      expect(
        split.attachments.map((attachment) => (attachment.id, attachment.name)),
        [(_pdf, 'Brief & notes.pdf'), (_imageId, null)],
      );
    },
  );

  test(
    'rich PDF content spans pages and uses all four custom margins',
    () async {
      final format = proposalPageFormat(_margins.applyTo(_layout));
      expect(format.width, PdfPageFormat.letter.landscape.width);
      expect(format.height, PdfPageFormat.letter.landscape.height);
      expect(
        [
          format.marginTop,
          format.marginRight,
          format.marginBottom,
          format.marginLeft,
        ],
        [
          for (final value in [10, 15, 25, 30]) value * PdfPageFormat.mm,
        ],
      );

      final blocks = proposalBlocks(
        '<h2 style="text-align:center">Scope</h2>'
        '<ol><li><em>Design</em></li><li><strong>Delivery</strong></li></ol>'
        '<p>${'Detailed proposal text ' * 800}</p>',
      );
      expect(blocks, hasLength(4));
      final first = blocks.first.pdf as pw.RichText;
      expect(first.textAlign, pw.TextAlign.center);
      final list = blocks[1].pdf as pw.RichText;
      expect(list.text.toPlainText(), '1. Design');
      final pdf = pw.Document(compress: false)
        ..addPage(
          pw.MultiPage(
            pageFormat: format,
            build: (_) => [for (final block in blocks) block.pdf],
          ),
        );
      final output = String.fromCharCodes(await pdf.save());
      expect(output, startsWith('%PDF'));
      expect(RegExp(r'/Type/Page\b').allMatches(output).length, greaterThan(1));
    },
  );
}

class _Transport implements NetworkCallsRepository {
  final reads = <String>[];
  final uploaded = <String>[];
  Map<String, Object?>? saved;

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
    reads.add(path);
    final body = switch (path) {
      '/home/get-proposal/studio/proposal/' => {
        'html': saved?['html'] ?? '<p>Old draft</p>',
        'layout': saved?['layout'] ?? _layout,
        // Simulates a legacy GET that omits IDs for new HTML attachments.
        'file_ids': ['original-id'],
      },
      '/file/list-files/studio/' => {
        'items': [
          {
            'id': _pdf,
            'file_name': 'Brief.pdf',
            'kind': 'pdf',
            'created_at': '2026-11-27T09:00:00Z',
          },
        ],
      },
      '/file/upload-policy/' => {
        'max_file_size_bytes': 1024,
        'allowed_extensions': ['png'],
      },
      _ => fail('Unexpected GET $path'),
    };
    return ApiResponse<T>.success(body as T);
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
    expect(path, '/file/upload/studio/');
    final file = (data as FormData).files.single;
    expect(file.key, 'file');
    expect(file.value.contentType.toString(), 'image/png');
    uploaded.add(file.value.filename!);
    return ApiResponse<T>.success(
      {'file_id': _imageId, 'file_name': 'plan.png', 'url': _imageUrl} as T,
    );
  }

  @override
  Future<ApiResponse<T>> put<T>(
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
    expect(path, '/home/save-proposal/studio/proposal/');
    saved = data as Map<String, Object?>;
    return ApiResponse<T>.success(saved as T);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
