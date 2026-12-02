part of '../visitor_setup_screen.dart';

const _retention = [30, 90, 180, 365];

class _Settings extends ConsumerStatefulWidget {
  const _Settings();
  @override
  ConsumerState<_Settings> createState() => _SettingsState();
}

class _SettingsState extends ConsumerState<_Settings> {
  CheckinSettings? _edit;
  final _reason = TextEditingController();
  String? _error;
  var _busy = false;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  void _set(CheckinSettings next) => setState(() {
    _edit = next;
    _error = null;
  });

  Future<void> _pickClose(CheckinSettings s) async {
    final parts = s.autoClose.split(':');
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: int.tryParse(parts.first) ?? 23,
        minute: int.tryParse(parts.elementAtOrNull(1) ?? '') ?? 59,
      ),
    );
    if (picked == null) return;
    String two(int n) => n.toString().padLeft(2, '0');
    _set(s.copyWith(autoClose: '${two(picked.hour)}:${two(picked.minute)}'));
  }

  Future<void> _save(CheckinSettings s) async {
    final error = checkinSettingsError(s);
    if (error != null) return setState(() => _error = context.tr(error));
    setState(() => _busy = true);
    try {
      await ref.read(checkinSettingsProvider.notifier).save(s);
      if (mounted) designToast(context, context.tr('visitors.setup.saved'));
    } catch (error) {
      if (mounted) _setupError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(checkinSettingsProvider);
    final s = _edit ??= async.value;
    if (s == null && !async.hasError) return const AdminLoading();
    if (s == null) {
      return AdminError(
        message: deskError(context, async.error),
        onRetry: () => ref.invalidate(checkinSettingsProvider),
      );
    }
    String t(String key) => context.tr('visitors.setup.$key');
    final parts = s.autoClose.split(':');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: DesignSpace.section,
      children: [
        TmsFormSection(
          label: t('guest_page'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: DesignSpace.field,
            children: [
              DesignSection(
                children: [
                  AdminSwitch(
                    title: t('enabled'),
                    subtitle: t('enabled_body'),
                    value: s.enabled,
                    onChanged: (v) => _set(s.copyWith(enabled: v)),
                  ),
                ],
              ),
              TmsTextField(
                label: t('display_name'),
                initialValue: s.displayName,
                onChanged: (v) => _edit = _edit!.copyWith(displayName: v),
              ),
              TmsTextField(
                label: t('welcome'),
                initialValue: s.welcome,
                onChanged: (v) => _edit = _edit!.copyWith(welcome: v),
              ),
            ],
          ),
        ),
        TmsFormSection(
          label: t('reasons'),
          helper: t('reasons_hint'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final r in s.reasons)
                    TmsChip(
                      label: r,
                      compact: true,
                      trailingIcon: TmsIcons.close,
                      onTap: () =>
                          _set(s.copyWith(reasons: [...s.reasons]..remove(r))),
                    ),
                ],
              ),
              Row(
                spacing: 10,
                children: [
                  Expanded(
                    child: KitInput(controller: _reason, hint: t('new_reason')),
                  ),
                  KitIconButton(
                    icon: TmsIcons.add,
                    primary: true,
                    tooltip: t('add_reason'),
                    onPressed: () {
                      final r = _reason.text.trim();
                      if (r.isEmpty || s.reasons.contains(r)) return;
                      _reason.clear();
                      _set(s.copyWith(reasons: [...s.reasons, r]));
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
        TmsFormSection(
          label: t('consent'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: DesignSpace.field,
            children: [
              TmsTextField(
                label: t('consent_text'),
                initialValue: s.consent,
                onChanged: (v) => _edit = _edit!.copyWith(consent: v),
              ),
              DesignLabel(t('consent_hint')),
              TmsTextField(
                label: t('privacy'),
                hint: 'https://',
                initialValue: s.privacyUrl,
                keyboardType: TextInputType.url,
                onChanged: (v) => _edit = _edit!.copyWith(privacyUrl: v),
              ),
            ],
          ),
        ),
        TmsFormSection(
          label: t('ask'),
          child: DesignSection(
            children: [
              for (final (key, value, apply) in [
                (
                  'host_search',
                  s.hostSearch,
                  (bool v) => s.copyWith(hostSearch: v),
                ),
                (
                  'email_host',
                  s.emailHost,
                  (bool v) => s.copyWith(emailHost: v),
                ),
                (
                  'phone',
                  s.collectPhone,
                  (bool v) => s.copyWith(collectPhone: v),
                ),
                (
                  'email',
                  s.collectEmail,
                  (bool v) => s.copyWith(collectEmail: v),
                ),
              ])
                AdminSwitch(
                  title: t(key),
                  subtitle: t('${key}_body'),
                  value: value,
                  onChanged: (v) => _set(apply(v)),
                ),
            ],
          ),
        ),
        _HostScope(settings: s, onChanged: _set),
        TmsFormSection(
          label: t('auto_close'),
          helper: t('auto_close_body'),
          child: TmsPickerBox(
            icon: TmsIcons.clock,
            text: DateFormat.jm(context.locale.toString()).format(
              DateTime(
                2024,
                1,
                1,
                int.tryParse(parts.first) ?? 23,
                int.tryParse(parts.elementAtOrNull(1) ?? '') ?? 59,
              ),
            ),
            onTap: () => _pickClose(s),
          ),
        ),
        TmsFormSection(
          label: t('retention'),
          helper: t('retention_body'),
          child: DesignChoices(
            items: [
              for (final d in _retention)
                context.plural('visitors.setup.days', d),
            ],
            selected: _retention.contains(s.retentionDays)
                ? _retention.indexOf(s.retentionDays)
                : 1,
            onChanged: (i) => _set(s.copyWith(retentionDays: _retention[i])),
          ),
        ),
        _Limits(settings: s, onEdit: (apply) => _edit = apply(_edit!, 0)),
        if (_error != null)
          Text(_error!, style: const TextStyle(color: DesignColor.red)),
        TmsButton(
          label: t('save'),
          busy: _busy,
          onPressed: () => _save(_edit!),
        ),
        const _Access(),
      ],
    );
  }
}
