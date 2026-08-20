import 'package:flutter/material.dart';

/// 通用图标常量，避免在多个地方重复定义相同的图标
class IconConstants {
  /// 习惯图标列表
  static const List<Map<String, dynamic>> habitIcons = [
    {'name': 'star', 'icon': Icons.star, 'label': '星星', 'color': Colors.amber},
    {'name': 'brush', 'icon': Icons.brush, 'label': '刷牙', 'color': Colors.blue},
    {
      'name': 'fitness',
      'icon': Icons.fitness_center,
      'label': '健身',
      'color': Colors.orange,
    },
    {'name': 'book', 'icon': Icons.book, 'label': '阅读', 'color': Colors.green},
    {
      'name': 'water',
      'icon': Icons.water_drop,
      'label': '喝水',
      'color': Colors.cyan,
    },
    {
      'name': 'sleep',
      'icon': Icons.bedtime,
      'label': '睡觉',
      'color': Colors.purple,
    },
    {
      'name': 'food',
      'icon': Icons.restaurant,
      'label': '吃饭',
      'color': Colors.red,
    },
    {
      'name': 'meditation',
      'icon': Icons.self_improvement,
      'label': '冥想',
      'color': Colors.indigo,
    },
    {
      'name': 'walk',
      'icon': Icons.directions_walk,
      'label': '散步',
      'color': Colors.teal,
    },
    {
      'name': 'music',
      'icon': Icons.music_note,
      'label': '音乐',
      'color': Colors.pink,
    },
    {
      'name': 'work',
      'icon': Icons.work,
      'label': '工作',
      'color': Colors.blueGrey,
    },
    {
      'name': 'study',
      'icon': Icons.school,
      'label': '学习',
      'color': Colors.brown,
    },
    {
      'name': 'exercise',
      'icon': Icons.sports_gymnastics,
      'label': '运动',
      'color': Colors.deepOrange,
    },
    {
      'name': 'coffee',
      'icon': Icons.coffee,
      'label': '咖啡',
      'color': Colors.deepPurple,
    },
    {
      'name': 'heart',
      'icon': Icons.favorite,
      'label': '爱心',
      'color': Colors.redAccent,
    },
  ];

  /// 根据名称获取图标
  static IconData? getIconByName(String name) {
    const iconList = habitIcons;
    final iconData = iconList.firstWhere(
      (icon) => icon['name'] == name,
      orElse: () => iconList.first,
    );
    return iconData['icon'] as IconData?;
  }
}
