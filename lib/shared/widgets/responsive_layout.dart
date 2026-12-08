import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/app_colors.dart';
import '../../models/user_profile.dart';

class NavItem {
  final String title;
  final IconData icon;
  final String route;

  const NavItem({
    required this.title,
    required this.icon,
    required this.route,
  });
}

class ResponsiveLayout extends StatelessWidget {
  final String currentRoute;
  final UserProfile? user;
  final Widget child;
  final String title;
  final List<Widget>? actions;
  final VoidCallback? onLogout;

  const ResponsiveLayout({
    super.key,
    required this.currentRoute,
    this.user,
    required this.child,
    required this.title,
    this.actions,
    this.onLogout,
  });

  List<NavItem> get _navItems {
    final isAdmin = user?.isAdmin ?? false;

    if (isAdmin) {
      return const [
        NavItem(title: 'Dashboard Admin', icon: Icons.dashboard_outlined, route: '/admin-dashboard'),
        NavItem(title: 'Kelola Beasiswa', icon: Icons.school_outlined, route: '/admin-scholarships'),
        NavItem(title: 'Data Pendaftar', icon: Icons.people_outline, route: '/admin-applicants'),
        NavItem(title: 'Verifikasi Berkas', icon: Icons.fact_check_outlined, route: '/admin-documents'),
        NavItem(title: 'Penilaian & Ranking', icon: Icons.assessment_outlined, route: '/admin-scoring'),
        NavItem(title: 'Hasil & SK Resmi', icon: Icons.emoji_events_outlined, route: '/admin-results'),
      ];
    } else {
      return const [
        NavItem(title: 'Dashboard', icon: Icons.dashboard_outlined, route: '/student-dashboard'),
        NavItem(title: 'Program Beasiswa', icon: Icons.school_outlined, route: '/scholarships'),
        NavItem(title: 'Rekomendasi', icon: Icons.auto_awesome_outlined, route: '/recommendations'),
        NavItem(title: 'Notifikasi Deadline', icon: Icons.notifications_outlined, route: '/notifications'),
        NavItem(title: 'Dokumen Saya', icon: Icons.description_outlined, route: '/documents'),
        NavItem(title: 'Arsip Berkas', icon: Icons.folder_shared_outlined, route: '/document-vault'),
        NavItem(title: 'Status Pendaftaran', icon: Icons.history_outlined, route: '/application-status'),
        NavItem(title: 'Hasil Seleksi', icon: Icons.emoji_events_outlined, route: '/result'),
      ];
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 900;

        if (isDesktop) {
          return Scaffold(
            body: Row(
              children: [
                _buildSidebar(context),
                Expanded(
                  child: Column(
                    children: [
                      _buildTopBar(context),
                      Expanded(child: child),
                    ],
                  ),
                ),
              ],
            ),
          );
        }

        return Scaffold(
          appBar: AppBar(
            backgroundColor: AppColors.navyDark,
            foregroundColor: Colors.white,
            title: Text(
              title,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            actions: [
              ...?actions,
              if (onLogout != null)
                IconButton(
                  icon: const Icon(Icons.logout, size: 20),
                  tooltip: 'Keluar',
                  onPressed: onLogout,
                ),
            ],
          ),
          drawer: Drawer(
            child: _buildSidebarContent(context, closeDrawerOnTap: true),
          ),
          body: child,
        );
      },
    );
  }

  Widget _buildTopBar(BuildContext context) {
    return Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              title,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppColors.navyDark,
              ),
            ),
          ),
          Row(
            children: [
              ...?actions,
              const SizedBox(width: 12),
              if (user != null) ...[
                CircleAvatar(
                  radius: 18,
                  backgroundColor: AppColors.primaryLight,
                  child: Text(
                    user!.fullName.isNotEmpty ? user!.fullName[0].toUpperCase() : 'U',
                    style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(width: 10),
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user!.fullName,
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                    Text(
                      user!.isAdmin ? 'Administrator' : 'Mahasiswa',
                      style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                    ),
                  ],
                ),
              ],
              const SizedBox(width: 16),
              if (onLogout != null)
                IconButton(
                  icon: const Icon(Icons.logout_rounded, color: AppColors.danger, size: 20),
                  tooltip: 'Keluar',
                  onPressed: onLogout,
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSidebar(BuildContext context) {
    return Container(
      width: 250,
      decoration: const BoxDecoration(color: AppColors.navyDark),
      child: _buildSidebarContent(context, closeDrawerOnTap: false),
    );
  }

  Widget _buildSidebarContent(BuildContext context, {required bool closeDrawerOnTap}) {
    return Column(
      children: [
        Container(
          height: 64,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          alignment: Alignment.centerLeft,
          child: const Row(
            children: [
              Text('🎓 ', style: TextStyle(fontSize: 22)),
              Text(
                'Edu',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 20,
                  letterSpacing: -0.5,
                ),
              ),
              Text(
                'Grant',
                style: TextStyle(
                  color: AppColors.primary,
                  fontWeight: FontWeight.bold,
                  fontSize: 20,
                  letterSpacing: -0.5,
                ),
              ),
            ],
          ),
        ),
        const Divider(color: Color(0xFF1E293B), height: 1),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
            children: _navItems.map((item) {
              final isSelected = currentRoute == item.route;
              return Container(
                margin: const EdgeInsets.only(bottom: 4),
                decoration: BoxDecoration(
                  color: isSelected ? AppColors.primary : Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: ListTile(
                  dense: true,
                  leading: Icon(
                    item.icon,
                    size: 20,
                    color: isSelected ? Colors.white : const Color(0xFF94A3B8),
                  ),
                  title: Text(
                    item.title,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                      color: isSelected ? Colors.white : const Color(0xFF94A3B8),
                    ),
                  ),
                  onTap: () {
                    if (closeDrawerOnTap) {
                      Navigator.of(context).pop();
                    }
                    context.go(item.route);
                  },
                ),
              );
            }).toList(),
          ),
        ),
        Container(
          padding: const EdgeInsets.all(16),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF1E293B),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                const Icon(Icons.shield_outlined, color: AppColors.success, size: 16),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    user?.isAdmin == true ? 'Mode Administrator' : 'Portal Mahasiswa',
                    style: const TextStyle(color: Colors.white70, fontSize: 11),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
