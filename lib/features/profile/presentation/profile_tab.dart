import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/config/app_links.dart';
import '../../../core/l10n/app_strings.dart';
import '../../auth/presentation/auth_screen.dart';
import '../../blocked_users/presentation/blocked_users_screen.dart';
import '../../listings/data/listings_repository.dart';
import '../../my_listings/presentation/my_listings_screen.dart';

class ProfileTab extends StatelessWidget {
  const ProfileTab({super.key, this.onListingsChanged});

  /// Appelé au retour de « Mes annonces » pour rafraîchir l'accueil.
  final VoidCallback? onListingsChanged;

  Future<void> _deleteAccount(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => const _DeleteAccountDialog(),
    );
    if (confirmed != true || !context.mounted) return;

    // On capture tout ce dont on a besoin avant les opérations asynchrones.
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context, rootNavigator: true);
    final okMsg = S.t(context, 'account_deleted');
    final errMsg = S.t(context, 'action_error');

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );
    try {
      await ListingsRepository().deleteAccount();
      navigator.pop(); // ferme l'indicateur de progression
      messenger.showSnackBar(SnackBar(content: Text(okMsg)));
    } catch (_) {
      navigator.pop();
      messenger.showSnackBar(SnackBar(content: Text(errMsg)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = Supabase.instance.client.auth;
    final scheme = Theme.of(context).colorScheme;

    return StreamBuilder<AuthState>(
      stream: auth.onAuthStateChange,
      builder: (context, _) {
        final user = auth.currentUser;
        final name = user?.userMetadata?['full_name'] as String?;

        return Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(
                  radius: 40,
                  backgroundColor: scheme.primaryContainer,
                  child: Icon(Icons.person_rounded, size: 44, color: scheme.primary),
                ),
                const SizedBox(height: 16),
                if (user == null) ...[
                  Text(
                    S.t(context, 'login_required'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const AuthScreen()),
                    ),
                    child: Text(S.t(context, 'login')),
                  ),
                ] else ...[
                  if (name != null && name.isNotEmpty)
                    Text(
                      name,
                      style: Theme.of(context)
                          .textTheme
                          .titleLarge
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  Text(
                    user.email ?? '',
                    textDirection: TextDirection.ltr,
                    style: Theme.of(context)
                        .textTheme
                        .bodyMedium
                        ?.copyWith(color: scheme.outline),
                  ),
                  const SizedBox(height: 20),
                  FilledButton.tonalIcon(
                    onPressed: () async {
                      await Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const MyListingsScreen()),
                      );
                      onListingsChanged?.call();
                    },
                    icon: const Icon(Icons.list_alt_rounded),
                    label: Text(S.t(context, 'my_listings')),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () async {
                      await Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const BlockedUsersScreen()),
                      );
                      onListingsChanged?.call(); // un déblocage peut faire réapparaître des annonces
                    },
                    icon: const Icon(Icons.block_rounded),
                    label: Text(S.t(context, 'blocked_users')),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: auth.signOut,
                    icon: const Icon(Icons.logout_rounded),
                    label: Text(S.t(context, 'logout')),
                  ),
                  const SizedBox(height: 8),
                  TextButton.icon(
                    onPressed: () => _deleteAccount(context),
                    style: TextButton.styleFrom(foregroundColor: scheme.error),
                    icon: const Icon(Icons.delete_forever_outlined),
                    label: Text(S.t(context, 'delete_account')),
                  ),
                ],
                if (AppLinks.privacyPolicyUrl.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  TextButton(
                    onPressed: () => launchUrl(
                      Uri.parse(AppLinks.privacyPolicyUrl),
                      mode: LaunchMode.externalApplication,
                    ),
                    child: Text(S.t(context, 'privacy_policy')),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Confirmation renforcée : l'utilisateur doit taper un mot pour valider.
class _DeleteAccountDialog extends StatefulWidget {
  const _DeleteAccountDialog();

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  final _controller = TextEditingController();
  bool _matches = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final word = S.t(context, 'confirm_word');
    final scheme = Theme.of(context).colorScheme;

    return AlertDialog(
      title: Text(S.t(context, 'delete_account_title')),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(S.t(context, 'delete_account_msg')),
            const SizedBox(height: 14),
            Text(
              S.t(context, 'type_to_confirm').replaceFirst('{word}', word),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _controller,
              autofocus: true,
              onChanged: (v) => setState(
                () => _matches = v.trim().toLowerCase() == word.toLowerCase(),
              ),
              decoration: InputDecoration(hintText: word),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(S.t(context, 'cancel')),
        ),
        TextButton(
          onPressed: _matches ? () => Navigator.pop(context, true) : null,
          style: TextButton.styleFrom(foregroundColor: scheme.error),
          child: Text(S.t(context, 'delete_account')),
        ),
      ],
    );
  }
}
