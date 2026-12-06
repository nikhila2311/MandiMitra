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
  String get navPooling => 'రవాణా';

  @override
  String get navMySales => 'అమ్మకాలు';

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

  @override
  String get poolTitle => 'లారీ పంచుకోవడం';

  @override
  String get poolPostTrip =>
      'నా దగ్గర వాహనం ఉంది / నేను వెళ్తున్నా — ట్రిప్ పెట్టండి';

  @override
  String get poolFindTrip => 'కలిసి వెళ్ళే ట్రిప్ వెతకండి';

  @override
  String get poolMyTrips => 'నా ట్రిప్‌లు';

  @override
  String get poolMyRequests => 'నా అభ్యర్థనలు';

  @override
  String get poolNoTrips => 'మీరు ఇంకా ఏ ట్రిప్ పెట్టలేదు.';

  @override
  String get poolNoRequests => 'మీరు ఇంకా ఏ ట్రిప్‌లో చేరమని అడగలేదు.';

  @override
  String poolPendingCount(int n) {
    return '$n ఎదురుచూస్తున్నాయి';
  }

  @override
  String get tripStatusOpen => 'ఖాళీ ఉంది';

  @override
  String get tripStatusFull => 'నిండింది';

  @override
  String get tripStatusCompleted => 'పూర్తయింది';

  @override
  String get tripStatusCancelled => 'రద్దయింది';

  @override
  String get reqStatusPending => 'ఎదురుచూస్తోంది';

  @override
  String get reqStatusAccepted => 'అంగీకరించారు';

  @override
  String get reqStatusRejected => 'అంగీకరించలేదు';

  @override
  String get reqStatusCancelled => 'రద్దయింది';

  @override
  String get postTripTitle => 'ట్రిప్ పెట్టండి';

  @override
  String get fieldCrop => 'పంట';

  @override
  String get fieldMyQuantity => 'నా సరుకు (క్వింటాళ్లు)';

  @override
  String get fieldMandi => 'వెళ్ళే మార్కెట్';

  @override
  String get chooseMandi => 'మార్కెట్ ఎంచుకోండి';

  @override
  String get searchMandi => 'మార్కెట్ లేదా జిల్లా వెతకండి';

  @override
  String get noMandis => 'మార్కెట్లు దొరకలేదు.';

  @override
  String get fieldDate => 'ప్రయాణ తేదీ';

  @override
  String get fieldWindow => 'సమయం';

  @override
  String get windowFrom => 'నుండి';

  @override
  String get windowTo => 'వరకు';

  @override
  String get fieldPickupVillage => 'ఎక్కించుకునే గ్రామం';

  @override
  String get fieldVehicleType => 'వాహనం';

  @override
  String get vehTractor => 'ట్రాక్టర్';

  @override
  String get vehAuto => 'ఆటో';

  @override
  String get vehMiniTruck => 'మినీ లారీ';

  @override
  String get vehLorry => 'లారీ';

  @override
  String get vehOther => 'ఇతర';

  @override
  String get fieldCapacity => 'వాహనం సామర్థ్యం (క్వింటాళ్లు)';

  @override
  String get fieldCost =>
      'వాహనం ఖర్చు (₹) — ఇంకా మాట్లాడకపోతే ఖాళీగా వదిలేయండి';

  @override
  String get fieldPhone => 'ఫోన్ నంబర్';

  @override
  String get phoneHint =>
      'మీతో ఖరారైన ట్రిప్‌లో ఉన్నవారికి మాత్రమే కనిపిస్తుంది';

  @override
  String get fieldNotes => 'గమనికలు (ఐచ్ఛికం)';

  @override
  String get postTripButton => 'ట్రిప్ పెట్టండి';

  @override
  String get tripPosted => 'ట్రిప్ పెట్టబడింది';

  @override
  String get errQuantity => '0 కంటే ఎక్కువ సరుకు రాయండి';

  @override
  String get errCapacity => 'వాహనం సామర్థ్యం రాయండి';

  @override
  String get errCapacityBelow => 'సామర్థ్యం మీ సరుకు కంటే తక్కువ ఉండకూడదు';

  @override
  String get errWindow => 'ముగింపు సమయం మొదలు సమయం తర్వాత ఉండాలి';

  @override
  String get errCost => 'ఖర్చు రూపాయల్లో రాయండి, లేదా ఖాళీగా వదిలేయండి';

  @override
  String get errPhone => '10 అంకెల మొబైల్ నంబర్ రాయండి';

  @override
  String get errMandi => 'దయచేసి మార్కెట్ ఎంచుకోండి';

  @override
  String findRadius(int km) {
    return '$km కి.మీ. లోపు ఎక్కించుకోవాలి';
  }

  @override
  String get findSearch => 'వెతకండి';

  @override
  String get findNoResults =>
      'సరిపోయే ట్రిప్‌లు ఇంకా లేవు. వేరే తేదీ, ఎక్కువ దూరం ప్రయత్నించండి, లేదా మీరే ట్రిప్ పెట్టండి.';

  @override
  String get findNeedLocation =>
      'దగ్గర్లోని ట్రిప్‌లు చూడటానికి ప్రొఫైల్‌లో మీ లొకేషన్ చేర్చండి.';

  @override
  String spaceLeft(String q) {
    return '$q క్వి. ఖాళీ ఉంది';
  }

  @override
  String yourShare(String amount) {
    return 'మీ వాటా సుమారు ₹$amount';
  }

  @override
  String get costNotFixed => 'వాహనం ఖర్చు ఇంకా ఖరారు కాలేదు';

  @override
  String distanceKm(String km) {
    return '$km కి.మీ.';
  }

  @override
  String quintals(String q) {
    return '$q క్వి.';
  }

  @override
  String get tripTitle => 'ట్రిప్';

  @override
  String tripPostedBy(String name) {
    return '$name పెట్టిన ట్రిప్';
  }

  @override
  String get membersTitle => 'ఈ ట్రిప్‌లో ఉన్నవారు';

  @override
  String get colName => 'పేరు';

  @override
  String get colQuantity => 'సరుకు';

  @override
  String get colPickup => 'ఎక్కించుకునే చోటు';

  @override
  String get colShare => 'వాటా (₹)';

  @override
  String costSplitTitle(String total) {
    return 'ఖర్చు పంపకం (మొత్తం ₹$total)';
  }

  @override
  String get ownerTag => 'యజమాని';

  @override
  String get requestTitle => 'చేరమని అడగండి';

  @override
  String get requestMessage => 'సందేశం (ఐచ్ఛికం)';

  @override
  String get requestSend => 'అభ్యర్థన పంపండి';

  @override
  String get requestSent => 'అభ్యర్థన పంపబడింది';

  @override
  String get requestWaiting => 'మీ అభ్యర్థన యజమాని కోసం ఎదురుచూస్తోంది.';

  @override
  String get requestRejected => 'యజమాని మీ అభ్యర్థనను అంగీకరించలేదు.';

  @override
  String get requestCancel => 'నా అభ్యర్థన రద్దు చేయండి';

  @override
  String get requestCancelledInfo =>
      'మీరు అభ్యర్థన రద్దు చేశారు. మళ్ళీ పంపవచ్చు.';

  @override
  String get pendingTitle => 'మీ కోసం ఎదురుచూస్తున్న అభ్యర్థనలు';

  @override
  String get noPending => 'కొత్త అభ్యర్థనలు లేవు.';

  @override
  String get accept => 'అంగీకరించండి';

  @override
  String get reject => 'తిరస్కరించండి';

  @override
  String get confirmedTitle => 'ఖరారైన ట్రిప్';

  @override
  String get confirmedHint =>
      'ఎక్కించుకునే సమయం కోసం ఒకరికొకరు ఫోన్ చేసుకోండి.';

  @override
  String get call => 'ఫోన్ చేయండి';

  @override
  String get phoneHidden =>
      'యజమాని అంగీకరించిన తర్వాతే ఫోన్ నంబర్లు కనిపిస్తాయి.';

  @override
  String get cancelTrip => 'ట్రిప్ రద్దు చేయండి';

  @override
  String get cancelTripConfirm =>
      'ఈ ట్రిప్ రద్దు చేయాలా? ఎదురుచూస్తున్న అభ్యర్థనలు తిరస్కరించబడతాయి.';

  @override
  String get markCompleted => 'పూర్తయినట్లు గుర్తించండి';

  @override
  String get yes => 'అవును';

  @override
  String get no => 'వద్దు';

  @override
  String get errOwnTrip => 'ఇది మీ స్వంత ట్రిప్.';

  @override
  String get errTripNotOpen => 'ఈ ట్రిప్ ఇక అభ్యర్థనలు తీసుకోవడం లేదు.';

  @override
  String get errOverCapacity => 'వాహనంలో సరిపడా ఖాళీ లేదు.';

  @override
  String get errNotAllowed => 'మీకు ఆ అనుమతి లేదు.';

  @override
  String get errTripClosed => 'ఈ ట్రిప్ ముగిసింది.';

  @override
  String get errNotFound => 'ట్రిప్ దొరకలేదు.';

  @override
  String get youTag => 'మీరు';

  @override
  String get tripHappenedQ => 'ఈ ట్రిప్ జరిగిందా?';

  @override
  String get pricesTitle => 'మండీ ధరలు';

  @override
  String get allVarieties => 'అన్ని రకాలు';

  @override
  String get sortNearest => 'దగ్గరవి';

  @override
  String get sortHighest => 'ఎక్కువ ధర';

  @override
  String get freshToday => 'ఈరోజు';

  @override
  String get freshYesterday => 'నిన్న';

  @override
  String freshDaysOld(int n) {
    return '$n రోజుల పాతది';
  }

  @override
  String priceDate(String date) {
    return 'ధర తేదీ: $date';
  }

  @override
  String get locationNotVerified => 'లొకేషన్ నిర్ధారించలేదు';

  @override
  String varietyCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n రకాలు',
      one: '1 రకం',
    );
    return '$_temp0';
  }

  @override
  String lastUpdatedOffline(String time) {
    return 'చివరి అప్‌డేట్: $time (ఆఫ్‌లైన్)';
  }

  @override
  String lastUpdatedFailed(String time) {
    return 'చివరి అప్‌డేట్: $time (రిఫ్రెష్ కాలేదు)';
  }

  @override
  String get noPricesNearby =>
      'మీ దగ్గర ఈ పంటకు గత 14 రోజుల్లో ధరలు లేవు. \"అన్ని రకాలు\" లేదా వేరే పంట చూడండి.';

  @override
  String get pricesNeedLocation =>
      'మీ లొకేషన్ లేదు, అందుకే దూరం చూపించడం లేదు. ప్రొఫైల్‌లో జోడించండి.';

  @override
  String get perQuintal => 'క్వింటాల్‌కు';

  @override
  String minMaxRange(String range) {
    return 'కనిష్ఠ–గరిష్ఠ $range';
  }

  @override
  String get openInMaps => 'మ్యాప్‌లో చూడండి';

  @override
  String get latestPricesTitle => 'తాజా ధరలు (అన్ని పంటలు)';

  @override
  String get noPricesAtMandi => 'ఈ మండీలో గత 14 రోజుల్లో ధరలు లేవు.';

  @override
  String get chartTitle => 'గత 30 రోజులు';

  @override
  String get chartLegend => 'గీత = మోడల్ ధర · రంగు పట్టీ = కనిష్ఠ–గరిష్ఠ';

  @override
  String get chartTapHint => 'ఆ రోజు ధరల కోసం గీతపై ఒక చుక్కను తాకండి.';

  @override
  String dayPrices(String date, String modal, String range) {
    return '$date: మోడల్ $modal · కనిష్ఠ–గరిష్ఠ $range';
  }

  @override
  String get varietyLabel => 'రకం';

  @override
  String get todaysPricesTitle => 'మీ పంటలకు నేటి ధరలు';

  @override
  String nearestMandi(String mandi) {
    return 'దగ్గరి మండీ: $mandi';
  }

  @override
  String bestWithin(int km, String mandi) {
    return '$km కి.మీ లోపు ఎక్కువ ధర: $mandi';
  }

  @override
  String noPricesWithin(int km) {
    return '$km కి.మీ లోపు గత 14 రోజుల్లో ధరలు లేవు.';
  }

  @override
  String get seeAllMandis => 'అన్ని మండీలు చూడండి';

  @override
  String unverifiedSection(int n) {
    return 'లొకేషన్ నిర్ధారించని మండీలు ($n)';
  }

  @override
  String get radiusAll => 'AP+TS మొత్తం';

  @override
  String radiusWithin(int km) {
    return '$km కి.మీ';
  }

  @override
  String get sortLabel => 'క్రమం';

  @override
  String get distanceLabel => 'దూరం';

  @override
  String noPricesInRadius(int km) {
    return '$km కి.మీ లోపు గత 14 రోజుల్లో ధరలు లేవు. దూరం పెంచి చూడండి.';
  }

  @override
  String get offlineMode =>
      'మీరు ఆఫ్‌లైన్‌లో ఉన్నారు. సేవ్ చేసిన ధరలు చూపిస్తున్నాం — ఇంటర్నెట్ వచ్చాక అప్‌డేట్ అవుతాయి.';

  @override
  String get errFirstLoginOffline =>
      'మొదటిసారి సైన్ ఇన్ చేయడానికి ఇంటర్నెట్ కావాలి. మొబైల్ డేటా లేదా Wi-Fi ఆన్ చేయండి.';

  @override
  String get mandiNotCached =>
      'ఈ మండీ ధరలు మీ ఫోన్‌లో సేవ్ కాలేదు. వాటిని చూడటానికి ఇంటర్నెట్‌కు కనెక్ట్ అవ్వండి.';

  @override
  String get chartNotCached =>
      'ఈ రకం 30 రోజుల చార్ట్ మీ ఫోన్‌లో సేవ్ కాలేదు. చూడటానికి ఇంటర్నెట్‌కు కనెక్ట్ అవ్వండి.';

  @override
  String get searchNeedsInternet =>
      'మండీల జాబితా ఇంకా మీ ఫోన్‌లో సేవ్ కాలేదు. మండీలు వెతకడానికి ఒకసారి ఇంటర్నెట్‌కు కనెక్ట్ అవ్వండి.';

  @override
  String get refreshNeedsInternet =>
      'ఇంటర్నెట్ లేదు — సేవ్ చేసిన ధరలు చూపిస్తున్నాం. రిఫ్రెష్ చేయడానికి ఇంటర్నెట్ కావాలి.';

  @override
  String chartEmptyFor(String crop, String mandi) {
    return 'గత 30 రోజుల్లో $mandiలో $crop ధరలు లేవు.';
  }

  @override
  String get chipNoData => 'డేటా లేదు';
}
