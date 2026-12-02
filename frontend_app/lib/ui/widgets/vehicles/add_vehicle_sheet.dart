import 'package:flutter/material.dart';
import 'package:waygo/l10n/localizations.dart';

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
          _error = context.l10n.noCatalogVehicles;
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(
        () => _error = e is VehiclesException
            ? e.message
            : context.l10n.catalogLoadError,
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
      if (value.isEmpty) return context.l10n.completeField;
      if (!RegExp(r'^[0-9]+([.,][0-9]{1,2})?$').hasMatch(value) ||
          (_number(controller) ?? double.infinity) > 99999.99) {
        return context.l10n.technicalInputRange;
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
              Text(
                context.l10n.addVehicle,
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
                Text(
                  context.localizedMessage(_error) ??
                      context.l10n.catalogUnavailable,
                ),
                TextButton(
                  onPressed: _loadCatalog,
                  child: Text(context.l10n.retry),
                ),
              ] else ...[
                SearchableCatalogField(
                  label: context.l10n.brand,
                  options: _makes.map((make) => make.name).toList(),
                  value: _make?.name,
                  enabled: !_saving,
                  validationMessage: context.l10n.selectBrand,
                  onSelected: (name) => setState(() {
                    if (_make?.name != name) {
                      _make = _makes.firstWhere((make) => make.name == name);
                      _model = null;
                    }
                  }),
                ),
                const SizedBox(height: 14),
                SearchableCatalogField(
                  label: context.l10n.model,
                  options: _make?.models ?? [],
                  value: _model,
                  enabled: !_saving && _make != null,
                  validationMessage: context.l10n.selectModel,
                  onSelected: (model) => setState(() => _model = model),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  key: const ValueKey('vehicle-plate'),
                  controller: _plate,
                  enabled: !_saving,

                  textCapitalization: TextCapitalization.characters,
                  decoration: InputDecoration(
                    labelText: context.l10n.licensePlate,
                    hintText: '1234 BCD',
                    helperText: context.l10n.licensePlateHelp,
                    helperMaxLines: 2,
                  ),
                  autovalidateMode: AutovalidateMode.onUserInteraction,
                  validator: (value) =>
                      context.localizedMessage(validateLicensePlate(value)),
                ),
                const SizedBox(height: 22),
                Text(
                  context.l10n.chargingAndBattery,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF2B4E3E),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  context.l10n.chargingFieldsHelp,
                  style: TextStyle(fontSize: 12, color: Colors.black54),
                ),
                const SizedBox(height: 14),
                FormField<Set<String>>(
                  initialValue: _chargers,
                  autovalidateMode: AutovalidateMode.onUserInteraction,
                  validator: (_) => _chargers.isEmpty
                      ? context.l10n.selectAtLeastOneConnector
                      : null,
                  builder: (field) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(context.l10n.connectorSelection),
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
                _technicalInput(
                  'vehicle-ac',
                  context.l10n.maximumAcPower,
                  'kW',
                  _ac,
                ),
                const SizedBox(height: 12),
                _technicalInput(
                  'vehicle-dc',
                  context.l10n.maximumDcPower,
                  'kW',
                  _dc,
                ),
                const SizedBox(height: 12),
                _technicalInput(
                  'vehicle-battery',
                  context.l10n.batteryCapacity,
                  'kWh',
                  _battery,
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      context.localizedMessage(_error)!,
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
                  child: Text(
                    _saving ? context.l10n.saving : context.l10n.saveVehicle,
                  ),
                ),
              ],
              TextButton(
                onPressed: _saving ? null : () => Navigator.pop(context),
                child: Text(context.l10n.cancel),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
