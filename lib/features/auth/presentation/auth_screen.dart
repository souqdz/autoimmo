import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/l10n/app_strings.dart';

/// Connexion / inscription par e-mail + mot de passe.
/// Retourne `true` via Navigator.pop si l'utilisateur est connecté.
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _name = TextEditingController();

  bool _isLogin = true;
  bool _loading = false;
  bool _obscure = true;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _name.dispose();
    super.dispose();
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_form.currentState!.validate()) return;
    setState(() => _loading = true);

    final auth = Supabase.instance.client.auth;
    try {
      if (_isLogin) {
        await auth.signInWithPassword(
          email: _email.text.trim(),
          password: _password.text,
        );
        if (mounted) Navigator.of(context).pop(true);
      } else {
        final res = await auth.signUp(
          email: _email.text.trim(),
          password: _password.text,
          data: {'full_name': _name.text.trim()},
        );
        if (!mounted) return;
        if (res.session != null) {
          Navigator.of(context).pop(true);
        } else {
          // Confirmation par e-mail activée côté Supabase.
          setState(() {
            _isLogin = true;
            _loading = false;
          });
          _snack(S.t(context, 'confirm_email'));
        }
      }
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      _snack(e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
      _snack(S.t(context, 'auth_error'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(S.t(context, _isLogin ? 'login' : 'register')),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 12),
            Icon(Icons.home_work_rounded, size: 64, color: scheme.primary),
            const SizedBox(height: 8),
            Text(
              S.t(context, 'app_name'),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: scheme.primary,
                  ),
            ),
            const SizedBox(height: 28),
            Form(
              key: _form,
              child: Column(
                children: [
                  if (!_isLogin) ...[
                    TextFormField(
                      controller: _name,
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(
                        labelText: S.t(context, 'full_name'),
                        prefixIcon: const Icon(Icons.person_outline_rounded),
                      ),
                      validator: (v) => (v == null || v.trim().length < 2)
                          ? S.t(context, 'required_field')
                          : null,
                    ),
                    const SizedBox(height: 14),
                  ],
                  TextFormField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    textDirection: TextDirection.ltr,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(
                      labelText: S.t(context, 'email'),
                      prefixIcon: const Icon(Icons.mail_outline_rounded),
                    ),
                    validator: (v) {
                      final ok = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                          .hasMatch((v ?? '').trim());
                      return ok ? null : S.t(context, 'invalid_email');
                    },
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _password,
                    obscureText: _obscure,
                    textDirection: TextDirection.ltr,
                    onFieldSubmitted: (_) => _submit(),
                    decoration: InputDecoration(
                      labelText: S.t(context, 'password'),
                      prefixIcon: const Icon(Icons.lock_outline_rounded),
                      suffixIcon: IconButton(
                        icon: Icon(_obscure
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined),
                        onPressed: () => setState(() => _obscure = !_obscure),
                      ),
                    ),
                    validator: (v) => (v == null || v.length < 6)
                        ? S.t(context, 'password_short')
                        : null,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _loading ? null : _submit,
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
              child: _loading
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(S.t(context, _isLogin ? 'login' : 'register')),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: _loading ? null : () => setState(() => _isLogin = !_isLogin),
              child: Text(S.t(context, _isLogin ? 'no_account' : 'have_account')),
            ),
          ],
        ),
      ),
    );
  }
}
