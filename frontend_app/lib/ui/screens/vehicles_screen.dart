import 'package:flutter/material.dart';

import '../../data/repositories/api_vehicles_impl.dart';
import '../../data/repositories/user_info_impl.dart';
import '../../domain/adapters/vehicles.dart';
import '../../domain/models/vehicle.dart';
import '../../domain/usecases/get_user_profile.dart';
import '../../domain/usecases/update_user_profile.dart';
import '../controllers/vehicles_bloc.dart';
import '../widgets/common/waygo_bottom_navigation_bar.dart';
import '../widgets/vehicles/add_vehicle_sheet.dart';
import '../widgets/vehicles/vehicle_card.dart';
import 'consultar_perfil.dart';
import 'map_screen.dart';
import 'favorites_screen.dart';

class VehiclesScreen extends StatefulWidget {
  const VehiclesScreen({
    super.key,
    required this.baseUrl,
    this.accessToken,
    this.refreshToken,
    this.isGuest = false,
    this.vehiclesSource,
  });
  final Uri baseUrl;
  final String? accessToken;
  final String? refreshToken;
  final bool isGuest;
  final Vehicles? vehiclesSource;
  @override
  State<VehiclesScreen> createState() => _VehiclesScreenState();
}

class _VehiclesScreenState extends State<VehiclesScreen> {
  late final Vehicles _source;
  late final VehiclesBloc _bloc;
  String? _expanded;
  bool get _canManage =>
      !widget.isGuest &&
      (widget.vehiclesSource != null || widget.accessToken?.isNotEmpty == true);

  @override
  void initState() {
    super.initState();
    _source =
        widget.vehiclesSource ??
        ApiVehiclesImpl(
          baseUrl: widget.baseUrl,
          accessToken: widget.accessToken ?? '',
        );
    _bloc = VehiclesBloc(_source)..addListener(_refresh);
    if (_canManage) _bloc.load();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _bloc.removeListener(_refresh);
    _bloc.dispose();
    if (widget.vehiclesSource == null && _source is ApiVehiclesImpl) {
      _source.dispose();
    }
    super.dispose();
  }

  Future<void> _add() async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      useSafeArea: true,
      builder: (_) => AddVehicleSheet(source: _source, bloc: _bloc),
    );
    if (saved == true && mounted) _message('Vehículo añadido.');
  }

  void _message(String message) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));

  Future<void> _select(Vehicle vehicle) async {
    final saved = await _bloc.select(vehicle);
    if (saved && mounted) _message('Vehículo seleccionado.');
  }

  Future<void> _delete(Vehicle vehicle) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Eliminar vehículo'),
        content: Text(
          '¿Quieres quitar ${vehicle.name} (${vehicle.licensePlate}) de tus vehículos?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final saved = await _bloc.delete(vehicle);
    if (saved && mounted) _message('Vehículo eliminado.');
  }

  void _navigate(int index) {
    if (_bloc.busy || index == 1) return;
    if (index == 2) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => FavoritesScreen(
            baseUrl: widget.baseUrl,
            accessToken: widget.accessToken,
            isGuest: widget.isGuest,
            onDestinationSelected: (destination) {
              Navigator.pop(context);
              _navigate(destination);
            },
          ),
        ),
      );
      return;
    }
    if (index == 0) {
      // Volvemos al mapa existente para conservar su posición y sus marcadores.
      if (Navigator.canPop(context)) {
        Navigator.pop(context);
        return;
      }
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => MapScreen(
            baseUrl: widget.baseUrl,
            accessToken: widget.accessToken,
            refreshToken: widget.refreshToken,
            isGuest: widget.isGuest,
          ),
        ),
      );
    } else if (index == 3) {
      final info = UserInfoImpl(baseUrl: widget.baseUrl);
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => ConsultarPerfil(
            getUserProfile: GetUserProfile(info),
            updateUserProfile: UpdateUserProfile(info),
            backendBaseUrl: widget.baseUrl,
            accessToken: widget.accessToken,
            refreshToken: widget.refreshToken,
            isGuest: widget.isGuest,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_bloc.busy,
    child: Scaffold(
      backgroundColor: const Color(0xFFF7F9F6),
      appBar: AppBar(
        automaticallyImplyLeading: false,
        centerTitle: true,
        backgroundColor: const Color(0xFFF7F9F6),
        title: const Text(
          'Tus vehículos',
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.bold,
            color: Color(0xFF2B4E3E),
          ),
        ),
      ),
      body: !_canManage
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Inicia sesión con una cuenta registrada para gestionar tus vehículos.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : Column(
              children: [
                if (_bloc.busy) const LinearProgressIndicator(),
                if (_bloc.error != null)
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      children: [
                        Text(_bloc.error!, textAlign: TextAlign.center),
                        TextButton(
                          onPressed: _bloc.busy || _bloc.loading
                              ? null
                              : _bloc.load,
                          child: const Text('Reintentar'),
                        ),
                      ],
                    ),
                  ),
                Expanded(
                  child: _bloc.loading && _bloc.vehicles.isEmpty
                      ? const Center(child: CircularProgressIndicator())
                      : RefreshIndicator(
                          onRefresh: _bloc.load,
                          child: ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.all(20),
                            children: [
                              if (_bloc.vehicles.isEmpty && _bloc.error == null)
                                const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 50),
                                  child: Column(
                                    children: [
                                      Icon(
                                        Icons.electric_car_outlined,
                                        size: 72,
                                        color: Color(0xFF558B42),
                                      ),
                                      SizedBox(height: 16),
                                      Text(
                                        'Todavía no tienes vehículos registrados.',
                                      ),
                                      SizedBox(height: 8),
                                      Text(
                                        'Pulsa Añadir para registrar el primero.',
                                      ),
                                    ],
                                  ),
                                ),
                              if (_bloc.vehicles.isNotEmpty)
                                const Padding(
                                  padding: EdgeInsets.only(bottom: 18),
                                  child: Text(
                                    'Selecciona el vehículo que quieres utilizar en el mapa.',
                                    style: TextStyle(color: Colors.black54),
                                  ),
                                ),
                              for (final vehicle in _bloc.vehicles)
                                VehicleCard(
                                  key: ValueKey(vehicle.licensePlate),
                                  vehicle: vehicle,
                                  expanded: _expanded == vehicle.licensePlate,
                                  busy: _bloc.busy || _bloc.loading,
                                  onToggle: () => setState(
                                    () => _expanded =
                                        _expanded == vehicle.licensePlate
                                        ? null
                                        : vehicle.licensePlate,
                                  ),
                                  onSelect: () => _select(vehicle),
                                  onDelete: () => _delete(vehicle),
                                ),
                            ],
                          ),
                        ),
                ),
                SafeArea(
                  top: false,
                  minimum: const EdgeInsets.fromLTRB(48, 12, 48, 12),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _bloc.busy || _bloc.loading ? null : _add,
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF558B42),
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.add, size: 20),
                          SizedBox(width: 8),
                          Text('Añadir vehículo'),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
      bottomNavigationBar: WayGoBottomNavigationBar(
        selectedIndex: 1,
        onDestinationSelected: _navigate,
      ),
    ),
  );
}
