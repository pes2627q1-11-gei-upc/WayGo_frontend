import 'package:flutter/material.dart';
import 'package:waygo/l10n/localizations.dart';

import 'availability_notifications_screen.dart';
import '../widgets/availability_alert_confirmation.dart';

import '../../domain/models/map_place.dart';
import '../../domain/models/availability_alert.dart';
import '../widgets/common/waygo_bottom_navigation_bar.dart';
import '../widgets/map_widgets.dart';
import '../widgets/share_place_button.dart';
import '../controllers/favorites_bloc.dart';
import '../widgets/favorites/favorite_place_button.dart';

const _forest = Color(0xFF2B4E3E);
const _green = Color(0xFF6BA747);

class PlaceDetailsScreen extends StatefulWidget {
  const PlaceDetailsScreen({
    super.key,
    required this.place,
    required this.onDirections,
    required this.onDestinationSelected,
    this.demoData = false,
    this.reviewsSection,
    this.createAvailabilityAlert,
    this.loadAvailabilityAlertActive,
    this.deactivateAvailabilityAlert,
    this.favoritesBloc,
    this.baseUrl,
    this.accessToken,
    this.isGuest = false,
    this.selectedNavigationIndex = 0,
  });

  final MapPlace place;
  final FavoritesBloc? favoritesBloc;
  final Uri? baseUrl;
  final String? accessToken;
  final bool isGuest;
  final int selectedNavigationIndex;
  final Future<bool> Function()? createAvailabilityAlert;
  final Future<bool> Function()? loadAvailabilityAlertActive;
  // El adaptador deberá completar solo tras una respuesta de éxito del servidor.
  final Future<void> Function()? deactivateAvailabilityAlert;
  final VoidCallback onDirections;
  final ValueChanged<int> onDestinationSelected;
  final bool demoData;
  // Aquí se incorporarán las reseñas cuando exista esa funcionalidad.
  final Widget? reviewsSection;

  @override
  State<PlaceDetailsScreen> createState() => _PlaceDetailsScreenState();
}

class _PlaceDetailsScreenState extends State<PlaceDetailsScreen> with WidgetsBindingObserver {
  bool _alertActive = false;
  bool _deactivationOpen = false;
  bool _checkingAlert = false;
  bool _alertCheckFailed = false;
  int _alertRequest = 0;

  @override
  void initState() {
    super.initState();
    _checkAlert();
    WidgetsBinding.instance.addObserver(this);
    AvailabilityAlertEvents.instance.addListener(_checkAlert);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    AvailabilityAlertEvents.instance.removeListener(_checkAlert);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _checkAlert();
  }

  Future<void> _checkAlert() async {
    final request = ++_alertRequest;
    final load = widget.loadAvailabilityAlertActive;
    if (load == null) return;
    setState(() { _checkingAlert = true; _alertCheckFailed = false; });
    try {
      final active = await load();
      if (mounted && request == _alertRequest) {
        setState(() => _alertActive = active);
      }
    } catch (_) {
      if (mounted && request == _alertRequest) {
        setState(() => _alertCheckFailed = true);
      }
    } finally {
      if (mounted && request == _alertRequest) {
        setState(() => _checkingAlert = false);
      }
    }
  }

