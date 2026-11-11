import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:waygo/data/repositories/demo_map_places_impl.dart';
import 'package:waygo/domain/adapters/map_places.dart';
import 'package:waygo/domain/models/map_place.dart';
import 'package:waygo/ui/controllers/map_bloc.dart';

class FakeMapPlaces implements MapPlaces {
  FakeMapPlaces({required this.loadPlaces, required this.loadPlace});

  final Future<List<MapPlace>> Function() loadPlaces;
  final Future<MapPlace?> Function(MapPlace place) loadPlace;

  @override
  Future<List<MapPlace>> getPlaces(MapViewport viewport) => loadPlaces();

  @override
  Future<MapPlace?> getPlace(MapPlace place) => loadPlace(place);
}

const viewport = MapViewport(2.12, 41.38, 2.20, 41.42);

void main() {
  test('carga puntos y distingue una respuesta vacía', () async {
    final pending = Completer<List<MapPlace>>();
    final bloc = MapBloc(
      FakeMapPlaces(
        loadPlaces: () => pending.future,
        loadPlace: (_) async => null,
      ),
    );

    final loading = bloc.loadPlaces(viewport);
    expect(bloc.mapState, MapLoadState.loading);
    expect(bloc.places, isEmpty);

    pending.complete([]);
    await loading;
    expect(bloc.mapState, MapLoadState.empty);
    expect(bloc.places, isEmpty);
    bloc.dispose();
  });

  test('un error conserva los marcadores y permite reintentar', () async {
    var attempts = 0;
    final bloc = MapBloc(
      FakeMapPlaces(
        loadPlaces: () async {
          attempts++;
          if (attempts == 2) throw Exception('Sin conexión');
          return demoPlaces;
        },
        loadPlace: (_) async => null,
      ),
    );

    await bloc.loadPlaces(viewport);
    expect(bloc.mapState, MapLoadState.ready);
    await bloc.loadPlaces(viewport);
    expect(bloc.mapState, MapLoadState.error);
    expect(bloc.places.length, demoPlaces.length);
    await bloc.loadPlaces(viewport);
    expect(bloc.mapState, MapLoadState.ready);
    expect(bloc.places.length, demoPlaces.length);
    bloc.dispose();
  });

  test(
    'actualiza en segundo plano sin borrar los puntos ni la selección',
    () async {
      final pending = Completer<List<MapPlace>>();
      var calls = 0;
      final bloc = MapBloc(
        FakeMapPlaces(
          loadPlaces: () async => ++calls == 1 ? demoPlaces : pending.future,
          loadPlace: (place) async => place,
        ),
      );
      await bloc.loadPlaces(viewport);
      await bloc.selectPlace(demoPlaces.first);
      var notifications = 0;
      bloc.addListener(() => notifications++);

      final refresh = bloc.loadPlaces(viewport);
      expect(bloc.mapState, MapLoadState.ready);
      expect(bloc.places.length, demoPlaces.length);
      expect(bloc.selectedDetails, demoPlaces.first);
      expect(notifications, 0);

      pending.complete([]);
      await refresh;
      expect(bloc.mapState, MapLoadState.empty);
      expect(bloc.selectedDetails, demoPlaces.first);
      bloc.dispose();
    },
  );

  test('error de detalle, reintento y punto inexistente', () async {
    var attempts = 0;
    final bloc = MapBloc(
      FakeMapPlaces(
        loadPlaces: () async => demoPlaces,
        loadPlace: (_) async {
          attempts++;
          if (attempts == 1) throw Exception('Error temporal');
          if (attempts == 2) return demoPlaces.first;
          return null;
        },
      ),
    );
    await bloc.loadPlaces(viewport);

    await bloc.selectPlace(demoPlaces.first);
    expect(bloc.detailsState, PlaceDetailsState.error);
    expect(bloc.selectedDetails, isNull);

    await bloc.retryDetails();
    expect(bloc.detailsState, PlaceDetailsState.ready);
    expect(bloc.selectedDetails?.id, demoPlaces.first.id);

    await bloc.selectPlace(demoPlaces.last);
    expect(bloc.detailsState, PlaceDetailsState.notFound);
    expect(bloc.selectedDetails, isNull);
    bloc.dispose();
  });

  test(
    'ignora un detalle anterior que llega después de otra selección',
    () async {
      final first = Completer<MapPlace?>();
      final second = Completer<MapPlace?>();
      final bloc = MapBloc(
        FakeMapPlaces(
          loadPlaces: () async => demoPlaces,
          loadPlace: (place) =>
              place.id == demoPlaces.first.id ? first.future : second.future,
        ),
      );
      await bloc.loadPlaces(viewport);

      final oldRequest = bloc.selectPlace(demoPlaces.first);
      final newRequest = bloc.selectPlace(demoPlaces.last);
      second.complete(demoPlaces.last);
      await newRequest;
      first.complete(demoPlaces.first);
      await oldRequest;

      expect(bloc.selectedPlace?.id, demoPlaces.last.id);
      expect(bloc.selectedDetails?.id, demoPlaces.last.id);
      bloc.dispose();
    },
  );
}
