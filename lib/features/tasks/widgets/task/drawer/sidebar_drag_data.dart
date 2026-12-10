import 'package:my_dida/features/checklist/models/checklist_folder.dart';
import 'package:my_dida/features/checklist/models/checklist_ref.dart';

/// 长按进入拖动的延时。
const Duration kSidebarDragDelay = Duration(milliseconds: 500);

/// 长按后松手判定为「原地点击」的位移阈值。
const double kSidebarMenuMoveThreshold = 18.0;

/// 侧边栏自定义区拖动的载荷。
sealed class SidebarDragData {
  const SidebarDragData();
}

class SidebarFolderDragData extends SidebarDragData {
  const SidebarFolderDragData(this.folder);

  final ChecklistFolder folder;
}

class SidebarChecklistDragData extends SidebarDragData {
  const SidebarChecklistDragData({
    required this.checklist,
    required this.originFolderId,
  });

  final ChecklistRef checklist;
  final int? originFolderId;
}
