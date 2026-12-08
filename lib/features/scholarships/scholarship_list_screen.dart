import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/responsive_layout.dart';
import '../../shared/widgets/status_badge.dart';
import '../../shared/widgets/custom_button.dart';
import '../../services/supabase_service.dart';
import '../../models/scholarship.dart';
import '../auth/auth_controller.dart';

final scholarshipListProvider = FutureProvider.autoDispose<List<ScholarshipProgram>>((ref) async {
  final authState = ref.watch(authProvider);
  if (!SupabaseService.instance.isInitialized) {
    final ok = await SupabaseService.instance.ensureInitialized();
    if (!ok) {
      throw Exception('Tidak dapat terhubung ke server Supabase. Periksa koneksi internet Anda.');
    }
  }
  final isAdmin = authState.isAdmin;
  return await SupabaseService.instance.listScholarships(
    statusFilter: isAdmin ? null : 'published',
  );
});

class ScholarshipListScreen extends ConsumerStatefulWidget {
  const ScholarshipListScreen({super.key});

  @override
  ConsumerState<ScholarshipListScreen> createState() => _ScholarshipListScreenState();
}

class _ScholarshipListScreenState extends ConsumerState<ScholarshipListScreen> {
  String _selectedCategory = 'Semua';
  String _searchQuery = '';

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    final user = authState.user;
    final scholarshipsAsync = ref.watch(scholarshipListProvider);

    return ResponsiveLayout(
      currentRoute: user?.isAdmin == true ? '/admin-scholarships' : '/scholarships',
      user: user,
      title: user?.isAdmin == true ? 'Kelola Program Beasiswa' : 'Program Beasiswa EduGrant',
      onLogout: () {
        ref.read(authProvider.notifier).signOut();
        context.go('/login');
      },
      actions: [
        if (user?.isAdmin == true)
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: ElevatedButton.icon(
              icon: const Icon(Icons.add, size: 16),
              label: const Text('Buat Program'),
              onPressed: () => context.go('/admin-scholarship-new'),
            ),
          ),
      ],
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    TextField(
                      decoration: const InputDecoration(
                        hintText: 'Cari nama beasiswa, kode, atau penyelenggara...',
                        prefixIcon: Icon(Icons.search, size: 20),
                      ),
                      onChanged: (val) => setState(() => _searchQuery = val.toLowerCase()),
                    ),
                    const SizedBox(height: 12),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          'Semua',
                          'Akademik',
                          'Bantuan Finansial',
                          'Talenta & Inovasi',
                        ].map((cat) {
                          final isSelected = _selectedCategory == cat;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(cat),
                              selected: isSelected,
                              selectedColor: AppColors.primary,
                              labelStyle: TextStyle(
                                color: isSelected ? Colors.white : AppColors.textPrimary,
                                fontSize: 13,
                                fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                              ),
                              onSelected: (_) => setState(() => _selectedCategory = cat),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            scholarshipsAsync.when(
              loading: () => const Center(child: Padding(padding: EdgeInsets.all(40), child: CircularProgressIndicator())),
              error: (err, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Gagal memuat beasiswa: ${err.toString().replaceAll("Exception: ", "")}',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: () => ref.invalidate(scholarshipListProvider),
                        icon: const Icon(Icons.refresh, size: 16),
                        label: const Text('Coba Lagi'),
                      ),
                    ],
                  ),
                ),
              ),
              data: (programs) {
                var filtered = programs;
                if (_selectedCategory != 'Semua') {
                  filtered = filtered
                      .where((p) => p.category.toLowerCase().contains(_selectedCategory.toLowerCase()))
                      .toList();
                }
                if (_searchQuery.isNotEmpty) {
                  filtered = filtered
                      .where((p) =>
                          p.name.toLowerCase().contains(_searchQuery) ||
                          p.organizer.toLowerCase().contains(_searchQuery) ||
                          p.code.toLowerCase().contains(_searchQuery))
                      .toList();
                }

                if (filtered.isEmpty) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(40),
                      child: Text('Tidak ada program beasiswa yang sesuai kriteria pencarian.'),
                    ),
                  );
                }

                return LayoutBuilder(
                  builder: (context, constraints) {
                    final crossAxisCount = constraints.maxWidth > 800 ? 2 : 1;
                    return GridView.builder(
                      itemCount: filtered.length,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: crossAxisCount,
                        crossAxisSpacing: 16,
                        mainAxisSpacing: 16,
                        mainAxisExtent: 300,
                      ),
                      itemBuilder: (context, index) => _buildScholarshipCard(
                        context,
                        filtered[index],
                        isAdmin: user?.isAdmin == true,
                      ),
                    );
                  },
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildScholarshipCard(
    BuildContext context,
    ScholarshipProgram prog, {
    required bool isAdmin,
  }) {
    final scopeLabel = prog.programScope == 'external'
        ? 'Eksternal'
        : (prog.programScope == 'partner' ? 'Mitra' : 'Internal');

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Text(
                          prog.code,
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.primary),
                        ),
                        const SizedBox(width: 8),
                        StatusBadge(label: scopeLabel, type: BadgeType.purple),
                      ],
                    ),
                    StatusBadge.fromStatus(prog.effectiveStatus),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  prog.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.navyDark),
                ),
                const SizedBox(height: 4),
                Text(
                  'Oleh ${prog.organizer}',
                  style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                ),
                const SizedBox(height: 8),
                Text(
                  prog.coverage ?? 'Bantuan Biaya UKT & Tunjangan Pendidikan',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, color: AppColors.success, fontWeight: FontWeight.w600),
                ),
              ],
            ),
            Column(
              children: [
                const Divider(),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Kuota: ${prog.quota} Mahasiswa', style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                    Text(
                      prog.isExpired
                          ? 'Berakhir (${AppFormatters.date(prog.registrationDeadline)})'
                          : 'Batas: ${AppFormatters.date(prog.registrationDeadline)}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: prog.isExpired ? AppColors.textMuted : AppColors.danger,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: CustomButton(
                        label: 'Detail Syarat',
                        variant: ButtonVariant.outline,
                        onPressed: () => context.go('/scholarship-detail/${prog.id}'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: isAdmin
                          ? CustomButton(
                              label: '✏️ Edit Program',
                              onPressed: () => context.go('/admin-scholarship-edit/${prog.id}'),
                            )
                          : CustomButton(
                              label: prog.isOpen ? 'Daftar Sekarang' : 'Tutup / Berakhir',
                              onPressed: prog.isOpen
                                  ? () => context.go('/application?scholarshipId=${prog.id}')
                                  : null,
                            ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
