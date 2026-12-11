import 'package:flutter/material.dart';

import 'app/app.dart';
import 'core/data/fixture_repository.dart';

/// Swap FixtureRepository for the backend implementation from M2 when the
/// callable APIs are ready. Nothing else in the app needs to change.
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(NqderApp(repository: FixtureRepository()));
}
