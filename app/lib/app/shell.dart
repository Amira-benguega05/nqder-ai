import 'package:flutter/material.dart';

import '../core/l10n/owner_strings.dart';
import '../core/l10n/strings.dart';
import '../core/theme/app_theme.dart';
import '../features/citizen/needs/needs_screen.dart';
import '../features/moderation/moderation_screen.dart';
import '../features/owner/owner_home_screen.dart';
import '../features/auth/sign_in_screen.dart';
import '../core/auth/auth_service.dart';
import '../core/theme/app_icons.dart';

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
        children: const [
          NeedsScreen(),
          RoleGate(role: AppRole.owner, child: OwnerHomeScreen()),
          RoleGate(role: AppRole.moderator, child: ModerationScreen()),
        ],
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: Tokens.line))),
        child: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: (i) => setState(() => _index = i),
          destinations: [
            NavigationDestination(
              icon: const Icon(AppIcons.explore),
              selectedIcon: const Icon(AppIcons.exploreFill, color: Tokens.sea),
              label: s.modeCitizen,
            ),
            NavigationDestination(
              icon: const Icon(AppIcons.venue),
              selectedIcon: const Icon(AppIcons.venueFill, color: Tokens.sea),
              label: s.modeOwner,
            ),
            NavigationDestination(
              icon: const Icon(AppIcons.moderation),
              selectedIcon:
                  const Icon(AppIcons.moderationFill, color: Tokens.sea),
              label: s.modeModerator,
            ),
          ],
        ),
      ),
    );
  }
}
