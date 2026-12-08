import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';

enum BadgeType {
  success,
  warning,
  danger,
  info,
  neutral,
  purple,
}

class StatusBadge extends StatelessWidget {
  final String label;
  final BadgeType type;
  final IconData? icon;

  const StatusBadge({
    super.key,
    required this.label,
    this.type = BadgeType.neutral,
    this.icon,
  });

  factory StatusBadge.fromStatus(String status) {
    switch (status.toLowerCase()) {
      case 'verified':
      case 'terverifikasi':
      case 'accepted':
      case 'lolos':
      case 'administration_verified':
        return StatusBadge(
          label: _labelFor(status),
          type: BadgeType.success,
          icon: Icons.check_circle_outline,
        );
      case 'revision_required':
      case 'perlu_perbaikan':
      case 'administration_pending':
        return StatusBadge(
          label: _labelFor(status),
          type: BadgeType.warning,
          icon: Icons.warning_amber_rounded,
        );
      case 'rejected':
      case 'tidak_lolos':
        return StatusBadge(
          label: _labelFor(status),
          type: BadgeType.danger,
          icon: Icons.cancel_outlined,
        );
      case 'pending':
      case 'menunggu':
      case 'menunggu_verifikasi':
      case 'submitted':
      case 'in_selection':
        return StatusBadge(
          label: _labelFor(status),
          type: BadgeType.info,
          icon: Icons.hourglass_empty_rounded,
        );
      case 'published':
      case 'buka':
        return const StatusBadge(
          label: 'Dibuka',
          type: BadgeType.success,
          icon: Icons.lock_open,
        );
      case 'closed':
      case 'tutup':
        return const StatusBadge(
          label: 'Ditutup',
          type: BadgeType.danger,
          icon: Icons.lock_outline,
        );
      default:
        return StatusBadge(
          label: status,
          type: BadgeType.neutral,
        );
    }
  }

  static String _labelFor(String status) {
    switch (status.toLowerCase()) {
      case 'verified':
      case 'terverifikasi':
        return 'Terverifikasi';
      case 'revision_required':
      case 'perlu_perbaikan':
        return 'Perlu Perbaikan';
      case 'accepted':
      case 'lolos':
        return 'Lolos Seleksi';
      case 'rejected':
      case 'tidak_lolos':
        return 'Tidak Lolos';
      case 'administration_verified':
        return 'Berkas Lengkap';
      case 'administration_pending':
        return 'Berkas Belum Lengkap';
      case 'submitted':
      case 'menunggu_verifikasi':
        return 'Menunggu Verifikasi';
      case 'in_selection':
        return 'Dalam Penilaian';
      default:
        return status;
    }
  }

  @override
  Widget build(BuildContext context) {
    Color bg;
    Color fg;

    switch (type) {
      case BadgeType.success:
        bg = AppColors.successLight;
        fg = AppColors.success;
        break;
      case BadgeType.warning:
        bg = AppColors.warningLight;
        fg = AppColors.warning;
        break;
      case BadgeType.danger:
        bg = AppColors.dangerLight;
        fg = AppColors.danger;
        break;
      case BadgeType.info:
        bg = AppColors.infoLight;
        fg = AppColors.info;
        break;
      case BadgeType.purple:
        bg = AppColors.purpleLight;
        fg = AppColors.purple;
        break;
      case BadgeType.neutral:
        bg = AppColors.border;
        fg = AppColors.textSecondary;
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: fg.withValues(alpha: 0.3), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: fg),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              color: fg,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
