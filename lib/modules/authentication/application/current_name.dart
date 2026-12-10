import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment.dart';
import '../../workspace/application/workspace_preview.dart';
import 'account_session.dart';

typedef PersonName = ({String first, String last});

extension PersonNameFull on PersonName {
  String get full => '$first $last'.trim();
}

/// The signed-in person's name: the account's in live mode, the preview
/// person's otherwise. Use this rather than reading the preview directly, so
/// live screens never show or send the preview's placeholder name.
final currentNameProvider = Provider<PersonName>((ref) {
  if (ref.watch(environmentProvider).isLive) {
    final account = ref.watch(accountSessionProvider);
    return (first: account?.firstName ?? '', last: account?.lastName ?? '');
  }
  return ref.watch(
    workspacePreviewProvider.select(
      (p) => (first: p.firstName, last: p.lastName),
    ),
  );
});
