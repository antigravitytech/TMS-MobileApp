import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/network_calls_repository.dart';
import '../../../core/config/environment.dart';
import '../../../core/network/api_response.dart';
import '../../authentication/domain/account.dart';
import '../data/public_pass_repository.dart';

final publicPassProvider = AsyncNotifierProvider.autoDispose
    .family<PublicPassController, PublicPass, String>(
      PublicPassController.new,
      retry: (_, _) => null,
    );

class PublicPassController extends AsyncNotifier<PublicPass> {
  PublicPassController(this.code);
  final String code;
  late PublicPassRepository repository;
  bool sending = false;
  @override
  Future<PublicPass> build() {
    if (code.isEmpty || !ref.watch(environmentProvider).isLive) {
      throw const AccountFailure(NetworkFailureType.notFound);
    }
    repository = PublicPassRepository(
      ref.watch(networkCallsRepositoryProvider),
    );
    final timer = Timer.periodic(const Duration(seconds: 8), (_) {
      if (!sending) ref.invalidateSelf();
    });
    ref.onDispose(timer.cancel);
    return repository.load(code);
  }

  Future<void> act(String action) async {
    if (sending) return;
    sending = true;
    try {
      await repository.act(code, action);
      if (ref.mounted) ref.invalidateSelf();
    } finally {
      sending = false;
    }
  }
}
