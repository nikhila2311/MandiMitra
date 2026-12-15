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

  @override
  String get poolTitle => 'Truck pooling';

  @override
  String get poolPostTrip => 'I have a vehicle / I\'m going — post a trip';

  @override
  String get poolFindTrip => 'Find a shared trip';

  @override
  String get poolMyTrips => 'My trips';

  @override
  String get poolMyRequests => 'My requests';

  @override
  String get poolNoTrips => 'You have not posted any trips yet.';

  @override
  String get poolNoRequests => 'You have not asked to join any trip yet.';

  @override
  String poolPendingCount(int n) {
    return '$n waiting';
  }

  @override
  String get tripStatusOpen => 'Open';

  @override
  String get tripStatusFull => 'Full';

  @override
  String get tripStatusCompleted => 'Completed';

  @override
  String get tripStatusCancelled => 'Cancelled';

  @override
  String get reqStatusPending => 'Waiting';

  @override
  String get reqStatusAccepted => 'Accepted';

  @override
  String get reqStatusRejected => 'Not accepted';

  @override
  String get reqStatusCancelled => 'Cancelled';

  @override
  String get postTripTitle => 'Post a trip';

  @override
  String get fieldCrop => 'Crop';

  @override
  String get fieldMyQuantity => 'My quantity (quintals)';

  @override
  String get fieldMandi => 'Destination mandi';

  @override
  String get chooseMandi => 'Choose mandi';

  @override
  String get searchMandi => 'Search mandi or district';

  @override
  String get noMandis => 'No mandis found.';

  @override
  String get fieldDate => 'Travel date';

  @override
  String get fieldWindow => 'Time window';

  @override
  String get windowFrom => 'From';

  @override
  String get windowTo => 'To';

  @override
  String get fieldPickupVillage => 'Pickup village';

  @override
  String get fieldVehicleType => 'Vehicle';

  @override
  String get vehTractor => 'Tractor';

  @override
  String get vehAuto => 'Auto';

  @override
  String get vehMiniTruck => 'Mini truck';

  @override
  String get vehLorry => 'Lorry';

  @override
  String get vehOther => 'Other';

  @override
  String get fieldCapacity => 'Vehicle capacity (quintals)';

  @override
  String get fieldCost => 'Vehicle cost (₹) — leave empty if not hired yet';

  @override
  String get fieldPhone => 'Contact phone';

  @override
  String get phoneHint => 'Shown only to people on a confirmed trip with you';

  @override
  String get fieldNotes => 'Notes (optional)';

  @override
  String get postTripButton => 'Post trip';

  @override
  String get tripPosted => 'Trip posted';

  @override
  String get errQuantity => 'Enter a quantity more than 0';

  @override
  String get errCapacity => 'Enter the vehicle capacity';

  @override
  String get errCapacityBelow => 'Capacity must be at least your own quantity';

  @override
  String get errWindow => 'End time must be after start time';

  @override
  String get errCost => 'Enter cost in whole rupees, or leave empty';

  @override
  String get errPhone => 'Enter a 10-digit mobile number';

  @override
  String get errMandi => 'Please choose a mandi';

  @override
  String findRadius(int km) {
    return 'Pickup within $km km';
  }

  @override
  String get findSearch => 'Search';

  @override
  String get findNoResults =>
      'No matching trips yet. Try another date, a wider distance, or post your own trip.';

  @override
  String get findNeedLocation =>
      'Add your location in your profile to see trips near you.';

  @override
  String spaceLeft(String q) {
    return '$q q space left';
  }

  @override
  String yourShare(String amount) {
    return 'Your share about ₹$amount';
  }

  @override
  String get costNotFixed => 'Vehicle cost not fixed yet';

  @override
  String distanceKm(String km) {
    return '$km km';
  }

  @override
  String quintals(String q) {
    return '$q q';
  }

  @override
  String get tripTitle => 'Trip';

  @override
  String tripPostedBy(String name) {
    return 'Posted by $name';
  }

  @override
  String get membersTitle => 'On this trip';

  @override
  String get colName => 'Name';

  @override
  String get colQuantity => 'Quantity';

  @override
  String get colPickup => 'Pickup';

  @override
  String get colShare => 'Share (₹)';

  @override
  String costSplitTitle(String total) {
    return 'Cost split (total ₹$total)';
  }

  @override
  String get ownerTag => 'owner';

  @override
  String get requestTitle => 'Ask to join';

  @override
  String get requestMessage => 'Message (optional)';

  @override
  String get requestSend => 'Send request';

  @override
  String get requestSent => 'Request sent';

  @override
  String get requestWaiting => 'Your request is waiting for the owner.';

  @override
  String get requestRejected => 'The owner did not accept your request.';

  @override
  String get requestCancel => 'Cancel my request';

  @override
  String get requestCancelledInfo =>
      'You cancelled your request. You can send it again.';

  @override
  String get pendingTitle => 'Requests waiting for you';

  @override
  String get noPending => 'No new requests.';

  @override
  String get accept => 'Accept';

  @override
  String get reject => 'Reject';

  @override
  String get confirmedTitle => 'Confirmed trip';

  @override
  String get confirmedHint => 'Call each other to fix the exact pickup time.';

  @override
  String get call => 'Call';

  @override
  String get phoneHidden =>
      'Phone numbers are shared only after the owner accepts.';

  @override
  String get cancelTrip => 'Cancel trip';

  @override
  String get cancelTripConfirm =>
      'Cancel this trip? Pending requests will be turned down.';

  @override
  String get markCompleted => 'Mark as completed';

  @override
  String get yes => 'Yes';

  @override
  String get no => 'No';

  @override
  String get errOwnTrip => 'This is your own trip.';

  @override
  String get errTripNotOpen => 'This trip is no longer taking requests.';

  @override
  String get errOverCapacity => 'Not enough space left in the vehicle.';

  @override
  String get errNotAllowed => 'You are not allowed to do that.';

  @override
  String get errTripClosed => 'This trip is closed.';

  @override
  String get errNotFound => 'Trip not found.';

  @override
  String get youTag => 'you';

  @override
  String get tripHappenedQ => 'Did this trip happen?';

  @override
  String get pricesTitle => 'Mandi prices';

  @override
  String get allVarieties => 'All varieties';

  @override
  String get sortNearest => 'Nearest';

  @override
  String get sortHighest => 'Highest price';

  @override
  String get freshToday => 'today';

  @override
  String get freshYesterday => 'yesterday';

  @override
  String freshDaysOld(int n) {
    return '$n days old';
  }

  @override
  String priceDate(String date) {
    return 'Price date: $date';
  }

  @override
  String get locationNotVerified => 'location not verified';

  @override
  String varietyCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n varieties',
      one: '1 variety',
    );
    return '$_temp0';
  }

  @override
  String lastUpdatedOffline(String time) {
    return 'Last updated: $time (offline)';
  }

  @override
  String lastUpdatedFailed(String time) {
    return 'Last updated: $time (could not refresh)';
  }

  @override
  String get noPricesNearby =>
      'No prices in the last 14 days for this crop near you. Try \"All varieties\" or another crop.';

  @override
  String get pricesNeedLocation =>
      'Your location is not set, so distances are not shown. Add it in your profile.';

  @override
  String get perQuintal => 'per quintal';

  @override
  String minMaxRange(String range) {
    return 'Min–max $range';
  }

  @override
  String get openInMaps => 'Open in maps';

  @override
  String get latestPricesTitle => 'Latest prices (all crops)';

  @override
  String get noPricesAtMandi => 'No prices at this mandi in the last 14 days.';

  @override
  String get chartTitle => 'Last 30 days';

  @override
  String get chartLegend => 'Line = modal price · shaded band = min–max';

  @override
  String get chartTapHint => 'Tap a point to see that day\'s prices.';

  @override
  String dayPrices(String date, String modal, String range) {
    return '$date: modal $modal · min–max $range';
  }

  @override
  String get varietyLabel => 'Variety';

  @override
  String get todaysPricesTitle => 'Today\'s prices for your crops';

  @override
  String nearestMandi(String mandi) {
    return 'Nearest: $mandi';
  }

  @override
  String bestWithin(int km, String mandi) {
    return 'Best within $km km: $mandi';
  }

  @override
  String noPricesWithin(int km) {
    return 'No prices within $km km in the last 14 days.';
  }

  @override
  String get seeAllMandis => 'See all mandis';

  @override
  String unverifiedSection(int n) {
    return 'Mandis without verified location ($n)';
  }

  @override
  String get radiusAll => 'All AP+TS';

  @override
  String radiusWithin(int km) {
    return '$km km';
  }

  @override
  String get sortLabel => 'Sort';

  @override
  String get distanceLabel => 'Distance';

  @override
  String noPricesInRadius(int km) {
    return 'No prices within $km km in the last 14 days. Try a bigger distance.';
  }

  @override
  String get offlineMode =>
      'You are offline. Showing saved prices — they update when the internet is back.';

  @override
  String get errFirstLoginOffline =>
      'MandiMitra needs an internet connection for the first sign-in. Please turn on mobile data or Wi-Fi.';

  @override
  String get mandiNotCached =>
      'Prices for this mandi aren\'t saved on your phone. Connect to the internet to load them.';

  @override
  String get chartNotCached =>
      'The 30-day chart for this variety isn\'t saved on your phone. Connect to the internet to load it.';

  @override
  String get searchNeedsInternet =>
      'The mandi list isn\'t saved on your phone yet. Connect to the internet once to search mandis.';

  @override
  String get refreshNeedsInternet =>
      'No internet — showing saved prices. Refreshing needs an internet connection.';

  @override
  String chartEmptyFor(String crop, String mandi) {
    return 'No $crop prices at $mandi in the last 30 days.';
  }

  @override
  String get chipNoData => 'no data';

  @override
  String get compareTitle => 'Compare mandis';

  @override
  String get compareQuantityLabel => 'Quantity (quintals)';

  @override
  String get compareQuantityInvalid => 'Enter quintals (more than 0)';

  @override
  String get compareEnterQuantity =>
      'Enter the quantity to see your estimated net at each mandi.';

  @override
  String compareFrom(String place) {
    return 'From: $place';
  }

  @override
  String get compareCurrentLocation => 'current location';

  @override
  String get compareUseProfileLocation => 'Use my village';

  @override
  String get compareNeedLocation =>
      'Your location is not set. Add it in your profile or use your current location.';

  @override
  String get compareGpsFailed => 'Could not get your current location.';

  @override
  String get compareTransport => 'Transport';

  @override
  String get transportFixed => 'I\'ll enter transport cost';

  @override
  String get transportShared => 'I\'ll share a truck';

  @override
  String get transportSharedVehicle => 'Vehicle to share';

  @override
  String get fixedTransportLabel => 'Transport cost (₹, total)';

  @override
  String get fixedTransportInvalid => 'Enter the transport cost in rupees';

  @override
  String get editCosts => 'Edit costs';

  @override
  String get editCostsTitle => 'Selling costs';

  @override
  String get costsPlaceholderNote =>
      'Placeholder values — edit to match your mandi.';

  @override
  String get costCommission => 'Commission (%)';

  @override
  String get costMarketFee => 'Market fee (%)';

  @override
  String get costHamali => 'Hamali / loading (₹ per quintal)';

  @override
  String get costWeighing => 'Weighing (₹ per quintal)';

  @override
  String get costMisc => 'Other charges (₹ per quintal)';

  @override
  String costRatePerKm(String vehicle) {
    return '$vehicle: rate (₹ per km)';
  }

  @override
  String costDefault(String value) {
    return 'Default: $value';
  }

  @override
  String get costsReset => 'Reset to defaults';

  @override
  String get costInvalid => 'Enter a number, 0 or more';

  @override
  String get costPctTooHigh => 'At most 20%';

  @override
  String get estimateNote =>
      'Estimate only. Final amount depends on grade, weighing, deductions and buyer offers.';

  @override
  String bestReturn(String mandi, String amount, String nearest) {
    return 'Best estimated return: $mandi, $amount more than $nearest';
  }

  @override
  String bestIsNearest(String mandi) {
    return 'Best estimated return: $mandi, the nearest mandi';
  }

  @override
  String moreThanNearest(String amount) {
    return '$amount more than nearest';
  }

  @override
  String lessThanNearest(String amount) {
    return '$amount less than nearest';
  }

  @override
  String get sameAsNearest => 'Same as nearest';

  @override
  String get nearestChip => 'Nearest';

  @override
  String extraTravel(String time) {
    return '$time more travel';
  }

  @override
  String durationHoursMinutes(int h, int m) {
    return '$h h $m min';
  }

  @override
  String durationMinutes(int m) {
    return '$m min';
  }

  @override
  String roadDistance(String km) {
    return '$km km';
  }

  @override
  String approxDistance(String km) {
    return '$km km (approx.)';
  }

  @override
  String get netEstimated => 'Estimated net';

  @override
  String netPerQuintal(String amount) {
    return '$amount per quintal';
  }

  @override
  String priceOn(String price, String date) {
    return '$price/q · $date';
  }

  @override
  String priceAgeWarning(int days) {
    return '$days days old';
  }

  @override
  String netRange(String low, String high) {
    return 'Could be $low – $high depending on grade (from min/max price)';
  }

  @override
  String withOwnVehicle(String amount) {
    return 'Hiring the whole vehicle: $amount';
  }

  @override
  String get showBreakdown => 'Show breakdown';

  @override
  String get hideBreakdown => 'Hide breakdown';

  @override
  String bdGross(String qty, String price) {
    return 'Sale value ($qty q × $price)';
  }

  @override
  String bdTransportTrips(int n) {
    return 'Transport ($n trips)';
  }

  @override
  String get bdTransportOneTrip => 'Transport (1 trip)';

  @override
  String get bdTransportShared => 'Transport (your share)';

  @override
  String get bdTransportFixed => 'Transport (your amount)';

  @override
  String get bdHamali => 'Hamali / loading';

  @override
  String get bdWeighing => 'Weighing';

  @override
  String get bdMisc => 'Other charges';

  @override
  String bdCommission(String pct) {
    return 'Commission ($pct%)';
  }

  @override
  String bdMarketFee(String pct) {
    return 'Market fee ($pct%)';
  }

  @override
  String get bdNet => 'Net';

  @override
  String get findSharedTruck => 'Find a shared truck to this mandi';

  @override
  String get noRecentTitle => 'No recent price (not included)';

  @override
  String noRecentLast(String date) {
    return 'last price $date';
  }

  @override
  String get compareDistanceNote =>
      'Road distances from OpenRouteService. \"approx.\" = straight line × 1.3.';

  @override
  String get costRateNote =>
      'Rate is per km from your village to the mandi (one way). The empty return trip is included in the rate.';

  @override
  String travelByVehicle(String time, String vehicle) {
    return 'about $time by $vehicle';
  }

  @override
  String travelByRoad(String time) {
    return 'about $time by road';
  }

  @override
  String durationHours(int h) {
    return '$h h';
  }

  @override
  String get sharedTotalLoad => 'Total load in the vehicle (q)';

  @override
  String sharedTotalLoadDefault(String qty) {
    return 'Default: $qty q (vehicle full)';
  }

  @override
  String loadBelowQuantity(String qty) {
    return 'Must be at least your $qty q';
  }

  @override
  String sharedShareNote(String total) {
    return 'Your share assumes $total q in total. If fewer farmers join, your share is higher.';
  }

  @override
  String get quoteAdd => 'I have a quote for this mandi';

  @override
  String get quoteEdit => 'Change my quote';

  @override
  String quoteTitle(String mandi) {
    return 'Driver\'s quote to $mandi';
  }

  @override
  String get quotePrice => 'Total transport price (₹)';

  @override
  String get quotePriceInvalid => 'Enter the price in rupees';

  @override
  String get quoteSharedHint =>
      'You share this vehicle: your part = price × your q ÷ total load.';

  @override
  String get quoteRemove => 'Remove quote';

  @override
  String quoteUsed(String amount) {
    return 'Your quote: $amount';
  }

  @override
  String quoteUsedShare(String amount, String share) {
    return 'Your quote: $amount, your share $share';
  }

  @override
  String get bdTransportQuote => 'Transport (your quote)';

  @override
  String get bdTransportQuoteShare => 'Transport (your share of your quote)';

  @override
  String get cancel => 'Cancel';

  @override
  String get addSale => 'Add sale';

  @override
  String get allCrops => 'All crops';

  @override
  String get checkOfferButton => 'Check an offer';

  @override
  String get checkOfferHere => 'Check a trader\'s offer here';

  @override
  String get checkOfferTitle => 'Check an offer';

  @override
  String get clear => 'Clear';

  @override
  String get dedCommission => 'Commission';

  @override
  String get dedHamali => 'Hamali (loading)';

  @override
  String get dedOther => 'Other';

  @override
  String get dedWeighing => 'Weighing';

  @override
  String get deductionAdd => 'Add deduction';

  @override
  String get deductionsTitle => 'Deductions';

  @override
  String get delete => 'Delete';

  @override
  String diffLessPerQ(String per) {
    return '$per less per quintal';
  }

  @override
  String diffLessTotal(String per, String total, String q) {
    return '$per less per quintal = $total less for $q q';
  }

  @override
  String diffMorePerQ(String per) {
    return '$per more per quintal';
  }

  @override
  String diffMoreTotal(String per, String total, String q) {
    return '$per more per quintal = $total more for $q q';
  }

  @override
  String get diffSame => 'Same as the modal price';

  @override
  String get filterAll => 'All';

  @override
  String gradeDiffers(String grade) {
    return 'Your grade differs from the reference grade ($grade). Grade affects price.';
  }

  @override
  String get homeOfferHint =>
      'Compare a trader\'s price with recent mandi prices.';

  @override
  String get homeOfferQuestion => 'Got an offer from a trader?';

  @override
  String get markPaid => 'Mark as paid';

  @override
  String nearbyMedian(String price, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count mandis',
      one: '1 mandi',
    );
    return 'Nearby mandis (50 km): middle price $price ($_temp0)';
  }

  @override
  String get nearbyNone => 'No other mandi within 50 km has a recent price.';

  @override
  String get noMandiMatch => 'No mandi matches.';

  @override
  String get noRecentPriceHere => 'No recent price for this variety here';

  @override
  String get noRecentPriceNearby =>
      'No mandi near you has a recent price for this variety. Choose a mandi to compare.';

  @override
  String get notSynced => 'Not synced yet';

  @override
  String notSyncedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count records',
      one: '1 record',
    );
    return '$_temp0 not synced yet: saved on this phone, will upload when online.';
  }

  @override
  String get offerChecklist =>
      'Before deciding, check grade, moisture, weighing, deductions and payment terms.';

  @override
  String get offerEnterPrice => 'Enter the trader\'s offer to compare.';

  @override
  String get offerGrade => 'Grade (optional)';

  @override
  String get offerInfoOnly =>
      'This is price information, not advice. The decision is yours.';

  @override
  String offerMandi(String name) {
    return 'Mandi: $name';
  }

  @override
  String get offerOfflinePrices => 'Offline: using saved prices.';

  @override
  String get offerPriceLabel => 'Trader\'s offer (₹ per quintal)';

  @override
  String get offerQuantity => 'Quantity (quintals)';

  @override
  String get overdue => 'Overdue';

  @override
  String overdueCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sales',
      one: '1 sale',
    );
    return '$_temp0 with payment overdue';
  }

  @override
  String overdueSince(String date) {
    return 'Overdue since $date';
  }

  @override
  String get partPayment => 'Record part payment';

  @override
  String get partPaymentAmount => 'Amount received now';

  @override
  String get partPaymentTitle => 'Part payment';

  @override
  String get payPaid => 'Paid';

  @override
  String get payPartial => 'Partial';

  @override
  String get payPending => 'Pending';

  @override
  String get paymentTitle => 'Payment';

  @override
  String get pickMandi => 'Choose mandi';

  @override
  String get recordOffer => 'Record this offer / sale';

  @override
  String refAt(String mandi, String variety, String grade) {
    return 'at $mandi ($variety, $grade)';
  }

  @override
  String refModal(String price) {
    return 'Usual (modal) price: $price';
  }

  @override
  String refRange(String range) {
    return 'Lowest – highest: $range';
  }

  @override
  String refStale(String date) {
    return 'Price from $date: prices may have changed.';
  }

  @override
  String get remove => 'Remove';

  @override
  String get saleAmountPaid => 'Amount received so far';

  @override
  String saleBalance(String amount) {
    return 'Still to get: $amount';
  }

  @override
  String get saleCrop => 'Crop';

  @override
  String saleDateLabel(String date) {
    return 'Date: $date';
  }

  @override
  String get saleDeleteBody =>
      'This removes the record from this phone and your account.';

  @override
  String get saleDeleteTitle => 'Delete this record?';

  @override
  String saleDue(String date) {
    return 'Payment due: $date';
  }

  @override
  String get saleDueNone => 'Payment due date (optional)';

  @override
  String get saleEditTitle => 'Edit record';

  @override
  String get saleFinalPrice => 'Final price (₹ per quintal)';

  @override
  String get saleFinalRequired => 'Enter the final price';

  @override
  String get saleFixErrors => 'Please fix the marked fields.';

  @override
  String get saleMandiText => 'Mandi not in the list? Type its name';

  @override
  String saleNet(String net, String gross, String ded) {
    return 'Net: $net ($gross − $ded deductions)';
  }

  @override
  String saleNetShort(String amount) {
    return 'Net $amount';
  }

  @override
  String get saleNetUnknown => 'Net: enter quantity and final price';

  @override
  String get saleNewTitle => 'Record offer / sale';

  @override
  String get saleNotes => 'Notes';

  @override
  String get salePaidInvalid => 'Enter a valid amount';

  @override
  String get salePaidTooMuch => 'More than the net amount';

  @override
  String get saleQtyRequired => 'Enter quantity in quintals';

  @override
  String saleReference(String price, String date) {
    return 'Mandi price when checked: $price ($date)';
  }

  @override
  String get saleSaved => 'Saved on this phone.';

  @override
  String get saleTrader => 'Trader name';

  @override
  String get saleTraderPrivate => 'Optional. Only you can see this.';

  @override
  String get saleVariety => 'Variety';

  @override
  String get salesEmpty => 'No sales yet. Check an offer or add a sale.';

  @override
  String get salesNoneForFilter => 'Nothing matches this filter.';

  @override
  String seasonKharif(String year) {
    return 'Kharif $year';
  }

  @override
  String seasonRabi(String year) {
    return 'Rabi $year';
  }

  @override
  String seasonSummer(String year) {
    return 'Summer $year';
  }

  @override
  String get seasonPending => 'Pending dues';

  @override
  String get seasonQtySold => 'Quantity sold';

  @override
  String get seasonReceived => 'Total received';

  @override
  String get share => 'Share';

  @override
  String get shareDate => 'Date';

  @override
  String get shareFinalPrice => 'Price';

  @override
  String get shareIncludeTrader => 'Include trader name';

  @override
  String get shareIntro => 'Share a short summary (WhatsApp etc.).';

  @override
  String get shareMandi => 'Mandi';

  @override
  String get shareNet => 'Net received';

  @override
  String get shareOfferPrice => 'Offer';

  @override
  String get sharePayment => 'Payment';

  @override
  String get shareQuantity => 'Quantity';

  @override
  String get shareSummary => 'Share summary';

  @override
  String get shareTitle => 'MandiMitra – sale summary';

  @override
  String get stageOffer => 'Offer';

  @override
  String get stageSold => 'Sold';

  @override
  String get syncLater =>
      'Couldn\'t upload now. Saved on this phone; will retry when online.';

  @override
  String get syncNow => 'Sync now';

  @override
  String trendDown(String amount) {
    return 'Last 7 days: down $amount';
  }

  @override
  String get trendFlat => 'Last 7 days: steady';

  @override
  String trendUp(String amount) {
    return 'Last 7 days: up $amount';
  }

  @override
  String get unitQ => 'q';

  @override
  String get verdictBelowTypical => 'Below typical';

  @override
  String get verdictFair => 'Fair or better';

  @override
  String get verdictSlightlyBelow => 'Slightly below';

  @override
  String get verdictVeryLow => 'Very low: below the lowest price recorded';

  @override
  String netChangedAsk(String amount) {
    return 'Net changed to $amount. Update amount received to match?';
  }

  @override
  String signOutUnsynced(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sales aren\'t',
      one: '1 sale isn\'t',
    );
    return '$_temp0 saved online yet. Connect to the internet first, or sign out anyway (they\'ll be deleted).';
  }

  @override
  String get signOutAnyway => 'Sign out anyway';

  @override
  String get fcTitle => 'Sell now or wait?';

  @override
  String fcLatestPrice(String price, String date) {
    return 'Latest price $price ($date)';
  }

  @override
  String fcInDays(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'In $days days',
      one: 'Tomorrow',
    );
    return '$_temp0';
  }

  @override
  String fcRange(String low, String high) {
    return '$low – $high';
  }

  @override
  String fcMiddle(String mid) {
    return 'middle $mid';
  }

  @override
  String fcTested(String error, String pct) {
    return 'Model tested on the last 6 months: typical error ±$error/q ($pct% of the time the real price fell inside this range)';
  }

  @override
  String fcWaitMayHelp(String amount, int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'in $days days',
      one: 'by tomorrow',
    );
    return 'Waiting may help: about +$amount $_temp0 (not certain)';
  }

  @override
  String get fcSellReasonable => 'Selling now looks reasonable';

  @override
  String get fcUncertain => 'Uncertain — prices could go either way';

  @override
  String get fcSellNowMoney => 'Selling now — you need the money now';

  @override
  String get fcRangeOnly => 'Likely range only — no clear up or down trend';

  @override
  String get fcNoForecastShort => 'No reliable forecast';

  @override
  String get fcDisclaimer =>
      'Price forecasts are estimates, not guarantees. Decide based on your own situation.';

  @override
  String fcSpoilageWarning(String crop) {
    return '$crop spoils quickly. Even a few days of waiting can cost weight and quality.';
  }

  @override
  String fcPerQuintal(String amount) {
    return '$amount per quintal';
  }

  @override
  String fcGainLine(String cost, String amount) {
    return 'After holding costs ($cost): $amount';
  }

  @override
  String get fcHoldingCosts => 'Holding costs';

  @override
  String fcHoldingSummary(String storage, String pct) {
    return 'Storage $storage/q/day · spoilage $pct%/day';
  }

  @override
  String get fcEditCosts => 'Change holding costs';

  @override
  String get fcStorageLabel => 'Storage cost (₹ per quintal per day)';

  @override
  String get fcSpoilageLabel => 'Spoilage (% of value lost per day)';

  @override
  String get fcNeedMoney => 'I need the money now';

  @override
  String get fcDefaultsNote =>
      'Starting values are rough guesses. Change them to your real costs.';

  @override
  String get fcUseDefaults => 'Use starting values';

  @override
  String fcSavedForecast(String date) {
    return 'Saved forecast from $date (no internet)';
  }

  @override
  String fcMadeOn(String date) {
    return 'Forecast made on $date';
  }

  @override
  String get fcLegend =>
      'Bar = likely range · dot = middle · line = latest price';

  @override
  String get fcNotSaved =>
      'Forecast not saved on this phone. Connect to the internet to load it.';

  @override
  String get fcShowDetails => 'Show forecast details';

  @override
  String get fcHideDetails => 'Hide forecast details';

  @override
  String get fcLoadFailed =>
      'Forecast could not be loaded. Please try again later.';

  @override
  String fcReasonNotReliable(String crop) {
    return 'No reliable forecast: our tests show $crop prices can\'t be forecast reliably yet.';
  }

  @override
  String fcReasonHistory(String crop) {
    return 'No reliable forecast: not enough price history for $crop at this mandi yet.';
  }

  @override
  String fcReasonStale(String date) {
    return 'No reliable forecast: the last forecast here ($date) is out of date — this mandi has not reported prices recently.';
  }

  @override
  String fcReasonNoVariety(String crop) {
    return 'No reliable forecast: no $crop variety is known at this mandi.';
  }

  @override
  String get fcRowNotReliable => 'No reliable forecast this far ahead';

  @override
  String get fcHeadSellReasonable =>
      'No clear benefit in waiting — selling now looks reasonable';

  @override
  String fcSteady(String price) {
    return 'Price has been steady at $price recently; small changes are possible.';
  }

  @override
  String compareNoneWithin(String crop, int km) {
    return 'No $crop prices within $km km in the last 14 days.';
  }

  @override
  String compareNoneAll(String crop) {
    return 'No $crop prices anywhere in AP or Telangana in the last 14 days.';
  }

  @override
  String get compareFartherQ => 'Compare farther mandis?';

  @override
  String compareWiden(String range) {
    return 'Show $range';
  }

  @override
  String get alertsTitle => 'Alerts';

  @override
  String get inboxTab => 'Inbox';

  @override
  String get myAlertsTab => 'My price alerts';

  @override
  String get notifSettingsTitle => 'Notification settings';

  @override
  String get openInbox => 'Notifications';

  @override
  String unreadCount(int count) {
    return '$count unread';
  }

  @override
  String get inboxEmpty =>
      'No notifications yet. Price alerts, pooling replies and payment reminders will appear here.';

  @override
  String get inboxToday => 'Today';

  @override
  String get inboxYesterday => 'Yesterday';

  @override
  String get markAllRead => 'Mark all read';

  @override
  String get inboxSaved => 'Showing notifications saved on this phone.';

  @override
  String get rulesEmpty =>
      'No price alerts yet. Add one and we\'ll tell you when the price is right.';

  @override
  String get addAlert => 'Add price alert';

  @override
  String get ruleLimitMsg =>
      'You can have up to 10 alerts. Delete one to add another.';

  @override
  String ruleCount(int count) {
    return '$count of 10 alerts';
  }

  @override
  String ruleAbove(String crop, String price) {
    return '$crop goes above $price';
  }

  @override
  String ruleBelow(String crop, String price) {
    return '$crop goes below $price';
  }

  @override
  String ruleChange(String crop, String pct) {
    return '$crop changes by $pct% or more';
  }

  @override
  String ruleAtMandi(String mandi) {
    return 'at $mandi';
  }

  @override
  String ruleWithinKm(String km) {
    return 'any mandi within $km km';
  }

  @override
  String get ruleOnOff => 'Alert on or off';

  @override
  String get newAlertTitle => 'New price alert';

  @override
  String get editAlertTitle => 'Edit price alert';

  @override
  String get ruleWhereLabel => 'Where';

  @override
  String get ruleOneMandi => 'One mandi';

  @override
  String get ruleNearMe => 'Any mandi near me';

  @override
  String get ruleChooseMandi => 'Choose mandi';

  @override
  String get ruleChangeMandi => 'Change';

  @override
  String get ruleWhenLabel => 'Tell me when the price';

  @override
  String get ruleTypeAbove => 'Goes above';

  @override
  String get ruleTypeBelow => 'Goes below';

  @override
  String get ruleTypeChange => 'Changes by %';

  @override
  String get rulePriceField => 'Price (₹ per quintal)';

  @override
  String get rulePctField => 'Change (%)';

  @override
  String get ruleAtThresholdNote =>
      'An alert also comes when the price is exactly this amount.';

  @override
  String get ruleChangeHint =>
      'Compared with the previous price at that mandi, up or down.';

  @override
  String ruleLatestPrice(String price) {
    return 'Latest price here: $price';
  }

  @override
  String get ruleCheckedDaily =>
      'We check prices every evening after the new prices come in.';

  @override
  String get ruleSave => 'Save alert';

  @override
  String get ruleDelete => 'Delete alert';

  @override
  String get ruleDeleteConfirm => 'Delete this alert?';

  @override
  String get ruleSaved => 'Alert saved.';

  @override
  String get ruleSavedOffline =>
      'Saved on this phone. It goes online when you\'re connected.';

  @override
  String get errThresholdMissing => 'Enter a number';

  @override
  String get errThresholdInvalid => 'Enter a number above 0';

  @override
  String get errPriceTooHigh => 'That price is too high';

  @override
  String get errPctRange => 'Enter 0.5 to 100';

  @override
  String get errNeedWhere => 'Choose a mandi or a distance';

  @override
  String get errNeedLocation =>
      'Add your village location in your profile to use \'near me\'.';

  @override
  String get alertMeButton => 'Alert me when price goes above/below…';

  @override
  String get alertMeTooltip => 'Price alert for this mandi';

  @override
  String get prefPriceAlerts => 'Price alerts';

  @override
  String get prefPriceAlertsDesc => 'When one of your price alerts matches.';

  @override
  String get prefDigest => 'Best mandi today';

  @override
  String get prefDigestDesc =>
      'Each evening: best price within 100 km compared with your nearest mandi.';

  @override
  String get prefForecast => 'Sell-or-wait estimates';

  @override
  String get prefForecastDesc =>
      'Only when waiting may help, for your crops within 100 km. Estimates, not promises.';

  @override
  String get prefPooling => 'Truck pooling';

  @override
  String get prefPoolingDesc => 'Trip requests, replies and cancelled trips.';

  @override
  String get prefPayments => 'Payment reminders';

  @override
  String get prefPaymentsDesc =>
      'A day before the due date, then every 3 days while overdue.';

  @override
  String get prefOffNote =>
      'A type that is off still goes to your inbox, without a sound.';

  @override
  String get quietHours => 'Quiet hours';

  @override
  String get quietHoursDesc =>
      'Price, estimate, best-mandi and busy-mandi messages wait in the inbox. Pooling and payments still ring.';

  @override
  String get quietFrom => 'From';

  @override
  String get quietTo => 'To';

  @override
  String get pushBlocked =>
      'Notifications are off for MandiMitra on this phone. Turn them on in phone Settings > Apps > MandiMitra > Notifications.';

  @override
  String get pushAllow => 'Allow notifications';

  @override
  String get settingsAlerts => 'Price alerts & inbox';

  @override
  String get channelPriceAlerts => 'Price alerts';

  @override
  String get channelPriceAlertsDesc => 'Your price alerts';

  @override
  String get channelPooling => 'Pooling';

  @override
  String get channelPoolingDesc => 'Trip requests and replies';

  @override
  String get channelPayments => 'Payments';

  @override
  String get channelPaymentsDesc => 'Payment due reminders';

  @override
  String get channelForecastDigest => 'Forecast & digest';

  @override
  String get channelForecastDigestDesc =>
      'Sell-or-wait estimates and best mandi today';

  @override
  String notifPriceAlertTitle(String crop) {
    return '$crop price alert';
  }

  @override
  String notifPriceAbove(
    String mandi,
    String crop,
    String price,
    String threshold,
  ) {
    return '$mandi: $crop $price/q — at or above your $threshold.';
  }

  @override
  String notifPriceBelow(
    String mandi,
    String crop,
    String price,
    String threshold,
  ) {
    return '$mandi: $crop $price/q — at or below your $threshold.';
  }

  @override
  String notifPriceChangeTitle(String crop) {
    return '$crop price change';
  }

  @override
  String notifPriceUp(
    String mandi,
    String crop,
    String price,
    String pct,
    String prev,
  ) {
    return '$mandi: $crop $price/q, up $pct% from $prev.';
  }

  @override
  String notifPriceDown(
    String mandi,
    String crop,
    String price,
    String pct,
    String prev,
  ) {
    return '$mandi: $crop $price/q, down $pct% from $prev.';
  }

  @override
  String notifMoreMandis(int count) {
    return '(+$count more mandis)';
  }

  @override
  String get notifSummaryTitle => 'More price alerts';

  @override
  String notifSummaryBody(int count) {
    return '$count more alerts matched today.';
  }

  @override
  String get notifDigestTitle => 'Best mandis today (within 100 km)';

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
    return '$crop: $best $price ($km km); nearest $nearest $nprice ($nkm km)';
  }

  @override
  String notifDigestSame(String crop, String best, String price, String km) {
    return '$crop: nearest mandi $best is best, $price ($km km)';
  }

  @override
  String get notifDigestNote => 'After a rough transport cost estimate.';

  @override
  String get notifForecastTitle => 'Waiting may help (estimate)';

  @override
  String notifForecastBody(
    String crop,
    String mandi,
    String low,
    String high,
    int days,
    String today,
  ) {
    return '$crop at $mandi: price may be $low–$high in $days days (estimate; today $today). Not a guarantee.';
  }

  @override
  String get notifPayDueTitle => 'Payment due tomorrow';

  @override
  String notifPayDueTrader(
    String trader,
    String amount,
    String crop,
    String date,
  ) {
    return '$trader owes you $amount for $crop (due $date).';
  }

  @override
  String notifPayDueNoTrader(String amount, String crop, String date) {
    return 'You are owed $amount for $crop (due $date).';
  }

  @override
  String get notifPayOverdueTitle => 'Payment overdue';

  @override
  String notifPayOverdueBody(
    String amount,
    String crop,
    int days,
    String date,
  ) {
    return '$amount for $crop is $days days overdue (due $date).';
  }

  @override
  String get notifTripRequestTitle => 'New pooling request';

  @override
  String notifTripRequestBody(
    String name,
    String qty,
    String mandi,
    String date,
  ) {
    return '$name wants to send $qty q to $mandi on $date.';
  }

  @override
  String get notifAcceptedTitle => 'Request accepted';

  @override
  String notifAcceptedBody(
    String owner,
    String qty,
    String mandi,
    String date,
  ) {
    return '$owner will take your $qty q to $mandi on $date.';
  }

  @override
  String get notifRejectedTitle => 'Request declined';

  @override
  String notifRejectedBody(String owner, String mandi, String date) {
    return '$owner can\'t take your load to $mandi on $date.';
  }

  @override
  String get notifCancelledTitle => 'Trip cancelled';

  @override
  String notifCancelledBody(String owner, String mandi, String date) {
    return '$owner cancelled the trip to $mandi on $date.';
  }

  @override
  String get notifAFarmer => 'A farmer';

  @override
  String get notifTripOwner => 'The trip owner';

  @override
  String get notifUpdate => 'New update';

  @override
  String chartGrade(String grade) {
    return 'Grade: $grade';
  }

  @override
  String get chartGradeMixed =>
      'Grade: FAQ where reported, otherwise the median of grades';

  @override
  String get statusTitle => 'Live status';

  @override
  String get crowdLow => 'Low crowd';

  @override
  String get crowdMedium => 'Medium crowd';

  @override
  String get crowdHigh => 'High crowd';

  @override
  String get crowdVeryHigh => 'Very high crowd';

  @override
  String get crowdChoiceLow => 'Low';

  @override
  String get crowdChoiceMedium => 'Medium';

  @override
  String get crowdChoiceHigh => 'High';

  @override
  String get crowdChoiceVeryHigh => 'Very high';

  @override
  String get badgeLow => 'Not busy';

  @override
  String get badgeMedium => 'Some crowd';

  @override
  String get badgeHigh => 'Busy';

  @override
  String get badgeVeryHigh => 'Very busy';

  @override
  String waitHM(int h, int m) {
    return '$h h $m min';
  }

  @override
  String waitH(int h) {
    return '$h h';
  }

  @override
  String waitM(int m) {
    return '$m min';
  }

  @override
  String get agoJustNow => 'just now';

  @override
  String agoText(String time) {
    return '$time ago';
  }

  @override
  String statusWait(String wait) {
    return 'About $wait unloading wait';
  }

  @override
  String statusVehicles(int n) {
    return '~$n vehicles waiting';
  }

  @override
  String statusBuyers(int n) {
    return 'Buyers: $n';
  }

  @override
  String get statusOpen => 'Market open';

  @override
  String get statusClosed => 'Market closed';

  @override
  String statusBasedOn(int count, String ago) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count reports',
      one: '1 report',
    );
    return 'Based on $_temp0 · newest $ago';
  }

  @override
  String get statusNoReports => 'No reports in the last 4 hours';

  @override
  String get statusNoReportsHint =>
      'Are you at this mandi? Tell others how it is.';

  @override
  String get statusFromFarmers =>
      'Told by farmers at the mandi. May not be exact.';

  @override
  String statusOfflineAt(String time) {
    return 'Last loaded $time (offline)';
  }

  @override
  String get statusLoadFailed => 'Couldn\'t load the live status.';

  @override
  String get reportNowButton => 'Report how it is now';

  @override
  String get reportFormTitle => 'How is it now?';

  @override
  String get reportCrowdQ => 'How crowded is it?';

  @override
  String get reportWaitQ => 'Unloading wait';

  @override
  String get reportVehiclesQ => 'Vehicles waiting';

  @override
  String get reportBuyersQ => 'Buyers buying now';

  @override
  String get reportOpenQ => 'Is the market open?';

  @override
  String get reportOpenYes => 'Open';

  @override
  String get reportOpenNo => 'Closed';

  @override
  String get notSure => 'Not sure';

  @override
  String get reportNoteLabel => 'Short note (optional)';

  @override
  String get reportNoteHint => 'e.g. Gate 2 is faster';

  @override
  String get reportSend => 'Send report';

  @override
  String get reportNeedCrowd => 'Choose how crowded it is.';

  @override
  String get reportNoteTooLong => 'Keep the note under 140 letters.';

  @override
  String get reportCheckingLocation => 'Checking that you\'re at the mandi…';

  @override
  String get reportSent => 'Thank you! Your report is shared.';

  @override
  String get reportPrivacy =>
      'Others see only the values and the time — never your name or location.';

  @override
  String get reportOnlyAtMandi =>
      'You can report only when you\'re at the mandi (within 2 km).';

  @override
  String errTooFar(String km) {
    return 'You\'re about $km km away. You can report only when you\'re at the mandi (within 2 km).';
  }

  @override
  String errTooSoon(int min) {
    return 'You reported here a short while ago. You can report again in $min min.';
  }

  @override
  String get errDailyLimit =>
      'You\'ve sent 10 reports today, the most allowed. Please try again tomorrow.';

  @override
  String get errMandiUnverified =>
      'This mandi\'s location isn\'t confirmed yet, so reports are off here.';

  @override
  String get errLocationDenied =>
      'Allow location so we can check that you\'re at the mandi.';

  @override
  String get errLocationOff => 'Turn on location (GPS) and try again.';

  @override
  String get errLocationFailed =>
      'Couldn\'t get your location. Step into the open and try again.';

  @override
  String get errOfflineReport =>
      'You\'re offline. Reports can\'t be saved to send later — they\'d be out of date. Send it when you have internet.';

  @override
  String get errOfflinePost =>
      'You\'re offline. Tips and votes can be sent only with internet.';

  @override
  String get errBadWords =>
      'Please write politely — some words aren\'t allowed.';

  @override
  String get errPostLimit => 'You can write up to 3 tips a day.';

  @override
  String get errOwnReport => 'You can\'t vote on your own report.';

  @override
  String get errOwnPost => 'You can\'t report your own tip.';

  @override
  String get errReportExpired => 'This report is too old to vote on.';

  @override
  String get errRemoved => 'This was removed.';

  @override
  String recentReportsTitle(int count) {
    return 'Recent reports ($count)';
  }

  @override
  String reportWaitShort(String wait) {
    return '$wait wait';
  }

  @override
  String reportVehiclesShort(int n) {
    return '$n vehicles';
  }

  @override
  String reportBuyersShort(int n) {
    return '$n buyers';
  }

  @override
  String get stillRight => 'Still right?';

  @override
  String get voteYes => 'Yes, still right';

  @override
  String get voteNo => 'No, it has changed';

  @override
  String get voteNearOnly =>
      'You can answer \"Still right?\" when you\'re at the mandi (within 2 km).';

  @override
  String get voteNeedLocation => 'Turn on location to answer \"Still right?\".';

  @override
  String get voteCheckLocation => 'Check my location';

  @override
  String get ownReportTag => 'Your report';

  @override
  String get voteThanks => 'Thanks! It helps others trust the reports.';

  @override
  String get postsTitle => 'Tips from farmers';

  @override
  String get postsEmpty =>
      'No tips yet. Share something useful about this mandi.';

  @override
  String get writeTip => 'Write a tip';

  @override
  String get tipLabel => 'Your tip';

  @override
  String get tipHint => 'e.g. Buyers leave by 2 pm';

  @override
  String get tipTooShort => 'Write at least 5 letters.';

  @override
  String get tipCropLabel => 'Crop (optional)';

  @override
  String get tipAnyCrop => 'Any crop';

  @override
  String get tipPost => 'Post';

  @override
  String get tipPosted => 'Tip posted. Thank you!';

  @override
  String get tipRules =>
      'Be polite. Up to 3 tips a day. Tips reported by 3 farmers are hidden.';

  @override
  String get tipMenu => 'More options';

  @override
  String get flagTip => 'Report this tip';

  @override
  String get flagWhy => 'What is wrong with it?';

  @override
  String get flagWrongInfo => 'Wrong information';

  @override
  String get flagAbusive => 'Abusive';

  @override
  String get flagSpam => 'Spam';

  @override
  String get flagOther => 'Other';

  @override
  String get flagDone => 'Thanks. Tips reported by 3 farmers are hidden.';

  @override
  String get flagHidden => 'Thanks. This tip is now hidden.';

  @override
  String get flaggedByYou => 'You reported this tip';

  @override
  String get yourTip => 'Your tip';

  @override
  String get deleteTip => 'Delete my tip';

  @override
  String get deleteTipConfirm => 'Delete this tip?';

  @override
  String get tipDeleted => 'Tip deleted.';

  @override
  String statusBadge(String word, String wait, String ago) {
    return '$word · ~$wait wait · $ago';
  }

  @override
  String statusBadgeNoWait(String word, String ago) {
    return '$word · $ago';
  }

  @override
  String notifMandiBusyTitle(String mandi) {
    return '$mandi is busy';
  }

  @override
  String notifMandiBusyBody(String wait, String vehicles, String date) {
    return 'About $wait unloading wait now$vehicles. Your trip is on $date. Based on farmers\' reports.';
  }

  @override
  String notifVehiclesPart(int n) {
    return ' (~$n vehicles)';
  }

  @override
  String get prefMandiBusy => 'Busy mandi on my trip day';

  @override
  String get prefMandiBusyDesc =>
      'When farmers report a long unloading wait (2 h or more) at the mandi of your trip today or tomorrow.';

  @override
  String get channelMandiStatus => 'Mandi crowd';

  @override
  String get channelMandiStatusDesc => 'Long waits at the mandi of your trip';

  @override
  String get tripMandiStatusTitle => 'At the mandi now';

  @override
  String get vaTitle => 'Ask by voice';

  @override
  String get vaListening => 'Listening… speak now';

  @override
  String get vaTapMic => 'Tap the mic and ask your question';

  @override
  String get vaExample =>
      'For example: \"Where should I sell 50 quintals of chilli?\"';

  @override
  String get vaTypeInstead => 'Type instead';

  @override
  String get vaTypeHint => 'Type your question';

  @override
  String get vaSend => 'Ask';

  @override
  String get vaHeard => 'You said';

  @override
  String get vaUnderstood => 'Understood';

  @override
  String get vaEditHint => 'Tap a chip to change it';

  @override
  String get vaThinking => 'Thinking…';

  @override
  String get vaOpenDetails => 'Open details';

  @override
  String get vaStop => 'Stop';

  @override
  String get vaReplay => 'Replay';

  @override
  String get vaAskAgainButton => 'Ask again';

  @override
  String get vaSpeechLanguage => 'Speech language';

  @override
  String vaChipQty(String qty) {
    return '$qty q';
  }

  @override
  String vaChipOffer(String price) {
    return 'Offer $price';
  }

  @override
  String vaChipDays(int days) {
    return '$days days';
  }

  @override
  String get vaEditQuantity => 'Quantity (quintals)';

  @override
  String get vaEditOffer => 'Trader\'s offer (₹ per quintal)';

  @override
  String get vaEditMandi => 'Mandi name';

  @override
  String get vaOk => 'OK';

  @override
  String get vaCancel => 'Cancel';

  @override
  String get vaIntentWhere => 'Where to sell';

  @override
  String get vaIntentPrice => 'Price';

  @override
  String get vaIntentOffer => 'Check offer';

  @override
  String get vaIntentWait => 'Sell or wait';

  @override
  String get vaIntentDues => 'My dues';

  @override
  String get vaIntentOpen => 'Open screen';

  @override
  String get vaIntentHelp => 'Help';

  @override
  String get vaIntentUnknown => 'Not sure';

  @override
  String get vaAskCrop => 'Which crop is it?';

  @override
  String get vaAskQuantity => 'How many quintals?';

  @override
  String get vaAskOffer => 'What price per quintal is the trader offering?';

  @override
  String get vaAskAgain => 'Sorry, I didn\'t understand. Please say it again.';

  @override
  String get vaGiveUp =>
      'I couldn\'t get all the details. Open the screen to fill them in.';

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
    return 'Best for $qty quintals of $crop ($variety): $mandi, about $net after costs. That is $more more than the nearest mandi, $nearest.';
  }

  @override
  String vaWhereNearest(
    String qty,
    String crop,
    String variety,
    String mandi,
    String net,
  ) {
    return 'Best for $qty quintals of $crop ($variety): $mandi, your nearest mandi, about $net after costs.';
  }

  @override
  String vaWhereNone(String crop) {
    return 'No recent $crop prices near you within the Compare distance.';
  }

  @override
  String get vaNeedLocation =>
      'I need your location to compare mandis. Set your village in Settings.';

  @override
  String get vaNoTransport =>
      'Your transport choice is incomplete. Open Compare to set it.';

  @override
  String vaPrice(
    String crop,
    String variety,
    String mandi,
    String price,
    String when,
  ) {
    return '$crop ($variety) at $mandi: $price per quintal, $when.';
  }

  @override
  String get vaNearestNote => '(nearest mandi with a recent price)';

  @override
  String vaMandiNotFound(String name) {
    return 'I couldn\'t find a mandi called \"$name\".';
  }

  @override
  String vaNoPrice(String crop, String mandi) {
    return 'No recent price for $crop at $mandi.';
  }

  @override
  String vaNoPriceNear(String crop) {
    return 'No recent $crop price near you.';
  }

  @override
  String get vaWhenToday => 'today';

  @override
  String get vaWhenYesterday => 'yesterday';

  @override
  String vaOffer(
    String offer,
    String mandi,
    String verdict,
    String modal,
    String when,
  ) {
    return 'Offer $offer at $mandi: $verdict. Latest price there: $modal per quintal, $when.';
  }

  @override
  String vaOfferLess(String diff) {
    return 'That is $diff less per quintal.';
  }

  @override
  String vaOfferMore(String diff) {
    return 'That is $diff more per quintal.';
  }

  @override
  String vaOfferTotalLess(String qty, String total) {
    return 'For $qty quintals: $total less.';
  }

  @override
  String vaOfferTotalMore(String qty, String total) {
    return 'For $qty quintals: $total more.';
  }

  @override
  String vaOfferNoRef(String crop, String mandi) {
    return 'No recent price for $crop at $mandi to compare the offer with.';
  }

  @override
  String vaWait(String crop, String mandi, String headline) {
    return '$crop at $mandi: $headline';
  }

  @override
  String vaDues(String total, int count, int overdue) {
    String _temp0 = intl.Intl.pluralLogic(
      overdue,
      locale: localeName,
      other: '$overdue are overdue.',
      one: '1 is overdue.',
      zero: 'None is overdue.',
    );
    return 'Pending dues this season: $total from $count sales. $_temp0';
  }

  @override
  String get vaDuesNone => 'No pending dues this season.';

  @override
  String get vaHelp =>
      'You can ask: where to sell (\"Where should I sell 50 quintals of chilli?\"), the price at a mandi, whether a trader\'s offer is fair, whether to sell now or wait, and your pending dues.';

  @override
  String vaOpening(String screen) {
    return 'Opening $screen.';
  }

  @override
  String get vaDisclaimerEstimate =>
      'Estimate only. Check at the mandi before you sell.';

  @override
  String get vaOfflineData => 'Offline: using saved data.';

  @override
  String get vaOfflineSpeech =>
      'Voice input may not work offline. Type your question instead.';

  @override
  String get vaMicExplain =>
      'MandiMitra uses the microphone only while you ask. Only the words you say, as text, are sent to understand the question.';

  @override
  String get vaAllowMic => 'Allow microphone';

  @override
  String get vaMicDenied =>
      'Microphone permission is off. You can still type, or allow the microphone in phone Settings.';

  @override
  String get vaSttUnavailable =>
      'Speech recognition is not available on this phone. Please type.';

  @override
  String get vaNoSpeech =>
      'I didn\'t hear anything. Tap the mic and try again, or type.';

  @override
  String get vaTtsMissing =>
      'No Telugu voice on this phone, so the answer is shown as text. Add Telugu in Google Speech Services to hear it.';

  @override
  String get vaError => 'Something went wrong. Please try again.';

  @override
  String get vaAnswerIn => 'Answer in';

  @override
  String get vaAnswerAuto => 'Same language as your question';

  @override
  String get vaTtsOpenSettings => 'Add Telugu voice';

  @override
  String vaWaitGainPerQ(Object mandi, Object crop, Object amount, int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'in $days days',
      one: 'by tomorrow',
    );
    return '$mandi: $crop — waiting may help: about $amount more per quintal $_temp0 (not certain).';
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
      other: 'in $days days',
      one: 'by tomorrow',
    );
    return '$mandi: $crop — waiting may help: about $amount more for $qty q $_temp0, after holding costs (not certain).';
  }

  @override
  String get vaWhenDayBefore => 'the day before yesterday';

  @override
  String vaWhenOnDate(int day, String date) {
    return 'on $date';
  }

  @override
  String vaWaitRange(Object mandi, Object crop) {
    return '$mandi: $crop — we can\'t say clearly whether the price will go up or down.';
  }

  @override
  String vaWaitRangeAsked(int days) {
    return 'For $days days we can\'t say clearly whether the price will go up or down.';
  }

  @override
  String get welcomeSkip => 'Skip';

  @override
  String get welcomeNext => 'Next';

  @override
  String welcomePage(int n, int total) {
    return 'Page $n of $total';
  }

  @override
  String get welcome1Title => 'Sell where you get the most money';

  @override
  String get welcome1Body =>
      'MandiMitra compares nearby mandis by the money that reaches your hand: after transport, commission and other costs.';

  @override
  String get welcome2Title => 'Prices, forecasts and alerts';

  @override
  String get welcome2Body =>
      'Daily mandi prices, careful price forecasts, a fair-price check for trader offers, shared trucks with other farmers, and alerts when your price arrives. Ask by voice in Telugu or English.';

  @override
  String get welcome3Title => 'Choose your language';

  @override
  String get welcomePermsTitle =>
      'We ask for a permission only when you use the feature that needs it:';

  @override
  String get welcomePermLocation =>
      'Location: to measure the road distance to mandis';

  @override
  String get welcomePermNotif =>
      'Notifications: for the price and payment alerts you set';

  @override
  String get welcomePermMic => 'Microphone: to ask questions by voice';

  @override
  String get permLocationTitle => 'Use your location?';

  @override
  String get permLocationBody =>
      'MandiMitra uses your location only to measure the distance to mandis. Other farmers never see it.';

  @override
  String get permNotifTitle => 'Allow notifications?';

  @override
  String get permNotifBody =>
      'We send only the alerts you set: prices, payments due and pooling requests. You can turn them off any time in Settings.';

  @override
  String get permContinue => 'Continue';

  @override
  String get permNotNow => 'Not now';

  @override
  String get aboutTitle => 'About & privacy';

  @override
  String get aboutIntro =>
      'MandiMitra helps farmers in Andhra Pradesh and Telangana decide where and when to sell red chilli, cotton, paddy, groundnut, tomato and onion.';

  @override
  String get aboutStoredTitle => 'What we store and why';

  @override
  String get aboutStoredBody =>
      '• Google sign-in: your Google account\'s email and name, to sign you in.\n• Profile (name, village, district, crops, language, costs): to compare mandis from your village.\n• My Sales: your own record of sales and payments due.\n• Pooling trips and requests, and the phone number you give for a trip: shown only to farmers on that trip.\n• Alert rules and notifications: to send the alerts you set.\n• Device token: to deliver notifications to this phone.\n• Mandi status reports and posts: shown to others without your name.';

  @override
  String get aboutSharedTitle => 'What we share';

  @override
  String get aboutSharedBody =>
      '• We never sell your data and show no ads.\n• Mandi reports and posts are anonymous.\n• Voice questions: only the text of your question goes to Google Gemini to understand it, never the audio, your name, phone number or location. Prices and amounts in answers come from MandiMitra\'s own data.\n• Road distances: mandi and village coordinates go to OpenRouteService.\n• Speech to text is done by your phone\'s speech recogniser (Android / Google). MandiMitra itself never records or stores audio.';

  @override
  String get aboutSourcesTitle => 'Data sources';

  @override
  String get aboutSourcesBody =>
      '• Mandi prices: Agmarknet via data.gov.in, Open Government Data License – India.\n• Map data: © OpenStreetMap contributors.\n• Road distances: OpenRouteService / HeiGIT.\n• Voice understanding: Google Gemini.';

  @override
  String get aboutEstimates =>
      'Estimates only: prices, costs, net amounts and forecasts are estimates to help you decide. Check at the mandi before you sell.';

  @override
  String aboutVersion(String version) {
    return 'Version $version';
  }

  @override
  String get aboutLicences => 'Open-source licences';

  @override
  String get deleteAccount => 'Delete my account';

  @override
  String get deleteAccountTitle => 'Delete your account?';

  @override
  String get deleteAccountBody =>
      'This permanently deletes your profile, sales, trips and requests, phone numbers, alert rules, notifications, mandi reports and posts. Your open trips are cancelled and the farmers on them are told. This cannot be undone.';

  @override
  String get deleteAccountConfirm => 'Delete forever';

  @override
  String get deleteAccountOffline =>
      'You need the internet to delete your account.';

  @override
  String get deleteAccountDone => 'Your account was deleted.';

  @override
  String get a11yDecrease => 'Decrease';

  @override
  String get a11yIncrease => 'Increase';
}
