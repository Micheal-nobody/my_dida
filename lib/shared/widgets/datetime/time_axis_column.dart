import 'package:flutter/material.dart';

class TimeAxisColumn extends StatelessWidget {
  const TimeAxisColumn({
    super.key,
    this.width = 60,
    this.hourHeight = 60,
    this.hourCount = 24,
    this.highlightColor,
    this.labelColor,
    this.labelStyle,
    this.previewTime,
  });

  final double width;
  final double hourHeight;
  final int hourCount;
  final Color? highlightColor;
  final Color? labelColor;
  final TextStyle? labelStyle;
  final DateTime? previewTime;

  String _formatPreviewTime(DateTime time) {
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  @override
  Widget build(BuildContext context) {
    final activeHighlightColor =
        highlightColor ?? Theme.of(context).colorScheme.primary;
    final hours = List<int>.generate(hourCount, (index) => index);
    final labels = hours.map((h) => h.toString().padLeft(2, '0')).toList();
    final totalHeight = hourHeight * hours.length;

    double? previewTop;
    if (previewTime != null) {
      final hourIndex = hours.indexOf(previewTime!.hour);
      if (hourIndex != -1) {
        previewTop =
            (hourIndex * hourHeight) + (previewTime!.minute / 60) * hourHeight;
      }
    }

    final previewLineTop = previewTop == null
        ? null
        : (previewTop - 1).clamp(0.0, totalHeight - 2).toDouble();
    const previewBadgeHeight = 22.0;
    final previewBadgeTop = previewTop == null
        ? null
        : (previewTop - (previewBadgeHeight / 2))
              .clamp(0.0, totalHeight - previewBadgeHeight)
              .toDouble();

    return SizedBox(
      width: width,
      height: totalHeight,
      child: Stack(
        children: [
          Column(
            children: labels.asMap().entries.map((entry) {
              final time = entry.value;

              return Container(
                height: hourHeight,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Center(
                  child: Text(
                    time,
                    style:
                        labelStyle ??
                        TextStyle(
                          fontSize: 14,
                          color:
                              labelColor ??
                              Theme.of(context).colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.normal,
                        ),
                  ),
                ),
              );
            }).toList(),
          ),
          if (previewLineTop != null && previewBadgeTop != null) ...[
            Positioned(
              left: width - 12,
              right: 0,
              top: previewLineTop,
              child: Container(height: 2, color: activeHighlightColor),
            ),
            Positioned(
              left: 4,
              right: 6,
              top: previewBadgeTop,
              child: IgnorePointer(
                child: Container(
                  height: previewBadgeHeight,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: activeHighlightColor,
                    borderRadius: BorderRadius.circular(999),
                    boxShadow: [
                      BoxShadow(
                        color: activeHighlightColor.withValues(alpha: 0.25),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Text(
                    _formatPreviewTime(previewTime!),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onPrimary,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
