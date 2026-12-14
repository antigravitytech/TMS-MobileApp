import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabi_pipu_tms/core/config/environment.dart';
import 'package:sabi_pipu_tms/core/network/api_response.dart';
import 'package:sabi_pipu_tms/core/network/authorized_download.dart';
import 'package:sabi_pipu_tms/modules/authentication/domain/account.dart';
import 'package:sabi_pipu_tms/modules/home/application/live_home.dart';
import 'package:sabi_pipu_tms/modules/reports/application/reports_controller.dart';
import 'package:sabi_pipu_tms/modules/reports/domain/report.dart';

class _Download implements AuthorizedDownload {
  final calls = <(String, Map<String, dynamic>?)>[];

  @override
  Future<ApiResponse<Uint8List>> get(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async {
    calls.add((path, queryParameters));
    return ApiResponse.success(
      Uint8List.fromList(utf8.encode('Name,Completed\nAda,4\n')),
    );
  }
}

void main() {
  test('live export asks for the period and returns the CSV', () async {
    final download = _Download();
    final c = ProviderContainer.test(
      overrides: [
        environmentProvider.overrideWithValue(
          const AppEnvironment(source: DataSource.live),
        ),
        authorizedDownloadProvider.overrideWithValue(download),
        activeLiveWorkspaceProvider.overrideWithValue(
          AccountWorkspace.fromJson({
            'id': 'ws',
            'name': 'Acme',
            'kind': 'business',
            'approval_status': 'approved',
          }),
        ),
      ],
    );
    final bytes = await c.read(exportAppraisalProvider)!(
      ReportPeriod.lastMonth,
    );
    expect(utf8.decode(bytes), startsWith('Name,Completed'));
    expect(download.calls.single.$1, '/report/export-appraisal/ws/');
    expect(download.calls.single.$2, {'preset': 'Last Month'});
  });

  test('the preview has no export and keeps opening Profile', () {
    expect(ProviderContainer.test().read(exportAppraisalProvider), isNull);
  });
}
