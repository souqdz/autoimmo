import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/constants/wilayas.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/format.dart';
import '../../../core/utils/time_ago.dart';
import '../../auth/presentation/auth_screen.dart';
import '../data/listings_repository.dart';
import '../models/listing.dart';
import 'report_sheet.dart';

class ListingDetailScreen extends StatefulWidget {
  const ListingDetailScreen({
    super.key,
    required this.listing,
    this.isFavorite = false,
    this.onToggleFavorite,
  });

  final Listing listing;
  final bool isFavorite;

  /// Retourne le nouvel état du favori, ou null si l'action a été annulée / a échoué.
  /// Si null, le bouton cœur n'est pas affiché (ex. : mes propres annonces).
  final Future<bool?> Function()? onToggleFavorite;

  @override
  State<ListingDetailScreen> createState() => _ListingDetailScreenState();
}

class _ListingDetailScreenState extends State<ListingDetailScreen> {
  late bool _fav = widget.isFavorite;

  Listing get _l => widget.listing;

  bool get _isOwn {
    final uid = Supabase.instance.client.auth.currentUser?.id;
    return uid != null && uid == _l.userId;
  }

  Future<void> _report() async {
    if (Supabase.instance.client.auth.currentUser == null) {
      final ok = await Navigator.of(context).push<bool>(
        MaterialPageRoute(builder: (_) => const AuthScreen()),
      );
      if (ok != true || !mounted) return;
    }
    final sent = await showReportSheet(context, _l);
    if (sent == true && mounted) _snack('report_sent');
  }

