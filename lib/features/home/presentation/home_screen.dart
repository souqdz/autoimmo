import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/constants/wilayas.dart';
import '../../../core/l10n/app_strings.dart';
import '../../auth/presentation/auth_screen.dart';
import '../../listings/data/listings_repository.dart';
import '../../listings/models/listing.dart';
import '../../listings/presentation/listing_detail_screen.dart';
import '../../listings/presentation/widgets/listing_card.dart';
import '../../profile/presentation/profile_tab.dart';
import '../../publish/presentation/publish_screen.dart';
import 'widgets/wilaya_picker_sheet.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _repo = ListingsRepository();

  int _tab = 0;
  String _query = '';
  ListingCategory? _category; // null = tout
  int? _wilayaId; // null = toutes
  Timer? _debounce;
  StreamSubscription<AuthState>? _authSub;

  List<Listing> _items = [];
  bool _loading = true;
  Object? _error;
  int _seq = 0; // ignore les réponses obsolètes

  Set<String> _favoriteIds = {};
  List<Listing> _favItems = [];
  bool _favLoading = false;

  @override
  void initState() {
    super.initState();
    _load();
    _loadFavoriteIds();
    _authSub = Supabase.instance.client.auth.onAuthStateChange.listen((_) {
      if (!mounted) return;
      setState(() {});
      _loadFavoriteIds();
      if (_tab == 1) _loadFavorites();
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _authSub?.cancel();
    super.dispose();
  }

  // ------------------------------------------------------------------ data

  Future<void> _load() async {
    final seq = ++_seq;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await _repo.fetch(
        category: _category,
        wilayaId: _wilayaId,
        query: _query,
      );
      if (!mounted || seq != _seq) return;
      setState(() {
        _items = items;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || seq != _seq) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  Future<void> _loadFavoriteIds() async {
    try {
      final ids = await _repo.fetchFavoriteIds();
      if (!mounted) return;
      setState(() => _favoriteIds = ids);
    } catch (_) {}
  }

  Future<void> _loadFavorites() async {
    if (!_repo.isSignedIn) {
      setState(() => _favItems = []);
      return;
    }
    setState(() => _favLoading = true);
    try {
      final items = await _repo.fetchFavorites();
      if (!mounted) return;
      setState(() {
        _favItems = items;
        _favLoading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _favLoading = false);
    }
  }

  Future<bool> _requireLogin() async {
    final ok = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const AuthScreen()),
    );
    return mounted && ok == true;
  }

  /// Retourne le nouvel état du favori, ou null (connexion annulée / échec).
  Future<bool?> _toggleFavorite(Listing l) async {
    if (!_repo.isSignedIn && !await _requireLogin()) return null;
    final makeFavorite = !_favoriteIds.contains(l.id);
    setState(() {
      if (makeFavorite) {
        _favoriteIds = {..._favoriteIds, l.id};
      } else {
        _favoriteIds = {..._favoriteIds}..remove(l.id);
      }
    });
    try {
      await _repo.setFavorite(l.id, makeFavorite);
      if (mounted && _tab == 1) _loadFavorites();
      return makeFavorite;
    } catch (_) {
      if (mounted) {
        _loadFavoriteIds(); // annule la mise à jour optimiste
        _snack('action_error');
      }
      return null;
    }
  }

  Future<void> _openDetail(Listing l) async {
    final blocked = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ListingDetailScreen(
          listing: l,
          isFavorite: _favoriteIds.contains(l.id),
          onToggleFavorite: () => _toggleFavorite(l),
        ),
      ),
    );
    if (!mounted || blocked != true) return;
    _load();
    if (_tab == 1) _loadFavorites();
    _snack('user_blocked');
  }

  Future<void> _openPublish() async {
    if (!_repo.isSignedIn && !await _requireLogin()) return;
    if (!mounted) return;
    final created = await Navigator.of(context).push<Listing>(
      MaterialPageRoute(builder: (_) => const PublishScreen()),
    );
    if (!mounted || created == null) return;
    setState(() {
      _tab = 0;
      _category = null;
      _wilayaId = null;
    });
    _load();
    _snack('published_ok');
  }

  void _snack(String key) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(S.t(context, key))));
  }

  // ----------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    // Garantit la reconstruction de l'écran quand la langue change.
    Localizations.localeOf(context);

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const Icon(Icons.home_work_rounded),
            const SizedBox(width: 8),
            Text(S.t(context, 'app_name')),
          ],
        ),
        actions: [
          TextButton(
            onPressed: AppLocale.toggle,
            child: Text(S.t(context, 'switch_lang')),
          ),
          IconButton(
            onPressed: () {},
            icon: const Icon(Icons.notifications_none_rounded),
          ),
        ],
      ),
      body: switch (_tab) {
        0 => _buildHome(context),
        1 => _buildFavorites(context),
        2 => _emptyState(context, Icons.construction_rounded, 'coming_soon'),
        _ => ProfileTab(onListingsChanged: _load),
      },
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openPublish,
        icon: const Icon(Icons.add_rounded),
        label: Text(S.t(context, 'publish')),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) {
          setState(() => _tab = i);
          if (i == 1) _loadFavorites();
        },
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.home_outlined),
            selectedIcon: const Icon(Icons.home_rounded),
            label: S.t(context, 'home'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.favorite_border_rounded),
            selectedIcon: const Icon(Icons.favorite_rounded),
            label: S.t(context, 'favorites'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.chat_bubble_outline_rounded),
            selectedIcon: const Icon(Icons.chat_bubble_rounded),
            label: S.t(context, 'messages'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.person_outline_rounded),
            selectedIcon: const Icon(Icons.person_rounded),
            label: S.t(context, 'profile'),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------- Accueil
  Widget _buildHome(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: TextField(
            onChanged: (v) {
              _query = v;
              _debounce?.cancel();
              _debounce = Timer(const Duration(milliseconds: 400), _load);
            },
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: S.t(context, 'search_hint'),
              prefixIcon: const Icon(Icons.search),
              contentPadding: const EdgeInsets.symmetric(vertical: 0),
            ),
          ),
        ),
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              _gap(_categoryChip(context, null, 'all', Icons.apps_rounded)),
              _gap(_categoryChip(
                  context, ListingCategory.car, 'cars', Icons.directions_car_rounded)),
              _gap(_categoryChip(context, ListingCategory.realEstate, 'real_estate',
                  Icons.apartment_rounded)),
              _gap(_wilayaChip(context)),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              _loading ? '' : '${_items.length} ${S.t(context, 'results')}',
              style: Theme.of(context)
                  .textTheme
                  .labelLarge
                  ?.copyWith(color: scheme.outline),
            ),
          ),
        ),
        Expanded(child: _homeList(context)),
      ],
    );
  }

  Widget _homeList(BuildContext context) {
    if (_loading && _items.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null && _items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.cloud_off_rounded,
                  size: 56, color: Theme.of(context).colorScheme.outline),
              const SizedBox(height: 12),
              Text(S.t(context, 'load_error'),
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 12),
              FilledButton.tonal(
                onPressed: _load,
                child: Text(S.t(context, 'retry')),
              ),
            ],
          ),
        ),
      );
    }
    if (_items.isEmpty) {
      return _emptyState(context, Icons.search_off_rounded, 'no_results',
          hintKey: 'no_results_hint');
    }
    return RefreshIndicator(onRefresh: _load, child: _listView(_items));
  }

  Widget _gap(Widget child) => Padding(
        padding: const EdgeInsetsDirectional.only(end: 8),
        child: child,
      );

  Widget _categoryChip(
    BuildContext context,
    ListingCategory? value,
    String labelKey,
    IconData icon,
  ) {
    return ChoiceChip(
      avatar: Icon(icon, size: 18),
      label: Text(S.t(context, labelKey)),
      selected: _category == value,
      onSelected: (_) {
        setState(() => _category = value);
        _load();
      },
    );
  }

  Widget _wilayaChip(BuildContext context) {
    final id = _wilayaId;
    return InputChip(
      avatar: const Icon(Icons.location_on_outlined, size: 18),
      label: Text(id == null
          ? S.t(context, 'all_wilayas')
          : Wilaya.byId(id).label(context)),
      selected: id != null,
      onPressed: () async {
        final r = await showWilayaPicker(context, selected: _wilayaId);
        if (!mounted || r == null) return;
        setState(() => _wilayaId = r == 0 ? null : r);
        _load();
      },
      onDeleted: id == null
          ? null
          : () {
              setState(() => _wilayaId = null);
              _load();
            },
    );
  }

  Widget _listView(List<Listing> items) {
    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
      itemCount: items.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, i) {
        final l = items[i];
        return ListingCard(
          listing: l,
          isFavorite: _favoriteIds.contains(l.id),
          onFavorite: () => _toggleFavorite(l),
          onTap: () => _openDetail(l),
        );
      },
    );
  }

  // --------------------------------------------------------------- Favoris
  Widget _buildFavorites(BuildContext context) {
    if (!_repo.isSignedIn) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.favorite_border_rounded,
                  size: 56, color: Theme.of(context).colorScheme.outline),
              const SizedBox(height: 12),
              Text(S.t(context, 'login_required'),
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _requireLogin,
                child: Text(S.t(context, 'login')),
              ),
            ],
          ),
        ),
      );
    }
    if (_favLoading && _favItems.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    final favs = _favItems.where((l) => _favoriteIds.contains(l.id)).toList();
    if (favs.isEmpty) {
      return _emptyState(context, Icons.favorite_border_rounded, 'no_favorites');
    }
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: RefreshIndicator(onRefresh: _loadFavorites, child: _listView(favs)),
    );
  }

  Widget _emptyState(BuildContext context, IconData icon, String titleKey,
      {String? hintKey}) {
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
              S.t(context, titleKey),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (hintKey != null) ...[
              const SizedBox(height: 4),
              Text(
                S.t(context, hintKey),
                textAlign: TextAlign.center,
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(color: scheme.outline),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
