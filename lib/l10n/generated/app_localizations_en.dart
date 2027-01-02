// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get tagline => 'One platform. Every campus.';

  @override
  String get welcomeHeadline => 'Your campus. Your people. Your space.';

  @override
  String get navHome => 'Home';

  @override
  String get navAnonymous => 'Anonymous';

  @override
  String get navMessages => 'Messages';

  @override
  String get navProfile => 'Profile';

  @override
  String get navSettings => 'Settings';

  @override
  String get devBanner => 'Development data. Nothing here is real or saved.';

  @override
  String get notConfiguredTitle => 'Backend not configured';

  @override
  String get notConfiguredBody =>
      'This build has no server connection. See the README for setup steps.';

  @override
  String get chooseLanguage => 'Choose your language';

  @override
  String get chooseLanguageHint =>
      'This changes the app’s interface. You can write in any language.';

  @override
  String get continueLabel => 'Continue';

  @override
  String get signIn => 'Sign in';

  @override
  String get signUp => 'Create account';

  @override
  String get signOut => 'Sign out';

  @override
  String get haveAccount => 'I already have an account';

  @override
  String get needAccount => 'I’m new here';

  @override
  String get email => 'Email';

  @override
  String get password => 'Password';

  @override
  String get displayName => 'Display name';

  @override
  String get invalidEmail => 'Enter a valid email address.';

  @override
  String get passwordTooShort => 'Use at least 8 characters.';

  @override
  String get fieldRequired => 'This field is required.';

  @override
  String get forgotPassword => 'Forgot your password?';

  @override
  String get forgotPasswordHelp =>
      'Enter your email. We’ll send you a link to choose a new password.';

  @override
  String get sendResetLink => 'Send link';

  @override
  String get resetLinkSent =>
      'If this address has an account, a link is on its way. Check your spam folder too. If the link can’t be tapped there, mark the email as not spam first.';

  @override
  String get backToSignIn => 'Back to sign in';

  @override
  String get newPasswordTitle => 'Choose a new password';

  @override
  String get newPassword => 'New password';

  @override
  String get repeatPassword => 'Repeat the new password';

  @override
  String get passwordsDiffer => 'The passwords don’t match.';

  @override
  String get savePassword => 'Save password';

  @override
  String get samePassword =>
      'Choose a password that is different from your old one.';

  @override
  String get linkExpired =>
      'This link no longer works. Sign in, or ask for a new password link.';

  @override
  String get confirmEmail =>
      'Check your email to confirm your account, then sign in.';

  @override
  String get checkEmailTitle => 'Check your email';

  @override
  String get checkEmailBody =>
      'We sent a code to the address below. Type it here to confirm your account.';

  @override
  String get checkEmailSpam =>
      'Can’t find it? Look in your spam or junk folder. It can take a few minutes.';

  @override
  String get checkEmailAgain => 'Send it again';

  @override
  String get checkEmailSent => 'Sent again. Only the newest code works.';

  @override
  String get checkEmailCode => 'Code from the email';

  @override
  String get checkEmailConfirm => 'Confirm';

  @override
  String get codeWrong =>
      'This code is wrong or too old. Check it, or send a new one.';

  @override
  String get checkEmailDone => 'Later';

  @override
  String get unofficialNotice =>
      'A student community project. Not an official Shaoxing University service.';

  @override
  String get composerHint => 'What’s happening on campus?';

  @override
  String get newPost => 'New post';

  @override
  String get publish => 'Post';

  @override
  String get emptyFeed => 'No posts yet. Start the conversation.';

  @override
  String get commentsTitle => 'Comments';

  @override
  String get commentHint => 'Write a comment';

  @override
  String replyingTo(String name) {
    return 'Replying to $name';
  }

  @override
  String get reply => 'Reply';

  @override
  String get send => 'Send';

  @override
  String get cancel => 'Cancel';

  @override
  String get emptyComments => 'No comments yet.';

  @override
  String commentCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString comments',
      one: '$countString comment',
      zero: 'No comments',
    );
    return '$_temp0';
  }

  @override
  String get upvote => 'Upvote';

  @override
  String get downvote => 'Downvote';

  @override
  String get anonymousTitle => 'Anonymous discussions';

  @override
  String get anonymousHint => 'Start an anonymous discussion';

  @override
  String get newDiscussion => 'New discussion';

  @override
  String get anonymousNotice =>
      'Other students only see an alias that is different in each discussion. Authorised moderators can still act on abuse. Tap an alias to ask for a private chat.';

  @override
  String get emptyAnonymous => 'No discussions yet.';

  @override
  String get originalPoster => 'Author';

  @override
  String get you => 'You';

  @override
  String get messagesTitle => 'Messages';

  @override
  String get messageHint => 'Write a message';

  @override
  String get emptyConversations => 'No conversations yet.';

  @override
  String get emptyMessages => 'Say hello.';

  @override
  String get selectConversation => 'Select a conversation';

  @override
  String conversationRequest(String name) {
    return '$name wants to chat with you.';
  }

  @override
  String requestPending(String name) {
    return 'Waiting for $name to accept.';
  }

  @override
  String get accept => 'Accept';

  @override
  String get messageAuthor => 'Message';

  @override
  String get friendsTitle => 'Close friends';

  @override
  String get friendsIncoming => 'Requests for you';

  @override
  String get friendsOutgoing => 'Sent requests';

  @override
  String get friendsAccepted => 'My close friends';

  @override
  String get friendsEmpty =>
      'No close friends or requests yet. Tap a student\'s name on a post to send a request.';

  @override
  String get addFriend => 'Add as close friend';

  @override
  String friendRequestSent(String name) {
    return 'Close friend request sent to $name.';
  }

  @override
  String friendRequestFrom(String name) {
    return '$name wants to be close friends.';
  }

  @override
  String get decline => 'Decline';

  @override
  String get cancelRequest => 'Cancel request';

  @override
  String get notificationsTitle => 'Notifications';

  @override
  String get notificationsEmpty => 'Nothing new yet.';

  @override
  String notifyComment(String name) {
    return '$name commented on your post.';
  }

  @override
  String notifyReply(String name) {
    return '$name replied to your comment.';
  }

  @override
  String notifyLike(String name) {
    return '$name upvoted your post.';
  }

  @override
  String notifyFriendAccepted(String name) {
    return '$name is now your close friend.';
  }

  @override
  String notifyChatAccepted(String name) {
    return '$name accepted your chat request.';
  }

  @override
  String notifyMessage(String name) {
    return '$name sent you a message.';
  }

  @override
  String get profileTitle => 'Profile';

  @override
  String get bio => 'About me';

  @override
  String get bioEmpty => 'Nothing here yet.';

  @override
  String get editBio => 'Edit bio';

  @override
  String get save => 'Save';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get language => 'Language';

  @override
  String get appearance => 'Appearance';

  @override
  String get themeDark => 'Dark';

  @override
  String get themeLight => 'Light';

  @override
  String get translationPrivacyTitle => 'About translation';

  @override
  String get translationPrivacyBody =>
      'Content is translated only when someone taps Translate. The text is then sent from our server to the translation service. Private messages are sent only to a translation service we run ourselves.';

  @override
  String get translate => 'Translate';

  @override
  String translateTo(String language) {
    return 'Translate to $language';
  }

  @override
  String get translationPrivacyOnDevice =>
      'Content is translated only when you tap Translate. It happens on your own device, so the text is not sent to any translation service. The first time you use a language, 25 to 75 MB of language files are downloaded and kept in your browser. Use Wi‑Fi if you can.';

  @override
  String get translatingOnDevice =>
      'Translating… The first time takes longer, while language files download.';

  @override
  String get translating => 'Translating…';

  @override
  String translatedFrom(String language) {
    return 'Translated from $language';
  }

  @override
  String get translatedLabel => 'Translated';

  @override
  String get originalLabel => 'Original';

  @override
  String get showOriginal => 'Show original';

  @override
  String get seeTranslation => 'See translation';

  @override
  String alreadyInLanguage(String language) {
    return 'Already in $language.';
  }

  @override
  String get langEn => 'English';

  @override
  String get langFr => 'French';

  @override
  String get langAr => 'Arabic';

  @override
  String get langZh => 'Chinese';

  @override
  String get langEs => 'Spanish';

  @override
  String get langPt => 'Portuguese';

  @override
  String get retry => 'Retry';

  @override
  String get more => 'More options';

  @override
  String get report => 'Report';

  @override
  String get reportTitle => 'Why are you reporting this?';

  @override
  String get reasonHarassment => 'Harassment or threats';

  @override
  String get reasonPrivacy => 'Shares private information';

  @override
  String get reasonSexual => 'Sexual or intimate content';

  @override
  String get reasonSpam => 'Spam or scam';

  @override
  String get reasonOther => 'Something else';

  @override
  String get reportSent => 'Report sent. Thank you.';

  @override
  String block(String name) {
    return 'Block $name';
  }

  @override
  String blocked(String name) {
    return '$name is blocked.';
  }

  @override
  String get errorNetwork => 'Can’t reach the server. Check your connection.';

  @override
  String get errorCredentials => 'Wrong email or password.';

  @override
  String get errorPermission => 'You don’t have access to this.';

  @override
  String get errorRateLimited => 'Too many requests. Try again later.';

  @override
  String get errorTranslation => 'Translation isn’t available right now.';

  @override
  String get errorTooLong => 'This text is too long.';

  @override
  String get errorUnknown => 'Something went wrong.';

  @override
  String get profileShortcuts => 'Shortcuts';

  @override
  String get activityTitle => 'My activity';

  @override
  String get activityPosts => 'My posts';

  @override
  String get activityPostsEmpty => 'You haven’t posted anything yet.';

  @override
  String get activityComments => 'My comments and replies';

  @override
  String get activityCommentsEmpty => 'You haven’t commented yet.';

  @override
  String activityOnPost(String post) {
    return 'On: $post';
  }

  @override
  String get activityContextUnavailable => 'a post you can no longer see';

  @override
  String get activityAnonymous => 'My anonymous activity';

  @override
  String get activityAnonymousPrivate =>
      'Private to you. Only you can see this list. It is never shown on your profile or to other students.';

  @override
  String get activityAnonymousEmpty =>
      'You haven’t taken part in an anonymous discussion yet.';

  @override
  String get activityAnonymousThread => 'Discussion you started';

  @override
  String get activityAnonymousComment => 'Your anonymous comment';

  @override
  String activityInDiscussion(String thread) {
    return 'In: $thread';
  }

  @override
  String voteScore(String score) {
    return 'Score: $score';
  }

  @override
  String get notFound => 'Page not found';

  @override
  String get askToChat => 'Ask to chat';

  @override
  String aliasSheetInfo(String alias) {
    return 'You both stay anonymous. $alias will only see your alias in this discussion, not your name.';
  }

  @override
  String get aliasIsYou => 'This is you.';

  @override
  String get openChat => 'Open chat';

  @override
  String aliasRequestSent(String alias) {
    return 'Request sent to $alias.';
  }

  @override
  String youAreAlias(String alias) {
    return 'You are $alias';
  }

  @override
  String closeFriendExplain(String alias) {
    return 'If $alias agrees, you will both see each other\'s real name and profile, and hear about each other\'s new posts. Names cannot be hidden again.';
  }

  @override
  String closeFriendAsked(String alias) {
    return 'You asked $alias to be close friends.';
  }

  @override
  String closeFriendRequest(String alias) {
    return '$alias wants to be close friends.';
  }

  @override
  String get notNow => 'Not now';

  @override
  String aliasRevealed(String alias, String name) {
    return '$alias is $name';
  }

  @override
  String get endChat => 'End chat';

  @override
  String endChatExplain(String alias) {
    return 'This chat disappears for you, and $alias can no longer write to you from this discussion.';
  }

  @override
  String get chatEnded => 'This chat has ended.';

  @override
  String get alreadyFriends => 'You are close friends.';

  @override
  String notifyFriendPost(String name) {
    return '$name published a new post.';
  }

  @override
  String get pushTitle => 'Notifications when the app is closed';

  @override
  String get pushOn =>
      'This device shows a notice when something new arrives. It never shows names or messages.';

  @override
  String get pushOff =>
      'Get a notice on this device when someone writes to you, even when Campus Connect is closed. It never shows names or messages.';

  @override
  String get pushInstall =>
      'On iPhone and iPad: open this site in Safari, tap Share, then Add to Home Screen. Open Campus Connect from there and come back to this page.';

  @override
  String get pushBlocked =>
      'Your browser is blocking notifications for this site. Allow them in the browser\'s settings.';

  @override
  String get pushUnsupported =>
      'This browser can\'t show notifications while the app is closed.';

  @override
  String get pushTurnOn => 'Turn on';

  @override
  String get pushTurnOff => 'Turn off';

  @override
  String get errorPushUnavailable =>
      'Couldn\'t turn on notifications. The browser\'s notification service may be blocked on this network. In mainland China, Chrome usually needs a VPN; Firefox may work without one.';

  @override
  String get copyText => 'Copy text';

  @override
  String get textCopied => 'Text copied.';

  @override
  String get errorGone => 'This is no longer available.';

  @override
  String addPhotos(int count) {
    return 'Add photos (up to $count)';
  }

  @override
  String get choosePhotos => 'Choose photos';

  @override
  String get takePhoto => 'Take a photo';

  @override
  String get removePhoto => 'Remove photo';

  @override
  String get photoUploading => 'Uploading photo';

  @override
  String get photo => 'Photo';

  @override
  String photoNumber(int number, int total) {
    return 'Photo $number of $total';
  }

  @override
  String get photoNotice =>
      'Location and camera details are removed from photos.';

  @override
  String get photoNoticeAnonymous =>
      'Location and camera details are removed, but what the photo shows can still reveal who you are.';

  @override
  String get errorPhotoUnreadable =>
      'A photo couldn’t be opened. Try a JPEG or PNG.';

  @override
  String get typing => 'Typing…';

  @override
  String get chatTheme => 'Chat theme';

  @override
  String get chatThemeInfo => 'Only you see it.';

  @override
  String get chatThemeCampus => 'Campus';

  @override
  String get chatThemeOcean => 'Ocean';

  @override
  String get chatThemeForest => 'Forest';

  @override
  String get chatThemeSunset => 'Sunset';

  @override
  String get chatThemeCandy => 'Candy';

  @override
  String get chatThemeLemon => 'Lemon';

  @override
  String get chatThemeLagoon => 'Lagoon';

  @override
  String get chatThemeNight => 'Night';

  @override
  String get voiceMessage => 'Voice message';

  @override
  String get voiceRecord => 'Record a voice message';

  @override
  String get voiceRecording => 'Recording…';

  @override
  String get voiceStop => 'Stop recording';

  @override
  String get voiceDelete => 'Delete recording';

  @override
  String get voicePlay => 'Play';

  @override
  String get voicePause => 'Pause';

  @override
  String get voiceNoticeAnonymous => 'Your voice can reveal who you are.';

  @override
  String get errorMicrophone =>
      'Campus Connect can’t use the microphone. Allow it in your browser’s settings and try again.';

  @override
  String get errorVoiceEmpty => 'Nothing was recorded. Try again.';

  @override
  String get errorVoiceGone =>
      'This recording is no longer available. Send it again.';

  @override
  String get errorVoiceUnplayable => 'This voice message can’t be played here.';

  @override
  String get errorVoiceFull =>
      'No space for voice messages right now. You can still send text.';

  @override
  String get errorPhotoFull =>
      'No space for more photos right now. You can still post text.';

  @override
  String get errorPhotoGone =>
      'A photo is no longer available. Remove it and add it again.';

  @override
  String get newestMessages => 'Newest messages';

  @override
  String get earlierMessage => 'Earlier message';

  @override
  String get edit => 'Edit';

  @override
  String get delete => 'Delete';

  @override
  String get edited => 'Edited';

  @override
  String get editWindow => 'You can edit for 5 minutes after posting.';

  @override
  String get deletePostTitle => 'Delete this post?';

  @override
  String get deletePostScope =>
      'All its comments and replies will be deleted too. This can’t be undone.';

  @override
  String get deleteThreadTitle => 'Delete this discussion?';

  @override
  String get deleteThreadScope =>
      'All its comments and replies will be deleted too. Private chats that started here stay. This can’t be undone.';

  @override
  String get deleteCommentTitle => 'Delete this comment?';

  @override
  String get deleteCommentScope =>
      'Replies from others stay, under a note that the comment was deleted. This can’t be undone.';

  @override
  String get deletedComment => 'This comment was deleted.';

  @override
  String get discussionDeleted => 'The discussion was deleted.';

  @override
  String get errorEditExpired => 'The 5 minutes for editing are over.';

  @override
  String get errorEditConflict =>
      'This was changed on another device. Close this window to see the latest version.';

  @override
  String get errorUnderReview =>
      'This can’t be deleted yet, because it or an answer to it was reported. You can delete it once the report has been reviewed.';

  @override
  String get updateReady => 'A new version is ready.';

  @override
  String get updateNow => 'Update';

  @override
  String get dayToday => 'Today';

  @override
  String get dayYesterday => 'Yesterday';

  @override
  String notifyMention(String name) {
    return '$name mentioned you in an anonymous discussion.';
  }

  @override
  String get errorTooManyMentions =>
      'You can mention at most 5 people in one comment.';

  @override
  String mentionUnknown(String names) {
    return '$names: nobody here by that name, so no one will be notified.';
  }

  @override
  String get mentionSuggestions => 'People you can mention';

  @override
  String get stickers => 'Stickers';

  @override
  String get sticker => 'Sticker';

  @override
  String get stickersPack => 'Campus';

  @override
  String get stickersMine => 'My stickers';

  @override
  String get stickersEdit => 'Edit';

  @override
  String get stickersDone => 'Done';

  @override
  String get stickersEmpty =>
      'Turn your own pictures into stickers. Only you can see this collection.';

  @override
  String get stickersEmptyHere =>
      'You have no stickers of your own yet. You can add some on the website.';

  @override
  String get stickerAdd => 'Add sticker';

  @override
  String get stickerAdding => 'Adding sticker';

  @override
  String get stickerAddTitle => 'Add this sticker?';

  @override
  String get stickerAddNote =>
      'Only you can see your collection. Others see a sticker when you send it. Moving pictures become still.';

  @override
  String get stickerRemove => 'Remove sticker';

  @override
  String get stickerRemoveTitle => 'Remove this sticker?';

  @override
  String get stickerRemoveNote =>
      'It disappears from your collection. Comments that already show it keep it.';

  @override
  String get stickerTakeOff => 'Don’t send this sticker';

  @override
  String get stickerNoticeAnonymous =>
      'Anyone who has seen this sticker from you before may guess who you are.';

  @override
  String get errorStickersFull =>
      'Your collection is full. Remove a sticker to add another.';

  @override
  String get errorStickerGone =>
      'This sticker is no longer in your collection. Choose another one.';

  @override
  String get stickerHello => 'Hello';

  @override
  String get stickerThanks => 'Thank you';

  @override
  String get stickerHaha => 'Laughing';

  @override
  String get stickerLove => 'In love';

  @override
  String get stickerCry => 'Crying';

  @override
  String get stickerWow => 'Surprised';

  @override
  String get stickerCheer => 'Cheering';

  @override
  String get stickerShy => 'Shy';

  @override
  String get stickerSleepy => 'Sleepy';

  @override
  String get stickerStudy => 'Studying';

  @override
  String get stickerNoodles => 'Eating noodles';

  @override
  String get stickerTea => 'Bubble tea';

  @override
  String get username => 'Username';

  @override
  String get usernameHelp =>
      '3–20 characters: a–z, 0–9 and _. Starts with a letter. You can’t change it later.';

  @override
  String get usernameAvailable => 'This username is available.';

  @override
  String get usernameTaken => 'This username is taken. Try another one.';

  @override
  String get usernameNotAllowed =>
      'This username can’t be used. Try another one.';

  @override
  String get usernameChecking => 'Checking…';

  @override
  String get usernameUnchecked =>
      'Couldn’t check it now. It’s checked again when you continue.';

  @override
  String get chooseUsername => 'Choose your username';

  @override
  String get chooseUsernameHelp =>
      'It’s shown as @username under your name, so nobody mixes you up with someone else of the same name. You choose it once.';

  @override
  String get editProfile => 'Edit profile';

  @override
  String get avatarChoose => 'Choose a picture';

  @override
  String get avatarRemove => 'Remove picture';

  @override
  String get avatar => 'Profile picture';

  @override
  String get avatarNotice =>
      'Students on your campus can see your picture. It never appears in anonymous discussions.';

  @override
  String get usernameLocked => 'Your username is permanent.';

  @override
  String get avatarNotSaved =>
      'Your name was saved, but the picture wasn’t. Try again.';

  @override
  String get adminTitle => 'Admin';

  @override
  String get adminOverview => 'Overview';

  @override
  String get adminUsers => 'Accounts';

  @override
  String get adminSignIns => 'Sign-ins';

  @override
  String get adminOnline => 'Live users';

  @override
  String get adminNow => 'Right now';

  @override
  String get adminRecent => 'In the last 15 minutes';

  @override
  String get adminRefresh => 'Refresh';

  @override
  String get adminTotal => 'Registered accounts';

  @override
  String get adminNew => 'New accounts';

  @override
  String get adminSignedIn => 'Accounts that signed in';

  @override
  String adminPeriod(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Last $days days',
    );
    return '$_temp0';
  }

  @override
  String get adminSearch => 'Search by email or username';

  @override
  String get adminCreated => 'Created';

  @override
  String get adminLastSignIn => 'Last sign-in';

  @override
  String get adminReverse => 'Reverse order';

  @override
  String get adminUnknown => 'Not available';

  @override
  String get adminNone => 'Nothing found';

  @override
  String adminRange(String from, String to, String total) {
    return '$from–$to of $total';
  }

  @override
  String get adminPrevious => 'Previous page';

  @override
  String get adminNext => 'Next page';

  @override
  String get adminHourNote => 'Times are rounded down to the hour.';

  @override
  String adminSince(String time) {
    return 'Complete since $time. Kept for 90 days.';
  }

  @override
  String get adminEarlier => 'Earlier, list incomplete';

  @override
  String get adminSucceeded => 'Signed in';

  @override
  String get interests => 'Interests';

  @override
  String get editInterests => 'Choose interests';

  @override
  String get interestsEmpty =>
      'Choose what you enjoy, so friends can find something in common.';

  @override
  String interestsHint(int max) {
    return 'Choose up to $max.';
  }

  @override
  String interestsChosen(int count, int max) {
    return '$count of $max chosen';
  }

  @override
  String get interestFootball => 'Football';

  @override
  String get interestBasketball => 'Basketball';

  @override
  String get interestBadminton => 'Badminton';

  @override
  String get interestRunning => 'Running';

  @override
  String get interestFitness => 'Fitness';

  @override
  String get interestSwimming => 'Swimming';

  @override
  String get interestHiking => 'Hiking';

  @override
  String get interestTravel => 'Travel';

  @override
  String get interestMusic => 'Music';

  @override
  String get interestSinging => 'Singing';

  @override
  String get interestDancing => 'Dancing';

  @override
  String get interestMovies => 'Movies';

  @override
  String get interestAnime => 'Anime';

  @override
  String get interestGaming => 'Gaming';

  @override
  String get interestBoardGames => 'Board games';

  @override
  String get interestReading => 'Reading';

  @override
  String get interestWriting => 'Writing';

  @override
  String get interestPhotography => 'Photography';

  @override
  String get interestArt => 'Art';

  @override
  String get interestCooking => 'Cooking';

  @override
  String get interestCoffee => 'Coffee';

  @override
  String get interestLanguages => 'Languages';

  @override
  String get interestTechnology => 'Technology';

  @override
  String get interestVolunteering => 'Volunteering';

  @override
  String get messageSent => 'Sent';

  @override
  String get messageDelivered => 'Delivered';

  @override
  String get messageRead => 'Read';

  @override
  String unreadMessages(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count unread messages',
      one: '$count unread message',
    );
    return '$_temp0';
  }

  @override
  String get groupCreate => 'Create a group';

  @override
  String get groupEdit => 'Edit group';

  @override
  String notifyGroupInvite(String name, String group) {
    return '$name invited you to the group $group.';
  }

  @override
  String notifyGroupComment(String name, String group) {
    return '$name commented on your post in $group.';
  }

  @override
  String notifyGroupReply(String name, String group) {
    return '$name replied to your comment in $group.';
  }

  @override
  String get groupInvitations => 'Invitations';

  @override
  String groupInvitedBy(String username) {
    return 'Invited by $username';
  }

  @override
  String get groupsDiscover => 'Discover groups';

  @override
  String get groupsSearch => 'Search public groups';

  @override
  String get groupsDiscoverEmpty => 'No other public groups found.';

  @override
  String get groupName => 'Group name';

  @override
  String get groupDescription => 'What is it about? (optional)';

  @override
  String get groupPublic => 'Public';

  @override
  String get groupPublicHint =>
      'Everyone on Campus Connect can find it and join.';

  @override
  String get groupRestricted => 'Invitation only';

  @override
  String get groupRestrictedHint =>
      'Only people you invite can see it and join. You can’t change this later.';

  @override
  String get groupRestrictedNeedsPermission =>
      'Only accounts approved by Campus Connect can create these groups.';

  @override
  String get groupMembers => 'Members';

  @override
  String groupMemberCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count members',
      one: '1 member',
    );
    return '$_temp0';
  }

  @override
  String get groupJoin => 'Join group';

  @override
  String get groupJoinExplained =>
      'Members can write with their username on the Official side, or under a name that changes every day on the Anonymous side. You see chat messages sent after you join, and all topics. Other members can see that you joined.';

  @override
  String get groupLeave => 'Leave group';

  @override
  String groupLeaveTitle(String group) {
    return 'Leave $group?';
  }

  @override
  String get groupLeaveBody =>
      'What you posted stays in the group. If you are the owner, another member becomes the owner. If you are the last member, the group is deleted.';

  @override
  String get groupDelete => 'Delete group';

  @override
  String groupDeleteTitle(String group) {
    return 'Delete $group?';
  }

  @override
  String get groupDeleteBody =>
      'All messages, topics and comments on both sides are deleted for everyone. This can’t be undone.';

  @override
  String get groupOfficial => 'Official';

  @override
  String get groupOfficialNotice =>
      'Your name and username are shown on everything you post here.';

  @override
  String get groupAnonymousNotice =>
      'Names here change every day at midnight, China time. Older posts and comments keep the name they were written with. Members and group admins can’t see who wrote something, but your writing style, details you share and small groups can give you away.';

  @override
  String groupAliasToday(String alias) {
    return 'Today you are $alias in everything you write here.';
  }

  @override
  String get groupAliasLater =>
      'You get a name for today when you write something.';

  @override
  String get groupPostAnonymous => 'New anonymous topic';

  @override
  String groupHintOfficial(String username) {
    return 'Posting as $username';
  }

  @override
  String get groupHintAnonymous => 'Write without showing your name';

  @override
  String get groupCommentAnonymous => 'Comment anonymously';

  @override
  String get groupOlder => 'Show older topics';

  @override
  String get groupRemoveScope => 'It disappears for everyone in the group.';

  @override
  String get groupInvite => 'Invite students';

  @override
  String get groupInviteHint =>
      'Usernames, separated by spaces or commas. Only the accounts you invite can use the invitation.';

  @override
  String get groupInviteSend => 'Send invitations';

  @override
  String groupInviteDone(String username) {
    return '$username is invited.';
  }

  @override
  String groupInviteMember(String username) {
    return '$username is already a member.';
  }

  @override
  String groupInviteUnknown(String username) {
    return '$username wasn’t found.';
  }

  @override
  String get groupInvitedList => 'Not joined yet';

  @override
  String get groupWithdraw => 'Withdraw';

  @override
  String get groupRoleOwner => 'Owner';

  @override
  String get groupRoleAdmin => 'Admin';

  @override
  String get groupRoleModerator => 'Moderator';

  @override
  String get groupRoleMember => 'Member';

  @override
  String groupMakeRole(String role) {
    return 'Change role to: $role';
  }

  @override
  String groupHandOverTitle(String name) {
    return 'Make $name the owner?';
  }

  @override
  String get groupHandOverBody =>
      'You become an admin and can’t take this back yourself.';

  @override
  String get groupRemoveMember => 'Remove from group';

  @override
  String groupRemoveMemberTitle(String name) {
    return 'Remove $name?';
  }

  @override
  String get groupRemoveMemberBody =>
      'They lose access to both sides and can only return when invited. What they posted stays.';

  @override
  String get groupsFind => 'Find a group';

  @override
  String get groupInfo => 'Group info';

  @override
  String get groupTopics => 'Topics';

  @override
  String get groupTopic => 'Topic';

  @override
  String get groupNewTopic => 'New topic';

  @override
  String get groupTopicsHint =>
      'One subject each, so it doesn’t get lost in the chat. Everyone in the group can see all topics.';

  @override
  String get groupTopicsEmpty => 'No topics yet.';

  @override
  String get groupWrite => 'Write to the group';

  @override
  String groupWritingAs(String name) {
    return 'Writing as $name';
  }

  @override
  String groupWritingHidden(String alias) {
    return 'Writing as $alias. Your name is hidden.';
  }

  @override
  String get groupChatNotice =>
      'You get a new name every day at midnight, China time. Group admins can remove messages but can’t see who wrote them.';

  @override
  String get groupWarningTitle => 'Before you write anonymously';

  @override
  String get groupWarningBody =>
      'The app hides your name and account here, also from group admins. People can still recognise you by how you write, what you tell, when you write, what a photo shows, or because the group is small. Campus Connect itself can still find the account, for example after a serious report.';

  @override
  String get groupWarningOk => 'I understand';

  @override
  String get groupMute => 'Mute this group';

  @override
  String get groupMuteHint =>
      'No notifications from the chat. Invitations and answers to your topics still come.';

  @override
  String get groupMuted => 'Muted';

  @override
  String get groupOlderMessages => 'Show older messages';

  @override
  String get deleteMessageTitle => 'Delete this message?';

  @override
  String get groupAnonymousAlways =>
      'Every group has an Anonymous chat. It can’t be turned off. Admins can remove a message, but never see who wrote it.';

  @override
  String notifyGroupMessage(String group) {
    return 'New messages in $group';
  }

  @override
  String notifyGroupAnonymousMessage(String group) {
    return 'New anonymous messages in $group';
  }

  @override
  String get messagesAdd => 'Create or find a group';
}
