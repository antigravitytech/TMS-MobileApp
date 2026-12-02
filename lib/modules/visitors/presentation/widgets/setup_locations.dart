part of '../visitor_setup_screen.dart';

/// Saves a QR image or poster for [entry] where the person chooses.
Future<void> _download(
  BuildContext context,
  WidgetRef ref,
  EntryPoint entry,
) async {
  final asset = await designSheet<EntryAsset>(
    context,
    title: context.tr('visitors.checkin.download'),
    builder: (sheet) => DesignSection(
      children: [
        for (final (a, key, icon) in [
          (EntryAsset.png, 'qr_png', TmsIcons.qrCode),
          (EntryAsset.posterA4, 'poster_a4', TmsIcons.file),
          (EntryAsset.posterLetter, 'poster_letter', TmsIcons.file),
        ])
          DesignTile(
            icon: icon,
            title: context.tr('visitors.checkin.$key'),
            onTap: () => Navigator.pop(sheet, a),
          ),
      ],
    ),
  );
  if (asset == null || !context.mounted) return;
  final png = asset == EntryAsset.png;
  final name = png
      ? 'checkin-${entry.slug}.png'
      : 'checkin-poster-${entry.slug}-${asset == EntryAsset.posterA4 ? 'a4' : 'letter'}.pdf';
  try {
    final bytes = await ref
        .read(entryPointsProvider.notifier)
        .asset(entry, asset);
    final saved = await MediaService.saveDocument(
      bytes: bytes,
      fileName: name,
      mimeType: png ? 'image/png' : 'application/pdf',
    );
    if (saved != null && context.mounted) {
      designToast(
        context,
        context.tr('visitors.checkin.saved_file', namedArgs: {'name': name}),
      );
    }
  } catch (error) {
    if (context.mounted) _setupError(context, error);
  }
}

/// Branches and entrances, each with its own printed code.
class _Locations extends ConsumerWidget {
  const _Locations();

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    GuestLocation? l,
  ) async {
    final name = TextEditingController(text: l?.name);
    final address = TextEditingController(text: l?.address);
    String? error;
    await designSheet<void>(
      context,
      title: context.tr(
        l == null
            ? 'visitors.checkin.new_location'
            : 'visitors.checkin.edit_location',
      ),
      builder: (sheet) => StatefulBuilder(
        builder: (sheet, update) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: DesignSpace.field,
          children: [
            TmsTextField(
              label: context.tr('visitors.checkin.location_name'),
              hint: context.tr('visitors.checkin.location_name_hint'),
              controller: name,
              errorText: error,
            ),
            TmsTextField(
              label: context.tr('visitors.checkin.address'),
              controller: address,
            ),
            TmsButton(
              label: context.tr('visitors.checkin.save_location'),
              onPressed: () async {
                final problem = locationError(name.text);
                if (problem != null) {
                  return update(() => error = context.tr(problem));
                }
                final toast = context.tr('visitors.checkin.location_saved');
                try {
                  await ref
                      .read(guestLocationsProvider.notifier)
                      .save(id: l?.id, name: name.text, address: address.text);
                  if (!sheet.mounted) return;
                  Navigator.pop(sheet);
                  designToast(context, toast);
                } catch (e) {
                  if (sheet.mounted) _setupError(sheet, e);
                }
              },
            ),
            if (l != null)
              TextButton.icon(
                onPressed: () async {
                  final toast = context.tr('visitors.checkin.location_removed');
                  if (!await showTmsConfirmDialog(
                    sheet,
                    title: context.tr('visitors.checkin.remove_location'),
                    message: context.tr(
                      'visitors.checkin.remove_location_body',
                    ),
                    confirmLabel: context.tr(
                      'visitors.checkin.remove_location',
                    ),
                    icon: TmsIcons.delete,
                    destructive: true,
                  )) {
                    return;
                  }
                  try {
                    await ref.read(guestLocationsProvider.notifier).delete(l);
                    if (!sheet.mounted) return;
                    Navigator.pop(sheet);
                    designToast(context, toast);
                  } catch (e) {
                    if (sheet.mounted) _setupError(sheet, e);
                  }
                },
                style: TextButton.styleFrom(foregroundColor: DesignColor.red),
                icon: const Icon(TmsIcons.delete, size: 18),
                label: Text(context.tr('visitors.checkin.remove_location')),
              ),
          ],
        ),
      ),
    );
    name.dispose();
    address.dispose();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locations = ref.watch(guestLocationsProvider).value;
    return TmsFormSection(
      label: context.tr('visitors.checkin.locations'),
      helper: context.tr('visitors.checkin.locations_body'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          if (locations == null)
            const LinearProgressIndicator()
          else if (locations.isNotEmpty)
            DesignSection(
              children: [
                for (final l in locations)
                  DesignTile(
                    icon: TmsIcons.location,
                    title: l.name,
                    subtitle: l.address.isEmpty ? null : l.address,
                    onTap: () => _edit(context, ref, l),
                  ),
              ],
            ),
          DesignButton(
            context.tr('visitors.checkin.new_location'),
            icon: TmsIcons.add,
            secondary: true,
            onPressed: () => _edit(context, ref, null),
          ),
        ],
      ),
    );
  }
}
