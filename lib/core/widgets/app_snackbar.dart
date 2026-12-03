import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

enum AppSnackType { success, error, info }

/// Snackbar bergaya JAHRIS: kartu mengambang dengan ikon berwarna sesuai
/// jenis pesan. Warna, radius, dan posisi mengikuti `snackBarTheme`.
void showAppSnackBar(
  BuildContext context,
  String message, {
  AppSnackType type = AppSnackType.info,
}) {
  final (icon, color) = switch (type) {
    AppSnackType.success => (Icons.check_circle_rounded, AppColors.success),
    AppSnackType.error => (Icons.error_rounded, AppColors.danger),
    AppSnackType.info => (Icons.info_rounded, AppColors.info),
  };
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 3),
        content: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.16),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: AppSpacing.compact),
            Expanded(child: Text(message)),
          ],
        ),
      ),
    );
}
