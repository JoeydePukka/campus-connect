// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String get tagline => 'Une plateforme. Tous les campus.';

  @override
  String get welcomeHeadline => 'Votre campus. Vos amis. Votre espace.';

  @override
  String get navHome => 'Accueil';

  @override
  String get navAnonymous => 'Anonyme';

  @override
  String get navMessages => 'Messages';

  @override
  String get navProfile => 'Profil';

  @override
  String get navSettings => 'Paramètres';

  @override
  String get devBanner =>
      'Données de développement. Rien ici n’est réel ni enregistré.';

  @override
  String get notConfiguredTitle => 'Serveur non configuré';

  @override
  String get notConfiguredBody =>
      'Cette version n’est reliée à aucun serveur. Consultez le README pour la configuration.';

  @override
  String get chooseLanguage => 'Choisissez votre langue';

  @override
  String get chooseLanguageHint =>
      'Cela change l’interface de l’application. Vous pouvez écrire dans n’importe quelle langue.';

  @override
  String get continueLabel => 'Continuer';

  @override
  String get signIn => 'Se connecter';

  @override
  String get signUp => 'Créer un compte';

  @override
  String get signOut => 'Se déconnecter';

  @override
  String get haveAccount => 'J’ai déjà un compte';

  @override
  String get needAccount => 'Je suis nouveau ici';

  @override
  String get email => 'E-mail';

  @override
  String get password => 'Mot de passe';

  @override
  String get displayName => 'Nom affiché';

  @override
  String get invalidEmail => 'Saisissez une adresse e-mail valide.';

  @override
  String get passwordTooShort => 'Utilisez au moins 8 caractères.';

  @override
  String get fieldRequired => 'Ce champ est obligatoire.';

  @override
  String get forgotPassword => 'Mot de passe oublié ?';

  @override
  String get forgotPasswordHelp =>
      'Saisissez votre e-mail. Nous vous enverrons un lien pour choisir un nouveau mot de passe.';

  @override
  String get sendResetLink => 'Envoyer le lien';

  @override
  String get resetLinkSent =>
      'Si cette adresse a un compte, un lien vient d’être envoyé. Vérifiez aussi les spams. Si le lien ne s’ouvre pas, signalez d’abord l’e-mail comme non-spam.';

  @override
  String get backToSignIn => 'Retour à la connexion';

  @override
  String get newPasswordTitle => 'Choisissez un nouveau mot de passe';

  @override
  String get newPassword => 'Nouveau mot de passe';

  @override
  String get repeatPassword => 'Répétez le nouveau mot de passe';

  @override
  String get passwordsDiffer => 'Les mots de passe ne correspondent pas.';

  @override
  String get savePassword => 'Enregistrer';

  @override
  String get samePassword =>
      'Choisissez un mot de passe différent de l’ancien.';

  @override
  String get linkExpired =>
      'Ce lien ne fonctionne plus. Connectez-vous ou demandez un nouveau lien de mot de passe.';

  @override
  String get confirmEmail =>
      'Consultez vos e-mails pour confirmer votre compte, puis connectez-vous.';

  @override
  String get checkEmailTitle => 'Consultez vos e-mails';

  @override
  String get checkEmailBody =>
      'Nous avons envoyé un code à l’adresse ci-dessous. Saisissez-le ici pour confirmer votre compte.';

  @override
  String get checkEmailSpam =>
      'Introuvable ? Regardez dans les spams ou courriers indésirables. Cela peut prendre quelques minutes.';

  @override
  String get checkEmailAgain => 'Renvoyer l’e-mail';

  @override
  String get checkEmailSent =>
      'E-mail renvoyé. Seul le code le plus récent fonctionne.';

  @override
  String get checkEmailCode => 'Code reçu par e-mail';

  @override
  String get checkEmailConfirm => 'Confirmer';

  @override
  String get codeWrong =>
      'Ce code est incorrect ou trop ancien. Vérifiez-le ou demandez-en un nouveau.';

  @override
  String get checkEmailDone => 'Plus tard';

  @override
  String get unofficialNotice =>
      'Un projet de la communauté étudiante. Ce n’est pas un service officiel de l’Université de Shaoxing.';

  @override
  String get composerHint => 'Que se passe-t-il sur le campus ?';

  @override
  String get newPost => 'Nouvelle publication';

  @override
  String get publish => 'Publier';

  @override
  String get emptyFeed => 'Aucune publication. Lancez la conversation.';

  @override
  String get commentsTitle => 'Commentaires';

  @override
  String get commentHint => 'Écrire un commentaire';

  @override
  String replyingTo(String name) {
    return 'Réponse à $name';
  }

  @override
  String get reply => 'Répondre';

  @override
  String get send => 'Envoyer';

  @override
  String get cancel => 'Annuler';

  @override
  String get emptyComments => 'Aucun commentaire.';

  @override
  String commentCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString commentaires',
      one: '$countString commentaire',
      zero: 'Aucun commentaire',
    );
    return '$_temp0';
  }

  @override
  String get upvote => 'Voter pour';

  @override
  String get downvote => 'Voter contre';

  @override
  String get anonymousTitle => 'Discussions anonymes';

  @override
  String get anonymousHint => 'Lancer une discussion anonyme';

  @override
  String get newDiscussion => 'Nouvelle discussion';

  @override
  String get anonymousNotice =>
      'Les autres étudiants ne voient qu’un alias, différent dans chaque discussion. Les modérateurs autorisés peuvent toujours agir en cas d’abus. Touchez un pseudo pour demander une discussion privée.';

  @override
  String get emptyAnonymous => 'Aucune discussion.';

  @override
  String get originalPoster => 'Auteur';

  @override
  String get you => 'Vous';

  @override
  String get messagesTitle => 'Messages';

  @override
  String get messageHint => 'Écrire un message';

  @override
  String get emptyConversations => 'Aucune conversation.';

  @override
  String get emptyMessages => 'Dites bonjour.';

  @override
  String get selectConversation => 'Sélectionnez une conversation';

  @override
  String conversationRequest(String name) {
    return '$name souhaite discuter avec vous.';
  }

  @override
  String requestPending(String name) {
    return 'En attente de l’acceptation de $name.';
  }

  @override
  String get accept => 'Accepter';

  @override
  String get messageAuthor => 'Envoyer un message';

  @override
  String get friendsTitle => 'Amis proches';

  @override
  String get friendsIncoming => 'Demandes reçues';

  @override
  String get friendsOutgoing => 'Demandes envoyées';

  @override
  String get friendsAccepted => 'Mes amis proches';

  @override
  String get friendsEmpty =>
      'Aucun ami proche ni demande. Touchez le nom d’un étudiant sur une publication pour envoyer une demande.';

  @override
  String get addFriend => 'Ajouter en ami proche';

  @override
  String friendRequestSent(String name) {
    return 'Demande d’ami proche envoyée à $name.';
  }

  @override
  String friendRequestFrom(String name) {
    return '$name souhaite devenir votre ami proche.';
  }

  @override
  String get decline => 'Refuser';

  @override
  String get cancelRequest => 'Annuler la demande';

  @override
  String get notificationsTitle => 'Notifications';

  @override
  String get notificationsEmpty => 'Rien de nouveau pour l’instant.';

  @override
  String notifyComment(String name) {
    return '$name a commenté votre publication.';
  }

  @override
  String notifyReply(String name) {
    return '$name a répondu à votre commentaire.';
  }

  @override
  String notifyLike(String name) {
    return '$name a voté pour votre publication.';
  }

  @override
  String notifyFriendAccepted(String name) {
    return '$name est maintenant votre ami proche.';
  }

  @override
  String notifyChatAccepted(String name) {
    return '$name a accepté votre demande de discussion.';
  }

  @override
  String notifyMessage(String name) {
    return '$name vous a envoyé un message.';
  }

  @override
  String get profileTitle => 'Profil';

  @override
  String get bio => 'À propos de moi';

  @override
  String get bioEmpty => 'Rien ici pour l’instant.';

  @override
  String get editBio => 'Modifier la bio';

  @override
  String get save => 'Enregistrer';

  @override
  String get settingsTitle => 'Paramètres';

  @override
  String get language => 'Langue';

  @override
  String get appearance => 'Apparence';

  @override
  String get themeDark => 'Sombre';

  @override
  String get themeLight => 'Clair';

  @override
  String get translationPrivacyTitle => 'À propos de la traduction';

  @override
  String get translationPrivacyBody =>
      'Un contenu n’est traduit que lorsque quelqu’un appuie sur Traduire. Le texte est alors envoyé de notre serveur au service de traduction. Les messages privés ne sont envoyés qu’à un service de traduction que nous gérons nous-mêmes.';

  @override
  String get translate => 'Traduire';

  @override
  String translateTo(String language) {
    return 'Traduire en $language';
  }

  @override
  String get translationPrivacyOnDevice =>
      'Un contenu n’est traduit que lorsque vous appuyez sur Traduire. La traduction se fait sur votre appareil : le texte n’est envoyé à aucun service de traduction. La première fois que vous utilisez une langue, 25 à 75 Mo de fichiers sont téléchargés et conservés dans votre navigateur. Utilisez le Wi‑Fi si possible.';

  @override
  String get translatingOnDevice =>
      'Traduction en cours… La première fois est plus longue, le temps de télécharger les fichiers de langue.';

  @override
  String get translating => 'Traduction en cours…';

  @override
  String translatedFrom(String language) {
    return 'Traduit : $language';
  }

  @override
  String get translatedLabel => 'Traduit';

  @override
  String get originalLabel => 'Original';

  @override
  String get showOriginal => 'Voir l’original';

  @override
  String get seeTranslation => 'Voir la traduction';

  @override
  String alreadyInLanguage(String language) {
    return 'Déjà en $language.';
  }

  @override
  String get langEn => 'anglais';

  @override
  String get langFr => 'français';

  @override
  String get langAr => 'arabe';

  @override
  String get langZh => 'chinois';

  @override
  String get langEs => 'espagnol';

  @override
  String get langPt => 'portugais';

  @override
  String get retry => 'Réessayer';

  @override
  String get more => 'Plus d’options';

  @override
  String get report => 'Signaler';

  @override
  String get reportTitle => 'Pourquoi signalez-vous ce contenu ?';

  @override
  String get reasonHarassment => 'Harcèlement ou menaces';

  @override
  String get reasonPrivacy => 'Divulgation d’informations privées';

  @override
  String get reasonSexual => 'Contenu sexuel ou intime';

  @override
  String get reasonSpam => 'Spam ou arnaque';

  @override
  String get reasonOther => 'Autre chose';

  @override
  String get reportSent => 'Signalement envoyé. Merci.';

  @override
  String block(String name) {
    return 'Bloquer $name';
  }

  @override
  String blocked(String name) {
    return '$name est bloqué.';
  }

  @override
  String get errorNetwork => 'Serveur injoignable. Vérifiez votre connexion.';

  @override
  String get errorCredentials => 'E-mail ou mot de passe incorrect.';

  @override
  String get errorPermission => 'Vous n’avez pas accès à ce contenu.';

  @override
  String get errorRateLimited => 'Trop de demandes. Réessayez plus tard.';

  @override
  String get errorTranslation =>
      'La traduction n’est pas disponible pour le moment.';

  @override
  String get errorTooLong => 'Ce texte est trop long.';

  @override
  String get errorUnknown => 'Un problème est survenu.';

  @override
  String get profileShortcuts => 'Raccourcis';

  @override
  String get activityTitle => 'Mon activité';

  @override
  String get activityPosts => 'Mes publications';

  @override
  String get activityPostsEmpty => 'Vous n’avez encore rien publié.';

  @override
  String get activityComments => 'Mes commentaires et réponses';

  @override
  String get activityCommentsEmpty => 'Vous n’avez encore rien commenté.';

  @override
  String activityOnPost(String post) {
    return 'Sur : $post';
  }

  @override
  String get activityContextUnavailable =>
      'une publication que vous ne pouvez plus voir';

  @override
  String get activityAnonymous => 'Mon activité anonyme';

  @override
  String get activityAnonymousPrivate =>
      'Privé : vous seul voyez cette liste. Elle n’apparaît jamais sur votre profil ni chez les autres étudiants.';

  @override
  String get activityAnonymousEmpty =>
      'Vous n’avez encore participé à aucune discussion anonyme.';

  @override
  String get activityAnonymousThread => 'Discussion que vous avez lancée';

  @override
  String get activityAnonymousComment => 'Votre commentaire anonyme';

  @override
  String activityInDiscussion(String thread) {
    return 'Dans : $thread';
  }

  @override
  String voteScore(String score) {
    return 'Score : $score';
  }

  @override
  String get notFound => 'Page introuvable';

  @override
  String get askToChat => 'Demander à discuter';

  @override
  String aliasSheetInfo(String alias) {
    return 'Vous restez tous les deux anonymes. $alias ne verra que votre pseudo dans cette discussion, pas votre nom.';
  }

  @override
  String get aliasIsYou => 'C’est vous.';

  @override
  String get openChat => 'Ouvrir la discussion';

  @override
  String aliasRequestSent(String alias) {
    return 'Demande envoyée à $alias.';
  }

  @override
  String youAreAlias(String alias) {
    return 'Vous êtes $alias';
  }

  @override
  String closeFriendExplain(String alias) {
    return 'Si $alias accepte, vous verrez chacun le vrai nom et le profil de l’autre, et serez informés de vos nouvelles publications. Les noms ne pourront plus être masqués.';
  }

  @override
  String closeFriendAsked(String alias) {
    return 'Vous avez proposé à $alias de devenir amis proches.';
  }

  @override
  String closeFriendRequest(String alias) {
    return '$alias souhaite devenir votre ami proche.';
  }

  @override
  String get notNow => 'Pas maintenant';

  @override
  String aliasRevealed(String alias, String name) {
    return '$alias est $name';
  }

  @override
  String get endChat => 'Terminer la discussion';

  @override
  String endChatExplain(String alias) {
    return 'Cette discussion disparaît pour vous, et $alias ne pourra plus vous écrire depuis ce sujet.';
  }

  @override
  String get chatEnded => 'Cette discussion est terminée.';

  @override
  String get alreadyFriends => 'Vous êtes amis proches.';

  @override
  String notifyFriendPost(String name) {
    return '$name a publié un nouveau message.';
  }

  @override
  String get pushTitle => 'Notifications quand l\'application est fermée';

  @override
  String get pushOn =>
      'Cet appareil affiche une alerte quand il y a du nouveau. Elle ne montre jamais de noms ni de messages.';

  @override
  String get pushOff =>
      'Recevez une alerte sur cet appareil quand quelqu\'un vous écrit, même si Campus Connect est fermé. Elle ne montre jamais de noms ni de messages.';

  @override
  String get pushInstall =>
      'Sur iPhone et iPad : ouvrez ce site dans Safari, touchez Partager, puis Sur l\'écran d\'accueil. Ouvrez Campus Connect depuis cet écran et revenez sur cette page.';

  @override
  String get pushBlocked =>
      'Votre navigateur bloque les notifications de ce site. Autorisez-les dans ses réglages.';

  @override
  String get pushUnsupported =>
      'Ce navigateur ne peut pas afficher de notifications quand l\'application est fermée.';

  @override
  String get pushTurnOn => 'Activer';

  @override
  String get pushTurnOff => 'Désactiver';

  @override
  String get errorPushUnavailable =>
      'Impossible d\'activer les notifications. Le service de notification du navigateur est peut-être bloqué sur ce réseau. En Chine continentale, Chrome a généralement besoin d\'un VPN ; Firefox peut fonctionner sans.';

  @override
  String get copyText => 'Copier le texte';

  @override
  String get textCopied => 'Texte copié.';

  @override
  String get errorGone => 'Ce contenu n\'est plus disponible.';

  @override
  String addPhotos(int count) {
    return 'Ajouter des photos ($count max.)';
  }

  @override
  String get choosePhotos => 'Choisir des photos';

  @override
  String get takePhoto => 'Prendre une photo';

  @override
  String get removePhoto => 'Retirer la photo';

  @override
  String get photoUploading => 'Envoi de la photo';

  @override
  String get photo => 'Photo';

  @override
  String photoNumber(int number, int total) {
    return 'Photo $number sur $total';
  }

  @override
  String get photoNotice =>
      'La position et les données de l’appareil sont retirées des photos.';

  @override
  String get photoNoticeAnonymous =>
      'La position et les données de l’appareil sont retirées, mais ce que montre la photo peut encore révéler qui vous êtes.';

  @override
  String get errorPhotoUnreadable =>
      'Une photo n’a pas pu être ouverte. Essayez un fichier JPEG ou PNG.';

  @override
  String get typing => 'En train d’écrire…';

  @override
  String get chatTheme => 'Thème de la discussion';

  @override
  String get chatThemeInfo => 'Vous seul(e) le voyez.';

  @override
  String get chatThemeCampus => 'Campus';

  @override
  String get chatThemeOcean => 'Océan';

  @override
  String get chatThemeForest => 'Forêt';

  @override
  String get chatThemeSunset => 'Coucher de soleil';

  @override
  String get chatThemeCandy => 'Bonbon';

  @override
  String get chatThemeLemon => 'Citron';

  @override
  String get chatThemeLagoon => 'Lagon';

  @override
  String get chatThemeNight => 'Nuit';

  @override
  String get voiceMessage => 'Message vocal';

  @override
  String get voiceRecord => 'Enregistrer un message vocal';

  @override
  String get voiceRecording => 'Enregistrement…';

  @override
  String get voiceStop => 'Arrêter l’enregistrement';

  @override
  String get voiceDelete => 'Supprimer l’enregistrement';

  @override
  String get voicePlay => 'Écouter';

  @override
  String get voicePause => 'Pause';

  @override
  String get voiceNoticeAnonymous => 'Votre voix peut révéler qui vous êtes.';

  @override
  String get errorMicrophone =>
      'Campus Connect ne peut pas utiliser le micro. Autorisez-le dans les réglages du navigateur, puis réessayez.';

  @override
  String get errorVoiceEmpty => 'Rien n’a été enregistré. Réessayez.';

  @override
  String get errorVoiceGone =>
      'Cet enregistrement n’est plus disponible. Envoyez-le de nouveau.';

  @override
  String get errorVoiceUnplayable =>
      'Ce message vocal ne peut pas être lu ici.';

  @override
  String get errorVoiceFull =>
      'Plus de place pour des messages vocaux pour le moment. Vous pouvez toujours envoyer du texte.';

  @override
  String get errorPhotoFull =>
      'Plus de place pour des photos pour le moment. Vous pouvez toujours publier du texte.';

  @override
  String get errorPhotoGone =>
      'Une photo n’est plus disponible. Retirez-la et ajoutez-la de nouveau.';

  @override
  String get newestMessages => 'Messages les plus récents';

  @override
  String get earlierMessage => 'Message précédent';

  @override
  String get edit => 'Modifier';

  @override
  String get delete => 'Supprimer';

  @override
  String get edited => 'Modifié';

  @override
  String get editWindow =>
      'Vous pouvez modifier pendant 5 minutes après la publication.';

  @override
  String get deletePostTitle => 'Supprimer cette publication ?';

  @override
  String get deletePostScope =>
      'Tous ses commentaires et réponses seront aussi supprimés. Cette action est irréversible.';

  @override
  String get deleteThreadTitle => 'Supprimer cette discussion ?';

  @override
  String get deleteThreadScope =>
      'Tous ses commentaires et réponses seront aussi supprimés. Les discussions privées commencées ici sont conservées. Cette action est irréversible.';

  @override
  String get deleteCommentTitle => 'Supprimer ce commentaire ?';

  @override
  String get deleteCommentScope =>
      'Les réponses des autres restent, sous une mention indiquant que le commentaire a été supprimé. Cette action est irréversible.';

  @override
  String get deletedComment => 'Ce commentaire a été supprimé.';

  @override
  String get discussionDeleted => 'La discussion a été supprimée.';

  @override
  String get errorEditExpired => 'Les 5 minutes pour modifier sont écoulées.';

  @override
  String get errorEditConflict =>
      'Ce texte a été modifié sur un autre appareil. Fermez cette fenêtre pour voir la dernière version.';

  @override
  String get errorUnderReview =>
      'Suppression impossible pour l’instant : ce contenu ou une réponse a été signalé. Vous pourrez le supprimer une fois le signalement examiné.';

  @override
  String get updateReady => 'Une nouvelle version est prête.';

  @override
  String get updateNow => 'Mettre à jour';

  @override
  String get dayToday => 'Aujourd’hui';

  @override
  String get dayYesterday => 'Hier';

  @override
  String notifyMention(String name) {
    return '$name vous a mentionné dans une discussion anonyme.';
  }

  @override
  String get errorTooManyMentions =>
      'Vous pouvez mentionner 5 personnes au maximum par commentaire.';

  @override
  String mentionUnknown(String names) {
    return '$names : personne ici ne porte ce nom, donc personne ne sera prévenu.';
  }

  @override
  String get mentionSuggestions => 'Personnes que vous pouvez mentionner';

  @override
  String get stickers => 'Stickers';

  @override
  String get sticker => 'Sticker';

  @override
  String get stickersPack => 'Campus';

  @override
  String get stickersMine => 'Mes stickers';

  @override
  String get stickersEdit => 'Modifier';

  @override
  String get stickersDone => 'Terminé';

  @override
  String get stickersEmpty =>
      'Transformez vos images en stickers. Vous seul pouvez voir cette collection.';

  @override
  String get stickersEmptyHere =>
      'Vous n’avez pas encore de stickers à vous. Vous pouvez en ajouter sur le site web.';

  @override
  String get stickerAdd => 'Ajouter un sticker';

  @override
  String get stickerAdding => 'Ajout du sticker';

  @override
  String get stickerAddTitle => 'Ajouter ce sticker ?';

  @override
  String get stickerAddNote =>
      'Vous seul voyez votre collection. Les autres voient un sticker quand vous l’envoyez. Les images animées deviennent fixes.';

  @override
  String get stickerRemove => 'Retirer le sticker';

  @override
  String get stickerRemoveTitle => 'Retirer ce sticker ?';

  @override
  String get stickerRemoveNote =>
      'Il disparaît de votre collection. Les commentaires qui le montrent déjà le gardent.';

  @override
  String get stickerTakeOff => 'Ne pas envoyer ce sticker';

  @override
  String get stickerNoticeAnonymous =>
      'Si quelqu’un a déjà vu ce sticker venant de vous, il peut deviner qui vous êtes.';

  @override
  String get errorStickersFull =>
      'Votre collection est pleine. Retirez un sticker pour en ajouter un autre.';

  @override
  String get errorStickerGone =>
      'Ce sticker n’est plus dans votre collection. Choisissez-en un autre.';

  @override
  String get stickerHello => 'Bonjour';

  @override
  String get stickerThanks => 'Merci';

  @override
  String get stickerHaha => 'Mort de rire';

  @override
  String get stickerLove => 'Sous le charme';

  @override
  String get stickerCry => 'En pleurs';

  @override
  String get stickerWow => 'Surprise';

  @override
  String get stickerCheer => 'Bravo';

  @override
  String get stickerShy => 'Timide';

  @override
  String get stickerSleepy => 'Endormi';

  @override
  String get stickerStudy => 'En pleine étude';

  @override
  String get stickerNoodles => 'Mange des nouilles';

  @override
  String get stickerTea => 'Thé aux perles';

  @override
  String get username => 'Nom d’utilisateur';

  @override
  String get usernameHelp =>
      '3 à 20 caractères : a–z, 0–9 et _. Commence par une lettre. Vous ne pourrez pas le changer.';

  @override
  String get usernameAvailable => 'Ce nom d’utilisateur est disponible.';

  @override
  String get usernameTaken =>
      'Ce nom d’utilisateur est déjà pris. Essayez-en un autre.';

  @override
  String get usernameNotAllowed =>
      'Ce nom d’utilisateur n’est pas autorisé. Essayez-en un autre.';

  @override
  String get usernameChecking => 'Vérification…';

  @override
  String get usernameUnchecked =>
      'Vérification impossible pour l’instant. Elle sera refaite quand vous continuerez.';

  @override
  String get chooseUsername => 'Choisissez votre nom d’utilisateur';

  @override
  String get chooseUsernameHelp =>
      'Il s’affiche sous votre nom, comme @nom, pour qu’on ne vous confonde pas avec une personne du même nom. Vous le choisissez une seule fois.';

  @override
  String get editProfile => 'Modifier le profil';

  @override
  String get avatarChoose => 'Choisir une photo';

  @override
  String get avatarRemove => 'Supprimer la photo';

  @override
  String get avatar => 'Photo de profil';

  @override
  String get avatarNotice =>
      'Les étudiants de votre campus peuvent voir votre photo. Elle n’apparaît jamais dans les discussions anonymes.';

  @override
  String get usernameLocked => 'Votre nom d’utilisateur est définitif.';

  @override
  String get avatarNotSaved =>
      'Votre nom a été enregistré, mais pas la photo. Réessayez.';

  @override
  String get adminTitle => 'Administration';

  @override
  String get adminOverview => 'Vue d’ensemble';

  @override
  String get adminUsers => 'Comptes';

  @override
  String get adminSignIns => 'Connexions';

  @override
  String get adminOnline => 'Utilisateurs actifs';

  @override
  String get adminNow => 'En ce moment';

  @override
  String get adminRecent => 'Au cours des 15 dernières minutes';

  @override
  String get adminRefresh => 'Actualiser';

  @override
  String get adminTotal => 'Comptes inscrits';

  @override
  String get adminNew => 'Nouveaux comptes';

  @override
  String get adminSignedIn => 'Comptes qui se sont connectés';

  @override
  String adminPeriod(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days derniers jours',
    );
    return '$_temp0';
  }

  @override
  String get adminSearch => 'Rechercher par e-mail ou nom d’utilisateur';

  @override
  String get adminCreated => 'Création';

  @override
  String get adminLastSignIn => 'Dernière connexion';

  @override
  String get adminReverse => 'Inverser l’ordre';

  @override
  String get adminUnknown => 'Non disponible';

  @override
  String get adminNone => 'Aucun résultat';

  @override
  String adminRange(String from, String to, String total) {
    return '$from–$to sur $total';
  }

  @override
  String get adminPrevious => 'Page précédente';

  @override
  String get adminNext => 'Page suivante';

  @override
  String get adminHourNote => 'Les heures sont arrondies à l’heure inférieure.';

  @override
  String adminSince(String time) {
    return 'Liste complète depuis le $time. Conservée 90 jours.';
  }

  @override
  String get adminEarlier => 'Plus ancien, liste incomplète';

  @override
  String get adminSucceeded => 'Connexion réussie';

  @override
  String get interests => 'Centres d’intérêt';

  @override
  String get editInterests => 'Choisir mes centres d’intérêt';

  @override
  String get interestsEmpty =>
      'Choisissez ce que vous aimez, pour trouver des points communs avec vos amis.';

  @override
  String interestsHint(int max) {
    return 'Choisissez-en jusqu’à $max.';
  }

  @override
  String interestsChosen(int count, int max) {
    return '$count sur $max choisis';
  }

  @override
  String get interestFootball => 'Football';

  @override
  String get interestBasketball => 'Basket-ball';

  @override
  String get interestBadminton => 'Badminton';

  @override
  String get interestRunning => 'Course à pied';

  @override
  String get interestFitness => 'Fitness';

  @override
  String get interestSwimming => 'Natation';

  @override
  String get interestHiking => 'Randonnée';

  @override
  String get interestTravel => 'Voyages';

  @override
  String get interestMusic => 'Musique';

  @override
  String get interestSinging => 'Chant';

  @override
  String get interestDancing => 'Danse';

  @override
  String get interestMovies => 'Cinéma';

  @override
  String get interestAnime => 'Anime';

  @override
  String get interestGaming => 'Jeux vidéo';

  @override
  String get interestBoardGames => 'Jeux de société';

  @override
  String get interestReading => 'Lecture';

  @override
  String get interestWriting => 'Écriture';

  @override
  String get interestPhotography => 'Photographie';

  @override
  String get interestArt => 'Art';

  @override
  String get interestCooking => 'Cuisine';

  @override
  String get interestCoffee => 'Café';

  @override
  String get interestLanguages => 'Langues';

  @override
  String get interestTechnology => 'Technologie';

  @override
  String get interestVolunteering => 'Bénévolat';

  @override
  String get messageSent => 'Envoyé';

  @override
  String get messageDelivered => 'Distribué';

  @override
  String get messageRead => 'Lu';

  @override
  String unreadMessages(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count messages non lus',
      one: '$count message non lu',
    );
    return '$_temp0';
  }

  @override
  String get groupCreate => 'Créer un groupe';

  @override
  String get groupEdit => 'Modifier le groupe';

  @override
  String notifyGroupInvite(String name, String group) {
    return '$name vous a invité dans le groupe $group.';
  }

  @override
  String notifyGroupComment(String name, String group) {
    return '$name a commenté votre publication dans $group.';
  }

  @override
  String notifyGroupReply(String name, String group) {
    return '$name a répondu à votre commentaire dans $group.';
  }

  @override
  String get groupInvitations => 'Invitations';

  @override
  String groupInvitedBy(String username) {
    return 'Invitation de $username';
  }

  @override
  String get groupsDiscover => 'Découvrir des groupes';

  @override
  String get groupsSearch => 'Rechercher un groupe public';

  @override
  String get groupsDiscoverEmpty => 'Aucun autre groupe public trouvé.';

  @override
  String get groupName => 'Nom du groupe';

  @override
  String get groupDescription => 'De quoi s’agit-il ? (facultatif)';

  @override
  String get groupPublic => 'Public';

  @override
  String get groupPublicHint =>
      'Tout le monde sur Campus Connect peut le trouver et le rejoindre.';

  @override
  String get groupRestricted => 'Sur invitation';

  @override
  String get groupRestrictedHint =>
      'Seules les personnes invitées peuvent le voir et le rejoindre. Ce choix est définitif.';

  @override
  String get groupRestrictedNeedsPermission =>
      'Seuls les comptes autorisés par Campus Connect peuvent créer ces groupes.';

  @override
  String get groupMembers => 'Membres';

  @override
  String groupMemberCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count membres',
      one: '1 membre',
    );
    return '$_temp0';
  }

  @override
  String get groupJoin => 'Rejoindre le groupe';

  @override
  String get groupJoinExplained =>
      'Les membres peuvent écrire avec leur nom d’utilisateur côté Officiel, ou sous un nom qui change chaque jour côté Anonyme. Vous voyez les messages envoyés après votre arrivée, et tous les sujets. Les autres membres voient que vous avez rejoint le groupe.';

  @override
  String get groupLeave => 'Quitter le groupe';

  @override
  String groupLeaveTitle(String group) {
    return 'Quitter $group ?';
  }

  @override
  String get groupLeaveBody =>
      'Vos publications restent dans le groupe. Si vous êtes propriétaire, un autre membre le devient. Si vous êtes le dernier membre, le groupe est supprimé.';

  @override
  String get groupDelete => 'Supprimer le groupe';

  @override
  String groupDeleteTitle(String group) {
    return 'Supprimer $group ?';
  }

  @override
  String get groupDeleteBody =>
      'Tous les messages, sujets et commentaires des deux côtés sont supprimés pour tout le monde. C’est irréversible.';

  @override
  String get groupOfficial => 'Officiel';

  @override
  String get groupOfficialNotice =>
      'Votre nom et votre nom d’utilisateur apparaissent sur tout ce que vous publiez ici.';

  @override
  String get groupAnonymousNotice =>
      'Ici, les noms changent chaque jour à minuit, heure de Chine. Les anciens messages et commentaires gardent le nom du jour où ils ont été écrits. Les membres et les admins du groupe ne voient pas qui écrit, mais votre style, les détails que vous donnez ou un petit groupe peuvent vous trahir.';

  @override
  String groupAliasToday(String alias) {
    return 'Aujourd’hui, vous êtes $alias pour tout ce que vous écrivez ici.';
  }

  @override
  String get groupAliasLater =>
      'Vous recevez un nom pour la journée quand vous écrivez.';

  @override
  String get groupPostAnonymous => 'Nouveau sujet anonyme';

  @override
  String groupHintOfficial(String username) {
    return 'Publier en tant que $username';
  }

  @override
  String get groupHintAnonymous => 'Écrire sans montrer votre nom';

  @override
  String get groupCommentAnonymous => 'Commenter anonymement';

  @override
  String get groupOlder => 'Afficher les sujets plus anciens';

  @override
  String get groupRemoveScope => 'Il disparaît pour tout le groupe.';

  @override
  String get groupInvite => 'Inviter des étudiants';

  @override
  String get groupInviteHint =>
      'Noms d’utilisateur, séparés par des espaces ou des virgules. Seuls les comptes invités peuvent utiliser l’invitation.';

  @override
  String get groupInviteSend => 'Envoyer les invitations';

  @override
  String groupInviteDone(String username) {
    return '$username : invitation envoyée.';
  }

  @override
  String groupInviteMember(String username) {
    return '$username est déjà membre.';
  }

  @override
  String groupInviteUnknown(String username) {
    return '$username est introuvable.';
  }

  @override
  String get groupInvitedList => 'N’ont pas encore rejoint';

  @override
  String get groupWithdraw => 'Retirer';

  @override
  String get groupRoleOwner => 'Propriétaire';

  @override
  String get groupRoleAdmin => 'Admin';

  @override
  String get groupRoleModerator => 'Modérateur';

  @override
  String get groupRoleMember => 'Membre';

  @override
  String groupMakeRole(String role) {
    return 'Nouveau rôle : $role';
  }

  @override
  String groupHandOverTitle(String name) {
    return 'Nommer $name propriétaire ?';
  }

  @override
  String get groupHandOverBody =>
      'Vous devenez admin et ne pourrez pas revenir en arrière vous-même.';

  @override
  String get groupRemoveMember => 'Retirer du groupe';

  @override
  String groupRemoveMemberTitle(String name) {
    return 'Retirer $name ?';
  }

  @override
  String get groupRemoveMemberBody =>
      'Cette personne perd l’accès aux deux côtés et ne peut revenir que sur invitation. Ses publications restent.';

  @override
  String get groupsFind => 'Trouver un groupe';

  @override
  String get groupInfo => 'Infos du groupe';

  @override
  String get groupTopics => 'Sujets';

  @override
  String get groupTopic => 'Sujet';

  @override
  String get groupNewTopic => 'Nouveau sujet';

  @override
  String get groupTopicsHint =>
      'Un thème par sujet, pour qu’il ne se perde pas dans la discussion. Tout le groupe voit tous les sujets.';

  @override
  String get groupTopicsEmpty => 'Aucun sujet pour le moment.';

  @override
  String get groupWrite => 'Écrire au groupe';

  @override
  String groupWritingAs(String name) {
    return 'Vous écrivez en tant que $name';
  }

  @override
  String groupWritingHidden(String alias) {
    return 'Vous écrivez en tant que $alias. Votre nom est masqué.';
  }

  @override
  String get groupChatNotice =>
      'Vous recevez un nouveau nom chaque jour à minuit, heure de Chine. Les admins du groupe peuvent supprimer des messages, mais ne voient pas qui les a écrits.';

  @override
  String get groupWarningTitle => 'Avant d’écrire anonymement';

  @override
  String get groupWarningBody =>
      'Ici, l’application masque votre nom et votre compte, aussi pour les admins du groupe. On peut quand même vous reconnaître à votre façon d’écrire, à ce que vous racontez, à l’heure, à ce que montre une photo ou parce que le groupe est petit. Campus Connect peut toujours retrouver le compte, par exemple après un signalement grave.';

  @override
  String get groupWarningOk => 'J’ai compris';

  @override
  String get groupMute => 'Désactiver les notifications';

  @override
  String get groupMuteHint =>
      'Aucune notification de la discussion. Les invitations et les réponses à vos sujets arrivent toujours.';

  @override
  String get groupMuted => 'Notifications désactivées';

  @override
  String get groupOlderMessages => 'Afficher les messages plus anciens';

  @override
  String get deleteMessageTitle => 'Supprimer ce message ?';

  @override
  String get groupAnonymousAlways =>
      'Chaque groupe a une discussion anonyme. Elle ne peut pas être désactivée. Les admins peuvent supprimer un message, mais ne voient jamais qui l’a écrit.';

  @override
  String notifyGroupMessage(String group) {
    return 'Nouveaux messages dans $group';
  }

  @override
  String notifyGroupAnonymousMessage(String group) {
    return 'Nouveaux messages anonymes dans $group';
  }

  @override
  String get messagesAdd => 'Créer ou trouver un groupe';
}
