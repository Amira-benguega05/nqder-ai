import 'package:flutter/material.dart';

import '../../core/auth/auth_service.dart';
import '../../core/l10n/owner_strings.dart';
import '../../core/l10n/strings.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_icons.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';

/// Shows [child] only to a signed-in user with [role]; otherwise the
/// sign-in screen for that role. The server checks the role again on every
/// call: this gate is for the interface, not for security.
class RoleGate extends StatelessWidget {
  const RoleGate({super.key, required this.role, required this.child});
  final AppRole role;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final auth = AppScope.of(context).auth;
    return ListenableBuilder(
      listenable: auth,
      builder: (context, _) =>
          auth.has(role) ? child : SignInScreen(role: role),
    );
  }
}

/// App bar action to leave the owner or moderator space.
class SignOutButton extends StatelessWidget {
  const SignOutButton({super.key});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return IconButton(
      tooltip: s.signOut,
      icon: const Icon(AppIcons.signOut),
      onPressed: () => AppScope.of(context).auth.signOut(),
    );
  }
}

class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key, required this.role});
  final AppRole role;

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _hidden = true;
  bool _busy = false;
  bool _tried = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  bool get _emailOk =>
      RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(_email.text.trim());

  String _roleName(S s) =>
      widget.role == AppRole.owner ? s.roleOwner : s.roleModerator;

  Future<void> _run(Future<void> Function() action) async {
    final s = S.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } on AuthFailure catch (e) {
      if (mounted)
        setState(() => _error = s.authError(e.code, role: _roleName(s)));
    } catch (_) {
      if (mounted) setState(() => _error = s.authError('unknown'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _submit() {
    setState(() => _tried = true);
    if (!_emailOk || _password.text.isEmpty) return;
    final auth = AppScope.of(context).auth;
    _run(() => auth.signIn(_email.text, _password.text, widget.role));
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final t = Theme.of(context).textTheme;
    final auth = AppScope.of(context).auth;
    final owner = widget.role == AppRole.owner;

    return NqderPage(
      title: owner ? s.signInOwnerTitle : s.signInModTitle,
      large: true,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
            Space.xxl, Space.s, Space.xxl, Space.xxxl),
        children: [
          Text(owner ? s.signInOwnerIntro : s.signInModIntro,
              style: t.bodyLarge?.copyWith(color: Tokens.inkSoft)),
          const SizedBox(height: Space.xxl),
          if (auth.isDemo) ...[
            Container(
              padding: const EdgeInsets.all(Space.l),
              decoration: BoxDecoration(
                  color: Tokens.sand,
                  borderRadius: BorderRadius.circular(Tokens.radiusM)),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(AppIcons.demo, color: Tokens.inkSoft),
                  const SizedBox(width: Space.m),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.demoModeTitle, style: t.titleMedium),
                        const SizedBox(height: 2),
                        Text(s.demoModeBody, style: t.bodyMedium),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: Space.xl),
            FilledButton.icon(
              onPressed:
                  _busy ? null : () => _run(() => auth.signInDemo(widget.role)),
              icon: const Icon(AppIcons.next),
              label: Text(s.continueDemo),
            ),
          ] else
            AutofillGroup(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    textInputAction: TextInputAction.next,
                    autocorrect: false,
                    textDirection: TextDirection.ltr,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: s.emailLabel,
                      prefixIcon: const Icon(AppIcons.mail),
                      errorText: _tried && !_emailOk ? s.emailInvalid : null,
                    ),
                  ),
                  const SizedBox(height: Space.m),
                  TextField(
                    controller: _password,
                    obscureText: _hidden,
                    autofillHints: const [AutofillHints.password],
                    textInputAction: TextInputAction.done,
                    textDirection: TextDirection.ltr,
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (_) => _submit(),
                    decoration: InputDecoration(
                      labelText: s.passwordLabel,
                      prefixIcon: const Icon(AppIcons.lockOutline),
                      errorText: _tried && _password.text.isEmpty
                          ? s.passwordRequired
                          : null,
                      suffixIcon: IconButton(
                        tooltip: _hidden ? s.showPassword : s.hidePassword,
                        icon: Icon(_hidden ? AppIcons.eye : AppIcons.eyeSlash),
                        onPressed: () => setState(() => _hidden = !_hidden),
                      ),
                    ),
                  ),
                  const SizedBox(height: Space.xl),
                  FilledButton(
                    onPressed: _busy ? null : _submit,
                    child: _busy
                        ? Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2.5, color: Colors.white)),
                              const SizedBox(width: Space.m),
                              Text(s.signingIn),
                            ],
                          )
                        : Text(s.signIn),
                  ),
                ],
              ),
            ),
          if (_error != null) ...[
            const SizedBox(height: Space.l),
            Semantics(
              liveRegion: true,
              child: Container(
                padding: const EdgeInsets.all(Space.l),
                decoration: BoxDecoration(
                    color: Tokens.noBg,
                    borderRadius: BorderRadius.circular(Tokens.radiusM)),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(AppIcons.info, color: Tokens.noFg),
                    const SizedBox(width: Space.m),
                    Expanded(
                        child: Text(_error!,
                            style: const TextStyle(
                                color: Tokens.noFg,
                                fontSize: 15,
                                height: 1.4))),
                  ],
                ),
              ),
            ),
          ],
          if (!auth.isDemo && auth.user != null && !auth.user!.isGuest) ...[
            const SizedBox(height: Space.xl),
            Text(s.signedInAs(auth.user!.email ?? auth.user!.uid),
                style: t.bodyMedium),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                  onPressed: () => auth.signOut(), child: Text(s.signOut)),
            ),
          ],
        ],
      ),
    );
  }
}
