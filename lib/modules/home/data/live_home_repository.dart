import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mime/mime.dart';

import '../../../core/network/api_response.dart';
import '../../../core/network/network_calls_repository.dart';
import '../../authentication/domain/account.dart';
import 'live_dashboard_data.dart';

export 'live_dashboard_data.dart';

final liveHomeRepositoryProvider = Provider<LiveHomeRepository>(
  (ref) => LiveHomeRepository(ref.watch(networkCallsRepositoryProvider)),
);

class LiveHomeRepository {
  const LiveHomeRepository(this._network);

  final NetworkCallsRepository _network;

  Future<LiveHomeData> load(AccountWorkspace workspace) async {
    final id = Uri.encodeComponent(workspace.id);
    final requests = <String, (String, Map<String, dynamic>?)>{
      'workspace': ('/workspace/get-workspace/$id/', null),
      'context': ('/people/my-context/$id/', null),
      'team': ('/routine/list-summaries/$id/', {'days': 1}),
      if (workspace.kind == 'business') ...{
        'summary': ('/task/get-summary/$id/', null),
        'due': ('/task/list-tasks/$id/', _tasks('today')),
        'upcoming': ('/task/list-tasks/$id/', _tasks('week')),
        'review': (
          '/task/list-approvals/$id/',
          {'sort': 'oldest', 'page_size': 10},
        ),
        'birthdays': ('/birthday/get-feed/$id/', null),
        'routines': ('/routine/list-my-routines/$id/', null),
        'chat': ('/chat/get-unread-summary/$id/', null),
      } else ...{
        if (workspace.subtype != 'church' && workspace.subtype != 'event')
          'space': ('/home/get-space/$id/', null),
        if (workspace.kind == 'family') ...{
          'family': ('/home/get-family/$id/', null),
          'school': ('/school/list-items/$id/', null),
        },
        // The Poll page uses `/poll/`; the overview shows its newest poll.
        if (workspace.kind == 'family' ||
            workspace.subtype == 'alumni' ||
            workspace.subtype == 'estate' ||
            workspace.subtype == 'committee')
          'polls': ('/poll/list-polls/$id/', {'page_size': 10}),
        if (workspace.kind == 'individual') ...{
          'projects': ('/project/list-projects/$id/', {'page_size': 10}),
          'tasks': ('/task/list-tasks/$id/', _tasks('week')),
        },
        if (workspace.subtype == 'church')
          'church': ('/church/get-church/$id/', null),
        if (workspace.subtype == 'event') ...{
          'event': ('/event/get-event/$id/', null),
          'guests': ('/event/list-guests/$id/', null),
          'vendors': ('/event/list-vendors/$id/', null),
          'programme': ('/event/list-programme/$id/', null),
        },
      },
    };
    final responses = await Future.wait([
      for (final request in requests.entries)
        _network
            .get<Object?>(
              request.value.$1,
              withToken: true,
              queryParameters: request.value.$2,
            )
            .then((result) => (request.key, result)),
    ]);
    requireAuthorizedResponses(responses.map((entry) => entry.$2));
    final payloads = <String, Object?>{};
    final failed = <String>{};
    for (final (key, response) in responses) {
      if (response.statusCode == 403 &&
          (key == 'workspace' || key == 'context')) {
        accountPayload(response);
      }
      if (response.hasData) {
        payloads[key] = response.data;
      } else {
        failed.add(key);
      }
    }
    if (payloads.isEmpty) accountPayload(responses.first.$2);
    return LiveHomeData(workspace, payloads, failed);
  }

  Map<String, dynamic> _tasks(String due) => {
    'scope': 'mine',
    'due': due,
    'sort_by': 'due',
    'sort_dir': 'asc',
    'page_size': 10,
  };

  Future<DashboardJson> routine(String id) async => accountPayload(
    await _network.get<DashboardJson>(
      '/routine/get-routine/${Uri.encodeComponent(id)}/',
      withToken: true,
    ),
  );

  /// Submits one occurrence. [files] come from [uploadAttachment]; [fileIds]
  /// bind images placed in the answers, as the web client sends them.
  Future<void> submitReport(
    String id,
    String date,
    Map<String, Object> answers, {
    List<ReportFile> files = const [],
    List<String> fileIds = const [],
  }) async {
    accountPayload(
      await _network.post<Object?>(
        '/routine/submit-log/${Uri.encodeComponent(id)}/',
        data: {
          'occurrence_date': date,
          'answers': answers,
          if (files.isNotEmpty)
            'files': [
              for (final file in files) {'name': file.name, 'url': file.url},
            ],
          if (fileIds.isNotEmpty) 'file_ids': fileIds,
        },
        withToken: true,
      ),
    );
  }

  /// Uploads report evidence for a routine that allows attachments.
  Future<ReportFile> uploadAttachment(String routineId, PlatformFile file) {
    final path = file.path;
    if (path == null) throw const AccountFailure(NetworkFailureType.unknown);
    return _upload(
      '/routine/upload-attachment/${Uri.encodeComponent(routineId)}/',
      MultipartFile.fromFile(
        path,
        filename: file.name,
        contentType: _type(lookupMimeType(file.name)),
      ),
      id: null,
    );
  }

  /// Uploads an image to place in an answer as `![alt](url)`.
  Future<ReportFile> uploadImage(String workspaceId, Uint8List bytes) {
    final mime = lookupMimeType('', headerBytes: bytes) ?? 'image/jpeg';
    return _upload(
      '/file/upload/${Uri.encodeComponent(workspaceId)}/',
      Future.value(
        MultipartFile.fromBytes(
          bytes,
          filename: 'image.${extensionFromMime(mime) ?? 'jpg'}',
          contentType: _type(mime),
        ),
      ),
      id: 'file_id',
    );
  }

  static DioMediaType _type(String? mime) =>
      DioMediaType.parse(mime ?? 'application/octet-stream');

  Future<ReportFile> _upload(
    String path,
    Future<MultipartFile> file, {
    required String? id,
  }) async {
    final body = accountPayload(
      await _network.post<Map<String, dynamic>>(
        path,
        data: FormData.fromMap({'file': await file}),
        withToken: true,
      ),
    );
    final name = body['name'] ?? body['file_name'];
    final url = body['url'] ?? body['file_url'];
    final fileId = id == null ? null : body[id];
    if (name is! String ||
        url is! String ||
        url.isEmpty ||
        (id != null && (fileId is! String || fileId.isEmpty))) {
      throw const AccountFailure(NetworkFailureType.invalidResponse);
    }
    return (name: name, url: url, id: fileId as String?);
  }
}

/// An uploaded file: its name, its stable URL and, for images, the file id.
typedef ReportFile = ({String name, String url, String? id});
