part of '../teams_screen.dart';

class _TeamCaption extends StatelessWidget {
  const _TeamCaption(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(
      fontSize: 12,
      color: context.muted,
      height: 1.4,
      letterSpacing: 0,
    ),
  );
}

/// A team in the list: who leads it, this week's progress and a few of its
/// people. Opens the team page.
class _TeamCard extends StatelessWidget {
  const _TeamCard({required this.team, required this.onTap});
  final TeamItem team;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = teamColor(team.color);
    final number = NumberFormat.decimalPattern(context.locale.toString());
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: context.outline),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          stops: const [0, .6],
          colors: [
            Color.alphaBlend(color.withValues(alpha: .14), context.panel),
            context.panel,
          ],
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 14,
              children: [
                Row(
                  spacing: 12,
                  children: [
                    TeamIcon(color: color),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            team.name,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          _TeamCaption(
                            context.plural(
                              'teams.lead_members',
                              team.memberCount,
                              name: 'count',
                              namedArgs: {'lead': team.lead},
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(TmsIcons.chevronNext, color: context.muted, size: 15),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 6,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _TeamCaption(context.tr('teams.this_week')),
                        ),
                        Text(
                          context.tr(
                            'teams.complete',
                            namedArgs: {
                              'progress': number.format(team.progress),
                            },
                          ),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    LinearProgressIndicator(
                      value: team.progress / 100,
                      minHeight: 6,
                      backgroundColor: context.raised,
                      color: color,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ],
                ),
                if (team.preview.isNotEmpty)
                  AvatarStack(names: team.preview, photos: team.previewPhotos),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
