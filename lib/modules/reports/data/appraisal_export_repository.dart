import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/authorized_download.dart';
import '../../authentication/domain/account.dart';
import '../../home/application/live_home.dart';
import '../domain/report.dart';

/// The appraisal CSV, live only; the preview has no server figures to export.
final appraisalExportRepositoryProvider = Provider<AppraisalExportRepository?>(
  (ref) => ref.watch(environmentProvider).isLive
      ? AppraisalExportRepository(
          ref.watch(authorizedDownloadProvider),
          workspace: ref.watch(activeLiveWorkspaceProvider),
        )
      : null,
);

/// `GET /report/export-appraisal/{workspace_id}/` as the web's Export for
/// appraisal: `Name,Completed,On time %,First-time-right %,Average
/// rounds,Overdue` for the chosen period.
class AppraisalExportRepository {
  const AppraisalExportRepository(this._download, {this.workspace});

  final AuthorizedDownload _download;
  final AccountWorkspace? workspace;

  Future<Uint8List> export(ReportPeriod period) async {
    final id = workspace?.id;
    if (id == null) throw const AccountFailure(NetworkFailureType.forbidden);
    return accountPayload(
      await _download.get(
        '/report/export-appraisal/${Uri.encodeComponent(id)}/',
        queryParameters: {'preset': period.preset},
      ),
    );
  }
}
