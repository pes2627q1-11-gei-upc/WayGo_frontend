import 'package:flutter/material.dart';

import '../controllers/map_bloc.dart';

class MapFiltersSheet extends StatelessWidget {
  const MapFiltersSheet({super.key, required this.bloc});

  final MapBloc bloc;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
        child: ListenableBuilder(
          listenable: bloc,
          builder: (context, child) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Filtros del mapa',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 16),
                filterOptions(
                  title: 'Tipo de corriente',
                  options: const {'AC': 'AC', 'DC': 'DC', 'AC/DC': 'AC/DC'},
                  selectedValue: bloc.selectedCurrentType,
                  onChanged: bloc.setCurrentType,
                ),
                const SizedBox(height: 12),
                filterOptions(
                  title: 'Velocidad de carga',
                  options: const {
                    'Semi-fast': 'Semirrápida',
                    'Fast': 'Rápida',
                    'Super-fast': 'Ultrarrápida',
                  },
                  selectedValue: bloc.selectedSpeedCategory,
                  onChanged: bloc.setSpeedCategory,
                ),
                const SizedBox(height: 12),
                const Text(
                  'Vehículo activo',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                FilterChip(
                  label: const Text('Usar vehículo activo'),
                  selected: bloc.useActiveVehicle,
                  backgroundColor: Colors.white,
                  selectedColor: const Color(0xFFE4F3E1),
                  showCheckmark: false,
                  side: const BorderSide(color: Color(0xFFE0E6DF)),
                  onSelected: bloc.canUseActiveVehicle
                      ? bloc.setUseActiveVehicle
                      : null,
                ),
                Text(vehicleFilterDescription()),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: OverflowBar(
                    alignment: MainAxisAlignment.end,
                    spacing: 8,
                    children: [
                      TextButton(
                        onPressed: bloc.clearFilters,
                        child: const Text('Restablecer filtros'),
                      ),
                      FilledButton(
                        onPressed: () {
                          Navigator.pop(context);
                        },
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF174C3A),
                        ),
                        child: const Text('Listo'),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  String vehicleFilterDescription() {
    final vehicle = bloc.activeVehicle;
    if (vehicle == null) return 'Selecciona un vehículo en Vehículos.';
    if (!bloc.canUseActiveVehicle) {
      return '${vehicle.name} no tiene potencia AC o DC registrada.';
    }
    return 'Filtra por la corriente de ${vehicle.name}. Comprueba el conector en la ficha.';
  }

  Widget filterOptions({
    required String title,
    required Map<String, String> options,
    required String? selectedValue,
    required ValueChanged<String?> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          children: [
            for (final option in options.entries)
              ChoiceChip(
                label: Text(option.value),
                selected: option.key == selectedValue,
                backgroundColor: Colors.white,
                showCheckmark: false,
                selectedColor: const Color(0xFFE4F3E1),
                side: const BorderSide(color: Color(0xFFE0E6DF)),
                onSelected: (selected) {
                  onChanged(selected ? option.key : null);
                },
              ),
          ],
        ),
      ],
    );
  }
}