  @override
  void didUpdateWidget(covariant PlaceDetailsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.place.id != widget.place.id ||
        oldWidget.place.kind != widget.place.kind) {
      _alertActive = false;
      _checkingAlert = false;
      _alertCheckFailed = false;
      _checkAlert();
    }
  }

  Future<void> _confirmDeactivation() async {
    if (_deactivationOpen) return;
    _deactivationOpen = true;
    try {
      final deactivated = await confirmAvailabilityAlertRemoval(
        context,
        stationName: widget.place.name,
        deactivateAlert: widget.deactivateAvailabilityAlert,
      );
      if (mounted && deactivated == true) {
        setState(() => _alertActive = false);
      }
    } finally {
      _deactivationOpen = false;
    }
  }

  Future<bool> _createAlert() async {
    final create = widget.createAvailabilityAlert;
    if (create == null) {
      throw StateError('Alta de avisos no configurada');
    }
    final created = await create();
    // Tanto 201 como 200 confirman que existe un aviso en el servidor.
    if (mounted) setState(() => _alertActive = true);
    return created;
  }

  @override
  Widget build(BuildContext context) {
    final place = widget.place;
    final demoData = widget.demoData;
    final reviewsSection = widget.reviewsSection;
    final onDirections = widget.onDirections;
    final onDestinationSelected = widget.onDestinationSelected;
    final bike = place.kind == PlaceKind.bikeStation;
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9F6),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF7F9F6),
        foregroundColor: _forest,
        title: Text(
          bike
              ? context.l10n.stationDetails
              : context.l10n.chargingPointDetails,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        actions: [
          SharePlaceButton(place: place, demoData: demoData),
          FavoritePlaceButton(
            place: place,
            bloc: widget.favoritesBloc,
            baseUrl: widget.baseUrl,
            accessToken: widget.accessToken,
            demoData: widget.demoData && widget.favoritesBloc == null,
            isGuest: widget.isGuest,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: _forest,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      bike ? Icons.pedal_bike : Icons.ev_station_outlined,
                      color: const Color(0xFFD8E9CB),
                      size: 24,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        bike
                            ? context.l10n.bikeStation
                            : context.l10n.chargingPoint,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  mapText(place.name, context.l10n.nameUnavailable),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 23,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  mapText(place.address, context.l10n.locationUnavailable),
                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEAF4E8),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    context.localizedPlaceText(place.availabilityText) ??
                        context.l10n.statusUnavailable,
                    style: const TextStyle(
                      color: _forest,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          if (place.infoSections.isNotEmpty)
            for (final section in place.infoSections)
              _InfoCard(section: section)
          else
            _InfoCard(
              section: PlaceInfoSection(
                bike ? context.l10n.stationData : context.l10n.chargingData,
                {
                  context.l10n.information: mapText(
                    context.localizedPlaceText(place.summary),
                    context.l10n.unavailable,
                  ),
                  if (place.description?.trim().isNotEmpty == true)
                    context.l10n.description: context.localizedPlaceText(
                      place.description,
                    )!,
                  for (var i = 0; i < place.details.length; i++)
                    context.l10n.detailNumber(i + 1): context
                        .localizedPlaceText(place.details[i])!,
                },
              ),
            ),
          const SizedBox(height: 4),
          FilledButton.icon(
            onPressed: onDirections,
            icon: const Icon(Icons.directions_outlined, size: 20),
            label: Text(context.l10n.directions),
            style: FilledButton.styleFrom(
              backgroundColor: _green,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(48),
            ),
          ),
          if (place.canRequestAvailability || _alertActive || _checkingAlert || _alertCheckFailed) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _checkingAlert ? null : _alertCheckFailed ? _checkAlert : _alertActive ? _confirmDeactivation : () => showAvailabilityAlertEntry(
                context, place,
                createAlert: widget.createAvailabilityAlert == null ? null : _createAlert,
              ),
              icon: Icon(
                _alertActive ? Icons.notifications_active : Icons.notifications_none,
              ),
              label: Text(
                _checkingAlert
                    ? context.l10n.checkingAlert
                    : _alertCheckFailed
                    ? context.l10n.retryAlertCheck
                    : _alertActive
                    ? context.l10n.activeAlert
                    : context.l10n.notifyAvailability,
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: _forest,
                disabledForegroundColor: _forest,
                backgroundColor: _alertActive ? const Color(0xFFEAF4E8) : null,
                minimumSize: const Size.fromHeight(48),
              ),
            ),
          ],
          if (demoData)
            Padding(
              padding: EdgeInsets.only(top: 12),
              child: Text(
                context.l10n.demoDataAndLocation,
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.black54, fontSize: 12),
              ),
            ),
          // Sin valoraciones ni reseñas ficticias mientras no estén implementadas.
          if (reviewsSection != null) ...[
            const SizedBox(height: 24),
            reviewsSection,
          ],
        ],
      ),
      bottomNavigationBar: WayGoBottomNavigationBar(
        selectedIndex: widget.selectedNavigationIndex,
        onDestinationSelected: onDestinationSelected,
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.section});
  final PlaceInfoSection section;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 14),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0xFFE1E7DF)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.localizedPlaceText(section.title)!,
          style: const TextStyle(
            color: _forest,
            fontWeight: FontWeight.w700,
            fontSize: 15,
          ),
        ),
        const Divider(height: 24, color: Color(0xFFE9EDE7)),
        LayoutBuilder(
          builder: (context, constraints) {
            // Una columna con texto grande o poco espacio para evitar recortes.
            final columns =
                constraints.maxWidth < 270 ||
                    MediaQuery.textScalerOf(context).scale(14) > 20
                ? 1
                : 2;
            final width = (constraints.maxWidth - (columns - 1) * 16) / columns;
            return Wrap(
              spacing: 16,
              runSpacing: 18,
              children: [
                for (final field in section.fields.entries)
                  SizedBox(
                    width: width,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.localizedPlaceText(field.key)!,
                          style: const TextStyle(
                            color: Colors.black54,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          context.localizedPlaceText(field.value)!,
                          style: const TextStyle(
                            color: _forest,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    ),
  );
}
