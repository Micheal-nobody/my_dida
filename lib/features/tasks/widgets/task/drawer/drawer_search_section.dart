import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:my_dida/core/constants/dimension_constants.dart';
import 'package:my_dida/core/themes/theme_provider.dart';

class DrawerSearchSection extends StatelessWidget {
  const DrawerSearchSection({super.key});

  @override
  Widget build(BuildContext context) {
    final colorTheme = context.theme;

    return Padding(
      padding: const EdgeInsets.all(Dimensions.paddingM),
      child: Container(
        height: 40,
        decoration: BoxDecoration(
          color: Colors.grey.shade100,
          borderRadius: BorderRadius.circular(Dimensions.radiusM),
          border: Border.all(color: colorTheme.border),
        ),
        padding: const EdgeInsets.symmetric(horizontal: Dimensions.paddingS),
        child: InkWell(
          onTap: () {
            Navigator.of(context).pop();
            context.push('/search');
          },
          child: Row(
            children: [
              Icon(Icons.search, color: colorTheme.textSecondary, size: 20),
              const SizedBox(width: Dimensions.paddingS),
              Text(
                '搜索',
                style: TextStyle(color: colorTheme.textDisabled, fontSize: 15),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
