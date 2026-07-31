class DidaCsvParser {
  /// 解析 CSV 文本为行和字段列表
  static List<List<String>> parseCsv(String csvText) {
    final List<List<String>> result = [];
    List<String> currentRow = [];
    final StringBuffer currentField = StringBuffer();
    bool inQuotes = false;

    final startIndex = csvText.startsWith('\uFEFF') ? 1 : 0;
    for (int i = startIndex; i < csvText.length; i++) {
      final String char = csvText[i];

      if (inQuotes) {
        if (char == '"') {
          if (i + 1 < csvText.length && csvText[i + 1] == '"') {
            currentField.write('"');
            i++;
          } else {
            inQuotes = false;
          }
        } else {
          currentField.write(char);
        }
      } else {
        if (char == '"') {
          inQuotes = true;
        } else if (char == ',') {
          currentRow.add(currentField.toString());
          currentField.clear();
        } else if (char == '\r') {
          // Ignore
        } else if (char == '\n') {
          currentRow.add(currentField.toString());
          currentField.clear();
          result.add(currentRow);
          currentRow = [];
        } else {
          currentField.write(char);
        }
      }
    }

    if (currentRow.isNotEmpty || currentField.isNotEmpty) {
      currentRow.add(currentField.toString());
      result.add(currentRow);
    }

    return result;
  }

  /// 解析时间并转换
  static DateTime? parseDateTime(String dateStr) {
    if (dateStr.isEmpty) return null;
    try {
      String formatted = dateStr;
      final offsetReg = RegExp(r'([+-])(\d{2})(\d{2})$');
      if (offsetReg.hasMatch(dateStr)) {
        formatted = dateStr.replaceAllMapped(offsetReg, (match) {
          return '${match.group(1)}${match.group(2)}:${match.group(3)}';
        });
      }
      return DateTime.parse(formatted).toLocal();
    } catch (_) {
      return null;
    }
  }

  /// 将滴答清单的优先级解析为对应 TaskPriority 枚举的下标 index (0: none, 1: low, 2: medium, 3: high)
  static int parsePriorityIndex(String priorityStr) {
    switch (priorityStr) {
      case '1':
        return 1; // TaskPriority.low
      case '3':
        return 2; // TaskPriority.medium
      case '5':
        return 3; // TaskPriority.high
      case '0':
      default:
        return 0; // TaskPriority.none
    }
  }

  /// 标签解析
  static List<String> parseTags(String tagsStr) {
    if (tagsStr.isEmpty) return [];
    return tagsStr
        .split(RegExp(r'[,\s]+'))
        .map((t) => t.trim())
        .where((t) => t.isNotEmpty)
        .toList();
  }
}
