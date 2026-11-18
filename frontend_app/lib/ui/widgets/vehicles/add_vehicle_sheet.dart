import 'package:material_ui/material_ui.dart';

import '../../../domain/adapters/vehicles.dart';
import '../../../domain/models/vehicle.dart';
import '../../../domain/models/license_plate.dart';
import 'searchable_catalog_field.dart';
import '../../controllers/vehicles_bloc.dart';

class AddVehicleSheet extends StatefulWidget {
  const AddVehicleSheet({super.key, required this.source, required this.bloc});
  final Vehicles source;
  final VehiclesBloc bloc;
  @override
  State<AddVehicleSheet> createState() => _AddVehicleSheetState();
}

class _AddVehicleSheetState extends State<AddVehicleSheet> {
  final _form = GlobalKey<FormState>();
  final _plate = TextEditingController();
  final _ac = TextEditingController();
  final _dc = TextEditingController();
  final _battery = TextEditingController();
  final _chargers = <String>{};
  List<VehicleMake> _makes = [];
  VehicleMake? _make;
  String? _model;
  String? _error;
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadCatalog();
  }

  @override
  void dispose() {
    _plate.dispose();
    _ac.dispose();
    _dc.dispose();
    _battery.dispose();
    super.dispose();
  }

  Future<void> _loadCatalog() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final makes = await widget.source.catalog();
      if (!mounted) return;
      setState(() {
        _makes = makes;
        if (makes.isEmpty) {
          _error = 'El catálogo no contiene vehículos disponibles.';
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(
        () => _error = e is VehiclesException
            ? e.message
            : 'No se pudo cargar el catálogo.',
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final saved = await widget.bloc.register(
      normalizeLicensePlate(_plate.text),
      _make!.name,
      _model!,
      specs: VehicleSpecs(
        chargerTypes: _chargers.toList(),
        maxAcPowerKw: _number(_ac),
        maxDcPowerKw: _number(_dc),
        batteryCapacityKwh: _number(_battery),
      ),
    );
    if (!mounted) return;
    if (saved) {
      Navigator.pop(context, true);
      return;
    }
    setState(() {
      _saving = false;
      _error = widget.bloc.error;
    });
  }

  double? _number(TextEditingController controller) =>
      double.tryParse(controller.text.trim().replaceAll(',', '.'));

  Widget _technicalInput(
    String key,
    String label,
    String unit,
    TextEditingController controller,
  ) => TextFormField(
    key: ValueKey(key),
    controller: controller,
    enabled: !_saving,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    decoration: InputDecoration(labelText: label, suffixText: unit),
    autovalidateMode: AutovalidateMode.onUserInteraction,
    validator: (text) {
      final value = text?.trim() ?? '';
      if (value.isEmpty) return 'Completa este campo.';
      if (!RegExp(r'^[0-9]+([.,][0-9]{1,2})?$').hasMatch(value) ||
          (_number(controller) ?? double.infinity) > 99999.99) {
        return 'Valor entre 0 y 99999,99 (máx. 2 decimales).';
      }
      return null;
    },
  );

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        24,
        24,
        24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Añadir vehículo',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF2B4E3E),
                ),
              ),
              const SizedBox(height: 20),
              if (_loading)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: CircularProgressIndicator(),
                  ),
                )
              else if (_makes.isEmpty) ...[
                Text(_error ?? 'Catálogo no disponible.'),
                TextButton(
                  onPressed: _loadCatalog,
                  child: const Text('Reintentar'),
                ),
              ] else ...[
                SearchableCatalogField(
                  label: 'Marca',
                  options: _makes.map((make) => make.name).toList(),
                  value: _make?.name,
                  enabled: !_saving,
                  validationMessage: 'Selecciona una marca.',
                  onSelected: (name) => setState(() {
                    if (_make?.name != name) {
                      _make = _makes.firstWhere((make) => make.name == name);
                      _model = null;
                    }
                  }),
                ),
                const SizedBox(height: 14),
                SearchableCatalogField(
                  label: 'Modelo',
                  options: _make?.models ?? [],
                  value: _model,
                  enabled: !_saving && _make != null,
                  validationMessage: 'Selecciona un modelo.',
                  onSelected: (model) => setState(() => _model = model),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  key: const ValueKey('vehicle-plate'),
                  controller: _plate,
                  enabled: !_saving,

                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    labelText: 'Matrícula',
                    hintText: '1234 BCD',
                    helperText:
                        '4 números y 3 consonantes (sin vocales, Ñ ni Q).',
                    helperMaxLines: 2,
                  ),
                  autovalidateMode: AutovalidateMode.onUserInteraction,
                  validator: validateLicensePlate,
                ),
                const SizedBox(height: 22),
                const Text(
                  'Datos de carga y batería',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF2B4E3E),
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Todos los campos son obligatorios. Introduce los datos de tu versión; indica 0 si no admite carga AC o DC.',
                  style: TextStyle(fontSize: 12, color: Colors.black54),
                ),
                const SizedBox(height: 14),
                FormField<Set<String>>(
                  initialValue: _chargers,
                  autovalidateMode: AutovalidateMode.onUserInteraction,
                  validator: (_) => _chargers.isEmpty
                      ? 'Selecciona al menos un conector.'
                      : null,
                  builder: (field) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Conectores (entre 1 y 2)'),
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final entry in vehicleChargerTypes.entries)
                            FilterChip(
                              label: Text(entry.value),
                              selected: _chargers.contains(entry.key),
                              selectedColor: const Color(0xFFE2F1D8),
                              onSelected:
                                  _saving ||
                                      (!_chargers.contains(entry.key) &&
                                          _chargers.length >= 2)
                                  ? null
                                  : (selected) {
                                      setState(() {
                                        if (selected) {
                                          _chargers.add(entry.key);
                                        } else {
                                          _chargers.remove(entry.key);
                                        }
                                      });
                                      field.didChange(Set.of(_chargers));
                                    },
                            ),
                        ],
                      ),
                      if (field.hasError)
                        Text(
                          field.errorText!,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                            fontSize: 12,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                _technicalInput('vehicle-ac', 'Potencia máxima AC', 'kW', _ac),
                const SizedBox(height: 12),
                _technicalInput('vehicle-dc', 'Potencia máxima DC', 'kW', _dc),
                const SizedBox(height: 12),
                _technicalInput(
                  'vehicle-battery',
                  'Capacidad de batería',
                  'kWh',
                  _battery,
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF558B42),
                  ),
                  child: Text(_saving ? 'Guardando…' : 'Guardar vehículo'),
                ),
              ],
              TextButton(
                onPressed: _saving ? null : () => Navigator.pop(context),
                child: const Text('Cancelar'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
