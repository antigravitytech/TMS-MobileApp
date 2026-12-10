part of '../approvals_screen.dart';

/// "Project work waiting for you": deliverables to accept or return, each
/// opening its project, as on the web's Approvals page.
class _ProjectWork extends StatelessWidget {
  const _ProjectWork(this.reviews, {required this.onOpen});

  final List<ProjectReview> reviews;
  final ValueChanged<ProjectReview> onOpen;

  @override
  Widget build(BuildContext context) {
    final locale = context.locale.toString();
    return DesignCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.tr('approvals.project_work'),
            style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
          ),
          for (final r in reviews)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                spacing: DesignSpace.item,
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: DesignColor.teal.withValues(alpha: .12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      TmsIcons.deliverable,
                      size: 19,
                      color: DesignColor.teal,
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 2,
                      children: [
                        Text(
                          r.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          context.tr(
                            r.sentAt == null
                                ? 'approvals.project_from'
                                : 'approvals.project_from_on',
                            namedArgs: {
                              'project': r.project,
                              'name': r.from,
                              if (r.sentAt case final at?)
                                'date': DateFormat.MMMd(locale).format(at),
                            },
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: context.muted),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () => onOpen(r),
                    child: Text(context.tr('approvals.open_project_work')),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
