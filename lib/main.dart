import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/app.dart';
import 'app/state/app_session.dart';
import 'core/config/app_config.dart';
import 'data/repositories/mock/mock_auth_repository.dart';
import 'data/repositories/mock/mock_database.dart';
import 'data/repositories/supabase/supabase_auth_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (AppConfig.useSupabase) {
    await Supabase.initialize(
      url: AppConfig.supabaseUrl,
      publishableKey: AppConfig.supabaseAnonKey,
      authOptions: const FlutterAuthClientOptions(
        authFlowType: AuthFlowType.pkce,
      ),
    );
    final AppSession session = AppSession(
      authRepository: SupabaseAuthRepository(Supabase.instance.client),
      demoMode: false,
    );
    session.bootstrap();
    runApp(RenTellApp(session: session));
    return;
  }

  // Offline mock preview fallback when SUPABASE_URL / SUPABASE_ANON_KEY are
  // not provided at build time. Demo shortcuts exist only in this mode.
  final MockDatabase database = MockDatabase();
  final AppSession session = AppSession(
    authRepository: MockAuthRepository(database),
  );
  session.bootstrap();
  runApp(RenTellApp(session: session, database: database));
}
