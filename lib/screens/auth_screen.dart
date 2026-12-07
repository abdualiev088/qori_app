import 'package:flutter/material.dart';

import '../data/auth_api.dart';
import '../theme/tokens.dart';
import '../widgets/auth_widgets.dart';
import 'account_screen.dart';
import '../l10n/l10n.dart';
import '../widgets/press_scale.dart';

enum _Step { email, password, create }

/// Sign in or create an account, email first: one field, then the app shows
/// the password step for a known email or the sign-up step for a new one,
/// so nobody has to pick between "sign in" and "create account".
///
/// Once signed in, the account page takes this screen's place (so Back
/// from it returns to where sign-in was opened), and the route completes with `true`.
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key, required this.api});

  final AuthApi api;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  _Step _step = _Step.email;
  final _email = TextEditingController();
  final _name = TextEditingController();
  final _password = TextEditingController();
  final _passwordFocus = FocusNode();
  bool _tried = false;
  /// Which button is waiting on the server ('continue', 'submit', 'apple',
  /// 'google', 'forgot'), so only that one shows the spinner.
  _Busy? _busy;
  bool get _loading => _busy != null;

  /// What the server rejected, shown under that field until the user types again.
  ({String field, String message})? _server;

  String? _serverError(String field) => _server?.field == field ? _server!.message : null;

  String? get _emailError => (_tried ? validateEmail(context.l10n, _email.text) : null) ?? _serverError('email');
  String? get _nameError => (_tried && _name.text.trim().isEmpty ? context.l10n.enterName : null) ?? _serverError('name');
  String? get _passwordError {
    if (_tried && _password.text.isEmpty) return context.l10n.enterPassword;
    if (_tried && _step == _Step.create && _password.text.length < 8) return context.l10n.passwordMin8;
    return _serverError('password');
  }

  void _edited(String _) => setState(() => _server = null);

  /// Runs a server call with the spinner on. A rejected field gets its message
  /// next to it; anything else (offline, server down) shows a snackbar.
  /// Returns whether the call succeeded.
  Future<bool> _call(_Busy which, Future<void> Function() call) async {
    setState(() {
      _busy = which;
      _server = null;
    });
    try {
      await call();
      return true;
    } on SignInCancelled {
      return false;
    } on ApiException catch (e) {
      if (!mounted) return false;
      final field = ['name', 'email', 'password'].where((f) => e.field(f) != null).firstOrNull;
      if (field != null) {
        setState(() => _server = (field: field, message: e.field(field)!));
      } else if (e.code == 'invalid_credentials') {
        setState(() => _server = (field: 'password', message: e.message));
      } else {
        _snack(e.message);
      }
      return false;
    } catch (e, stack) {
      // Never fail silently: anything unexpected still gets a message.
      debugPrint('Sign-in failed: $e\n$stack');
      if (mounted) _snack(context.l10n.somethingWrong);
      return false;
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  void _snack(String message) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message), behavior: SnackBarBehavior.floating));

  Future<void> _continue() async {
    if (_loading) return;
    setState(() => _tried = true);
    if (_emailError != null) return;
    late bool exists;
    if (!await _call(_Busy.next, () async => exists = await widget.api.accountExists(_email.text.trim())) || !mounted) return;
    setState(() {
      _tried = false;
      _step = exists ? _Step.password : _Step.create;
    });
  }

  Future<void> _submit() async {
    if (_loading) return;
    setState(() => _tried = true);
    if (_passwordError != null || (_step == _Step.create && _nameError != null)) return;
    FocusScope.of(context).unfocus();
    final email = _email.text.trim();
    final ok = await _call(_Busy.next, () => _step == _Step.create
        ? widget.api.createAccount(name: _name.text.trim(), email: email, password: _password.text)
        : widget.api.signIn(email: email, password: _password.text));
    if (ok && mounted) _signedIn();
  }

  Future<void> _social(_Busy which, Future<void> Function() call) async {
    if (_loading) return;
    if (await _call(which, call) && mounted) _signedIn();
  }

  void _signedIn() {
    final navigator = Navigator.of(context);
    if (!widget.api.signedIn) {
      navigator.pop(true);
      return;
    }
    navigator.pushReplacement(MaterialPageRoute<void>(builder: (_) => AccountScreen(api: widget.api)), result: true);
  }

  Future<void> _forgot() async {
    if (_loading) return;
    final email = _email.text.trim();
    if (await _call(_Busy.forgot, () => widget.api.sendPasswordReset(email)) && mounted) _snack(context.l10n.resetLinkSent(email));
  }

  void _back() => setState(() {
        _step = _Step.email;
        _tried = false;
        _server = null;
        _password.clear();
      });

  @override
  void dispose() {
    for (final c in [_email, _name, _password]) {
      c.dispose();
    }
    _passwordFocus.dispose();
    super.dispose();
  }

  /// The email, shown as a chip with a way to change it.
  Widget _emailChip() => Container(
        padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE1E6EC)),
        ),
        child: Row(children: [
          const Icon(Icons.mail_outline_rounded, size: 20, color: HColors.inkMuted),
          const SizedBox(width: 10),
          Expanded(
            child: Text(_email.text.trim(),
                overflow: TextOverflow.ellipsis, style: HText.inter(size: 16, weight: FontWeight.w500)),
          ),
          PressScale.passive(child: TextButton(
            onPressed: _back,
            style: TextButton.styleFrom(foregroundColor: HColors.accentDeep, minimumSize: const Size(44, 40)),
            child: Text(context.l10n.change, style: HText.inter(size: 14, weight: FontWeight.w600, color: HColors.accentDeep)),
          )),
        ]),
      );

  Widget _emailStep() => Column(key: const ValueKey(_Step.email), children: [
        AutofillGroup(
          child: AuthField(
            label: context.l10n.email,
            hint: context.l10n.emailHint,
            icon: Icons.mail_outline_rounded,
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email, AutofillHints.username],
            textInputAction: TextInputAction.go,
            error: _emailError,
            onChanged: _edited,
            onSubmitted: (_) => _continue(),
          ),
        ),
        const SizedBox(height: 20),
        PrimaryButton(label: context.l10n.continueLabel, loading: _busy == _Busy.next, onPressed: _continue),
        const SizedBox(height: 28),
        OrDivider(text: context.l10n.orWord),
        const SizedBox(height: 20),
        AppleButton(
            label: context.l10n.continueApple,
            loading: _busy == _Busy.apple,
            onPressed: () => _social(_Busy.apple, widget.api.signInWithApple)),
        const SizedBox(height: 12),
        GoogleButton(
            label: context.l10n.continueGoogle,
            loading: _busy == _Busy.google,
            onPressed: () => _social(_Busy.google, widget.api.signInWithGoogle)),
      ]);

  Widget _passwordStep() {
    final create = _step == _Step.create;
    return AutofillGroup(
      key: ValueKey(_step),
      child: Column(children: [
        _emailChip(),
        const SizedBox(height: 20),
        if (create) ...[
          AuthField(
            label: context.l10n.name,
            hint: context.l10n.yourName,
            icon: Icons.person_outline_rounded,
            controller: _name,
            autofocus: true,
            autofillHints: const [AutofillHints.name],
            capitalization: TextCapitalization.words,
            error: _nameError,
            onChanged: _edited,
            onSubmitted: (_) => _passwordFocus.requestFocus(),
          ),
          const SizedBox(height: 16),
        ],
        AuthField(
          label: context.l10n.password,
          hint: create ? context.l10n.createPassword : context.l10n.yourPassword,
          icon: Icons.lock_outline_rounded,
          controller: _password,
          focusNode: _passwordFocus,
          autofocus: !create,
          password: true,
          autofillHints: [create ? AutofillHints.newPassword : AutofillHints.password],
          textInputAction: TextInputAction.go,
          error: _passwordError,
          onChanged: _edited,
          onSubmitted: (_) => _submit(),
          trailingLabel: create
              ? null
              : PressScale(
                  onTap: _forgot,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: ButtonLabel(
                      label: context.l10n.forgotPassword,
                      loading: _busy == _Busy.forgot,
                      gap: 6,
                      style: HText.inter(size: 14, weight: FontWeight.w600, color: HColors.accentDeep),
                    ),
                  ),
                ),
        ),
        if (create && _passwordError == null) PasswordRules(password: _password.text),
        const SizedBox(height: 24),
        PrimaryButton(label: create ? context.l10n.createAccount : context.l10n.signIn, loading: _busy == _Busy.next, onPressed: _submit),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final (title, subtitle) = switch (_step) {
      _Step.email => (context.l10n.authEmailTitle, context.l10n.authEmailBody),
      _Step.password => (context.l10n.authPasswordTitle, context.l10n.authPasswordBody),
      _Step.create => (context.l10n.authCreateTitle, context.l10n.authCreateBody),
    };
    return Scaffold(
      body: AuthBackground(
        child: SafeArea(
          child: GestureDetector(
            onTap: () => FocusScope.of(context).unfocus(),
            child: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 110),
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: GlassBackButton(onTap: _step == _Step.email ? () => Navigator.of(context).pop() : _back),
                ),
                const SizedBox(height: 16),
                AuthHero(title: title, subtitle: subtitle, speaking: _step != _Step.email),
                const SizedBox(height: 28),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  switchInCurve: const Cubic(0.32, 0.72, 0, 1),
                  switchOutCurve: Curves.easeIn,
                  transitionBuilder: (child, a) => FadeTransition(
                    opacity: a,
                    child: SlideTransition(
                      position: Tween(begin: const Offset(0.06, 0), end: Offset.zero).animate(a),
                      child: child,
                    ),
                  ),
                  child: _step == _Step.email ? _emailStep() : _passwordStep(),
                ),
                const SizedBox(height: 28),
                const TermsFooter(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The buttons on this screen that can wait on the server.
enum _Busy { next, apple, google, forgot }
