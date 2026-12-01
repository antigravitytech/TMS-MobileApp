import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/network/api_response.dart';
import '../../../core/services/media_service.dart';
import '../../authentication/application/account_session.dart';
import '../../authentication/domain/account.dart';
import '../data/live_home_repository.dart';
import 'live_home.dart';

/// One occurrence of a report routine to log.
typedef ReportLogTarget = ({
  AccountWorkspace workspace,
  String routineId,
  String date,
});

enum ReportFieldType { long, short, number, choice, rating }

/// One question on the routine's report form.
class ReportField {
  const ReportField({
    required this.id,
    required this.label,
    required this.type,
    required this.required,
    this.options = const [],
  });

  final String id, label;
  final ReportFieldType type;
  final bool required;
  final List<String> options;
}

/// The routine's form, loaded once when the sheet opens.
class ReportForm {
  const ReportForm({
    required this.title,
    required this.dueTime,
    required this.fields,
    required this.allowAttachments,
  });

  final String title;

  /// `HH:mm`, or null when the routine has no due time.
  final String? dueTime;
  final List<ReportField> fields;
  final bool allowAttachments;
}

class ReportLogState {
  const ReportLogState({
    this.answers = const {},
    this.files = const [],
    this.imageIds = const [],
    this.tried = false,
    this.uploading = false,
    this.saving = false,
  });

  final Map<String, String> answers;
  final List<ReportFile> files;
  final List<String> imageIds;

  /// Submit was pressed, so missing required answers show their error.
  final bool tried;
  final bool uploading, saving;

  ReportLogState copyWith({
    Map<String, String>? answers,
    List<ReportFile>? files,
    List<String>? imageIds,
    bool? tried,
    bool? uploading,
    bool? saving,
  }) => ReportLogState(
    answers: answers ?? this.answers,
    files: files ?? this.files,
    imageIds: imageIds ?? this.imageIds,
    tried: tried ?? this.tried,
    uploading: uploading ?? this.uploading,
    saving: saving ?? this.saving,
  );
}

enum ReportLogResult { sent, invalid, failed }

final reportFormProvider = FutureProvider.autoDispose
    .family<ReportForm, String>((ref, routineId) async {
      final json = await guardSession(
        ref,
        () => ref.read(liveHomeRepositoryProvider).routine(routineId),
      );
      final rows = dashboardRows(json['fields'])
        ..sort(
          (a, b) => ((a['position'] as num?) ?? 0).compareTo(
            (b['position'] as num?) ?? 0,
          ),
        );
      final due = json['due_time'];
      return ReportForm(
        title: dashboardText(json['title']),
        dueTime: due is String && due.length >= 5 ? due.substring(0, 5) : null,
        allowAttachments: json['allow_attachments'] == true,
        fields: [
          for (final row in rows)
            if (row['id'] case final String id)
              ReportField(
                id: id,
                label: dashboardText(row['label']),
                type:
                    ReportFieldType.values.asNameMap()[row['field_type']] ??
                    ReportFieldType.short,
                required: row['required'] == true,
                options: (row['options'] as List? ?? const [])
                    .whereType<String>()
                    .toList(),
              ),
        ],
      );
    });

final reportLogProvider = NotifierProvider.autoDispose
    .family<ReportLogNotifier, ReportLogState, ReportLogTarget>(
      ReportLogNotifier.new,
    );

class ReportLogNotifier extends Notifier<ReportLogState> {
  ReportLogNotifier(this.target);

  final ReportLogTarget target;

  @override
  ReportLogState build() => const ReportLogState();

  void setAnswer(String fieldId, String value) =>
      state = state.copyWith(answers: {...state.answers, fieldId: value});

  /// Required fields still empty, for the inline errors.
  Set<String> missing(ReportForm form) => {
    for (final field in form.fields)
      if (field.required && (state.answers[field.id]?.trim() ?? '').isEmpty)
        field.id,
  };

  /// Picks and uploads an image for an answer. The screen inserts the
  /// returned `![name](url)` at the cursor. Null when nothing was picked.
  Future<ReportFile?> addImage() async {
    if (state.uploading) return null;
    final bytes = await MediaService.pickImageBytes();
    if (bytes == null) return null;
    return _uploading(() async {
      final image = await guardSession(
        ref,
        () => ref
            .read(liveHomeRepositoryProvider)
            .uploadImage(target.workspace.id, bytes),
      );
      if (ref.mounted && image.id != null) {
        state = state.copyWith(imageIds: [...state.imageIds, image.id!]);
      }
      return image;
    });
  }

  /// Picks and uploads evidence files. Returns the names that failed.
  Future<List<String>> attachFiles() async {
    if (state.uploading) return const [];
    final picked = await MediaService.pickFiles();
    if (picked == null || picked.isEmpty) return const [];
    return await _uploading(() async {
          final failed = <String>[];
          for (final file in picked) {
            try {
              final uploaded = await guardSession(
                ref,
                () => ref
                    .read(liveHomeRepositoryProvider)
                    .uploadAttachment(target.routineId, file),
              );
              if (ref.mounted) {
                state = state.copyWith(files: [...state.files, uploaded]);
              }
            } on AccountFailure catch (error) {
              if (error.type == NetworkFailureType.unauthorized) rethrow;
              failed.add(file.name);
            }
          }
          return failed;
        }) ??
        const [];
  }

  void removeFile(int index) =>
      state = state.copyWith(files: [...state.files]..removeAt(index));

  /// Validates and sends the report, then refreshes Home.
  Future<ReportLogResult> submit(ReportForm form, NumberFormat numbers) async {
    if (state.saving || state.uploading) return ReportLogResult.invalid;
    state = state.copyWith(tried: true);
    if (missing(form).isNotEmpty) return ReportLogResult.invalid;
    final answers = <String, Object>{};
    for (final field in form.fields) {
      final value = state.answers[field.id]?.trim() ?? '';
      if (value.isEmpty) continue;
      answers[field.id] = switch (field.type) {
        ReportFieldType.number => numbers.tryParse(value) ?? 0,
        ReportFieldType.rating => int.tryParse(value) ?? 0,
        _ => value,
      };
    }
    state = state.copyWith(saving: true);
    try {
      final sent = await ref
          .read(liveHomeActionsProvider(target.workspace).notifier)
          .submitReport(
            target.routineId,
            target.date,
            answers,
            files: state.files,
            fileIds: state.imageIds,
          );
      return sent ? ReportLogResult.sent : ReportLogResult.failed;
    } finally {
      if (ref.mounted) state = state.copyWith(saving: false);
    }
  }

  Future<T?> _uploading<T>(Future<T> Function() upload) async {
    state = state.copyWith(uploading: true);
    try {
      return await upload();
    } finally {
      if (ref.mounted) state = state.copyWith(uploading: false);
    }
  }
}
