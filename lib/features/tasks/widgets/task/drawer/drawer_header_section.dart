import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:my_dida/core/constants/dimension_constants.dart';
import 'package:my_dida/core/themes/theme_provider.dart';

class DrawerHeaderSection extends StatelessWidget {
  const DrawerHeaderSection({super.key});

  @override
  Widget build(BuildContext context) {
    final colorTheme = context.theme;

    return InkWell(
      onTap: () {
        Navigator.of(context).pop();
        context.push('/settings');
      },
      child: Container(
        padding: const EdgeInsets.fromLTRB(
          Dimensions.paddingM,
          Dimensions.paddingL,
          Dimensions.paddingM,
          Dimensions.paddingM,
        ),
        decoration: BoxDecoration(
          color: colorTheme.background,
          border: Border(bottom: BorderSide(color: colorTheme.border)),
        ),
        child: Row(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: Dimensions.avatarM,
                  height: Dimensions.avatarM,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade200,
                    borderRadius: BorderRadius.circular(Dimensions.radiusL),
                  ),
                  child: Icon(
                    Icons.account_circle_rounded,
                    size: Dimensions.iconXL,
                    color: colorTheme.textSecondary,
                  ),
                ),
              ],
            ),
            const SizedBox(width: Dimensions.paddingM),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Michel-nobody',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: colorTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '2201389816@qq.com',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: colorTheme.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: colorTheme.textSecondary),
          ],
        ),
      ),
    );
  }
}
