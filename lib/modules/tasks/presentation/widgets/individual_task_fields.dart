part of '../individual_task_form.dart';

/// Invites the listed people and adds a new client. The task already
/// exists, so a failure here is only reported.
Future<void> _sendInvites(BuildContext context, WidgetRef ref) async {
  try {
    final sent = await ref.read(individualTaskExtrasProvider.notifier).send();
    if (!context.mounted) return;
    if (sent.skipped.isNotEmpty) {
      designToast(
        context,
        context.plural(
          'tasks.individual.skipped',
          sent.skipped.length,
          namedArgs: {'emails': sent.skipped.join(', ')},
        ),
      );
    } else if (sent.sent > 0) {
      designToast(context, context.plural('tasks.individual.sent', sent.sent));
    }
  } catch (error) {
    if (context.mounted) designToast(context, taskErrorMessage(context, error));
  }
}

/// People to invite with the task, and its client, in one card.
class _IndividualTaskFields extends ConsumerStatefulWidget {
  const _IndividualTaskFields();

  @override
  ConsumerState<_IndividualTaskFields> createState() =>
      _IndividualTaskFieldsState();
}

class _IndividualTaskFieldsState extends ConsumerState<_IndividualTaskFields> {
  final _typed = TextEditingController();

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  void _add(String raw) {
    final left = ref.read(individualTaskExtrasProvider.notifier).addEmails(raw);
    _typed.value = TextEditingValue(
      text: left,
      selection: TextSelection.collapsed(offset: left.length),
    );
  }

  @override
  Widget build(BuildContext context) {
    final extras = ref.watch(individualTaskExtrasProvider);
    final actions = ref.read(individualTaskExtrasProvider.notifier);
    final id = ref.watch(activeWorkspaceIdProvider);
    final clients = id == null
        ? const <String>[]
        : [
            for (final record in ref.watch(
              clientRecordsProvider((id, WorkspaceSection.clients)),
            ))
              record.title,
          ];
    return DesignCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: DesignSpace.field,
        children: [
          TmsFormSection(
            icon: TmsIcons.personAdd,
            label: context.tr('tasks.individual.people'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: DesignSpace.label,
              children: [
                if (extras.emails.isNotEmpty)
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final email in extras.emails)
                        Semantics(
                          button: true,
                          label: context.tr(
                            'tasks.remove_attachment',
                            namedArgs: {'name': email},
                          ),
                          child: TmsChip(
                            label: email,
                            compact: true,
                            icon: TmsIcons.email,
                            trailingIcon: TmsIcons.close,
                            onTap: () => actions.removeEmail(email),
                          ),
                        ),
                    ],
                  ),
                TmsTextField(
                  label: context.tr('tasks.individual.people'),
                  hideLabel: true,
                  controller: _typed,
                  hint: context.tr('tasks.individual.placeholder'),
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.done,
                  errorText: extras.badEmail
                      ? context.tr('tasks.individual.bad_email')
                      : null,
                  onChanged: (text) {
                    actions.typing();
                    if (text.endsWith(' ') || text.endsWith(',')) _add(text);
                  },
                  onSubmitted: _add,
                ),
                if (!extras.badEmail)
                  DesignLabel(context.tr('tasks.individual.hint')),
              ],
            ),
          ),
          TmsFormSection(
            icon: TmsIcons.badge,
            label: context.tr('tasks.individual.client'),
            helper: extras.newClient
                ? context.tr('tasks.individual.client_hint')
                : null,
            child: extras.newClient
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: DesignSpace.label,
                    children: [
                      TmsTextField(
                        label: context.tr('tasks.individual.client_name'),
                        hideLabel: true,
                        hint: context.tr('tasks.individual.client_name'),
                        autofocus: true,
                        onChanged: actions.clientName,
                      ),
                      TmsTextField(
                        label: context.tr('tasks.individual.client_email'),
                        hideLabel: true,
                        hint: context.tr('tasks.individual.client_email'),
                        keyboardType: TextInputType.emailAddress,
                        onChanged: actions.clientEmail,
                      ),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton(
                          onPressed: () => actions.newClient(false),
                          child: Text(
                            context.tr('tasks.individual.pick_existing'),
                          ),
                        ),
                      ),
                    ],
                  )
                : Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final name in clients)
                        TmsChip(
                          label: name,
                          selected: extras.client == name,
                          onTap: () => actions.pickClient(name),
                        ),
                      TmsChip(
                        label: context.tr('tasks.individual.new_client'),
                        icon: TmsIcons.add,
                        onTap: () => actions.newClient(true),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
