# Publicación del enlace de recuperación

Este paquete solo contiene una página informativa y la asociación de Android. No contiene el backend, contraseñas, claves privadas, datos de usuarios ni Firebase Admin SDK. La página no procesa los parámetros del enlace ni carga recursos de terceros.

## Publicar con la cuenta que administra Firebase

1. Instalar la CLI oficial de Firebase e iniciar sesión con `firebase login`.
2. Comprobar el acceso a `waygo-c5637` y sus sitios con `firebase hosting:sites:list --project waygo-c5637`.
3. Este paquete utiliza el sitio `waygo-c5637`, publicado en `https://waygo-c5637.web.app/`. Antes de actualizarlo, comprobar que el contenido de `public` corresponde al flujo de recuperación. Utilizar la configuración de esta carpeta para desplegarlo.
4. Desde esta carpeta, publicar con `firebase deploy --only hosting --project waygo-c5637 --config firebase.json`.
5. Compartir la URL HTTPS que devuelva Firebase y verificar que `/.well-known/assetlinks.json` responde con el JSON, sin redirecciones. No hace falta activar servicios de pago para esta página estática; si la consola pide cambiar el plan o aceptar condiciones, detenerse y revisarlo con el equipo.

La publicación sustituye el contenido web de ese sitio por los archivos de `public`. No modifica las notificaciones, la base de datos ni la autenticación de Firebase. El alojamiento y la asociación con Android se han verificado en el Pixel 7.

## Conectar con WayGo

- Frontend: ya está configurado `WAYGO_PASSWORD_RESET_HOST=waygo-c5637.web.app` en `android/gradle.properties`. Recompilar y reinstalar.
- Backend: poner `FRONTEND_PASSWORD_RESET_URL=https://waygo-c5637.web.app/reset-password` en `.env` y `.env.example`. Recrear backend y celery_worker para que lean el entorno actualizado; reiniciar contenedores sin recrearlos no recarga `env_file`. El backend sigue ejecutándose en Docker local durante las pruebas del emulador.
- Android: el JSON incluye la huella de depuración que ya se usaba para recuperación y la huella de la APK de prueba de la HU #36, ambas para `com.example.waygo`. Para otras compilaciones, comprobar el SHA-256 del certificado de la APK distribuida y añadir su huella pública si es distinta.
- Probar con un enlace nuevo: app cerrada, app abierta, enlace caducado y enlace ya utilizado. Tras el cambio, comprobar que solo funciona la contraseña nueva.

Documentación: https://firebase.google.com/docs/hosting/quickstart
