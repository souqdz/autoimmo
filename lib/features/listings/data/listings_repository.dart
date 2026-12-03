import 'package:cross_file/cross_file.dart';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../publish/models/listing_draft.dart';
import '../models/listing.dart';

class BlockedUser {
  const BlockedUser(this.id, this.name);

  final String id;
  final String? name;
}

class ListingsRepository {
  static const _bucket = 'listing-images';
  static const _select = '*, profiles(full_name, verified, account_type)';

  SupabaseClient get _db => Supabase.instance.client;

  bool get isSignedIn => _db.auth.currentUser != null;

  User _requireUser() {
    final user = _db.auth.currentUser;
    if (user == null) throw const AuthException('Not signed in');
    return user;
  }

  // ------------------------------------------------------------- lecture

  Future<List<Listing>> fetch({
    ListingCategory? category,
    int? wilayaId,
    String? query,
    int limit = 30,
    int offset = 0,
  }) async {
    var q = _db.from('listings').select(_select).eq('status', 'active');

    if (category != null) {
      q = q.eq('category', category == ListingCategory.car ? 'car' : 'real_estate');
    }
    if (wilayaId != null) q = q.eq('wilaya_id', wilayaId);

    final text = query?.trim() ?? '';
    if (text.isNotEmpty) q = q.ilike('title', '%$text%');

    final rows = await q
        .order('created_at', ascending: false)
        .range(offset, offset + limit - 1);
    return rows.map(Listing.fromMap).toList();
  }

  /// Toutes les annonces de l'utilisateur connecté (tous statuts).
  Future<List<Listing>> fetchMine() async {
    final user = _requireUser();
    final rows = await _db
        .from('listings')
        .select(_select)
        .eq('user_id', user.id)
        .order('created_at', ascending: false);
    return rows.map(Listing.fromMap).toList();
  }

  // ------------------------------------------------------------- écriture

  Future<Listing> create(ListingDraft draft) async {
    final user = _requireUser();
    final uploaded = <String>[];
    try {
      final urls = await _resolvePhotos(user.id, draft.photos, uploaded);
      final row = await _db
          .from('listings')
          .insert(draft.toRow(userId: user.id, images: urls))
          .select(_select)
          .single();
      return Listing.fromMap(row);
    } catch (_) {
      await _removePaths(uploaded); // nettoyage des photos déjà envoyées
      rethrow;
    }
  }

  Future<Listing> update(String id, ListingDraft draft) async {
    final user = _requireUser();
    final uploaded = <String>[];
    try {
      final urls = await _resolvePhotos(user.id, draft.photos, uploaded);
      final row = draft.toRow(userId: user.id, images: urls)..remove('user_id');
      final updated = await _db
          .from('listings')
          .update(row)
          .eq('id', id)
          .select(_select)
          .single();

      // Supprime du stockage les photos retirées par l'utilisateur.
      await _removeUrls(draft.originalImageUrls.where((u) => !urls.contains(u)));
      return Listing.fromMap(updated);
    } catch (_) {
      await _removePaths(uploaded);
      rethrow;
    }
  }

  /// status : 'active' ou 'sold' (les seules transitions autorisées par la RLS).
  Future<Listing> setStatus(String id, String status) async {
    _requireUser();
    final row = await _db
        .from('listings')
        .update({'status': status})
        .eq('id', id)
        .select(_select)
        .single();
    return Listing.fromMap(row);
  }

  Future<void> delete(Listing listing) async {
    _requireUser();
    await _db.from('listings').delete().eq('id', listing.id);
    await _removeUrls(listing.imageUrls);
  }

  // -------------------------------------------------------------- favoris

  Future<Set<String>> fetchFavoriteIds() async {
    final user = _db.auth.currentUser;
    if (user == null) return {};
    final rows =
        await _db.from('favorites').select('listing_id').eq('user_id', user.id);
    return rows.map((r) => r['listing_id'] as String).toSet();
  }

  Future<List<Listing>> fetchFavorites() async {
    final ids = await fetchFavoriteIds();
    if (ids.isEmpty) return [];
    final rows = await _db
        .from('listings')
        .select(_select)
        .inFilter('id', ids.toList())
        .order('created_at', ascending: false);
    return rows.map(Listing.fromMap).toList();
  }

  Future<void> setFavorite(String listingId, bool value) async {
    final user = _requireUser();
    if (value) {
      await _db
          .from('favorites')
          .upsert({'user_id': user.id, 'listing_id': listingId});
    } else {
      await _db
          .from('favorites')
          .delete()
          .eq('user_id', user.id)
          .eq('listing_id', listingId);
    }
  }

  // ----------------------------------------------------------- signalement

