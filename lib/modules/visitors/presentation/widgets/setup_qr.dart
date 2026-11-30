part of '../visitor_setup_screen.dart';

class _Qr extends ConsumerWidget {
  const _Qr();

  Future<void> _regenerate(
    BuildContext context,
    WidgetRef ref,
    EntryPoint e,
  ) async {
    final typed = TextEditingController();
    final ok = await designSheet<bool>(
      context,
      title: context.tr('visitors.setup.regenerate_title'),
      builder: (sheet) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: DesignSpace.field,
        children: [
          DesignLabel(
            context.tr(
              'visitors.setup.regenerate_body',
              namedArgs: {'slug': e.slug},
            ),
          ),
          TmsTextField(
            label: context.tr('visitors.setup.regenerate_hint'),
            hint: e.slug,
            controller: typed,
          ),
          ValueListenableBuilder(
            valueListenable: typed,
            builder: (_, value, _) => DesignButton(
              context.tr('visitors.setup.regenerate'),
              color: DesignColor.red,
              onPressed: value.text.trim() == e.slug
                  ? () => Navigator.pop(sheet, true)
                  : null,
            ),
          ),
        ],
      ),
    );
    typed.dispose();
    if (ok != true || !context.mounted) return;
    final toast = context.tr('visitors.setup.regenerated');
    try {
      await ref.read(entryPointsProvider.notifier).regenerate(e);
      if (context.mounted) designToast(context, toast);
    } catch (error) {
      if (context.mounted) _setupError(context, error);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(checkinSettingsProvider).value;
    final async = ref.watch(entryPointsProvider);
    final entries = async.value;
    if (entries == null && !async.hasError) return const AdminLoading();
    if (entries == null) {
      return AdminError(
        message: deskError(context, async.error),
        onRetry: () => ref.invalidate(entryPointsProvider),
      );
    }
    final active = entries.where((e) => e.active).toList();
    final replaced = entries.where((e) => !e.active).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: [
        if (active.isEmpty) ...[
          DesignLabel(context.tr('visitors.setup.qr_off')),
          if (settings != null)
            DesignButton(
              context.tr('visitors.setup.turn_on'),
              onPressed: () => ref
                  .read(checkinSettingsProvider.notifier)
                  .save(settings.copyWith(enabled: true))
                  .catchError((Object e) {
                    if (context.mounted) _setupError(context, e);
                  }),
            ),
        ],
        for (final e in active)
          DesignCard(
            child: Column(
              spacing: 12,
              children: [
                Text(
                  e.location.isEmpty
                      ? (settings?.displayName.isNotEmpty == true
                            ? settings!.displayName
                            : context.tr('visitors.setup.organisation'))
                      : e.location,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Container(
                  width: 210,
                  height: 210,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: CustomPaint(painter: QrPainter(e.url)),
                ),
                SelectableText(
                  e.url,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: context.lavender),
                ),
                Row(
                  spacing: 10,
                  children: [
                    Expanded(
                      child: DesignButton(
                        context.tr('visitors.setup.copy_link'),
                        icon: TmsIcons.copy,
                        onPressed: () async {
                          await Clipboard.setData(ClipboardData(text: e.url));
                          if (context.mounted) {
                            designToast(
                              context,
                              context.tr('visitors.setup.copied'),
                            );
                          }
                        },
                      ),
                    ),
                    Expanded(
                      child: DesignButton(
                        context.tr('visitors.checkin.download'),
                        icon: TmsIcons.download,
                        secondary: true,
                        onPressed: () => _download(context, ref, e),
                      ),
                    ),
                  ],
                ),
                TextButton.icon(
                  onPressed: () => _regenerate(context, ref, e),
                  style: TextButton.styleFrom(foregroundColor: DesignColor.red),
                  icon: const Icon(TmsIcons.history, size: 18),
                  label: Text(context.tr('visitors.setup.regenerate')),
                ),
              ],
            ),
          ),
        if (active.isNotEmpty)
          DesignLabel(context.tr('visitors.setup.qr_intro')),
        const _Locations(),
        if (replaced.isNotEmpty)
          DesignSection(
            children: [
              for (final e in replaced)
                DesignTile(
                  icon: TmsIcons.qrCode,
                  color: DesignColor.amber,
                  title: e.slug,
                  subtitle: context.tr('visitors.setup.replaced'),
                ),
            ],
          ),
      ],
    );
  }
}
