import 'dart:convert';

enum CheckInType {
  yesNo,
  count;

  static CheckInType fromString(String value) {
    for (final type in CheckInType.values) {
      if (type.name == value) return type;
    }
    throw FormatException('未知的打卡类型: $value');
  }
}

abstract class CheckInContext {
  CheckInType get checkInType;

  String serialize() => jsonEncode(toJson());

  Map<String, Object> toJson();

  String toProcessString();

  CheckInContext checkIn(int increment);

  CheckInContext reset();

  double get getProgress;

  bool get isCompleted;

  int get checkInCount;

  static CheckInContext fromString(String serialized) {
    try {
      final decoded = jsonDecode(serialized);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('打卡策略必须是 JSON 对象');
      }
      final typeValue = decoded['type'];
      if (typeValue is! String) {
        throw const FormatException('打卡策略缺少 type');
      }
      switch (CheckInType.fromString(typeValue)) {
        case CheckInType.yesNo:
          final completed = decoded['isCompleted'];
          if (completed is! bool) {
            throw const FormatException('Yes/No 策略状态无效');
          }
          return YesNoCheckInContext(isCompleted: completed);
        case CheckInType.count:
          final target = decoded['targetValue'];
          final current = decoded['currentValue'];
          final unit = decoded['unit'];
          if (target is! int || current is! int || unit is! String) {
            throw const FormatException('Count 策略状态无效');
          }
          return CountCheckInContext(
            targetValue: target,
            currentValue: current,
            unit: unit,
          );
      }
    } on FormatException {
      rethrow;
    } catch (error) {
      throw FormatException('无法解析打卡策略', error);
    }
  }

  static void requirePositiveIncrement(int increment) {
    if (increment <= 0) {
      throw ArgumentError.value(increment, 'increment', '打卡增量必须大于 0');
    }
  }
}

class YesNoCheckInContext extends CheckInContext {
  YesNoCheckInContext({this.isCompleted = false});

  @override
  CheckInType get checkInType => CheckInType.yesNo;

  @override
  bool isCompleted;

  @override
  Map<String, Object> toJson() => {
    'type': checkInType.name,
    'isCompleted': isCompleted,
  };

  @override
  String toProcessString() => '${isCompleted ? 1 : 0}/1';

  @override
  double get getProgress => isCompleted ? 1 : 0;

  @override
  CheckInContext checkIn(int increment) {
    CheckInContext.requirePositiveIncrement(increment);
    isCompleted = true;
    return this;
  }

  @override
  int get checkInCount => isCompleted ? 1 : 0;

  @override
  CheckInContext reset() {
    isCompleted = false;
    return this;
  }
}

class CountCheckInContext extends CheckInContext {
  CountCheckInContext({
    required this.targetValue,
    required this.unit,
    this.currentValue = 0,
  }) {
    if (targetValue <= 0) {
      throw ArgumentError.value(targetValue, 'targetValue', '目标值必须大于 0');
    }
    if (currentValue < 0) {
      throw ArgumentError.value(currentValue, 'currentValue', '当前值不能小于 0');
    }
    if (unit.trim().isEmpty) {
      throw ArgumentError.value(unit, 'unit', '单位不能为空');
    }
  }

  @override
  CheckInType get checkInType => CheckInType.count;

  final int targetValue;
  final String unit;
  int currentValue;

  @override
  bool get isCompleted => currentValue >= targetValue;

  @override
  Map<String, Object> toJson() => {
    'type': checkInType.name,
    'targetValue': targetValue,
    'currentValue': currentValue,
    'unit': unit,
  };

  @override
  String toProcessString() => '$currentValue/$targetValue $unit';

  @override
  double get getProgress => (currentValue / targetValue).clamp(0.0, 1.0);

  @override
  CheckInContext checkIn(int increment) {
    CheckInContext.requirePositiveIncrement(increment);
    currentValue += increment;
    return this;
  }

  @override
  int get checkInCount => currentValue;

  @override
  CheckInContext reset() {
    currentValue = 0;
    return this;
  }
}
