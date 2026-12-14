import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../shared/design/design_tokens.dart';
import '../../../../shared/design/design_widgets.dart';
import '../../../../shared/widgets/tms_button.dart';
import '../../../../shared/widgets/tms_dropdown_field.dart';
import '../../../../shared/widgets/tms_text_field.dart';
import '../../../workspace/domain/local_workspace.dart';
import '../../../workspace/domain/workspace_kind.dart';

/// The guests read from an import, the pasted lines as typed (sent to the
/// server, as the web does) and the group to put them all in.
typedef GuestImport = ({
  List<WorkspaceRecord> guests,
  String text,
  String? group,
});

/// The web's Import a guest list: one "name, phone or email, seats" per
/// line. With [groups] the guests can all go into one of them.
class GuestImportForm extends StatefulWidget {
  const GuestImportForm({super.key, this.groups = const []});

  final List<String> groups;

  @override
  State<GuestImportForm> createState() => _GuestImportFormState();
}

class _GuestImportFormState extends State<GuestImportForm> {
  String input = '';
  String group = '';

  List<WorkspaceRecord>? get guests {
    final guests = <WorkspaceRecord>[];
    for (final line in input.split('\n').where((s) => s.trim().isNotEmpty)) {
      final parts = line.split(',').map((s) => s.trim()).toList();
      if (parts.first.isEmpty || parts.length > 3) return null;
      final last = int.tryParse(parts.last);
      final hasSeats =
          parts.length == 3 ||
          (parts.length == 2 && last != null && parts.last.length <= 3);
      final seats = hasSeats ? last : 1;
      if (seats == null || seats < 1 || seats > 100) return null;
      final contact = parts.length == 3 || (parts.length == 2 && !hasSeats)
          ? parts[1]
          : '';
      guests.add(
        WorkspaceRecord(
          id: '',
          section: WorkspaceSection.guests,
          title: parts.first,
          duration: seats,
          status: WorkspaceStatus.pending,
          fields: {
            if (contact.isNotEmpty)
              (contact.contains('@') ? 'email' : 'phone'): contact,
          },
        ),
      );
    }
    return guests;
  }

  @override
  Widget build(BuildContext context) {
    final entries = guests;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.section,
      children: [
        DesignLabel(context.tr('event.live.import_intro')),
        TmsTextField(
          label: context.tr('workspaces.guest_list'),
          hint: context.tr('event.live.import_example'),
          minLines: 6,
          maxLines: 10,
          keyboardType: TextInputType.multiline,
          errorText: entries == null
              ? context.tr('workspaces.invalid_guest_list')
              : null,
          onChanged: (s) => setState(() => input = s),
        ),
        if (widget.groups.isNotEmpty)
          TmsDropdownField<String>(
            label: context.tr('event.live.import_group'),
            value: group,
            options: ['', ...widget.groups],
            format: (g) => g.isEmpty ? context.tr('event.live.no_group') : g,
            onChanged: (g) => setState(() => group = g),
          ),
        DesignLabel(
          context.plural(
            'workspaces.import_count',
            entries?.length ?? 0,
            name: 'count',
          ),
        ),
        TmsButton(
          label: context.tr('workspaces.import_guests'),
          onPressed: entries == null || entries.isEmpty
              ? null
              : () => Navigator.pop<GuestImport>(context, (
                  guests: entries,
                  text: [
                    for (final line in input.split('\n'))
                      if (line.trim().isNotEmpty) line.trim(),
                  ].join('\n'),
                  group: group.isEmpty ? null : group,
                )),
        ),
      ],
    );
  }
}
