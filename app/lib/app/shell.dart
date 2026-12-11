import 'package:flutter/material.dart';

import '../core/l10n/owner_strings.dart';
import '../core/l10n/strings.dart';
import '../core/theme/app_theme.dart';
import '../features/citizen/needs/needs_screen.dart';
import '../features/moderation/moderation_screen.dart';
import '../features/owner/owner_home_screen.dart';

/// One app, three modes (spec page 1): citizen, establishment and a minimal
/// moderator view. Roles are enforced by the backend, not by this switch.
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: const [NeedsScreen(), OwnerHomeScreen(), ModerationScreen()],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        backgroundColor: Tokens.surface,
        indicatorColor: Tokens.seaWash,
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.travel_explore_outlined),
            selectedIcon:
                const Icon(Icons.travel_explore_rounded, color: Tokens.sea),
            label: s.modeCitizen,
          ),
          NavigationDestination(
            icon: const Icon(Icons.storefront_outlined),
            selectedIcon:
                const Icon(Icons.storefront_rounded, color: Tokens.sea),
            label: s.modeOwner,
          ),
          NavigationDestination(
            icon: const Icon(Icons.fact_check_outlined),
            selectedIcon:
                const Icon(Icons.fact_check_rounded, color: Tokens.sea),
            label: s.modeModerator,
          ),
        ],
      ),
    );
  }
}
