import 'package:flutter/material.dart';
import 'package:waygo/l10n/localizations.dart';

import '../../domain/models/map_filters.dart';
import '../../domain/models/map_place.dart';
import '../controllers/map_bloc.dart';

const selectedFilterColor = Color(0xFFE4F3E1);
const filterBorder = BorderSide(color: Color(0xFFE0E6DF));

enum MapFilterSection { chargers, bikes }

class MapFiltersSheet extends StatefulWidget {
  const MapFiltersSheet({super.key, required this.bloc});

  final MapBloc bloc;

  @override
  State<MapFiltersSheet> createState() {
    return MapFiltersSheetState();
  }
}

class MapFiltersSheetState extends State<MapFiltersSheet> {
  late Set<MapCurrentType> currents;
  late Set<MapChargeSpeed> speeds;
  late Set<MapPointStatus> pointStatuses;
  late Set<String> connectorIds;
  late Set<MapChargerStatus> chargerStatuses;
  late Set<MapBikeSystem> bikeSystems;
  bool? operational;
  bool withActiveVehicle = false;
  bool hasChanges = false;
  final minPower = TextEditingController();
  final maxPrice = TextEditingController();
  final minElectricBikes = TextEditingController();
  final minMechanicalBikes = TextEditingController();
  final minSlots = TextEditingController();

  MapFilterSection section = MapFilterSection.chargers;
  var chargingFormKey = GlobalKey<FormState>();
  var bikeFormKey = GlobalKey<FormState>();
  late Future<List<MapConnector>> chargerTypes;

  MapBloc get bloc {
    return widget.bloc;
  }

  @override
  void initState() {
    super.initState();
    loadDraft();
    final onlyBikes =
        bloc.selectedKinds.length == 1 &&
        bloc.isKindSelected(PlaceKind.bikeStation);
    if (onlyBikes ||
        (bloc.bikeFilters.isActive && !bloc.filters.hasChargingFilters)) {
      section = MapFilterSection.bikes;
    }
    chargerTypes = bloc.getChargerTypes();
  }

  @override
  void dispose() {
    for (final input in [
      minPower,
      maxPrice,
      minElectricBikes,
      minMechanicalBikes,
      minSlots,
    ]) {
      input.dispose();
    }
    super.dispose();
  }

  void loadDraft() {
    final charging = bloc.chargingFilters;
    final bikes = bloc.bikeFilters;
    currents = charging.currents.toSet();
    speeds = charging.speeds.toSet();
    pointStatuses = charging.pointStatuses.toSet();
    connectorIds = charging.connectorIds.toSet();
    chargerStatuses = charging.chargerStatuses.toSet();
    bikeSystems = bikes.systems.toSet();
    operational = bikes.operational;
    withActiveVehicle = bloc.useActiveVehicle;
    minPower.text = charging.minPower?.toString() ?? '';
    maxPrice.text = charging.maxPrice?.toString() ?? '';
    minElectricBikes.text = bikes.minElectricBikes?.toString() ?? '';
    minMechanicalBikes.text = bikes.minMechanicalBikes?.toString() ?? '';
    minSlots.text = bikes.minSlots?.toString() ?? '';
    hasChanges = false;
  }

  void setVehicleFilter(bool selected) {
    setState(() {
      withActiveVehicle = selected;
      if (selected) {
        currents.clear();
        connectorIds.clear();
      }
      hasChanges = true;
    });
  }

  void resetFilters() {
    bloc.clearFilters();
    setState(() {
      loadDraft();
      chargingFormKey = GlobalKey<FormState>();
      bikeFormKey = GlobalKey<FormState>();
    });
  }

  void applySelection() {
    final chargingForm = chargingFormKey.currentState;
    final bikeForm = bikeFormKey.currentState;
    if (chargingForm == null || bikeForm == null) return;

    final chargingValid = chargingForm.validate();
    final bikesValid = bikeForm.validate();
    if (!chargingValid || !bikesValid) {
      selectSection(
        chargingValid ? MapFilterSection.bikes : MapFilterSection.chargers,
      );
      return;
    }
    if (hasChanges) {
      bloc.setAdvancedFilters(
        charging: ChargingMapFilters(
          currents: Set.unmodifiable(currents),
          speeds: Set.unmodifiable(speeds),
          pointStatuses: Set.unmodifiable(pointStatuses),
          connectorIds: Set.unmodifiable(connectorIds),
          chargerStatuses: Set.unmodifiable(chargerStatuses),
          minPower: readNumber(minPower.text, false)?.toDouble(),
          maxPrice: readNumber(maxPrice.text, false)?.toDouble(),
        ),
        bikes: BikeMapFilters(
          systems: Set.unmodifiable(bikeSystems),
          operational: operational,
          minElectricBikes: int.tryParse(minElectricBikes.text.trim()),
          minMechanicalBikes: int.tryParse(minMechanicalBikes.text.trim()),
          minSlots: int.tryParse(minSlots.text.trim()),
        ),
        withActiveVehicle: withActiveVehicle,
      );
    }
    Navigator.pop(context);
  }

