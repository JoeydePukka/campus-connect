// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get tagline => '一个平台,连接每个校园。';

  @override
  String get welcomeHeadline => '你的校园。你的伙伴。你的空间。';

  @override
  String get navHome => '首页';

  @override
  String get navAnonymous => '匿名';

  @override
  String get navMessages => '消息';

  @override
  String get navProfile => '个人资料';

  @override
  String get navSettings => '设置';

  @override
  String get devBanner => '开发数据。此处内容均非真实,也不会保存。';

  @override
  String get notConfiguredTitle => '后端尚未配置';

  @override
  String get notConfiguredBody => '此版本未连接服务器。请参阅 README 中的配置步骤。';

  @override
  String get chooseLanguage => '选择语言';

  @override
  String get chooseLanguageHint => '这会更改应用界面。你可以用任何语言发布内容。';

  @override
  String get continueLabel => '继续';

  @override
  String get signIn => '登录';

  @override
  String get signUp => '创建账号';

  @override
  String get signOut => '退出登录';

  @override
  String get haveAccount => '我已有账号';

  @override
  String get needAccount => '我是新用户';

  @override
  String get email => '邮箱';

  @override
  String get password => '密码';

  @override
  String get displayName => '显示名称';

  @override
  String get invalidEmail => '请输入有效的邮箱地址。';

  @override
  String get passwordTooShort => '请至少使用 8 个字符。';

  @override
  String get fieldRequired => '此项为必填项。';

  @override
  String get forgotPassword => '忘记密码？';

  @override
  String get forgotPasswordHelp => '请输入邮箱，我们会发送链接，供你设置新密码。';

  @override
  String get sendResetLink => '发送链接';

  @override
  String get resetLinkSent =>
      '如果该邮箱已注册，链接很快就会送达。请同时查看垃圾邮件。如果那里的链接点不开，请先将邮件标记为“非垃圾邮件”。';

  @override
  String get backToSignIn => '返回登录';

  @override
  String get newPasswordTitle => '设置新密码';

  @override
  String get newPassword => '新密码';

  @override
  String get repeatPassword => '再次输入新密码';

  @override
  String get passwordsDiffer => '两次输入的密码不一致。';

  @override
  String get savePassword => '保存密码';

  @override
  String get samePassword => '请使用与旧密码不同的密码。';

  @override
  String get linkExpired => '此链接已失效。请登录，或重新获取密码链接。';

  @override
  String get confirmEmail => '请查收邮件确认账号,然后登录。';

  @override
  String get checkEmailTitle => '请查收邮件';

  @override
  String get checkEmailBody => '我们已向下面的邮箱发送了验证码。在这里输入验证码即可确认账号。';

  @override
  String get checkEmailSpam => '没找到?请查看垃圾邮件文件夹。邮件可能需要几分钟才能送达。';

  @override
  String get checkEmailAgain => '重新发送';

  @override
  String get checkEmailSent => '已重新发送。只有最新的验证码有效。';

  @override
  String get checkEmailCode => '邮件中的验证码';

  @override
  String get checkEmailConfirm => '确认';

  @override
  String get codeWrong => '验证码错误或已过期。请检查，或重新发送。';

  @override
  String get checkEmailDone => '稍后';

  @override
  String get unofficialNotice => '学生社区项目,并非绍兴大学官方服务。';

  @override
  String get composerHint => '校园里有什么新鲜事?';

  @override
  String get newPost => '发新帖';

  @override
  String get publish => '发布';

  @override
  String get emptyFeed => '还没有动态。来发布第一条吧。';

  @override
  String get commentsTitle => '评论';

  @override
  String get commentHint => '写评论';

  @override
  String replyingTo(String name) {
    return '回复 $name';
  }

  @override
  String get reply => '回复';

  @override
  String get send => '发送';

  @override
  String get cancel => '取消';

  @override
  String get emptyComments => '还没有评论。';

  @override
  String commentCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString 条评论',
      zero: '暂无评论',
    );
    return '$_temp0';
  }

  @override
  String get upvote => '赞成';

  @override
  String get downvote => '反对';

  @override
  String get anonymousTitle => '匿名讨论';

  @override
  String get anonymousHint => '发起匿名讨论';

  @override
  String get newDiscussion => '新讨论';

  @override
  String get anonymousNotice =>
      '其他同学只能看到你的代号,且每个讨论中的代号各不相同。获授权的管理员仍可处理违规行为。点击代号可请求私聊。';

  @override
  String get emptyAnonymous => '还没有讨论。';

  @override
  String get originalPoster => '楼主';

  @override
  String get you => '你';

  @override
  String get messagesTitle => '消息';

  @override
  String get messageHint => '输入消息';

  @override
  String get emptyConversations => '还没有对话。';

  @override
  String get emptyMessages => '打个招呼吧。';

  @override
  String get selectConversation => '选择一个对话';

  @override
  String conversationRequest(String name) {
    return '$name 想和你聊天。';
  }

  @override
  String requestPending(String name) {
    return '等待 $name 接受。';
  }

  @override
  String get accept => '接受';

  @override
  String get messageAuthor => '发消息';

  @override
  String get friendsTitle => '密友';

  @override
  String get friendsIncoming => '收到的请求';

  @override
  String get friendsOutgoing => '已发送的请求';

  @override
  String get friendsAccepted => '我的密友';

  @override
  String get friendsEmpty => '还没有密友或请求。点击帖子上的同学姓名即可发送请求。';

  @override
  String get addFriend => '添加为密友';

  @override
  String friendRequestSent(String name) {
    return '已向 $name 发送密友请求。';
  }

  @override
  String friendRequestFrom(String name) {
    return '$name 想和你成为密友。';
  }

  @override
  String get decline => '拒绝';

  @override
  String get cancelRequest => '取消请求';

  @override
  String get notificationsTitle => '通知';

  @override
  String get notificationsEmpty => '暂时没有新通知。';

  @override
  String notifyComment(String name) {
    return '$name 评论了你的帖子。';
  }

  @override
  String notifyReply(String name) {
    return '$name 回复了你的评论。';
  }

  @override
  String notifyLike(String name) {
    return '$name 赞成了你的帖子。';
  }

  @override
  String notifyFriendAccepted(String name) {
    return '$name 已成为你的密友。';
  }

  @override
  String notifyChatAccepted(String name) {
    return '$name 接受了你的聊天请求。';
  }

  @override
  String notifyMessage(String name) {
    return '$name 给你发了一条消息。';
  }

  @override
  String get profileTitle => '个人资料';

  @override
  String get bio => '关于我';

  @override
  String get bioEmpty => '这里还没有内容。';

  @override
  String get editBio => '编辑简介';

  @override
  String get save => '保存';

  @override
  String get settingsTitle => '设置';

  @override
  String get language => '语言';

  @override
  String get appearance => '外观';

  @override
  String get themeDark => '深色';

  @override
  String get themeLight => '浅色';

  @override
  String get translationPrivacyTitle => '关于翻译';

  @override
  String get translationPrivacyBody =>
      '只有当有人点击“翻译”时,内容才会被翻译。文本会从我们的服务器发送到翻译服务。私信只会发送到我们自行运营的翻译服务。';

  @override
  String get translate => '翻译';

  @override
  String translateTo(String language) {
    return '翻译成$language';
  }

  @override
  String get translationPrivacyOnDevice =>
      '只有当你点击“翻译”时，内容才会被翻译。翻译在你自己的设备上完成，文本不会发送给任何翻译服务。首次使用某种语言时，需要下载 25 至 75 MB 的语言文件，并保存在浏览器中。建议使用 Wi‑Fi。';

  @override
  String get translatingOnDevice => '正在翻译… 首次使用需要下载语言文件，时间会稍长。';

  @override
  String get translating => '正在翻译…';

  @override
  String translatedFrom(String language) {
    return '译自$language';
  }

  @override
  String get translatedLabel => '已翻译';

  @override
  String get originalLabel => '原文';

  @override
  String get showOriginal => '查看原文';

  @override
  String get seeTranslation => '查看译文';

  @override
  String alreadyInLanguage(String language) {
    return '已经是$language。';
  }

  @override
  String get langEn => '英语';

  @override
  String get langFr => '法语';

  @override
  String get langAr => '阿拉伯语';

  @override
  String get langZh => '中文';

  @override
  String get langEs => '西班牙语';

  @override
  String get langPt => '葡萄牙语';

  @override
  String get retry => '重试';

  @override
  String get more => '更多选项';

  @override
  String get report => '举报';

  @override
  String get reportTitle => '你为什么举报此内容?';

  @override
  String get reasonHarassment => '骚扰或威胁';

  @override
  String get reasonPrivacy => '泄露隐私信息';

  @override
  String get reasonSexual => '色情或私密内容';

  @override
  String get reasonSpam => '垃圾信息或诈骗';

  @override
  String get reasonOther => '其他原因';

  @override
  String get reportSent => '举报已提交,谢谢。';

  @override
  String block(String name) {
    return '屏蔽 $name';
  }

  @override
  String blocked(String name) {
    return '已屏蔽 $name。';
  }

  @override
  String get errorNetwork => '无法连接服务器,请检查网络。';

  @override
  String get errorCredentials => '邮箱或密码错误。';

  @override
  String get errorPermission => '你无权访问此内容。';

  @override
  String get errorRateLimited => '请求过于频繁,请稍后再试。';

  @override
  String get errorTranslation => '暂时无法翻译。';

  @override
  String get errorTooLong => '文本过长。';

  @override
  String get errorUnknown => '出了点问题。';

  @override
  String get profileShortcuts => '快捷入口';

  @override
  String get activityTitle => '我的动态';

  @override
  String get activityPosts => '我的帖子';

  @override
  String get activityPostsEmpty => '你还没有发过帖子。';

  @override
  String get activityComments => '我的评论和回复';

  @override
  String get activityCommentsEmpty => '你还没有评论过。';

  @override
  String activityOnPost(String post) {
    return '所属帖子：$post';
  }

  @override
  String get activityContextUnavailable => '你已无法查看的帖子';

  @override
  String get activityAnonymous => '我的匿名动态';

  @override
  String get activityAnonymousPrivate => '仅你自己可见。这个列表不会显示在你的个人资料中，其他同学也看不到。';

  @override
  String get activityAnonymousEmpty => '你还没有参与过匿名讨论。';

  @override
  String get activityAnonymousThread => '你发起的讨论';

  @override
  String get activityAnonymousComment => '你的匿名评论';

  @override
  String activityInDiscussion(String thread) {
    return '所在讨论：$thread';
  }

  @override
  String voteScore(String score) {
    return '得分：$score';
  }

  @override
  String get notFound => '页面不存在';

  @override
  String get askToChat => '请求聊天';

  @override
  String aliasSheetInfo(String alias) {
    return '你们双方都保持匿名。$alias 只能看到你在此讨论中的代号，看不到你的姓名。';
  }

  @override
  String get aliasIsYou => '这是你自己。';

  @override
  String get openChat => '打开聊天';

  @override
  String aliasRequestSent(String alias) {
    return '已向 $alias 发送请求。';
  }

  @override
  String youAreAlias(String alias) {
    return '你是 $alias';
  }

  @override
  String closeFriendExplain(String alias) {
    return '如果 $alias 同意，你们将看到彼此的真实姓名和个人资料，并收到对方新帖子的通知。姓名公开后无法再隐藏。';
  }

  @override
  String closeFriendAsked(String alias) {
    return '你已邀请 $alias 成为密友。';
  }

  @override
  String closeFriendRequest(String alias) {
    return '$alias 想和你成为密友。';
  }

  @override
  String get notNow => '暂不';

  @override
  String aliasRevealed(String alias, String name) {
    return '$alias 是 $name';
  }

  @override
  String get endChat => '结束聊天';

  @override
  String endChatExplain(String alias) {
    return '此聊天将从你这里消失，$alias 无法再通过此讨论联系你。';
  }

  @override
  String get chatEnded => '此聊天已结束。';

  @override
  String get alreadyFriends => '你们是密友。';

  @override
  String notifyFriendPost(String name) {
    return '$name 发布了新帖子。';
  }

  @override
  String get pushTitle => '应用关闭时的通知';

  @override
  String get pushOn => '有新动态时,此设备会显示提醒。提醒不会显示姓名或消息内容。';

  @override
  String get pushOff =>
      '即使 Campus Connect 已关闭,有人给你写信时也能在此设备上收到提醒。提醒不会显示姓名或消息内容。';

  @override
  String get pushInstall =>
      '在 iPhone 和 iPad 上:用 Safari 打开本网站,点按“共享”,再选择“添加到主屏幕”。从主屏幕打开 Campus Connect,然后回到此页面。';

  @override
  String get pushBlocked => '你的浏览器屏蔽了本网站的通知。请在浏览器设置中允许。';

  @override
  String get pushUnsupported => '此浏览器无法在应用关闭时显示通知。';

  @override
  String get pushTurnOn => '开启';

  @override
  String get pushTurnOff => '关闭';

  @override
  String get errorPushUnavailable =>
      '无法开启通知。浏览器的通知服务可能在此网络中被屏蔽。在中国大陆,Chrome 通常需要 VPN;Firefox 可能无需 VPN。';

  @override
  String get copyText => '复制文字';

  @override
  String get textCopied => '文字已复制。';

  @override
  String get errorGone => '此内容已不可用。';

  @override
  String addPhotos(int count) {
    return '添加照片（最多 $count 张）';
  }

  @override
  String get choosePhotos => '选择照片';

  @override
  String get takePhoto => '拍照';

  @override
  String get removePhoto => '移除照片';

  @override
  String get photoUploading => '正在上传照片';

  @override
  String get photo => '照片';

  @override
  String photoNumber(int number, int total) {
    return '第 $number 张，共 $total 张';
  }

  @override
  String get photoNotice => '照片中的位置和相机信息会被移除。';

  @override
  String get photoNoticeAnonymous => '位置和相机信息会被移除，但照片内容仍可能暴露你的身份。';

  @override
  String get errorPhotoUnreadable => '有照片无法打开。请尝试 JPEG 或 PNG 格式。';

  @override
  String get typing => '正在输入…';

  @override
  String get chatTheme => '聊天主题';

  @override
  String get chatThemeInfo => '只有你能看到。';

  @override
  String get chatThemeCampus => '校园';

  @override
  String get chatThemeOcean => '海洋';

  @override
  String get chatThemeForest => '森林';

  @override
  String get chatThemeSunset => '日落';

  @override
  String get chatThemeCandy => '糖果';

  @override
  String get chatThemeLemon => '柠檬';

  @override
  String get chatThemeLagoon => '潟湖';

  @override
  String get chatThemeNight => '夜晚';

  @override
  String get voiceMessage => '语音消息';

  @override
  String get voiceRecord => '录制语音消息';

  @override
  String get voiceRecording => '正在录音…';

  @override
  String get voiceStop => '停止录音';

  @override
  String get voiceDelete => '删除录音';

  @override
  String get voicePlay => '播放';

  @override
  String get voicePause => '暂停';

  @override
  String get voiceNoticeAnonymous => '你的声音可能暴露你的身份。';

  @override
  String get errorMicrophone => 'Campus Connect 无法使用麦克风。请在浏览器设置中允许后重试。';

  @override
  String get errorVoiceEmpty => '没有录到声音。请重试。';

  @override
  String get errorVoiceGone => '这段录音已不可用。请重新发送。';

  @override
  String get errorVoiceUnplayable => '无法在这里播放这条语音消息。';

  @override
  String get errorVoiceFull => '目前没有空间存放语音消息。你仍然可以发送文字。';

  @override
  String get errorPhotoFull => '目前没有空间存放更多照片。你仍然可以发布文字。';

  @override
  String get errorPhotoGone => '有照片已不可用。请移除后重新添加。';

  @override
  String get newestMessages => '最新消息';

  @override
  String get earlierMessage => '较早的消息';

  @override
  String get edit => '编辑';

  @override
  String get delete => '删除';

  @override
  String get edited => '已编辑';

  @override
  String get editWindow => '发布后 5 分钟内可以编辑。';

  @override
  String get deletePostTitle => '删除这条帖子？';

  @override
  String get deletePostScope => '其所有评论和回复也会被删除。此操作无法撤销。';

  @override
  String get deleteThreadTitle => '删除这个讨论？';

  @override
  String get deleteThreadScope => '其所有评论和回复也会被删除。从这里开始的私聊会保留。此操作无法撤销。';

  @override
  String get deleteCommentTitle => '删除这条评论？';

  @override
  String get deleteCommentScope => '其他人的回复会保留，并显示该评论已被删除。此操作无法撤销。';

  @override
  String get deletedComment => '此评论已删除。';

  @override
  String get discussionDeleted => '该讨论已删除。';

  @override
  String get errorEditExpired => '5 分钟的编辑时间已过。';

  @override
  String get errorEditConflict => '此内容已在其他设备上更改。请关闭此窗口查看最新版本。';

  @override
  String get errorUnderReview => '此内容或其下的回复被举报，暂时无法删除。举报处理完成后即可删除。';

  @override
  String get updateReady => '新版本已准备好。';

  @override
  String get updateNow => '更新';

  @override
  String get dayToday => '今天';

  @override
  String get dayYesterday => '昨天';

  @override
  String notifyMention(String name) {
    return '$name 在匿名讨论中提到了你。';
  }

  @override
  String get errorTooManyMentions => '一条评论最多可以提到 5 个人。';

  @override
  String mentionUnknown(String names) {
    return '$names：这里没有这个人，不会通知任何人。';
  }

  @override
  String get mentionSuggestions => '可以提到的人';

  @override
  String get stickers => '表情贴纸';

  @override
  String get sticker => '贴纸';

  @override
  String get stickersPack => '校园';

  @override
  String get stickersMine => '我的贴纸';

  @override
  String get stickersEdit => '编辑';

  @override
  String get stickersDone => '完成';

  @override
  String get stickersEmpty => '把你的图片做成贴纸。只有你能看到这里的贴纸。';

  @override
  String get stickersEmptyHere => '你还没有自己的贴纸。可以在网站上添加。';

  @override
  String get stickerAdd => '添加贴纸';

  @override
  String get stickerAdding => '正在添加贴纸';

  @override
  String get stickerAddTitle => '添加这张贴纸？';

  @override
  String get stickerAddNote => '只有你能看到自己的贴纸。发送后，别人才能看到那一张。动图会变成静态图片。';

  @override
  String get stickerRemove => '移除贴纸';

  @override
  String get stickerRemoveTitle => '移除这张贴纸？';

  @override
  String get stickerRemoveNote => '它会从“我的贴纸”中消失，已经发出的评论不受影响。';

  @override
  String get stickerTakeOff => '不发送这张贴纸';

  @override
  String get stickerNoticeAnonymous => '如果有人见过你发这张贴纸，可能会猜到你是谁。';

  @override
  String get errorStickersFull => '贴纸已满。请先移除一张再添加。';

  @override
  String get errorStickerGone => '这张贴纸已不在“我的贴纸”中，请选择另一张。';

  @override
  String get stickerHello => '你好';

  @override
  String get stickerThanks => '谢谢';

  @override
  String get stickerHaha => '大笑';

  @override
  String get stickerLove => '喜欢';

  @override
  String get stickerCry => '大哭';

  @override
  String get stickerWow => '惊讶';

  @override
  String get stickerCheer => '加油';

  @override
  String get stickerShy => '害羞';

  @override
  String get stickerSleepy => '困了';

  @override
  String get stickerStudy => '学习中';

  @override
  String get stickerNoodles => '吃面';

  @override
  String get stickerTea => '奶茶';

  @override
  String get username => '用户名';

  @override
  String get usernameHelp => '3–20 个字符：a–z、0–9 和 _，以字母开头。之后无法更改。';

  @override
  String get usernameAvailable => '这个用户名可以使用。';

  @override
  String get usernameTaken => '这个用户名已被使用，请换一个。';

  @override
  String get usernameNotAllowed => '不能使用这个用户名，请换一个。';

  @override
  String get usernameChecking => '正在检查…';

  @override
  String get usernameUnchecked => '暂时无法检查，继续时会再次检查。';

  @override
  String get chooseUsername => '选择你的用户名';

  @override
  String get chooseUsernameHelp => '它会以 @用户名 的形式显示在你的名字下方，避免与同名的人混淆。只能选择一次。';

  @override
  String get editProfile => '编辑个人资料';

  @override
  String get avatarChoose => '选择图片';

  @override
  String get avatarRemove => '移除图片';

  @override
  String get avatar => '头像';

  @override
  String get avatarNotice => '你所在校区的学生可以看到你的头像。它绝不会出现在匿名讨论中。';

  @override
  String get usernameLocked => '用户名永久有效，无法更改。';

  @override
  String get avatarNotSaved => '名字已保存，但图片没有保存。请重试。';

  @override
  String get adminTitle => '管理';

  @override
  String get adminOverview => '概览';

  @override
  String get adminUsers => '账号';

  @override
  String get adminSignIns => '登录记录';

  @override
  String get adminOnline => '在线用户';

  @override
  String get adminNow => '现在';

  @override
  String get adminRecent => '最近 15 分钟内';

  @override
  String get adminRefresh => '刷新';

  @override
  String get adminTotal => '注册账号';

  @override
  String get adminNew => '新账号';

  @override
  String get adminSignedIn => '登录过的账号';

  @override
  String adminPeriod(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '最近 $days 天',
    );
    return '$_temp0';
  }

  @override
  String get adminSearch => '按邮箱或用户名搜索';

  @override
  String get adminCreated => '创建时间';

  @override
  String get adminLastSignIn => '最近登录';

  @override
  String get adminReverse => '反转顺序';

  @override
  String get adminUnknown => '暂无数据';

  @override
  String get adminNone => '没有结果';

  @override
  String adminRange(String from, String to, String total) {
    return '第 $from–$to 条，共 $total 条';
  }

  @override
  String get adminPrevious => '上一页';

  @override
  String get adminNext => '下一页';

  @override
  String get adminHourNote => '时间向下取整到小时。';

  @override
  String adminSince(String time) {
    return '自 $time 起记录完整，保留 90 天。';
  }

  @override
  String get adminEarlier => '较早记录，不完整';

  @override
  String get adminSucceeded => '登录成功';

  @override
  String get interests => '兴趣爱好';

  @override
  String get editInterests => '选择兴趣爱好';

  @override
  String get interestsEmpty => '选择你喜欢的事物，方便朋友找到共同点。';

  @override
  String interestsHint(int max) {
    return '最多选择 $max 项。';
  }

  @override
  String interestsChosen(int count, int max) {
    return '已选 $count/$max';
  }

  @override
  String get interestFootball => '足球';

  @override
  String get interestBasketball => '篮球';

  @override
  String get interestBadminton => '羽毛球';

  @override
  String get interestRunning => '跑步';

  @override
  String get interestFitness => '健身';

  @override
  String get interestSwimming => '游泳';

  @override
  String get interestHiking => '徒步';

  @override
  String get interestTravel => '旅行';

  @override
  String get interestMusic => '音乐';

  @override
  String get interestSinging => '唱歌';

  @override
  String get interestDancing => '跳舞';

  @override
  String get interestMovies => '电影';

  @override
  String get interestAnime => '动漫';

  @override
  String get interestGaming => '电子游戏';

  @override
  String get interestBoardGames => '桌游';

  @override
  String get interestReading => '阅读';

  @override
  String get interestWriting => '写作';

  @override
  String get interestPhotography => '摄影';

  @override
  String get interestArt => '艺术';

  @override
  String get interestCooking => '烹饪';

  @override
  String get interestCoffee => '咖啡';

  @override
  String get interestLanguages => '语言';

  @override
  String get interestTechnology => '科技';

  @override
  String get interestVolunteering => '志愿服务';

  @override
  String get messageSent => '已发送';

  @override
  String get messageDelivered => '已送达';

  @override
  String get messageRead => '已读';

  @override
  String unreadMessages(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 条未读消息',
    );
    return '$_temp0';
  }

  @override
  String get navGroups => '群组';

  @override
  String get groupCreate => '创建群组';

  @override
  String get groupEdit => '编辑群组';

  @override
  String notifyGroupInvite(String name, String group) {
    return '$name 邀请你加入群组 $group。';
  }

  @override
  String notifyGroupComment(String name, String group) {
    return '$name 评论了你在 $group 中的帖子。';
  }

  @override
  String notifyGroupReply(String name, String group) {
    return '$name 回复了你在 $group 中的评论。';
  }

  @override
  String get groupInvitations => '邀请';

  @override
  String groupInvitedBy(String username) {
    return '$username 邀请了你';
  }

  @override
  String get groupsMine => '我的群组';

  @override
  String get groupsMineEmpty => '你还没有加入任何群组。';

  @override
  String get groupsDiscover => '发现群组';

  @override
  String get groupsSearch => '搜索公开群组';

  @override
  String get groupsDiscoverEmpty => '没有找到其他公开群组。';

  @override
  String get groupName => '群组名称';

  @override
  String get groupDescription => '群组简介（选填）';

  @override
  String get groupPublic => '公开';

  @override
  String get groupPublicHint => 'Campus Connect 上的所有人都能找到并加入。';

  @override
  String get groupRestricted => '仅限邀请';

  @override
  String get groupRestrictedHint => '只有你邀请的人才能看到并加入。之后无法更改。';

  @override
  String get groupRestrictedNeedsPermission =>
      '只有经 Campus Connect 批准的账号才能创建这类群组。';

  @override
  String get groupMembers => '成员';

  @override
  String groupMemberCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 位成员',
    );
    return '$_temp0';
  }

  @override
  String get groupJoin => '加入群组';

  @override
  String get groupJoinExplained =>
      '成员可以在“正式”区用用户名发帖，也可以在“匿名”区用每天更换的名字发帖。其他成员会看到你已加入。';

  @override
  String get groupLeave => '退出群组';

  @override
  String groupLeaveTitle(String group) {
    return '退出“$group”？';
  }

  @override
  String get groupLeaveBody =>
      '你发布的内容会留在群组里。如果你是群主，另一位成员会成为群主。如果你是最后一位成员，群组将被删除。';

  @override
  String get groupDelete => '删除群组';

  @override
  String groupDeleteTitle(String group) {
    return '删除“$group”？';
  }

  @override
  String get groupDeleteBody => '两个区的所有帖子和评论都会对所有人删除，且无法恢复。';

  @override
  String get groupOfficial => '正式';

  @override
  String get groupOfficialNotice => '你在这里发布的所有内容都会显示你的名字和用户名。';

  @override
  String get groupAnonymousNotice =>
      '这里的名字每天在北京时间午夜更换，旧帖子和评论保留发布时的名字。成员和群组管理员看不到是谁写的，但你的文风、透露的细节或人数少的群组都可能暴露你。';

  @override
  String groupAliasToday(String alias) {
    return '你今天在这里发布的所有内容都显示为 $alias。';
  }

  @override
  String get groupAliasLater => '你发布内容时会得到今天的名字。';

  @override
  String get groupPostAnonymous => '新匿名帖子';

  @override
  String groupHintOfficial(String username) {
    return '以 $username 的身份发帖';
  }

  @override
  String get groupHintAnonymous => '不显示名字地发帖';

  @override
  String get groupCommentAnonymous => '匿名评论';

  @override
  String get groupOlder => '显示更早的帖子';

  @override
  String get groupRemoveScope => '群组中的所有人都将看不到它。';

  @override
  String get groupInvite => '邀请同学';

  @override
  String get groupInviteHint => '输入用户名，用空格或逗号分隔。只有你邀请的账号才能使用邀请。';

  @override
  String get groupInviteSend => '发送邀请';

  @override
  String groupInviteDone(String username) {
    return '已邀请 $username。';
  }

  @override
  String groupInviteMember(String username) {
    return '$username 已经是成员。';
  }

  @override
  String groupInviteUnknown(String username) {
    return '找不到 $username。';
  }

  @override
  String get groupInvitedList => '尚未加入';

  @override
  String get groupWithdraw => '撤回';

  @override
  String get groupRoleOwner => '群主';

  @override
  String get groupRoleAdmin => '管理员';

  @override
  String get groupRoleModerator => '版主';

  @override
  String get groupRoleMember => '成员';

  @override
  String groupMakeRole(String role) {
    return '将角色改为：$role';
  }

  @override
  String groupHandOverTitle(String name) {
    return '让 $name 成为群主？';
  }

  @override
  String get groupHandOverBody => '你将成为管理员，并且无法自行撤回。';

  @override
  String get groupRemoveMember => '移出群组';

  @override
  String groupRemoveMemberTitle(String name) {
    return '移出 $name？';
  }

  @override
  String get groupRemoveMemberBody => '对方将无法访问两个区，只有再次受邀才能回来。其发布的内容会保留。';

  @override
  String get search => '搜索';

  @override
  String searchHint(String app) {
    return '搜索 $app';
  }

  @override
  String get searchClear => '清除';

  @override
  String get searchAll => '全部';

  @override
  String get searchPeople => '用户';

  @override
  String get searchGroups => '群组';

  @override
  String get searchPosts => '帖子';

  @override
  String get searchTopics => '话题';

  @override
  String get searchMyTopics => '我的群组中的话题';

  @override
  String get searchSeeAll => '查看全部';

  @override
  String get searchMore => '显示更多';

  @override
  String get searchRecent => '最近搜索';

  @override
  String searchForget(String text) {
    return '移除 $text';
  }

  @override
  String get searchQuick => '快速查找';

  @override
  String get searchAddFriend => '加好友';

  @override
  String get searchByName => '按姓名或用户名搜索';

  @override
  String get searchFindGroup => '查找群组';

  @override
  String get searchFindGroupHint => '校园公开群组';

  @override
  String get searchAsked => '已申请';

  @override
  String get searchAnswer => '回应';

  @override
  String get searchHiddenNote => '选择不被搜索到的用户不会显示。';

  @override
  String get searchNothing => '没有找到结果';

  @override
  String get searchNothingHint => '请检查拼写，或换个更短的词。私密群组、私信和匿名名称绝不会出现在这里。';

  @override
  String get searchTooShort => '请至少输入两个字母。';

  @override
  String get findableTitle => '允许别人搜索到我';

  @override
  String get findableHint => '其他同学可以通过姓名或用户名找到你。无论是否开启，你的帖子都可以通过内容被搜索到。';

  @override
  String get pickPeople => '选择用户';

  @override
  String pickPeopleDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '选择 $count 人',
      zero: '选择',
    );
    return '$_temp0';
  }
}
