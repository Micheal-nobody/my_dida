# Checklist

- [x] `custom_date_time_picker.dart` 不再包含“时间段”Tab、`TimeSlotTabWidget`、`TabController`、范围归一化或范围字段
- [x] `CustomDateTimePickerValue` 不再声明或接收 `startDate`、`endDate`、`endTime`、`isAllDay`、`isRange`
- [x] 选择器仍可选择单日期与可选时间点，并保留重复、提醒、通知、关闭和清除能力
- [x] 未选择具体时间时仍按全天单点排期保存
- [x] `TaskScheduleEditor` 与 `TaskDateTimePicker` 已适配新接口，项目不再引用已删除的选择器字段
- [x] 既有时间段任务取消编辑时不变，确认编辑后不再保留结束时间
- [x] 相关单元测试已更新并通过，`flutter analyze` 无本次变更新增的问题
- [x] `goal.md` 已纳入本任务，`summary.md` 已记录用户可感知变化
- [x] 已输出无用文件 / 代码清单，未擅自删除 `time_slot_tab_widget.dart` 或其他残留文件
