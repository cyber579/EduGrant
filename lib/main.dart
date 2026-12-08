import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'core/config/supabase_config.dart';
import 'core/theme/app_theme.dart';
import 'core/routing/app_router.dart';
import 'services/supabase_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('id_ID', null);
  await SupabaseConfig.loadSavedConfig();

  if (SupabaseConfig.isConfigured) {
    final initialized = await SupabaseService.instance.ensureInitialized();
    debugPrint(
      initialized
          ? '✅ [EduGrant Flutter] Supabase Client berhasil diinisialisasi.'
          : '⚠️ [EduGrant Flutter] Gagal inisialisasi Supabase: ${SupabaseService.instance.lastInitError ?? "error tidak diketahui"}',
    );
  } else {
    debugPrint('⚠️ [EduGrant Flutter] Konfigurasi Supabase tidak valid; inisialisasi dilewati.');
  }

  runApp(
    const ProviderScope(
      child: EduGrantApp(),
    ),
  );
}

class EduGrantApp extends ConsumerWidget {
  const EduGrantApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    return MaterialApp.router(
      title: 'EduGrant - Pengelolaan Beasiswa',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      routerConfig: router,
    );
  }
}