  /// Un utilisateur ne peut signaler qu'une fois la même annonce :
  /// un doublon (code 23505) est traité comme un succès.
  Future<void> reportListing(String listingId, String reason, {String? details}) async {
    final user = _requireUser();
    final extra = details?.trim() ?? '';
    try {
      await _db.from('reports').insert({
        'listing_id': listingId,
        'reporter_id': user.id,
        'reason': reason,
        if (extra.isNotEmpty) 'details': extra,
      });
    } on PostgrestException catch (e) {
      if (e.code != '23505') rethrow;
    }
  }

  // ------------------------------------------------------------------ blocage

  Future<void> blockUser(String userId) async {
    final me = _requireUser();
    try {
      await _db
          .from('blocked_users')
          .insert({'blocker_id': me.id, 'blocked_id': userId});
    } on PostgrestException catch (e) {
      if (e.code != '23505') rethrow; // déjà bloqué
    }
  }

  Future<void> unblockUser(String userId) async {
    final me = _requireUser();
    await _db
        .from('blocked_users')
        .delete()
        .eq('blocker_id', me.id)
        .eq('blocked_id', userId);
  }

  Future<List<BlockedUser>> fetchBlockedUsers() async {
    final me = _requireUser();
    final rows = await _db
        .from('blocked_users')
        .select('blocked_id, profiles!blocked_id(full_name)')
        .eq('blocker_id', me.id)
        .order('created_at', ascending: false);
    return [
      for (final r in rows)
        BlockedUser(
          r['blocked_id'] as String,
          (r['profiles'] as Map?)?['full_name'] as String?,
        ),
    ];
  }

  // ------------------------------------------------------ suppression de compte

  /// Supprime les photos (API Storage), puis le compte et ses données (RPC),
  /// puis ferme la session locale.
  Future<void> deleteAccount() async {
    final user = _requireUser();
    await _removeAllUserPhotos(user.id);
    await _db.rpc('delete_my_account');
    await _db.auth.signOut(scope: SignOutScope.local);
  }

  Future<void> _removeAllUserPhotos(String userId) async {
    final storage = _db.storage.from(_bucket);
    for (var round = 0; round < 50; round++) {
      final files = await storage.list(
        path: userId,
        searchOptions: const SearchOptions(limit: 100),
      );
      if (files.isEmpty) return;
      await storage.remove([for (final f in files) '$userId/${f.name}']);
      if (files.length < 100) return;
    }
  }

  // -------------------------------------------------------------- photos

  /// Envoie les nouvelles photos (locales) et renvoie la liste ordonnée d'URLs
  /// finales. Les chemins envoyés sont ajoutés à [uploaded] pour le nettoyage.
  Future<List<String>> _resolvePhotos(
    String userId,
    List<DraftPhoto> photos,
    List<String> uploaded,
  ) async {
    final storage = _db.storage.from(_bucket);
    final stamp = DateTime.now().millisecondsSinceEpoch;

    return Future.wait([
      for (var i = 0; i < photos.length; i++)
        () async {
          final photo = photos[i];
          if (photo.url != null) return photo.url!; // déjà en ligne
          final localFile = photo.file!;
          final remotePath = '$userId/$stamp-$i.${_extension(localFile.name)}';
          await storage.uploadBinary(
            remotePath,
            await localFile.readAsBytes(),
            fileOptions: FileOptions(contentType: _mime(localFile.name)),
          );
          uploaded.add(remotePath);
          return storage.getPublicUrl(remotePath);
        }(),
    ]);
  }

  Future<void> _removeUrls(Iterable<String> urls) async {
    final marker = '/$_bucket/';
    final paths = <String>[];
    for (final url in urls) {
      final i = url.indexOf(marker);
      if (i >= 0) paths.add(Uri.decodeComponent(url.substring(i + marker.length)));
    }
    await _removePaths(paths);
  }

  Future<void> _removePaths(List<String> paths) async {
    if (paths.isEmpty) return;
    try {
      await _db.storage.from(_bucket).remove(paths);
    } catch (_) {
      // Nettoyage « best effort » : on ne fait pas échouer l'opération.
    }
  }

  String _extension(String path) {
    final i = path.lastIndexOf('.');
    if (i < 0 || i == path.length - 1) return 'jpg';
    final ext = path.substring(i + 1).toLowerCase();
    return const {'jpg', 'jpeg', 'png', 'webp'}.contains(ext) ? ext : 'jpg';
  }

  String _mime(String path) {
    final ext = _extension(path);
    if (ext == 'png') return 'image/png';
    if (ext == 'webp') return 'image/webp';
    return 'image/jpeg';
  }
}
