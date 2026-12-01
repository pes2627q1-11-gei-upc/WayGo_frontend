import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/repositories/api_favorites_impl.dart';
import '../../data/repositories/api_map_places_impl.dart';
import '../../data/repositories/api_availability_alerts.dart';
import '../../domain/adapters/favorites.dart';
import '../../domain/models/map_place.dart';
import '../controllers/favorites_bloc.dart';
import '../widgets/common/waygo_bottom_navigation_bar.dart';
import '../widgets/favorites/favorite_card.dart';
import 'place_details_screen.dart';

class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({
    super.key,
    required this.onDestinationSelected,
    this.isGuest = false,
    this.source,
    this.baseUrl,
    this.accessToken,
    this.openDirections,
  });
  final ValueChanged<int> onDestinationSelected;
  final bool isGuest;
  final Favorites? source;
  final Uri? baseUrl;
  final String? accessToken;
  final Future<void> Function(MapPlace)? openDirections;
  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  late final FavoritesBloc _bloc;
  bool _openingDetails = false;

  Uri get _baseUrl => widget.baseUrl ?? Uri.parse('http://localhost:8080');

  Future<T> _withAlerts<T>(
    Future<T> Function(ApiAvailabilityAlerts) action,
  ) async {
    final api = ApiAvailabilityAlerts(
      baseUrl: _baseUrl,
      accessToken: widget.accessToken ?? '',
      isGuest: widget.isGuest,
    );
    try {
      return await action(api);
    } finally {
      api.dispose();
    }
  }

  @override
  void initState() {
    super.initState();
    _bloc = FavoritesBloc(
      widget.source ??
          ApiFavoritesImpl(
            baseUrl: widget.baseUrl ?? Uri.parse('http://localhost:8080'),
            accessToken: widget.accessToken ?? '',
          ),
    )..addListener(_refresh);
    if (!widget.isGuest) _bloc.load();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _bloc.removeListener(_refresh);
    if (widget.source == null && _bloc.source is ApiFavoritesImpl) {
      (_bloc.source as ApiFavoritesImpl).dispose();
    }
    _bloc.dispose();
    super.dispose();
  }

  Future<void> _directions(MapPlace place) async {
    try {
      if (widget.openDirections != null) {
        await widget.openDirections!(place);
        return;
      }
      if (!await launchUrl(
        googleMapsDirectionsUri(place),
        mode: LaunchMode.externalApplication,
      )) {
        throw StateError('Google Maps no disponible');
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se pudo abrir Google Maps. Inténtalo de nuevo.'),
          ),
        );
      }
    }
  }

  Future<void> _remove(MapPlace place) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('¿Eliminar de favoritos?'),
        content: Text(
          place.kind == PlaceKind.charger
              ? 'Este punto de carga dejará de aparecer en tus favoritos.'
              : 'Esta estación dejará de aparecer en tus favoritos.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    // Solo se envía la petición cuando el usuario confirma.
    if (confirmed != true || !mounted) return;
    await _bloc.setFavorite(place, false);
  }

  Future<void> _details(MapPlace savedPlace) async {
    if (_openingDetails || _bloc.loading || _bloc.busy) return;
    final route = ModalRoute.of(context);
    setState(() => _openingDetails = true);
    try {
      // El detalle se consulta de nuevo para no mostrar la disponibilidad de la lista.
      MapPlace? place = savedPlace;
      if (widget.source == null || widget.source is ApiFavoritesImpl) {
        final api = ApiMapPlacesImpl(baseUrl: _baseUrl);
        try {
          place = await api.getPlace(savedPlace);
        } finally {
          api.dispose();
        }
      }
      if (!mounted || route?.isCurrent != true) return;
      if (place == null ||
          place.id != savedPlace.id ||
          place.kind != savedPlace.kind) {
        throw StateError('Punto no disponible');
      }
      final currentPlace = place;
      _bloc.updatePlace(currentPlace);
      final canManageAlerts =
          !widget.isGuest && widget.accessToken?.isNotEmpty == true;
      await Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (detailContext) => PlaceDetailsScreen(
            place: currentPlace,
            demoData: false,
            baseUrl: _baseUrl,
            accessToken: widget.accessToken,
            isGuest: widget.isGuest,
            selectedNavigationIndex: 2,
            favoritesBloc: _bloc,
            loadAvailabilityAlertActive: canManageAlerts
                ? () => _withAlerts((api) => api.isActiveFor(currentPlace))
                : null,
            createAvailabilityAlert: canManageAlerts
                ? () => _withAlerts((api) => api.create(currentPlace))
                : null,
            deactivateAvailabilityAlert: canManageAlerts
                ? () => _withAlerts((api) => api.deleteForPlace(currentPlace))
                : null,
            onDirections: () => _directions(currentPlace),
            onDestinationSelected: (index) {
              Navigator.pop(detailContext);
              if (index != 2) widget.onDestinationSelected(index);
            },
          ),
        ),
      );
    } catch (_) {
      if (mounted && route?.isCurrent == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No se pudo cargar el detalle del favorito. Inténtalo de nuevo.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _openingDetails = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF7F9F6),
    appBar: AppBar(
      automaticallyImplyLeading: false,
      backgroundColor: const Color(0xFFF7F9F6),
      title: const Text(
        'Favoritos',
        style: TextStyle(
          color: Color(0xFF2B4E3E),
          fontSize: 25,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    body: widget.isGuest
        ? const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Inicia sesión con una cuenta registrada para gestionar tus favoritos.',
                textAlign: TextAlign.center,
              ),
            ),
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 0, 22, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${_bloc.places.length} ${_bloc.places.length == 1 ? 'ubicación guardada' : 'ubicaciones guardadas'}',
                      style: const TextStyle(
                        color: Colors.black54,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              if (_bloc.busy || _openingDetails)
                const LinearProgressIndicator(),
              if (_bloc.error != null)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Text(_bloc.error!, textAlign: TextAlign.center),
                      TextButton(
                        onPressed: _bloc.loading || _bloc.busy
                            ? null
                            : _bloc.load,
                        child: const Text('Reintentar'),
                      ),
                    ],
                  ),
                ),
              Expanded(
                child: _bloc.loading && _bloc.places.isEmpty
                    ? const Center(child: CircularProgressIndicator())
                    : RefreshIndicator(
                        onRefresh: () async {
                          if (!_openingDetails) await _bloc.load();
                        },
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(18, 0, 18, 20),
                          physics: const AlwaysScrollableScrollPhysics(),
                          children: [
                            if (_bloc.places.isEmpty && _bloc.error == null)
                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 64),
                                child: Column(
                                  children: [
                                    Icon(
                                      Icons.favorite_border,
                                      size: 60,
                                      color: Color(0xFF6BA747),
                                    ),
                                    SizedBox(height: 16),
                                    Text(
                                      'Todavía no tienes favoritos',
                                      style: TextStyle(
                                        color: Color(0xFF2B4E3E),
                                        fontWeight: FontWeight.w700,
                                        fontSize: 18,
                                      ),
                                    ),
                                    SizedBox(height: 8),
                                    Text(
                                      'Guarda una estación o punto de carga desde el corazón de su ficha.',
                                      textAlign: TextAlign.center,
                                    ),
                                  ],
                                ),
                              ),
                            for (final place in _bloc.places)
                              FavoriteCard(
                                key: ValueKey(favoriteKey(place)),
                                place: place,
                                busy:
                                    _bloc.busy ||
                                    _bloc.loading ||
                                    _openingDetails,
                                onRemove: () => _remove(place),
                                onDetails: () => _details(place),
                                onDirections: () => _directions(place),
                              ),
                          ],
                        ),
                      ),
              ),
            ],
          ),
    bottomNavigationBar: WayGoBottomNavigationBar(
      selectedIndex: 2,
      onDestinationSelected: (index) {
        if (index != 2) widget.onDestinationSelected(index);
      },
    ),
  );
}
