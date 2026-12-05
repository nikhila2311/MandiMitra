// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'MandiMitra';

  @override
  String get tagline =>
      'Know where to sell, when to sell, and how much reaches your pocket.';

  @override
  String get continueWithGoogle => 'Continue with Google';

  @override
  String get languageLabel => 'Language';

  @override
  String get langTelugu => 'తెలుగు';

  @override
  String get langEnglish => 'English';

  @override
  String get loading => 'Loading…';

  @override
  String get retry => 'Try again';

  @override
  String get errNoInternet =>
      'No internet connection. Please check your data or Wi-Fi and try again.';

  @override
  String get errSignInCancelled => 'Sign-in was cancelled.';

  @override
  String get errSignInFailed => 'Sign-in failed. Please try again.';

  @override
  String get errNotConfigured =>
      'App is not configured. Missing env.json values.';

  @override
  String get errGeneric => 'Something went wrong. Please try again.';

  @override
  String get profileSetupTitle => 'Your details';

  @override
  String get editProfileTitle => 'Edit profile';

  @override
  String get nameLabel => 'Your name';

  @override
  String get nameRequired => 'Please enter your name';

  @override
  String get villageLabel => 'Village';

  @override
  String get villageRequired => 'Please enter your village';

  @override
  String get stateLabel => 'State';

  @override
  String get districtLabel => 'District';

  @override
  String get districtRequired => 'Please choose your district';

  @override
  String get stateAP => 'Andhra Pradesh';

  @override
  String get stateTS => 'Telangana';

  @override
  String get useMyLocation => 'Use my location';

  @override
  String locationSaved(String lat, String lng) {
    return 'Location saved ($lat, $lng)';
  }

  @override
  String get locationDenied =>
      'Location permission denied. You can still type your village.';

  @override
  String get locationOff =>
      'Location is turned off. Turn it on, or just type your village.';

  @override
  String get locationFailed =>
      'Could not get location. You can still type your village.';

  @override
  String get cropsLabel => 'Crops you grow';

  @override
  String get cropsRequired => 'Please choose at least one crop';

  @override
  String get save => 'Save';

  @override
  String get saved => 'Saved';

  @override
  String get saveFailed =>
      'Could not save. Please check internet and try again.';

  @override
  String get cropRedChilli => 'Red chilli';

  @override
  String get cropCotton => 'Cotton';

  @override
  String get cropPaddy => 'Paddy';

  @override
  String get cropGroundnut => 'Groundnut';

  @override
  String get cropTomato => 'Tomato';

  @override
  String get cropOnion => 'Onion';

  @override
  String get navHome => 'Home';

  @override
  String get navCompare => 'Compare';

  @override
  String get navMandis => 'Mandis';

  @override
  String get navPooling => 'Pooling';

  @override
  String get navMySales => 'My Sales';

  @override
  String comingInModule(int n) {
    return 'Coming in Module $n';
  }

  @override
  String homeGreeting(String name) {
    return 'Namaste, $name!';
  }

  @override
  String get yourCrops => 'Your crops';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get signOut => 'Sign out';
}
