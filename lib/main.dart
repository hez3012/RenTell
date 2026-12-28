import 'package:flutter/material.dart';

import 'app/app.dart';
import 'app/state/app_session.dart';
import 'data/repositories/mock/mock_auth_repository.dart';
import 'data/repositories/mock/mock_database.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  final MockDatabase database = MockDatabase();
  final AppSession session = AppSession(
    authRepository: MockAuthRepository(database),
  );
  session.bootstrap();

  runApp(RenTellApp(session: session, database: database));
}
