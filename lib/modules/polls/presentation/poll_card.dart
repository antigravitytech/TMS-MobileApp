import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/design/design_tokens.dart';
import '../../../shared/design/design_widgets.dart';
import '../../../shared/design/tms_icons.dart';
import '../../../shared/kit/kit.dart';
import '../../../shared/kit/kit_visuals.dart';
import '../domain/poll.dart';

part 'poll_option_row.dart';

/// One poll, like the web's poll card: pick an option (or several, then
/// Vote), see the turnout, change a vote, and, for its creator, the
/// responses, close or reopen, and delete.
class PollCard extends StatefulWidget {
  const PollCard({
    super.key,
    required this.poll,
    required this.busy,
    required this.onVote,
    required this.onClose,
    required this.onDelete,
  });

  final Poll poll;
  final bool busy;
  final Future<bool> Function(Set<String> optionIds) onVote;
  final VoidCallback onClose, onDelete;

  @override
  State<PollCard> createState() => _PollCardState();
}

class _PollCardState extends State<PollCard> {
  final _picked = <String>{};
  bool _changing = false, _responses = false;

  Poll get _poll => widget.poll;
  bool get _canVote => !_poll.closed && (_poll.myVotes.isEmpty || _changing);

  Future<void> _send(Set<String> ids) async {
    if (await widget.onVote(ids) && mounted) {
      setState(() {
        _changing = false;
        _picked.clear();
      });
    }
  }

  void _pick(String id) {
    if (!_canVote || widget.busy) return;
    if (!_poll.multiple) {
      _send({id});
      return;
    }
    setState(() => _picked.contains(id) ? _picked.remove(id) : _picked.add(id));
  }

  String _labels(Set<String> ids) => [
    for (final o in _poll.options)
      if (ids.contains(o.id)) o.label,
  ].join(', ');

  @override
  Widget build(BuildContext c) {
    final p = _poll;
    final total = p.totalVotes;
    final most = p.options.fold(0, (m, o) => (o.votes ?? 0) > m ? o.votes! : m);
    final muted = TextStyle(fontSize: 11.5, color: c.muted);
    return KitCard(
      radius: 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 10,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: DesignColor.teal.withValues(alpha: .14),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(
                  TmsIcons.barChart,
                  size: 18,
                  color: DesignColor.teal,
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(
                      [
                        c.tr('polls.poll'),
                        p.owner
                            ? c.tr('polls.by_you')
                            : c.tr(
                                'polls.by',
                                namedArgs: {'name': p.author.split(' ').first},
                              ),
                        if (p.closed) c.tr('polls.closed'),
                      ].join(' · '),
                      style: muted,
                    ),
                    Text(
                      p.question,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        height: 1.3,
                      ),
                    ),
                    if (p.multiple && _canVote)
                      Text(c.tr('polls.pick_more'), style: muted),
                  ],
                ),
              ),
            ],
          ),
          for (final o in p.options)
            _OptionRow(
              label: o.label,
              multiple: p.multiple,
              on: _canVote ? _picked.contains(o.id) : p.myVotes.contains(o.id),
              share: p.results && total > 0 ? (o.votes ?? 0) / total : null,
              leading: p.results && total > 0 && o.votes == most,
              onTap: _canVote && !widget.busy ? () => _pick(o.id) : null,
            ),
          if (p.multiple && _canVote)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: KitMiniButton(
                c.tr('polls.vote'),
                primary: true,
                onPressed: _picked.isEmpty || widget.busy
                    ? null
                    : () => _send({..._picked}),
              ),
            ),
          Row(
            spacing: 8,
            children: [
              Icon(TmsIcons.people, size: 14, color: c.muted),
              Text(
                c.tr(
                  'polls.turnout',
                  namedArgs: {'a': '${p.voters}', 'b': '${p.audience}'},
                ),
                style: muted,
              ),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    value: p.audience == 0
                        ? 0
                        : (p.voters / p.audience).clamp(0, 1).toDouble(),
                    minHeight: 4,
                    backgroundColor: c.raised,
                    color: DesignColor.green,
                  ),
                ),
              ),
            ],
          ),
          if (!p.closed) ...[
            if (p.myVotes.isNotEmpty && !_changing)
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 6,
                children: [
                  Text(
                    '${c.tr('polls.your_vote')} · ${_labels(p.myVotes)}',
                    style: muted.copyWith(color: DesignColor.green),
                  ),
                  TextButton(
                    onPressed: widget.busy
                        ? null
                        : () => setState(() {
                            _changing = true;
                            _picked
                              ..clear()
                              ..addAll(p.myVotes);
                          }),
                    child: Text(c.tr('polls.change')),
                  ),
                ],
              ),
            Text(
              p.owner
                  ? c.tr('polls.private_you')
                  : c.tr(
                      'polls.private',
                      namedArgs: {'name': p.author.split(' ').first},
                    ),
              style: muted,
            ),
          ],
          if (p.chat.isNotEmpty)
            Text(
              c.tr('polls.posted_in', namedArgs: {'chat': p.chat}),
              style: muted,
            ),
          if (p.owner) ...[
            const Divider(height: 1),
            Row(
              children: [
                TextButton(
                  onPressed: () => setState(() => _responses = !_responses),
                  child: Text(
                    _responses
                        ? c.tr('polls.hide_responses')
                        : c.tr(
                            'polls.responses',
                            namedArgs: {'n': '${p.voters}'},
                          ),
                  ),
                ),
                const Spacer(),
                IconButton(
                  tooltip: c.tr(p.closed ? 'polls.reopen' : 'polls.close'),
                  icon: Icon(
                    p.closed ? TmsIcons.lockOpen : TmsIcons.lock,
                    size: 18,
                  ),
                  onPressed: widget.busy ? null : widget.onClose,
                ),
                IconButton(
                  tooltip: c.tr('polls.delete'),
                  icon: const Icon(TmsIcons.delete, size: 18),
                  onPressed: widget.busy ? null : widget.onDelete,
                ),
              ],
            ),
            if (_responses)
              if (p.responses.isEmpty)
                Text(c.tr('polls.no_responses'), style: muted)
              else
                for (final r in p.responses)
                  Row(
                    spacing: 10,
                    children: [
                      DesignAvatar(
                        kitPerson(r.name).$1,
                        size: 26,
                        color: kitPerson(r.name).$2,
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(r.name, style: const TextStyle(fontSize: 13)),
                            Text(_labels(r.optionIds), style: muted),
                          ],
                        ),
                      ),
                    ],
                  ),
          ],
        ],
      ),
    );
  }
}
