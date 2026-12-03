import 'package:flutter/material.dart';

import '../../../../core/constants/wilayas.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/utils/time_ago.dart';
import '../../models/listing.dart';

class ListingCard extends StatelessWidget {
  const ListingCard({
    super.key,
    required this.listing,
    required this.isFavorite,
    required this.onFavorite,
    this.onTap,
  });

  final Listing listing;
  final bool isFavorite;
  final VoidCallback onFavorite;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final isCar = listing.category == ListingCategory.car;
    final isRent = listing.details['operation'] == 'rent';
    final wilaya = Wilaya.byId(listing.wilayaId).label(context);
    final sep = S.isAr(context) ? '، ' : ', ';

    return Card(
      clipBehavior: Clip.antiAlias,
      elevation: 0,
      color: Colors.white,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ---- Image (placeholder en attendant les vraies photos) ----
            Stack(
              children: [
                Container(
                  height: 160,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [scheme.primaryContainer, scheme.secondaryContainer],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  child: listing.imageUrls.isNotEmpty
                      ? Image.network(
                          listing.imageUrls.first,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Icon(
                            isCar ? Icons.directions_car_filled_rounded : _propertyIcon(),
                            size: 64,
                            color: scheme.primary.withAlpha(140),
                          ),
                        )
                      : Icon(
                          isCar ? Icons.directions_car_filled_rounded : _propertyIcon(),
                          size: 64,
                          color: scheme.primary.withAlpha(140),
                        ),
                ),
                PositionedDirectional(
                  top: 10,
                  start: 10,
                  child: Row(
                    children: [
                      if (!isCar)
                        _Tag(
                          label: S.t(context, 'op_${listing.details['operation']}'),
                          background: scheme.primary,
                          foreground: scheme.onPrimary,
                        ),
                      if (listing.verifiedSeller) ...[
                        const SizedBox(width: 6),
                        _Tag(
                          label: S.t(context, 'verified'),
                          icon: Icons.verified_rounded,
                          background: Colors.white,
                          foreground: scheme.primary,
                        ),
                      ],
                    ],
                  ),
                ),
                PositionedDirectional(
                  top: 6,
                  end: 6,
                  child: IconButton(
                    style: IconButton.styleFrom(backgroundColor: Colors.white),
                    onPressed: onFavorite,
                    icon: Icon(
                      isFavorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                      color: isFavorite ? Colors.red : scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),

            // ---- Infos ----
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Text(
                        '${formatPrice(listing.price)} ${S.t(context, 'da')}'
                        '${isRent ? ' ${S.t(context, 'per_month')}' : ''}',
                        style: text.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: scheme.primary,
                        ),
                      ),
                      if (listing.negotiable) ...[
                        const SizedBox(width: 8),
                        Text(
                          S.t(context, 'negotiable'),
                          style: text.labelSmall?.copyWith(color: scheme.outline),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    listing.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: text.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(Icons.location_on_outlined, size: 16, color: scheme.outline),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          '${listing.commune}$sep$wilaya',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodySmall?.copyWith(color: scheme.outline),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final s in _specs(context)) _SpecChip(label: s),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Icon(
                        listing.isAgency ? Icons.business_rounded : Icons.person_outline_rounded,
                        size: 16,
                        color: scheme.outline,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        S.t(context, listing.isAgency ? 'agency' : 'individual'),
                        style: text.bodySmall?.copyWith(color: scheme.outline),
                      ),
                      const Spacer(),
                      Text(
                        timeAgo(context, listing.createdAt),
                        style: text.bodySmall?.copyWith(color: scheme.outline),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  IconData _propertyIcon() {
    switch (listing.details['type']) {
      case 'villa':
        return Icons.house_rounded;
      case 'land':
        return Icons.landscape_rounded;
      case 'shop':
      case 'carcass':
        return Icons.storefront_rounded;
      case 'building':
        return Icons.domain_rounded;
      default:
        return Icons.apartment_rounded;
    }
  }

  List<String> _specs(BuildContext context) {
    final d = listing.details;
    if (listing.category == ListingCategory.car) {
      return [
        '${d['year']}',
        '${formatPrice(d['mileage'] as num)} ${S.t(context, 'km')}',
        S.t(context, 'fuel_${d['fuel']}'),
        S.t(context, 'trans_${d['transmission']}'),
      ];
    }
    return [
      S.t(context, 'type_${d['type']}'),
      '${d['area']} m²',
      if (d['rooms'] != null) '${d['rooms']} ${S.t(context, 'rooms')}',
      if (d['deed'] != null) S.t(context, 'deed_${d['deed']}'),
    ];
  }
}

class _Tag extends StatelessWidget {
  const _Tag({
    required this.label,
    required this.background,
    required this.foreground,
    this.icon,
  });

  final String label;
  final Color background;
  final Color foreground;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: foreground),
            const SizedBox(width: 3),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: foreground,
            ),
          ),
        ],
      ),
    );
  }
}

class _SpecChip extends StatelessWidget {
  const _SpecChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withAlpha(120),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelMedium,
      ),
    );
  }
}
