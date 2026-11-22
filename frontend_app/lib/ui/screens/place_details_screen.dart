import 'package:flutter/material.dart';
import 'availability_notifications_screen.dart';

import '../../domain/models/map_place.dart';
import '../widgets/common/waygo_bottom_navigation_bar.dart';
import '../widgets/map_widgets.dart';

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
  });

  final MapPlace place;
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

class _PlaceDetailsScreenState extends State<PlaceDetailsScreen> {
  bool _alertActive = false;
  bool _deactivationOpen = false;
  bool _checkingAlert = false;
  bool _alertCheckFailed = false;
  int _alertRequest = 0;

  @override
  void initState() {
    super.initState();
    _checkAlert();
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
    bool submitting = false;
    String? error;
    try {
      final deactivated = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, updateDialog) => PopScope(
            canPop: !submitting,
            child: AlertDialog(
              title: const Text('Desactivar aviso'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('¿Estás seguro de que quieres desactivar el aviso de disponibilidad?'),
                  const SizedBox(height: 8),
                  Text(widget.place.name),
                  if (submitting) ...[
                    const SizedBox(height: 16),
                    const LinearProgressIndicator(),
                  ],
                  if (error != null) ...[
                    const SizedBox(height: 16),
                    Text(error!),
                  ],
                ],
              ),
              actions: [
                TextButton(
                  onPressed: submitting ? null : () => Navigator.pop(dialogContext, false),
                  child: const Text('Cancelar'),
                ),
                TextButton(
                  onPressed: submitting ? null : () async {
                    final deactivate = widget.deactivateAvailabilityAlert;
                    if (deactivate == null) {
                      updateDialog(() {
                        error = 'La desactivación estará disponible próximamente. Tu aviso sigue activo.';
                      });
                      return;
                    }
                    updateDialog(() { submitting = true; error = null; });
                    try {
                      await deactivate();
                      if (dialogContext.mounted) Navigator.pop(dialogContext, true);
                    } catch (_) {
                      if (dialogContext.mounted) {
                        updateDialog(() {
                          submitting = false;
                          error = 'No se pudo desactivar el aviso. Inténtalo de nuevo.';
                        });
                      }
                    }
                  },
                  child: const Text('Aceptar'),
                ),
              ],
            ),
          ),
        ),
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
          bike ? 'Detalles de la estación' : 'Detalles del punto de carga',
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: 'Añadir a preferidos (próximamente)',
            onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Preferidos estará disponible próximamente.'),
              ),
            ),
            icon: const Icon(Icons.favorite_border),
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
                        bike ? 'Estación de bicicletas' : 'Punto de carga',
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
                  mapText(place.name, 'Nombre no disponible'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 23,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  mapText(place.address, 'Ubicación no disponible'),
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
                    place.availabilityText ?? 'Estado no disponible',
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
                bike ? 'Datos de la estación' : 'Datos de carga',
                {
                  'Información': mapText(place.summary, 'No disponible'),
                  if (place.description?.trim().isNotEmpty == true)
                    'Descripción': place.description!,
                  for (var i = 0; i < place.details.length; i++)
                    'Detalle ${i + 1}': place.details[i],
                },
              ),
            ),
          const SizedBox(height: 4),
          FilledButton.icon(
            onPressed: onDirections,
            icon: const Icon(Icons.directions_outlined, size: 20),
            label: const Text('Cómo llegar'),
            style: FilledButton.styleFrom(
              backgroundColor: _green,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(48),
            ),
          ),
          if (place.canRequestAvailability) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _checkingAlert ? null : _alertCheckFailed ? _checkAlert : _alertActive ? _confirmDeactivation : () => showAvailabilityAlertEntry(
                context, place,
                createAlert: widget.createAvailabilityAlert == null ? null : _createAlert,
              ),
              icon: Icon(_alertActive ? Icons.notifications_active : Icons.notifications_none),
              label: Text(_checkingAlert ? 'Consultando aviso…' : _alertCheckFailed
                ? 'Reintentar consulta del aviso' : _alertActive ? 'Aviso activo' : 'Avisar disponibilidad'),
              style: OutlinedButton.styleFrom(
                foregroundColor: _forest,
                disabledForegroundColor: _forest,
                backgroundColor: _alertActive ? const Color(0xFFEAF4E8) : null,
                minimumSize: const Size.fromHeight(48),
              ),
            ),
          ],
          if (demoData)
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: Text(
                'Datos y ubicación de demostración',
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
        selectedIndex: 0,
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
          section.title,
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
                          field.key,
                          style: const TextStyle(
                            color: Colors.black54,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          field.value,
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
