enum TaskMutationWarningType { reminderSync, attachmentCleanup }

class TaskMutationWarning {
  const TaskMutationWarning({required this.type, required this.message});

  final TaskMutationWarningType type;
  final String message;
}

class TaskMutationResult {
  TaskMutationResult({
    this.primaryTaskId,
    Map<int, int> revisions = const {},
    List<TaskMutationWarning> warnings = const [],
    this.undo,
  }) : revisions = Map.unmodifiable(revisions),
       warnings = List.unmodifiable(warnings);

  final int? primaryTaskId;
  final Map<int, int> revisions;
  final List<TaskMutationWarning> warnings;
  final TaskMutationUndo? undo;

  Set<int> get affectedTaskIds => revisions.keys.toSet();

  bool get hasWarnings => warnings.isNotEmpty;
}

class TaskMutationUndo {
  TaskMutationUndo({required this.kind, required List<int> taskIds})
    : taskIds = List.unmodifiable(taskIds);

  final String kind;
  final List<int> taskIds;
}
