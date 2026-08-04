import 'package:isar_community/isar.dart';
import 'package:my_dida/core/di/locator.dart';
import 'package:my_dida/features/checklist/models/checklist_view_preference.dart';

class ChecklistViewPreferenceRepository {
  ChecklistViewPreferenceRepository({Isar? isar})
    : _isar = isar ?? getIt<Isar>();

  final Isar _isar;

  Future<ChecklistViewPreference?> findByChecklistId(int checklistId) => _isar
      .checklistViewPreferences
      .where()
      .checklistIdEqualTo(checklistId)
      .findFirst();

  Future<void> save(ChecklistViewPreference preference) async {
    await _isar.writeTxn(() => _isar.checklistViewPreferences.put(preference));
  }
}
