import '../../../../core/services/browser_service.dart';
import '../../../../core/services/media_service.dart';
import '../../../../shared/design/attachment_source_sheet.dart';
import 'project_ui.dart';

/// Opens a stored file. Without a link there is nothing to open.
VoidCallback? openPlanFile(String? url) => switch (Uri.tryParse(url ?? '')) {
  final link? when link.hasScheme => () => BrowserService.open(link),
  _ => null,
};

/// Asks for files on this device; none when it was cancelled.
Future<List<({String name, String path, int size})>> pickProjectFiles(
  BuildContext context, {
  required String title,
}) async {
  final source = await chooseAttachmentSource(context, title: title);
  return source == null ? const [] : MediaService.pickLocalAttachments(source);
}

/// A file's name, opening it when it was stored.
class PlanFileRow extends StatelessWidget {
  const PlanFileRow({
    super.key,
    required this.name,
    required this.detail,
    this.url,
  });
  final String name, detail;
  final String? url;

  @override
  Widget build(BuildContext context) {
    final open = openPlanFile(url);
    return DesignTile(
      icon: TmsIcons.file,
      color: DesignColor.blue,
      title: name,
      subtitle: detail,
      trailing: open == null
          ? const SizedBox.shrink()
          : Icon(
              TmsIcons.openExternal,
              size: 18,
              color: context.muted,
              semanticLabel: context.tr(
                'project.open_file',
                namedArgs: {'name': name},
              ),
            ),
      onTap: open,
    );
  }
}

/// What backs a deliverable up, and the button to add more.
class EvidenceBlock extends ConsumerStatefulWidget {
  const EvidenceBlock(this.project, this.deliverable, {super.key});
  final ProjectDetail project;
  final Deliverable deliverable;

  @override
  ConsumerState<EvidenceBlock> createState() => _EvidenceBlockState();
}

class _EvidenceBlockState extends ConsumerState<EvidenceBlock> {
  var _busy = false;

  Future<void> _add() async {
    final done = context.tr('project.ts.evidence_added');
    await runProject(context, () async {
      final files = await pickProjectFiles(
        context,
        title: context.tr('project.ts.add_evidence'),
      );
      if (files.isEmpty || !mounted) return;
      setState(() => _busy = true);
      try {
        await ref
            .read(projectDetailProvider(widget.project.id).notifier)
            .addEvidence(widget.deliverable.id, files);
        if (mounted) designToast(context, done);
      } finally {
        if (mounted) setState(() => _busy = false);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.deliverable;
    return TmsFormSection(
      label: context.tr('project.ts.evidence'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: DesignSpace.item,
        children: [
          if (d.evidence.isEmpty)
            DesignLabel(context.tr('project.ts.no_evidence'))
          else
            DesignSection(
              children: [
                for (final e in d.evidence)
                  PlanFileRow(
                    name: e.name,
                    detail: projectDay(context, e.day),
                    url: e.url,
                  ),
              ],
            ),
          if (widget.project.maySubmit(d) && !widget.project.plan.closed)
            DesignButton(
              context.tr(
                _busy ? 'project.uploading' : 'project.ts.add_evidence',
              ),
              icon: TmsIcons.attachment,
              secondary: true,
              onPressed: _busy ? null : _add,
            ),
        ],
      ),
    );
  }
}

/// What happened to a task or a deliverable, newest first.
class ProjectHistory extends StatelessWidget {
  const ProjectHistory(this.notes, {super.key, required this.empty});
  final List<PlanNote> notes;
  final String empty;

  @override
  Widget build(BuildContext context) => notes.isEmpty
      ? DesignLabel(empty)
      : Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 10,
          children: [
            for (final n in notes.reversed)
              ProjectFact(projectDay(context, parseDay(n.at)), n.text),
          ],
        );
}
