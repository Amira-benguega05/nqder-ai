import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../core/data/repository.dart';
import '../core/l10n/strings.dart';
import '../core/state/app_state.dart';
import '../core/theme/app_theme.dart';
import '../core/widgets/common.dart';
import 'shell.dart';
import '../core/auth/auth_service.dart';

class NqderApp extends StatefulWidget {
  const NqderApp(
      {super.key,
      required this.repository,
      this.auth,
      this.initialLanguage = 'fr'});
  final NqderRepository repository;

  /// Firebase sign-in when configured; demo accounts otherwise.
  final AuthService? auth;
  final String initialLanguage;

  @override
  State<NqderApp> createState() => _NqderAppState();
}

class _NqderAppState extends State<NqderApp> {
  late final locale = LocaleController(widget.initialLanguage);
  final profile = ProfileController();
  final changes = DataChanges();
  late final AuthService auth = widget.auth ?? DemoAuthService();
  late Future<Registry> _registry = _loadRegistry();

  Future<Registry> _loadRegistry() async {
    final r = widget.repository;
    final features = await r.features();
    final areas = await r.areas();
    final categories = await r.categories();
    return Registry(features: features, areas: areas, categories: categories);
  }

  @override
  void dispose() {
    locale.dispose();
    profile.dispose();
    changes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Locale>(
      valueListenable: locale,
      builder: (context, current, _) => FutureBuilder<Registry>(
        future: _registry,
        builder: (context, snap) {
          final Widget home;
          if (snap.hasData) {
            home = const AppShell();
          } else if (snap.hasError) {
            home = Scaffold(
              body: Center(
                child: ErrorView(
                    onRetry: () => setState(() => _registry = _loadRegistry())),
              ),
            );
          } else {
            home = const Scaffold(body: Center(child: LoadingView()));
          }

          final app = MaterialApp(
            title: 'Nqder AI',
            debugShowCheckedModeBanner: false,
            theme: buildTheme(),
            locale: current,
            supportedLocales: [for (final l in supportedLanguages) Locale(l)],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: home,
          );

          if (!snap.hasData) return app;
          return AppScope(
            repository: widget.repository,
            locale: locale,
            profile: profile,
            registry: snap.data!,
            changes: changes,
            auth: auth,
            child: app,
          );
        },
      ),
    );
  }
}
