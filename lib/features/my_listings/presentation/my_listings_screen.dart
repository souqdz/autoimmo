import 'package:flutter/material.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/format.dart';
import '../../../core/utils/time_ago.dart';
import '../../listings/data/listings_repository.dart';
import '../../listings/models/listing.dart';
import '../../listings/presentation/listing_detail_screen.dart';
import '../../publish/presentation/publish_screen.dart';

class MyListingsScreen extends StatefulWidget {
  const MyListingsScreen({super.key});

  @override
  State<MyListingsScreen> createState() => _MyListingsScreenState();
}

class _MyListingsScreenState extends State<MyListingsScreen> {
  final _repo = ListingsRepository();

  List<Listing> _items = [];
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
      final items = await _repo.fetchMine();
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

  void _snack(String key) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(S.t(context, key))));
  }

  void _replace(Listing updated) {
    setState(() {
      final i = _items.indexWhere((e) => e.id == updated.id);
      if (i >= 0) _items[i] = updated;
    });
  }

  // --------------------------------------------------------------- actions

  Future<void> _edit(Listing l) async {
    final updated = await Navigator.of(context).push<Listing>(
      MaterialPageRoute(builder: (_) => PublishScreen(editing: l)),
    );
    if (!mounted || updated == null) return;
    _replace(updated);
    _snack('updated_ok');
  }

  Future<void> _toggleSold(Listing l) async {
    try {
      final updated =
          await _repo.setStatus(l.id, l.status == 'sold' ? 'active' : 'sold');
      if (!mounted) return;
      _replace(updated);
    } catch (_) {
      if (mounted) _snack('action_error');
    }
  }

  Future<void> _delete(Listing l) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(S.t(ctx, 'delete_title')),
        content: Text(S.t(ctx, 'delete_msg')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(S.t(ctx, 'cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: Theme.of(ctx).colorScheme.error),
            child: Text(S.t(ctx, 'delete')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await _repo.delete(l);
      if (!mounted) return;
      setState(() => _items.removeWhere((e) => e.id == l.id));
      _snack('deleted_ok');
    } catch (_) {
      if (mounted) _snack('action_error');
    }
  }

  void _openDetail(Listing l) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ListingDetailScreen(listing: l)),
    );
  }

  // ------------------------------------------------------------------ build

  @override
  Widget build(BuildContext context) {
    Localizations.localeOf(context); // rebuild au changement de langue
    return Scaffold(
      appBar: AppBar(title: Text(S.t(context, 'my_listings'))),
      body: _body(context),
    );
  }

  Widget _body(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    if (_loading && _items.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error && _items.isEmpty) {
      return _centered(
        context,
        icon: Icons.cloud_off_rounded,
        title: S.t(context, 'load_error'),
        action: FilledButton.tonal(
          onPressed: _load,
          child: Text(S.t(context, 'retry')),
        ),
      );
    }
    if (_items.isEmpty) {
      return _centered(
        context,
        icon: Icons.list_alt_rounded,
        title: S.t(context, 'no_my_listings'),
      );
    }

    return RefreshIndicator(
      onRefresh: _load,
      color: scheme.primary,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        itemCount: _items.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, i) => _tile(context, _items[i]),
      ),
    );
  }

  Widget _centered(
    BuildContext context, {
    required IconData icon,
    required String title,
    Widget? action,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: scheme.outline),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (action != null) ...[const SizedBox(height: 12), action],
          ],
        ),
      ),
    );
  }

  Widget _tile(BuildContext context, Listing l) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final isCar = l.category == ListingCategory.car;
    final isRent = l.details['operation'] == 'rent';
    final editable = l.status == 'active' || l.status == 'sold';

    final fallbackIcon = Icon(
      isCar ? Icons.directions_car_filled_rounded : Icons.apartment_rounded,
      size: 36,
      color: scheme.primary.withAlpha(140),
    );

    return Card(
      clipBehavior: Clip.antiAlias,
      elevation: 0,
      color: Colors.white,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      child: InkWell(
        onTap: () => _openDetail(l),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 88,
                  height: 88,
                  child: l.imageUrls.isNotEmpty
                      ? Image.network(
                          l.imageUrls.first,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Center(child: fallbackIcon),
                        )
                      : ColoredBox(
                          color: scheme.primaryContainer,
                          child: Center(child: fallbackIcon),
                        ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${formatPrice(l.price)} ${S.t(context, 'da')}'
                      '${isRent ? ' ${S.t(context, 'per_month')}' : ''}',
                      style: text.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: scheme.primary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _StatusChip(status: l.status),
                        Text(
                          timeAgo(context, l.createdAt),
                          style: text.bodySmall?.copyWith(color: scheme.outline),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                onSelected: (v) {
                  switch (v) {
                    case 'edit':
                      _edit(l);
                    case 'sold':
                      _toggleSold(l);
                    case 'delete':
                      _delete(l);
                  }
                },
                itemBuilder: (ctx) => [
                  if (editable)
                    PopupMenuItem(
                      value: 'edit',
                      child: _menuRow(Icons.edit_outlined, S.t(ctx, 'edit')),
                    ),
                  if (editable)
                    PopupMenuItem(
                      value: 'sold',
                      child: l.status == 'sold'
                          ? _menuRow(Icons.replay_rounded, S.t(ctx, 'reactivate'))
                          : _menuRow(Icons.check_circle_outline_rounded, S.t(ctx, 'mark_sold')),
                    ),
                  PopupMenuItem(
                    value: 'delete',
                    child: _menuRow(
                      Icons.delete_outline_rounded,
                      S.t(ctx, 'delete'),
                      color: Theme.of(ctx).colorScheme.error,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _menuRow(IconData icon, String label, {Color? color}) => Row(
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: 10),
          Text(label, style: TextStyle(color: color)),
        ],
      );
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (Color bg, Color fg) = switch (status) {
      'active' => (scheme.primaryContainer, scheme.onPrimaryContainer),
      'sold' => (const Color(0xFFE3E5E4), const Color(0xFF444947)),
      'pending' => (const Color(0xFFFFF1C9), const Color(0xFF7A5B00)),
      _ => (scheme.errorContainer, scheme.onErrorContainer),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
      child: Text(
        S.t(context, 'status_$status'),
        style: TextStyle(color: fg, fontSize: 11.5, fontWeight: FontWeight.w700),
      ),
    );
  }
}
