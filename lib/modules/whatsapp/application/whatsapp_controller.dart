import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../authentication/application/account_session.dart';
import '../../workspace/application/workspace_preview.dart';
import '../data/whatsapp_repository.dart';
import '../domain/whatsapp_link.dart';

/// My WhatsApp link, or null when no number is linked. There are no push
/// events, so each change replaces it with the server's answer.
final whatsAppLinkProvider =
    AsyncNotifierProvider.autoDispose<WhatsAppLinkNotifier, WhatsAppLink?>(
      WhatsAppLinkNotifier.new,
      retry: (_, _) => null,
    );

class WhatsAppLinkNotifier extends AsyncNotifier<WhatsAppLink?> {
  WhatsAppRepository get _repository => ref.read(whatsAppRepositoryProvider);

  @override
  Future<WhatsAppLink?> build() =>
      guardSession(ref, () => ref.watch(whatsAppRepositoryProvider).link());

  /// Registers [phone] for linking. Returns null when the account turned out
  /// to be linked already (on another device), which the page then shows.
  Future<WhatsAppHold?> request(String phone) async {
    try {
      return await guardSession(ref, () => _repository.request(phone));
    } on WhatsAppFailure catch (failure) {
      if (failure.reason == WhatsAppLinkError.taken && await _refreshLinked()) {
        return null;
      }
      rethrow;
    }
  }

  Future<void> verify(String code) async {
    final link = await guardSession(ref, () => _repository.verify(code));
    if (ref.mounted) state = AsyncData(link);
  }

  /// Turns alerts on or off at once, and back if the save fails.
  Future<void> setAlerts(bool on) async {
    final before = state.value;
    if (before == null) return;
    state = AsyncData(before.withAlerts(on));
    try {
      final link = await guardSession(ref, () => _repository.setAlerts(on));
      if (ref.mounted) state = AsyncData(link);
    } catch (_) {
      if (ref.mounted) state = AsyncData(before);
      rethrow;
    }
  }

  Future<void> unlink() async {
    await guardSession(ref, _repository.unlink);
    if (ref.mounted) state = const AsyncData(null);
  }

  Future<bool> _refreshLinked() async {
    try {
      final link = await _repository.link();
      if (link == null || !ref.mounted) return false;
      state = AsyncData(link);
      return true;
    } on Object {
      return false;
    }
  }
}

enum WhatsAppStep { number, send, code }

/// What the page says under a field: input checked here, or a refusal from
/// the server.
enum WhatsAppIssue {
  invalidPhone,
  codeFormat,
  wrongCode,
  noCode,
  tooMany,
  taken,
}

WhatsAppIssue _issue(WhatsAppLinkError error) => switch (error) {
  WhatsAppLinkError.wrongCode => WhatsAppIssue.wrongCode,
  WhatsAppLinkError.noCode => WhatsAppIssue.noCode,
  WhatsAppLinkError.taken => WhatsAppIssue.taken,
  WhatsAppLinkError.invalidPhone => WhatsAppIssue.invalidPhone,
  WhatsAppLinkError.tooMany => WhatsAppIssue.tooMany,
};

class WhatsAppFlow {
  const WhatsAppFlow({
    this.step = WhatsAppStep.number,
    this.hold,
    this.busy = false,
    this.phoneIssue,
    this.codeIssue,
  });

  final WhatsAppStep step;

  /// The number registered in step 1; null when it was skipped.
  final WhatsAppHold? hold;
  final bool busy;
  final WhatsAppIssue? phoneIssue, codeIssue;

  bool reached(WhatsAppStep s) => step.index >= s.index;

  WhatsAppFlow copyWith({
    WhatsAppStep? step,
    WhatsAppHold? hold,
    bool? busy,
    WhatsAppIssue? phoneIssue,
    WhatsAppIssue? codeIssue,
  }) => WhatsAppFlow(
    step: step ?? this.step,
    hold: hold ?? this.hold,
    busy: busy ?? this.busy,
    phoneIssue: phoneIssue,
    codeIssue: codeIssue,
  );
}

/// The three linking steps: an optional number, sending LINK on WhatsApp,
/// and the code the bot replies with. `get-link` has no pending state, so
/// the held number lives here.
final whatsAppFlowProvider =
    NotifierProvider.autoDispose<WhatsAppFlowNotifier, WhatsAppFlow>(
      WhatsAppFlowNotifier.new,
    );

class WhatsAppFlowNotifier extends Notifier<WhatsAppFlow> {
  @override
  WhatsAppFlow build() => const WhatsAppFlow();

  WhatsAppLinkNotifier get _link => ref.read(whatsAppLinkProvider.notifier);

  /// Registers the number. Returns it as held, or null when it wasn't (the
  /// field then shows why). Network failures are rethrown.
  Future<WhatsAppHold?> submitNumber(String raw) async {
    if (state.busy) return null;
    final phone = normalizeWhatsAppPhone(raw);
    if (phone == null) {
      state = state.copyWith(phoneIssue: WhatsAppIssue.invalidPhone);
      return null;
    }
    state = state.copyWith(busy: true);
    try {
      final hold = await _link.request(phone);
      if (!ref.mounted) return null;
      state = hold == null
          ? state.copyWith(busy: false)
          : state.copyWith(busy: false, hold: hold, step: WhatsAppStep.send);
      return hold;
    } on WhatsAppFailure catch (failure) {
      if (ref.mounted) {
        state = state.copyWith(busy: false, phoneIssue: _issue(failure.reason));
      }
      return null;
    } catch (_) {
      if (ref.mounted) state = state.copyWith(busy: false);
      rethrow;
    }
  }

  /// "I've already sent LINK": straight to sending, without a number.
  void skipNumber() => state = state.copyWith(step: WhatsAppStep.send);

  void editNumber() => state = WhatsAppFlow(hold: state.hold);

  void toCode() => state = state.copyWith(step: WhatsAppStep.code);

  void clearIssues() => state = state.copyWith();

  /// Links the number with the code. Returns true when it's linked.
  Future<bool> submitCode(String raw) async {
    if (state.busy) return false;
    final code = raw.replaceAll(RegExp(r'\s'), '');
    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      state = state.copyWith(codeIssue: WhatsAppIssue.codeFormat);
      return false;
    }
    state = state.copyWith(busy: true);
    try {
      await _link.verify(code);
      if (ref.mounted) state = const WhatsAppFlow();
      return true;
    } on WhatsAppFailure catch (failure) {
      if (ref.mounted) {
        state = state.copyWith(busy: false, codeIssue: _issue(failure.reason));
      }
      return false;
    } catch (_) {
      if (ref.mounted) state = state.copyWith(busy: false);
      rethrow;
    }
  }
}

/// My profile phone as the number field's starting value.
final whatsAppSuggestedPhoneProvider = Provider.autoDispose<String>((ref) {
  final phone = ref.watch(environmentProvider).isLive
      ? ref.watch(accountSessionProvider.select((a) => a?.phone))
      : ref.watch(workspacePreviewProvider.select((p) => p.phone));
  return suggestedWhatsAppPhone(phone);
});
