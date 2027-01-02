// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Portuguese (`pt`).
class AppLocalizationsPt extends AppLocalizations {
  AppLocalizationsPt([String locale = 'pt']) : super(locale);

  @override
  String get tagline => 'Uma plataforma. Todos os campi.';

  @override
  String get welcomeHeadline => 'Seu campus. Sua gente. Seu espaço.';

  @override
  String get navHome => 'Início';

  @override
  String get navAnonymous => 'Anônimo';

  @override
  String get navMessages => 'Mensagens';

  @override
  String get navProfile => 'Perfil';

  @override
  String get navSettings => 'Configurações';

  @override
  String get devBanner =>
      'Dados de desenvolvimento. Nada aqui é real nem é salvo.';

  @override
  String get notConfiguredTitle => 'Servidor não configurado';

  @override
  String get notConfiguredBody =>
      'Esta versão não tem conexão com um servidor. Consulte o README para configurá-la.';

  @override
  String get chooseLanguage => 'Escolha seu idioma';

  @override
  String get chooseLanguageHint =>
      'Isto muda a interface do aplicativo. Você pode escrever em qualquer idioma.';

  @override
  String get continueLabel => 'Continuar';

  @override
  String get signIn => 'Entrar';

  @override
  String get signUp => 'Criar conta';

  @override
  String get signOut => 'Sair';

  @override
  String get haveAccount => 'Já tenho uma conta';

  @override
  String get needAccount => 'É minha primeira vez aqui';

  @override
  String get email => 'E-mail';

  @override
  String get password => 'Senha';

  @override
  String get displayName => 'Nome de exibição';

  @override
  String get invalidEmail => 'Informe um e-mail válido.';

  @override
  String get passwordTooShort => 'Use pelo menos 8 caracteres.';

  @override
  String get fieldRequired => 'Este campo é obrigatório.';

  @override
  String get forgotPassword => 'Esqueceu a senha?';

  @override
  String get forgotPasswordHelp =>
      'Digite seu e-mail. Enviaremos um link para você escolher uma nova senha.';

  @override
  String get sendResetLink => 'Enviar link';

  @override
  String get resetLinkSent =>
      'Se este endereço tiver uma conta, o link está a caminho. Verifique também o spam. Se o link não abrir ali, marque primeiro o e-mail como não sendo spam.';

  @override
  String get backToSignIn => 'Voltar para entrar';

  @override
  String get newPasswordTitle => 'Escolha uma nova senha';

  @override
  String get newPassword => 'Nova senha';

  @override
  String get repeatPassword => 'Repita a nova senha';

  @override
  String get passwordsDiffer => 'As senhas não são iguais.';

  @override
  String get savePassword => 'Salvar senha';

  @override
  String get samePassword => 'Escolha uma senha diferente da anterior.';

  @override
  String get linkExpired =>
      'Este link não funciona mais. Entre ou peça um novo link de senha.';

  @override
  String get confirmEmail =>
      'Verifique seu e-mail para confirmar a conta e depois entre.';

  @override
  String get checkEmailTitle => 'Verifique seu e-mail';

  @override
  String get checkEmailBody =>
      'Enviamos um código para o endereço abaixo. Digite-o aqui para confirmar sua conta.';

  @override
  String get checkEmailSpam =>
      'Não encontrou? Procure na pasta de spam ou lixo eletrônico. Pode levar alguns minutos.';

  @override
  String get checkEmailAgain => 'Enviar de novo';

  @override
  String get checkEmailSent =>
      'Enviado de novo. Só o código mais recente funciona.';

  @override
  String get checkEmailCode => 'Código do e-mail';

  @override
  String get checkEmailConfirm => 'Confirmar';

  @override
  String get codeWrong =>
      'Este código está errado ou é antigo demais. Confira ou peça um novo.';

  @override
  String get checkEmailDone => 'Mais tarde';

  @override
  String get unofficialNotice =>
      'Um projeto da comunidade estudantil. Não é um serviço oficial da Universidade de Shaoxing.';

  @override
  String get composerHint => 'O que está acontecendo no campus?';

  @override
  String get newPost => 'Nova publicação';

  @override
  String get publish => 'Publicar';

  @override
  String get emptyFeed => 'Ainda não há publicações. Comece a conversa.';

  @override
  String get commentsTitle => 'Comentários';

  @override
  String get commentHint => 'Escreva um comentário';

  @override
  String replyingTo(String name) {
    return 'Respondendo a $name';
  }

  @override
  String get reply => 'Responder';

  @override
  String get send => 'Enviar';

