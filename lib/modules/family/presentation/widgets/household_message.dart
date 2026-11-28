import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../router/tms_routes.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/kit/kit.dart';
import '../../../chat/application/chat_session.dart';
import '../../../chat/data/chat_directory.dart';
import '../../../chat/data/chat_repository.dart';
import '../../../chat/presentation/widgets/chat_widgets.dart'
    show chatErrorMessage;
import '../../../workspace/domain/local_workspace.dart';

/// Opens a direct message with a household member who has an app account.
Future<void> messageHouseholdMember(
  BuildContext context,
  WidgetRef ref,
  WorkspaceRecord member,
) async {
  final userId = member.fields['userId'];
  if (userId == null) {
    return designToast(
      context,
      context.tr('household.no_account', namedArgs: {'name': member.title}),
    );
  }
  try {
    final inbox = await ref.read(chatDirectoryProvider.future);
    final row = await ref
        .read(chatRepositoryProvider)
        .startDirect(
          ChatContact(
            kitPerson(member.title).$1,
            'a1',
            member.title,
            '',
            false,
            id: userId,
          ),
        );
    if (!context.mounted) return;
    ref.read(chatSessionProvider(inbox.workspace).notifier).open(row);
    ref.invalidate(chatDirectoryProvider);
    TmsRoute.conversation.open(context);
  } catch (error) {
    if (context.mounted) designToast(context, chatErrorMessage(context, error));
  }
}
