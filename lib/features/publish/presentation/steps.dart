import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/constants/wilayas.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/format.dart';
import '../../home/presentation/widgets/wilaya_picker_sheet.dart';
import '../../listings/models/listing.dart';
import '../models/listing_draft.dart';

// ------------------------------------------------------------------ helpers

String? _required(BuildContext c, String? v) =>
    (v == null || v.trim().isEmpty) ? S.t(c, 'required_field') : null;

Widget _field(
  BuildContext c,
  TextEditingController ctrl,
  String labelKey, {
  bool number = false,
  bool required = true,
  int? maxLength,
  int maxLines = 1,
  TextInputType? keyboard,
  String? Function(String?)? validator,
  VoidCallback? onChanged,
  String? helper,
}) {
  return TextFormField(
    controller: ctrl,
    keyboardType: number ? TextInputType.number : keyboard,
    inputFormatters: number ? [FilteringTextInputFormatter.digitsOnly] : null,
    maxLength: maxLength,
    maxLines: maxLines,
    minLines: maxLines > 1 ? 3 : null,
    onChanged: onChanged == null ? null : (_) => onChanged(),
    decoration: InputDecoration(labelText: S.t(c, labelKey), helperText: helper),
    validator: (v) {
      if (required) {
        final r = _required(c, v);
        if (r != null) return r;
      }
      return validator?.call(v);
    },
  );
}

Widget _dropdown(
  BuildContext c, {
  required String labelKey,
  required String value,
  required List<String> options,
  required String Function(String) labelOf,
  required ValueChanged<String> onSelected,
}) {
  return DropdownButtonFormField<String>(
    value: value,
    isExpanded: true,
    decoration: InputDecoration(labelText: S.t(c, labelKey)),
    items: [
      for (final o in options) DropdownMenuItem(value: o, child: Text(labelOf(o))),
    ],
    onChanged: (v) {
      if (v != null) onSelected(v);
    },
  );
}

Widget _row2(Widget a, Widget b) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [Expanded(child: a), const SizedBox(width: 12), Expanded(child: b)],
    );

const _gap = SizedBox(height: 16);

Widget _sectionTitle(BuildContext c, String text) => Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Text(
        text,
        style: Theme.of(c).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
      ),
    );

// ------------------------------------------------------- Étape 1 : catégorie

class StepCategory extends StatelessWidget {
  const StepCategory({super.key, required this.draft, required this.onChanged});

  final ListingDraft draft;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(context, S.t(context, 'choose_category')),
        _CategoryCard(
          icon: Icons.directions_car_filled_rounded,
          title: S.t(context, 'cars'),
          subtitle: S.t(context, 'cat_car_desc'),
          selected: draft.category == ListingCategory.car,
          onTap: () {
            draft.category = ListingCategory.car;
            onChanged();
          },
        ),
        const SizedBox(height: 12),
        _CategoryCard(
          icon: Icons.apartment_rounded,
          title: S.t(context, 'real_estate'),
          subtitle: S.t(context, 'cat_re_desc'),
          selected: draft.category == ListingCategory.realEstate,
          onTap: () {
            draft.category = ListingCategory.realEstate;
            onChanged();
          },
        ),
      ],
    );
  }
}

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: selected ? scheme.primaryContainer.withAlpha(110) : Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? scheme.primary : scheme.outlineVariant,
            width: selected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 28,
              backgroundColor: scheme.primaryContainer,
              child: Icon(icon, size: 30, color: scheme.primary),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text(subtitle, style: text.bodySmall?.copyWith(color: scheme.outline)),
                ],
              ),
            ),
            Icon(
              selected ? Icons.check_circle_rounded : Icons.circle_outlined,
              color: selected ? scheme.primary : scheme.outline,
            ),
          ],
        ),
      ),
    );
  }
}

// ----------------------------------------------- Étape 2 : champs spécifiques

class StepDetails extends StatelessWidget {
  const StepDetails({
    super.key,
    required this.draft,
    required this.formKey,
    required this.onChanged,
  });

