import 'package:flutter/material.dart';

import '../../../core/l10n/app_strings.dart';
import '../../listings/data/listings_repository.dart';

class BlockedUsersScreen extends StatefulWidget {
  const BlockedUsersScreen({super.key});

  @override
  State<BlockedUsersScreen> createState() => _BlockedUsersScreenState();
}

class _BlockedUsersScreenState extends State<BlockedUsersScreen> {
  final _repo = ListingsRepository();

  List<BlockedUser> _items = [];
  bool _loading = true;
  bool _error = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = false;
    });
    try {
      final items = await _repo.fetchBlockedUsers();
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = true;
      });
    }
  }

  Future<void> _unblock(BlockedUser u) async {
    try {
      await _repo.unblockUser(u.id);
      if (!mounted) return;
      setState(() => _items.removeWhere((e) => e.id == u.id));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(S.t(context, 'action_error'))));
    }
  }

  @override
  Widget build(BuildContext context) {
    Localizations.localeOf(context); // rebuild au changement de langue
    final scheme = Theme.of(context).colorScheme;

    Widget body;
    if (_loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (_error) {
      body = _centered(
        Icons.cloud_off_rounded,
        S.t(context, 'load_error'),
        action: FilledButton.tonal(
          onPressed: _load,
          child: Text(S.t(context, 'retry')),
        ),
      );
    } else if (_items.isEmpty) {
      body = _centered(Icons.block_rounded, S.t(context, 'no_blocked'));
    } else {
      body = ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: _items.length,
        separatorBuilder: (_, __) => const Divider(height: 1),
        itemBuilder: (context, i) {
          final u = _items[i];
          final name = (u.name ?? '').trim();
          return ListTile(
            contentPadding: EdgeInsets.zero,
            leading: CircleAvatar(
              backgroundColor: scheme.primaryContainer,
              child: Icon(Icons.person_rounded, color: scheme.primary),
            ),
            title: Text(name.isNotEmpty ? name : S.t(context, 'unknown_user')),
            trailing: TextButton(
              onPressed: () => _unblock(u),
              child: Text(S.t(context, 'unblock')),
            ),
          );
        },
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(S.t(context, 'blocked_users'))),
      body: body,
    );
  }

  Widget _centered(IconData icon, String title, {Widget? action}) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: scheme.outline),
            const SizedBox(height: 12),
            Text(title,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium),
            if (action != null) ...[const SizedBox(height: 12), action],
          ],
        ),
      ),
    );
  }
}
