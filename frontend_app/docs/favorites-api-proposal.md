# Favoritos: contrato integrado

- GET /api/v1/favorites/: lista autenticada, más recientes primero. Cada fila contiene id del favorito, added_at y point con point_id y type (bike_station o charging_point).
- POST /api/v1/favorites/: JSON {"point": "point_id"}; respuesta 201 con id, point y added_at. El error específico de duplicado confirma que el favorito ya existe.
- DELETE /api/v1/favorites/{id}/: elimina la asociación del usuario, no el punto del mapa. Se usa el id del favorito, no point_id. Un 404 permite recuperar un favorito eliminado desde otro dispositivo.

ApiFavoritesImpl utiliza SessionStore para la autenticación y renovación de sesión. Los invitados y los puntos del mapa simulado no pueden guardar favoritos.

El listado actual no incluye coordenadas. El adaptador consulta el detalle real de cada punto mediante ApiMapPlacesImpl para obtener su posición e información actualizada. Si falla un detalle, se muestra un error con reintento sin inventar ubicaciones ni reemplazar la lista anterior. Para reducir peticiones, backend podría añadir coordenadas al listado en una mejora futura.

Se admite el listado simple y el formato paginado results/next. Los enlaces de paginación externos se rechazan antes de transmitir el token.

La pantalla permite consultar detalles, abrir rutas en Google Maps, quitar favoritos y deshacer el borrado. El corazón consulta el estado al abrir la ficha y solo cambia tras la confirmación del servidor. El estado se vuelve a consultar al entrar en la lista o abrir otra ficha; no se comparte una lista global entre cuentas.

DemoFavoritesImpl se inyecta explícitamente en tests. No es la fuente predeterminada de la app. No se incluyen puntuaciones ni reseñas.
