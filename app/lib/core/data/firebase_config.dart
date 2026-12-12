import 'package:firebase_core/firebase_core.dart';

/// Firebase settings come from the build command, not from the code:
///
///   flutter run --dart-define-from-file=firebase.json.local
///
/// with a file like firebase.example.json (copy it, fill it from the
/// Firebase console, Project settings > Your apps). Without it the app runs
/// in demo mode on local data, exactly as before.
///
/// Local emulators: flutter run --dart-define=USE_EMULATORS=true
/// (on an Android emulator add --dart-define=EMULATOR_HOST=10.0.2.2).
class FirebaseConfig {
  static const useEmulators = bool.fromEnvironment('USE_EMULATORS');
  static const emulatorHost =
      String.fromEnvironment('EMULATOR_HOST', defaultValue: 'localhost');
  static const _apiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const _appId = String.fromEnvironment('FIREBASE_APP_ID');
  static const _senderId = String.fromEnvironment('FIREBASE_SENDER_ID');
  static const _projectId =
      String.fromEnvironment('FIREBASE_PROJECT_ID', defaultValue: 'nqder-ai');
  static const _bucket = String.fromEnvironment('FIREBASE_STORAGE_BUCKET');

  /// Same region as the callables (functions/src/index.ts).
  static const region = 'europe-west1';

  static bool get enabled =>
      useEmulators || (_apiKey.isNotEmpty && _appId.isNotEmpty);

  static FirebaseOptions get options => FirebaseOptions(
        // The emulators accept any key; a real project needs the real one.
        apiKey: _apiKey.isEmpty ? 'emulator-key' : _apiKey,
        appId: _appId.isEmpty ? '1:000000000000:web:0000000000000000' : _appId,
        messagingSenderId: _senderId.isEmpty ? '000000000000' : _senderId,
        projectId: _projectId,
        // The emulators need the bucket named; the project default is
        // <project>.firebasestorage.app.
        storageBucket: _bucket.isNotEmpty
            ? _bucket
            : (useEmulators ? '$_projectId.firebasestorage.app' : null),
      );
}
