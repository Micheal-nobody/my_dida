import 'package:isar_community/isar.dart';
import 'package:my_dida/shared/models/base_entity.dart';

part 'task_notification.g.dart';

@Collection()
class TaskNotification extends BaseEntity {
  TaskNotification({required this.taskId, required this.notificationId});

  @Index()
  int taskId;

  @Index(unique: true)
  int notificationId;
}
