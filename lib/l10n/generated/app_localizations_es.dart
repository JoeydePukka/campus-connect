// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class AppLocalizationsEs extends AppLocalizations {
  AppLocalizationsEs([String locale = 'es']) : super(locale);

  @override
  String get tagline => 'Una plataforma. Todos los campus.';

  @override
  String get welcomeHeadline => 'Tu campus. Tu gente. Tu espacio.';

  @override
  String get navHome => 'Inicio';

  @override
  String get navAnonymous => 'Anónimo';

  @override
  String get navMessages => 'Mensajes';

  @override
  String get navProfile => 'Perfil';

  @override
  String get navSettings => 'Ajustes';

  @override
  String get devBanner =>
      'Datos de desarrollo. Nada aquí es real ni se guarda.';

  @override
  String get notConfiguredTitle => 'Servidor no configurado';

  @override
  String get notConfiguredBody =>
      'Esta versión no tiene conexión con un servidor. Consulta el README para configurarla.';

  @override
  String get chooseLanguage => 'Elige tu idioma';

  @override
  String get chooseLanguageHint =>
      'Esto cambia la interfaz de la aplicación. Puedes escribir en cualquier idioma.';

  @override
  String get continueLabel => 'Continuar';

  @override
  String get signIn => 'Iniciar sesión';

  @override
  String get signUp => 'Crear cuenta';

  @override
  String get signOut => 'Cerrar sesión';

  @override
  String get haveAccount => 'Ya tengo una cuenta';

  @override
  String get needAccount => 'Es mi primera vez aquí';

  @override
  String get email => 'Correo electrónico';

  @override
  String get password => 'Contraseña';

  @override
  String get displayName => 'Nombre visible';

  @override
  String get invalidEmail => 'Introduce un correo electrónico válido.';

  @override
  String get passwordTooShort => 'Usa al menos 8 caracteres.';

  @override
  String get fieldRequired => 'Este campo es obligatorio.';

  @override
  String get forgotPassword => '¿Olvidaste tu contraseña?';

  @override
  String get forgotPasswordHelp =>
      'Escribe tu correo. Te enviaremos un enlace para elegir una contraseña nueva.';

  @override
  String get sendResetLink => 'Enviar enlace';

  @override
  String get resetLinkSent =>
      'Si esta dirección tiene una cuenta, el enlace está en camino. Revisa también el spam. Si allí no se puede abrir el enlace, marca primero el correo como que no es spam.';

  @override
  String get backToSignIn => 'Volver a iniciar sesión';

  @override
  String get newPasswordTitle => 'Elige una contraseña nueva';

  @override
  String get newPassword => 'Contraseña nueva';

  @override
  String get repeatPassword => 'Repite la contraseña nueva';

  @override
  String get passwordsDiffer => 'Las contraseñas no coinciden.';

  @override
  String get savePassword => 'Guardar contraseña';

  @override
  String get samePassword => 'Elige una contraseña distinta de la anterior.';

  @override
  String get linkExpired =>
      'Este enlace ya no funciona. Inicia sesión o pide un enlace nuevo de contraseña.';

  @override
  String get confirmEmail =>
      'Revisa tu correo para confirmar tu cuenta y luego inicia sesión.';

  @override
  String get checkEmailTitle => 'Revisa tu correo';

  @override
  String get checkEmailBody =>
      'Enviamos un código a la dirección de abajo. Escríbelo aquí para confirmar tu cuenta.';

  @override
  String get checkEmailSpam =>
      '¿No lo encuentras? Mira en la carpeta de spam o correo no deseado. Puede tardar unos minutos.';

  @override
  String get checkEmailAgain => 'Enviar de nuevo';

  @override
  String get checkEmailSent =>
      'Enviado de nuevo. Solo funciona el código más reciente.';

  @override
  String get checkEmailCode => 'Código del correo';

  @override
  String get checkEmailConfirm => 'Confirmar';

  @override
  String get codeWrong =>
      'Este código es incorrecto o demasiado antiguo. Revísalo o pide uno nuevo.';

  @override
  String get checkEmailDone => 'Más tarde';

  @override
  String get unofficialNotice =>
      'Un proyecto de la comunidad estudiantil. No es un servicio oficial de la Universidad de Shaoxing.';

  @override
  String get composerHint => '¿Qué pasa en el campus?';

  @override
  String get newPost => 'Nueva publicación';

  @override
  String get publish => 'Publicar';

  @override
  String get emptyFeed => 'Aún no hay publicaciones. Inicia la conversación.';

  @override
  String get commentsTitle => 'Comentarios';

  @override
  String get commentHint => 'Escribe un comentario';

  @override
  String replyingTo(String name) {
    return 'Respondiendo a $name';
  }

  @override
  String get reply => 'Responder';

  @override
  String get send => 'Enviar';

  @override
  String get cancel => 'Cancelar';

  @override
  String get emptyComments => 'Aún no hay comentarios.';

  @override
  String commentCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString comentarios',
      one: '$countString comentario',
      zero: 'Sin comentarios',
    );
    return '$_temp0';
  }

  @override
  String get upvote => 'Votar a favor';

  @override
  String get downvote => 'Votar en contra';

  @override
  String get anonymousTitle => 'Debates anónimos';

  @override
  String get anonymousHint => 'Inicia un debate anónimo';

  @override
  String get newDiscussion => 'Nuevo debate';

  @override
  String get anonymousNotice =>
      'Los demás estudiantes solo ven un alias, distinto en cada debate. Los moderadores autorizados pueden actuar ante abusos. Toca un alias para pedir un chat privado.';

  @override
  String get emptyAnonymous => 'Aún no hay debates.';

  @override
  String get originalPoster => 'Autor';

  @override
  String get you => 'Tú';

  @override
  String get messagesTitle => 'Mensajes';

  @override
  String get messageHint => 'Escribe un mensaje';

  @override
  String get emptyConversations => 'Aún no hay conversaciones.';

  @override
  String get emptyMessages => 'Saluda.';

  @override
  String get selectConversation => 'Selecciona una conversación';

  @override
  String conversationRequest(String name) {
    return '$name quiere chatear contigo.';
  }

  @override
  String requestPending(String name) {
    return 'Esperando a que $name acepte.';
  }

  @override
  String get accept => 'Aceptar';

  @override
  String get messageAuthor => 'Enviar mensaje';

  @override
  String get friendsTitle => 'Amigos cercanos';

  @override
  String get friendsIncoming => 'Solicitudes recibidas';

  @override
  String get friendsOutgoing => 'Solicitudes enviadas';

  @override
  String get friendsAccepted => 'Mis amigos cercanos';

  @override
  String get friendsEmpty =>
      'Aún no tienes amigos cercanos ni solicitudes. Toca el nombre de un estudiante en una publicación para enviar una.';

  @override
  String get addFriend => 'Añadir como amigo cercano';

  @override
  String friendRequestSent(String name) {
    return 'Solicitud de amigo cercano enviada a $name.';
  }

  @override
  String friendRequestFrom(String name) {
    return '$name quiere que seáis amigos cercanos.';
  }

  @override
  String get decline => 'Rechazar';

  @override
  String get cancelRequest => 'Cancelar solicitud';

  @override
  String get notificationsTitle => 'Notificaciones';

  @override
  String get notificationsEmpty => 'Nada nuevo por ahora.';

  @override
  String notifyComment(String name) {
    return '$name comentó tu publicación.';
  }

  @override
  String notifyReply(String name) {
    return '$name respondió a tu comentario.';
  }

  @override
  String notifyLike(String name) {
    return '$name votó a favor de tu publicación.';
  }

  @override
  String notifyFriendAccepted(String name) {
    return '$name ya es tu amigo cercano.';
  }

  @override
  String notifyChatAccepted(String name) {
    return '$name aceptó tu solicitud de chat.';
  }

  @override
  String notifyMessage(String name) {
    return '$name te envió un mensaje.';
  }

  @override
  String get profileTitle => 'Perfil';

  @override
  String get bio => 'Sobre mí';

  @override
  String get bioEmpty => 'Aún no hay nada aquí.';

  @override
  String get editBio => 'Editar biografía';

  @override
  String get save => 'Guardar';

  @override
  String get settingsTitle => 'Ajustes';

  @override
  String get language => 'Idioma';

  @override
  String get appearance => 'Apariencia';

  @override
  String get themeDark => 'Oscuro';

  @override
  String get themeLight => 'Claro';

  @override
  String get translationPrivacyTitle => 'Acerca de la traducción';

  @override
  String get translationPrivacyBody =>
      'El contenido solo se traduce cuando alguien pulsa Traducir. Entonces el texto se envía desde nuestro servidor al servicio de traducción. Los mensajes privados solo se envían a un servicio de traducción gestionado por nosotros.';

  @override
  String get translate => 'Traducir';

  @override
  String translateTo(String language) {
    return 'Traducir al $language';
  }

  @override
  String get translationPrivacyOnDevice =>
      'El contenido solo se traduce cuando pulsas Traducir. La traducción se hace en tu dispositivo, así que el texto no se envía a ningún servicio de traducción. La primera vez que usas un idioma se descargan entre 25 y 75 MB de archivos, que se guardan en tu navegador. Usa wifi si puedes.';

  @override
  String get translatingOnDevice =>
      'Traduciendo… La primera vez tarda más, mientras se descargan los archivos del idioma.';

  @override
  String get translating => 'Traduciendo…';

  @override
  String translatedFrom(String language) {
    return 'Traducido del $language';
  }

  @override
  String get translatedLabel => 'Traducido';

  @override
  String get originalLabel => 'Original';

  @override
  String get showOriginal => 'Ver original';

  @override
  String get seeTranslation => 'Ver traducción';

  @override
  String alreadyInLanguage(String language) {
    return 'Ya está en $language.';
  }

  @override
  String get langEn => 'inglés';

  @override
  String get langFr => 'francés';

  @override
  String get langAr => 'árabe';

  @override
  String get langZh => 'chino';

  @override
  String get langEs => 'español';

  @override
  String get langPt => 'portugués';

  @override
  String get retry => 'Reintentar';

  @override
  String get more => 'Más opciones';

  @override
  String get report => 'Denunciar';

  @override
  String get reportTitle => '¿Por qué denuncias esto?';

  @override
  String get reasonHarassment => 'Acoso o amenazas';

  @override
  String get reasonPrivacy => 'Comparte información privada';

  @override
  String get reasonSexual => 'Contenido sexual o íntimo';

  @override
  String get reasonSpam => 'Spam o estafa';

  @override
  String get reasonOther => 'Otro motivo';

  @override
  String get reportSent => 'Denuncia enviada. Gracias.';

  @override
  String block(String name) {
    return 'Bloquear a $name';
  }

  @override
  String blocked(String name) {
    return '$name está en tu lista de bloqueo.';
  }

  @override
  String get errorNetwork =>
      'No se puede conectar con el servidor. Revisa tu conexión.';

  @override
  String get errorCredentials => 'Correo o contraseña incorrectos.';

  @override
  String get errorPermission => 'No tienes acceso a esto.';

  @override
  String get errorRateLimited => 'Demasiadas solicitudes. Inténtalo más tarde.';

  @override
  String get errorTranslation =>
      'La traducción no está disponible en este momento.';

  @override
  String get errorTooLong => 'Este texto es demasiado largo.';

  @override
  String get errorUnknown => 'Algo salió mal.';

  @override
  String get profileShortcuts => 'Accesos directos';

  @override
  String get activityTitle => 'Mi actividad';

  @override
  String get activityPosts => 'Mis publicaciones';

  @override
  String get activityPostsEmpty => 'Todavía no has publicado nada.';

  @override
  String get activityComments => 'Mis comentarios y respuestas';

  @override
  String get activityCommentsEmpty => 'Todavía no has comentado nada.';

  @override
  String activityOnPost(String post) {
    return 'En: $post';
  }

  @override
  String get activityContextUnavailable =>
      'una publicación que ya no puedes ver';

  @override
  String get activityAnonymous => 'Mi actividad anónima';

  @override
  String get activityAnonymousPrivate =>
      'Privado: solo tú ves esta lista. Nunca aparece en tu perfil ni ante otros estudiantes.';

  @override
  String get activityAnonymousEmpty =>
      'Todavía no has participado en ninguna conversación anónima.';

  @override
  String get activityAnonymousThread => 'Conversación que iniciaste';

  @override
  String get activityAnonymousComment => 'Tu comentario anónimo';

  @override
  String activityInDiscussion(String thread) {
    return 'En: $thread';
  }

  @override
  String voteScore(String score) {
    return 'Puntuación: $score';
  }

  @override
  String get notFound => 'Página no encontrada';

  @override
  String get askToChat => 'Pedir chatear';

  @override
  String aliasSheetInfo(String alias) {
    return 'Ambos seguís en el anonimato. $alias solo verá tu alias en esta conversación, no tu nombre.';
  }

  @override
  String get aliasIsYou => 'Eres tú.';

  @override
  String get openChat => 'Abrir chat';

  @override
  String aliasRequestSent(String alias) {
    return 'Solicitud enviada a $alias.';
  }

  @override
  String youAreAlias(String alias) {
    return 'Eres $alias';
  }

  @override
  String closeFriendExplain(String alias) {
    return 'Si $alias acepta, ambos veréis el nombre real y el perfil del otro, y recibiréis avisos de sus nuevas publicaciones. Los nombres no se podrán volver a ocultar.';
  }

  @override
  String closeFriendAsked(String alias) {
    return 'Has pedido a $alias ser amigos cercanos.';
  }

  @override
  String closeFriendRequest(String alias) {
    return '$alias quiere que seáis amigos cercanos.';
  }

  @override
  String get notNow => 'Ahora no';

  @override
  String aliasRevealed(String alias, String name) {
    return '$alias es $name';
  }

  @override
  String get endChat => 'Terminar chat';

  @override
  String endChatExplain(String alias) {
    return 'Este chat desaparece para ti y $alias ya no podrá escribirte desde esta conversación.';
  }

  @override
  String get chatEnded => 'Este chat ha terminado.';

  @override
  String get alreadyFriends => 'Sois amigos cercanos.';

  @override
  String notifyFriendPost(String name) {
    return '$name ha publicado algo nuevo.';
  }

  @override
  String get pushTitle => 'Notificaciones con la aplicación cerrada';

  @override
  String get pushOn =>
      'Este dispositivo muestra un aviso cuando hay novedades. Nunca muestra nombres ni mensajes.';

  @override
  String get pushOff =>
      'Recibe un aviso en este dispositivo cuando alguien te escriba, aunque Campus Connect esté cerrado. Nunca muestra nombres ni mensajes.';

  @override
  String get pushInstall =>
      'En iPhone y iPad: abre este sitio en Safari, toca Compartir y luego Añadir a pantalla de inicio. Abre Campus Connect desde allí y vuelve a esta página.';

  @override
  String get pushBlocked =>
      'Tu navegador bloquea las notificaciones de este sitio. Permítelas en sus ajustes.';

  @override
  String get pushUnsupported =>
      'Este navegador no puede mostrar notificaciones con la aplicación cerrada.';

  @override
  String get pushTurnOn => 'Activar';

  @override
  String get pushTurnOff => 'Desactivar';

  @override
  String get errorPushUnavailable =>
      'No se pudieron activar las notificaciones. Puede que el servicio de notificaciones del navegador esté bloqueado en esta red. En China continental, Chrome suele necesitar una VPN; Firefox puede funcionar sin ella.';

  @override
  String get copyText => 'Copiar texto';

  @override
  String get textCopied => 'Texto copiado.';

  @override
  String get errorGone => 'Esto ya no está disponible.';

  @override
  String addPhotos(int count) {
    return 'Añadir fotos (hasta $count)';
  }

  @override
  String get choosePhotos => 'Elegir fotos';

  @override
  String get takePhoto => 'Hacer una foto';

  @override
  String get removePhoto => 'Quitar foto';

  @override
  String get photoUploading => 'Subiendo foto';

  @override
  String get photo => 'Foto';

  @override
  String photoNumber(int number, int total) {
    return 'Foto $number de $total';
  }

  @override
  String get photoNotice =>
      'Se eliminan la ubicación y los datos de la cámara de las fotos.';

  @override
  String get photoNoticeAnonymous =>
      'Se eliminan la ubicación y los datos de la cámara, pero lo que muestra la foto aún puede revelar quién eres.';

  @override
  String get errorPhotoUnreadable =>
      'No se pudo abrir una foto. Prueba con JPEG o PNG.';

  @override
  String get typing => 'Escribiendo…';

  @override
  String get chatTheme => 'Tema del chat';

  @override
  String get chatThemeInfo => 'Solo lo ves tú.';

  @override
  String get chatThemeCampus => 'Campus';

  @override
  String get chatThemeOcean => 'Océano';

  @override
  String get chatThemeForest => 'Bosque';

  @override
  String get chatThemeSunset => 'Atardecer';

  @override
  String get chatThemeCandy => 'Caramelo';

  @override
  String get chatThemeLemon => 'Limón';

  @override
  String get chatThemeLagoon => 'Laguna';

  @override
  String get chatThemeNight => 'Noche';

  @override
  String get voiceMessage => 'Mensaje de voz';

  @override
  String get voiceRecord => 'Grabar un mensaje de voz';

  @override
  String get voiceRecording => 'Grabando…';

  @override
  String get voiceStop => 'Detener la grabación';

  @override
  String get voiceDelete => 'Eliminar la grabación';

  @override
  String get voicePlay => 'Reproducir';

  @override
  String get voicePause => 'Pausar';

  @override
  String get voiceNoticeAnonymous => 'Tu voz puede revelar quién eres.';

  @override
  String get errorMicrophone =>
      'Campus Connect no puede usar el micrófono. Permítelo en los ajustes del navegador e inténtalo de nuevo.';

  @override
  String get errorVoiceEmpty => 'No se grabó nada. Inténtalo de nuevo.';

  @override
  String get errorVoiceGone =>
      'Esta grabación ya no está disponible. Envíala de nuevo.';

  @override
  String get errorVoiceUnplayable =>
      'Este mensaje de voz no se puede reproducir aquí.';

  @override
  String get errorVoiceFull =>
      'No hay espacio para mensajes de voz por ahora. Aún puedes enviar texto.';

  @override
  String get errorPhotoFull =>
      'No hay espacio para más fotos por ahora. Aún puedes publicar texto.';

  @override
  String get errorPhotoGone =>
      'Una foto ya no está disponible. Quítala y añádela de nuevo.';

  @override
  String get newestMessages => 'Mensajes más recientes';

  @override
  String get earlierMessage => 'Mensaje anterior';

  @override
  String get edit => 'Editar';

  @override
  String get delete => 'Eliminar';

  @override
  String get edited => 'Editado';

  @override
  String get editWindow =>
      'Puedes editar durante los 5 minutos después de publicar.';

  @override
  String get deletePostTitle => '¿Eliminar esta publicación?';

  @override
  String get deletePostScope =>
      'También se eliminarán todos sus comentarios y respuestas. Esta acción no se puede deshacer.';

  @override
  String get deleteThreadTitle => '¿Eliminar esta conversación?';

  @override
  String get deleteThreadScope =>
      'También se eliminarán todos sus comentarios y respuestas. Los chats privados que empezaron aquí se conservan. Esta acción no se puede deshacer.';

  @override
  String get deleteCommentTitle => '¿Eliminar este comentario?';

  @override
  String get deleteCommentScope =>
      'Las respuestas de otras personas se conservan, con un aviso de que el comentario se eliminó. Esta acción no se puede deshacer.';

  @override
  String get deletedComment => 'Este comentario se eliminó.';

  @override
  String get discussionDeleted => 'La conversación se eliminó.';

  @override
  String get errorEditExpired => 'Los 5 minutos para editar han terminado.';

  @override
  String get errorEditConflict =>
      'Este texto se cambió en otro dispositivo. Cierra esta ventana para ver la última versión.';

  @override
  String get errorUnderReview =>
      'Aún no se puede eliminar porque este contenido o una respuesta ha sido denunciado. Podrás eliminarlo cuando se revise la denuncia.';

  @override
  String get updateReady => 'Hay una nueva versión.';

  @override
  String get updateNow => 'Actualizar';

  @override
  String get dayToday => 'Hoy';

  @override
  String get dayYesterday => 'Ayer';

  @override
  String notifyMention(String name) {
    return '$name te mencionó en una conversación anónima.';
  }

  @override
  String get errorTooManyMentions =>
      'Puedes mencionar a 5 personas como máximo en un comentario.';

  @override
  String mentionUnknown(String names) {
    return '$names: aquí no hay nadie con ese nombre, así que no se avisará a nadie.';
  }

  @override
  String get mentionSuggestions => 'Personas que puedes mencionar';

  @override
  String get stickers => 'Stickers';

  @override
  String get sticker => 'Sticker';

  @override
  String get stickersPack => 'Campus';

  @override
  String get stickersMine => 'Mis stickers';

  @override
  String get stickersEdit => 'Editar';

  @override
  String get stickersDone => 'Listo';

  @override
  String get stickersEmpty =>
      'Convierte tus imágenes en stickers. Solo tú puedes ver esta colección.';

  @override
  String get stickersEmptyHere =>
      'Todavía no tienes stickers propios. Puedes añadirlos en el sitio web.';

  @override
  String get stickerAdd => 'Añadir sticker';

  @override
  String get stickerAdding => 'Añadiendo sticker';

  @override
  String get stickerAddTitle => '¿Añadir este sticker?';

  @override
  String get stickerAddNote =>
      'Solo tú ves tu colección. Los demás ven un sticker cuando lo envías. Las imágenes animadas quedan fijas.';

  @override
  String get stickerRemove => 'Quitar sticker';

  @override
  String get stickerRemoveTitle => '¿Quitar este sticker?';

  @override
  String get stickerRemoveNote =>
      'Desaparece de tu colección. Los comentarios que ya lo muestran lo conservan.';

  @override
  String get stickerTakeOff => 'No enviar este sticker';

  @override
  String get stickerNoticeAnonymous =>
      'Quien ya haya visto este sticker tuyo puede adivinar quién eres.';

  @override
  String get errorStickersFull =>
      'Tu colección está llena. Quita un sticker para añadir otro.';

  @override
  String get errorStickerGone =>
      'Este sticker ya no está en tu colección. Elige otro.';

  @override
  String get stickerHello => 'Hola';

  @override
  String get stickerThanks => 'Gracias';

  @override
  String get stickerHaha => 'Muerto de risa';

  @override
  String get stickerLove => 'Enamorado';

  @override
  String get stickerCry => 'Llorando';

  @override
  String get stickerWow => 'Sorpresa';

  @override
  String get stickerCheer => '¡Ánimo!';

  @override
  String get stickerShy => 'Vergüenza';

  @override
  String get stickerSleepy => 'Con sueño';

  @override
  String get stickerStudy => 'Estudiando';

  @override
  String get stickerNoodles => 'Comiendo fideos';

  @override
  String get stickerTea => 'Té de burbujas';

  @override
  String get username => 'Nombre de usuario';

  @override
  String get usernameHelp =>
      'De 3 a 20 caracteres: a–z, 0–9 y _. Empieza por una letra. No podrás cambiarlo después.';

  @override
  String get usernameAvailable => 'Este nombre de usuario está disponible.';

  @override
  String get usernameTaken =>
      'Este nombre de usuario ya está en uso. Prueba con otro.';

  @override
  String get usernameNotAllowed =>
      'No se puede usar este nombre de usuario. Prueba con otro.';

  @override
  String get usernameChecking => 'Comprobando…';

  @override
  String get usernameUnchecked =>
      'No se pudo comprobar ahora. Se comprobará de nuevo al continuar.';

  @override
  String get chooseUsername => 'Elige tu nombre de usuario';

  @override
  String get chooseUsernameHelp =>
      'Aparece debajo de tu nombre, como @usuario, para que nadie te confunda con otra persona del mismo nombre. Solo lo eliges una vez.';

  @override
  String get editProfile => 'Editar perfil';

  @override
  String get avatarChoose => 'Elegir una foto';

  @override
  String get avatarRemove => 'Quitar la foto';

  @override
  String get avatar => 'Foto de perfil';

  @override
  String get avatarNotice =>
      'Los estudiantes de tu campus pueden ver tu foto. Nunca aparece en las conversaciones anónimas.';

  @override
  String get usernameLocked => 'Tu nombre de usuario es permanente.';

  @override
  String get avatarNotSaved =>
      'Se guardó tu nombre, pero no la foto. Inténtalo de nuevo.';

  @override
  String get adminTitle => 'Administración';

  @override
  String get adminOverview => 'Resumen';

  @override
  String get adminUsers => 'Cuentas';

  @override
  String get adminSignIns => 'Inicios de sesión';

  @override
  String get adminOnline => 'Usuarios activos';

  @override
  String get adminNow => 'Ahora mismo';

  @override
  String get adminRecent => 'En los últimos 15 minutos';

  @override
  String get adminRefresh => 'Actualizar';

  @override
  String get adminTotal => 'Cuentas registradas';

  @override
  String get adminNew => 'Cuentas nuevas';

  @override
  String get adminSignedIn => 'Cuentas que iniciaron sesión';

  @override
  String adminPeriod(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Últimos $days días',
    );
    return '$_temp0';
  }

  @override
  String get adminSearch => 'Buscar por correo o nombre de usuario';

  @override
  String get adminCreated => 'Creación';

  @override
  String get adminLastSignIn => 'Último inicio de sesión';

  @override
  String get adminReverse => 'Invertir el orden';

  @override
  String get adminUnknown => 'No disponible';

  @override
  String get adminNone => 'Sin resultados';

  @override
  String adminRange(String from, String to, String total) {
    return '$from–$to de $total';
  }

  @override
  String get adminPrevious => 'Página anterior';

  @override
  String get adminNext => 'Página siguiente';

  @override
  String get adminHourNote =>
      'Las horas se redondean hacia abajo a la hora en punto.';

  @override
  String adminSince(String time) {
    return 'Lista completa desde el $time. Se conserva 90 días.';
  }

  @override
  String get adminEarlier => 'Anterior, lista incompleta';

  @override
  String get adminSucceeded => 'Inicio de sesión correcto';

  @override
  String get interests => 'Intereses';

  @override
  String get editInterests => 'Elegir intereses';

  @override
  String get interestsEmpty =>
      'Elige lo que te gusta para que tus amigos encuentren algo en común.';

  @override
  String interestsHint(int max) {
    return 'Elige hasta $max.';
  }

  @override
  String interestsChosen(int count, int max) {
    return '$count de $max elegidos';
  }

  @override
  String get interestFootball => 'Fútbol';

  @override
  String get interestBasketball => 'Baloncesto';

  @override
  String get interestBadminton => 'Bádminton';

  @override
  String get interestRunning => 'Correr';

  @override
  String get interestFitness => 'Fitness';

  @override
  String get interestSwimming => 'Natación';

  @override
  String get interestHiking => 'Senderismo';

  @override
  String get interestTravel => 'Viajes';

  @override
  String get interestMusic => 'Música';

  @override
  String get interestSinging => 'Canto';

  @override
  String get interestDancing => 'Baile';

  @override
  String get interestMovies => 'Cine';

  @override
  String get interestAnime => 'Anime';

  @override
  String get interestGaming => 'Videojuegos';

  @override
  String get interestBoardGames => 'Juegos de mesa';

  @override
  String get interestReading => 'Lectura';

  @override
  String get interestWriting => 'Escritura';

  @override
  String get interestPhotography => 'Fotografía';

  @override
  String get interestArt => 'Arte';

  @override
  String get interestCooking => 'Cocina';

  @override
  String get interestCoffee => 'Café';

  @override
  String get interestLanguages => 'Idiomas';

  @override
  String get interestTechnology => 'Tecnología';

  @override
  String get interestVolunteering => 'Voluntariado';

  @override
  String get messageSent => 'Enviado';

  @override
  String get messageDelivered => 'Entregado';

  @override
  String get messageRead => 'Leído';

  @override
  String unreadMessages(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count mensajes sin leer',
      one: '$count mensaje sin leer',
    );
    return '$_temp0';
  }

  @override
  String get navGroups => 'Grupos';

  @override
  String get groupCreate => 'Crear un grupo';

  @override
  String get groupEdit => 'Editar grupo';

  @override
  String notifyGroupInvite(String name, String group) {
    return '$name te invitó al grupo $group.';
  }

  @override
  String notifyGroupComment(String name, String group) {
    return '$name comentó tu publicación en $group.';
  }

  @override
  String notifyGroupReply(String name, String group) {
    return '$name respondió a tu comentario en $group.';
  }

  @override
  String get groupInvitations => 'Invitaciones';

  @override
  String groupInvitedBy(String username) {
    return 'Te invitó $username';
  }

  @override
  String get groupsMine => 'Mis grupos';

  @override
  String get groupsMineEmpty => 'Todavía no estás en ningún grupo.';

  @override
  String get groupsDiscover => 'Descubrir grupos';

  @override
  String get groupsSearch => 'Buscar grupos públicos';

  @override
  String get groupsDiscoverEmpty => 'No hay otros grupos públicos.';

  @override
  String get groupName => 'Nombre del grupo';

  @override
  String get groupDescription => '¿De qué trata? (opcional)';

  @override
  String get groupPublic => 'Público';

  @override
  String get groupPublicHint =>
      'Cualquiera en Campus Connect puede encontrarlo y unirse.';

  @override
  String get groupRestricted => 'Solo por invitación';

  @override
  String get groupRestrictedHint =>
      'Solo quienes invites pueden verlo y unirse. No se puede cambiar después.';

  @override
  String get groupRestrictedNeedsPermission =>
      'Solo las cuentas autorizadas por Campus Connect pueden crear estos grupos.';

  @override
  String get groupMembers => 'Miembros';

  @override
  String groupMemberCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count miembros',
      one: '1 miembro',
    );
    return '$_temp0';
  }

  @override
  String get groupJoin => 'Unirme al grupo';

  @override
  String get groupJoinExplained =>
      'Los miembros pueden publicar con su nombre de usuario en la parte Oficial, o con un nombre que cambia cada día en la parte Anónima. Los demás verán que te uniste.';

  @override
  String get groupLeave => 'Salir del grupo';

  @override
  String groupLeaveTitle(String group) {
    return '¿Salir de $group?';
  }

  @override
  String get groupLeaveBody =>
      'Lo que publicaste se queda en el grupo. Si eres el propietario, otro miembro pasa a serlo. Si eres el último miembro, el grupo se elimina.';

  @override
  String get groupDelete => 'Eliminar grupo';

  @override
  String groupDeleteTitle(String group) {
    return '¿Eliminar $group?';
  }

  @override
  String get groupDeleteBody =>
      'Se eliminan todas las publicaciones y comentarios de ambas partes para todos. No se puede deshacer.';

  @override
  String get groupOfficial => 'Oficial';

  @override
  String get groupOfficialNotice =>
      'Tu nombre y tu usuario aparecen en todo lo que publiques aquí.';

  @override
  String get groupAnonymousNotice =>
      'Aquí los nombres cambian cada día a medianoche, hora de China. Las publicaciones y los comentarios antiguos conservan el nombre con el que se escribieron. Ni los miembros ni los administradores del grupo ven quién escribe, pero tu estilo, los detalles que cuentes o un grupo pequeño pueden delatarte.';

  @override
  String groupAliasToday(String alias) {
    return 'Hoy eres $alias en todo lo que escribas aquí.';
  }

  @override
  String get groupAliasLater =>
      'Recibes un nombre para hoy cuando escribes algo.';

  @override
  String get groupPostAnonymous => 'Nueva publicación anónima';

  @override
  String groupHintOfficial(String username) {
    return 'Publicar como $username';
  }

  @override
  String get groupHintAnonymous => 'Escribe sin mostrar tu nombre';

  @override
  String get groupCommentAnonymous => 'Comentar de forma anónima';

  @override
  String get groupOlder => 'Ver publicaciones anteriores';

  @override
  String get groupRemoveScope => 'Desaparece para todo el grupo.';

  @override
  String get groupInvite => 'Invitar a estudiantes';

  @override
  String get groupInviteHint =>
      'Nombres de usuario separados por espacios o comas. Solo las cuentas invitadas pueden usar la invitación.';

  @override
  String get groupInviteSend => 'Enviar invitaciones';

  @override
  String groupInviteDone(String username) {
    return '$username: invitación enviada.';
  }

  @override
  String groupInviteMember(String username) {
    return '$username ya es miembro.';
  }

  @override
  String groupInviteUnknown(String username) {
    return 'No se encontró $username.';
  }

  @override
  String get groupInvitedList => 'Aún no se han unido';

  @override
  String get groupWithdraw => 'Retirar';

  @override
  String get groupRoleOwner => 'Propietario';

  @override
  String get groupRoleAdmin => 'Administrador';

  @override
  String get groupRoleModerator => 'Moderador';

  @override
  String get groupRoleMember => 'Miembro';

  @override
  String groupMakeRole(String role) {
    return 'Cambiar rol a: $role';
  }

  @override
  String groupHandOverTitle(String name) {
    return '¿Hacer propietario a $name?';
  }

  @override
  String get groupHandOverBody =>
      'Pasarás a ser administrador y no podrás deshacerlo por tu cuenta.';

  @override
  String get groupRemoveMember => 'Quitar del grupo';

  @override
  String groupRemoveMemberTitle(String name) {
    return '¿Quitar a $name?';
  }

  @override
  String get groupRemoveMemberBody =>
      'Pierde el acceso a ambas partes y solo puede volver con una invitación. Lo que publicó se queda.';

  @override
  String get search => 'Buscar';

  @override
  String searchHint(String app) {
    return 'Buscar en $app';
  }

  @override
  String get searchClear => 'Borrar';

  @override
  String get searchAll => 'Todo';

  @override
  String get searchPeople => 'Personas';

  @override
  String get searchGroups => 'Grupos';

  @override
  String get searchPosts => 'Publicaciones';

  @override
  String get searchTopics => 'Temas';

  @override
  String get searchMyTopics => 'Temas en mis grupos';

  @override
  String get searchSeeAll => 'Ver todo';

  @override
  String get searchMore => 'Mostrar más';

  @override
  String get searchRecent => 'Recientes';

  @override
  String searchForget(String text) {
    return 'Quitar $text';
  }

  @override
  String get searchQuick => 'Encontrar rápido';

  @override
  String get searchAddFriend => 'Agregar';

  @override
  String get searchByName => 'Buscar por nombre o nombre de usuario';

  @override
  String get searchFindGroup => 'Buscar un grupo';

  @override
  String get searchFindGroupHint => 'Grupos públicos del campus';

  @override
  String get searchAsked => 'Solicitado';

  @override
  String get searchAnswer => 'Responder';

  @override
  String get searchHiddenNote =>
      'No se muestran las personas que eligieron no aparecer en la búsqueda.';

  @override
  String get searchNothing => 'Sin resultados';

  @override
  String get searchNothingHint =>
      'Revisa la ortografía o prueba una palabra más corta. Los grupos privados, los mensajes privados y los nombres anónimos nunca aparecen aquí.';

  @override
  String get searchTooShort => 'Escribe al menos dos letras.';

  @override
  String get findableTitle => 'Mostrarme en la búsqueda';

  @override
  String get findableHint =>
      'Otros estudiantes pueden encontrarte por nombre o nombre de usuario. En cualquier caso, tus publicaciones se pueden encontrar por sus palabras.';

  @override
  String get pickPeople => 'Elegir personas';

  @override
  String pickPeopleDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Elegir $count personas',
      one: 'Elegir 1 persona',
      zero: 'Elegir',
    );
    return '$_temp0';
  }
}
