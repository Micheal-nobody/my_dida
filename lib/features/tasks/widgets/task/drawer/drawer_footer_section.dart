import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:my_dida/core/constants/dimension_constants.dart';
import 'package:my_dida/core/themes/theme_provider.dart';
import 'package:my_dida/features/checklist/widgets/add_checklist_dialog.dart';

class DrawerFooterSection extends StatelessWidget {
  const DrawerFooterSection({super.key});

  @override
  Widget build(BuildContext context) {
    final colorTheme = context.theme;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: Dimensions.paddingM,
        vertical: Dimensions.paddingS,
      ),
      decoration: BoxDecoration(
        color: colorTheme.background,
        border: Border(top: BorderSide(color: colorTheme.border)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(Dimensions.radiusL),
                  onTap: () => _openAddChecklistDialog(context),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: Dimensions.paddingS,
                      vertical: Dimensions.paddingS,
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.add, color: colorTheme.textPrimary),
                        const SizedBox(width: Dimensions.paddingM),
                        Text(
                          '添加清单',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: colorTheme.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Material(
              color: Colors.transparent,
              child: IconButton(
                icon: Icon(
                  Icons.settings_outlined,
                  color: colorTheme.textPrimary,
                ),
                splashRadius: Dimensions.iconL,
                onPressed: () {
                  Navigator.of(context).pop();
                  context.push('/settings');
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openAddChecklistDialog(BuildContext context) {
    Navigator.of(context).pop();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!context.mounted) return;

      showDialog(
        context: context,
        builder: (context) => const AddChecklistDialog(),
      );
    });
  }
}
