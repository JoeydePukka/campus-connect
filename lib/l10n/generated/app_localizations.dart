import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_en.dart';
import 'app_localizations_es.dart';
import 'app_localizations_fr.dart';
import 'app_localizations_pt.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('en'),
    Locale('es'),
    Locale('fr'),
    Locale('pt'),
    Locale('zh'),
  ];

  /// No description provided for @tagline.
  ///
  /// In en, this message translates to:
  /// **'One platform. Every campus.'**
  String get tagline;

  /// No description provided for @welcomeHeadline.
  ///
  /// In en, this message translates to:
  /// **'Your campus. Your people. Your space.'**
  String get welcomeHeadline;

  /// No description provided for @navHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// No description provided for @navAnonymous.
  ///
  /// In en, this message translates to:
  /// **'Anonymous'**
  String get navAnonymous;

  /// No description provided for @navMessages.
  ///
  /// In en, this message translates to:
  /// **'Messages'**
  String get navMessages;

  /// No description provided for @navProfile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get navProfile;

  /// No description provided for @navSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get navSettings;

  /// No description provided for @devBanner.
  ///
  /// In en, this message translates to:
  /// **'Development data. Nothing here is real or saved.'**
  String get devBanner;

  /// No description provided for @notConfiguredTitle.
  ///
  /// In en, this message translates to:
  /// **'Backend not configured'**
  String get notConfiguredTitle;

  /// No description provided for @notConfiguredBody.
  ///
  /// In en, this message translates to:
  /// **'This build has no server connection. See the README for setup steps.'**
  String get notConfiguredBody;

  /// No description provided for @chooseLanguage.
  ///
  /// In en, this message translates to:
  /// **'Choose your language'**
  String get chooseLanguage;

  /// No description provided for @chooseLanguageHint.
  ///
  /// In en, this message translates to:
  /// **'This changes the app’s interface. You can write in any language.'**
  String get chooseLanguageHint;

  /// No description provided for @continueLabel.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueLabel;

  /// No description provided for @signIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signIn;

  /// No description provided for @signUp.
  ///
  /// In en, this message translates to:
  /// **'Create account'**
  String get signUp;

  /// No description provided for @signOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get signOut;

  /// No description provided for @haveAccount.
  ///
  /// In en, this message translates to:
  /// **'I already have an account'**
  String get haveAccount;

  /// No description provided for @needAccount.
  ///
  /// In en, this message translates to:
  /// **'I’m new here'**
  String get needAccount;

  /// No description provided for @email.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get email;

  /// No description provided for @password.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// No description provided for @displayName.
  ///
  /// In en, this message translates to:
  /// **'Display name'**
  String get displayName;

  /// No description provided for @invalidEmail.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid email address.'**
  String get invalidEmail;

  /// No description provided for @passwordTooShort.
  ///
  /// In en, this message translates to:
  /// **'Use at least 8 characters.'**
  String get passwordTooShort;

  /// No description provided for @fieldRequired.
  ///
  /// In en, this message translates to:
  /// **'This field is required.'**
  String get fieldRequired;

  /// No description provided for @forgotPassword.
  ///
  /// In en, this message translates to:
  /// **'Forgot your password?'**
  String get forgotPassword;

  /// No description provided for @forgotPasswordHelp.
  ///
  /// In en, this message translates to:
  /// **'Enter your email. We’ll send you a link to choose a new password.'**
  String get forgotPasswordHelp;

  /// No description provided for @sendResetLink.
  ///
  /// In en, this message translates to:
  /// **'Send link'**
  String get sendResetLink;

  /// No description provided for @resetLinkSent.
  ///
  /// In en, this message translates to:
  /// **'If this address has an account, a link is on its way. Check your spam folder too. If the link can’t be tapped there, mark the email as not spam first.'**
  String get resetLinkSent;

  /// No description provided for @backToSignIn.
  ///
  /// In en, this message translates to:
  /// **'Back to sign in'**
  String get backToSignIn;

  /// No description provided for @newPasswordTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose a new password'**
  String get newPasswordTitle;

  /// No description provided for @newPassword.
  ///
  /// In en, this message translates to:
  /// **'New password'**
  String get newPassword;

  /// No description provided for @repeatPassword.
  ///
  /// In en, this message translates to:
  /// **'Repeat the new password'**
  String get repeatPassword;

  /// No description provided for @passwordsDiffer.
  ///
  /// In en, this message translates to:
  /// **'The passwords don’t match.'**
  String get passwordsDiffer;

  /// No description provided for @savePassword.
  ///
  /// In en, this message translates to:
  /// **'Save password'**
  String get savePassword;

  /// No description provided for @samePassword.
  ///
  /// In en, this message translates to:
  /// **'Choose a password that is different from your old one.'**
  String get samePassword;

  /// No description provided for @linkExpired.
  ///
  /// In en, this message translates to:
  /// **'This link no longer works. Sign in, or ask for a new password link.'**
  String get linkExpired;

  /// No description provided for @confirmEmail.
  ///
  /// In en, this message translates to:
  /// **'Check your email to confirm your account, then sign in.'**
  String get confirmEmail;

  /// No description provided for @checkEmailTitle.
  ///
  /// In en, this message translates to:
  /// **'Check your email'**
  String get checkEmailTitle;

  /// No description provided for @checkEmailBody.
  ///
  /// In en, this message translates to:
  /// **'We sent a code to the address below. Type it here to confirm your account.'**
  String get checkEmailBody;

  /// No description provided for @checkEmailSpam.
  ///
  /// In en, this message translates to:
  /// **'Can’t find it? Look in your spam or junk folder. It can take a few minutes.'**
  String get checkEmailSpam;

  /// No description provided for @checkEmailAgain.
  ///
  /// In en, this message translates to:
  /// **'Send it again'**
  String get checkEmailAgain;

  /// No description provided for @checkEmailSent.
  ///
  /// In en, this message translates to:
  /// **'Sent again. Only the newest code works.'**
  String get checkEmailSent;

  /// No description provided for @checkEmailCode.
  ///
  /// In en, this message translates to:
  /// **'Code from the email'**
  String get checkEmailCode;

  /// No description provided for @checkEmailConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get checkEmailConfirm;

  /// No description provided for @codeWrong.
  ///
  /// In en, this message translates to:
  /// **'This code is wrong or too old. Check it, or send a new one.'**
  String get codeWrong;

  /// No description provided for @checkEmailDone.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get checkEmailDone;

  /// No description provided for @unofficialNotice.
  ///
  /// In en, this message translates to:
  /// **'A student community project. Not an official Shaoxing University service.'**
  String get unofficialNotice;

  /// No description provided for @composerHint.
  ///
  /// In en, this message translates to:
  /// **'What’s happening on campus?'**
  String get composerHint;

  /// No description provided for @newPost.
  ///
  /// In en, this message translates to:
  /// **'New post'**
  String get newPost;

  /// No description provided for @publish.
  ///
  /// In en, this message translates to:
  /// **'Post'**
  String get publish;

  /// No description provided for @emptyFeed.
  ///
  /// In en, this message translates to:
  /// **'No posts yet. Start the conversation.'**
  String get emptyFeed;

  /// No description provided for @commentsTitle.
  ///
  /// In en, this message translates to:
  /// **'Comments'**
  String get commentsTitle;

  /// No description provided for @commentHint.
  ///
  /// In en, this message translates to:
  /// **'Write a comment'**
  String get commentHint;

  /// No description provided for @replyingTo.
  ///
  /// In en, this message translates to:
  /// **'Replying to {name}'**
  String replyingTo(String name);

  /// No description provided for @reply.
  ///
  /// In en, this message translates to:
  /// **'Reply'**
  String get reply;

  /// No description provided for @send.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get send;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @emptyComments.
  ///
  /// In en, this message translates to:
  /// **'No comments yet.'**
  String get emptyComments;

  /// No description provided for @commentCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No comments} one{{count} comment} other{{count} comments}}'**
  String commentCount(int count);

  /// No description provided for @upvote.
  ///
  /// In en, this message translates to:
  /// **'Upvote'**
  String get upvote;

  /// No description provided for @downvote.
  ///
  /// In en, this message translates to:
  /// **'Downvote'**
  String get downvote;

  /// No description provided for @anonymousTitle.
  ///
  /// In en, this message translates to:
  /// **'Anonymous discussions'**
  String get anonymousTitle;

  /// No description provided for @anonymousHint.
  ///
  /// In en, this message translates to:
  /// **'Start an anonymous discussion'**
  String get anonymousHint;

  /// No description provided for @newDiscussion.
  ///
  /// In en, this message translates to:
  /// **'New discussion'**
  String get newDiscussion;

  /// No description provided for @anonymousNotice.
  ///
  /// In en, this message translates to:
  /// **'Other students only see an alias that is different in each discussion. Authorised moderators can still act on abuse. Tap an alias to ask for a private chat.'**
  String get anonymousNotice;

  /// No description provided for @emptyAnonymous.
  ///
  /// In en, this message translates to:
  /// **'No discussions yet.'**
  String get emptyAnonymous;

  /// No description provided for @originalPoster.
  ///
  /// In en, this message translates to:
  /// **'Author'**
  String get originalPoster;

  /// No description provided for @you.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get you;

  /// No description provided for @messagesTitle.
  ///
  /// In en, this message translates to:
  /// **'Messages'**
  String get messagesTitle;

  /// No description provided for @messageHint.
  ///
  /// In en, this message translates to:
  /// **'Write a message'**
  String get messageHint;

  /// No description provided for @emptyConversations.
  ///
  /// In en, this message translates to:
  /// **'No conversations yet.'**
  String get emptyConversations;

  /// No description provided for @emptyMessages.
  ///
  /// In en, this message translates to:
  /// **'Say hello.'**
  String get emptyMessages;

  /// No description provided for @selectConversation.
  ///
  /// In en, this message translates to:
  /// **'Select a conversation'**
  String get selectConversation;

  /// No description provided for @conversationRequest.
  ///
  /// In en, this message translates to:
  /// **'{name} wants to chat with you.'**
  String conversationRequest(String name);

  /// No description provided for @requestPending.
  ///
  /// In en, this message translates to:
  /// **'Waiting for {name} to accept.'**
  String requestPending(String name);

  /// No description provided for @accept.
  ///
  /// In en, this message translates to:
  /// **'Accept'**
  String get accept;

  /// No description provided for @messageAuthor.
  ///
  /// In en, this message translates to:
  /// **'Message'**
  String get messageAuthor;

  /// No description provided for @friendsTitle.
  ///
  /// In en, this message translates to:
  /// **'Close friends'**
  String get friendsTitle;

  /// No description provided for @friendsIncoming.
  ///
  /// In en, this message translates to:
  /// **'Requests for you'**
  String get friendsIncoming;

  /// No description provided for @friendsOutgoing.
  ///
  /// In en, this message translates to:
  /// **'Sent requests'**
  String get friendsOutgoing;

  /// No description provided for @friendsAccepted.
  ///
  /// In en, this message translates to:
  /// **'My close friends'**
  String get friendsAccepted;

  /// No description provided for @friendsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No close friends or requests yet. Tap a student\'s name on a post to send a request.'**
  String get friendsEmpty;

  /// No description provided for @addFriend.
  ///
  /// In en, this message translates to:
  /// **'Add as close friend'**
  String get addFriend;

  /// No description provided for @friendRequestSent.
  ///
  /// In en, this message translates to:
  /// **'Close friend request sent to {name}.'**
  String friendRequestSent(String name);

  /// No description provided for @friendRequestFrom.
  ///
  /// In en, this message translates to:
  /// **'{name} wants to be close friends.'**
  String friendRequestFrom(String name);

  /// No description provided for @decline.
  ///
  /// In en, this message translates to:
  /// **'Decline'**
  String get decline;

  /// No description provided for @cancelRequest.
  ///
  /// In en, this message translates to:
  /// **'Cancel request'**
  String get cancelRequest;

  /// No description provided for @notificationsTitle.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notificationsTitle;

  /// No description provided for @notificationsEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing new yet.'**
  String get notificationsEmpty;

  /// No description provided for @notifyComment.
  ///
  /// In en, this message translates to:
  /// **'{name} commented on your post.'**
  String notifyComment(String name);

  /// No description provided for @notifyReply.
  ///
  /// In en, this message translates to:
  /// **'{name} replied to your comment.'**
  String notifyReply(String name);

  /// No description provided for @notifyLike.
  ///
  /// In en, this message translates to:
  /// **'{name} upvoted your post.'**
  String notifyLike(String name);

  /// No description provided for @notifyFriendAccepted.
  ///
  /// In en, this message translates to:
  /// **'{name} is now your close friend.'**
  String notifyFriendAccepted(String name);

  /// No description provided for @notifyChatAccepted.
  ///
  /// In en, this message translates to:
  /// **'{name} accepted your chat request.'**
  String notifyChatAccepted(String name);

  /// No description provided for @notifyMessage.
  ///
  /// In en, this message translates to:
  /// **'{name} sent you a message.'**
  String notifyMessage(String name);

  /// No description provided for @profileTitle.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get profileTitle;

  /// No description provided for @bio.
  ///
  /// In en, this message translates to:
  /// **'About me'**
  String get bio;

  /// No description provided for @bioEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing here yet.'**
  String get bioEmpty;

  /// No description provided for @editBio.
  ///
  /// In en, this message translates to:
  /// **'Edit bio'**
  String get editBio;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @appearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get appearance;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @translationPrivacyTitle.
  ///
  /// In en, this message translates to:
  /// **'About translation'**
  String get translationPrivacyTitle;

  /// No description provided for @translationPrivacyBody.
  ///
  /// In en, this message translates to:
  /// **'Content is translated only when someone taps Translate. The text is then sent from our server to the translation service. Private messages are sent only to a translation service we run ourselves.'**
  String get translationPrivacyBody;

  /// Short button on a post. Screen readers get translateTo instead.
  ///
  /// In en, this message translates to:
  /// **'Translate'**
  String get translate;

  /// No description provided for @translateTo.
  ///
  /// In en, this message translates to:
  /// **'Translate to {language}'**
  String translateTo(String language);

  /// No description provided for @translationPrivacyOnDevice.
  ///
  /// In en, this message translates to:
  /// **'Content is translated only when you tap Translate. It happens on your own device, so the text is not sent to any translation service. The first time you use a language, 25 to 75 MB of language files are downloaded and kept in your browser. Use Wi‑Fi if you can.'**
  String get translationPrivacyOnDevice;

  /// No description provided for @translatingOnDevice.
  ///
  /// In en, this message translates to:
  /// **'Translating… The first time takes longer, while language files download.'**
  String get translatingOnDevice;

  /// No description provided for @translating.
  ///
  /// In en, this message translates to:
  /// **'Translating…'**
  String get translating;

  /// No description provided for @translatedFrom.
  ///
  /// In en, this message translates to:
  /// **'Translated from {language}'**
  String translatedFrom(String language);

  /// No description provided for @translatedLabel.
  ///
  /// In en, this message translates to:
  /// **'Translated'**
  String get translatedLabel;

  /// No description provided for @originalLabel.
  ///
  /// In en, this message translates to:
  /// **'Original'**
  String get originalLabel;

  /// No description provided for @showOriginal.
  ///
  /// In en, this message translates to:
  /// **'Show original'**
  String get showOriginal;

  /// No description provided for @seeTranslation.
  ///
  /// In en, this message translates to:
  /// **'See translation'**
  String get seeTranslation;

  /// No description provided for @alreadyInLanguage.
  ///
  /// In en, this message translates to:
  /// **'Already in {language}.'**
  String alreadyInLanguage(String language);

  /// No description provided for @langEn.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get langEn;

  /// No description provided for @langFr.
  ///
  /// In en, this message translates to:
  /// **'French'**
  String get langFr;

  /// No description provided for @langAr.
  ///
  /// In en, this message translates to:
  /// **'Arabic'**
  String get langAr;

  /// No description provided for @langZh.
  ///
  /// In en, this message translates to:
  /// **'Chinese'**
  String get langZh;

  /// No description provided for @langEs.
  ///
  /// In en, this message translates to:
  /// **'Spanish'**
  String get langEs;

  /// No description provided for @langPt.
  ///
  /// In en, this message translates to:
  /// **'Portuguese'**
  String get langPt;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @more.
  ///
  /// In en, this message translates to:
  /// **'More options'**
  String get more;

  /// No description provided for @report.
  ///
  /// In en, this message translates to:
  /// **'Report'**
  String get report;

  /// No description provided for @reportTitle.
  ///
  /// In en, this message translates to:
  /// **'Why are you reporting this?'**
  String get reportTitle;

  /// No description provided for @reasonHarassment.
  ///
  /// In en, this message translates to:
  /// **'Harassment or threats'**
  String get reasonHarassment;

  /// No description provided for @reasonPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Shares private information'**
  String get reasonPrivacy;

  /// No description provided for @reasonSexual.
  ///
  /// In en, this message translates to:
  /// **'Sexual or intimate content'**
  String get reasonSexual;

  /// No description provided for @reasonSpam.
  ///
  /// In en, this message translates to:
  /// **'Spam or scam'**
  String get reasonSpam;

  /// No description provided for @reasonOther.
  ///
  /// In en, this message translates to:
  /// **'Something else'**
  String get reasonOther;

  /// No description provided for @reportSent.
  ///
  /// In en, this message translates to:
  /// **'Report sent. Thank you.'**
  String get reportSent;

  /// No description provided for @block.
  ///
  /// In en, this message translates to:
  /// **'Block {name}'**
  String block(String name);

  /// No description provided for @blocked.
  ///
  /// In en, this message translates to:
  /// **'{name} is blocked.'**
  String blocked(String name);

  /// No description provided for @errorNetwork.
  ///
  /// In en, this message translates to:
  /// **'Can’t reach the server. Check your connection.'**
  String get errorNetwork;

  /// No description provided for @errorCredentials.
  ///
  /// In en, this message translates to:
  /// **'Wrong email or password.'**
  String get errorCredentials;

  /// No description provided for @errorPermission.
  ///
  /// In en, this message translates to:
  /// **'You don’t have access to this.'**
  String get errorPermission;

  /// No description provided for @errorRateLimited.
  ///
  /// In en, this message translates to:
  /// **'Too many requests. Try again later.'**
  String get errorRateLimited;

  /// No description provided for @errorTranslation.
  ///
  /// In en, this message translates to:
  /// **'Translation isn’t available right now.'**
  String get errorTranslation;

  /// No description provided for @errorTooLong.
  ///
  /// In en, this message translates to:
  /// **'This text is too long.'**
  String get errorTooLong;

  /// No description provided for @errorUnknown.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong.'**
  String get errorUnknown;

  /// No description provided for @profileShortcuts.
  ///
  /// In en, this message translates to:
  /// **'Shortcuts'**
  String get profileShortcuts;

  /// No description provided for @activityTitle.
  ///
  /// In en, this message translates to:
  /// **'My activity'**
  String get activityTitle;

  /// No description provided for @activityPosts.
  ///
  /// In en, this message translates to:
  /// **'My posts'**
  String get activityPosts;

  /// No description provided for @activityPostsEmpty.
  ///
  /// In en, this message translates to:
  /// **'You haven’t posted anything yet.'**
  String get activityPostsEmpty;

  /// No description provided for @activityComments.
  ///
  /// In en, this message translates to:
  /// **'My comments and replies'**
  String get activityComments;

  /// No description provided for @activityCommentsEmpty.
  ///
  /// In en, this message translates to:
  /// **'You haven’t commented yet.'**
  String get activityCommentsEmpty;

  /// No description provided for @activityOnPost.
  ///
  /// In en, this message translates to:
  /// **'On: {post}'**
  String activityOnPost(String post);

  /// No description provided for @activityContextUnavailable.
  ///
  /// In en, this message translates to:
  /// **'a post you can no longer see'**
  String get activityContextUnavailable;

  /// No description provided for @activityAnonymous.
  ///
  /// In en, this message translates to:
  /// **'My anonymous activity'**
  String get activityAnonymous;

  /// No description provided for @activityAnonymousPrivate.
  ///
  /// In en, this message translates to:
  /// **'Private to you. Only you can see this list. It is never shown on your profile or to other students.'**
  String get activityAnonymousPrivate;

  /// No description provided for @activityAnonymousEmpty.
  ///
  /// In en, this message translates to:
  /// **'You haven’t taken part in an anonymous discussion yet.'**
  String get activityAnonymousEmpty;

  /// No description provided for @activityAnonymousThread.
  ///
  /// In en, this message translates to:
  /// **'Discussion you started'**
  String get activityAnonymousThread;

  /// No description provided for @activityAnonymousComment.
  ///
  /// In en, this message translates to:
  /// **'Your anonymous comment'**
  String get activityAnonymousComment;

  /// No description provided for @activityInDiscussion.
  ///
  /// In en, this message translates to:
  /// **'In: {thread}'**
  String activityInDiscussion(String thread);

  /// No description provided for @voteScore.
  ///
  /// In en, this message translates to:
  /// **'Score: {score}'**
  String voteScore(String score);

  /// No description provided for @notFound.
  ///
  /// In en, this message translates to:
  /// **'Page not found'**
  String get notFound;

  /// No description provided for @askToChat.
  ///
  /// In en, this message translates to:
  /// **'Ask to chat'**
  String get askToChat;

  /// No description provided for @aliasSheetInfo.
  ///
  /// In en, this message translates to:
  /// **'You both stay anonymous. {alias} will only see your alias in this discussion, not your name.'**
  String aliasSheetInfo(String alias);

  /// No description provided for @aliasIsYou.
  ///
  /// In en, this message translates to:
  /// **'This is you.'**
  String get aliasIsYou;

  /// No description provided for @openChat.
  ///
  /// In en, this message translates to:
  /// **'Open chat'**
  String get openChat;

  /// No description provided for @aliasRequestSent.
  ///
  /// In en, this message translates to:
  /// **'Request sent to {alias}.'**
  String aliasRequestSent(String alias);

  /// No description provided for @youAreAlias.
  ///
  /// In en, this message translates to:
  /// **'You are {alias}'**
  String youAreAlias(String alias);

  /// No description provided for @closeFriendExplain.
  ///
  /// In en, this message translates to:
  /// **'If {alias} agrees, you will both see each other\'s real name and profile, and hear about each other\'s new posts. Names cannot be hidden again.'**
  String closeFriendExplain(String alias);

  /// No description provided for @closeFriendAsked.
  ///
  /// In en, this message translates to:
  /// **'You asked {alias} to be close friends.'**
  String closeFriendAsked(String alias);

  /// No description provided for @closeFriendRequest.
  ///
  /// In en, this message translates to:
  /// **'{alias} wants to be close friends.'**
  String closeFriendRequest(String alias);

  /// No description provided for @notNow.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get notNow;

  /// No description provided for @aliasRevealed.
  ///
  /// In en, this message translates to:
  /// **'{alias} is {name}'**
  String aliasRevealed(String alias, String name);

  /// No description provided for @endChat.
  ///
  /// In en, this message translates to:
  /// **'End chat'**
  String get endChat;

  /// No description provided for @endChatExplain.
  ///
  /// In en, this message translates to:
  /// **'This chat disappears for you, and {alias} can no longer write to you from this discussion.'**
  String endChatExplain(String alias);

  /// No description provided for @chatEnded.
  ///
  /// In en, this message translates to:
  /// **'This chat has ended.'**
  String get chatEnded;

  /// No description provided for @alreadyFriends.
  ///
  /// In en, this message translates to:
  /// **'You are close friends.'**
  String get alreadyFriends;

  /// No description provided for @notifyFriendPost.
  ///
  /// In en, this message translates to:
  /// **'{name} published a new post.'**
  String notifyFriendPost(String name);

  /// No description provided for @pushTitle.
  ///
  /// In en, this message translates to:
  /// **'Notifications when the app is closed'**
  String get pushTitle;

  /// No description provided for @pushOn.
  ///
  /// In en, this message translates to:
  /// **'This device shows a notice when something new arrives. It never shows names or messages.'**
  String get pushOn;

  /// No description provided for @pushOff.
  ///
  /// In en, this message translates to:
  /// **'Get a notice on this device when someone writes to you, even when Campus Connect is closed. It never shows names or messages.'**
  String get pushOff;

  /// No description provided for @pushInstall.
  ///
  /// In en, this message translates to:
  /// **'On iPhone and iPad: open this site in Safari, tap Share, then Add to Home Screen. Open Campus Connect from there and come back to this page.'**
  String get pushInstall;

  /// No description provided for @pushBlocked.
  ///
  /// In en, this message translates to:
  /// **'Your browser is blocking notifications for this site. Allow them in the browser\'s settings.'**
  String get pushBlocked;

  /// No description provided for @pushUnsupported.
  ///
  /// In en, this message translates to:
  /// **'This browser can\'t show notifications while the app is closed.'**
  String get pushUnsupported;

  /// No description provided for @pushTurnOn.
  ///
  /// In en, this message translates to:
  /// **'Turn on'**
  String get pushTurnOn;

  /// No description provided for @pushTurnOff.
  ///
  /// In en, this message translates to:
  /// **'Turn off'**
  String get pushTurnOff;

  /// No description provided for @errorPushUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t turn on notifications. The browser\'s notification service may be blocked on this network. In mainland China, Chrome usually needs a VPN; Firefox may work without one.'**
  String get errorPushUnavailable;

  /// No description provided for @copyText.
  ///
  /// In en, this message translates to:
  /// **'Copy text'**
  String get copyText;

  /// No description provided for @textCopied.
  ///
  /// In en, this message translates to:
  /// **'Text copied.'**
  String get textCopied;

  /// No description provided for @errorGone.
  ///
  /// In en, this message translates to:
  /// **'This is no longer available.'**
  String get errorGone;

  /// No description provided for @addPhotos.
  ///
  /// In en, this message translates to:
  /// **'Add photos (up to {count})'**
  String addPhotos(int count);

  /// No description provided for @choosePhotos.
  ///
  /// In en, this message translates to:
  /// **'Choose photos'**
  String get choosePhotos;

  /// No description provided for @takePhoto.
  ///
  /// In en, this message translates to:
  /// **'Take a photo'**
  String get takePhoto;

  /// No description provided for @removePhoto.
  ///
  /// In en, this message translates to:
  /// **'Remove photo'**
  String get removePhoto;

  /// No description provided for @photoUploading.
  ///
  /// In en, this message translates to:
  /// **'Uploading photo'**
  String get photoUploading;

  /// No description provided for @photo.
  ///
  /// In en, this message translates to:
  /// **'Photo'**
  String get photo;

  /// No description provided for @photoNumber.
  ///
  /// In en, this message translates to:
  /// **'Photo {number} of {total}'**
  String photoNumber(int number, int total);

  /// No description provided for @photoNotice.
  ///
  /// In en, this message translates to:
  /// **'Location and camera details are removed from photos.'**
  String get photoNotice;

  /// No description provided for @photoNoticeAnonymous.
  ///
  /// In en, this message translates to:
  /// **'Location and camera details are removed, but what the photo shows can still reveal who you are.'**
  String get photoNoticeAnonymous;

  /// No description provided for @errorPhotoUnreadable.
  ///
  /// In en, this message translates to:
  /// **'A photo couldn’t be opened. Try a JPEG or PNG.'**
  String get errorPhotoUnreadable;

  /// No description provided for @typing.
  ///
  /// In en, this message translates to:
  /// **'Typing…'**
  String get typing;

  /// No description provided for @chatTheme.
  ///
  /// In en, this message translates to:
  /// **'Chat theme'**
  String get chatTheme;

  /// No description provided for @chatThemeInfo.
  ///
  /// In en, this message translates to:
  /// **'Only you see it.'**
  String get chatThemeInfo;

  /// No description provided for @chatThemeCampus.
  ///
  /// In en, this message translates to:
  /// **'Campus'**
  String get chatThemeCampus;

  /// No description provided for @chatThemeOcean.
  ///
  /// In en, this message translates to:
  /// **'Ocean'**
  String get chatThemeOcean;

  /// No description provided for @chatThemeForest.
  ///
  /// In en, this message translates to:
  /// **'Forest'**
  String get chatThemeForest;

  /// No description provided for @chatThemeSunset.
  ///
  /// In en, this message translates to:
  /// **'Sunset'**
  String get chatThemeSunset;

  /// No description provided for @chatThemeCandy.
  ///
  /// In en, this message translates to:
  /// **'Candy'**
  String get chatThemeCandy;

  /// No description provided for @chatThemeLemon.
  ///
  /// In en, this message translates to:
  /// **'Lemon'**
  String get chatThemeLemon;

  /// No description provided for @chatThemeLagoon.
  ///
  /// In en, this message translates to:
  /// **'Lagoon'**
  String get chatThemeLagoon;

  /// No description provided for @chatThemeNight.
  ///
  /// In en, this message translates to:
  /// **'Night'**
  String get chatThemeNight;

  /// No description provided for @voiceMessage.
  ///
  /// In en, this message translates to:
  /// **'Voice message'**
  String get voiceMessage;

  /// No description provided for @voiceRecord.
  ///
  /// In en, this message translates to:
  /// **'Record a voice message'**
  String get voiceRecord;

  /// No description provided for @voiceRecording.
  ///
  /// In en, this message translates to:
  /// **'Recording…'**
  String get voiceRecording;

  /// No description provided for @voiceStop.
  ///
  /// In en, this message translates to:
  /// **'Stop recording'**
  String get voiceStop;

  /// No description provided for @voiceDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete recording'**
  String get voiceDelete;

  /// No description provided for @voicePlay.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get voicePlay;

  /// No description provided for @voicePause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get voicePause;

  /// No description provided for @voiceNoticeAnonymous.
  ///
  /// In en, this message translates to:
  /// **'Your voice can reveal who you are.'**
  String get voiceNoticeAnonymous;

  /// No description provided for @errorMicrophone.
  ///
  /// In en, this message translates to:
  /// **'Campus Connect can’t use the microphone. Allow it in your browser’s settings and try again.'**
  String get errorMicrophone;

  /// No description provided for @errorVoiceEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing was recorded. Try again.'**
  String get errorVoiceEmpty;

  /// No description provided for @errorVoiceGone.
  ///
  /// In en, this message translates to:
  /// **'This recording is no longer available. Send it again.'**
  String get errorVoiceGone;

  /// No description provided for @errorVoiceUnplayable.
  ///
  /// In en, this message translates to:
  /// **'This voice message can’t be played here.'**
  String get errorVoiceUnplayable;

  /// No description provided for @errorVoiceFull.
  ///
  /// In en, this message translates to:
  /// **'No space for voice messages right now. You can still send text.'**
  String get errorVoiceFull;

  /// No description provided for @errorPhotoFull.
  ///
  /// In en, this message translates to:
  /// **'No space for more photos right now. You can still post text.'**
  String get errorPhotoFull;

  /// No description provided for @errorPhotoGone.
  ///
  /// In en, this message translates to:
  /// **'A photo is no longer available. Remove it and add it again.'**
  String get errorPhotoGone;

  /// No description provided for @newestMessages.
  ///
  /// In en, this message translates to:
  /// **'Newest messages'**
  String get newestMessages;

  /// No description provided for @earlierMessage.
  ///
  /// In en, this message translates to:
  /// **'Earlier message'**
  String get earlierMessage;

  /// No description provided for @edit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @edited.
  ///
  /// In en, this message translates to:
  /// **'Edited'**
  String get edited;

  /// No description provided for @editWindow.
  ///
  /// In en, this message translates to:
  /// **'You can edit for 5 minutes after posting.'**
  String get editWindow;

  /// No description provided for @deletePostTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this post?'**
  String get deletePostTitle;

  /// No description provided for @deletePostScope.
  ///
  /// In en, this message translates to:
  /// **'All its comments and replies will be deleted too. This can’t be undone.'**
  String get deletePostScope;

  /// No description provided for @deleteThreadTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this discussion?'**
  String get deleteThreadTitle;

  /// No description provided for @deleteThreadScope.
  ///
  /// In en, this message translates to:
  /// **'All its comments and replies will be deleted too. Private chats that started here stay. This can’t be undone.'**
  String get deleteThreadScope;

  /// No description provided for @deleteCommentTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this comment?'**
  String get deleteCommentTitle;

  /// No description provided for @deleteCommentScope.
  ///
  /// In en, this message translates to:
  /// **'Replies from others stay, under a note that the comment was deleted. This can’t be undone.'**
  String get deleteCommentScope;

  /// No description provided for @deletedComment.
  ///
  /// In en, this message translates to:
  /// **'This comment was deleted.'**
  String get deletedComment;

  /// No description provided for @discussionDeleted.
  ///
  /// In en, this message translates to:
  /// **'The discussion was deleted.'**
  String get discussionDeleted;

  /// No description provided for @errorEditExpired.
  ///
  /// In en, this message translates to:
  /// **'The 5 minutes for editing are over.'**
  String get errorEditExpired;

  /// No description provided for @errorEditConflict.
  ///
  /// In en, this message translates to:
  /// **'This was changed on another device. Close this window to see the latest version.'**
  String get errorEditConflict;

  /// No description provided for @errorUnderReview.
  ///
  /// In en, this message translates to:
  /// **'This can’t be deleted yet, because it or an answer to it was reported. You can delete it once the report has been reviewed.'**
  String get errorUnderReview;

  /// No description provided for @updateReady.
  ///
  /// In en, this message translates to:
  /// **'A new version is ready.'**
  String get updateReady;

  /// No description provided for @updateNow.
  ///
  /// In en, this message translates to:
  /// **'Update'**
  String get updateNow;

  /// No description provided for @dayToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get dayToday;

  /// No description provided for @dayYesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get dayYesterday;

  /// No description provided for @notifyMention.
  ///
  /// In en, this message translates to:
  /// **'{name} mentioned you in an anonymous discussion.'**
  String notifyMention(String name);

  /// No description provided for @errorTooManyMentions.
  ///
  /// In en, this message translates to:
  /// **'You can mention at most 5 people in one comment.'**
  String get errorTooManyMentions;

  /// No description provided for @mentionUnknown.
  ///
  /// In en, this message translates to:
  /// **'{names}: nobody here by that name, so no one will be notified.'**
  String mentionUnknown(String names);

  /// No description provided for @mentionSuggestions.
  ///
  /// In en, this message translates to:
  /// **'People you can mention'**
  String get mentionSuggestions;

  /// No description provided for @stickers.
  ///
  /// In en, this message translates to:
  /// **'Stickers'**
  String get stickers;

  /// No description provided for @sticker.
  ///
  /// In en, this message translates to:
  /// **'Sticker'**
  String get sticker;

  /// No description provided for @stickersPack.
  ///
  /// In en, this message translates to:
  /// **'Campus'**
  String get stickersPack;

  /// No description provided for @stickersMine.
  ///
  /// In en, this message translates to:
  /// **'My stickers'**
  String get stickersMine;

  /// No description provided for @stickersEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get stickersEdit;

  /// No description provided for @stickersDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get stickersDone;

  /// No description provided for @stickersEmpty.
  ///
  /// In en, this message translates to:
  /// **'Turn your own pictures into stickers. Only you can see this collection.'**
  String get stickersEmpty;

  /// No description provided for @stickersEmptyHere.
  ///
  /// In en, this message translates to:
  /// **'You have no stickers of your own yet. You can add some on the website.'**
  String get stickersEmptyHere;

  /// No description provided for @stickerAdd.
  ///
  /// In en, this message translates to:
  /// **'Add sticker'**
  String get stickerAdd;

  /// No description provided for @stickerAdding.
  ///
  /// In en, this message translates to:
  /// **'Adding sticker'**
  String get stickerAdding;

  /// No description provided for @stickerAddTitle.
  ///
  /// In en, this message translates to:
  /// **'Add this sticker?'**
  String get stickerAddTitle;

  /// No description provided for @stickerAddNote.
  ///
  /// In en, this message translates to:
  /// **'Only you can see your collection. Others see a sticker when you send it. Moving pictures become still.'**
  String get stickerAddNote;

  /// No description provided for @stickerRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove sticker'**
  String get stickerRemove;

  /// No description provided for @stickerRemoveTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove this sticker?'**
  String get stickerRemoveTitle;

  /// No description provided for @stickerRemoveNote.
  ///
  /// In en, this message translates to:
  /// **'It disappears from your collection. Comments that already show it keep it.'**
  String get stickerRemoveNote;

  /// No description provided for @stickerTakeOff.
  ///
  /// In en, this message translates to:
  /// **'Don’t send this sticker'**
  String get stickerTakeOff;

  /// No description provided for @stickerNoticeAnonymous.
  ///
  /// In en, this message translates to:
  /// **'Anyone who has seen this sticker from you before may guess who you are.'**
  String get stickerNoticeAnonymous;

  /// No description provided for @errorStickersFull.
  ///
  /// In en, this message translates to:
  /// **'Your collection is full. Remove a sticker to add another.'**
  String get errorStickersFull;

  /// No description provided for @errorStickerGone.
  ///
  /// In en, this message translates to:
  /// **'This sticker is no longer in your collection. Choose another one.'**
  String get errorStickerGone;

  /// No description provided for @stickerHello.
  ///
  /// In en, this message translates to:
  /// **'Hello'**
  String get stickerHello;

  /// No description provided for @stickerThanks.
  ///
  /// In en, this message translates to:
  /// **'Thank you'**
  String get stickerThanks;

  /// No description provided for @stickerHaha.
  ///
  /// In en, this message translates to:
  /// **'Laughing'**
  String get stickerHaha;

  /// No description provided for @stickerLove.
  ///
  /// In en, this message translates to:
  /// **'In love'**
  String get stickerLove;

  /// No description provided for @stickerCry.
  ///
  /// In en, this message translates to:
  /// **'Crying'**
  String get stickerCry;

  /// No description provided for @stickerWow.
  ///
  /// In en, this message translates to:
  /// **'Surprised'**
  String get stickerWow;

  /// No description provided for @stickerCheer.
  ///
  /// In en, this message translates to:
  /// **'Cheering'**
  String get stickerCheer;

  /// No description provided for @stickerShy.
  ///
  /// In en, this message translates to:
  /// **'Shy'**
  String get stickerShy;

  /// No description provided for @stickerSleepy.
  ///
  /// In en, this message translates to:
  /// **'Sleepy'**
  String get stickerSleepy;

  /// No description provided for @stickerStudy.
  ///
  /// In en, this message translates to:
  /// **'Studying'**
  String get stickerStudy;

  /// No description provided for @stickerNoodles.
  ///
  /// In en, this message translates to:
  /// **'Eating noodles'**
  String get stickerNoodles;

  /// No description provided for @stickerTea.
  ///
  /// In en, this message translates to:
  /// **'Bubble tea'**
  String get stickerTea;

  /// No description provided for @username.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get username;

  /// No description provided for @usernameHelp.
  ///
  /// In en, this message translates to:
  /// **'3–20 characters: a–z, 0–9 and _. Starts with a letter. You can’t change it later.'**
  String get usernameHelp;

  /// No description provided for @usernameAvailable.
  ///
  /// In en, this message translates to:
  /// **'This username is available.'**
  String get usernameAvailable;

  /// No description provided for @usernameTaken.
  ///
  /// In en, this message translates to:
  /// **'This username is taken. Try another one.'**
  String get usernameTaken;

  /// No description provided for @usernameNotAllowed.
  ///
  /// In en, this message translates to:
  /// **'This username can’t be used. Try another one.'**
  String get usernameNotAllowed;

  /// No description provided for @usernameChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking…'**
  String get usernameChecking;

  /// No description provided for @usernameUnchecked.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t check it now. It’s checked again when you continue.'**
  String get usernameUnchecked;

  /// No description provided for @chooseUsername.
  ///
  /// In en, this message translates to:
  /// **'Choose your username'**
  String get chooseUsername;

  /// No description provided for @chooseUsernameHelp.
  ///
  /// In en, this message translates to:
  /// **'It’s shown as @username under your name, so nobody mixes you up with someone else of the same name. You choose it once.'**
  String get chooseUsernameHelp;

  /// No description provided for @editProfile.
  ///
  /// In en, this message translates to:
  /// **'Edit profile'**
  String get editProfile;

  /// No description provided for @avatarChoose.
  ///
  /// In en, this message translates to:
  /// **'Choose a picture'**
  String get avatarChoose;

  /// No description provided for @avatarRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove picture'**
  String get avatarRemove;

  /// No description provided for @avatar.
  ///
  /// In en, this message translates to:
  /// **'Profile picture'**
  String get avatar;

  /// No description provided for @avatarNotice.
  ///
  /// In en, this message translates to:
  /// **'Students on your campus can see your picture. It never appears in anonymous discussions.'**
  String get avatarNotice;

  /// No description provided for @usernameLocked.
  ///
  /// In en, this message translates to:
  /// **'Your username is permanent.'**
  String get usernameLocked;

  /// No description provided for @avatarNotSaved.
  ///
  /// In en, this message translates to:
  /// **'Your name was saved, but the picture wasn’t. Try again.'**
  String get avatarNotSaved;

  /// No description provided for @adminTitle.
  ///
  /// In en, this message translates to:
  /// **'Admin'**
  String get adminTitle;

  /// No description provided for @adminOverview.
  ///
  /// In en, this message translates to:
  /// **'Overview'**
  String get adminOverview;

  /// No description provided for @adminUsers.
  ///
  /// In en, this message translates to:
  /// **'Accounts'**
  String get adminUsers;

  /// No description provided for @adminSignIns.
  ///
  /// In en, this message translates to:
  /// **'Sign-ins'**
  String get adminSignIns;

  /// No description provided for @adminOnline.
  ///
  /// In en, this message translates to:
  /// **'Live users'**
  String get adminOnline;

  /// No description provided for @adminNow.
  ///
  /// In en, this message translates to:
  /// **'Right now'**
  String get adminNow;

  /// No description provided for @adminRecent.
  ///
  /// In en, this message translates to:
  /// **'In the last 15 minutes'**
  String get adminRecent;

  /// No description provided for @adminRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get adminRefresh;

  /// No description provided for @adminTotal.
  ///
  /// In en, this message translates to:
  /// **'Registered accounts'**
  String get adminTotal;

  /// No description provided for @adminNew.
  ///
  /// In en, this message translates to:
  /// **'New accounts'**
  String get adminNew;

  /// No description provided for @adminSignedIn.
  ///
  /// In en, this message translates to:
  /// **'Accounts that signed in'**
  String get adminSignedIn;

  /// No description provided for @adminPeriod.
  ///
  /// In en, this message translates to:
  /// **'{days, plural, other{Last {days} days}}'**
  String adminPeriod(int days);

  /// No description provided for @adminSearch.
  ///
  /// In en, this message translates to:
  /// **'Search by email or username'**
  String get adminSearch;

  /// No description provided for @adminCreated.
  ///
  /// In en, this message translates to:
  /// **'Created'**
  String get adminCreated;

  /// No description provided for @adminLastSignIn.
  ///
  /// In en, this message translates to:
  /// **'Last sign-in'**
  String get adminLastSignIn;

  /// No description provided for @adminReverse.
  ///
  /// In en, this message translates to:
  /// **'Reverse order'**
  String get adminReverse;

  /// No description provided for @adminUnknown.
  ///
  /// In en, this message translates to:
  /// **'Not available'**
  String get adminUnknown;

  /// No description provided for @adminNone.
  ///
  /// In en, this message translates to:
  /// **'Nothing found'**
  String get adminNone;

  /// No description provided for @adminRange.
  ///
  /// In en, this message translates to:
  /// **'{from}–{to} of {total}'**
  String adminRange(String from, String to, String total);

  /// No description provided for @adminPrevious.
  ///
  /// In en, this message translates to:
  /// **'Previous page'**
  String get adminPrevious;

  /// No description provided for @adminNext.
  ///
  /// In en, this message translates to:
  /// **'Next page'**
  String get adminNext;

  /// No description provided for @adminHourNote.
  ///
  /// In en, this message translates to:
  /// **'Times are rounded down to the hour.'**
  String get adminHourNote;

  /// No description provided for @adminSince.
  ///
  /// In en, this message translates to:
  /// **'Complete since {time}. Kept for 90 days.'**
  String adminSince(String time);

  /// No description provided for @adminEarlier.
  ///
  /// In en, this message translates to:
  /// **'Earlier, list incomplete'**
  String get adminEarlier;

  /// No description provided for @adminSucceeded.
  ///
  /// In en, this message translates to:
  /// **'Signed in'**
  String get adminSucceeded;

  /// No description provided for @interests.
  ///
  /// In en, this message translates to:
  /// **'Interests'**
  String get interests;

  /// No description provided for @editInterests.
  ///
  /// In en, this message translates to:
  /// **'Choose interests'**
  String get editInterests;

  /// No description provided for @interestsEmpty.
  ///
  /// In en, this message translates to:
  /// **'Choose what you enjoy, so friends can find something in common.'**
  String get interestsEmpty;

  /// No description provided for @interestsHint.
  ///
  /// In en, this message translates to:
  /// **'Choose up to {max}.'**
  String interestsHint(int max);

  /// No description provided for @interestsChosen.
  ///
  /// In en, this message translates to:
  /// **'{count} of {max} chosen'**
  String interestsChosen(int count, int max);

  /// No description provided for @interestFootball.
  ///
  /// In en, this message translates to:
  /// **'Football'**
  String get interestFootball;

  /// No description provided for @interestBasketball.
  ///
  /// In en, this message translates to:
  /// **'Basketball'**
  String get interestBasketball;

  /// No description provided for @interestBadminton.
  ///
  /// In en, this message translates to:
  /// **'Badminton'**
  String get interestBadminton;

  /// No description provided for @interestRunning.
  ///
  /// In en, this message translates to:
  /// **'Running'**
  String get interestRunning;

  /// No description provided for @interestFitness.
  ///
  /// In en, this message translates to:
  /// **'Fitness'**
  String get interestFitness;

  /// No description provided for @interestSwimming.
  ///
  /// In en, this message translates to:
  /// **'Swimming'**
  String get interestSwimming;

  /// No description provided for @interestHiking.
  ///
  /// In en, this message translates to:
  /// **'Hiking'**
  String get interestHiking;

  /// No description provided for @interestTravel.
  ///
  /// In en, this message translates to:
  /// **'Travel'**
  String get interestTravel;

  /// No description provided for @interestMusic.
  ///
  /// In en, this message translates to:
  /// **'Music'**
  String get interestMusic;

  /// No description provided for @interestSinging.
  ///
  /// In en, this message translates to:
  /// **'Singing'**
  String get interestSinging;

  /// No description provided for @interestDancing.
  ///
  /// In en, this message translates to:
  /// **'Dancing'**
  String get interestDancing;

  /// No description provided for @interestMovies.
  ///
  /// In en, this message translates to:
  /// **'Movies'**
  String get interestMovies;

  /// No description provided for @interestAnime.
  ///
  /// In en, this message translates to:
  /// **'Anime'**
  String get interestAnime;

  /// No description provided for @interestGaming.
  ///
  /// In en, this message translates to:
  /// **'Gaming'**
  String get interestGaming;

  /// No description provided for @interestBoardGames.
  ///
  /// In en, this message translates to:
  /// **'Board games'**
  String get interestBoardGames;

  /// No description provided for @interestReading.
  ///
  /// In en, this message translates to:
  /// **'Reading'**
  String get interestReading;

  /// No description provided for @interestWriting.
  ///
  /// In en, this message translates to:
  /// **'Writing'**
  String get interestWriting;

  /// No description provided for @interestPhotography.
  ///
  /// In en, this message translates to:
  /// **'Photography'**
  String get interestPhotography;

  /// No description provided for @interestArt.
  ///
  /// In en, this message translates to:
  /// **'Art'**
  String get interestArt;

  /// No description provided for @interestCooking.
  ///
  /// In en, this message translates to:
  /// **'Cooking'**
  String get interestCooking;

  /// No description provided for @interestCoffee.
  ///
  /// In en, this message translates to:
  /// **'Coffee'**
  String get interestCoffee;

  /// No description provided for @interestLanguages.
  ///
  /// In en, this message translates to:
  /// **'Languages'**
  String get interestLanguages;

  /// No description provided for @interestTechnology.
  ///
  /// In en, this message translates to:
  /// **'Technology'**
  String get interestTechnology;

  /// No description provided for @interestVolunteering.
  ///
  /// In en, this message translates to:
  /// **'Volunteering'**
  String get interestVolunteering;

  /// No description provided for @messageSent.
  ///
  /// In en, this message translates to:
  /// **'Sent'**
  String get messageSent;

  /// No description provided for @messageDelivered.
  ///
  /// In en, this message translates to:
  /// **'Delivered'**
  String get messageDelivered;

  /// No description provided for @messageRead.
  ///
  /// In en, this message translates to:
  /// **'Read'**
  String get messageRead;

  /// No description provided for @unreadMessages.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} unread message} other{{count} unread messages}}'**
  String unreadMessages(int count);

  /// No description provided for @navGroups.
  ///
  /// In en, this message translates to:
  /// **'Groups'**
  String get navGroups;

  /// No description provided for @groupCreate.
  ///
  /// In en, this message translates to:
  /// **'Create a group'**
  String get groupCreate;

  /// No description provided for @groupEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit group'**
  String get groupEdit;

  /// No description provided for @notifyGroupInvite.
  ///
  /// In en, this message translates to:
  /// **'{name} invited you to the group {group}.'**
  String notifyGroupInvite(String name, String group);

  /// No description provided for @notifyGroupComment.
  ///
  /// In en, this message translates to:
  /// **'{name} commented on your post in {group}.'**
  String notifyGroupComment(String name, String group);

  /// No description provided for @notifyGroupReply.
  ///
  /// In en, this message translates to:
  /// **'{name} replied to your comment in {group}.'**
  String notifyGroupReply(String name, String group);

  /// No description provided for @groupInvitations.
  ///
  /// In en, this message translates to:
  /// **'Invitations'**
  String get groupInvitations;

  /// No description provided for @groupInvitedBy.
  ///
  /// In en, this message translates to:
  /// **'Invited by {username}'**
  String groupInvitedBy(String username);

  /// No description provided for @groupsMine.
  ///
  /// In en, this message translates to:
  /// **'My groups'**
  String get groupsMine;

  /// No description provided for @groupsMineEmpty.
  ///
  /// In en, this message translates to:
  /// **'You’re not in a group yet.'**
  String get groupsMineEmpty;

  /// No description provided for @groupsDiscover.
  ///
  /// In en, this message translates to:
  /// **'Discover groups'**
  String get groupsDiscover;

  /// No description provided for @groupsSearch.
  ///
  /// In en, this message translates to:
  /// **'Search public groups'**
  String get groupsSearch;

  /// No description provided for @groupsDiscoverEmpty.
  ///
  /// In en, this message translates to:
  /// **'No other public groups found.'**
  String get groupsDiscoverEmpty;

  /// No description provided for @groupName.
  ///
  /// In en, this message translates to:
  /// **'Group name'**
  String get groupName;

  /// No description provided for @groupDescription.
  ///
  /// In en, this message translates to:
  /// **'What is it about? (optional)'**
  String get groupDescription;

  /// No description provided for @groupPublic.
  ///
  /// In en, this message translates to:
  /// **'Public'**
  String get groupPublic;

  /// No description provided for @groupPublicHint.
  ///
  /// In en, this message translates to:
  /// **'Everyone on Campus Connect can find it and join.'**
  String get groupPublicHint;

  /// No description provided for @groupRestricted.
  ///
  /// In en, this message translates to:
  /// **'Invitation only'**
  String get groupRestricted;

  /// No description provided for @groupRestrictedHint.
  ///
  /// In en, this message translates to:
  /// **'Only people you invite can see it and join. You can’t change this later.'**
  String get groupRestrictedHint;

  /// No description provided for @groupRestrictedNeedsPermission.
  ///
  /// In en, this message translates to:
  /// **'Only accounts approved by Campus Connect can create these groups.'**
  String get groupRestrictedNeedsPermission;

  /// No description provided for @groupMembers.
  ///
  /// In en, this message translates to:
  /// **'Members'**
  String get groupMembers;

  /// No description provided for @groupMemberCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 member} other{{count} members}}'**
  String groupMemberCount(int count);

  /// No description provided for @groupJoin.
  ///
  /// In en, this message translates to:
  /// **'Join group'**
  String get groupJoin;

  /// No description provided for @groupJoinExplained.
  ///
  /// In en, this message translates to:
  /// **'Members can post with their username on the Official side, or under a name that changes every day on the Anonymous side. Other members can see that you joined.'**
  String get groupJoinExplained;

  /// No description provided for @groupLeave.
  ///
  /// In en, this message translates to:
  /// **'Leave group'**
  String get groupLeave;

  /// No description provided for @groupLeaveTitle.
  ///
  /// In en, this message translates to:
  /// **'Leave {group}?'**
  String groupLeaveTitle(String group);

  /// No description provided for @groupLeaveBody.
  ///
  /// In en, this message translates to:
  /// **'What you posted stays in the group. If you are the owner, another member becomes the owner. If you are the last member, the group is deleted.'**
  String get groupLeaveBody;

  /// No description provided for @groupDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete group'**
  String get groupDelete;

  /// No description provided for @groupDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete {group}?'**
  String groupDeleteTitle(String group);

  /// No description provided for @groupDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'All posts and comments on both sides are deleted for everyone. This can’t be undone.'**
  String get groupDeleteBody;

  /// No description provided for @groupOfficial.
  ///
  /// In en, this message translates to:
  /// **'Official'**
  String get groupOfficial;

  /// No description provided for @groupOfficialNotice.
  ///
  /// In en, this message translates to:
  /// **'Your name and username are shown on everything you post here.'**
  String get groupOfficialNotice;

  /// No description provided for @groupAnonymousNotice.
  ///
  /// In en, this message translates to:
  /// **'Names here change every day at midnight, China time. Older posts and comments keep the name they were written with. Members and group admins can’t see who wrote something, but your writing style, details you share and small groups can give you away.'**
  String get groupAnonymousNotice;

  /// No description provided for @groupAliasToday.
  ///
  /// In en, this message translates to:
  /// **'Today you are {alias} in everything you write here.'**
  String groupAliasToday(String alias);

  /// No description provided for @groupAliasLater.
  ///
  /// In en, this message translates to:
  /// **'You get a name for today when you write something.'**
  String get groupAliasLater;

  /// No description provided for @groupPostAnonymous.
  ///
  /// In en, this message translates to:
  /// **'New anonymous post'**
  String get groupPostAnonymous;

  /// No description provided for @groupHintOfficial.
  ///
  /// In en, this message translates to:
  /// **'Posting as {username}'**
  String groupHintOfficial(String username);

  /// No description provided for @groupHintAnonymous.
  ///
  /// In en, this message translates to:
  /// **'Write without showing your name'**
  String get groupHintAnonymous;

  /// No description provided for @groupCommentAnonymous.
  ///
  /// In en, this message translates to:
  /// **'Comment anonymously'**
  String get groupCommentAnonymous;

  /// No description provided for @groupOlder.
  ///
  /// In en, this message translates to:
  /// **'Show older posts'**
  String get groupOlder;

  /// No description provided for @groupRemoveScope.
  ///
  /// In en, this message translates to:
  /// **'It disappears for everyone in the group.'**
  String get groupRemoveScope;

  /// No description provided for @groupInvite.
  ///
  /// In en, this message translates to:
  /// **'Invite students'**
  String get groupInvite;

  /// No description provided for @groupInviteHint.
  ///
  /// In en, this message translates to:
  /// **'Usernames, separated by spaces or commas. Only the accounts you invite can use the invitation.'**
  String get groupInviteHint;

  /// No description provided for @groupInviteSend.
  ///
  /// In en, this message translates to:
  /// **'Send invitations'**
  String get groupInviteSend;

  /// No description provided for @groupInviteDone.
  ///
  /// In en, this message translates to:
  /// **'{username} is invited.'**
  String groupInviteDone(String username);

  /// No description provided for @groupInviteMember.
  ///
  /// In en, this message translates to:
  /// **'{username} is already a member.'**
  String groupInviteMember(String username);

  /// No description provided for @groupInviteUnknown.
  ///
  /// In en, this message translates to:
  /// **'{username} wasn’t found.'**
  String groupInviteUnknown(String username);

  /// No description provided for @groupInvitedList.
  ///
  /// In en, this message translates to:
  /// **'Not joined yet'**
  String get groupInvitedList;

  /// No description provided for @groupWithdraw.
  ///
  /// In en, this message translates to:
  /// **'Withdraw'**
  String get groupWithdraw;

  /// No description provided for @groupRoleOwner.
  ///
  /// In en, this message translates to:
  /// **'Owner'**
  String get groupRoleOwner;

  /// No description provided for @groupRoleAdmin.
  ///
  /// In en, this message translates to:
  /// **'Admin'**
  String get groupRoleAdmin;

  /// No description provided for @groupRoleModerator.
  ///
  /// In en, this message translates to:
  /// **'Moderator'**
  String get groupRoleModerator;

  /// No description provided for @groupRoleMember.
  ///
  /// In en, this message translates to:
  /// **'Member'**
  String get groupRoleMember;

  /// No description provided for @groupMakeRole.
  ///
  /// In en, this message translates to:
  /// **'Change role to: {role}'**
  String groupMakeRole(String role);

  /// No description provided for @groupHandOverTitle.
  ///
  /// In en, this message translates to:
  /// **'Make {name} the owner?'**
  String groupHandOverTitle(String name);

  /// No description provided for @groupHandOverBody.
  ///
  /// In en, this message translates to:
  /// **'You become an admin and can’t take this back yourself.'**
  String get groupHandOverBody;

  /// No description provided for @groupRemoveMember.
  ///
  /// In en, this message translates to:
  /// **'Remove from group'**
  String get groupRemoveMember;

  /// No description provided for @groupRemoveMemberTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove {name}?'**
  String groupRemoveMemberTitle(String name);

  /// No description provided for @groupRemoveMemberBody.
  ///
  /// In en, this message translates to:
  /// **'They lose access to both sides and can only return when invited. What they posted stays.'**
  String get groupRemoveMemberBody;

  /// No description provided for @search.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get search;

  /// No description provided for @searchHint.
  ///
  /// In en, this message translates to:
  /// **'Search {app}'**
  String searchHint(String app);

  /// No description provided for @searchClear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get searchClear;

  /// No description provided for @searchAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get searchAll;

  /// No description provided for @searchPeople.
  ///
  /// In en, this message translates to:
  /// **'People'**
  String get searchPeople;

  /// No description provided for @searchGroups.
  ///
  /// In en, this message translates to:
  /// **'Groups'**
  String get searchGroups;

  /// No description provided for @searchPosts.
  ///
  /// In en, this message translates to:
  /// **'Posts'**
  String get searchPosts;

  /// No description provided for @searchTopics.
  ///
  /// In en, this message translates to:
  /// **'Topics'**
  String get searchTopics;

  /// No description provided for @searchMyTopics.
  ///
  /// In en, this message translates to:
  /// **'Topics in my groups'**
  String get searchMyTopics;

  /// No description provided for @searchSeeAll.
  ///
  /// In en, this message translates to:
  /// **'See all'**
  String get searchSeeAll;

  /// No description provided for @searchMore.
  ///
  /// In en, this message translates to:
  /// **'Show more'**
  String get searchMore;

  /// No description provided for @searchRecent.
  ///
  /// In en, this message translates to:
  /// **'Recent'**
  String get searchRecent;

  /// No description provided for @searchForget.
  ///
  /// In en, this message translates to:
  /// **'Remove {text}'**
  String searchForget(String text);

  /// No description provided for @searchQuick.
  ///
  /// In en, this message translates to:
  /// **'Find quickly'**
  String get searchQuick;

  /// No description provided for @searchAddFriend.
  ///
  /// In en, this message translates to:
  /// **'Add friend'**
  String get searchAddFriend;

  /// No description provided for @searchByName.
  ///
  /// In en, this message translates to:
  /// **'Search by name or username'**
  String get searchByName;

  /// No description provided for @searchFindGroup.
  ///
  /// In en, this message translates to:
  /// **'Find a group'**
  String get searchFindGroup;

  /// No description provided for @searchFindGroupHint.
  ///
  /// In en, this message translates to:
  /// **'Public groups on campus'**
  String get searchFindGroupHint;

  /// No description provided for @searchAsked.
  ///
  /// In en, this message translates to:
  /// **'Asked'**
  String get searchAsked;

  /// No description provided for @searchAnswer.
  ///
  /// In en, this message translates to:
  /// **'Answer'**
  String get searchAnswer;

  /// No description provided for @searchHiddenNote.
  ///
  /// In en, this message translates to:
  /// **'People who chose not to be found in search are not shown.'**
  String get searchHiddenNote;

  /// No description provided for @searchNothing.
  ///
  /// In en, this message translates to:
  /// **'Nothing found'**
  String get searchNothing;

  /// No description provided for @searchNothingHint.
  ///
  /// In en, this message translates to:
  /// **'Check the spelling, or try a shorter word. Private groups, private messages and anonymous names never show up here.'**
  String get searchNothingHint;

  /// No description provided for @searchTooShort.
  ///
  /// In en, this message translates to:
  /// **'Type at least two letters.'**
  String get searchTooShort;

  /// No description provided for @findableTitle.
  ///
  /// In en, this message translates to:
  /// **'Show me in search'**
  String get findableTitle;

  /// No description provided for @findableHint.
  ///
  /// In en, this message translates to:
  /// **'Other students can find you by name or username. Your posts can be found by their words either way.'**
  String get findableHint;

  /// No description provided for @pickPeople.
  ///
  /// In en, this message translates to:
  /// **'Choose people'**
  String get pickPeople;

  /// No description provided for @pickPeopleDone.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Choose} =1{Choose 1 person} other{Choose {count} people}}'**
  String pickPeopleDone(int count);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>[
    'ar',
    'en',
    'es',
    'fr',
    'pt',
    'zh',
  ].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
    case 'fr':
      return AppLocalizationsFr();
    case 'pt':
      return AppLocalizationsPt();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
