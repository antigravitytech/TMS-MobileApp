import 'package:dio/dio.dart' show DioMediaType, FormData, MultipartFile;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mime/mime.dart';

import '../../../core/config/environment.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/network_calls_repository.dart';
import '../../authentication/domain/account.dart';
import '../../home/application/live_home.dart';
import '../../files/domain/file_item.dart';
import '../../workspace/domain/local_workspace.dart';
import '../domain/proposal_document.dart';
import '../domain/proposal_attachment.dart';

part 'live_proposal_documents_repository.dart';
part 'mock_proposal_documents_repository.dart';

final proposalDocumentsRepositoryProvider =
    Provider<ProposalDocumentsRepository>(
      (ref) => ref.watch(environmentProvider).isLive
          ? LiveProposalDocumentsRepository(
              ref.watch(networkCallsRepositoryProvider),
              workspace: ref.watch(activeLiveWorkspaceProvider),
            )
          : const MockProposalDocumentsRepository(),
    );

abstract interface class ProposalDocumentsRepository {
  Future<ProposalDocument> open(String workspaceId, WorkspaceRecord record);
  Future<ProposalDocument> save(
    String workspaceId,
    WorkspaceRecord record,
    ProposalDocument document,
  );
  Future<ProposalUploadPolicy> uploadPolicy();
  Future<ProposalAttachment> uploadImage(String workspaceId, PickedFile file);
}
