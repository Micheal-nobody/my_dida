class ChecklistDeletedEvent {
  ChecklistDeletedEvent({
    required this.checklistId,
  });
  final int checklistId;
}

class ChecklistRestoredEvent {
  ChecklistRestoredEvent({
    required this.checklistId,
    required this.affectedTaskIds,
  });
  final int checklistId;
  final List<int> affectedTaskIds;
}
