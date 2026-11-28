part of 'proposal_documents_repository.dart';

class LiveProposalDocumentsRepository implements ProposalDocumentsRepository {
  const LiveProposalDocumentsRepository(
    this._network, {
    required this.workspace,
  });

  final NetworkCallsRepository _network;
  final AccountWorkspace? workspace;

  String _workspace(String workspaceId) {
    if (workspace?.id != workspaceId) {
      throw const AccountFailure(NetworkFailureType.forbidden);
    }
    return Uri.encodeComponent(workspaceId);
  }

  String _path(String action, String workspaceId, WorkspaceRecord record) {
    return '/home/$action/${_workspace(workspaceId)}/'
        '${Uri.encodeComponent(record.id)}/';
  }

  ProposalDocument _document(
    Map<String, dynamic> data, {
    List<String> fileIds = const [],
  }) {
    try {
      return ProposalDocument(
        html: data['html'] as String,
        layout: Map.unmodifiable(data['layout'] as Map<String, dynamic>),
        fileIds: List.unmodifiable(
          (data['file_ids'] as List? ?? fileIds).cast<String>(),
        ),
      );
    } on TypeError {
      throw const AccountFailure(NetworkFailureType.invalidResponse);
    } on FormatException {
      throw const AccountFailure(NetworkFailureType.invalidResponse);
    }
  }

  @override
  Future<ProposalDocument> open(
    String workspaceId,
    WorkspaceRecord record,
  ) async => _document(
    accountPayload(
      await _network.get<Map<String, dynamic>>(
        _path('get-proposal', workspaceId, record),
      ),
    ),
  );

  @override
  Future<ProposalDocument> save(
    String workspaceId,
    WorkspaceRecord record,
    ProposalDocument document,
  ) async {
    final response = await _network.put<Map<String, dynamic>>(
      _path('save-proposal', workspaceId, record),
      data: {
        'html': document.html,
        'layout': document.layout,
        'file_ids': document.fileIds,
      },
    );
    if (response.isSuccess && response.statusCode == 204) return document;
    return _document(accountPayload(response), fileIds: document.fileIds);
  }

  @override
  Future<ProposalUploadPolicy> uploadPolicy() async {
    final body = accountPayload(
      await _network.get<Map<String, dynamic>>('/file/upload-policy/'),
    );
    try {
      final maxBytes = body['max_file_size_bytes'] as int;
      final extensions = (body['allowed_extensions'] as List).cast<String>();
      if (maxBytes <= 0 || extensions.isEmpty) throw const FormatException();
      return ProposalUploadPolicy(
        maxBytes,
        extensions.map((value) => value.toLowerCase()).toSet(),
      );
    } on TypeError {
      throw const AccountFailure(NetworkFailureType.invalidResponse);
    } on FormatException {
      throw const AccountFailure(NetworkFailureType.invalidResponse);
    }
  }

  @override
  Future<ProposalAttachment> uploadImage(
    String workspaceId,
    PickedFile file,
  ) async {
    final id = _workspace(workspaceId);
    final part = await MultipartFile.fromFile(
      file.path,
      filename: file.name,
      contentType: DioMediaType.parse(
        lookupMimeType(file.name) ?? 'application/octet-stream',
      ),
    );
    final body = accountPayload(
      await _network.post<Map<String, dynamic>>(
        '/file/upload/$id/',
        data: FormData.fromMap({'file': part}),
      ),
    );
    try {
      final fileId = body['file_id'] as String;
      final name = body['file_name'] as String;
      final url = body['url'] as String;
      if (fileId.isEmpty || name.isEmpty || url.isEmpty) {
        throw const FormatException();
      }
      return ProposalAttachment(fileId, name: name, url: url);
    } on TypeError {
      throw const AccountFailure(NetworkFailureType.invalidResponse);
    } on FormatException {
      throw const AccountFailure(NetworkFailureType.invalidResponse);
    }
  }
}
