import 'app_localizations.dart';

extension WayGoMessages on AppLocalizations {
  // Existing controllers and repositories expose display messages as strings.
  // Translate the messages WayGo owns and keep any server-provided detail.
  String message(String text) => switch (text) {
    'Introduce un correo electrónico válido.' => validEmailRequired,
    'Inicia sesión con una cuenta registrada para gestionar tus favoritos.' =>
      signInToManageFavorites,
    'No se pudo crear el aviso. Inténtalo de nuevo.' => alertCreationError,
    'El alta de avisos no está configurada en esta pantalla.' =>
      alertCreationUnavailable,
    'Error al iniciar sesión.' => signInError,
    'No se pudo conectar. Comprueba tu conexión y reintenta.' =>
      alertConnectionRetry,
    'No se pudo eliminar el aviso.' => alertDeleteError,
    'La consulta ha tardado demasiado. Reintenta.' => alertQueryTimedOut,
    'No se pudo crear el aviso. Comprueba que la estación existe y que el dispositivo está registrado.' =>
      alertRegistrationError,
    'La solicitud ha tardado demasiado. Puedes reintentar; no se duplicará un aviso activo.' =>
      alertRequestTimedOut,
    'Solo puedes activar un aviso si la estación confirma que tiene 0 bicicletas.' =>
      alertRequiresNoBikes,
    'El catálogo no está disponible. Inténtalo de nuevo.' =>
      catalogUnavailableRetry,
    'Este punto de carga no informa de su estado.' => chargerStatusNotReported,
    'Revisa los campos indicados.' => checkHighlightedFields,
    'No se pudo conectar con el servidor. Verifica tu conexión a internet o la dirección del backend.' =>
      checkInternetOrServerAddress,
    'Revisa los datos del vehículo e inténtalo de nuevo.' => checkVehicleData,
    'No se pudo conectar. Comprueba tu conexión.' => connectionError,
    'No se pudo conectar. Comprueba la conexión e inténtalo de nuevo.' =>
      connectionRetry,
    'No se pudo reenviar el código de verificación.' =>
      couldNotResendVerificationCode,
    'No se pudieron consultar tus avisos.' => couldNotViewAlerts,
    'Este correo electrónico ya está registrado.' => emailAlreadyRegistered,
    'Activa la ubicación del dispositivo para usar Mi ubicación.' =>
      enableDeviceLocation,
    'Activa el permiso de ubicación para WayGo en los ajustes del dispositivo.' =>
      enableLocationPermission,
    'Introduce la matrícula.' => enterLicensePlate,
    'Ya existe en la lista de favoritos.' => favoriteAlreadyExists,
    'No se pudo consultar la información de los puntos favoritos. Inténtalo de nuevo.' =>
      favoriteDetailsLoadError,
    'Uno de los puntos guardados ya no está disponible. Actualiza la lista.' =>
      favoriteNoLongerAvailable,
    'No se pudo quitar el favorito. Inténtalo de nuevo.' => favoriteRemoveError,
    'No se pudo guardar el favorito. Inténtalo de nuevo.' => favoriteSaveError,
    'No se pudo confirmar el guardado. Inténtalo de nuevo.' =>
      favoriteSaveNotConfirmed,
    'No se pudieron cargar los favoritos. Inténtalo de nuevo.' =>
      favoritesLoadError,
    'Este campo es obligatorio.' => fieldRequired,
    'El campo excede el límite de caracteres permitido.' => fieldTooLong,
    'No se pudo preparar Firebase para recibir avisos. Comprueba la configuración de la aplicación.' =>
      firebaseConfigurationError,
    'No se pudo recuperar o guardar la sesión de Google. Inténtalo de nuevo.' =>
      googleSessionRecoveryError,
    'No se pudo obtener el ID Token de Google.' => googleTokenError,
    'No se pudo iniciar la sesión invitada. Por favor, inténtalo de nuevo!' =>
      guestSessionRetry,
    'El enlace no es válido o está incompleto. Solicita uno nuevo.' =>
      incompleteResetLink,
    'No se pudo identificar esta instalación.' => installationNotFound,
    'Error interno del servidor (HTTP 500). Por favor, inténtalo más tarde.' =>
      internalServerError,
    'El servidor devolvió un aviso no válido.' => invalidAlertResponse,
    'El servidor devolvió una lista de avisos inválida.' =>
      invalidAlertsResponse,
    'Selecciona uno o dos conectores diferentes.' => invalidConnectorSelection,
    'El correo electrónico/usuario o la contraseña son incorrectos.' =>
      invalidCredentials,
    'La paginación de favoritos no es válida.' => invalidFavoritesPagination,
    'La respuesta de favoritos no es válida.' => invalidFavoritesResponse,
    'Introduce 4 números y 3 consonantes, sin Ñ ni Q. Ej.: 1234 BCD.' =>
      invalidLicensePlate,
    'No se pudo interpretar la respuesta del servidor.' =>
      invalidServerResponse,
    'No se concedió acceso a la ubicación.' => locationPermissionDenied,
    'Ruta de inicio de sesión no encontrada (HTTP 404).' =>
      loginEndpointNotFound,
    'Utiliza al menos 8 caracteres.' => minimumPasswordLength,
    'Faltan datos de un favorito. Inténtalo de nuevo.' => missingFavoriteData,
    'No has cambiado ningún dato.' => noProfileChanges,
    'Activa el permiso de notificaciones para recibir el aviso.' =>
      notificationsPermissionRequired,
    'No se pudo completar la operación. Inténtalo de nuevo.' => operationError,
    'La contraseña no puede contener solo números.' => passwordOnlyDigits,
    'La contraseña es demasiado corta.' => passwordTooShortGeneric,
    'La contraseña se ha actualizado. Cierra la aplicación e inicia sesión nuevamente.' =>
      passwordUpdatedReopen,
    'Las contraseñas deben coincidir.' => passwordsMustMatch,
    'Revisa la matrícula. Puede estar registrada con otro modelo.' =>
      possiblePlateConflict,
    'Inicia sesión con una cuenta registrada para guardar los cambios.' =>
      profileEditSignInRequired,
    'No se pudo consultar el perfil. Comprueba la conexión e inténtalo de nuevo.' =>
      profileLoadError,
    'Inicia sesión con una cuenta registrada para consultar tu perfil.' =>
      profileSignInRequired,
    'El punto no se pudo guardar. Actualiza su información e inténtalo de nuevo.' =>
      refreshBeforeSavingFavorite,
    'Inicia sesión con una cuenta registrada para gestionar favoritos.' =>
      registeredAccountForFavorites,
    'Inicia sesión con una cuenta registrada para gestionar vehículos.' =>
      registeredAccountForVehicles,
    'No se pudo realizar el registro. Inténtalo de nuevo.' => registrationRetry,
    'No se pudo completar la solicitud. Inténtalo de nuevo.' => requestError,
    'La solicitud ha tardado demasiado. Reintenta.' => requestTimedOut,
    'El enlace no es válido o ha caducado. Solicita uno nuevo.' =>
      resetLinkExpiredRequestNew,
    'No se pudo conectar con el servidor. Comprueba la conexión e inténtalo de nuevo.' =>
      serverConnectionRetry,
    'El servidor tarda en responder. Inténtalo de nuevo.' => serverTimedOut,
    'Tu sesión ha caducado. Vuelve a iniciar sesión.' => sessionExpired,
    'No se pudo recuperar o guardar la sesión. Inténtalo de nuevo.' =>
      sessionRecoveryError,
    'Inicia sesión para gestionar favoritos.' => signInForFavorites,
    'No se pudo iniciar sesión. Inténtalo de nuevo.' => signInRetry,
    'Inicia sesión con una cuenta para crear avisos.' => signInToCreateAlerts,
    'Inicia sesión para eliminar tus avisos.' => signInToRemoveAlerts,
    'Inicia sesión para consultar tus avisos.' => signInToViewAlerts,
    'Has realizado demasiados intentos. Espera unos minutos antes de volver a intentarlo.' =>
      tooManyAttempts,
    'Hay un favorito con un tipo de punto no reconocido.' =>
      unknownFavoriteType,
    'Este nombre de usuario ya está en uso.' => usernameAlreadyRegistered,
    'Cambio guardado, pero no se pudo actualizar la lista. Pulsa Reintentar.' =>
      vehicleListRefreshError,
    'El vehículo ya no está disponible. Actualiza la lista.' =>
      vehicleNoLongerAvailable,
    'Completa las potencias AC y DC y la capacidad de batería.' =>
      vehiclePowerAndBatteryRequired,
    'Introduce valores entre 0 y 99999,99 con hasta dos decimales.' =>
      vehicleValuesOutOfRange,
    'No se pudieron cargar los vehículos. Inténtalo de nuevo.' =>
      vehiclesLoadError,
    'Código de verificación incorrecto o caducado.' => verificationCodeExpired,
    _ => text,
  };
}
