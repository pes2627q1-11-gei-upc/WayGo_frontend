# WayGo · Frontend

WayGo es una aplicación Android desarrollada con Flutter para consultar puntos de recarga de vehículos eléctricos y estaciones de bicicleta compartida de Bicing y AMBici desde un mismo mapa.

El proyecto se ha desarrollado para la asignatura Projecte d’Enginyeria del Software (PES) de la FIB–UPC.

## Probar WayGo en Android

1. Descarga la [APK v7 de WayGo](https://drive.google.com/file/d/1ruxdhoP2etnGGw-5Lyo6EUHosJLK179k/view) desde el móvil.
2. Abre el archivo descargado e instala la aplicación.
3. Abre WayGo. Puedes explorar el mapa como invitado o iniciar sesión para acceder a las funciones de tu cuenta.

La APK enlazada es la versión probada para la demo y ya está configurada para conectarse al servidor de WayGo.

## Funcionalidades

- Consulta de estaciones y puntos de recarga en el mapa, con búsqueda, filtros y fichas de detalle.
- Apertura de indicaciones para llegar al punto seleccionado.
- Gestión de favoritos y vehículos, y filtros de recarga según el vehículo activo.
- Valoraciones, reseñas y reacciones, y avisos de disponibilidad.
- Consulta de la idoneidad para ir en bicicleta según las condiciones meteorológicas y la ubicación.
- Interfaz disponible en catalán, castellano e inglés.

## Ejecutar desde el código fuente

Necesitas Flutter SDK con una versión de Dart compatible con el rango `^3.13.5` indicado en `frontend_app/pubspec.yaml`, las herramientas de compilación de Android y acceso a una instancia del backend.

```bash
git clone https://github.com/pes2627q1-11-gei-upc/WayGo_frontend.git
cd WayGo_frontend/frontend_app
flutter pub get
flutter run --dart-define=WAYGO_API_BASE_URL=http://16.192.49.237:8080
```

La URL de los ejemplos corresponde al despliegue de la demo. Si utilizas otra instancia, cambia el valor de `WAYGO_API_BASE_URL`. Consulta el [repositorio del backend](https://github.com/pes2627q1-11-gei-upc/WayGo_backend) para ver cómo configurarlo y ejecutarlo.

## Generar el APK

Desde `frontend_app/`, ejecuta este comando para compilar un APK conectado al servidor de la demo.

```bash
flutter build apk --release --dart-define=WAYGO_API_BASE_URL=http://16.192.49.237:8080
```

El archivo generado se encuentra en `build/app/outputs/flutter-apk/app-release.apk`.

## Estructura del frontend

| Ruta | Contenido |
| --- | --- |
| `frontend_app/lib/ui/` | Pantallas, componentes, navegación y controladores de estado |
| `frontend_app/lib/domain/` | Modelos, contratos y casos de uso |
| `frontend_app/lib/data/` | Repositorios y adaptadores para la API y los servicios del dispositivo |
| `frontend_app/lib/l10n/` | Recursos de traducción |
| `frontend_app/test/` | Pruebas automatizadas |
| `frontend_app/integration_test/` | Pruebas de integración de la aplicación |

## Pruebas

Desde `frontend_app/`, ejecuta:

```bash
flutter analyze
flutter test
```

La prueba de integración con el backend local requiere que el servicio esté en funcionamiento.
