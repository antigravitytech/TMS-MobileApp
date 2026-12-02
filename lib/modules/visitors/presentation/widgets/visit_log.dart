part of '../self_checkin_screen.dart';

class _VisitLog extends ConsumerStatefulWidget {
  const _VisitLog();
  @override
  ConsumerState<_VisitLog> createState() => _VisitLogState();
}

class _VisitLogState extends ConsumerState<_VisitLog> {
  final _search = TextEditingController();
  var _range = _Range.today;
  VisitStatus? _status;
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  VisitFilter get _filter {
    final today = todayVisits().from;
    final from = switch (_range) {
      _Range.today => today,
      _Range.yesterday => today.subtract(const Duration(days: 1)),
      _Range.week => today.subtract(const Duration(days: 6)),
      _Range.month => today.subtract(const Duration(days: 29)),
    };
    final to = _range == _Range.yesterday ? from : today;
    return (status: _status, reason: null, search: _query, from: from, to: to);
  }

  Future<void> _export(VisitFilter filter) async {
    final format = await designSheet<ExportFormat>(
      context,
      title: context.tr('visitors.checkin.export_title'),
      builder: (sheet) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          DesignLabel(context.tr('visitors.checkin.export_body')),
          DesignSection(
            children: [
              for (final f in ExportFormat.values)
                DesignTile(
                  icon: TmsIcons.download,
                  title: context.tr('visitors.checkin.${f.name}'),
                  onTap: () => Navigator.pop(sheet, f),
                ),
            ],
          ),
        ],
      ),
    );
    if (format == null || !mounted) return;
    final name =
        'visitors-${DateFormat('yyyy-MM-dd').format(filter.from)}.${format.name}';
    try {
      final bytes = await ref
          .read(visitLogProvider(filter).notifier)
          .export(format);
      final saved = await MediaService.saveDocument(
        bytes: bytes,
        fileName: name,
        mimeType: format == ExportFormat.csv
            ? 'text/csv'
            : 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      );
      if (saved != null && mounted) {
        designToast(
          context,
          context.tr('visitors.checkin.exported', namedArgs: {'name': name}),
        );
      }
    } catch (error) {
      if (mounted) designToast(context, deskError(context, error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final filter = _filter;
    final async = ref.watch(visitLogProvider(filter));
    final caps = ref.watch(visitCapabilitiesProvider).value;
    final visits = async.value;
    final filtered =
        _status != null || _query.isNotEmpty || _range != _Range.today;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Row(
          spacing: 10,
          children: [
            Expanded(
              child: KitInput(
                controller: _search,
                hint: context.tr('visitors.checkin.search'),
                onChanged: (v) => setState(() => _query = v),
              ),
            ),
            if (caps?.export == true)
              KitIconButton(
                icon: TmsIcons.download,
                tooltip: context.tr('visitors.checkin.export'),
                onPressed: () => _export(filter),
              ),
          ],
        ),
        TmsChipRow(
          padding: 0,
          children: [
            for (final r in _Range.values)
              TmsChip(
                label: context.tr('visitors.checkin.range.${r.name}'),
                selected: _range == r,
                onTap: () => setState(() => _range = r),
              ),
          ],
        ),
        TmsChipRow(
          padding: 0,
          children: [
            TmsChip(
              label: context.tr('visitors.checkin.any_status'),
              compact: true,
              selected: _status == null,
              onTap: () => setState(() => _status = null),
            ),
            for (final s in VisitStatus.values)
              TmsChip(
                label: context.tr('visitors.checkin.status.${s.code}'),
                compact: true,
                color: _status == s ? null : visitStatusColor(s),
                dot: _status != s,
                selected: _status == s,
                onTap: () => setState(() => _status = s),
              ),
          ],
        ),
        if (visits == null && !async.hasError)
          const AdminLoading()
        else if (visits == null)
          AdminError(
            message: deskError(context, async.error),
            onRetry: () => ref.invalidate(visitLogProvider(filter)),
          )
        else if (visits.isEmpty)
          DesignEmpty(
            context.tr(
              filtered ? 'visitors.checkin.no_match' : 'visitors.checkin.empty',
            ),
            context.tr(
              filtered
                  ? 'visitors.checkin.no_match_body'
                  : 'visitors.checkin.empty_body',
            ),
            icon: TmsIcons.qrCode,
          )
        else
          DesignSection(
            children: [
              for (final v in visits)
                _VisitRow(
                  key: ValueKey(v.id),
                  visit: v,
                  onTap: () => showVisitSheet(context, filter, v.id),
                ),
            ],
          ),
      ],
    );
  }
}

class _VisitRow extends StatelessWidget {
  const _VisitRow({super.key, required this.visit, required this.onTap});
  final GuestVisit visit;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final v = visit;
    final face = kitPerson(v.guest);
    final day = DateUtils.isSameDay(v.checkInAt, DateTime.now())
        ? ''
        : '${DateFormat('d MMM', context.locale.toString()).format(v.checkInAt)} · ';
    final times = v.checkOutAt == null
        ? _time(context, v.checkInAt)
        : context.tr(
            'visitors.checkin.times',
            namedArgs: {
              'from': _time(context, v.checkInAt),
              'to': _time(context, v.checkOutAt!),
            },
          );
    return DesignTile(
      onTap: onTap,
      leading: DesignAvatar(face.$1, color: face.$2, size: 40),
      title: [
        v.guest,
        if (v.partySize > 1)
          context.plural('visitors.checkin.group_of', v.partySize),
      ].join(' · '),
      subtitle: [
        if (v.reason.isNotEmpty) v.reason,
        if (v.host.isNotEmpty) v.host,
        '$day$times',
      ].join(' · '),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        spacing: 4,
        children: [
          Text(
            context.tr('visitors.checkin.status.${v.status.code}'),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: visitStatusColor(v.status),
            ),
          ),
          if (v.flagged)
            const Icon(TmsIcons.flag, size: 15, color: DesignColor.red),
        ],
      ),
    );
  }
}
