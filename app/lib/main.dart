import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'app/app.dart';
import 'core/auth/auth_service.dart';
import 'core/auth/firebase_auth_service.dart';
import 'core/data/firebase_config.dart';
import 'core/data/fixture_repository.dart';
import 'core/data/remote_repository.dart';

/// With Firebase settings (see FirebaseConfig): real sign-in and the M2
/// callables. Without them: demo mode on local data, as before.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (!FirebaseConfig.enabled) {
    runApp(NqderApp(repository: FixtureRepository(), auth: DemoAuthService()));
    return;
  }

  await Firebase.initializeApp(options: FirebaseConfig.options);
  if (FirebaseConfig.useEmulators) {
    final host = FirebaseConfig.emulatorHost;
    await FirebaseAuth.instance.useAuthEmulator(host, 9099);
    FirebaseFunctions.instanceFor(region: FirebaseConfig.region)
        .useFunctionsEmulator(host, 5001);
  }
  final auth = FirebaseAuthService();
  await auth.start();
  runApp(NqderApp(repository: RemoteRepository(), auth: auth));
}
