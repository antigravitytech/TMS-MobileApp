import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';

import '../../domain/workspace_kind.dart';

/// A page that each workspace kind names in its own words, as the web does:
/// Alumni's projects are "Events & projects", its teams "Alumni &
/// committees", and so on.
enum WorkspaceWord { team, people, perf, projects, attendance }

/// [word] in [kind]'s words, or [fallbackKey] for Business (or no kind).
String workspaceWord(
  BuildContext context,
  WorkspaceKind? kind,
  WorkspaceWord word,
  String fallbackKey,
) => kind == null || kind == WorkspaceKind.business
    ? context.tr(fallbackKey)
    : context.tr('workspaces.vocab.${kind.name}.${word.name}');