  Future<void> _block() async {
    final sellerId = _l.userId;
    if (sellerId == null) return;
    if (Supabase.instance.client.auth.currentUser == null) {
      final ok = await Navigator.of(context).push<bool>(
        MaterialPageRoute(builder: (_) => const AuthScreen()),
      );
      if (ok != true || !mounted) return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(S.t(ctx, 'block_title')),
        content: Text(S.t(ctx, 'block_msg')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(S.t(ctx, 'cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: Theme.of(ctx).colorScheme.error),
            child: Text(S.t(ctx, 'block_user')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await ListingsRepository().blockUser(sellerId);
      if (mounted) Navigator.of(context).pop(true); // l'accueil se rafraîchit
    } catch (_) {
      if (mounted) _snack('action_error');
    }
  }

  void _snack(String key) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(S.t(context, key))));
  }

  Future<void> _toggleFav() async {
    final r = await widget.onToggleFavorite?.call();
    if (!mounted || r == null) return;
    setState(() => _fav = r);
  }

  // 0551234567 -> 213551234567
  String _intlPhone(String raw) {
    var d = raw.replaceAll(RegExp(r'\D'), '');
    if (d.startsWith('0')) d = '213${d.substring(1)}';
    return d;
  }

  Future<void> _open(Uri uri, {LaunchMode mode = LaunchMode.platformDefault}) async {
    try {
      final ok = await launchUrl(uri, mode: mode);
      if (!ok && mounted) _snack('cannot_open');
    } catch (_) {
      if (mounted) _snack('cannot_open');
    }
  }

  Future<void> _call() => _open(Uri(scheme: 'tel', path: _l.phone!.trim()));

  Future<void> _whatsapp() {
    final msg = S.t(context, 'whatsapp_greeting').replaceFirst('{title}', _l.title);
    return _open(
      Uri.parse('https://wa.me/${_intlPhone(_l.phone!)}?text=${Uri.encodeComponent(msg)}'),
      mode: LaunchMode.externalApplication,
    );
  }

  List<MapEntry<String, String>> _specs(BuildContext c) {
    final d = _l.details;
    final out = <MapEntry<String, String>>[];
    String t(String k) => S.t(c, k);
    void add(String labelKey, String? value) {
      if (value == null || value.isEmpty) return;
      out.add(MapEntry(t(labelKey), value));
    }

    String? txt(String k) => d[k] == null ? null : '${d[k]}';
    String? tr(String prefix, String k) => d[k] == null ? null : t('${prefix}_${d[k]}');

    if (_l.category == ListingCategory.car) {
      add('brand', txt('brand'));
      add('model', txt('model'));
      add('year', txt('year'));
      if (d['mileage'] is num) {
        add('mileage_short', '${formatPrice(d['mileage'] as num)} ${t('km')}');
      }
      add('fuel_label', tr('fuel', 'fuel'));
      add('trans_label', tr('trans', 'transmission'));
      add('condition_label', tr('cond', 'condition'));
    } else {
      add('operation_label', tr('op', 'operation'));
      add('property_type_label', tr('type', 'type'));
      if (d['area'] != null) add('area_short', '${d['area']} m²');
      add('rooms_label', txt('rooms'));
      add('deed_label', tr('deed', 'deed'));
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final l = _l;
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final isCar = l.category == ListingCategory.car;
    final isRent = l.details['operation'] == 'rent';
    final isSold = l.status == 'sold';
    final wilaya = Wilaya.byId(l.wilayaId).label(context);
    final sep = S.isAr(context) ? '، ' : ', ';
    final specs = _specs(context);
    final amenities = ((l.details['amenities'] as List?) ?? const []).cast<String>();
    final hasPhone = (l.phone ?? '').trim().isNotEmpty;
    final description = (l.description ?? '').trim();

    return Scaffold(
      appBar: AppBar(
        actions: [
          if (widget.onToggleFavorite != null)
            IconButton(
              onPressed: _toggleFav,
              icon: Icon(
                _fav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                color: _fav ? Colors.red : null,
              ),
            ),
          if (!_isOwn)
            PopupMenuButton<String>(
              onSelected: (v) => v == 'block' ? _block() : _report(),
              itemBuilder: (ctx) => [
                PopupMenuItem(
                  value: 'report',
                  child: Row(
                    children: [
                      const Icon(Icons.flag_outlined, size: 20),
                      const SizedBox(width: 10),
                      Text(S.t(ctx, 'report')),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'block',
                  child: Row(
                    children: [
                      Icon(Icons.block_rounded, size: 20, color: Theme.of(ctx).colorScheme.error),
                      const SizedBox(width: 10),
                      Text(
                        S.t(ctx, 'block_user'),
                        style: TextStyle(color: Theme.of(ctx).colorScheme.error),
                      ),
                    ],
                  ),
                ),
              ],
            ),
        ],
      ),
      body: ListView(
        children: [
          _Gallery(
            urls: l.imageUrls,
            placeholderIcon:
                isCar ? Icons.directions_car_filled_rounded : Icons.apartment_rounded,
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (isSold) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: scheme.errorContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      S.t(context, 'sold_banner'),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: scheme.onErrorContainer,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text(
                        '${formatPrice(l.price)} ${S.t(context, 'da')}'
                        '${isRent ? ' ${S.t(context, 'per_month')}' : ''}',
                        style: text.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: scheme.primary,
                        ),
                      ),
                    ),
                    if (l.negotiable) ...[
                      const SizedBox(width: 10),
                      Text(
                        S.t(context, 'negotiable'),
                        style: text.labelMedium?.copyWith(color: scheme.outline),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 8),
                Text(l.title, style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                _iconLine(context, Icons.location_on_outlined, '${l.commune}$sep$wilaya'),
                const SizedBox(height: 4),
                _iconLine(context, Icons.schedule_rounded, timeAgo(context, l.createdAt)),
                const SizedBox(height: 18),
                const Divider(),
                if (specs.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  _sectionTitle(context, 'specs'),
                  for (final e in specs) _specRow(context, e.key, e.value),
                ],
                if (amenities.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  _sectionTitle(context, 'amenities_label'),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final a in amenities)
                        Chip(
                          avatar: Icon(Icons.check_rounded, size: 16, color: scheme.primary),
                          label: Text(S.t(context, 'am_$a')),
                          visualDensity: VisualDensity.compact,
                        ),
                    ],
                  ),
                ],
                if (description.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  _sectionTitle(context, 'description_label'),
                  SelectableText(description, style: text.bodyMedium?.copyWith(height: 1.6)),
                ],
                const SizedBox(height: 20),
                _sellerCard(context),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: (hasPhone && !isSold) ? _contactBar(context) : null,
    );
  }

  Widget _iconLine(BuildContext context, IconData icon, String value) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(icon, size: 18, color: scheme.outline),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            value,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: scheme.outline),
          ),
        ),
      ],
    );
  }

  Widget _sectionTitle(BuildContext context, String key) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          S.t(context, key),
          style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
        ),
      );

  Widget _specRow(BuildContext context, String label, String value) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Text(label, style: TextStyle(color: scheme.outline)),
          const Spacer(),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sellerCard(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l = _l;
    final name = (l.sellerName ?? '').trim();
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 24,
            backgroundColor: scheme.primaryContainer,
            child: Icon(
              l.isAgency ? Icons.business_rounded : Icons.person_rounded,
              color: scheme.primary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  S.t(context, 'seller'),
                  style: Theme.of(context)
                      .textTheme
                      .labelSmall
                      ?.copyWith(color: scheme.outline),
                ),
                Text(
                  name.isNotEmpty ? name : S.t(context, l.isAgency ? 'agency' : 'individual'),
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                ),
              ],
            ),
          ),
          if (l.verifiedSeller)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.verified_rounded, size: 18, color: scheme.primary),
                const SizedBox(width: 4),
                Text(
                  S.t(context, 'verified'),
                  style: TextStyle(color: scheme.primary, fontWeight: FontWeight.w700),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _contactBar(BuildContext context) {
    return Material(
      color: Colors.white,
      elevation: 8,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _call,
                  style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
                  icon: const Icon(Icons.call_rounded),
                  label: Text(S.t(context, 'call')),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  onPressed: _whatsapp,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 48),
                    backgroundColor: const Color(0xFF25D366),
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.chat_rounded),
                  label: Text(S.t(context, 'whatsapp')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- Galerie

class _Gallery extends StatefulWidget {
  const _Gallery({required this.urls, required this.placeholderIcon});

  final List<String> urls;
  final IconData placeholderIcon;

  @override
  State<_Gallery> createState() => _GalleryState();
}

class _GalleryState extends State<_Gallery> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final urls = widget.urls;

    if (urls.isEmpty) {
      return AspectRatio(
        aspectRatio: 4 / 3,
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [scheme.primaryContainer, scheme.secondaryContainer],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Icon(widget.placeholderIcon, size: 80, color: scheme.primary.withAlpha(140)),
        ),
      );
    }

    return AspectRatio(
      aspectRatio: 4 / 3,
      child: Stack(
        children: [
          PageView.builder(
            itemCount: urls.length,
            onPageChanged: (i) => setState(() => _index = i),
            itemBuilder: (context, i) => GestureDetector(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => _FullScreenGallery(urls: urls, initialIndex: i),
                ),
              ),
              child: Image.network(
                urls[i],
                fit: BoxFit.cover,
                width: double.infinity,
                height: double.infinity,
                loadingBuilder: (context, child, progress) => progress == null
                    ? child
                    : const Center(child: CircularProgressIndicator()),
                errorBuilder: (_, __, ___) => const ColoredBox(
                  color: Colors.black12,
                  child: Center(child: Icon(Icons.broken_image_outlined, size: 48)),
                ),
              ),
            ),
          ),
          if (urls.length > 1)
            PositionedDirectional(
              bottom: 12,
              end: 12,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${_index + 1} / ${urls.length}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _FullScreenGallery extends StatefulWidget {
  const _FullScreenGallery({required this.urls, required this.initialIndex});

  final List<String> urls;
  final int initialIndex;

  @override
  State<_FullScreenGallery> createState() => _FullScreenGalleryState();
}

class _FullScreenGalleryState extends State<_FullScreenGallery> {
  late final PageController _controller =
      PageController(initialPage: widget.initialIndex);
  late int _index = widget.initialIndex;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(
          '${_index + 1} / ${widget.urls.length}',
          style: const TextStyle(color: Colors.white, fontSize: 16),
        ),
      ),
      body: PageView.builder(
        controller: _controller,
        itemCount: widget.urls.length,
        onPageChanged: (i) => setState(() => _index = i),
        itemBuilder: (context, i) => InteractiveViewer(
          minScale: 1,
          maxScale: 4,
          child: Center(
            child: Image.network(
              widget.urls[i],
              fit: BoxFit.contain,
              loadingBuilder: (context, child, progress) => progress == null
                  ? child
                  : const Center(child: CircularProgressIndicator()),
              errorBuilder: (_, __, ___) => const Icon(
                Icons.broken_image_outlined,
                color: Colors.white54,
                size: 56,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
