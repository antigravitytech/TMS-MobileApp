part of '../visitors_screen.dart';

extension _GuestInvitation on _VisitorsScreenState {
  Future<void> invite() async {
    var name = '', purpose = '', phone = '';
    var party = 1;
    String? deskId;
    final desks = await ref
        .read(visitorDesksProvider.future)
        .then<List<VisitorDesk>?>(
          (d) => d,
          onError: (Object e) {
            if (mounted) designToast(context, _visitorError(context, e));
            return null;
          },
        );
    if (!mounted || desks == null) return;
    final now = DateTime.now();
    final slot = nextVisitSlot(now);
    var day = DateTime(slot.year, slot.month, slot.day);
    var time = TimeOfDay.fromDateTime(slot);
    // A guest can't be expected at a time that has already gone by.
    bool passed() => DateTime(
      day.year,
      day.month,
      day.day,
      time.hour,
      time.minute,
    ).isBefore(DateTime.now());
    final result = await designSheet<GuestInvite>(
      context,
      title: context.tr('visitors.invite_a_guest'),
      builder: (sheet) => StatefulBuilder(
        builder: (context, update) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            TmsTextField(
              label: context.tr('visitors.guests_name'),
              initialValue: name,
              onChanged: (value) => update(() => name = value),
            ),
            TmsTextField(
              label: context.tr('visitors.public.phone'),
              initialValue: phone,
              keyboardType: TextInputType.phone,
              onChanged: (v) => update(() => phone = v),
            ),
            TmsTextField(
              label: context.tr('visitors.desk.party'),
              initialValue: '1',
              keyboardType: TextInputType.number,
              onChanged: (v) => update(() => party = int.tryParse(v) ?? 0),
            ),
            if (desks.length > 1)
              TmsFormSection(
                label: context.tr('visitors.desk.desk'),
                child: Wrap(
                  children: [
                    for (final d in desks)
                      TmsChip(
                        label: d.name,
                        selected:
                            deskId == d.id || deskId == null && d.isDefault,
                        onTap: () => update(() => deskId = d.id),
                      ),
                  ],
                ),
              ),
            Row(
              spacing: 8,
              children: [
                Expanded(
                  flex: 2,
                  child: _VisitorDateField(
                    label: context.tr('visitors.day'),
                    value: DateFormat(
                      'EEE, d MMM',
                      context.locale.toString(),
                    ).format(day),
                    onTap: () async {
                      final value = await showDatePicker(
                        switchToInputEntryModeIcon: const Icon(
                          TmsIcons.keyboard,
                        ),
                        switchToCalendarEntryModeIcon: const Icon(
                          TmsIcons.calendar,
                        ),
                        context: context,
                        initialDate: day,
                        firstDate: DateTime(now.year, now.month, now.day),
                        lastDate: DateTime(now.year + 2),
                      );
                      if (context.mounted && value != null) {
                        update(() => day = value);
                      }
                    },
                  ),
                ),
                Expanded(
                  child: _VisitorDateField(
                    label: context.tr('visitors.time'),
                    value: time.format(context),
                    onTap: () async {
                      final value = await showTimePicker(
                        switchToInputEntryModeIcon: const Icon(
                          TmsIcons.keyboard,
                        ),
                        switchToTimerEntryModeIcon: const Icon(TmsIcons.clock),
                        context: context,
                        initialTime: time,
                      );
                      if (context.mounted && value != null) {
                        update(() => time = value);
                      }
                    },
                  ),
                ),
              ],
            ),
            if (passed())
              Text(
                context.tr('visitors.time_passed'),
                style: const TextStyle(color: DesignColor.red, fontSize: 13),
              ),
            TmsTextField(
              label: context.tr('visitors.purpose'),
              initialValue: purpose,
              onChanged: (value) => purpose = value,
            ),
            DesignButton(
              context.tr('visitors.create_invite'),
              onPressed:
                  name.trim().length < 2 ||
                      name.trim().length > 80 ||
                      phone.length > 20 ||
                      party < 1 ||
                      party > 50 ||
                      passed()
                  ? null
                  : () => Navigator.pop<GuestInvite>(sheet, (
                      name: name.trim(),
                      day: day,
                      // Passes carry a date only, so the time leads the
                      // purpose that the desk sees.
                      purpose: [
                        '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}',
                        if (purpose.trim().isNotEmpty) purpose.trim(),
                      ].join(' · '),
                    )),
            ),
          ],
        ),
      ),
    );
    if (!mounted || result == null) return;
    final VisitPass pass;
    try {
      pass = await ref
          .read(visitorsProvider.notifier)
          .invite(
            result,
            phone: phone.trim(),
            deskId: deskId,
            partySize: party,
          );
    } catch (error) {
      if (mounted) designToast(context, _visitorError(context, error));
      return;
    }
    if (!mounted) return;
    final guest = pass.guest;
    final code = pass.code;
    final url = ref.read(environmentProvider).passLink(code);
    await designSheet<void>(
      context,
      title: context.tr(
        'visitors.invite_ready',
        namedArgs: {'name': guest.split(' ').first},
      ),
      builder: (sheet) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          DesignLabel(context.tr('visitors.they_scan_or_show_it_at_reception')),
          if (url.hasAuthority)
            DesignButton(
              context.tr('visitors.public.share'),
              secondary: true,
              onPressed: () => BrowserService.open(
                Uri.https(
                  'wa.me',
                  '/${pass.phone.replaceAll(RegExp(r'[^0-9]'), '')}',
                  {'text': '${pass.code} · $url'},
                ),
              ),
            ),
          Center(
            child: Container(
              width: 150,
              height: 150,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              child: CustomPaint(painter: QrPainter(url.toString())),
            ),
          ),
          Center(
            child: Text(
              code,
              style: const TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                letterSpacing: 4,
              ),
            ),
          ),
          Row(
            spacing: 10,
            children: [
              Expanded(
                child: DesignButton(
                  context.tr('common.done'),
                  secondary: true,
                  onPressed: () => Navigator.pop(sheet),
                ),
              ),
              Expanded(
                child: DesignButton(
                  context.tr('visitors.copy_code'),
                  icon: TmsIcons.copy,
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: code));
                    if (sheet.mounted) {
                      Navigator.pop(sheet);
                      if (mounted) {
                        designToast(
                          context,
                          context.tr('visitors.invite_code_copied'),
                        );
                      }
                    }
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
