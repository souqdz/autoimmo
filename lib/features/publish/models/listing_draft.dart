import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:cross_file/cross_file.dart';

import '../../listings/models/listing.dart';

/// Photo d'un brouillon : fichier local (nouvelle) ou URL (déjà en ligne).
class DraftPhoto {
  const DraftPhoto.local(XFile this.file) : url = null;
  const DraftPhoto.remote(String this.url) : file = null;

  final XFile? file;
  final String? url;
  late final Future<Uint8List> bytes = file!.readAsBytes();
}

/// Brouillon d'annonce rempli au fil des étapes.
class ListingDraft {
  static const int maxPhotos = 8;

  ListingCategory? category;

  // Immobilier
  String operation = 'sale'; // sale | rent | exchange
  String propertyType = 'apartment';
  String deed = 'notarial'; // notarial | land_book | administrative | none
  final Set<String> amenities = {};

  // Voiture
  String fuel = 'diesel';
  String transmission = 'manual';
  String condition = 'used'; // new | used

  // Commun
  int? wilayaId;
  bool negotiable = false;
  final List<DraftPhoto> photos = [];

  // Mode modification
  String? editingId;
  List<String> originalImageUrls = [];

  final brand = TextEditingController();
  final model = TextEditingController();
  final year = TextEditingController();
  final mileage = TextEditingController();
  final area = TextEditingController();
  final rooms = TextEditingController();
  final title = TextEditingController();
  final description = TextEditingController();
  final price = TextEditingController();
  final commune = TextEditingController();
  final phone = TextEditingController();

  bool get isEditing => editingId != null;

  bool get isCar => category == ListingCategory.car;

  /// Pas de « nombre de pièces » pour un terrain ou un hangar/carcasse.
  bool get needsRooms => !isCar && propertyType != 'land' && propertyType != 'carcass';

  /// Pré-remplit un brouillon à partir d'une annonce existante.
  static ListingDraft fromListing(Listing l) {
    final d = ListingDraft();
    d.editingId = l.id;
    d.category = l.category;
    d.title.text = l.title;
    d.description.text = l.description ?? '';
    d.price.text = l.price.round().toString();
    d.negotiable = l.negotiable;
    d.wilayaId = l.wilayaId;
    d.commune.text = l.commune;
    d.phone.text = l.phone ?? '';

    final x = l.details;
    String str(String k, String fallback) => (x[k] as String?) ?? fallback;
    String txt(String k) => x[k] == null ? '' : '${x[k]}';

    if (l.category == ListingCategory.car) {
      d.brand.text = txt('brand');
      d.model.text = txt('model');
      d.year.text = txt('year');
      d.mileage.text = txt('mileage');
      d.fuel = str('fuel', 'diesel');
      d.transmission = str('transmission', 'manual');
      d.condition = str('condition', 'used');
    } else {
      d.operation = str('operation', 'sale');
      d.propertyType = str('type', 'apartment');
      d.area.text = txt('area');
      d.rooms.text = txt('rooms');
      d.deed = str('deed', 'none');
      d.amenities.addAll(((x['amenities'] as List?) ?? const []).cast<String>());
    }

    d.photos.addAll(l.imageUrls.map(DraftPhoto.remote));
    d.originalImageUrls = List.of(l.imageUrls);
    return d;
  }

  /// Ligne à insérer dans la table `listings`.
  Map<String, Object?> toRow({
    required String userId,
    required List<String> images,
  }) {
    int n(TextEditingController c) => int.tryParse(c.text.trim()) ?? 0;

    final Map<String, Object?> details;
    if (isCar) {
      details = {
        'brand': brand.text.trim(),
        'model': model.text.trim(),
        'year': n(year),
        'mileage': n(mileage),
        'fuel': fuel,
        'transmission': transmission,
        'condition': condition,
      };
    } else {
      details = {
        'operation': operation,
        'type': propertyType,
        'area': n(area),
        if (needsRooms) 'rooms': n(rooms),
        if (deed != 'none') 'deed': deed,
        if (amenities.isNotEmpty) 'amenities': amenities.toList(),
      };
    }

    return {
      'user_id': userId,
      'category': isCar ? 'car' : 'real_estate',
      'title': title.text.trim(),
      'description': description.text.trim(),
      'price': n(price),
      'negotiable': negotiable,
      'wilaya_id': wilayaId,
      'commune': commune.text.trim(),
      'phone': phone.text.trim(),
      'details': details,
      'images': images,
    };
  }

  void dispose() {
    for (final c in [
      brand, model, year, mileage, area, rooms,
      title, description, price, commune, phone,
    ]) {
      c.dispose();
    }
  }
}
