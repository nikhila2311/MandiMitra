// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Telugu (`te`).
class AppLocalizationsTe extends AppLocalizations {
  AppLocalizationsTe([String locale = 'te']) : super(locale);

  @override
  String get appName => 'మండీమిత్ర';

  @override
  String get tagline =>
      'ఎక్కడ అమ్మాలి, ఎప్పుడు అమ్మాలి, చేతికి ఎంత వస్తుంది — తెలుసుకోండి.';

  @override
  String get continueWithGoogle => 'Google తో కొనసాగండి';

  @override
  String get languageLabel => 'భాష';

  @override
  String get langTelugu => 'తెలుగు';

  @override
  String get langEnglish => 'English';

  @override
  String get loading => 'లోడ్ అవుతోంది…';

  @override
  String get retry => 'మళ్ళీ ప్రయత్నించండి';

  @override
  String get errNoInternet =>
      'ఇంటర్నెట్ లేదు. డేటా లేదా Wi-Fi చూసి మళ్ళీ ప్రయత్నించండి.';

  @override
  String get errSignInCancelled => 'సైన్ ఇన్ రద్దు అయింది.';

  @override
  String get errSignInFailed => 'సైన్ ఇన్ కాలేదు. మళ్ళీ ప్రయత్నించండి.';

  @override
  String get errNotConfigured =>
      'యాప్ సెటప్ పూర్తి కాలేదు. env.json విలువలు లేవు.';

  @override
  String get errGeneric => 'ఏదో తప్పు జరిగింది. మళ్ళీ ప్రయత్నించండి.';

  @override
  String get profileSetupTitle => 'మీ వివరాలు';

  @override
  String get editProfileTitle => 'ప్రొఫైల్ మార్చండి';

  @override
  String get nameLabel => 'మీ పేరు';

  @override
  String get nameRequired => 'దయచేసి మీ పేరు రాయండి';

  @override
  String get villageLabel => 'గ్రామం';

  @override
  String get villageRequired => 'దయచేసి మీ గ్రామం పేరు రాయండి';

  @override
  String get stateLabel => 'రాష్ట్రం';

  @override
  String get districtLabel => 'జిల్లా';

  @override
  String get districtRequired => 'దయచేసి మీ జిల్లా ఎంచుకోండి';

  @override
  String get stateAP => 'ఆంధ్రప్రదేశ్';

  @override
  String get stateTS => 'తెలంగాణ';

  @override
  String get useMyLocation => 'నా లొకేషన్ వాడండి';

  @override
  String locationSaved(String lat, String lng) {
    return 'లొకేషన్ సేవ్ అయింది ($lat, $lng)';
  }

  @override
  String get locationDenied =>
      'లొకేషన్ అనుమతి ఇవ్వలేదు. మీ గ్రామం పేరు రాయవచ్చు.';

  @override
  String get locationOff =>
      'లొకేషన్ ఆఫ్‌లో ఉంది. ఆన్ చేయండి, లేదా గ్రామం పేరు రాయండి.';

  @override
  String get locationFailed => 'లొకేషన్ దొరకలేదు. మీ గ్రామం పేరు రాయవచ్చు.';

  @override
  String get cropsLabel => 'మీరు పండించే పంటలు';

  @override
  String get cropsRequired => 'కనీసం ఒక పంట ఎంచుకోండి';

  @override
  String get save => 'సేవ్ చేయండి';

  @override
  String get saved => 'సేవ్ అయింది';

  @override
  String get saveFailed => 'సేవ్ కాలేదు. ఇంటర్నెట్ చూసి మళ్ళీ ప్రయత్నించండి.';

  @override
  String get cropRedChilli => 'ఎండు మిర్చి';

  @override
  String get cropCotton => 'పత్తి';

  @override
  String get cropPaddy => 'వరి (ధాన్యం)';

  @override
  String get cropGroundnut => 'వేరుశనగ';

  @override
  String get cropTomato => 'టమాటా';

  @override
  String get cropOnion => 'ఉల్లిపాయ';

  @override
  String get navHome => 'హోమ్';

  @override
  String get navCompare => 'పోల్చండి';

  @override
  String get navMandis => 'మండీలు';

  @override
  String get navPooling => 'కలిసి రవాణా';

  @override
  String get navMySales => 'నా అమ్మకాలు';

  @override
  String comingInModule(int n) {
    return 'మాడ్యూల్ $n లో వస్తుంది';
  }

  @override
  String homeGreeting(String name) {
    return 'నమస్తే, $name గారు!';
  }

  @override
  String get yourCrops => 'మీ పంటలు';

  @override
  String get settingsTitle => 'సెట్టింగ్స్';

  @override
  String get signOut => 'సైన్ అవుట్';
}
