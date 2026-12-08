import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';

enum ToastType { success, error, warning, info }

class AppToast {
  AppToast._();

  static void show(
    BuildContext context,
    String message, {
    ToastType type = ToastType.info,
    Duration duration = const Duration(seconds: 3),
  }) {
    Color bg;
    IconData icon;

    switch (type) {
      case ToastType.success:
        bg = AppColors.success;
        icon = Icons.check_circle_outline;
        break;
      case ToastType.error:
        bg = AppColors.danger;
        icon = Icons.error_outline;
        break;
      case ToastType.warning:
        bg = AppColors.warning;
        icon = Icons.warning_amber_rounded;
        break;
      case ToastType.info:
        bg = AppColors.navyDark;
        icon = Icons.info_outline;
        break;
    }

    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(icon, color: Colors.white, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(color: Colors.white, fontSize: 13),
              ),
            ),
          ],
        ),
        backgroundColor: bg,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        duration: duration,
      ),
    );
  }
}
