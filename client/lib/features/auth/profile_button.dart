import 'package:client/features/auth/auth_controller.dart';
import 'package:client/features/auth/unlock_screen.dart';
import 'package:client/features/boards/my_boards_screen.dart';
import 'package:material_ui/material_ui.dart';

/// Profile icon for the app bar. A guest is offered to sign in;
/// a signed-in user sees who they are and can sign out.
class ProfileButton extends StatelessWidget {
  const ProfileButton({super.key});

  @override
  Widget build(BuildContext context) {
    // "of", not "read": the icon must change when the user signs in or out.
    final auth = AuthScope.of(context);
    return IconButton(
      tooltip: auth.isSignedIn ? 'Profile' : 'Sign in',
      onPressed: () {
        if (auth.isSignedIn) {
          showModalBottomSheet<void>(
            context: context,
            builder: (context) => const ProfileSheet(),
          );
        } else {
          requireSignIn(context);
        }
      },
      icon: Icon(auth.isSignedIn ? Icons.person : Icons.person_outline),
    );
  }
}

class ProfileSheet extends StatelessWidget {
  const ProfileSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = AuthScope.of(context);
    final user = auth.user;
    final text = Theme.of(context).textTheme;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const CircleAvatar(radius: 32, child: Icon(Icons.person, size: 32)),
            const SizedBox(height: 12),
            // user is null when the app started offline: token, but no name.
            Text(
              user == null ? 'Signed in' : '@${user.username}',
              style: text.titleLarge,
              textAlign: TextAlign.center,
            ),
            if (user != null)
              Text(
                user.email,
                style: text.bodyMedium,
                textAlign: TextAlign.center,
              ),
            const SizedBox(height: 24),
            // TZ: the way into My boards is through the profile.
            FilledButton.icon(
              onPressed: () {
                // Take the navigator before the sheet (and its context) closes.
                final navigator = Navigator.of(context);
                navigator.pop();
                navigator.push(
                  MaterialPageRoute<void>(
                    builder: (context) => const MyBoardsScreen(),
                  ),
                );
              },
              icon: const Icon(Icons.dashboard_outlined),
              label: const Text('My boards'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () async {
                Navigator.of(context).pop();
                await auth.signOut();
              },
              icon: const Icon(Icons.logout),
              label: const Text('Log out'),
            ),
          ],
        ),
      ),
    );
  }
}
