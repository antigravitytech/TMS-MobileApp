import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/design/design_widgets.dart';
import '../../application/tasks_controller.dart';
import '../../domain/task.dart';

/// The end of a task list that has more pages. It loads the next page when
/// scrolled into view, and offers a retry if that fails.
class TaskPageLoader extends ConsumerStatefulWidget {
  const TaskPageLoader({super.key, required this.scope});
  final TaskScope scope;
  @override
  ConsumerState<TaskPageLoader> createState() => _TaskPageLoaderState();
}

class _TaskPageLoaderState extends ConsumerState<TaskPageLoader> {
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() => _failed = false);
    final ok = await ref
        .read(tasksListProvider(widget.scope).notifier)
        .loadMore();
    if (mounted && !ok) setState(() => _failed = true);
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 16),
    child: Center(
      child: _failed
          ? DesignButton(
              context.tr('tasks.load_more'),
              secondary: true,
              onPressed: _load,
            )
          : const SizedBox.square(
              dimension: 24,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
    ),
  );
}
