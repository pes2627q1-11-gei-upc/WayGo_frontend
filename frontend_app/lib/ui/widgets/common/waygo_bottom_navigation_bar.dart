import 'package:material_ui/material_ui.dart';

/// Barra común: cada pantalla indica su pestaña y decide adónde navegar.
class WayGoBottomNavigationBar extends StatelessWidget {
  const WayGoBottomNavigationBar({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
  });

  // Orden de las pestañas: mapa, vehículos, preferidos y perfil.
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
      destinations: const [
        NavigationDestination(icon: Icon(Icons.map_outlined), label: 'Mapa'),
        NavigationDestination(
          icon: Icon(Icons.directions_car_outlined),
          label: 'Vehículos',
        ),
        NavigationDestination(
          icon: Icon(Icons.favorite_border),
          label: 'Preferidos',
        ),
        NavigationDestination(
          icon: Icon(Icons.person_outline),
          label: 'Perfil',
        ),
      ],
    );
  }
}
