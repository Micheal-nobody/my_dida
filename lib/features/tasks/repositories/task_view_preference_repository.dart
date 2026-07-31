import 'package:isar_community/isar.dart';
import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/features/tasks/models/task_view_preference.dart';

class TaskViewPreferenceRepository {
  TaskViewPreferenceRepository({Isar? isar}) : _isar = isar ?? getIt<Isar>();

  final Isar _isar;

  Future<TaskViewPreference?> findByChecklistId(int checklistId) => _isar
      .taskViewPreferences
      .where()
      .checklistIdEqualTo(checklistId)
      .findFirst();

  Future<void> save(TaskViewPreference preference) async {
    await _isar.writeTxn(() => _isar.taskViewPreferences.put(preference));
  }
}
