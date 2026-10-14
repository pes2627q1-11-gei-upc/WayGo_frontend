# WayGo - Frontend

Aplicación móvil desarrollada con Flutter para fomentar la movilidad sostenible en Cataluña. Permite consultar puntos de recarga de vehículos eléctricos y estaciones de bicicletas compartidas, como Bicing y AMBici.

## Tecnologías

- **Flutter** y **Dart** para el desarrollo de la aplicación móvil.
- **API REST** para la comunicación con el backend.

## Requisitos previos

Antes de ejecutar la aplicación, asegúrate de tener instalado:

- [Flutter SDK](https://docs.flutter.dev/get-started/install)
- [Android Studio](https://developer.android.com/studio) o un dispositivo compatible para ejecutar la aplicación.
- [Visual Studio Code](https://code.visualstudio.com/) (opcional, recomendado para el desarrollo).

## Puesta en marcha

### 1. Clonar el repositorio

```bash
git clone <URL_DEL_REPOSITORIO>
cd <NOMBRE_DEL_REPOSITORIO>
```

### 2. Instalar las dependencias

Desde la raíz del proyecto, ejecuta:

```bash
flutter pub get
```

### 3. Configurar la conexión con el backend

Configura la URL de la API REST para que la aplicación pueda comunicarse con el backend.

La URL dependerá del entorno de ejecución. Si el backend se ejecuta localmente, ten en cuenta que `localhost` puede no ser accesible desde un emulador o dispositivo físico.


## Estructura del proyecto

La estructura concreta dependerá de la organización del código. Una estructura habitual en Flutter es:

- `lib/`: código fuente de la aplicación.
- `test/`: pruebas automatizadas.
- `android/`: configuración específica de Android.
- `ios/`: configuración específica de iOS.
- `assets/`: imágenes, iconos y otros recursos, si los hay.
- `pubspec.yaml`: dependencias y configuración del proyecto.

## Backend

El frontend necesita el backend de WayGo para acceder a los servicios de la API REST. Consulta el repositorio del backend para conocer sus instrucciones de instalación y ejecución.