  @override
  String get cancel => 'Cancelar';

  @override
  String get emptyComments => 'Ainda não há comentários.';

  @override
  String commentCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString comentários',
      one: '$countString comentário',
      zero: 'Sem comentários',
    );
    return '$_temp0';
  }

  @override
  String get upvote => 'Votar a favor';

  @override
  String get downvote => 'Votar contra';

  @override
  String get anonymousTitle => 'Discussões anônimas';

  @override
  String get anonymousHint => 'Inicie uma discussão anônima';

  @override
  String get newDiscussion => 'Nova discussão';

  @override
  String get anonymousNotice =>
      'Os outros estudantes veem apenas um apelido, diferente em cada discussão. Moderadores autorizados ainda podem agir em caso de abuso. Toque em um apelido para pedir uma conversa privada.';

  @override
  String get emptyAnonymous => 'Ainda não há discussões.';

  @override
  String get originalPoster => 'Autor';

  @override
  String get you => 'Você';

  @override
  String get messagesTitle => 'Mensagens';

  @override
  String get messageHint => 'Escreva uma mensagem';

  @override
  String get emptyConversations => 'Ainda não há conversas.';

  @override
  String get emptyMessages => 'Diga olá.';

  @override
  String get selectConversation => 'Selecione uma conversa';

  @override
  String conversationRequest(String name) {
    return '$name quer conversar com você.';
  }

  @override
  String requestPending(String name) {
    return 'Aguardando $name aceitar.';
  }

  @override
  String get accept => 'Aceitar';

  @override
  String get messageAuthor => 'Enviar mensagem';

  @override
  String get friendsTitle => 'Amigos próximos';

  @override
  String get friendsIncoming => 'Solicitações recebidas';

  @override
  String get friendsOutgoing => 'Solicitações enviadas';

  @override
  String get friendsAccepted => 'Meus amigos próximos';

  @override
  String get friendsEmpty =>
      'Ainda não há amigos próximos nem solicitações. Toque no nome de um estudante em uma publicação para enviar uma.';

  @override
  String get addFriend => 'Adicionar como amigo próximo';

  @override
  String friendRequestSent(String name) {
    return 'Solicitação de amigo próximo enviada para $name.';
  }

  @override
  String friendRequestFrom(String name) {
    return '$name quer ser seu amigo próximo.';
  }

  @override
  String get decline => 'Recusar';

  @override
  String get cancelRequest => 'Cancelar solicitação';

  @override
  String get notificationsTitle => 'Notificações';

  @override
  String get notificationsEmpty => 'Nada de novo por enquanto.';

  @override
  String notifyComment(String name) {
    return '$name comentou na sua publicação.';
  }

  @override
  String notifyReply(String name) {
    return '$name respondeu ao seu comentário.';
  }

  @override
  String notifyLike(String name) {
    return '$name votou a favor da sua publicação.';
  }

  @override
  String notifyFriendAccepted(String name) {
    return '$name agora é seu amigo próximo.';
  }

  @override
  String notifyChatAccepted(String name) {
    return '$name aceitou sua solicitação de conversa.';
  }

  @override
  String notifyMessage(String name) {
    return '$name enviou uma mensagem para você.';
  }

  @override
  String get profileTitle => 'Perfil';

  @override
  String get bio => 'Sobre mim';

  @override
  String get bioEmpty => 'Ainda não há nada aqui.';

  @override
  String get editBio => 'Editar bio';

  @override
  String get save => 'Salvar';

  @override
  String get settingsTitle => 'Configurações';

  @override
  String get language => 'Idioma';

  @override
  String get appearance => 'Aparência';

  @override
  String get themeDark => 'Escuro';

  @override
  String get themeLight => 'Claro';

  @override
  String get translationPrivacyTitle => 'Sobre a tradução';

  @override
  String get translationPrivacyBody =>
      'O conteúdo só é traduzido quando alguém toca em Traduzir. O texto é então enviado do nosso servidor ao serviço de tradução. Mensagens privadas são enviadas apenas a um serviço de tradução operado por nós.';

  @override
  String get translate => 'Traduzir';

  @override
  String translateTo(String language) {
    return 'Traduzir para $language';
  }

  @override
  String get translationPrivacyOnDevice =>
      'O conteúdo só é traduzido quando você toca em Traduzir. A tradução acontece no seu aparelho, então o texto não é enviado a nenhum serviço de tradução. Na primeira vez que você usa um idioma, são baixados de 25 a 75 MB de arquivos, que ficam guardados no navegador. Use Wi‑Fi se puder.';

  @override
  String get translatingOnDevice =>
      'Traduzindo… A primeira vez demora mais, enquanto os arquivos do idioma são baixados.';

  @override
  String get translating => 'Traduzindo…';

  @override
  String translatedFrom(String language) {
    return 'Traduzido do $language';
  }

  @override
  String get translatedLabel => 'Traduzido';

  @override
  String get originalLabel => 'Original';

  @override
  String get showOriginal => 'Ver original';

  @override
  String get seeTranslation => 'Ver tradução';

  @override
  String alreadyInLanguage(String language) {
    return 'Já está em $language.';
  }

  @override
  String get langEn => 'inglês';

  @override
  String get langFr => 'francês';

  @override
  String get langAr => 'árabe';

  @override
  String get langZh => 'chinês';

  @override
  String get langEs => 'espanhol';

  @override
  String get langPt => 'português';

  @override
  String get retry => 'Tentar novamente';

  @override
  String get more => 'Mais opções';

  @override
  String get report => 'Denunciar';

  @override
  String get reportTitle => 'Por que você está denunciando isto?';

  @override
  String get reasonHarassment => 'Assédio ou ameaças';

  @override
  String get reasonPrivacy => 'Expõe informações privadas';

  @override
  String get reasonSexual => 'Conteúdo sexual ou íntimo';

  @override
  String get reasonSpam => 'Spam ou golpe';

  @override
  String get reasonOther => 'Outro motivo';

  @override
  String get reportSent => 'Denúncia enviada. Obrigado.';

  @override
  String block(String name) {
    return 'Bloquear $name';
  }

  @override
  String blocked(String name) {
    return '$name está na sua lista de bloqueio.';
  }

  @override
  String get errorNetwork =>
      'Não foi possível acessar o servidor. Verifique sua conexão.';

  @override
  String get errorCredentials => 'E-mail ou senha incorretos.';

  @override
  String get errorPermission => 'Você não tem acesso a isto.';

  @override
  String get errorRateLimited => 'Muitas solicitações. Tente mais tarde.';

  @override
  String get errorTranslation => 'A tradução não está disponível no momento.';

  @override
  String get errorTooLong => 'Este texto é longo demais.';

  @override
  String get errorUnknown => 'Algo deu errado.';

  @override
  String get profileShortcuts => 'Atalhos';

  @override
  String get activityTitle => 'Minha atividade';

  @override
  String get activityPosts => 'Minhas publicações';

  @override
  String get activityPostsEmpty => 'Você ainda não publicou nada.';

  @override
  String get activityComments => 'Meus comentários e respostas';

  @override
  String get activityCommentsEmpty => 'Você ainda não comentou nada.';

  @override
  String activityOnPost(String post) {
    return 'Em: $post';
  }

  @override
  String get activityContextUnavailable =>
      'uma publicação que você não pode mais ver';

  @override
  String get activityAnonymous => 'Minha atividade anônima';

  @override
  String get activityAnonymousPrivate =>
      'Privado: só você vê esta lista. Ela nunca aparece no seu perfil nem para outros estudantes.';

  @override
  String get activityAnonymousEmpty =>
      'Você ainda não participou de nenhuma discussão anônima.';

  @override
  String get activityAnonymousThread => 'Discussão que você iniciou';

  @override
  String get activityAnonymousComment => 'Seu comentário anônimo';

  @override
  String activityInDiscussion(String thread) {
    return 'Em: $thread';
  }

  @override
  String voteScore(String score) {
    return 'Pontuação: $score';
  }

  @override
  String get notFound => 'Página não encontrada';

  @override
  String get askToChat => 'Pedir para conversar';

  @override
  String aliasSheetInfo(String alias) {
    return 'Vocês dois continuam anônimos. $alias verá apenas seu apelido nesta discussão, não seu nome.';
  }

  @override
  String get aliasIsYou => 'É você.';

  @override
  String get openChat => 'Abrir conversa';

  @override
  String aliasRequestSent(String alias) {
    return 'Solicitação enviada para $alias.';
  }

  @override
  String youAreAlias(String alias) {
    return 'Você é $alias';
  }

  @override
  String closeFriendExplain(String alias) {
    return 'Se $alias aceitar, vocês verão o nome real e o perfil um do outro e serão avisados de novas publicações. Os nomes não poderão ser ocultados de novo.';
  }

  @override
  String closeFriendAsked(String alias) {
    return 'Você pediu a $alias para serem amigos próximos.';
  }

  @override
  String closeFriendRequest(String alias) {
    return '$alias quer ser seu amigo próximo.';
  }

  @override
  String get notNow => 'Agora não';

  @override
  String aliasRevealed(String alias, String name) {
    return '$alias é $name';
  }

  @override
  String get endChat => 'Encerrar conversa';

  @override
  String endChatExplain(String alias) {
    return 'Esta conversa desaparece para você, e $alias não poderá mais escrever a partir desta discussão.';
  }

  @override
  String get chatEnded => 'Esta conversa foi encerrada.';

  @override
  String get alreadyFriends => 'Vocês são amigos próximos.';

  @override
  String notifyFriendPost(String name) {
    return '$name fez uma nova publicação.';
  }

  @override
  String get pushTitle => 'Notificações com o aplicativo fechado';

  @override
  String get pushOn =>
      'Este dispositivo mostra um aviso quando há novidades. Nunca mostra nomes nem mensagens.';

  @override
  String get pushOff =>
      'Receba um aviso neste dispositivo quando alguém escrever para você, mesmo com o Campus Connect fechado. Nunca mostra nomes nem mensagens.';

  @override
  String get pushInstall =>
      'No iPhone e iPad: abra este site no Safari, toque em Compartilhar e depois em Adicionar à Tela de Início. Abra o Campus Connect por lá e volte a esta página.';

  @override
  String get pushBlocked =>
      'Seu navegador está bloqueando as notificações deste site. Permita-as nas configurações do navegador.';

  @override
  String get pushUnsupported =>
      'Este navegador não consegue mostrar notificações com o aplicativo fechado.';

  @override
  String get pushTurnOn => 'Ativar';

  @override
  String get pushTurnOff => 'Desativar';

  @override
  String get errorPushUnavailable =>
      'Não foi possível ativar as notificações. O serviço de notificações do navegador pode estar bloqueado nesta rede. Na China continental, o Chrome geralmente precisa de VPN; o Firefox pode funcionar sem ela.';

  @override
  String get copyText => 'Copiar texto';

  @override
  String get textCopied => 'Texto copiado.';

  @override
  String get errorGone => 'Isto não está mais disponível.';

  @override
  String addPhotos(int count) {
    return 'Adicionar fotos (até $count)';
  }

  @override
  String get choosePhotos => 'Escolher fotos';

  @override
  String get takePhoto => 'Tirar uma foto';

  @override
  String get removePhoto => 'Remover foto';

  @override
  String get photoUploading => 'Enviando foto';

  @override
  String get photo => 'Foto';

  @override
  String photoNumber(int number, int total) {
    return 'Foto $number de $total';
  }

  @override
  String get photoNotice =>
      'A localização e os dados da câmera são removidos das fotos.';

  @override
  String get photoNoticeAnonymous =>
      'A localização e os dados da câmera são removidos, mas o que a foto mostra ainda pode revelar quem você é.';

  @override
  String get errorPhotoUnreadable =>
      'Não foi possível abrir uma foto. Tente JPEG ou PNG.';

  @override
  String get typing => 'Digitando…';

  @override
  String get chatTheme => 'Tema da conversa';

  @override
  String get chatThemeInfo => 'Só você vê.';

  @override
  String get chatThemeCampus => 'Campus';

  @override
  String get chatThemeOcean => 'Oceano';

  @override
  String get chatThemeForest => 'Floresta';

  @override
  String get chatThemeSunset => 'Pôr do sol';

  @override
  String get chatThemeCandy => 'Doce';

  @override
  String get chatThemeLemon => 'Limão';

  @override
  String get chatThemeLagoon => 'Lagoa';

  @override
  String get chatThemeNight => 'Noite';

  @override
  String get voiceMessage => 'Mensagem de voz';

  @override
  String get voiceRecord => 'Gravar uma mensagem de voz';

  @override
  String get voiceRecording => 'Gravando…';

  @override
  String get voiceStop => 'Parar a gravação';

  @override
  String get voiceDelete => 'Excluir a gravação';

  @override
  String get voicePlay => 'Reproduzir';

  @override
  String get voicePause => 'Pausar';

  @override
  String get voiceNoticeAnonymous => 'Sua voz pode revelar quem você é.';

  @override
  String get errorMicrophone =>
      'O Campus Connect não pode usar o microfone. Permita o acesso nas configurações do navegador e tente de novo.';

  @override
  String get errorVoiceEmpty => 'Nada foi gravado. Tente de novo.';

  @override
  String get errorVoiceGone =>
      'Esta gravação não está mais disponível. Envie-a de novo.';

  @override
  String get errorVoiceUnplayable =>
      'Esta mensagem de voz não pode ser reproduzida aqui.';

  @override
  String get errorVoiceFull =>
      'Não há espaço para mensagens de voz no momento. Você ainda pode enviar texto.';

  @override
  String get errorPhotoFull =>
      'Não há espaço para mais fotos no momento. Você ainda pode publicar texto.';

  @override
  String get errorPhotoGone =>
      'Uma foto não está mais disponível. Remova-a e adicione-a de novo.';

  @override
  String get newestMessages => 'Mensagens mais recentes';

  @override
  String get earlierMessage => 'Mensagem anterior';

  @override
  String get edit => 'Editar';

  @override
  String get delete => 'Excluir';

  @override
  String get edited => 'Editado';

  @override
  String get editWindow => 'Você pode editar por 5 minutos após publicar.';

  @override
  String get deletePostTitle => 'Excluir esta publicação?';

  @override
  String get deletePostScope =>
      'Todos os comentários e respostas também serão excluídos. Isso não pode ser desfeito.';

  @override
  String get deleteThreadTitle => 'Excluir esta discussão?';

  @override
  String get deleteThreadScope =>
      'Todos os comentários e respostas também serão excluídos. As conversas privadas que começaram aqui permanecem. Isso não pode ser desfeito.';

  @override
  String get deleteCommentTitle => 'Excluir este comentário?';

  @override
  String get deleteCommentScope =>
      'As respostas de outras pessoas permanecem, com um aviso de que o comentário foi excluído. Isso não pode ser desfeito.';

  @override
  String get deletedComment => 'Este comentário foi excluído.';

  @override
  String get discussionDeleted => 'A discussão foi excluída.';

  @override
  String get errorEditExpired => 'Os 5 minutos para editar terminaram.';

  @override
  String get errorEditConflict =>
      'Este texto foi alterado em outro dispositivo. Feche esta janela para ver a versão mais recente.';

  @override
  String get errorUnderReview =>
      'Ainda não é possível excluir, porque este conteúdo ou uma resposta foi denunciado. Você poderá excluí-lo depois que a denúncia for analisada.';

  @override
  String get updateReady => 'Uma nova versão está pronta.';

  @override
  String get updateNow => 'Atualizar';

  @override
  String get dayToday => 'Hoje';

  @override
  String get dayYesterday => 'Ontem';

  @override
  String notifyMention(String name) {
    return '$name mencionou você em uma discussão anônima.';
  }

  @override
  String get errorTooManyMentions =>
      'Você pode mencionar no máximo 5 pessoas em um comentário.';

  @override
  String mentionUnknown(String names) {
    return '$names: não há ninguém aqui com esse nome, então ninguém será avisado.';
  }

  @override
  String get mentionSuggestions => 'Pessoas que você pode mencionar';

  @override
  String get stickers => 'Figurinhas';

  @override
  String get sticker => 'Figurinha';

  @override
  String get stickersPack => 'Campus';

  @override
  String get stickersMine => 'Minhas figurinhas';

  @override
  String get stickersEdit => 'Editar';

  @override
  String get stickersDone => 'Concluir';

  @override
  String get stickersEmpty =>
      'Transforme suas imagens em figurinhas. Só você pode ver esta coleção.';

  @override
  String get stickersEmptyHere =>
      'Você ainda não tem figurinhas próprias. Pode adicioná-las no site.';

  @override
  String get stickerAdd => 'Adicionar figurinha';

  @override
  String get stickerAdding => 'Adicionando figurinha';

  @override
  String get stickerAddTitle => 'Adicionar esta figurinha?';

  @override
  String get stickerAddNote =>
      'Só você vê sua coleção. Os outros veem uma figurinha quando você a envia. Imagens animadas ficam paradas.';

  @override
  String get stickerRemove => 'Remover figurinha';

  @override
  String get stickerRemoveTitle => 'Remover esta figurinha?';

  @override
  String get stickerRemoveNote =>
      'Ela sai da sua coleção. Os comentários que já a mostram continuam com ela.';

  @override
  String get stickerTakeOff => 'Não enviar esta figurinha';

  @override
  String get stickerNoticeAnonymous =>
      'Quem já viu você usar esta figurinha pode adivinhar quem você é.';

  @override
  String get errorStickersFull =>
      'Sua coleção está cheia. Remova uma figurinha para adicionar outra.';

  @override
  String get errorStickerGone =>
      'Esta figurinha não está mais na sua coleção. Escolha outra.';

  @override
  String get stickerHello => 'Olá';

  @override
  String get stickerThanks => 'Obrigado';

  @override
  String get stickerHaha => 'Rindo muito';

  @override
  String get stickerLove => 'Apaixonado';

  @override
  String get stickerCry => 'Chorando';

  @override
  String get stickerWow => 'Surpresa';

  @override
  String get stickerCheer => 'Força!';

  @override
  String get stickerShy => 'Com vergonha';

  @override
  String get stickerSleepy => 'Com sono';

  @override
  String get stickerStudy => 'Estudando';

  @override
  String get stickerNoodles => 'Comendo macarrão';

  @override
  String get stickerTea => 'Chá de bolhas';

  @override
  String get username => 'Nome de usuário';

  @override
  String get usernameHelp =>
      'De 3 a 20 caracteres: a–z, 0–9 e _. Começa com uma letra. Não é possível mudar depois.';

  @override
  String get usernameAvailable => 'Este nome de usuário está disponível.';

  @override
  String get usernameTaken =>
      'Este nome de usuário já está em uso. Tente outro.';

  @override
  String get usernameNotAllowed =>
      'Este nome de usuário não pode ser usado. Tente outro.';

  @override
  String get usernameChecking => 'Verificando…';

  @override
  String get usernameUnchecked =>
      'Não foi possível verificar agora. Será verificado de novo ao continuar.';

  @override
  String get chooseUsername => 'Escolha seu nome de usuário';

  @override
  String get chooseUsernameHelp =>
      'Ele aparece abaixo do seu nome, como @usuario, para ninguém confundir você com outra pessoa de mesmo nome. Você escolhe uma única vez.';

  @override
  String get editProfile => 'Editar perfil';

  @override
  String get avatarChoose => 'Escolher uma foto';

  @override
  String get avatarRemove => 'Remover foto';

  @override
  String get avatar => 'Foto do perfil';

  @override
  String get avatarNotice =>
      'Estudantes do seu campus podem ver sua foto. Ela nunca aparece nas discussões anônimas.';

  @override
  String get usernameLocked => 'Seu nome de usuário é permanente.';

  @override
  String get avatarNotSaved =>
      'Seu nome foi salvo, mas a foto não. Tente de novo.';

  @override
  String get adminTitle => 'Administração';

  @override
  String get adminOverview => 'Visão geral';

  @override
  String get adminUsers => 'Contas';

  @override
  String get adminSignIns => 'Entradas';

  @override
  String get adminOnline => 'Usuários ativos';

  @override
  String get adminNow => 'Agora';

  @override
  String get adminRecent => 'Nos últimos 15 minutos';

  @override
  String get adminRefresh => 'Atualizar';

  @override
  String get adminTotal => 'Contas registradas';

  @override
  String get adminNew => 'Contas novas';

  @override
  String get adminSignedIn => 'Contas que entraram';

  @override
  String adminPeriod(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Últimos $days dias',
    );
    return '$_temp0';
  }

  @override
  String get adminSearch => 'Buscar por e-mail ou nome de usuário';

  @override
  String get adminCreated => 'Criação';

  @override
  String get adminLastSignIn => 'Última entrada';

  @override
  String get adminReverse => 'Inverter a ordem';

  @override
  String get adminUnknown => 'Não disponível';

  @override
  String get adminNone => 'Nenhum resultado';

  @override
  String adminRange(String from, String to, String total) {
    return '$from–$to de $total';
  }

  @override
  String get adminPrevious => 'Página anterior';

  @override
  String get adminNext => 'Próxima página';

  @override
  String get adminHourNote =>
      'Os horários são arredondados para baixo, para a hora cheia.';

  @override
  String adminSince(String time) {
    return 'Lista completa desde $time. Mantida por 90 dias.';
  }

  @override
  String get adminEarlier => 'Anterior, lista incompleta';

  @override
  String get adminSucceeded => 'Entrada realizada';

  @override
  String get interests => 'Interesses';

  @override
  String get editInterests => 'Escolher interesses';

  @override
  String get interestsEmpty =>
      'Escolha o que você gosta, para os amigos encontrarem algo em comum.';

  @override
  String interestsHint(int max) {
    return 'Escolha até $max.';
  }

  @override
  String interestsChosen(int count, int max) {
    return '$count de $max escolhidos';
  }

  @override
  String get interestFootball => 'Futebol';

  @override
  String get interestBasketball => 'Basquete';

  @override
  String get interestBadminton => 'Badminton';

  @override
  String get interestRunning => 'Corrida';

  @override
  String get interestFitness => 'Fitness';

  @override
  String get interestSwimming => 'Natação';

  @override
  String get interestHiking => 'Trilhas';

  @override
  String get interestTravel => 'Viagens';

  @override
  String get interestMusic => 'Música';

  @override
  String get interestSinging => 'Canto';

  @override
  String get interestDancing => 'Dança';

  @override
  String get interestMovies => 'Cinema';

  @override
  String get interestAnime => 'Anime';

  @override
  String get interestGaming => 'Videogames';

  @override
  String get interestBoardGames => 'Jogos de tabuleiro';

  @override
  String get interestReading => 'Leitura';

  @override
  String get interestWriting => 'Escrita';

  @override
  String get interestPhotography => 'Fotografia';

  @override
  String get interestArt => 'Arte';

  @override
  String get interestCooking => 'Culinária';

  @override
  String get interestCoffee => 'Café';

  @override
  String get interestLanguages => 'Idiomas';

  @override
  String get interestTechnology => 'Tecnologia';

  @override
  String get interestVolunteering => 'Voluntariado';

  @override
  String get messageSent => 'Enviada';

  @override
  String get messageDelivered => 'Entregue';

  @override
  String get messageRead => 'Lida';

  @override
  String unreadMessages(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count mensagens não lidas',
      one: '$count mensagem não lida',
    );
    return '$_temp0';
  }

  @override
  String get groupCreate => 'Criar um grupo';

  @override
  String get groupEdit => 'Editar grupo';

  @override
  String notifyGroupInvite(String name, String group) {
    return '$name convidou você para o grupo $group.';
  }

  @override
  String notifyGroupComment(String name, String group) {
    return '$name comentou na sua publicação em $group.';
  }

  @override
  String notifyGroupReply(String name, String group) {
    return '$name respondeu ao seu comentário em $group.';
  }

  @override
  String get groupInvitations => 'Convites';

  @override
  String groupInvitedBy(String username) {
    return 'Convite de $username';
  }

  @override
  String get groupsDiscover => 'Descobrir grupos';

  @override
  String get groupsSearch => 'Buscar grupos públicos';

  @override
  String get groupsDiscoverEmpty => 'Nenhum outro grupo público encontrado.';

  @override
  String get groupName => 'Nome do grupo';

  @override
  String get groupDescription => 'Sobre o que é? (opcional)';

  @override
  String get groupPublic => 'Público';

  @override
  String get groupPublicHint =>
      'Qualquer pessoa no Campus Connect pode encontrar e entrar.';

  @override
  String get groupRestricted => 'Somente por convite';

  @override
  String get groupRestrictedHint =>
      'Só quem você convidar pode ver e entrar. Não dá para mudar depois.';

  @override
  String get groupRestrictedNeedsPermission =>
      'Só contas aprovadas pelo Campus Connect podem criar esses grupos.';

  @override
  String get groupMembers => 'Membros';

  @override
  String groupMemberCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count membros',
      one: '1 membro',
    );
    return '$_temp0';
  }

  @override
  String get groupJoin => 'Entrar no grupo';

  @override
  String get groupJoinExplained =>
      'Os membros podem escrever com o nome de usuário no lado Oficial, ou com um nome que muda todo dia no lado Anônimo. Você vê as mensagens enviadas depois que entrou e todos os tópicos. Os outros membros veem que você entrou.';

  @override
  String get groupLeave => 'Sair do grupo';

  @override
  String groupLeaveTitle(String group) {
    return 'Sair de $group?';
  }

  @override
  String get groupLeaveBody =>
      'O que você publicou fica no grupo. Se você for o dono, outro membro passa a ser. Se for o último membro, o grupo é excluído.';

  @override
  String get groupDelete => 'Excluir grupo';

  @override
  String groupDeleteTitle(String group) {
    return 'Excluir $group?';
  }

  @override
  String get groupDeleteBody =>
      'Todas as mensagens, tópicos e comentários dos dois lados são excluídos para todos. Não dá para desfazer.';

  @override
  String get groupOfficial => 'Oficial';

  @override
  String get groupOfficialNotice =>
      'Seu nome e nome de usuário aparecem em tudo o que você publicar aqui.';

  @override
  String get groupAnonymousNotice =>
      'Aqui os nomes mudam todo dia à meia-noite, horário da China. As publicações e os comentários antigos mantêm o nome com que foram escritos. Membros e administradores do grupo não veem quem escreveu, mas seu estilo, os detalhes que você conta ou um grupo pequeno podem revelar você.';

  @override
  String groupAliasToday(String alias) {
    return 'Hoje você é $alias em tudo o que escrever aqui.';
  }

  @override
  String get groupAliasLater =>
      'Você recebe um nome para hoje quando escreve algo.';

  @override
  String get groupPostAnonymous => 'Novo tópico anônimo';

  @override
  String groupHintOfficial(String username) {
    return 'Publicar como $username';
  }

  @override
  String get groupHintAnonymous => 'Escreva sem mostrar seu nome';

  @override
  String get groupCommentAnonymous => 'Comentar anonimamente';

  @override
  String get groupOlder => 'Ver tópicos mais antigos';

  @override
  String get groupRemoveScope => 'Desaparece para todos no grupo.';

  @override
  String get groupInvite => 'Convidar estudantes';

  @override
  String get groupInviteHint =>
      'Nomes de usuário separados por espaços ou vírgulas. Só as contas convidadas podem usar o convite.';

  @override
  String get groupInviteSend => 'Enviar convites';

  @override
  String groupInviteDone(String username) {
    return '$username: convite enviado.';
  }

  @override
  String groupInviteMember(String username) {
    return '$username já é membro.';
  }

  @override
  String groupInviteUnknown(String username) {
    return '$username não foi encontrado.';
  }

  @override
  String get groupInvitedList => 'Ainda não entraram';

  @override
  String get groupWithdraw => 'Retirar';

  @override
  String get groupRoleOwner => 'Dono';

  @override
  String get groupRoleAdmin => 'Administrador';

  @override
  String get groupRoleModerator => 'Moderador';

  @override
  String get groupRoleMember => 'Membro';

  @override
  String groupMakeRole(String role) {
    return 'Mudar função para: $role';
  }

  @override
  String groupHandOverTitle(String name) {
    return 'Tornar $name dono?';
  }

  @override
  String get groupHandOverBody =>
      'Você vira administrador e não poderá desfazer isso por conta própria.';

  @override
  String get groupRemoveMember => 'Remover do grupo';

  @override
  String groupRemoveMemberTitle(String name) {
    return 'Remover $name?';
  }

  @override
  String get groupRemoveMemberBody =>
      'Perde o acesso aos dois lados e só pode voltar com convite. O que publicou fica.';

  @override
  String get groupsFind => 'Encontrar um grupo';

  @override
  String get groupInfo => 'Informações do grupo';

  @override
  String get groupTopics => 'Tópicos';

  @override
  String get groupTopic => 'Tópico';

  @override
  String get groupNewTopic => 'Novo tópico';

  @override
  String get groupTopicsHint =>
      'Um assunto por tópico, para não se perder no chat. Todo o grupo vê todos os tópicos.';

  @override
  String get groupTopicsEmpty => 'Ainda não há tópicos.';

  @override
  String get groupWrite => 'Escreva para o grupo';

  @override
  String groupWritingAs(String name) {
    return 'Você escreve como $name';
  }

  @override
  String groupWritingHidden(String alias) {
    return 'Você escreve como $alias. Seu nome está oculto.';
  }

  @override
  String get groupChatNotice =>
      'Você recebe um nome novo todo dia à meia-noite, horário da China. Os administradores do grupo podem remover mensagens, mas não veem quem escreveu.';

  @override
  String get groupWarningTitle => 'Antes de escrever anonimamente';

  @override
  String get groupWarningBody =>
      'Aqui o aplicativo oculta seu nome e sua conta, também dos administradores do grupo. Ainda assim, podem reconhecer você pelo jeito de escrever, pelo que conta, pelo horário, pelo que uma foto mostra ou porque o grupo é pequeno. O próprio Campus Connect ainda consegue encontrar a conta, por exemplo após uma denúncia grave.';

  @override
  String get groupWarningOk => 'Entendi';

  @override
  String get groupMute => 'Silenciar este grupo';

  @override
  String get groupMuteHint =>
      'Sem notificações do chat. Convites e respostas aos seus tópicos continuam chegando.';

  @override
  String get groupMuted => 'Silenciado';

  @override
  String get groupOlderMessages => 'Ver mensagens mais antigas';

  @override
  String get deleteMessageTitle => 'Excluir esta mensagem?';

  @override
  String get groupAnonymousAlways =>
      'Todo grupo tem um chat anônimo. Ele não pode ser desativado. Os administradores podem remover uma mensagem, mas nunca veem quem escreveu.';

  @override
  String notifyGroupMessage(String group) {
    return 'Novas mensagens em $group';
  }

  @override
  String notifyGroupAnonymousMessage(String group) {
    return 'Novas mensagens anônimas em $group';
  }

  @override
  String get messagesAdd => 'Criar ou encontrar um grupo';
}
