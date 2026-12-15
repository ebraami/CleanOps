import 'package:clean_ops/l10n/app_localizations_en.dart';
import 'package:flutter/widgets.dart';

abstract class AppLocalizations {
  const AppLocalizations();

  static const AppLocalizations fallback = AppLocalizationsEn();

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations) ??
        fallback;
  }

  String get appTitle;
  String get brandTagline;
  String get checkingSession;
  String get loginTitle;
  String get loginSubtitle;
  String get loginButton;
  String get loggingIn;
  String get continueWithGoogle;
  String get googleCitizensOnly;
  String get orContinueWith;
  String get noAccountPrefix;
  String get createAccountLink;
  String get signupTitle;
  String get signupSubtitle;
  String get createAccountButton;
  String get orDivider;
  String get signUpWithGoogle;
  String get haveAccountPrefix;
  String get logInLink;
  String get profileTitle;
  String get editProfileSection;
  String get accountInfoSection;
  String get saveChanges;
  String get logOut;
  String get deleteMyAccount;
  String get deleteAccountTitle;
  String get deleteAccountMessage;
  String get cancel;
}