  final ListingDraft draft;
  final GlobalKey<FormState> formKey;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    if (draft.category == null) return const SizedBox.shrink();
    return Form(
      key: formKey,
      child: draft.isCar ? _car(context) : _realEstate(context),
    );
  }

  Widget _car(BuildContext context) {
    final maxYear = DateTime.now().year + 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(context, S.t(context, 'cars')),
        _row2(
          _field(context, draft.brand, 'brand', maxLength: 30),
          _field(context, draft.model, 'model', maxLength: 30),
        ),
        _row2(
          _field(context, draft.year, 'year', number: true, maxLength: 4, validator: (v) {
            final y = int.tryParse(v ?? '');
            if (y == null || y < 1970 || y > maxYear) return S.t(context, 'invalid_year');
            return null;
          }),
          _field(context, draft.mileage, 'mileage', number: true, maxLength: 7),
        ),
        _row2(
          _dropdown(
            context,
            labelKey: 'fuel_label',
            value: draft.fuel,
            options: const ['diesel', 'petrol', 'gpl', 'electric'],
            labelOf: (o) => S.t(context, 'fuel_$o'),
            onSelected: (v) {
              draft.fuel = v;
              onChanged();
            },
          ),
          _dropdown(
            context,
            labelKey: 'trans_label',
            value: draft.transmission,
            options: const ['manual', 'auto'],
            labelOf: (o) => S.t(context, 'trans_$o'),
            onSelected: (v) {
              draft.transmission = v;
              onChanged();
            },
          ),
        ),
        const SizedBox(height: 4),
        Text(S.t(context, 'condition_label'), style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 8),
        SegmentedButton<String>(
          showSelectedIcon: false,
          segments: [
            ButtonSegment(value: 'new', label: Text(S.t(context, 'cond_new'))),
            ButtonSegment(value: 'used', label: Text(S.t(context, 'cond_used'))),
          ],
          selected: {draft.condition},
          onSelectionChanged: (s) {
            draft.condition = s.first;
            onChanged();
          },
        ),
      ],
    );
  }

  Widget _realEstate(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(context, S.t(context, 'real_estate')),
        Text(S.t(context, 'operation_label'), style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 8),
        SegmentedButton<String>(
          showSelectedIcon: false,
          segments: [
            for (final o in const ['sale', 'rent', 'exchange'])
              ButtonSegment(value: o, label: Text(S.t(context, 'op_$o'))),
          ],
          selected: {draft.operation},
          onSelectionChanged: (s) {
            draft.operation = s.first;
            onChanged();
          },
        ),
        _gap,
        _dropdown(
          context,
          labelKey: 'property_type_label',
          value: draft.propertyType,
          options: const ['apartment', 'villa', 'land', 'shop', 'carcass', 'building'],
          labelOf: (o) => S.t(context, 'type_$o'),
          onSelected: (v) {
            draft.propertyType = v;
            onChanged();
          },
        ),
        _gap,
        _row2(
          _field(context, draft.area, 'area', number: true, maxLength: 7, validator: (v) {
            final a = int.tryParse(v ?? '');
            return (a == null || a <= 0) ? S.t(context, 'invalid_number') : null;
          }),
          draft.needsRooms
              ? _field(context, draft.rooms, 'rooms_label', number: true, maxLength: 2)
              : const SizedBox.shrink(),
        ),
        _dropdown(
          context,
          labelKey: 'deed_label',
          value: draft.deed,
          options: const ['notarial', 'land_book', 'administrative', 'none'],
          labelOf: (o) => S.t(context, 'deed_$o'),
          onSelected: (v) {
            draft.deed = v;
            onChanged();
          },
        ),
        _gap,
        Text(S.t(context, 'amenities_label'), style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final a in const ['electricity', 'gas', 'water', 'elevator', 'parking'])
              FilterChip(
                label: Text(S.t(context, 'am_$a')),
                selected: draft.amenities.contains(a),
                onSelected: (v) {
                  if (v) {
                    draft.amenities.add(a);
                  } else {
                    draft.amenities.remove(a);
                  }
                  onChanged();
                },
              ),
          ],
        ),
      ],
    );
  }
}

// ------------------------------------------- Étape 3 : informations générales

class StepInfo extends StatelessWidget {
  const StepInfo({
    super.key,
    required this.draft,
    required this.formKey,
    required this.onChanged,
  });

