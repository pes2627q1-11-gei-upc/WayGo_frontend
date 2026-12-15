import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../domain/models/map_place.dart';
import '../../domain/usecases/search_map_places.dart';

enum MapSearchState { idle, loading, ready, error }

class MapSearchBloc extends ChangeNotifier {
  MapSearchBloc(this._search);

  final SearchMapPlaces _search;
  Timer? _debounce;
  int _request = 0;
  String _query = '';
  MapSearchState _state = MapSearchState.idle;
  List<MapPlace> _results = const [];

  MapSearchState get state => _state;
  List<MapPlace> get results => _results;

  void updateQuery(String input) {
    final query = input.trim();
    if (_query == query) return;

    _query = query;
    _debounce?.cancel();
    final request = ++_request;
    _results = const [];
    if (SearchMapPlaces.canSearch(query)) {
      _state = MapSearchState.loading;
      _debounce = Timer(
        const Duration(milliseconds: 300),
        () => _load(query, request),
      );
    } else {
      _state = MapSearchState.idle;
    }
    notifyListeners();
  }

  void retry() {
    if (_state != MapSearchState.error) return;
    _state = MapSearchState.loading;
    final request = ++_request;
    notifyListeners();
    unawaited(_load(_query, request));
  }

  Future<void> _load(String query, int request) async {
    try {
      final results = await _search.execute(query);
      if (request != _request) return;
      _results = List.unmodifiable(results);
      _state = MapSearchState.ready;
    } catch (_) {
      if (request != _request) return;
      _state = MapSearchState.error;
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    ++_request;
    super.dispose();
  }
}
