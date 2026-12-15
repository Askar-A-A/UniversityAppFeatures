import 'package:client/features/auth/auth_api.dart';
import 'package:client/features/auth/auth_controller.dart';
import 'package:material_ui/material_ui.dart';

/// Sign in or create an account with email and password.
/// Closes with true on success.
class EmailAuthScreen extends StatefulWidget {
  const EmailAuthScreen({super.key});

  @override
  State<EmailAuthScreen> createState() => _EmailAuthScreenState();
}

class _EmailAuthScreenState extends State<EmailAuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _username = TextEditingController();
  final _password = TextEditingController();

  /// false = "Sign in", true = "Create account".
  bool _creating = false;
  bool _busy = false;
  bool _showPassword = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return; // a second tap while waiting does nothing
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final auth = AuthScope.read(context);
    try {
      if (_creating) {
        await auth.signUp(
          email: _email.text.trim(),
          username: _username.text.trim(),
          password: _password.text,
        );
      } else {
        await auth.signIn(email: _email.text.trim(), password: _password.text);
      }
      if (mounted) Navigator.of(context).pop(true);
    } on AuthException catch (e) {
      _showError(e.message); // wrong password, email taken...
    } catch (_) {
      _showError('No connection to the server. Try again.');
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = message;
    });
  }

  @override
  Widget build(BuildContext context) {
    final title = _creating ? 'Create account' : 'Sign in';
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                decoration: const InputDecoration(
                  labelText: 'Email',
                  border: OutlineInputBorder(),
                ),
                validator: checkEmail,
              ),
              if (_creating) ...[
                const SizedBox(height: 12),
                TextFormField(
                  controller: _username,
                  autofillHints: const [AutofillHints.newUsername],
                  decoration: const InputDecoration(
                    labelText: 'Username',
                    helperText: '3–30 characters: letters, digits, _',
                    border: OutlineInputBorder(),
                  ),
                  validator: checkUsername,
                ),
              ],
              const SizedBox(height: 12),
              TextFormField(
                controller: _password,
                obscureText: !_showPassword,
                autofillHints: [
                  _creating
                      ? AutofillHints.newPassword
                      : AutofillHints.password,
                ],
                decoration: InputDecoration(
                  labelText: 'Password',
                  helperText: _creating ? 'At least 8 characters' : null,
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    tooltip: _showPassword ? 'Hide password' : 'Show password',
                    onPressed: () =>
                        setState(() => _showPassword = !_showPassword),
                    icon: Icon(
                      _showPassword ? Icons.visibility_off : Icons.visibility,
                    ),
                  ),
                ),
                validator: (v) => checkPassword(v, creating: _creating),
                onFieldSubmitted: (_) => _submit(),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _busy ? null : _submit,
                child: _busy
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(title),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: _busy
                    ? null
                    : () => setState(() {
                        _creating = !_creating;
                        _error = null;
                      }),
                child: Text(
                  _creating
                      ? 'I already have an account'
                      : 'New here? Create an account',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// The same rules as the server (docs/api/auth.md), so most mistakes are
// shown at once, without a request. null = OK.

String? checkEmail(String? text) {
  final t = text?.trim() ?? '';
  if (t.isEmpty) return 'Enter your email';
  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(t)) {
    return 'This does not look like an email';
  }
  return null;
}

String? checkUsername(String? text) {
  final t = text?.trim() ?? '';
  if (t.length < 3 || t.length > 30) return '3–30 characters';
  if (!RegExp(r'^[A-Za-z0-9_]+$').hasMatch(t)) {
    return 'Only letters, digits and _';
  }
  return null;
}

/// When signing in, only "not empty": the server decides the rest.
String? checkPassword(String? text, {required bool creating}) {
  final t = text ?? '';
  if (t.isEmpty) return 'Enter your password';
  if (creating && t.length < 8) return 'At least 8 characters';
  if (t.length > 128) return 'At most 128 characters';
  return null;
}
