# Cambio de contraseña

La recuperación se inicia desde «Seguridad» del perfil o «¿Has olvidado tu contraseña?» en el login. La pantalla y el controlador están separados del adaptador de la API.

## API y sesión

- `POST /api/auth/password-reset/request/`: recibe `email` y muestra una confirmación genérica, exista o no la cuenta.
- `POST /api/auth/password-reset/confirm/`: recibe `uid`, `token` y `new_password`. Tras confirmar el cambio se limpia la sesión local y se solicita iniciar sesión de nuevo.
- Se gestionan validaciones, errores de conexión, enlaces incompletos o caducados y límites de intentos (429). El backend realiza la validación definitiva de la contraseña.
- El token se mantiene en memoria durante la pantalla; no se guarda en almacenamiento ni en el nombre de la ruta.

## Enlaces HTTPS de Android

El dominio configurado en `android/gradle.properties` es `waygo-c5637.web.app`. El manifiesto acepta HTTPS y la ruta exacta `/reset-password`. Cambiar el dominio requiere recompilar e instalar la app.

Firebase Hosting publica la página informativa y `/.well-known/assetlinks.json` desde `deployment/password-reset`. La página no procesa contraseñas ni parámetros del enlace. El backend debe utilizar `FRONTEND_PASSWORD_RESET_URL=https://waygo-c5637.web.app/reset-password`.

El archivo de asociación contiene `com.example.waygo` y la huella pública de un certificado debug. Cada compañero debe añadir la huella de su certificado a la asociación publicada, o instalar una compilación ya autorizada. La versión de distribución necesitará su propia huella; no se comparten keystores ni se modifica la firma en esta funcionalidad. Universal Links de iOS quedan pendientes.

## Correo en desarrollo

El entorno de desarrollo del backend usa por defecto el correo de consola. Para recibir mensajes reales, configurar exclusivamente en su `.env` local `EMAIL_BACKEND=django.core.mail.backends.smtp.EmailBackend`, `EMAIL_HOST`, `EMAIL_PORT`, `EMAIL_USE_TLS`, `EMAIL_HOST_USER`, `EMAIL_HOST_PASSWORD` y `DEFAULT_FROM_EMAIL`, con un remitente autorizado por el proveedor.

Después de cambiar el `.env`, recrear backend y celery_worker para recargar el entorno. La base de datos y Redis deben estar en ejecución. Las credenciales SMTP no forman parte del frontend ni del repositorio.

## Verificación

Se ha comprobado la asociación del dominio en Android y la apertura de enlaces con la app abierta y cerrada. La prueba manual incluye la recepción de un correo real, la apertura de su enlace en el Pixel 7 y el cambio de contraseña con posterior inicio de sesión confirmado por el usuario.

Las pruebas automáticas cubren el adaptador HTTP, las validaciones, los errores, la limpieza de sesión y la navegación. No crean usuarios ni cambian contraseñas en el backend.
