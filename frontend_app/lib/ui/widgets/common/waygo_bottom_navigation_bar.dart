import 'package:flutter/material.dart';
import 'package:waygo/l10n/localizations.dart';

/// Barra común: cada pantalla indica su pestaña y decide adónde navegar.
class WayGoBottomNavigationBar extends StatelessWidget {
  const WayGoBottomNavigationBar({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
  });

  // Orden de las pestañas: mapa, vehículos, favoritos y perfil.
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;

  @override
  Widget build(BuildContext context) {
    return NavigationBar(
      selectedIndex: selectedIndex,
      height: 72,
      backgroundColor: Colors.white,
      indicatorColor: const Color(0xFFEAF4E8),
      onDestinationSelected: onDestinationSelected,
      destinations: [
        NavigationDestination(
          icon: Icon(Icons.map_outlined),
          label: context.l10n.map,
        ),
        NavigationDestination(
          icon: Icon(Icons.directions_car_outlined),
          label: context.l10n.vehicles,
        ),
        NavigationDestination(
          icon: Icon(Icons.favorite_border),
          label: context.l10n.favorites,
        ),
        NavigationDestination(
          icon: Icon(Icons.person_outline),
          label: context.l10n.profile,
        ),
      ],
    );
  }
}
