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

  @override
  String get compareTitle => 'మండీలను పోల్చండి';

  @override
  String get compareQuantityLabel => 'పరిమాణం (క్వింటాళ్లు)';

  @override
  String get compareQuantityInvalid =>
      'క్వింటాళ్లు నమోదు చేయండి (0 కంటే ఎక్కువ)';

  @override
  String get compareEnterQuantity =>
      'ప్రతి మండీలో మీకు వచ్చే అంచనా నికర ఆదాయం చూడటానికి పరిమాణం నమోదు చేయండి.';

  @override
  String compareFrom(String place) {
    return 'బయలుదేరే చోటు: $place';
  }

  @override
  String get compareCurrentLocation => 'ప్రస్తుత స్థానం';

  @override
  String get compareUseProfileLocation => 'నా గ్రామం వాడండి';

  @override
  String get compareNeedLocation =>
      'మీ స్థానం సెట్ కాలేదు. ప్రొఫైల్‌లో జోడించండి లేదా ప్రస్తుత స్థానం వాడండి.';

  @override
  String get compareGpsFailed => 'మీ ప్రస్తుత స్థానం దొరకలేదు.';

  @override
  String get compareTransport => 'రవాణా';

  @override
  String get transportFixed => 'రవాణా ఖర్చు నేనే రాస్తాను';

  @override
  String get transportShared => 'ట్రక్కును పంచుకుంటాను';

  @override
  String get transportSharedVehicle => 'పంచుకునే వాహనం';

  @override
  String get fixedTransportLabel => 'రవాణా ఖర్చు (₹, మొత్తం)';

  @override
  String get fixedTransportInvalid => 'రవాణా ఖర్చును రూపాయల్లో నమోదు చేయండి';

  @override
  String get editCosts => 'ఖర్చులు మార్చండి';

  @override
  String get editCostsTitle => 'అమ్మకపు ఖర్చులు';

  @override
  String get costsPlaceholderNote =>
      'ఇవి తాత్కాలిక విలువలు — మీ మండీకి తగ్గట్టు మార్చండి.';

  @override
  String get costCommission => 'కమీషన్ (%)';

  @override
  String get costMarketFee => 'మార్కెట్ ఫీజు (%)';

  @override
  String get costHamali => 'హమాలీ / లోడింగ్ (క్వింటాల్‌కు ₹)';

  @override
  String get costWeighing => 'తూకం (క్వింటాల్‌కు ₹)';

  @override
  String get costMisc => 'ఇతర ఖర్చులు (క్వింటాల్‌కు ₹)';

  @override
  String costRatePerKm(String vehicle) {
    return '$vehicle: రేటు (కి.మీ.కు ₹)';
  }

  @override
  String costDefault(String value) {
    return 'డిఫాల్ట్: $value';
  }

  @override
  String get costsReset => 'డిఫాల్ట్ విలువలకు మార్చండి';

  @override
  String get costInvalid => '0 లేదా అంతకంటే ఎక్కువ సంఖ్య నమోదు చేయండి';

  @override
  String get costPctTooHigh => 'గరిష్టంగా 20%';

  @override
  String get estimateNote =>
      'ఇది అంచనా మాత్రమే. చివరి మొత్తం గ్రేడ్, తూకం, కోతలు, కొనుగోలుదారుల ఆఫర్లపై ఆధారపడి ఉంటుంది.';

  @override
  String bestReturn(String mandi, String amount, String nearest) {
    return 'ఉత్తమ అంచనా ఆదాయం: $mandi — $nearest కంటే $amount ఎక్కువ';
  }

  @override
  String bestIsNearest(String mandi) {
    return 'ఉత్తమ అంచనా ఆదాయం: $mandi — దగ్గరి మండీ';
  }

  @override
  String moreThanNearest(String amount) {
    return 'దగ్గరి మండీ కంటే $amount ఎక్కువ';
  }

  @override
  String lessThanNearest(String amount) {
    return 'దగ్గరి మండీ కంటే $amount తక్కువ';
  }

  @override
  String get sameAsNearest => 'దగ్గరి మండీతో సమానం';

  @override
  String get nearestChip => 'దగ్గరిది';

  @override
  String extraTravel(String time) {
    return '$time ఎక్కువ ప్రయాణం';
  }

  @override
  String durationHoursMinutes(int h, int m) {
    return '$h గం $m ని';
  }

  @override
  String durationMinutes(int m) {
    return '$m ని';
  }

  @override
  String roadDistance(String km) {
    return '$km కి.మీ.';
  }

  @override
  String approxDistance(String km) {
    return '$km కి.మీ. (సుమారు)';
  }

  @override
  String get netEstimated => 'అంచనా నికర ఆదాయం';

  @override
  String netPerQuintal(String amount) {
    return 'క్వింటాల్‌కు $amount';
  }

  @override
  String priceOn(String price, String date) {
    return '$price/క్వి. · $date';
  }

  @override
  String priceAgeWarning(int days) {
    return '$days రోజుల క్రితం';
  }

  @override
  String netRange(String low, String high) {
    return 'గ్రేడ్‌ను బట్టి $low – $high రావచ్చు (కనిష్ట/గరిష్ట ధర ఆధారంగా)';
  }

  @override
  String withOwnVehicle(String amount) {
    return 'వాహనం మొత్తం అద్దెకు తీసుకుంటే: $amount';
  }

  @override
  String get showBreakdown => 'వివరాలు చూపండి';

  @override
  String get hideBreakdown => 'వివరాలు దాచండి';

  @override
  String bdGross(String qty, String price) {
    return 'అమ్మకం విలువ ($qty క్వి. × $price)';
  }

  @override
  String bdTransportTrips(int n) {
    return 'రవాణా ($n ట్రిప్పులు)';
  }

  @override
  String get bdTransportOneTrip => 'రవాణా (1 ట్రిప్పు)';

  @override
  String get bdTransportShared => 'రవాణా (మీ వాటా)';

  @override
  String get bdTransportFixed => 'రవాణా (మీరు రాసిన మొత్తం)';

  @override
  String get bdHamali => 'హమాలీ / లోడింగ్';

  @override
  String get bdWeighing => 'తూకం';

  @override
  String get bdMisc => 'ఇతర ఖర్చులు';

  @override
  String bdCommission(String pct) {
    return 'కమీషన్ ($pct%)';
  }

  @override
  String bdMarketFee(String pct) {
    return 'మార్కెట్ ఫీజు ($pct%)';
  }

  @override
  String get bdNet => 'నికరం';

  @override
  String get findSharedTruck => 'ఈ మండీకి పంచుకునే ట్రక్కు వెతకండి';

  @override
  String get noRecentTitle => 'ఇటీవలి ధర లేదు (లెక్కలో లేవు)';

  @override
  String noRecentLast(String date) {
    return 'చివరి ధర $date';
  }

  @override
  String get compareDistanceNote =>
      'రోడ్డు దూరాలు OpenRouteService నుండి. \"సుమారు\" = సరళ రేఖ × 1.3.';

  @override
  String get costRateNote =>
      'రేటు మీ గ్రామం నుండి మండీ వరకు (ఒక వైపు) కి.మీ.కు. ఖాళీగా తిరిగి వచ్చే ప్రయాణం ఈ రేటులోనే కలిసి ఉంది.';

  @override
  String travelByVehicle(String time, String vehicle) {
    return '$vehicleలో సుమారు $time';
  }

  @override
  String travelByRoad(String time) {
    return 'రోడ్డు మార్గంలో సుమారు $time';
  }

  @override
  String durationHours(int h) {
    return '$h గం';
  }

  @override
  String get sharedTotalLoad => 'వాహనంలో మొత్తం సరుకు (క్వి.)';

  @override
  String sharedTotalLoadDefault(String qty) {
    return 'డిఫాల్ట్: $qty క్వి. (వాహనం నిండుగా)';
  }

  @override
  String loadBelowQuantity(String qty) {
    return 'కనీసం మీ $qty క్వి. ఉండాలి';
  }

  @override
  String sharedShareNote(String total) {
    return 'మీ వాటా మొత్తం $total క్వి. సరుకు అని లెక్కించబడింది. తక్కువ మంది రైతులు చేరితే మీ వాటా పెరుగుతుంది.';
  }

  @override
  String get quoteAdd => 'ఈ మండీకి నా దగ్గర కోట్ ఉంది';

  @override
  String get quoteEdit => 'నా కోట్ మార్చండి';

  @override
  String quoteTitle(String mandi) {
    return '$mandiకి డ్రైవర్ కోట్';
  }

  @override
  String get quotePrice => 'మొత్తం రవాణా ధర (₹)';

  @override
  String get quotePriceInvalid => 'ధరను రూపాయల్లో నమోదు చేయండి';

  @override
  String get quoteSharedHint =>
      'ఈ వాహనాన్ని పంచుకుంటున్నారు: మీ భాగం = ధర × మీ క్వి. ÷ మొత్తం సరుకు.';

  @override
  String get quoteRemove => 'కోట్ తీసివేయండి';

  @override
  String quoteUsed(String amount) {
    return 'మీ కోట్: $amount';
  }

  @override
  String quoteUsedShare(String amount, String share) {
    return 'మీ కోట్: $amount, మీ వాటా $share';
  }

  @override
  String get bdTransportQuote => 'రవాణా (మీ కోట్)';

  @override
  String get bdTransportQuoteShare => 'రవాణా (మీ కోట్‌లో మీ వాటా)';

  @override
  String get cancel => 'రద్దు';

  @override
  String get addSale => 'అమ్మకం జోడించండి';

  @override
  String get allCrops => 'అన్ని పంటలు';

  @override
  String get checkOfferButton => 'ధర చెక్ చేయండి';

  @override
  String get checkOfferHere => 'ఇక్కడ వ్యాపారి ధర చెక్ చేయండి';

  @override
  String get checkOfferTitle => 'వ్యాపారి ధర చెక్';

  @override
  String get clear => 'తీసివేయి';

  @override
  String get dedCommission => 'కమీషన్';

  @override
  String get dedHamali => 'హమాలీ';

  @override
  String get dedOther => 'ఇతర';

  @override
  String get dedWeighing => 'తూకం';

  @override
  String get deductionAdd => 'కోత జోడించండి';

  @override
  String get deductionsTitle => 'కోతలు';

  @override
  String get delete => 'తొలగించు';

  @override
  String diffLessPerQ(String per) {
    return 'క్వింటాకు $per తక్కువ';
  }

  @override
  String diffLessTotal(String per, String total, String q) {
    return 'క్వింటాకు $per తక్కువ = $q క్వి.కు $total తక్కువ';
  }

  @override
  String diffMorePerQ(String per) {
    return 'క్వింటాకు $per ఎక్కువ';
  }

  @override
  String diffMoreTotal(String per, String total, String q) {
    return 'క్వింటాకు $per ఎక్కువ = $q క్వి.కు $total ఎక్కువ';
  }

  @override
  String get diffSame => 'మోడల్ ధరకు సమానం';

  @override
  String get filterAll => 'అన్నీ';

  @override
  String gradeDiffers(String grade) {
    return 'మీ గ్రేడ్ రిఫరెన్స్ గ్రేడ్ ($grade) కంటే వేరు. గ్రేడ్ ధరపై ప్రభావం చూపుతుంది.';
  }

  @override
  String get homeOfferHint => 'వ్యాపారి ధరను ఇటీవలి మార్కెట్ ధరలతో పోల్చండి.';

  @override
  String get homeOfferQuestion => 'వ్యాపారి ధర చెప్పారా?';

  @override
  String get markPaid => 'పూర్తిగా చెల్లించారు';

  @override
  String nearbyMedian(String price, int count) {
    return 'దగ్గరి మార్కెట్లు (50 కి.మీ.): మధ్యస్థ ధర $price ($count మార్కెట్లు)';
  }

  @override
  String get nearbyNone => '50 కి.మీ. లోపు మరే మార్కెట్‌లో ఇటీవలి ధర లేదు.';

  @override
  String get noMandiMatch => 'సరిపోయే మార్కెట్ లేదు.';

  @override
  String get noRecentPriceHere => 'ఇక్కడ ఈ రకానికి ఇటీవలి ధర లేదు';

  @override
  String get noRecentPriceNearby =>
      'మీ దగ్గర ఏ మార్కెట్‌లోనూ ఈ రకానికి ఇటీవలి ధర లేదు. పోల్చడానికి మార్కెట్ ఎంచుకోండి.';

  @override
  String get notSynced => 'ఇంకా సింక్ కాలేదు';

  @override
  String notSyncedCount(int count) {
    return '$count నమోదులు ఇంకా సింక్ కాలేదు: ఈ ఫోన్‌లో సేవ్ అయ్యాయి, ఇంటర్నెట్ వచ్చాక అప్‌లోడ్ అవుతాయి.';
  }

  @override
  String get offerChecklist =>
      'నిర్ణయం తీసుకునే ముందు గ్రేడ్, తేమ, తూకం, కోతలు, చెల్లింపు నిబంధనలు చూసుకోండి.';

  @override
  String get offerEnterPrice => 'పోల్చడానికి వ్యాపారి ధర నమోదు చేయండి.';

  @override
  String get offerGrade => 'గ్రేడ్ (ఐచ్ఛికం)';

  @override
  String get offerInfoOnly =>
      'ఇది ధర సమాచారం మాత్రమే, సలహా కాదు. నిర్ణయం మీదే.';

  @override
  String offerMandi(String name) {
    return 'మార్కెట్: $name';
  }

  @override
  String get offerOfflinePrices => 'ఆఫ్‌లైన్: సేవ్ చేసిన ధరలు వాడుతున్నాం.';

  @override
  String get offerPriceLabel => 'వ్యాపారి ధర (క్వింటాకు ₹)';

  @override
  String get offerQuantity => 'పరిమాణం (క్వింటాళ్లు)';

  @override
  String get overdue => 'గడువు దాటింది';

  @override
  String overdueCount(int count) {
    return '$count అమ్మకాల చెల్లింపు గడువు దాటింది';
  }

  @override
  String overdueSince(String date) {
    return '$date నుండి గడువు దాటింది';
  }

  @override
  String get partPayment => 'కొంత చెల్లింపు నమోదు';

  @override
  String get partPaymentAmount => 'ఇప్పుడు అందిన మొత్తం';

  @override
  String get partPaymentTitle => 'కొంత చెల్లింపు';

  @override
  String get payPaid => 'చెల్లించారు';

  @override
  String get payPartial => 'కొంత అందింది';

  @override
  String get payPending => 'బాకీ';

  @override
  String get paymentTitle => 'చెల్లింపు';

  @override
  String get pickMandi => 'మార్కెట్ ఎంచుకోండి';

  @override
  String get recordOffer => 'ఈ ధర / అమ్మకం నమోదు చేయండి';

  @override
  String refAt(String mandi, String variety, String grade) {
    return '$mandi ($variety, $grade)';
  }

  @override
  String refModal(String price) {
    return 'సాధారణ (మోడల్) ధర: $price';
  }

  @override
  String refRange(String range) {
    return 'కనిష్ఠ – గరిష్ఠ: $range';
  }

  @override
  String refStale(String date) {
    return '$date నాటి ధర: ధరలు మారి ఉండవచ్చు.';
  }

  @override
  String get remove => 'తీసివేయి';

  @override
  String get saleAmountPaid => 'ఇప్పటివరకు అందిన మొత్తం';

  @override
  String saleBalance(String amount) {
    return 'ఇంకా రావాల్సింది: $amount';
  }

  @override
  String get saleCrop => 'పంట';

  @override
  String saleDateLabel(String date) {
    return 'తేదీ: $date';
  }

  @override
  String get saleDeleteBody =>
      'ఈ నమోదు ఈ ఫోన్ నుండి, మీ ఖాతా నుండి తొలగిపోతుంది.';

  @override
  String get saleDeleteTitle => 'ఈ నమోదు తొలగించాలా?';

  @override
  String saleDue(String date) {
    return 'చెల్లింపు గడువు: $date';
  }

  @override
  String get saleDueNone => 'చెల్లింపు గడువు తేదీ (ఐచ్ఛికం)';

  @override
  String get saleEditTitle => 'నమోదు మార్చండి';

  @override
  String get saleFinalPrice => 'తుది ధర (క్వింటాకు ₹)';

  @override
  String get saleFinalRequired => 'తుది ధర నమోదు చేయండి';

  @override
  String get saleFixErrors => 'గుర్తించిన వివరాలు సరిచేయండి.';

  @override
  String get saleMandiText => 'జాబితాలో లేని మార్కెట్? పేరు రాయండి';

  @override
  String saleNet(String net, String gross, String ded) {
    return 'నికరం: $net ($gross − కోతలు $ded)';
  }

  @override
  String saleNetShort(String amount) {
    return 'నికరం $amount';
  }

  @override
  String get saleNetUnknown => 'నికరం: పరిమాణం, తుది ధర నమోదు చేయండి';

  @override
  String get saleNewTitle => 'ధర / అమ్మకం నమోదు';

  @override
  String get saleNotes => 'గమనికలు';

  @override
  String get salePaidInvalid => 'సరైన మొత్తం నమోదు చేయండి';

  @override
  String get salePaidTooMuch => 'నికర మొత్తం కంటే ఎక్కువ';

  @override
  String get saleQtyRequired => 'క్వింటాళ్లలో పరిమాణం నమోదు చేయండి';

  @override
  String saleReference(String price, String date) {
    return 'చెక్ చేసినప్పుడు మార్కెట్ ధర: $price ($date)';
  }

  @override
  String get saleSaved => 'ఈ ఫోన్‌లో సేవ్ అయింది.';

  @override
  String get saleTrader => 'వ్యాపారి పేరు';

  @override
  String get saleTraderPrivate => 'ఐచ్ఛికం. మీకు మాత్రమే కనిపిస్తుంది.';

  @override
  String get saleVariety => 'రకం';

  @override
  String get salesEmpty =>
      'ఇంకా అమ్మకాలు లేవు. ధర చెక్ చేయండి లేదా అమ్మకం జోడించండి.';

  @override
  String get salesNoneForFilter => 'ఈ ఎంపికకు ఏమీ లేవు.';

  @override
  String seasonKharif(String year) {
    return 'ఖరీఫ్ $year';
  }

  @override
  String seasonRabi(String year) {
    return 'రబీ $year';
  }

  @override
  String seasonSummer(String year) {
    return 'వేసవి $year';
  }

  @override
  String get seasonPending => 'రావాల్సిన బాకీలు';

  @override
  String get seasonQtySold => 'అమ్మిన పరిమాణం';

  @override
  String get seasonReceived => 'మొత్తం అందింది';

  @override
  String get share => 'షేర్';

  @override
  String get shareDate => 'తేదీ';

  @override
  String get shareFinalPrice => 'ధర';

  @override
  String get shareIncludeTrader => 'వ్యాపారి పేరు చేర్చండి';

  @override
  String get shareIntro => 'చిన్న సారాంశం షేర్ చేయండి (వాట్సాప్ మొదలైనవి).';

  @override
  String get shareMandi => 'మార్కెట్';

  @override
  String get shareNet => 'నికరంగా అందేది';

  @override
  String get shareOfferPrice => 'వ్యాపారి ధర';

  @override
  String get sharePayment => 'చెల్లింపు';

  @override
  String get shareQuantity => 'పరిమాణం';

  @override
  String get shareSummary => 'సారాంశం షేర్';

  @override
  String get shareTitle => 'మండీమిత్ర – అమ్మకం సారాంశం';

  @override
  String get stageOffer => 'ధర ఆఫర్';

  @override
  String get stageSold => 'అమ్మారు';

  @override
  String get syncLater =>
      'ఇప్పుడు అప్‌లోడ్ కాలేదు. ఈ ఫోన్‌లో సేవ్ అయింది; ఇంటర్నెట్ వచ్చాక మళ్లీ ప్రయత్నిస్తాం.';

  @override
  String get syncNow => 'ఇప్పుడు సింక్ చేయండి';

  @override
  String trendDown(String amount) {
    return 'గత 7 రోజులు: $amount తగ్గింది';
  }

  @override
  String get trendFlat => 'గత 7 రోజులు: స్థిరంగా ఉంది';

  @override
  String trendUp(String amount) {
    return 'గత 7 రోజులు: $amount పెరిగింది';
  }

  @override
  String get unitQ => 'క్వి.';

  @override
  String get verdictBelowTypical => 'సాధారణం కంటే తక్కువ';

  @override
  String get verdictFair => 'న్యాయమైన ధర లేదా ఎక్కువ';

  @override
  String get verdictSlightlyBelow => 'కొంచెం తక్కువ';

  @override
  String get verdictVeryLow => 'చాలా తక్కువ: నమోదైన కనిష్ఠ ధర కంటే తక్కువ';

  @override
  String netChangedAsk(String amount) {
    return 'నికరం $amount కి మారింది. అందిన మొత్తాన్ని కూడా దీనికి మార్చాలా?';
  }

  @override
  String signOutUnsynced(int count) {
    return '$count అమ్మకాలు ఇంకా ఆన్‌లైన్‌లో సేవ్ కాలేదు. ముందు ఇంటర్నెట్‌కు కనెక్ట్ అవ్వండి, లేదా అయినా సైన్ అవుట్ చేయండి (అవి తొలగిపోతాయి).';
  }

  @override
  String get signOutAnyway => 'అయినా సైన్ అవుట్';

  @override
  String get fcTitle => 'ఇప్పుడే అమ్మాలా లేక ఆగాలా?';

  @override
  String fcLatestPrice(String price, String date) {
    return 'తాజా ధర $price ($date)';
  }

  @override
  String fcInDays(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days రోజుల్లో',
      one: 'రేపు',
    );
    return '$_temp0';
  }

  @override
  String fcRange(String low, String high) {
    return '$low – $high';
  }

  @override
  String fcMiddle(String mid) {
    return 'మధ్య ధర $mid';
  }

  @override
  String fcTested(String error, String pct) {
    return 'గత 6 నెలలపై పరీక్షించిన మోడల్: సాధారణ తేడా ±$error/క్వి ($pct% సార్లు అసలు ధర ఈ పరిధిలోనే ఉంది)';
  }

  @override
  String fcWaitMayHelp(String amount, int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days రోజుల్లో',
      one: 'రేపటికి',
    );
    return 'ఆగితే లాభం ఉండొచ్చు: $_temp0 సుమారు +$amount (ఖచ్చితం కాదు)';
  }

  @override
  String get fcSellReasonable => 'ఇప్పుడే అమ్మడం సరైనదిగా కనిపిస్తోంది';

  @override
  String get fcUncertain => 'ఖచ్చితంగా చెప్పలేం — ధర ఏ వైపైనా వెళ్లొచ్చు';

  @override
  String get fcSellNowMoney => 'ఇప్పుడే అమ్మండి — మీకు ఇప్పుడే డబ్బు అవసరం';

  @override
  String get fcRangeOnly =>
      'సంభావ్య ధర పరిధి మాత్రమే — స్పష్టమైన పెరుగుదల లేదా తగ్గుదల లేదు';

  @override
  String get fcNoForecastShort => 'నమ్మదగిన అంచనా లేదు';

  @override
  String get fcDisclaimer =>
      'ధర అంచనాలు అంచనాలు మాత్రమే, హామీ కాదు. మీ పరిస్థితిని బట్టి నిర్ణయం తీసుకోండి.';

  @override
  String fcSpoilageWarning(String crop) {
    return '$crop త్వరగా పాడవుతుంది. కొన్ని రోజులు ఆగినా బరువు, నాణ్యత తగ్గొచ్చు.';
  }

  @override
  String fcPerQuintal(String amount) {
    return 'క్వింటాకు $amount';
  }

  @override
  String fcGainLine(String cost, String amount) {
    return 'నిల్వ ఖర్చు ($cost) తర్వాత: $amount';
  }

  @override
  String get fcHoldingCosts => 'నిల్వ ఖర్చులు';

  @override
  String fcHoldingSummary(String storage, String pct) {
    return 'నిల్వ $storage/క్వి/రోజు · పాడవడం $pct%/రోజు';
  }

  @override
  String get fcEditCosts => 'నిల్వ ఖర్చులు మార్చండి';

  @override
  String get fcStorageLabel => 'నిల్వ ఖర్చు (క్వింటాకు రోజుకు ₹)';

  @override
  String get fcSpoilageLabel => 'పాడవడం (రోజుకు విలువలో %)';

  @override
  String get fcNeedMoney => 'నాకు ఇప్పుడే డబ్బు కావాలి';

  @override
  String get fcDefaultsNote =>
      'మొదటి విలువలు సుమారు అంచనాలు. మీ నిజమైన ఖర్చులకు మార్చండి.';

  @override
  String get fcUseDefaults => 'మొదటి విలువలు వాడండి';

  @override
  String fcSavedForecast(String date) {
    return '$date నాటి సేవ్ చేసిన అంచనా (ఇంటర్నెట్ లేదు)';
  }

  @override
  String fcMadeOn(String date) {
    return 'అంచనా తేదీ $date';
  }

  @override
  String get fcLegend =>
      'పట్టీ = సంభావ్య పరిధి · చుక్క = మధ్య ధర · గీత = తాజా ధర';

  @override
  String get fcNotSaved =>
      'ఈ ఫోన్‌లో అంచనా సేవ్ కాలేదు. లోడ్ చేయడానికి ఇంటర్నెట్‌కు కనెక్ట్ అవ్వండి.';

  @override
  String get fcShowDetails => 'అంచనా వివరాలు చూపించు';

  @override
  String get fcHideDetails => 'అంచనా వివరాలు దాచు';

  @override
  String get fcLoadFailed =>
      'అంచనా లోడ్ కాలేదు. కొంతసేపటి తర్వాత మళ్ళీ ప్రయత్నించండి.';

  @override
  String fcReasonNotReliable(String crop) {
    return 'నమ్మదగిన అంచనా లేదు: మా పరీక్షల ప్రకారం $crop ధరలను ఇంకా నమ్మదగినంతగా అంచనా వేయలేం.';
  }

  @override
  String fcReasonHistory(String crop) {
    return 'నమ్మదగిన అంచనా లేదు: ఈ మండీలో $crop ధరల చరిత్ర ఇంకా సరిపడా లేదు.';
  }

  @override
  String fcReasonStale(String date) {
    return 'నమ్మదగిన అంచనా లేదు: ఇక్కడ చివరి అంచనా ($date) పాతది — ఈ మండీ ఇటీవల ధరలు నివేదించలేదు.';
  }

  @override
  String fcReasonNoVariety(String crop) {
    return 'నమ్మదగిన అంచనా లేదు: ఈ మండీలో $crop రకం తెలియదు.';
  }

  @override
  String get fcRowNotReliable => 'ఇంత ముందుకు నమ్మదగిన అంచనా లేదు';

  @override
  String get fcHeadSellReasonable =>
      'ఆగడం వల్ల స్పష్టమైన లాభం లేదు — ఇప్పుడే అమ్మడం సరైనదిగా కనిపిస్తోంది';

  @override
  String fcSteady(String price) {
    return 'ఇటీవల ధర $price వద్ద స్థిరంగా ఉంది; స్వల్ప మార్పులు రావచ్చు.';
  }

  @override
  String compareNoneWithin(String crop, int km) {
    return 'గత 14 రోజుల్లో $km కి.మీ. లోపు $crop ధరలు లేవు.';
  }

  @override
  String compareNoneAll(String crop) {
    return 'గత 14 రోజుల్లో AP లేదా తెలంగాణలో ఎక్కడా $crop ధరలు లేవు.';
  }

  @override
  String get compareFartherQ => 'ఇంకా దూరంలోని మండీలతో పోల్చాలా?';

  @override
  String compareWiden(String range) {
    return '$range చూపించు';
  }

  @override
  String get alertsTitle => 'హెచ్చరికలు';

  @override
  String get inboxTab => 'సందేశాలు';

  @override
  String get myAlertsTab => 'నా ధర హెచ్చరికలు';

  @override
  String get notifSettingsTitle => 'నోటిఫికేషన్ సెట్టింగ్‌లు';

  @override
  String get openInbox => 'నోటిఫికేషన్లు';

  @override
  String unreadCount(int count) {
    return '$count చదవనివి';
  }

  @override
  String get inboxEmpty =>
      'ఇంకా సందేశాలు లేవు. ధర హెచ్చరికలు, రవాణా జవాబులు, చెల్లింపు గుర్తుచేతలు ఇక్కడ కనిపిస్తాయి.';

  @override
  String get inboxToday => 'ఈరోజు';

  @override
  String get inboxYesterday => 'నిన్న';

  @override
  String get markAllRead => 'అన్నీ చదివినట్లు';

  @override
  String get inboxSaved => 'ఈ ఫోన్‌లో సేవ్ అయిన సందేశాలు చూపిస్తున్నాం.';

  @override
  String get rulesEmpty =>
      'ఇంకా ధర హెచ్చరికలు లేవు. ఒకటి జోడిస్తే, ధర సరిగ్గా ఉన్నప్పుడు మీకు చెబుతాం.';

  @override
  String get addAlert => 'ధర హెచ్చరిక జోడించు';

  @override
  String get ruleLimitMsg =>
      'గరిష్టంగా 10 హెచ్చరికలు మాత్రమే. కొత్తది జోడించడానికి ఒకటి తొలగించండి.';

  @override
  String ruleCount(int count) {
    return '10లో $count హెచ్చరికలు';
  }

  @override
  String ruleAbove(String crop, String price) {
    return '$crop ధర $price దాటితే';
  }

  @override
  String ruleBelow(String crop, String price) {
    return '$crop ధర $price కంటే తగ్గితే';
  }

  @override
  String ruleChange(String crop, String pct) {
    return '$crop ధర $pct% లేదా ఎక్కువ మారితే';
  }

  @override
  String ruleAtMandi(String mandi) {
    return '$mandi మండీలో';
  }

  @override
  String ruleWithinKm(String km) {
    return '$km కి.మీ. లోపు ఏ మండీ అయినా';
  }

  @override
  String get ruleOnOff => 'హెచ్చరిక ఆన్ / ఆఫ్';

  @override
  String get newAlertTitle => 'కొత్త ధర హెచ్చరిక';

  @override
  String get editAlertTitle => 'ధర హెచ్చరిక మార్చండి';

  @override
  String get ruleWhereLabel => 'ఎక్కడ';

  @override
  String get ruleOneMandi => 'ఒక మండీ';

  @override
  String get ruleNearMe => 'నా దగ్గర ఏ మండీ అయినా';

  @override
  String get ruleChooseMandi => 'మండీ ఎంచుకోండి';

  @override
  String get ruleChangeMandi => 'మార్చు';

  @override
  String get ruleWhenLabel => 'ధర ఇలా అయితే చెప్పండి';

  @override
  String get ruleTypeAbove => 'దాటితే';

  @override
  String get ruleTypeBelow => 'తగ్గితే';

  @override
  String get ruleTypeChange => '% మారితే';

  @override
  String get rulePriceField => 'ధర (క్వింటాకు ₹)';

  @override
  String get rulePctField => 'మార్పు (%)';

  @override
  String get ruleAtThresholdNote =>
      'ధర సరిగ్గా ఈ మొత్తం ఉన్నా హెచ్చరిక వస్తుంది.';

  @override
  String get ruleChangeHint => 'ఆ మండీ గత ధరతో పోల్చి, పెరిగినా తగ్గినా.';

  @override
  String ruleLatestPrice(String price) {
    return 'ఇక్కడ తాజా ధర: $price';
  }

  @override
  String get ruleCheckedDaily => 'కొత్త ధరలు వచ్చాక ప్రతి సాయంత్రం చూస్తాం.';

  @override
  String get ruleSave => 'హెచ్చరిక సేవ్ చేయి';

  @override
  String get ruleDelete => 'హెచ్చరిక తొలగించు';

  @override
  String get ruleDeleteConfirm => 'ఈ హెచ్చరికను తొలగించాలా?';

  @override
  String get ruleSaved => 'హెచ్చరిక సేవ్ అయింది.';

  @override
  String get ruleSavedOffline =>
      'ఈ ఫోన్‌లో సేవ్ అయింది. ఇంటర్నెట్ వచ్చాక ఆన్‌లైన్‌లోకి వెళ్తుంది.';

  @override
  String get errThresholdMissing => 'ఒక సంఖ్య నమోదు చేయండి';

  @override
  String get errThresholdInvalid => '0 కంటే ఎక్కువ సంఖ్య నమోదు చేయండి';

  @override
  String get errPriceTooHigh => 'ఆ ధర చాలా ఎక్కువ';

  @override
  String get errPctRange => '0.5 నుండి 100 మధ్య నమోదు చేయండి';

  @override
  String get errNeedWhere => 'ఒక మండీ లేదా దూరం ఎంచుకోండి';

  @override
  String get errNeedLocation =>
      '\'నా దగ్గర\' వాడటానికి ప్రొఫైల్‌లో మీ గ్రామం లొకేషన్ జోడించండి.';

  @override
  String get alertMeButton => 'ధర పెరిగినా / తగ్గినా చెప్పండి…';

  @override
  String get alertMeTooltip => 'ఈ మండీకి ధర హెచ్చరిక';

  @override
  String get prefPriceAlerts => 'ధర హెచ్చరికలు';

  @override
  String get prefPriceAlertsDesc => 'మీ ధర హెచ్చరిక సరిపోయినప్పుడు.';

  @override
  String get prefDigest => 'ఈరోజు మంచి మండీ';

  @override
  String get prefDigestDesc =>
      'ప్రతి సాయంత్రం: 100 కి.మీ. లోపు మంచి ధర, మీ దగ్గరి మండీతో పోలిక.';

  @override
  String get prefForecast => 'అమ్మాలా ఆగాలా అంచనాలు';

  @override
  String get prefForecastDesc =>
      'ఆగితే లాభం ఉండొచ్చు అనిపించినప్పుడే, 100 కి.మీ. లోపు మీ పంటలకు. ఇవి అంచనాలు, హామీలు కాదు.';

  @override
  String get prefPooling => 'వాహన రవాణా';

  @override
  String get prefPoolingDesc =>
      'ట్రిప్ అభ్యర్థనలు, జవాబులు, రద్దైన ట్రిప్పులు.';

  @override
  String get prefPayments => 'చెల్లింపు గుర్తుచేతలు';

  @override
  String get prefPaymentsDesc =>
      'గడువుకు ఒక రోజు ముందు, ఆలస్యమైతే ప్రతి 3 రోజులకు.';

  @override
  String get prefOffNote =>
      'ఆఫ్ చేసిన రకం సందేశాలు కూడా శబ్దం లేకుండా ఇన్‌బాక్స్‌లో ఉంటాయి.';

  @override
  String get quietHours => 'నిశ్శబ్ద సమయం';

  @override
  String get quietHoursDesc =>
      'ధర, అంచనా, మంచి మండీ, మండీ రద్దీ సందేశాలు ఇన్‌బాక్స్‌లో ఉంటాయి. రవాణా, చెల్లింపులు మాత్రం వస్తాయి.';

  @override
  String get quietFrom => 'నుండి';

  @override
  String get quietTo => 'వరకు';

  @override
  String get pushBlocked =>
      'ఈ ఫోన్‌లో మండీమిత్రకు నోటిఫికేషన్లు ఆఫ్‌లో ఉన్నాయి. ఫోన్ సెట్టింగ్‌లు > యాప్‌లు > మండీమిత్ర > నోటిఫికేషన్లలో ఆన్ చేయండి.';

  @override
  String get pushAllow => 'నోటిఫికేషన్లు అనుమతించు';

  @override
  String get settingsAlerts => 'ధర హెచ్చరికలు & సందేశాలు';

  @override
  String get channelPriceAlerts => 'ధర హెచ్చరికలు';

  @override
  String get channelPriceAlertsDesc => 'మీ ధర హెచ్చరికలు';

  @override
  String get channelPooling => 'రవాణా';

  @override
  String get channelPoolingDesc => 'ట్రిప్ అభ్యర్థనలు, జవాబులు';

  @override
  String get channelPayments => 'చెల్లింపులు';

  @override
  String get channelPaymentsDesc => 'చెల్లింపు గడువు గుర్తుచేతలు';

  @override
  String get channelForecastDigest => 'అంచనా & సారాంశం';

  @override
  String get channelForecastDigestDesc =>
      'అమ్మాలా ఆగాలా అంచనాలు, ఈరోజు మంచి మండీ';

  @override
  String notifPriceAlertTitle(String crop) {
    return '$crop ధర హెచ్చరిక';
  }

  @override
  String notifPriceAbove(
    String mandi,
    String crop,
    String price,
    String threshold,
  ) {
    return '$mandi: $crop $price/క్వింటా — మీ $threshold లేదా ఎక్కువ.';
  }

  @override
  String notifPriceBelow(
    String mandi,
    String crop,
    String price,
    String threshold,
  ) {
    return '$mandi: $crop $price/క్వింటా — మీ $threshold లేదా తక్కువ.';
  }

  @override
  String notifPriceChangeTitle(String crop) {
    return '$crop ధర మార్పు';
  }

  @override
  String notifPriceUp(
    String mandi,
    String crop,
    String price,
    String pct,
    String prev,
  ) {
    return '$mandi: $crop $price/క్వింటా, గత ధర $prev కంటే $pct% పెరిగింది.';
  }

  @override
  String notifPriceDown(
    String mandi,
    String crop,
    String price,
    String pct,
    String prev,
  ) {
    return '$mandi: $crop $price/క్వింటా, గత ధర $prev కంటే $pct% తగ్గింది.';
  }

  @override
  String notifMoreMandis(int count) {
    return '(+$count మండీలు)';
  }

  @override
  String get notifSummaryTitle => 'మరిన్ని ధర హెచ్చరికలు';

  @override
  String notifSummaryBody(int count) {
    return 'ఈరోజు మరో $count హెచ్చరికలు సరిపోయాయి.';
  }

  @override
  String get notifDigestTitle => 'ఈరోజు మంచి మండీలు (100 కి.మీ. లోపు)';

  @override
  String notifDigestLine(
    String crop,
    String best,
    String price,
    String km,
    String nearest,
    String nprice,
    String nkm,
  ) {
    return '$crop: $best $price ($km కి.మీ.); దగ్గరిది $nearest $nprice ($nkm కి.మీ.)';
  }

  @override
  String notifDigestSame(String crop, String best, String price, String km) {
    return '$crop: దగ్గరి మండీ $best లోనే మంచి ధర $price ($km కి.మీ.)';
  }

  @override
  String get notifDigestNote => 'రవాణా ఖర్చు అంచనాతో.';

  @override
  String get notifForecastTitle => 'వేచి ఉంటే లాభం ఉండొచ్చు (అంచనా)';

  @override
  String notifForecastBody(
    String crop,
    String mandi,
    String low,
    String high,
    int days,
    String today,
  ) {
    return '$mandiలో $crop: $days రోజుల్లో ధర $low–$high ఉండొచ్చు (అంచనా; ఈరోజు $today). ఇది హామీ కాదు.';
  }

  @override
  String get notifPayDueTitle => 'రేపు చెల్లింపు గడువు';

  @override
  String notifPayDueTrader(
    String trader,
    String amount,
    String crop,
    String date,
  ) {
    return '$trader నుండి $cropకి $amount రావాలి (గడువు $date).';
  }

  @override
  String notifPayDueNoTrader(String amount, String crop, String date) {
    return '$cropకి $amount రావాలి (గడువు $date).';
  }

  @override
  String get notifPayOverdueTitle => 'చెల్లింపు ఆలస్యం';

  @override
  String notifPayOverdueBody(
    String amount,
    String crop,
    int days,
    String date,
  ) {
    return '$cropకి $amount — $days రోజులు ఆలస్యం (గడువు $date).';
  }

  @override
  String get notifTripRequestTitle => 'కొత్త రవాణా అభ్యర్థన';

  @override
  String notifTripRequestBody(
    String name,
    String qty,
    String mandi,
    String date,
  ) {
    return '$name $dateన $mandiకి $qty క్వింటాళ్లు పంపాలనుకుంటున్నారు.';
  }

  @override
  String get notifAcceptedTitle => 'అభ్యర్థన అంగీకరించారు';

  @override
  String notifAcceptedBody(
    String owner,
    String qty,
    String mandi,
    String date,
  ) {
    return '$owner $dateన $mandiకి మీ $qty క్వింటాళ్లు తీసుకెళ్తారు.';
  }

  @override
  String get notifRejectedTitle => 'అభ్యర్థన తిరస్కరించారు';

  @override
  String notifRejectedBody(String owner, String mandi, String date) {
    return '$dateన $mandiకి మీ సరుకును $owner తీసుకెళ్లలేరు.';
  }

  @override
  String get notifCancelledTitle => 'ట్రిప్ రద్దు';

  @override
  String notifCancelledBody(String owner, String mandi, String date) {
    return '$dateన $mandiకి $owner ట్రిప్ రద్దు చేశారు.';
  }

  @override
  String get notifAFarmer => 'ఒక రైతు';

  @override
  String get notifTripOwner => 'ట్రిప్ యజమాని';

  @override
  String get notifUpdate => 'కొత్త సమాచారం';

  @override
  String chartGrade(String grade) {
    return 'గ్రేడ్: $grade';
  }

  @override
  String get chartGradeMixed =>
      'గ్రేడ్: FAQ ఉన్న రోజు FAQ, లేకపోతే గ్రేడ్‌ల మధ్యస్థ ధర';

  @override
  String get statusTitle => 'ప్రస్తుత పరిస్థితి';

  @override
  String get crowdLow => 'తక్కువ రద్దీ';

  @override
  String get crowdMedium => 'మోస్తరు రద్దీ';

  @override
  String get crowdHigh => 'ఎక్కువ రద్దీ';

  @override
  String get crowdVeryHigh => 'చాలా ఎక్కువ రద్దీ';

  @override
  String get crowdChoiceLow => 'తక్కువ';

  @override
  String get crowdChoiceMedium => 'మోస్తరు';

  @override
  String get crowdChoiceHigh => 'ఎక్కువ';

  @override
  String get crowdChoiceVeryHigh => 'చాలా ఎక్కువ';

  @override
  String get badgeLow => 'రద్దీ లేదు';

  @override
  String get badgeMedium => 'కొంత రద్దీ';

  @override
  String get badgeHigh => 'రద్దీ';

  @override
  String get badgeVeryHigh => 'చాలా రద్దీ';

  @override
  String waitHM(int h, int m) {
    return '$h గం $m ని';
  }

  @override
  String waitH(int h) {
    return '$h గం';
  }

  @override
  String waitM(int m) {
    return '$m ని';
  }

  @override
  String get agoJustNow => 'ఇప్పుడే';

  @override
  String agoText(String time) {
    return '$time క్రితం';
  }

  @override
  String statusWait(String wait) {
    return 'దించడానికి సుమారు $wait వేచి ఉండాలి';
  }

  @override
  String statusVehicles(int n) {
    return '~$n వాహనాలు వేచి ఉన్నాయి';
  }

  @override
  String statusBuyers(int n) {
    return 'కొనుగోలుదారులు: $n';
  }

  @override
  String get statusOpen => 'మార్కెట్ తెరిచి ఉంది';

  @override
  String get statusClosed => 'మార్కెట్ మూసి ఉంది';

  @override
  String statusBasedOn(int count, String ago) {
    return '$count నివేదికల ఆధారంగా · తాజాది $ago';
  }

  @override
  String get statusNoReports => 'గత 4 గంటల్లో నివేదికలు లేవు';

  @override
  String get statusNoReportsHint =>
      'మీరు ఈ మండీలో ఉన్నారా? ఇక్కడ ఎలా ఉందో ఇతరులకు చెప్పండి.';

  @override
  String get statusFromFarmers =>
      'మండీలోని రైతులు చెప్పినది. సరిగ్గా ఉండకపోవచ్చు.';

  @override
  String statusOfflineAt(String time) {
    return 'చివరిగా $timeకి లోడ్ అయింది (ఆఫ్‌లైన్)';
  }

  @override
  String get statusLoadFailed => 'ప్రస్తుత పరిస్థితి లోడ్ కాలేదు.';

  @override
  String get reportNowButton => 'ఇప్పుడు ఎలా ఉందో చెప్పండి';

  @override
  String get reportFormTitle => 'ఇప్పుడు ఎలా ఉంది?';

  @override
  String get reportCrowdQ => 'రద్దీ ఎంత ఉంది?';

  @override
  String get reportWaitQ => 'దించడానికి వేచి ఉండే సమయం';

  @override
  String get reportVehiclesQ => 'వేచి ఉన్న వాహనాలు';

  @override
  String get reportBuyersQ => 'ఇప్పుడు కొంటున్న వ్యాపారులు';

  @override
  String get reportOpenQ => 'మార్కెట్ తెరిచి ఉందా?';

  @override
  String get reportOpenYes => 'తెరిచి ఉంది';

  @override
  String get reportOpenNo => 'మూసి ఉంది';

  @override
  String get notSure => 'తెలియదు';

  @override
  String get reportNoteLabel => 'చిన్న మాట (ఐచ్ఛికం)';

  @override
  String get reportNoteHint => 'ఉదా: గేట్ 2 దగ్గర త్వరగా అవుతోంది';

  @override
  String get reportSend => 'నివేదిక పంపండి';

  @override
  String get reportNeedCrowd => 'రద్దీ ఎంత ఉందో ఎంచుకోండి.';

  @override
  String get reportNoteTooLong => 'చిన్న మాట 140 అక్షరాల లోపు ఉండాలి.';

  @override
  String get reportCheckingLocation => 'మీరు మండీలో ఉన్నారో చూస్తున్నాం…';

  @override
  String get reportSent => 'ధన్యవాదాలు! మీ నివేదిక అందరికీ కనిపిస్తుంది.';

  @override
  String get reportPrivacy =>
      'ఇతరులకు విలువలు, సమయం మాత్రమే కనిపిస్తాయి — మీ పేరు లేదా లొకేషన్ కాదు.';

  @override
  String get reportOnlyAtMandi =>
      'మీరు మండీలో (2 కి.మీ. లోపల) ఉన్నప్పుడే నివేదిక పంపగలరు.';

  @override
  String errTooFar(String km) {
    return 'మీరు సుమారు $km కి.మీ. దూరంలో ఉన్నారు. మీరు మండీలో (2 కి.మీ. లోపల) ఉన్నప్పుడే నివేదిక పంపగలరు.';
  }

  @override
  String errTooSoon(int min) {
    return 'మీరు ఇక్కడ కొద్దిసేపటి క్రితమే నివేదిక పంపారు. $min నిమిషాల తర్వాత మళ్లీ పంపవచ్చు.';
  }

  @override
  String get errDailyLimit =>
      'ఈరోజు మీరు 10 నివేదికలు పంపారు, అదే గరిష్ఠం. రేపు మళ్లీ ప్రయత్నించండి.';

  @override
  String get errMandiUnverified =>
      'ఈ మండీ లొకేషన్ ఇంకా నిర్ధారణ కాలేదు, అందుకే ఇక్కడ నివేదికలు పంపలేరు.';

  @override
  String get errLocationDenied =>
      'మీరు మండీలో ఉన్నారో చూడటానికి లొకేషన్ అనుమతి ఇవ్వండి.';

  @override
  String get errLocationOff => 'లొకేషన్ (GPS) ఆన్ చేసి మళ్లీ ప్రయత్నించండి.';

  @override
  String get errLocationFailed =>
      'మీ లొకేషన్ దొరకలేదు. బయటకు వచ్చి మళ్లీ ప్రయత్నించండి.';

  @override
  String get errOfflineReport =>
      'మీరు ఆఫ్‌లైన్‌లో ఉన్నారు. నివేదికను తర్వాత పంపడానికి దాచలేం — అప్పటికి అది పాతబడుతుంది. ఇంటర్నెట్ ఉన్నప్పుడు పంపండి.';

  @override
  String get errOfflinePost =>
      'మీరు ఆఫ్‌లైన్‌లో ఉన్నారు. సూచనలు, ఓట్లు ఇంటర్నెట్ ఉన్నప్పుడే పంపగలరు.';

  @override
  String get errBadWords =>
      'దయచేసి మర్యాదగా రాయండి — కొన్ని పదాలు అనుమతించబడవు.';

  @override
  String get errPostLimit => 'రోజుకు 3 సూచనలు మాత్రమే రాయగలరు.';

  @override
  String get errOwnReport => 'మీ సొంత నివేదికకు ఓటు వేయలేరు.';

  @override
  String get errOwnPost => 'మీ సొంత సూచనను ఫిర్యాదు చేయలేరు.';

  @override
  String get errReportExpired => 'ఈ నివేదిక పాతది, ఓటు వేయలేరు.';

  @override
  String get errRemoved => 'ఇది తీసివేయబడింది.';

  @override
  String recentReportsTitle(int count) {
    return 'ఇటీవలి నివేదికలు ($count)';
  }

  @override
  String reportWaitShort(String wait) {
    return '$wait నిరీక్షణ';
  }

  @override
  String reportVehiclesShort(int n) {
    return '$n వాహనాలు';
  }

  @override
  String reportBuyersShort(int n) {
    return '$n వ్యాపారులు';
  }

  @override
  String get stillRight => 'ఇంకా ఇలాగే ఉందా?';

  @override
  String get voteYes => 'అవును, ఇలాగే ఉంది';

  @override
  String get voteNo => 'లేదు, మారింది';

  @override
  String get voteNearOnly =>
      'మీరు మండీలో (2 కి.మీ. లోపల) ఉన్నప్పుడు \"ఇంకా ఇలాగే ఉందా?\"కి జవాబు ఇవ్వగలరు.';

  @override
  String get voteNeedLocation =>
      '\"ఇంకా ఇలాగే ఉందా?\"కి జవాబు ఇవ్వడానికి లొకేషన్ ఆన్ చేయండి.';

  @override
  String get voteCheckLocation => 'నా లొకేషన్ చూడండి';

  @override
  String get ownReportTag => 'మీ నివేదిక';

  @override
  String get voteThanks =>
      'ధన్యవాదాలు! ఇది ఇతరులకు నివేదికలను నమ్మడానికి సహాయపడుతుంది.';

  @override
  String get postsTitle => 'రైతుల సూచనలు';

  @override
  String get postsEmpty =>
      'ఇంకా సూచనలు లేవు. ఈ మండీ గురించి ఉపయోగపడేది చెప్పండి.';

  @override
  String get writeTip => 'సూచన రాయండి';

  @override
  String get tipLabel => 'మీ సూచన';

  @override
  String get tipHint => 'ఉదా: వ్యాపారులు మధ్యాహ్నం 2కి వెళ్లిపోతారు';

  @override
  String get tipTooShort => 'కనీసం 5 అక్షరాలు రాయండి.';

  @override
  String get tipCropLabel => 'పంట (ఐచ్ఛికం)';

  @override
  String get tipAnyCrop => 'ఏ పంట అయినా';

  @override
  String get tipPost => 'పోస్ట్ చేయండి';

  @override
  String get tipPosted => 'సూచన పోస్ట్ అయింది. ధన్యవాదాలు!';

  @override
  String get tipRules =>
      'మర్యాదగా రాయండి. రోజుకు 3 సూచనలు. 3 మంది రైతులు ఫిర్యాదు చేసిన సూచనలు దాచబడతాయి.';

  @override
  String get tipMenu => 'మరిన్ని ఎంపికలు';

  @override
  String get flagTip => 'ఈ సూచనపై ఫిర్యాదు';

  @override
  String get flagWhy => 'ఇందులో తప్పు ఏమిటి?';

  @override
  String get flagWrongInfo => 'తప్పు సమాచారం';

  @override
  String get flagAbusive => 'దూషణ';

  @override
  String get flagSpam => 'అనవసర ప్రచారం';

  @override
  String get flagOther => 'ఇతరం';

  @override
  String get flagDone =>
      'ధన్యవాదాలు. 3 మంది రైతులు ఫిర్యాదు చేసిన సూచనలు దాచబడతాయి.';

  @override
  String get flagHidden => 'ధన్యవాదాలు. ఈ సూచన ఇప్పుడు దాచబడింది.';

  @override
  String get flaggedByYou => 'మీరు దీనిపై ఫిర్యాదు చేశారు';

  @override
  String get yourTip => 'మీ సూచన';

  @override
  String get deleteTip => 'నా సూచన తొలగించండి';

  @override
  String get deleteTipConfirm => 'ఈ సూచన తొలగించాలా?';

  @override
  String get tipDeleted => 'సూచన తొలగించబడింది.';

  @override
  String statusBadge(String word, String wait, String ago) {
    return '$word · ~$wait నిరీక్షణ · $ago';
  }

  @override
  String statusBadgeNoWait(String word, String ago) {
    return '$word · $ago';
  }

  @override
  String notifMandiBusyTitle(String mandi) {
    return '$mandi మండీలో రద్దీ';
  }

  @override
  String notifMandiBusyBody(String wait, String vehicles, String date) {
    return 'ఇప్పుడు దించడానికి సుమారు $wait వేచి ఉండాలి$vehicles. మీ ట్రిప్ $dateన. రైతుల నివేదికల ఆధారంగా.';
  }

  @override
  String notifVehiclesPart(int n) {
    return ' (~$n వాహనాలు)';
  }

  @override
  String get prefMandiBusy => 'నా ట్రిప్ రోజున మండీ రద్దీ';

  @override
  String get prefMandiBusyDesc =>
      'ఈరోజు లేదా రేపు మీ ట్రిప్ ఉన్న మండీలో దించడానికి ఎక్కువ సమయం (2 గంటలు లేదా ఎక్కువ) పడుతుందని రైతులు చెప్పినప్పుడు.';

  @override
  String get channelMandiStatus => 'మండీ రద్దీ';

  @override
  String get channelMandiStatusDesc => 'మీ ట్రిప్ మండీలో ఎక్కువ నిరీక్షణ';

  @override
  String get tripMandiStatusTitle => 'ఇప్పుడు మండీలో';

  @override
  String get vaTitle => 'మాట్లాడి అడగండి';

  @override
  String get vaListening => 'వింటున్నాను… ఇప్పుడు మాట్లాడండి';

  @override
  String get vaTapMic => 'మైక్ నొక్కి మీ ప్రశ్న అడగండి';

  @override
  String get vaExample =>
      'ఉదాహరణ: \"50 క్వింటాళ్ళ మిర్చి ఎక్కడ అమ్మితే ఎక్కువ లాభం?\"';

  @override
  String get vaTypeInstead => 'టైప్ చేయండి';

  @override
  String get vaTypeHint => 'మీ ప్రశ్న టైప్ చేయండి';

  @override
  String get vaSend => 'అడుగు';

  @override
  String get vaHeard => 'మీరు అన్నది';

  @override
  String get vaUnderstood => 'అర్థమైంది';

  @override
  String get vaEditHint => 'మార్చడానికి చిప్ నొక్కండి';

  @override
  String get vaThinking => 'ఆలోచిస్తున్నాను…';

  @override
  String get vaOpenDetails => 'వివరాలు చూడండి';

  @override
  String get vaStop => 'ఆపు';

  @override
  String get vaReplay => 'మళ్ళీ వినండి';

  @override
  String get vaAskAgainButton => 'మళ్ళీ అడగండి';

  @override
  String get vaSpeechLanguage => 'మాట్లాడే భాష';

  @override
  String vaChipQty(String qty) {
    return '$qty క్వింటాళ్ళు';
  }

  @override
  String vaChipOffer(String price) {
    return 'ఆఫర్ $price';
  }

  @override
  String vaChipDays(int days) {
    return '$days రోజులు';
  }

  @override
  String get vaEditQuantity => 'పరిమాణం (క్వింటాళ్ళు)';

  @override
  String get vaEditOffer => 'వ్యాపారి ఆఫర్ (క్వింటాల్‌కు ₹)';

  @override
  String get vaEditMandi => 'మండి పేరు';

  @override
  String get vaOk => 'సరే';

  @override
  String get vaCancel => 'రద్దు';

  @override
  String get vaIntentWhere => 'ఎక్కడ అమ్మాలి';

  @override
  String get vaIntentPrice => 'ధర';

  @override
  String get vaIntentOffer => 'ఆఫర్ చెక్';

  @override
  String get vaIntentWait => 'అమ్మాలా ఆగాలా';

  @override
  String get vaIntentDues => 'నా బాకీలు';

  @override
  String get vaIntentOpen => 'స్క్రీన్ తెరువు';

  @override
  String get vaIntentHelp => 'సహాయం';

  @override
  String get vaIntentUnknown => 'అర్థం కాలేదు';

  @override
  String get vaAskCrop => 'ఏ పంట?';

  @override
  String get vaAskQuantity => 'ఎన్ని క్వింటాళ్ళు?';

  @override
  String get vaAskOffer => 'వ్యాపారి క్వింటాల్‌కు ఎంత ఇస్తున్నారు?';

  @override
  String get vaAskAgain => 'క్షమించండి, అర్థం కాలేదు. దయచేసి మళ్ళీ చెప్పండి.';

  @override
  String get vaGiveUp => 'అన్ని వివరాలు అందలేదు. స్క్రీన్ తెరిచి నింపండి.';

  @override
  String vaWhere(
    String qty,
    String crop,
    String variety,
    String mandi,
    String net,
    String more,
    String nearest,
  ) {
    return '$qty క్వింటాళ్ళ $crop ($variety రకం) $mandi మార్కెట్‌లో అమ్మితే ఎక్కువ లాభం. ఖర్చులు పోను సుమారు $net చేతికి వస్తాయి. దగ్గరలోని $nearest మార్కెట్ కంటే $more ఎక్కువ.';
  }

  @override
  String vaWhereNearest(
    String qty,
    String crop,
    String variety,
    String mandi,
    String net,
  ) {
    return '$qty క్వింటాళ్ళ $crop ($variety రకం) మీ దగ్గరలోని $mandi మార్కెట్‌లో అమ్మడమే మంచిది. ఖర్చులు పోను సుమారు $net చేతికి వస్తాయి.';
  }

  @override
  String vaWhereNone(String crop) {
    return 'మీరు ఎంచుకున్న దూరంలో $cropకి ఈ మధ్య ధరలు లేవు.';
  }

  @override
  String get vaNeedLocation =>
      'మార్కెట్లను పోల్చడానికి మీ ఊరు తెలియాలి. సెట్టింగ్స్‌లో మీ ఊరు పెట్టండి.';

  @override
  String get vaNoTransport =>
      'మీ రవాణా ఎంపిక పూర్తి కాలేదు. Compare తెరిచి సెట్ చేయండి.';

  @override
  String vaPrice(
    String crop,
    String variety,
    String mandi,
    String price,
    String when,
  ) {
    return '$mandi మార్కెట్‌లో $crop ($variety రకం) $when ధర క్వింటాలుకు $price.';
  }

  @override
  String get vaNearestNote => '(ఈ మధ్య ధర ఉన్న దగ్గరి మార్కెట్)';

  @override
  String vaMandiNotFound(String name) {
    return '\"$name\" అనే మార్కెట్ దొరకలేదు.';
  }

  @override
  String vaNoPrice(String crop, String mandi) {
    return '$mandi మార్కెట్‌లో $cropకి ఈ మధ్య ధర లేదు.';
  }

  @override
  String vaNoPriceNear(String crop) {
    return 'మీ దగ్గరలో $cropకి ఈ మధ్య ధర లేదు.';
  }

  @override
  String get vaWhenToday => 'ఈ రోజు';

  @override
  String get vaWhenYesterday => 'నిన్నటి';

  @override
  String vaOffer(
    String offer,
    String mandi,
    String verdict,
    String modal,
    String when,
  ) {
    return '$mandi మార్కెట్‌లో వ్యాపారి ఇస్తున్న $offer ధర $verdict. అక్కడ $when ధర క్వింటాలుకు $modal.';
  }

  @override
  String vaOfferLess(String diff) {
    return 'అంటే క్వింటాలుకు $diff తక్కువ.';
  }

  @override
  String vaOfferMore(String diff) {
    return 'అంటే క్వింటాలుకు $diff ఎక్కువ.';
  }

  @override
  String vaOfferTotalLess(String qty, String total) {
    return '$qty క్వింటాళ్ళకు మొత్తం $total తక్కువ వస్తుంది.';
  }

  @override
  String vaOfferTotalMore(String qty, String total) {
    return '$qty క్వింటాళ్ళకు మొత్తం $total ఎక్కువ వస్తుంది.';
  }

  @override
  String vaOfferNoRef(String crop, String mandi) {
    return '$mandi మార్కెట్‌లో $cropకి ఈ మధ్య ధర లేదు, కాబట్టి ఆఫర్‌ను పోల్చలేను.';
  }

  @override
  String vaWait(String crop, String mandi, String headline) {
    return '$mandi మార్కెట్‌లో $crop: $headline';
  }

  @override
  String vaDues(String total, int count, int overdue) {
    String _temp0 = intl.Intl.pluralLogic(
      overdue,
      locale: localeName,
      other: 'వాటిలో $overdue గడువు దాటాయి.',
      one: 'వాటిలో ఒకటి గడువు దాటింది.',
      zero: 'గడువు దాటినవి ఏమీ లేవు.',
    );
    return 'ఈ సీజన్‌లో మీకు ఇంకా $total రావాలి ($count అమ్మకాలు). $_temp0';
  }

  @override
  String get vaDuesNone => 'ఈ సీజన్‌లో మీకు రావాల్సిన బాకీలు ఏమీ లేవు.';

  @override
  String get vaHelp =>
      'మీరు అడగవచ్చు: ఎక్కడ అమ్మాలి (\"50 క్వింటాళ్ళ మిర్చి ఎక్కడ అమ్మితే లాభం?\"), మండిలో ధర, వ్యాపారి ఆఫర్ సరైనదా, ఇప్పుడు అమ్మాలా ఆగాలా, మీ బాకీలు.';

  @override
  String vaOpening(String screen) {
    return '$screen తెరుస్తున్నాను.';
  }

  @override
  String get vaDisclaimerEstimate =>
      'ఇది అంచనా మాత్రమే. అమ్మే ముందు మార్కెట్‌లో ఒకసారి చూసుకోండి.';

  @override
  String get vaOfflineData => 'ఆఫ్‌లైన్: సేవ్ చేసిన డేటా వాడుతున్నాం.';

  @override
  String get vaOfflineSpeech =>
      'ఆఫ్‌లైన్‌లో మాట్లాడి అడగడం పనిచేయకపోవచ్చు. ప్రశ్న టైప్ చేయండి.';

  @override
  String get vaMicExplain =>
      'మీరు అడిగేటప్పుడు మాత్రమే మైక్ వాడతాం. మీరు చెప్పిన మాటలు టెక్స్ట్‌గా మాత్రమే ప్రశ్న అర్థం చేసుకోవడానికి పంపుతాం.';

  @override
  String get vaAllowMic => 'మైక్ అనుమతించు';

  @override
  String get vaMicDenied =>
      'మైక్రోఫోన్ అనుమతి లేదు. టైప్ చేయవచ్చు, లేదా ఫోన్ సెట్టింగ్స్‌లో మైక్ అనుమతించండి.';

  @override
  String get vaSttUnavailable =>
      'ఈ ఫోన్‌లో మాట గుర్తింపు అందుబాటులో లేదు. దయచేసి టైప్ చేయండి.';

  @override
  String get vaNoSpeech =>
      'ఏమీ వినిపించలేదు. మళ్ళీ మైక్ నొక్కండి, లేదా టైప్ చేయండి.';

  @override
  String get vaTtsMissing =>
      'ఈ ఫోన్‌లో తెలుగు వాయిస్ లేదు, అందుకే జవాబు రాసి చూపిస్తున్నాం. వినడానికి Google Speech Services లో తెలుగు జోడించండి.';

  @override
  String get vaError => 'ఏదో పొరపాటు జరిగింది. మళ్ళీ ప్రయత్నించండి.';

  @override
  String get vaAnswerIn => 'జవాబు భాష';

  @override
  String get vaAnswerAuto => 'మీరు అడిగిన భాషలోనే';

  @override
  String get vaTtsOpenSettings => 'తెలుగు వాయిస్ జోడించండి';

  @override
  String vaWaitGainPerQ(Object mandi, Object crop, Object amount, int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days రోజులు',
      one: 'రేపటి వరకు',
    );
    return '$mandi మార్కెట్‌లో $crop: $_temp0 ఆగితే క్వింటాలుకు సుమారు $amount ఎక్కువ రావచ్చు (ఖచ్చితం కాదు).';
  }

  @override
  String vaWaitGainTotal(
    Object mandi,
    Object crop,
    Object amount,
    Object qty,
    int days,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days రోజులు',
      one: 'రేపటి వరకు',
    );
    return '$mandi మార్కెట్‌లో $crop: $_temp0 ఆగితే $qty క్వింటాళ్ళకు నిల్వ ఖర్చులు పోను సుమారు $amount ఎక్కువ రావచ్చు (ఖచ్చితం కాదు).';
  }

  @override
  String get vaWhenDayBefore => 'మొన్నటి';

  @override
  String vaWhenOnDate(int day, String date) {
    return '$dayవ తేదీ';
  }

  @override
  String vaWaitRange(Object mandi, Object crop) {
    return '$mandi మార్కెట్‌లో $crop: ధర పెరుగుతుందా తగ్గుతుందా స్పష్టంగా చెప్పలేం.';
  }

  @override
  String vaWaitRangeAsked(int days) {
    return '$days రోజులకు ధర పెరుగుతుందా తగ్గుతుందా స్పష్టంగా చెప్పలేం.';
  }

  @override
  String get welcomeSkip => 'దాటవేయి';

  @override
  String get welcomeNext => 'తర్వాత';

  @override
  String welcomePage(int n, int total) {
    return '$totalలో $nవ పేజీ';
  }

  @override
  String get welcome1Title => 'ఎక్కువ డబ్బు వచ్చే చోట అమ్మండి';

  @override
  String get welcome1Body =>
      'రవాణా, కమీషన్, ఇతర ఖర్చులు పోను మీ చేతికి ఎంత వస్తుందో చూసి మండీమిత్ర దగ్గరలోని మండీలను పోలుస్తుంది.';

  @override
  String get welcome2Title => 'ధరలు, అంచనాలు, హెచ్చరికలు';

  @override
  String get welcome2Body =>
      'రోజువారీ మండీ ధరలు, జాగ్రత్తగా చేసిన ధర అంచనాలు, వ్యాపారి ఆఫర్ న్యాయమా కాదా చూడటం, ఇతర రైతులతో కలిసి లారీ, మీరు కోరిన ధర వచ్చినప్పుడు హెచ్చరికలు. తెలుగులో గానీ ఇంగ్లీషులో గానీ మాటతో అడగండి.';

  @override
  String get welcome3Title => 'మీ భాష ఎంచుకోండి';

  @override
  String get welcomePermsTitle =>
      'అవసరమైన సౌకర్యం వాడినప్పుడే అనుమతి అడుగుతాం:';

  @override
  String get welcomePermLocation =>
      'లొకేషన్: మండీలకు రోడ్డు దూరం లెక్కించడానికి';

  @override
  String get welcomePermNotif =>
      'నోటిఫికేషన్లు: మీరు పెట్టిన ధర, చెల్లింపు హెచ్చరికల కోసం';

  @override
  String get welcomePermMic => 'మైక్రోఫోన్: మాటతో ప్రశ్నలు అడగడానికి';

  @override
  String get permLocationTitle => 'మీ లొకేషన్ వాడాలా?';

  @override
  String get permLocationBody =>
      'మండీలకు దూరం లెక్కించడానికి మాత్రమే మండీమిత్ర మీ లొకేషన్ వాడుతుంది. ఇతర రైతులకు ఎప్పుడూ కనిపించదు.';

  @override
  String get permNotifTitle => 'నోటిఫికేషన్లు అనుమతించాలా?';

  @override
  String get permNotifBody =>
      'మీరు పెట్టిన హెచ్చరికలే పంపుతాం: ధరలు, రావాల్సిన చెల్లింపులు, పూలింగ్ అభ్యర్థనలు. సెట్టింగ్స్‌లో ఎప్పుడైనా ఆపవచ్చు.';

  @override
  String get permContinue => 'కొనసాగించు';

  @override
  String get permNotNow => 'ఇప్పుడు కాదు';

  @override
  String get aboutTitle => 'యాప్ గురించి & గోప్యత';

  @override
  String get aboutIntro =>
      'ఆంధ్రప్రదేశ్, తెలంగాణ రైతులు ఎండు మిర్చి, పత్తి, వరి, వేరుశెనగ, టమాటా, ఉల్లిపాయ ఎక్కడ, ఎప్పుడు అమ్మాలో నిర్ణయించుకోవడానికి మండీమిత్ర సహాయపడుతుంది.';

  @override
  String get aboutStoredTitle => 'మేము ఏమి దాచుకుంటాం, ఎందుకు';

  @override
  String get aboutStoredBody =>
      '• Google సైన్-ఇన్: మిమ్మల్ని సైన్ ఇన్ చేయడానికి మీ Google ఖాతా ఈమెయిల్, పేరు.\n• ప్రొఫైల్ (పేరు, ఊరు, జిల్లా, పంటలు, భాష, ఖర్చులు): మీ ఊరి నుండి మండీలను పోల్చడానికి.\n• నా అమ్మకాలు: మీ అమ్మకాలు, రావాల్సిన చెల్లింపుల మీ సొంత లెక్క.\n• పూలింగ్ ట్రిప్పులు, అభ్యర్థనలు, ట్రిప్ కోసం మీరు ఇచ్చిన ఫోన్ నంబర్: ఆ ట్రిప్‌లోని రైతులకు మాత్రమే కనిపిస్తాయి.\n• హెచ్చరిక నియమాలు, నోటిఫికేషన్లు: మీరు పెట్టిన హెచ్చరికలు పంపడానికి.\n• డివైస్ టోకెన్: ఈ ఫోన్‌కు నోటిఫికేషన్లు అందించడానికి.\n• మండీ స్థితి రిపోర్టులు, పోస్టులు: మీ పేరు లేకుండా ఇతరులకు కనిపిస్తాయి.';

  @override
  String get aboutSharedTitle => 'మేము ఏమి పంచుకుంటాం';

  @override
  String get aboutSharedBody =>
      '• మీ డేటాను ఎప్పుడూ అమ్మము, ప్రకటనలు చూపించము.\n• మండీ రిపోర్టులు, పోస్టులు పేరు లేకుండా ఉంటాయి.\n• మాటతో అడిగే ప్రశ్నలు: ప్రశ్న అర్థం చేసుకోవడానికి మీ ప్రశ్న రాత మాత్రమే Google Gemini కి వెళ్తుంది. ఆడియో, మీ పేరు, ఫోన్ నంబర్, లొకేషన్ ఎప్పుడూ వెళ్లవు. జవాబుల్లోని ధరలు, మొత్తాలు మండీమిత్ర సొంత డేటా నుండే వస్తాయి.\n• రోడ్డు దూరాలు: మండీ, ఊరి కోఆర్డినేట్లు OpenRouteService కి వెళ్తాయి.\n• మాటను అక్షరాలుగా మార్చేది మీ ఫోన్‌లోని మాట గుర్తింపు (Android / Google). మండీమిత్ర ఆడియోను రికార్డ్ చేయదు, దాచదు.';

  @override
  String get aboutSourcesTitle => 'డేటా మూలాలు';

  @override
  String get aboutSourcesBody =>
      '• మండీ ధరలు: Agmarknet, data.gov.in ద్వారా (Open Government Data License – India).\n• మ్యాప్ డేటా: © OpenStreetMap contributors.\n• రోడ్డు దూరాలు: OpenRouteService / HeiGIT.\n• మాట అర్థం చేసుకోవడం: Google Gemini.';

  @override
  String get aboutEstimates =>
      'ఇవి అంచనాలు మాత్రమే: ధరలు, ఖర్చులు, చేతికి వచ్చే మొత్తం, ధర అంచనాలు మీ నిర్ణయానికి సహాయం మాత్రమే. అమ్మే ముందు మండీలో ఒకసారి చూసుకోండి.';

  @override
  String aboutVersion(String version) {
    return 'వెర్షన్ $version';
  }

  @override
  String get aboutLicences => 'ఓపెన్-సోర్స్ లైసెన్సులు';

  @override
  String get deleteAccount => 'నా ఖాతా తొలగించు';

  @override
  String get deleteAccountTitle => 'మీ ఖాతా తొలగించాలా?';

  @override
  String get deleteAccountBody =>
      'మీ ప్రొఫైల్, అమ్మకాలు, ట్రిప్పులు, అభ్యర్థనలు, ఫోన్ నంబర్లు, హెచ్చరిక నియమాలు, నోటిఫికేషన్లు, మండీ రిపోర్టులు, పోస్టులు శాశ్వతంగా తొలగిపోతాయి. మీ తెరిచి ఉన్న ట్రిప్పులు రద్దవుతాయి, వాటిలోని రైతులకు తెలియజేస్తాం. దీన్ని మళ్ళీ వెనక్కి తేలేం.';

  @override
  String get deleteAccountConfirm => 'శాశ్వతంగా తొలగించు';

  @override
  String get deleteAccountOffline => 'ఖాతా తొలగించడానికి ఇంటర్నెట్ కావాలి.';

  @override
  String get deleteAccountDone => 'మీ ఖాతా తొలగించబడింది.';

  @override
  String get a11yDecrease => 'తగ్గించు';

  @override
  String get a11yIncrease => 'పెంచు';
}
