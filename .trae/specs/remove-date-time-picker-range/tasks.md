# Tasks

- [x] Task 1: 将“移除日期时间选择器时间段能力”纳入 `goal.md` 的直接任务，明确本次只简化选择器与适配层，不迁移任务数据
- [x] Task 2: 精简 `custom_date_time_picker.dart` 的时间段代码
  - [x] SubTask 2.1: 删除 `CustomDateTimePickerValue` 的 `startDate`、`endDate`、`endTime`、`isAllDay`、`isRange` 及对应 `copyWith` 逻辑
  - [x] SubTask 2.2: 删除 `TimeSlotTabWidget` 导入、Tab 控制器、双 Tab 页面和 `_normalizeValue` 中的时间段处理，直接展示 `CalendarWidget`
  - [x] SubTask 2.3: 保留单日期状态更新、确认、关闭和清除行为，确认时直接返回当前单日期值
- [x] Task 3: 适配选择器调用方
  - [x] SubTask 3.1: 更新 `TaskScheduleEditor` 的双向转换，移除范围字段读写，以 `startTime == null` 判定全天，结果不再写入 `endTime`
  - [x] SubTask 3.2: 更新 `TaskDateTimePicker` 中已失效的范围字段引用，保持新任务单日期排期流程可用
- [x] Task 4: 更新测试并完成验证
  - [x] SubTask 4.1: 更新 `custom_date_time_picker_test.dart` 与 `task_schedule_editor_adapter_test.dart`，删除范围结果断言，覆盖时间点、全天、清除及既有时间段任务转为单点保存的行为
  - [x] SubTask 4.2: 运行相关单元测试与 `flutter analyze`，修复本次变更引入的问题
  - [x] SubTask 4.3: 在 `summary.md` 记录用户可感知的“任务日期时间选择器不再支持时间段编辑”变化
- [x] Task 5: 输出重构后的无用文件 / 代码清单，至少核对 `time_slot_tab_widget.dart` 是否已无引用；仅列出，不擅自删除

# Task Dependencies

- Task 2、Task 3 依赖 Task 1
- Task 3 依赖 Task 2 中确定的新内部接口
- Task 4 依赖 Task 2、Task 3
- Task 5 依赖 Task 2、Task 3
