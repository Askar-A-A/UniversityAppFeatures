import 'package:client/features/auth/auth_controller.dart';
import 'package:client/features/auth/email_auth_screen.dart';
import 'package:material_ui/material_ui.dart';

/// Makes sure someone is signed in before an action that needs an account
/// (saving, boards). Opens "Unlock your PLGRM" for a guest.
/// true = signed in (already or just now), false = the user cancelled.
Future<bool> requireSignIn(BuildContext context) async {
  if (AuthScope.read(context).isSignedIn) return true;
  final ok = await Navigator.of(
    context,
  ).push<bool>(MaterialPageRoute(builder: (context) => const UnlockScreen()));
  return ok ?? false;
}

/// "Unlock your PLGRM": what an account gives, and the ways to sign in.
/// Closes with true after a successful sign-in.
class UnlockScreen extends StatelessWidget {
  const UnlockScreen({super.key});

  Future<void> _withEmail(BuildContext context) async {
    final ok = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (context) => const EmailAuthScreen()),
    );
    if (ok == true && context.mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text('Unlock your PLGRM', style: text.headlineMedium),
            const SizedBox(height: 24),
            const _Benefit(
              icon: Icons.bookmark_border,
              title: 'Save your options',
              text: 'Keep the programs you like on your own boards.',
            ),
            const _Benefit(
              icon: Icons.ios_share,
              title: 'Share with your close ones',
              text: 'Show your choices to family and friends.',
            ),
            const _Benefit(
              icon: Icons.compare_arrows,
              title: 'Compare programs',
              text: 'Put up to three programs side by side.',
            ),
            const SizedBox(height: 24),
            // The server supports only email for now (docs/api/auth.md).
            const OutlinedButton(
              onPressed: null,
              child: Text('Continue with Google · soon'),
            ),
            const SizedBox(height: 8),
            const OutlinedButton(
              onPressed: null,
              child: Text('Continue with Apple · soon'),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: () => _withEmail(context),
              icon: const Icon(Icons.email_outlined),
              label: const Text('Sign in with email'),
            ),
            const SizedBox(height: 16),
            Text(
              'We only use your email to sign you in. '
              'Your boards are private unless you share them.',
              style: text.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _Benefit extends StatelessWidget {
  const _Benefit({required this.icon, required this.title, required this.text});

  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, size: 32),
      title: Text(title),
      subtitle: Text(text),
    );
  }
}
