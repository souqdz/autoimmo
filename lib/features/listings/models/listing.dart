enum ListingCategory { car, realEstate }

class Listing {
  const Listing({
    required this.id,
    required this.category,
    required this.title,
    required this.price,
    required this.wilayaId,
    required this.commune,
    required this.createdAt,
    required this.details,
    this.userId,
    this.description,
    this.phone,
    this.sellerName,
    this.status = 'active',
    this.negotiable = false,
    this.verifiedSeller = false,
    this.isAgency = false,
    this.imageUrls = const [],
  });

  final String id;
  final String? userId;
  final ListingCategory category;
  final String title;
  final String? description;
  final num price;
  final bool negotiable;
  final int wilayaId;
  final String commune;
  final String? phone;
  final String? sellerName;

  /// pending | active | sold | rejected
  final String status;
  final DateTime createdAt;
  final bool verifiedSeller;
  final bool isAgency;
  final List<String> imageUrls;

  /// Voiture : brand, model, year, mileage, fuel, transmission, condition
  /// Immobilier : operation, type, area, rooms, deed, amenities
  final Map<String, Object?> details;

  /// Construit une annonce depuis une ligne Supabase
  /// (select '*, profiles(verified, account_type)').
  factory Listing.fromMap(Map<String, dynamic> m) {
    final profile = (m['profiles'] as Map?)?.cast<String, dynamic>() ?? const {};
    return Listing(
      id: m['id'] as String,
      userId: m['user_id'] as String?,
      category:
          m['category'] == 'car' ? ListingCategory.car : ListingCategory.realEstate,
      title: m['title'] as String,
      description: m['description'] as String?,
      price: m['price'] as num,
      negotiable: m['negotiable'] as bool? ?? false,
      wilayaId: m['wilaya_id'] as int,
      commune: m['commune'] as String? ?? '',
      phone: m['phone'] as String?,
      sellerName: profile['full_name'] as String?,
      status: m['status'] as String? ?? 'active',
      createdAt: DateTime.parse(m['created_at'] as String).toLocal(),
      verifiedSeller: profile['verified'] as bool? ?? false,
      isAgency: profile['account_type'] == 'agency',
      details: Map<String, Object?>.from(m['details'] as Map? ?? const {}),
      imageUrls: List<String>.from(m['images'] as List? ?? const []),
    );
  }
}