  void selectSection(MapFilterSection value) {
    if (section == value) return;
    FocusScope.of(context).unfocus();
    setState(() {
      section = value;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        0,
        24,
        MediaQuery.viewInsetsOf(context).bottom + 8,
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              context.l10n.mapFilters,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            SegmentedButton<MapFilterSection>(
              showSelectedIcon: false,
              style: ButtonStyle(
                backgroundColor: WidgetStateProperty.resolveWith((states) {
                  if (states.contains(WidgetState.selected)) {
                    return selectedFilterColor;
                  }
                  return Colors.white;
                }),
              ),
              segments: [
                ButtonSegment(
                  value: MapFilterSection.chargers,
                  label: Text(context.l10n.chargers),
                ),
                ButtonSegment(
                  value: MapFilterSection.bikes,
                  label: Text(context.l10n.bikes),
                ),
              ],
              selected: {section},
              onSelectionChanged: (selection) {
                selectSection(selection.single);
              },
            ),
            const SizedBox(height: 12),
            Flexible(
              child: IndexedStack(
                index: section.index,
                children: [
                  filterPage(
                    section: MapFilterSection.chargers,
                    formKey: chargingFormKey,
                    content: chargingOptions(),
                  ),
                  filterPage(
                    section: MapFilterSection.bikes,
                    formKey: bikeFormKey,
                    content: bikeOptions(),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            const SizedBox(height: 8),
            OverflowBar(
              alignment: MainAxisAlignment.end,
              spacing: 8,
              children: [
                TextButton(
                  onPressed: resetFilters,
                  child: Text(context.l10n.resetFilters),
                ),
                FilledButton(
                  onPressed: applySelection,
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF174C3A),
                  ),
                  child: Text(context.l10n.applyFilters),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget filterPage({
    required MapFilterSection section,
    required GlobalKey<FormState> formKey,
    required Widget content,
  }) {
    return ExcludeFocus(
      excluding: this.section != section,
      child: Form(
        key: formKey,
        child: SingleChildScrollView(
          primary: false,
          padding: const EdgeInsets.only(bottom: 12),
          child: ChipTheme(
            data: ChipTheme.of(context).copyWith(
              backgroundColor: Colors.white,
              selectedColor: selectedFilterColor,
              secondarySelectedColor: selectedFilterColor,
              showCheckmark: false,
              side: filterBorder,
            ),
            child: content,
          ),
        ),
      ),
    );
  }

  Widget chargingOptions() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: FilterChip(
            label: Text(context.l10n.useActiveVehicle),
            selected: withActiveVehicle,
            onSelected: bloc.canUseActiveVehicle ? setVehicleFilter : null,
          ),
        ),
        Text(vehicleFilterDescription()),
        const SizedBox(height: 12),
        filterOptions(
          title: context.l10n.currentType,
          options: const {
            MapCurrentType.ac: 'AC',
            MapCurrentType.dc: 'DC',
            MapCurrentType.mixed: 'AC/DC',
          },
          selected: currents,
          enabled: !withActiveVehicle,
        ),
        filterOptions(
          title: context.l10n.chargingSpeed,
          options: {
            MapChargeSpeed.semiFast: context.l10n.semiFastCharging,
            MapChargeSpeed.fast: context.l10n.fastCharging,
            MapChargeSpeed.superFast: context.l10n.ultraFastCharging,
          },
          selected: speeds,
        ),
        filterOptions(
          title: context.l10n.locationStatus,
          options: {
            MapPointStatus.open: context.l10n.openLocation,
            MapPointStatus.closed: context.l10n.closedLocation,
            MapPointStatus.unknown: context.l10n.unknown,
          },
          selected: pointStatuses,
        ),
        connectorOptions(),
        filterOptions(
          title: context.l10n.chargerStatus,
          options: {
            MapChargerStatus.available: context.l10n.available,
            MapChargerStatus.occupied: context.l10n.occupied,
            MapChargerStatus.reserved: context.l10n.reserved,
            MapChargerStatus.outOfOrder: context.l10n.outOfService,
            MapChargerStatus.unknown: context.l10n.unknown,
          },
          selected: chargerStatuses,
        ),
        ...numberFields({
          context.l10n.minimumPower: minPower,
          context.l10n.maximumPrice: maxPrice,
        }),
      ],
    );
  }

  Widget bikeOptions() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        filterOptions(
          title: context.l10n.bikeNetwork,
          options: const {
            MapBikeSystem.bicing: 'Bicing',
            MapBikeSystem.ambici: 'AMBici',
          },
          selected: bikeSystems,
          enabled: !withActiveVehicle,
        ),
        Text(
          context.l10n.stationStatus,
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
        Wrap(
          spacing: 8,
          children: [
            operationalOption(true, context.l10n.operational),
            operationalOption(false, context.l10n.outOfService),
          ],
        ),
        const SizedBox(height: 8),
        ...numberFields(
          {
            context.l10n.minimumElectricBikes: minElectricBikes,
            context.l10n.minimumMechanicalBikes: minMechanicalBikes,
            context.l10n.minimumFreeDocks: minSlots,
          },
          enabled: !withActiveVehicle,
          wholeNumbers: true,
        ),
      ],
    );
  }

  String vehicleFilterDescription() {
    final vehicle = bloc.activeVehicle;
    if (vehicle == null) return context.l10n.chooseVehicleInVehicles;
    if (!bloc.canUseActiveVehicle) {
      return context.l10n.noVehiclePower(vehicle.name);
    }
    if (withActiveVehicle) {
      return context.l10n.checkVehicleConnector(vehicle.name);
    }
    return context.l10n.matchVehicleCurrent(vehicle.name);
  }

  Widget connectorOptions() {
    return FutureBuilder<List<MapConnector>>(
      future: chargerTypes,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text(context.l10n.loadingConnectorTypes),
          );
        }
        if (snapshot.hasError) {
          return Row(
            children: [
              Expanded(child: Text(context.l10n.connectorLoadError)),
              TextButton(
                onPressed: withActiveVehicle
                    ? null
                    : () {
                        setState(() {
                          chargerTypes = bloc.getChargerTypes();
                        });
                      },
                child: Text(context.l10n.retry),
              ),
            ],
          );
        }
        final connectors = snapshot.data ?? [];
        if (connectors.isEmpty) {
          return Text(context.l10n.noConnectorTypes);
        }
        return filterOptions(
          title: context.l10n.connectorType,
          options: {
            for (final connector in connectors) connector.id: connector.name,
          },
          selected: connectorIds,
          enabled: !withActiveVehicle,
        );
      },
    );
  }

  Widget filterOptions<T>({
    required String title,
    required Map<T, String> options,
    required Set<T> selected,
    bool enabled = true,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
          Wrap(
            spacing: 8,
            children: [
              for (final option in options.entries)
                FilterChip(
                  label: Text(option.value),
                  selected: selected.contains(option.key),
                  onSelected: enabled
                      ? (checked) {
                          setState(() {
                            if (checked) {
                              selected.add(option.key);
                            } else {
                              selected.remove(option.key);
                            }
                            hasChanges = true;
                          });
                        }
                      : null,
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget operationalOption(bool value, String label) {
    return ChoiceChip(
      label: Text(label),
      selected: operational == value,
      onSelected: withActiveVehicle
          ? null
          : (selected) {
              setState(() {
                operational = selected ? value : null;
                hasChanges = true;
              });
            },
    );
  }

  List<Widget> numberFields(
    Map<String, TextEditingController> fields, {
    bool enabled = true,
    bool wholeNumbers = false,
  }) {
    return [
      for (final field in fields.entries)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: TextFormField(
            enabled: enabled,
            controller: field.value,
            decoration: InputDecoration(labelText: field.key),
            keyboardType: TextInputType.numberWithOptions(
              decimal: !wholeNumbers,
            ),
            textInputAction: TextInputAction.next,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            onChanged: (value) {
              hasChanges = true;
            },
            validator: (value) {
              if (!enabled || value == null || value.trim().isEmpty) {
                return null;
              }
              final number = readNumber(value, wholeNumbers);
              if (number == null || !number.isFinite || number < 0) {
                if (wholeNumbers) {
                  return context.l10n.nonNegativeInteger;
                }
                return context.l10n.nonNegativeNumber;
              }
              return null;
            },
          ),
        ),
    ];
  }

  num? readNumber(String value, bool wholeNumbers) {
    if (wholeNumbers) return int.tryParse(value.trim());
    return double.tryParse(value.trim().replaceAll(',', '.'));
  }
}