  final ListingDraft draft;
  final GlobalKey<FormState> formKey;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final priceValue = int.tryParse(draft.price.text);
    return Form(
      key: formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle(context, S.t(context, 'step_info')),
          _field(context, draft.title, 'title_label', maxLength: 80, validator: (v) {
            return (v ?? '').trim().length < 8 ? S.t(context, 'title_too_short') : null;
          }),
          _gap,
          _field(context, draft.description, 'description_label',
              maxLines: 6, maxLength: 1000),
          _gap,
          _field(
            context,
            draft.price,
            'price_label',
            number: true,
            maxLength: 12,
            onChanged: onChanged,
            helper: priceValue == null
                ? null
                : '${formatPrice(priceValue)} ${S.t(context, 'da')}',
            validator: (v) {
              final p = int.tryParse(v ?? '');
              return (p == null || p <= 0) ? S.t(context, 'invalid_number') : null;
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(S.t(context, 'negotiable')),
            value: draft.negotiable,
            onChanged: (v) {
              draft.negotiable = v;
              onChanged();
            },
          ),
          _gap,
          FormField<int>(
            key: ValueKey(draft.wilayaId),
            initialValue: draft.wilayaId,
            validator: (v) => v == null ? S.t(context, 'required_field') : null,
            builder: (state) => InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () async {
                final r = await showWilayaPicker(
                  context,
                  selected: draft.wilayaId,
                  allowAll: false,
                );
                if (r == null || r == 0) return;
                draft.wilayaId = r;
                onChanged();
              },
              child: InputDecorator(
                decoration: InputDecoration(
                  labelText: S.t(context, 'wilaya_label'),
                  errorText: state.errorText,
                  suffixIcon: const Icon(Icons.arrow_drop_down_rounded),
                ),
                child: Text(
                  draft.wilayaId == null
                      ? S.t(context, 'pick_wilaya')
                      : Wilaya.byId(draft.wilayaId!).label(context),
                ),
              ),
            ),
          ),
          _gap,
          _field(context, draft.commune, 'commune_label', maxLength: 40),
          _gap,
          _field(
            context,
            draft.phone,
            'phone_label',
            number: true,
            maxLength: 10,
            validator: (v) {
              final ok = RegExp(r'^0([567]\d{8}|[234]\d{7,8})$').hasMatch((v ?? '').trim());
              return ok ? null : S.t(context, 'invalid_phone');
            },
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------ Étape 4 : photos

class StepPhotos extends StatelessWidget {
  const StepPhotos({
    super.key,
    required this.draft,
    required this.onPickGallery,
    required this.onPickCamera,
    required this.onRemove,
    required this.onMakeCover,
  });

  final ListingDraft draft;
  final VoidCallback onPickGallery;
  final VoidCallback onPickCamera;
  final ValueChanged<int> onRemove;
  final ValueChanged<int> onMakeCover;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final full = draft.photos.length >= ListingDraft.maxPhotos;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(context, S.t(context, 'photos_title')),
        Text(
          S.t(context, 'photos_hint'),
          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.outline),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: full ? null : onPickGallery,
                icon: const Icon(Icons.photo_library_outlined),
                label: Text(S.t(context, 'gallery')),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: full ? null : onPickCamera,
                icon: const Icon(Icons.photo_camera_outlined),
                label: Text(S.t(context, 'camera')),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: Text(
            '${draft.photos.length} / ${ListingDraft.maxPhotos}',
            style: Theme.of(context).textTheme.labelMedium?.copyWith(color: scheme.outline),
          ),
        ),
        const SizedBox(height: 6),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: draft.photos.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
          ),
          itemBuilder: (context, i) {
            return GestureDetector(
              onTap: i == 0 ? null : () => onMakeCover(i),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    draft.photos[i].url != null
                        ? Image.network(
                            draft.photos[i].url!,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => const ColoredBox(
                              color: Colors.black12,
                              child: Icon(Icons.broken_image_outlined),
                            ),
                          )
                        : FutureBuilder<Uint8List>(
                            future: draft.photos[i].file!.readAsBytes(),
                            builder: (context, snapshot) {
                              if (snapshot.hasData) {
                                return Image.memory(snapshot.data!, fit: BoxFit.cover);
                              }
                              if (snapshot.hasError) {
                                return const ColoredBox(
                                  color: Colors.black12,
                                  child: Icon(Icons.broken_image_outlined),
                                );
                              }
                              return const ColoredBox(
                                color: Colors.black12,
                                child: Center(
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                ),
                              );
                            },
                          ),
                    if (i == 0)
                      PositionedDirectional(
                        bottom: 0,
                        start: 0,
                        end: 0,
                        child: Container(
                          color: scheme.primary.withAlpha(220),
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Text(
                            S.t(context, 'cover'),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: scheme.onPrimary,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    PositionedDirectional(
                      top: 4,
                      end: 4,
                      child: InkWell(
                        onTap: () => onRemove(i),
                        child: const CircleAvatar(
                          radius: 12,
                          backgroundColor: Colors.black54,
                          child: Icon(Icons.close_rounded, size: 15, color: Colors.white),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}
