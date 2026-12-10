import 'package:material_ui/material_ui.dart';

import '../design/design_tokens.dart';

/// The tallest a bottom sheet may be: 90% of the screen height, so every
/// sheet stays clear of the status bar and keeps room to drag it down.
const tmsSheetHeightFactor = .9;

/// The height [showTmsBottomSheet] caps sheets at on this screen.
double tmsSheetMaxHeight(BuildContext context) =>
    MediaQuery.sizeOf(context).height * tmsSheetHeightFactor;

/// Shows a modal bottom sheet no taller than [tmsSheetMaxHeight]. Use it for
/// every bottom sheet instead of calling [showModalBottomSheet] directly.
///
/// Content taller than the cap must scroll. Pass [expand] for sheets that
/// fill the available height, such as a thread with a pinned composer: the
/// body then fills the capped sheet (less the drag handle), so use
/// [Expanded] inside it rather than a height of its own. Pass a transparent [backgroundColor] and
/// `showDragHandle: false` for sheets that draw their own surface.
Future<T?> showTmsBottomSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool expand = false,
  bool showDragHandle = false,
  bool isDismissible = true,
  bool enableDrag = true,
  Color? backgroundColor,
  double radius = 28,
}) {
  final maxHeight = tmsSheetMaxHeight(context);
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: showDragHandle,
    isDismissible: isDismissible,
    enableDrag: enableDrag,
    backgroundColor: backgroundColor ?? context.panel,
    constraints: BoxConstraints(maxHeight: maxHeight),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(radius)),
    ),
    clipBehavior: Clip.antiAlias,
    sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
        ? AnimationStyle.noAnimation
        : null,
    builder: expand
        ? (sheet) => SizedBox(height: double.infinity, child: builder(sheet))
        : builder,
  );
}
