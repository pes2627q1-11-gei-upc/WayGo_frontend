import 'package:flutter/material.dart';

import '../../domain/models/map_place.dart';
import '../controllers/map_search_bloc.dart';
import 'map_widgets.dart';

class MapSearchResults extends StatelessWidget {
  const MapSearchResults({
    super.key,
    required this.bloc,
    required this.focusNode,
    required this.onSelected,
  });

  final MapSearchBloc bloc;
  final FocusNode focusNode;
  final ValueChanged<MapPlace> onSelected;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([bloc, focusNode]),
      builder: (context, _) {
        if (!focusNode.hasFocus || bloc.state == MapSearchState.idle) {
          return const SizedBox.shrink();
        }
        return TextFieldTapRegion(
          child: Material(
            color: Colors.white,
            elevation: 4,
            borderRadius: BorderRadius.circular(14),
            clipBehavior: Clip.antiAlias,
            child: switch (bloc.state) {
              MapSearchState.loading => _message('Buscando ubicaciones…'),
              MapSearchState.error => SingleChildScrollView(
                child: Column(
                  children: [
                    _message('No se pudieron buscar ubicaciones.'),
                    TextButton(
                      onPressed: bloc.retry,
                      child: const Text('Reintentar búsqueda'),
                    ),
                  ],
                ),
              ),
              MapSearchState.ready when bloc.results.isEmpty => _message(
                'No se encontraron ubicaciones.',
              ),
              MapSearchState.ready => ListView.builder(
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                itemCount: bloc.results.length,
                itemBuilder: (context, index) {
                  final place = bloc.results[index];
                  final isBike = place.kind == PlaceKind.bikeStation;
                  final kind = isBike
                      ? place.bikeSystem ?? 'Estación de bicicletas'
                      : 'Punto de recarga';
                  final address = place.address;
                  return ListTile(
                    leading: Icon(
                      isBike ? Icons.pedal_bike : Icons.electric_bolt,
                      color: mapDarkGreen,
                    ),
                    title: Text(place.name),
                    subtitle: Text(
                      address == null || address.isEmpty
                          ? kind
                          : '$kind · $address',
                    ),
                    onTap: () => onSelected(place),
                  );
                },
              ),
              MapSearchState.idle => const SizedBox.shrink(),
            },
          ),
        );
      },
    );
  }

  Widget _message(String text) => Semantics(
    liveRegion: true,
    child: Padding(padding: const EdgeInsets.all(14), child: Text(text)),
  );
}
