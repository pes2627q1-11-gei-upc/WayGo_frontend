import 'package:flutter/material.dart';
import 'package:waygo/l10n/localizations.dart';

import '../../../data/repositories/api_favorites_impl.dart';
import '../../../domain/models/map_place.dart';
import '../../controllers/favorites_bloc.dart';

class FavoritePlaceButton extends StatefulWidget {
  const FavoritePlaceButton({
    super.key,
    required this.place,
    this.bloc,
    this.baseUrl,
    this.accessToken,
    this.demoData = false,
    this.isGuest = false,
  });
  final MapPlace place;
  final FavoritesBloc? bloc;
  final bool isGuest;
  final bool demoData;
  final Uri? baseUrl;
  final String? accessToken;
  @override
  State<FavoritePlaceButton> createState() => _FavoritePlaceButtonState();
}

class _FavoritePlaceButtonState extends State<FavoritePlaceButton> {
  late final FavoritesBloc _bloc;
  @override
  void initState() {
    super.initState();
    _bloc =
        widget.bloc ??
        FavoritesBloc(
          ApiFavoritesImpl(
            baseUrl: widget.baseUrl ?? Uri.parse('http://localhost:8080'),
            accessToken: widget.accessToken ?? '',
          ),
        );
    if (!widget.isGuest && !widget.demoData && !_bloc.initialized) _bloc.load();
  }

  @override
  void dispose() {
    if (widget.bloc == null) {
      if (_bloc.source case ApiFavoritesImpl api) api.dispose();
      _bloc.dispose();
    }
    super.dispose();
  }

  Future<void> _toggle() async {
    if (!_bloc.initialized) {
      await _bloc.load();
      return;
    }
    final saved = !_bloc.contains(widget.place);
    final changed = await _bloc.setFavorite(widget.place, saved);
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          changed
              ? saved
                    ? context.l10n.favoriteSaved
                    : context.l10n.favoriteRemoved
              : context.localizedMessage(_bloc.error) ??
                    context.l10n.waitForOperation,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _bloc,
    builder: (context, _) {
      final saved = _bloc.contains(widget.place);
      return IconButton(
        tooltip: widget.demoData
            ? context.l10n.cannotSaveDemoData
            : widget.isGuest
            ? context.l10n.signInToSaveFavorites
            : saved
            ? context.l10n.removeFavorite
            : context.l10n.saveFavorite,
        onPressed:
            widget.isGuest ||
                widget.demoData ||
                (widget.bloc == null &&
                    widget.accessToken?.isNotEmpty != true) ||
                _bloc.loading ||
                _bloc.busy
            ? null
            : _toggle,
        icon: Icon(
          _bloc.error != null
              ? Icons.refresh
              : saved
              ? Icons.favorite
              : Icons.favorite_border,
        ),
        color: const Color(0xFF6BA747),
      );
    },
  );
}
