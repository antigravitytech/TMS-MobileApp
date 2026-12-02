part of 'proposal_documents_repository.dart';

class MockProposalDocumentsRepository implements ProposalDocumentsRepository {
  const MockProposalDocumentsRepository();

  @override
  Future<ProposalDocument> open(
    String workspaceId,
    WorkspaceRecord record,
  ) async => const ProposalDocument.blank().withText(
    record.fields['documentBody'] ?? '',
  );

  @override
  Future<ProposalDocument> save(
    String workspaceId,
    WorkspaceRecord record,
    ProposalDocument document,
  ) async => document;

  @override
  Future<ProposalUploadPolicy> uploadPolicy() async =>
      const ProposalUploadPolicy(10485760, {
        'jpg',
        'jpeg',
        'png',
        'gif',
        'webp',
      });

  @override
  Future<ProposalAttachment> uploadImage(
    String workspaceId,
    PickedFile file,
  ) async => throw const AccountFailure(NetworkFailureType.configuration);
}
