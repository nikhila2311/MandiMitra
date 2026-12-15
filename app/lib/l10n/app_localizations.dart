import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_te.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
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
    Locale('en'),
    Locale('te'),
  ];

  /// No description provided for @appName.
  ///
  /// In en, this message translates to:
  /// **'MandiMitra'**
  String get appName;

  /// No description provided for @tagline.
  ///
  /// In en, this message translates to:
  /// **'Know where to sell, when to sell, and how much reaches your pocket.'**
  String get tagline;

  /// No description provided for @continueWithGoogle.
  ///
  /// In en, this message translates to:
  /// **'Continue with Google'**
  String get continueWithGoogle;

  /// No description provided for @languageLabel.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get languageLabel;

  /// No description provided for @langTelugu.
  ///
  /// In en, this message translates to:
  /// **'తెలుగు'**
  String get langTelugu;

  /// No description provided for @langEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get langEnglish;

  /// No description provided for @loading.
  ///
  /// In en, this message translates to:
  /// **'Loading…'**
  String get loading;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get retry;

  /// No description provided for @errNoInternet.
  ///
  /// In en, this message translates to:
  /// **'No internet connection. Please check your data or Wi-Fi and try again.'**
  String get errNoInternet;

  /// No description provided for @errSignInCancelled.
  ///
  /// In en, this message translates to:
  /// **'Sign-in was cancelled.'**
  String get errSignInCancelled;

  /// No description provided for @errSignInFailed.
  ///
  /// In en, this message translates to:
  /// **'Sign-in failed. Please try again.'**
  String get errSignInFailed;

  /// No description provided for @errNotConfigured.
  ///
  /// In en, this message translates to:
  /// **'App is not configured. Missing env.json values.'**
  String get errNotConfigured;

  /// No description provided for @errGeneric.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Please try again.'**
  String get errGeneric;

  /// No description provided for @profileSetupTitle.
  ///
  /// In en, this message translates to:
  /// **'Your details'**
  String get profileSetupTitle;

  /// No description provided for @editProfileTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit profile'**
  String get editProfileTitle;

  /// No description provided for @nameLabel.
  ///
  /// In en, this message translates to:
  /// **'Your name'**
  String get nameLabel;

  /// No description provided for @nameRequired.
  ///
  /// In en, this message translates to:
  /// **'Please enter your name'**
  String get nameRequired;

  /// No description provided for @villageLabel.
  ///
  /// In en, this message translates to:
  /// **'Village'**
  String get villageLabel;

  /// No description provided for @villageRequired.
  ///
  /// In en, this message translates to:
  /// **'Please enter your village'**
  String get villageRequired;

  /// No description provided for @stateLabel.
  ///
  /// In en, this message translates to:
  /// **'State'**
  String get stateLabel;

  /// No description provided for @districtLabel.
  ///
  /// In en, this message translates to:
  /// **'District'**
  String get districtLabel;

  /// No description provided for @districtRequired.
  ///
  /// In en, this message translates to:
  /// **'Please choose your district'**
  String get districtRequired;

  /// No description provided for @stateAP.
  ///
  /// In en, this message translates to:
  /// **'Andhra Pradesh'**
  String get stateAP;

  /// No description provided for @stateTS.
  ///
  /// In en, this message translates to:
  /// **'Telangana'**
  String get stateTS;

  /// No description provided for @useMyLocation.
  ///
  /// In en, this message translates to:
  /// **'Use my location'**
  String get useMyLocation;

  /// No description provided for @locationSaved.
  ///
  /// In en, this message translates to:
  /// **'Location saved ({lat}, {lng})'**
  String locationSaved(String lat, String lng);

  /// No description provided for @locationDenied.
  ///
  /// In en, this message translates to:
  /// **'Location permission denied. You can still type your village.'**
  String get locationDenied;

  /// No description provided for @locationOff.
  ///
  /// In en, this message translates to:
  /// **'Location is turned off. Turn it on, or just type your village.'**
  String get locationOff;

  /// No description provided for @locationFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not get location. You can still type your village.'**
  String get locationFailed;

  /// No description provided for @cropsLabel.
  ///
  /// In en, this message translates to:
  /// **'Crops you grow'**
  String get cropsLabel;

  /// No description provided for @cropsRequired.
  ///
  /// In en, this message translates to:
  /// **'Please choose at least one crop'**
  String get cropsRequired;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @saved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get saved;

  /// No description provided for @saveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save. Please check internet and try again.'**
  String get saveFailed;

  /// No description provided for @cropRedChilli.
  ///
  /// In en, this message translates to:
  /// **'Red chilli'**
  String get cropRedChilli;

  /// No description provided for @cropCotton.
  ///
  /// In en, this message translates to:
  /// **'Cotton'**
  String get cropCotton;

  /// No description provided for @cropPaddy.
  ///
  /// In en, this message translates to:
  /// **'Paddy'**
  String get cropPaddy;

  /// No description provided for @cropGroundnut.
  ///
  /// In en, this message translates to:
  /// **'Groundnut'**
  String get cropGroundnut;

  /// No description provided for @cropTomato.
  ///
  /// In en, this message translates to:
  /// **'Tomato'**
  String get cropTomato;

  /// No description provided for @cropOnion.
  ///
  /// In en, this message translates to:
  /// **'Onion'**
  String get cropOnion;

  /// No description provided for @navHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// No description provided for @navCompare.
  ///
  /// In en, this message translates to:
  /// **'Compare'**
  String get navCompare;

  /// No description provided for @navMandis.
  ///
  /// In en, this message translates to:
  /// **'Mandis'**
  String get navMandis;

  /// No description provided for @navPooling.
  ///
  /// In en, this message translates to:
  /// **'Pooling'**
  String get navPooling;

  /// No description provided for @navMySales.
  ///
  /// In en, this message translates to:
  /// **'My Sales'**
  String get navMySales;

  /// No description provided for @comingInModule.
  ///
  /// In en, this message translates to:
  /// **'Coming in Module {n}'**
  String comingInModule(int n);

  /// No description provided for @homeGreeting.
  ///
  /// In en, this message translates to:
  /// **'Namaste, {name}!'**
  String homeGreeting(String name);

  /// No description provided for @yourCrops.
  ///
  /// In en, this message translates to:
  /// **'Your crops'**
  String get yourCrops;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @signOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get signOut;

  /// No description provided for @poolTitle.
  ///
  /// In en, this message translates to:
  /// **'Truck pooling'**
  String get poolTitle;

  /// No description provided for @poolPostTrip.
  ///
  /// In en, this message translates to:
  /// **'I have a vehicle / I\'m going — post a trip'**
  String get poolPostTrip;

  /// No description provided for @poolFindTrip.
  ///
  /// In en, this message translates to:
  /// **'Find a shared trip'**
  String get poolFindTrip;

  /// No description provided for @poolMyTrips.
  ///
  /// In en, this message translates to:
  /// **'My trips'**
  String get poolMyTrips;

  /// No description provided for @poolMyRequests.
  ///
  /// In en, this message translates to:
  /// **'My requests'**
  String get poolMyRequests;

  /// No description provided for @poolNoTrips.
  ///
  /// In en, this message translates to:
  /// **'You have not posted any trips yet.'**
  String get poolNoTrips;

  /// No description provided for @poolNoRequests.
  ///
  /// In en, this message translates to:
  /// **'You have not asked to join any trip yet.'**
  String get poolNoRequests;

  /// No description provided for @poolPendingCount.
  ///
  /// In en, this message translates to:
  /// **'{n} waiting'**
  String poolPendingCount(int n);

  /// No description provided for @tripStatusOpen.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get tripStatusOpen;

  /// No description provided for @tripStatusFull.
  ///
  /// In en, this message translates to:
  /// **'Full'**
  String get tripStatusFull;

  /// No description provided for @tripStatusCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get tripStatusCompleted;

  /// No description provided for @tripStatusCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get tripStatusCancelled;

  /// No description provided for @reqStatusPending.
  ///
  /// In en, this message translates to:
  /// **'Waiting'**
  String get reqStatusPending;

  /// No description provided for @reqStatusAccepted.
  ///
  /// In en, this message translates to:
  /// **'Accepted'**
  String get reqStatusAccepted;

  /// No description provided for @reqStatusRejected.
  ///
  /// In en, this message translates to:
  /// **'Not accepted'**
  String get reqStatusRejected;

  /// No description provided for @reqStatusCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get reqStatusCancelled;

  /// No description provided for @postTripTitle.
  ///
  /// In en, this message translates to:
  /// **'Post a trip'**
  String get postTripTitle;

  /// No description provided for @fieldCrop.
  ///
  /// In en, this message translates to:
  /// **'Crop'**
  String get fieldCrop;

  /// No description provided for @fieldMyQuantity.
  ///
  /// In en, this message translates to:
  /// **'My quantity (quintals)'**
  String get fieldMyQuantity;

  /// No description provided for @fieldMandi.
  ///
  /// In en, this message translates to:
  /// **'Destination mandi'**
  String get fieldMandi;

  /// No description provided for @chooseMandi.
  ///
  /// In en, this message translates to:
  /// **'Choose mandi'**
  String get chooseMandi;

  /// No description provided for @searchMandi.
  ///
  /// In en, this message translates to:
  /// **'Search mandi or district'**
  String get searchMandi;

  /// No description provided for @noMandis.
  ///
  /// In en, this message translates to:
  /// **'No mandis found.'**
  String get noMandis;

  /// No description provided for @fieldDate.
  ///
  /// In en, this message translates to:
  /// **'Travel date'**
  String get fieldDate;

  /// No description provided for @fieldWindow.
  ///
  /// In en, this message translates to:
  /// **'Time window'**
  String get fieldWindow;

  /// No description provided for @windowFrom.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get windowFrom;

  /// No description provided for @windowTo.
  ///
  /// In en, this message translates to:
  /// **'To'**
  String get windowTo;

  /// No description provided for @fieldPickupVillage.
  ///
  /// In en, this message translates to:
  /// **'Pickup village'**
  String get fieldPickupVillage;

  /// No description provided for @fieldVehicleType.
  ///
  /// In en, this message translates to:
  /// **'Vehicle'**
  String get fieldVehicleType;

  /// No description provided for @vehTractor.
  ///
  /// In en, this message translates to:
  /// **'Tractor'**
  String get vehTractor;

  /// No description provided for @vehAuto.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get vehAuto;

  /// No description provided for @vehMiniTruck.
  ///
  /// In en, this message translates to:
  /// **'Mini truck'**
  String get vehMiniTruck;

  /// No description provided for @vehLorry.
  ///
  /// In en, this message translates to:
  /// **'Lorry'**
  String get vehLorry;

  /// No description provided for @vehOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get vehOther;

  /// No description provided for @fieldCapacity.
  ///
  /// In en, this message translates to:
  /// **'Vehicle capacity (quintals)'**
  String get fieldCapacity;

  /// No description provided for @fieldCost.
  ///
  /// In en, this message translates to:
  /// **'Vehicle cost (₹) — leave empty if not hired yet'**
  String get fieldCost;

  /// No description provided for @fieldPhone.
  ///
  /// In en, this message translates to:
  /// **'Contact phone'**
  String get fieldPhone;

  /// No description provided for @phoneHint.
  ///
  /// In en, this message translates to:
  /// **'Shown only to people on a confirmed trip with you'**
  String get phoneHint;

  /// No description provided for @fieldNotes.
  ///
  /// In en, this message translates to:
  /// **'Notes (optional)'**
  String get fieldNotes;

  /// No description provided for @postTripButton.
  ///
  /// In en, this message translates to:
  /// **'Post trip'**
  String get postTripButton;

  /// No description provided for @tripPosted.
  ///
  /// In en, this message translates to:
  /// **'Trip posted'**
  String get tripPosted;

  /// No description provided for @errQuantity.
  ///
  /// In en, this message translates to:
  /// **'Enter a quantity more than 0'**
  String get errQuantity;

  /// No description provided for @errCapacity.
  ///
  /// In en, this message translates to:
  /// **'Enter the vehicle capacity'**
  String get errCapacity;

  /// No description provided for @errCapacityBelow.
  ///
  /// In en, this message translates to:
  /// **'Capacity must be at least your own quantity'**
  String get errCapacityBelow;

  /// No description provided for @errWindow.
  ///
  /// In en, this message translates to:
  /// **'End time must be after start time'**
  String get errWindow;

  /// No description provided for @errCost.
  ///
  /// In en, this message translates to:
  /// **'Enter cost in whole rupees, or leave empty'**
  String get errCost;

  /// No description provided for @errPhone.
  ///
  /// In en, this message translates to:
  /// **'Enter a 10-digit mobile number'**
  String get errPhone;

  /// No description provided for @errMandi.
  ///
  /// In en, this message translates to:
  /// **'Please choose a mandi'**
  String get errMandi;

  /// No description provided for @findRadius.
  ///
  /// In en, this message translates to:
  /// **'Pickup within {km} km'**
  String findRadius(int km);

  /// No description provided for @findSearch.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get findSearch;

  /// No description provided for @findNoResults.
  ///
  /// In en, this message translates to:
  /// **'No matching trips yet. Try another date, a wider distance, or post your own trip.'**
  String get findNoResults;

  /// No description provided for @findNeedLocation.
  ///
  /// In en, this message translates to:
  /// **'Add your location in your profile to see trips near you.'**
  String get findNeedLocation;

  /// No description provided for @spaceLeft.
  ///
  /// In en, this message translates to:
  /// **'{q} q space left'**
  String spaceLeft(String q);

  /// No description provided for @yourShare.
  ///
  /// In en, this message translates to:
  /// **'Your share about ₹{amount}'**
  String yourShare(String amount);

  /// No description provided for @costNotFixed.
  ///
  /// In en, this message translates to:
  /// **'Vehicle cost not fixed yet'**
  String get costNotFixed;

  /// No description provided for @distanceKm.
  ///
  /// In en, this message translates to:
  /// **'{km} km'**
  String distanceKm(String km);

  /// No description provided for @quintals.
  ///
  /// In en, this message translates to:
  /// **'{q} q'**
  String quintals(String q);

  /// No description provided for @tripTitle.
  ///
  /// In en, this message translates to:
  /// **'Trip'**
  String get tripTitle;

  /// No description provided for @tripPostedBy.
  ///
  /// In en, this message translates to:
  /// **'Posted by {name}'**
  String tripPostedBy(String name);

  /// No description provided for @membersTitle.
  ///
  /// In en, this message translates to:
  /// **'On this trip'**
  String get membersTitle;

  /// No description provided for @colName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get colName;

  /// No description provided for @colQuantity.
  ///
  /// In en, this message translates to:
  /// **'Quantity'**
  String get colQuantity;

  /// No description provided for @colPickup.
  ///
  /// In en, this message translates to:
  /// **'Pickup'**
  String get colPickup;

  /// No description provided for @colShare.
  ///
  /// In en, this message translates to:
  /// **'Share (₹)'**
  String get colShare;

  /// No description provided for @costSplitTitle.
  ///
  /// In en, this message translates to:
  /// **'Cost split (total ₹{total})'**
  String costSplitTitle(String total);

  /// No description provided for @ownerTag.
  ///
  /// In en, this message translates to:
  /// **'owner'**
  String get ownerTag;

  /// No description provided for @requestTitle.
  ///
  /// In en, this message translates to:
  /// **'Ask to join'**
  String get requestTitle;

  /// No description provided for @requestMessage.
  ///
  /// In en, this message translates to:
  /// **'Message (optional)'**
  String get requestMessage;

  /// No description provided for @requestSend.
  ///
  /// In en, this message translates to:
  /// **'Send request'**
  String get requestSend;

  /// No description provided for @requestSent.
  ///
  /// In en, this message translates to:
  /// **'Request sent'**
  String get requestSent;

  /// No description provided for @requestWaiting.
  ///
  /// In en, this message translates to:
  /// **'Your request is waiting for the owner.'**
  String get requestWaiting;

  /// No description provided for @requestRejected.
  ///
  /// In en, this message translates to:
  /// **'The owner did not accept your request.'**
  String get requestRejected;

  /// No description provided for @requestCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel my request'**
  String get requestCancel;

  /// No description provided for @requestCancelledInfo.
  ///
  /// In en, this message translates to:
  /// **'You cancelled your request. You can send it again.'**
  String get requestCancelledInfo;

  /// No description provided for @pendingTitle.
  ///
  /// In en, this message translates to:
  /// **'Requests waiting for you'**
  String get pendingTitle;

  /// No description provided for @noPending.
  ///
  /// In en, this message translates to:
  /// **'No new requests.'**
  String get noPending;

  /// No description provided for @accept.
  ///
  /// In en, this message translates to:
  /// **'Accept'**
  String get accept;

  /// No description provided for @reject.
  ///
  /// In en, this message translates to:
  /// **'Reject'**
  String get reject;

  /// No description provided for @confirmedTitle.
  ///
  /// In en, this message translates to:
  /// **'Confirmed trip'**
  String get confirmedTitle;

  /// No description provided for @confirmedHint.
  ///
  /// In en, this message translates to:
  /// **'Call each other to fix the exact pickup time.'**
  String get confirmedHint;

  /// No description provided for @call.
  ///
  /// In en, this message translates to:
  /// **'Call'**
  String get call;

  /// No description provided for @phoneHidden.
  ///
  /// In en, this message translates to:
  /// **'Phone numbers are shared only after the owner accepts.'**
  String get phoneHidden;

  /// No description provided for @cancelTrip.
  ///
  /// In en, this message translates to:
  /// **'Cancel trip'**
  String get cancelTrip;

  /// No description provided for @cancelTripConfirm.
  ///
  /// In en, this message translates to:
  /// **'Cancel this trip? Pending requests will be turned down.'**
  String get cancelTripConfirm;

  /// No description provided for @markCompleted.
  ///
  /// In en, this message translates to:
  /// **'Mark as completed'**
  String get markCompleted;

  /// No description provided for @yes.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get yes;

  /// No description provided for @no.
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get no;

  /// No description provided for @errOwnTrip.
  ///
  /// In en, this message translates to:
  /// **'This is your own trip.'**
  String get errOwnTrip;

  /// No description provided for @errTripNotOpen.
  ///
  /// In en, this message translates to:
  /// **'This trip is no longer taking requests.'**
  String get errTripNotOpen;

  /// No description provided for @errOverCapacity.
  ///
  /// In en, this message translates to:
  /// **'Not enough space left in the vehicle.'**
  String get errOverCapacity;

  /// No description provided for @errNotAllowed.
  ///
  /// In en, this message translates to:
  /// **'You are not allowed to do that.'**
  String get errNotAllowed;

  /// No description provided for @errTripClosed.
  ///
  /// In en, this message translates to:
  /// **'This trip is closed.'**
  String get errTripClosed;

  /// No description provided for @errNotFound.
  ///
  /// In en, this message translates to:
  /// **'Trip not found.'**
  String get errNotFound;

  /// No description provided for @youTag.
  ///
  /// In en, this message translates to:
  /// **'you'**
  String get youTag;

  /// No description provided for @tripHappenedQ.
  ///
  /// In en, this message translates to:
  /// **'Did this trip happen?'**
  String get tripHappenedQ;

  /// No description provided for @pricesTitle.
  ///
  /// In en, this message translates to:
  /// **'Mandi prices'**
  String get pricesTitle;

  /// No description provided for @allVarieties.
  ///
  /// In en, this message translates to:
  /// **'All varieties'**
  String get allVarieties;

  /// No description provided for @sortNearest.
  ///
  /// In en, this message translates to:
  /// **'Nearest'**
  String get sortNearest;

  /// No description provided for @sortHighest.
  ///
  /// In en, this message translates to:
  /// **'Highest price'**
  String get sortHighest;

  /// No description provided for @freshToday.
  ///
  /// In en, this message translates to:
  /// **'today'**
  String get freshToday;

  /// No description provided for @freshYesterday.
  ///
  /// In en, this message translates to:
  /// **'yesterday'**
  String get freshYesterday;

  /// No description provided for @freshDaysOld.
  ///
  /// In en, this message translates to:
  /// **'{n} days old'**
  String freshDaysOld(int n);

  /// No description provided for @priceDate.
  ///
  /// In en, this message translates to:
  /// **'Price date: {date}'**
  String priceDate(String date);

  /// No description provided for @locationNotVerified.
  ///
  /// In en, this message translates to:
  /// **'location not verified'**
  String get locationNotVerified;

  /// No description provided for @varietyCount.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 variety} other{{n} varieties}}'**
  String varietyCount(int n);

  /// No description provided for @lastUpdatedOffline.
  ///
  /// In en, this message translates to:
  /// **'Last updated: {time} (offline)'**
  String lastUpdatedOffline(String time);

  /// No description provided for @lastUpdatedFailed.
  ///
  /// In en, this message translates to:
  /// **'Last updated: {time} (could not refresh)'**
  String lastUpdatedFailed(String time);

  /// No description provided for @noPricesNearby.
  ///
  /// In en, this message translates to:
  /// **'No prices in the last 14 days for this crop near you. Try \"All varieties\" or another crop.'**
  String get noPricesNearby;

  /// No description provided for @pricesNeedLocation.
  ///
  /// In en, this message translates to:
  /// **'Your location is not set, so distances are not shown. Add it in your profile.'**
  String get pricesNeedLocation;

  /// No description provided for @perQuintal.
  ///
  /// In en, this message translates to:
  /// **'per quintal'**
  String get perQuintal;

  /// No description provided for @minMaxRange.
  ///
  /// In en, this message translates to:
  /// **'Min–max {range}'**
  String minMaxRange(String range);

  /// No description provided for @openInMaps.
  ///
  /// In en, this message translates to:
  /// **'Open in maps'**
  String get openInMaps;

  /// No description provided for @latestPricesTitle.
  ///
  /// In en, this message translates to:
  /// **'Latest prices (all crops)'**
  String get latestPricesTitle;

  /// No description provided for @noPricesAtMandi.
  ///
  /// In en, this message translates to:
  /// **'No prices at this mandi in the last 14 days.'**
  String get noPricesAtMandi;

  /// No description provided for @chartTitle.
  ///
  /// In en, this message translates to:
  /// **'Last 30 days'**
  String get chartTitle;

  /// No description provided for @chartLegend.
  ///
  /// In en, this message translates to:
  /// **'Line = modal price · shaded band = min–max'**
  String get chartLegend;

  /// No description provided for @chartTapHint.
  ///
  /// In en, this message translates to:
  /// **'Tap a point to see that day\'s prices.'**
  String get chartTapHint;

  /// No description provided for @dayPrices.
  ///
  /// In en, this message translates to:
  /// **'{date}: modal {modal} · min–max {range}'**
  String dayPrices(String date, String modal, String range);

  /// No description provided for @varietyLabel.
  ///
  /// In en, this message translates to:
  /// **'Variety'**
  String get varietyLabel;

  /// No description provided for @todaysPricesTitle.
  ///
  /// In en, this message translates to:
  /// **'Today\'s prices for your crops'**
  String get todaysPricesTitle;

  /// No description provided for @nearestMandi.
  ///
  /// In en, this message translates to:
  /// **'Nearest: {mandi}'**
  String nearestMandi(String mandi);

  /// No description provided for @bestWithin.
  ///
  /// In en, this message translates to:
  /// **'Best within {km} km: {mandi}'**
  String bestWithin(int km, String mandi);

  /// No description provided for @noPricesWithin.
  ///
  /// In en, this message translates to:
  /// **'No prices within {km} km in the last 14 days.'**
  String noPricesWithin(int km);

  /// No description provided for @seeAllMandis.
  ///
  /// In en, this message translates to:
  /// **'See all mandis'**
  String get seeAllMandis;

  /// No description provided for @unverifiedSection.
  ///
  /// In en, this message translates to:
  /// **'Mandis without verified location ({n})'**
  String unverifiedSection(int n);

  /// No description provided for @radiusAll.
  ///
  /// In en, this message translates to:
  /// **'All AP+TS'**
  String get radiusAll;

  /// No description provided for @radiusWithin.
  ///
  /// In en, this message translates to:
  /// **'{km} km'**
  String radiusWithin(int km);

  /// No description provided for @sortLabel.
  ///
  /// In en, this message translates to:
  /// **'Sort'**
  String get sortLabel;

  /// No description provided for @distanceLabel.
  ///
  /// In en, this message translates to:
  /// **'Distance'**
  String get distanceLabel;

  /// No description provided for @noPricesInRadius.
  ///
  /// In en, this message translates to:
  /// **'No prices within {km} km in the last 14 days. Try a bigger distance.'**
  String noPricesInRadius(int km);

  /// No description provided for @offlineMode.
  ///
  /// In en, this message translates to:
  /// **'You are offline. Showing saved prices — they update when the internet is back.'**
  String get offlineMode;

  /// No description provided for @errFirstLoginOffline.
  ///
  /// In en, this message translates to:
  /// **'MandiMitra needs an internet connection for the first sign-in. Please turn on mobile data or Wi-Fi.'**
  String get errFirstLoginOffline;

  /// No description provided for @mandiNotCached.
  ///
  /// In en, this message translates to:
  /// **'Prices for this mandi aren\'t saved on your phone. Connect to the internet to load them.'**
  String get mandiNotCached;

  /// No description provided for @chartNotCached.
  ///
  /// In en, this message translates to:
  /// **'The 30-day chart for this variety isn\'t saved on your phone. Connect to the internet to load it.'**
  String get chartNotCached;

  /// No description provided for @searchNeedsInternet.
  ///
  /// In en, this message translates to:
  /// **'The mandi list isn\'t saved on your phone yet. Connect to the internet once to search mandis.'**
  String get searchNeedsInternet;

  /// No description provided for @refreshNeedsInternet.
  ///
  /// In en, this message translates to:
  /// **'No internet — showing saved prices. Refreshing needs an internet connection.'**
  String get refreshNeedsInternet;

  /// No description provided for @chartEmptyFor.
  ///
  /// In en, this message translates to:
  /// **'No {crop} prices at {mandi} in the last 30 days.'**
  String chartEmptyFor(String crop, String mandi);

  /// No description provided for @chipNoData.
  ///
  /// In en, this message translates to:
  /// **'no data'**
  String get chipNoData;

  /// No description provided for @compareTitle.
  ///
  /// In en, this message translates to:
  /// **'Compare mandis'**
  String get compareTitle;

  /// No description provided for @compareQuantityLabel.
  ///
  /// In en, this message translates to:
  /// **'Quantity (quintals)'**
  String get compareQuantityLabel;

  /// No description provided for @compareQuantityInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter quintals (more than 0)'**
  String get compareQuantityInvalid;

  /// No description provided for @compareEnterQuantity.
  ///
  /// In en, this message translates to:
  /// **'Enter the quantity to see your estimated net at each mandi.'**
  String get compareEnterQuantity;

  /// No description provided for @compareFrom.
  ///
  /// In en, this message translates to:
  /// **'From: {place}'**
  String compareFrom(String place);

  /// No description provided for @compareCurrentLocation.
  ///
  /// In en, this message translates to:
  /// **'current location'**
  String get compareCurrentLocation;

  /// No description provided for @compareUseProfileLocation.
  ///
  /// In en, this message translates to:
  /// **'Use my village'**
  String get compareUseProfileLocation;

  /// No description provided for @compareNeedLocation.
  ///
  /// In en, this message translates to:
  /// **'Your location is not set. Add it in your profile or use your current location.'**
  String get compareNeedLocation;

  /// No description provided for @compareGpsFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not get your current location.'**
  String get compareGpsFailed;

  /// No description provided for @compareTransport.
  ///
  /// In en, this message translates to:
  /// **'Transport'**
  String get compareTransport;

  /// No description provided for @transportFixed.
  ///
  /// In en, this message translates to:
  /// **'I\'ll enter transport cost'**
  String get transportFixed;

  /// No description provided for @transportShared.
  ///
  /// In en, this message translates to:
  /// **'I\'ll share a truck'**
  String get transportShared;

  /// No description provided for @transportSharedVehicle.
  ///
  /// In en, this message translates to:
  /// **'Vehicle to share'**
  String get transportSharedVehicle;

  /// No description provided for @fixedTransportLabel.
  ///
  /// In en, this message translates to:
  /// **'Transport cost (₹, total)'**
  String get fixedTransportLabel;

  /// No description provided for @fixedTransportInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter the transport cost in rupees'**
  String get fixedTransportInvalid;

  /// No description provided for @editCosts.
  ///
  /// In en, this message translates to:
  /// **'Edit costs'**
  String get editCosts;

  /// No description provided for @editCostsTitle.
  ///
  /// In en, this message translates to:
  /// **'Selling costs'**
  String get editCostsTitle;

  /// No description provided for @costsPlaceholderNote.
  ///
  /// In en, this message translates to:
  /// **'Placeholder values — edit to match your mandi.'**
  String get costsPlaceholderNote;

  /// No description provided for @costCommission.
  ///
  /// In en, this message translates to:
  /// **'Commission (%)'**
  String get costCommission;

  /// No description provided for @costMarketFee.
  ///
  /// In en, this message translates to:
  /// **'Market fee (%)'**
  String get costMarketFee;

  /// No description provided for @costHamali.
  ///
  /// In en, this message translates to:
  /// **'Hamali / loading (₹ per quintal)'**
  String get costHamali;

  /// No description provided for @costWeighing.
  ///
  /// In en, this message translates to:
  /// **'Weighing (₹ per quintal)'**
  String get costWeighing;

  /// No description provided for @costMisc.
  ///
  /// In en, this message translates to:
  /// **'Other charges (₹ per quintal)'**
  String get costMisc;

  /// No description provided for @costRatePerKm.
  ///
  /// In en, this message translates to:
  /// **'{vehicle}: rate (₹ per km)'**
  String costRatePerKm(String vehicle);

  /// No description provided for @costDefault.
  ///
  /// In en, this message translates to:
  /// **'Default: {value}'**
  String costDefault(String value);

  /// No description provided for @costsReset.
  ///
  /// In en, this message translates to:
  /// **'Reset to defaults'**
  String get costsReset;

  /// No description provided for @costInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a number, 0 or more'**
  String get costInvalid;

  /// No description provided for @costPctTooHigh.
  ///
  /// In en, this message translates to:
  /// **'At most 20%'**
  String get costPctTooHigh;

  /// No description provided for @estimateNote.
  ///
  /// In en, this message translates to:
  /// **'Estimate only. Final amount depends on grade, weighing, deductions and buyer offers.'**
  String get estimateNote;

  /// No description provided for @bestReturn.
  ///
  /// In en, this message translates to:
  /// **'Best estimated return: {mandi}, {amount} more than {nearest}'**
  String bestReturn(String mandi, String amount, String nearest);

  /// No description provided for @bestIsNearest.
  ///
  /// In en, this message translates to:
  /// **'Best estimated return: {mandi}, the nearest mandi'**
  String bestIsNearest(String mandi);

  /// No description provided for @moreThanNearest.
  ///
  /// In en, this message translates to:
  /// **'{amount} more than nearest'**
  String moreThanNearest(String amount);

  /// No description provided for @lessThanNearest.
  ///
  /// In en, this message translates to:
  /// **'{amount} less than nearest'**
  String lessThanNearest(String amount);

  /// No description provided for @sameAsNearest.
  ///
  /// In en, this message translates to:
  /// **'Same as nearest'**
  String get sameAsNearest;

  /// No description provided for @nearestChip.
  ///
  /// In en, this message translates to:
  /// **'Nearest'**
  String get nearestChip;

  /// No description provided for @extraTravel.
  ///
  /// In en, this message translates to:
  /// **'{time} more travel'**
  String extraTravel(String time);

  /// No description provided for @durationHoursMinutes.
  ///
  /// In en, this message translates to:
  /// **'{h} h {m} min'**
  String durationHoursMinutes(int h, int m);

  /// No description provided for @durationMinutes.
  ///
  /// In en, this message translates to:
  /// **'{m} min'**
  String durationMinutes(int m);

  /// No description provided for @roadDistance.
  ///
  /// In en, this message translates to:
  /// **'{km} km'**
  String roadDistance(String km);

  /// No description provided for @approxDistance.
  ///
  /// In en, this message translates to:
  /// **'{km} km (approx.)'**
  String approxDistance(String km);

  /// No description provided for @netEstimated.
  ///
  /// In en, this message translates to:
  /// **'Estimated net'**
  String get netEstimated;

  /// No description provided for @netPerQuintal.
  ///
  /// In en, this message translates to:
  /// **'{amount} per quintal'**
  String netPerQuintal(String amount);

  /// No description provided for @priceOn.
  ///
  /// In en, this message translates to:
  /// **'{price}/q · {date}'**
  String priceOn(String price, String date);

  /// No description provided for @priceAgeWarning.
  ///
  /// In en, this message translates to:
  /// **'{days} days old'**
  String priceAgeWarning(int days);

  /// No description provided for @netRange.
  ///
  /// In en, this message translates to:
  /// **'Could be {low} – {high} depending on grade (from min/max price)'**
  String netRange(String low, String high);

  /// No description provided for @withOwnVehicle.
  ///
  /// In en, this message translates to:
  /// **'Hiring the whole vehicle: {amount}'**
  String withOwnVehicle(String amount);

  /// No description provided for @showBreakdown.
  ///
  /// In en, this message translates to:
  /// **'Show breakdown'**
  String get showBreakdown;

  /// No description provided for @hideBreakdown.
  ///
  /// In en, this message translates to:
  /// **'Hide breakdown'**
  String get hideBreakdown;

  /// No description provided for @bdGross.
  ///
  /// In en, this message translates to:
  /// **'Sale value ({qty} q × {price})'**
  String bdGross(String qty, String price);

  /// No description provided for @bdTransportTrips.
  ///
  /// In en, this message translates to:
  /// **'Transport ({n} trips)'**
  String bdTransportTrips(int n);

  /// No description provided for @bdTransportOneTrip.
  ///
  /// In en, this message translates to:
  /// **'Transport (1 trip)'**
  String get bdTransportOneTrip;

  /// No description provided for @bdTransportShared.
  ///
  /// In en, this message translates to:
  /// **'Transport (your share)'**
  String get bdTransportShared;

  /// No description provided for @bdTransportFixed.
  ///
  /// In en, this message translates to:
  /// **'Transport (your amount)'**
  String get bdTransportFixed;

  /// No description provided for @bdHamali.
  ///
  /// In en, this message translates to:
  /// **'Hamali / loading'**
  String get bdHamali;

  /// No description provided for @bdWeighing.
  ///
  /// In en, this message translates to:
  /// **'Weighing'**
  String get bdWeighing;

  /// No description provided for @bdMisc.
  ///
  /// In en, this message translates to:
  /// **'Other charges'**
  String get bdMisc;

  /// No description provided for @bdCommission.
  ///
  /// In en, this message translates to:
  /// **'Commission ({pct}%)'**
  String bdCommission(String pct);

  /// No description provided for @bdMarketFee.
  ///
  /// In en, this message translates to:
  /// **'Market fee ({pct}%)'**
  String bdMarketFee(String pct);

  /// No description provided for @bdNet.
  ///
  /// In en, this message translates to:
  /// **'Net'**
  String get bdNet;

  /// No description provided for @findSharedTruck.
  ///
  /// In en, this message translates to:
  /// **'Find a shared truck to this mandi'**
  String get findSharedTruck;

  /// No description provided for @noRecentTitle.
  ///
  /// In en, this message translates to:
  /// **'No recent price (not included)'**
  String get noRecentTitle;

  /// No description provided for @noRecentLast.
  ///
  /// In en, this message translates to:
  /// **'last price {date}'**
  String noRecentLast(String date);

  /// No description provided for @compareDistanceNote.
  ///
  /// In en, this message translates to:
  /// **'Road distances from OpenRouteService. \"approx.\" = straight line × 1.3.'**
  String get compareDistanceNote;

  /// No description provided for @costRateNote.
  ///
  /// In en, this message translates to:
  /// **'Rate is per km from your village to the mandi (one way). The empty return trip is included in the rate.'**
  String get costRateNote;

  /// No description provided for @travelByVehicle.
  ///
  /// In en, this message translates to:
  /// **'about {time} by {vehicle}'**
  String travelByVehicle(String time, String vehicle);

  /// No description provided for @travelByRoad.
  ///
  /// In en, this message translates to:
  /// **'about {time} by road'**
  String travelByRoad(String time);

  /// No description provided for @durationHours.
  ///
  /// In en, this message translates to:
  /// **'{h} h'**
  String durationHours(int h);

  /// No description provided for @sharedTotalLoad.
  ///
  /// In en, this message translates to:
  /// **'Total load in the vehicle (q)'**
  String get sharedTotalLoad;

  /// No description provided for @sharedTotalLoadDefault.
  ///
  /// In en, this message translates to:
  /// **'Default: {qty} q (vehicle full)'**
  String sharedTotalLoadDefault(String qty);

  /// No description provided for @loadBelowQuantity.
  ///
  /// In en, this message translates to:
  /// **'Must be at least your {qty} q'**
  String loadBelowQuantity(String qty);

  /// No description provided for @sharedShareNote.
  ///
  /// In en, this message translates to:
  /// **'Your share assumes {total} q in total. If fewer farmers join, your share is higher.'**
  String sharedShareNote(String total);

  /// No description provided for @quoteAdd.
  ///
  /// In en, this message translates to:
  /// **'I have a quote for this mandi'**
  String get quoteAdd;

  /// No description provided for @quoteEdit.
  ///
  /// In en, this message translates to:
  /// **'Change my quote'**
  String get quoteEdit;

  /// No description provided for @quoteTitle.
  ///
  /// In en, this message translates to:
  /// **'Driver\'s quote to {mandi}'**
  String quoteTitle(String mandi);

  /// No description provided for @quotePrice.
  ///
  /// In en, this message translates to:
  /// **'Total transport price (₹)'**
  String get quotePrice;

  /// No description provided for @quotePriceInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter the price in rupees'**
  String get quotePriceInvalid;

  /// No description provided for @quoteSharedHint.
  ///
  /// In en, this message translates to:
  /// **'You share this vehicle: your part = price × your q ÷ total load.'**
  String get quoteSharedHint;

  /// No description provided for @quoteRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove quote'**
  String get quoteRemove;

  /// No description provided for @quoteUsed.
  ///
  /// In en, this message translates to:
  /// **'Your quote: {amount}'**
  String quoteUsed(String amount);

  /// No description provided for @quoteUsedShare.
  ///
  /// In en, this message translates to:
  /// **'Your quote: {amount}, your share {share}'**
  String quoteUsedShare(String amount, String share);

  /// No description provided for @bdTransportQuote.
  ///
  /// In en, this message translates to:
  /// **'Transport (your quote)'**
  String get bdTransportQuote;

  /// No description provided for @bdTransportQuoteShare.
  ///
  /// In en, this message translates to:
  /// **'Transport (your share of your quote)'**
  String get bdTransportQuoteShare;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @addSale.
  ///
  /// In en, this message translates to:
  /// **'Add sale'**
  String get addSale;

  /// No description provided for @allCrops.
  ///
  /// In en, this message translates to:
  /// **'All crops'**
  String get allCrops;

  /// No description provided for @checkOfferButton.
  ///
  /// In en, this message translates to:
  /// **'Check an offer'**
  String get checkOfferButton;

  /// No description provided for @checkOfferHere.
  ///
  /// In en, this message translates to:
  /// **'Check a trader\'s offer here'**
  String get checkOfferHere;

  /// No description provided for @checkOfferTitle.
  ///
  /// In en, this message translates to:
  /// **'Check an offer'**
  String get checkOfferTitle;

  /// No description provided for @clear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clear;

  /// No description provided for @dedCommission.
  ///
  /// In en, this message translates to:
  /// **'Commission'**
  String get dedCommission;

  /// No description provided for @dedHamali.
  ///
  /// In en, this message translates to:
  /// **'Hamali (loading)'**
  String get dedHamali;

  /// No description provided for @dedOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get dedOther;

  /// No description provided for @dedWeighing.
  ///
  /// In en, this message translates to:
  /// **'Weighing'**
  String get dedWeighing;

  /// No description provided for @deductionAdd.
  ///
  /// In en, this message translates to:
  /// **'Add deduction'**
  String get deductionAdd;

  /// No description provided for @deductionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Deductions'**
  String get deductionsTitle;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @diffLessPerQ.
  ///
  /// In en, this message translates to:
  /// **'{per} less per quintal'**
  String diffLessPerQ(String per);

  /// No description provided for @diffLessTotal.
  ///
  /// In en, this message translates to:
  /// **'{per} less per quintal = {total} less for {q} q'**
  String diffLessTotal(String per, String total, String q);

  /// No description provided for @diffMorePerQ.
  ///
  /// In en, this message translates to:
  /// **'{per} more per quintal'**
  String diffMorePerQ(String per);

  /// No description provided for @diffMoreTotal.
  ///
  /// In en, this message translates to:
  /// **'{per} more per quintal = {total} more for {q} q'**
  String diffMoreTotal(String per, String total, String q);

  /// No description provided for @diffSame.
  ///
  /// In en, this message translates to:
  /// **'Same as the modal price'**
  String get diffSame;

  /// No description provided for @filterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get filterAll;

  /// No description provided for @gradeDiffers.
  ///
  /// In en, this message translates to:
  /// **'Your grade differs from the reference grade ({grade}). Grade affects price.'**
  String gradeDiffers(String grade);

  /// No description provided for @homeOfferHint.
  ///
  /// In en, this message translates to:
  /// **'Compare a trader\'s price with recent mandi prices.'**
  String get homeOfferHint;

  /// No description provided for @homeOfferQuestion.
  ///
  /// In en, this message translates to:
  /// **'Got an offer from a trader?'**
  String get homeOfferQuestion;

  /// No description provided for @markPaid.
  ///
  /// In en, this message translates to:
  /// **'Mark as paid'**
  String get markPaid;

  /// No description provided for @nearbyMedian.
  ///
  /// In en, this message translates to:
  /// **'Nearby mandis (50 km): middle price {price} ({count, plural, =1{1 mandi} other{{count} mandis}})'**
  String nearbyMedian(String price, int count);

  /// No description provided for @nearbyNone.
  ///
  /// In en, this message translates to:
  /// **'No other mandi within 50 km has a recent price.'**
  String get nearbyNone;

  /// No description provided for @noMandiMatch.
  ///
  /// In en, this message translates to:
  /// **'No mandi matches.'**
  String get noMandiMatch;

  /// No description provided for @noRecentPriceHere.
  ///
  /// In en, this message translates to:
  /// **'No recent price for this variety here'**
  String get noRecentPriceHere;

  /// No description provided for @noRecentPriceNearby.
  ///
  /// In en, this message translates to:
  /// **'No mandi near you has a recent price for this variety. Choose a mandi to compare.'**
  String get noRecentPriceNearby;

  /// No description provided for @notSynced.
  ///
  /// In en, this message translates to:
  /// **'Not synced yet'**
  String get notSynced;

  /// No description provided for @notSyncedCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 record} other{{count} records}} not synced yet: saved on this phone, will upload when online.'**
  String notSyncedCount(int count);

  /// No description provided for @offerChecklist.
  ///
  /// In en, this message translates to:
  /// **'Before deciding, check grade, moisture, weighing, deductions and payment terms.'**
  String get offerChecklist;

  /// No description provided for @offerEnterPrice.
  ///
  /// In en, this message translates to:
  /// **'Enter the trader\'s offer to compare.'**
  String get offerEnterPrice;

  /// No description provided for @offerGrade.
  ///
  /// In en, this message translates to:
  /// **'Grade (optional)'**
  String get offerGrade;

  /// No description provided for @offerInfoOnly.
  ///
  /// In en, this message translates to:
  /// **'This is price information, not advice. The decision is yours.'**
  String get offerInfoOnly;

  /// No description provided for @offerMandi.
  ///
  /// In en, this message translates to:
  /// **'Mandi: {name}'**
  String offerMandi(String name);

  /// No description provided for @offerOfflinePrices.
  ///
  /// In en, this message translates to:
  /// **'Offline: using saved prices.'**
  String get offerOfflinePrices;

  /// No description provided for @offerPriceLabel.
  ///
  /// In en, this message translates to:
  /// **'Trader\'s offer (₹ per quintal)'**
  String get offerPriceLabel;

  /// No description provided for @offerQuantity.
  ///
  /// In en, this message translates to:
  /// **'Quantity (quintals)'**
  String get offerQuantity;

  /// No description provided for @overdue.
  ///
  /// In en, this message translates to:
  /// **'Overdue'**
  String get overdue;

  /// No description provided for @overdueCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 sale} other{{count} sales}} with payment overdue'**
  String overdueCount(int count);

  /// No description provided for @overdueSince.
  ///
  /// In en, this message translates to:
  /// **'Overdue since {date}'**
  String overdueSince(String date);

  /// No description provided for @partPayment.
  ///
  /// In en, this message translates to:
  /// **'Record part payment'**
  String get partPayment;

  /// No description provided for @partPaymentAmount.
  ///
  /// In en, this message translates to:
  /// **'Amount received now'**
  String get partPaymentAmount;

  /// No description provided for @partPaymentTitle.
  ///
  /// In en, this message translates to:
  /// **'Part payment'**
  String get partPaymentTitle;

  /// No description provided for @payPaid.
  ///
  /// In en, this message translates to:
  /// **'Paid'**
  String get payPaid;

  /// No description provided for @payPartial.
  ///
  /// In en, this message translates to:
  /// **'Partial'**
  String get payPartial;

  /// No description provided for @payPending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get payPending;

  /// No description provided for @paymentTitle.
  ///
  /// In en, this message translates to:
  /// **'Payment'**
  String get paymentTitle;

  /// No description provided for @pickMandi.
  ///
  /// In en, this message translates to:
  /// **'Choose mandi'**
  String get pickMandi;

  /// No description provided for @recordOffer.
  ///
  /// In en, this message translates to:
  /// **'Record this offer / sale'**
  String get recordOffer;

  /// No description provided for @refAt.
  ///
  /// In en, this message translates to:
  /// **'at {mandi} ({variety}, {grade})'**
  String refAt(String mandi, String variety, String grade);

  /// No description provided for @refModal.
  ///
  /// In en, this message translates to:
  /// **'Usual (modal) price: {price}'**
  String refModal(String price);

  /// No description provided for @refRange.
  ///
  /// In en, this message translates to:
  /// **'Lowest – highest: {range}'**
  String refRange(String range);

  /// No description provided for @refStale.
  ///
  /// In en, this message translates to:
  /// **'Price from {date}: prices may have changed.'**
  String refStale(String date);

  /// No description provided for @remove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get remove;

  /// No description provided for @saleAmountPaid.
  ///
  /// In en, this message translates to:
  /// **'Amount received so far'**
  String get saleAmountPaid;

  /// No description provided for @saleBalance.
  ///
  /// In en, this message translates to:
  /// **'Still to get: {amount}'**
  String saleBalance(String amount);

  /// No description provided for @saleCrop.
  ///
  /// In en, this message translates to:
  /// **'Crop'**
  String get saleCrop;

  /// No description provided for @saleDateLabel.
  ///
  /// In en, this message translates to:
  /// **'Date: {date}'**
  String saleDateLabel(String date);

  /// No description provided for @saleDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'This removes the record from this phone and your account.'**
  String get saleDeleteBody;

  /// No description provided for @saleDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this record?'**
  String get saleDeleteTitle;

  /// No description provided for @saleDue.
  ///
  /// In en, this message translates to:
  /// **'Payment due: {date}'**
  String saleDue(String date);

  /// No description provided for @saleDueNone.
  ///
  /// In en, this message translates to:
  /// **'Payment due date (optional)'**
  String get saleDueNone;

  /// No description provided for @saleEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit record'**
  String get saleEditTitle;

  /// No description provided for @saleFinalPrice.
  ///
  /// In en, this message translates to:
  /// **'Final price (₹ per quintal)'**
  String get saleFinalPrice;

  /// No description provided for @saleFinalRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter the final price'**
  String get saleFinalRequired;

  /// No description provided for @saleFixErrors.
  ///
  /// In en, this message translates to:
  /// **'Please fix the marked fields.'**
  String get saleFixErrors;

  /// No description provided for @saleMandiText.
  ///
  /// In en, this message translates to:
  /// **'Mandi not in the list? Type its name'**
  String get saleMandiText;

  /// No description provided for @saleNet.
  ///
  /// In en, this message translates to:
  /// **'Net: {net} ({gross} − {ded} deductions)'**
  String saleNet(String net, String gross, String ded);

  /// No description provided for @saleNetShort.
  ///
  /// In en, this message translates to:
  /// **'Net {amount}'**
  String saleNetShort(String amount);

  /// No description provided for @saleNetUnknown.
  ///
  /// In en, this message translates to:
  /// **'Net: enter quantity and final price'**
  String get saleNetUnknown;

  /// No description provided for @saleNewTitle.
  ///
  /// In en, this message translates to:
  /// **'Record offer / sale'**
  String get saleNewTitle;

  /// No description provided for @saleNotes.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get saleNotes;

  /// No description provided for @salePaidInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid amount'**
  String get salePaidInvalid;

  /// No description provided for @salePaidTooMuch.
  ///
  /// In en, this message translates to:
  /// **'More than the net amount'**
  String get salePaidTooMuch;

  /// No description provided for @saleQtyRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter quantity in quintals'**
  String get saleQtyRequired;

  /// No description provided for @saleReference.
  ///
  /// In en, this message translates to:
  /// **'Mandi price when checked: {price} ({date})'**
  String saleReference(String price, String date);

  /// No description provided for @saleSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved on this phone.'**
  String get saleSaved;

  /// No description provided for @saleTrader.
  ///
  /// In en, this message translates to:
  /// **'Trader name'**
  String get saleTrader;

  /// No description provided for @saleTraderPrivate.
  ///
  /// In en, this message translates to:
  /// **'Optional. Only you can see this.'**
  String get saleTraderPrivate;

  /// No description provided for @saleVariety.
  ///
  /// In en, this message translates to:
  /// **'Variety'**
  String get saleVariety;

  /// No description provided for @salesEmpty.
  ///
  /// In en, this message translates to:
  /// **'No sales yet. Check an offer or add a sale.'**
  String get salesEmpty;

  /// No description provided for @salesNoneForFilter.
  ///
  /// In en, this message translates to:
  /// **'Nothing matches this filter.'**
  String get salesNoneForFilter;

  /// No description provided for @seasonKharif.
  ///
  /// In en, this message translates to:
  /// **'Kharif {year}'**
  String seasonKharif(String year);

  /// No description provided for @seasonRabi.
  ///
  /// In en, this message translates to:
  /// **'Rabi {year}'**
  String seasonRabi(String year);

  /// No description provided for @seasonSummer.
  ///
  /// In en, this message translates to:
  /// **'Summer {year}'**
  String seasonSummer(String year);

  /// No description provided for @seasonPending.
  ///
  /// In en, this message translates to:
  /// **'Pending dues'**
  String get seasonPending;

  /// No description provided for @seasonQtySold.
  ///
  /// In en, this message translates to:
  /// **'Quantity sold'**
  String get seasonQtySold;

  /// No description provided for @seasonReceived.
  ///
  /// In en, this message translates to:
  /// **'Total received'**
  String get seasonReceived;

  /// No description provided for @share.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get share;

  /// No description provided for @shareDate.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get shareDate;

  /// No description provided for @shareFinalPrice.
  ///
  /// In en, this message translates to:
  /// **'Price'**
  String get shareFinalPrice;

  /// No description provided for @shareIncludeTrader.
  ///
  /// In en, this message translates to:
  /// **'Include trader name'**
  String get shareIncludeTrader;

  /// No description provided for @shareIntro.
  ///
  /// In en, this message translates to:
  /// **'Share a short summary (WhatsApp etc.).'**
  String get shareIntro;

  /// No description provided for @shareMandi.
  ///
  /// In en, this message translates to:
  /// **'Mandi'**
  String get shareMandi;

  /// No description provided for @shareNet.
  ///
  /// In en, this message translates to:
  /// **'Net received'**
  String get shareNet;

  /// No description provided for @shareOfferPrice.
  ///
  /// In en, this message translates to:
  /// **'Offer'**
  String get shareOfferPrice;

  /// No description provided for @sharePayment.
  ///
  /// In en, this message translates to:
  /// **'Payment'**
  String get sharePayment;

  /// No description provided for @shareQuantity.
  ///
  /// In en, this message translates to:
  /// **'Quantity'**
  String get shareQuantity;

  /// No description provided for @shareSummary.
  ///
  /// In en, this message translates to:
  /// **'Share summary'**
  String get shareSummary;

  /// No description provided for @shareTitle.
  ///
  /// In en, this message translates to:
  /// **'MandiMitra – sale summary'**
  String get shareTitle;

  /// No description provided for @stageOffer.
  ///
  /// In en, this message translates to:
  /// **'Offer'**
  String get stageOffer;

  /// No description provided for @stageSold.
  ///
  /// In en, this message translates to:
  /// **'Sold'**
  String get stageSold;

  /// No description provided for @syncLater.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t upload now. Saved on this phone; will retry when online.'**
  String get syncLater;

  /// No description provided for @syncNow.
  ///
  /// In en, this message translates to:
  /// **'Sync now'**
  String get syncNow;

  /// No description provided for @trendDown.
  ///
  /// In en, this message translates to:
  /// **'Last 7 days: down {amount}'**
  String trendDown(String amount);

  /// No description provided for @trendFlat.
  ///
  /// In en, this message translates to:
  /// **'Last 7 days: steady'**
  String get trendFlat;

  /// No description provided for @trendUp.
  ///
  /// In en, this message translates to:
  /// **'Last 7 days: up {amount}'**
  String trendUp(String amount);

  /// No description provided for @unitQ.
  ///
  /// In en, this message translates to:
  /// **'q'**
  String get unitQ;

  /// No description provided for @verdictBelowTypical.
  ///
  /// In en, this message translates to:
  /// **'Below typical'**
  String get verdictBelowTypical;

  /// No description provided for @verdictFair.
  ///
  /// In en, this message translates to:
  /// **'Fair or better'**
  String get verdictFair;

  /// No description provided for @verdictSlightlyBelow.
  ///
  /// In en, this message translates to:
  /// **'Slightly below'**
  String get verdictSlightlyBelow;

  /// No description provided for @verdictVeryLow.
  ///
  /// In en, this message translates to:
  /// **'Very low: below the lowest price recorded'**
  String get verdictVeryLow;

  /// No description provided for @netChangedAsk.
  ///
  /// In en, this message translates to:
  /// **'Net changed to {amount}. Update amount received to match?'**
  String netChangedAsk(String amount);

  /// No description provided for @signOutUnsynced.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 sale isn\'t} other{{count} sales aren\'t}} saved online yet. Connect to the internet first, or sign out anyway (they\'ll be deleted).'**
  String signOutUnsynced(int count);

  /// No description provided for @signOutAnyway.
  ///
  /// In en, this message translates to:
  /// **'Sign out anyway'**
  String get signOutAnyway;

  /// No description provided for @fcTitle.
  ///
  /// In en, this message translates to:
  /// **'Sell now or wait?'**
  String get fcTitle;

  /// No description provided for @fcLatestPrice.
  ///
  /// In en, this message translates to:
  /// **'Latest price {price} ({date})'**
  String fcLatestPrice(String price, String date);

  /// No description provided for @fcInDays.
  ///
  /// In en, this message translates to:
  /// **'{days, plural, =1{Tomorrow} other{In {days} days}}'**
  String fcInDays(int days);

  /// No description provided for @fcRange.
  ///
  /// In en, this message translates to:
  /// **'{low} – {high}'**
  String fcRange(String low, String high);

  /// No description provided for @fcMiddle.
  ///
  /// In en, this message translates to:
  /// **'middle {mid}'**
  String fcMiddle(String mid);

  /// No description provided for @fcTested.
  ///
  /// In en, this message translates to:
  /// **'Model tested on the last 6 months: typical error ±{error}/q ({pct}% of the time the real price fell inside this range)'**
  String fcTested(String error, String pct);

  /// No description provided for @fcWaitMayHelp.
  ///
  /// In en, this message translates to:
  /// **'Waiting may help: about +{amount} {days, plural, =1{by tomorrow} other{in {days} days}} (not certain)'**
  String fcWaitMayHelp(String amount, int days);

  /// No description provided for @fcSellReasonable.
  ///
  /// In en, this message translates to:
  /// **'Selling now looks reasonable'**
  String get fcSellReasonable;

  /// No description provided for @fcUncertain.
  ///
  /// In en, this message translates to:
  /// **'Uncertain — prices could go either way'**
  String get fcUncertain;

  /// No description provided for @fcSellNowMoney.
  ///
  /// In en, this message translates to:
  /// **'Selling now — you need the money now'**
  String get fcSellNowMoney;

  /// No description provided for @fcRangeOnly.
  ///
  /// In en, this message translates to:
  /// **'Likely range only — no clear up or down trend'**
  String get fcRangeOnly;

  /// No description provided for @fcNoForecastShort.
  ///
  /// In en, this message translates to:
  /// **'No reliable forecast'**
  String get fcNoForecastShort;

  /// No description provided for @fcDisclaimer.
  ///
  /// In en, this message translates to:
  /// **'Price forecasts are estimates, not guarantees. Decide based on your own situation.'**
  String get fcDisclaimer;

  /// No description provided for @fcSpoilageWarning.
  ///
  /// In en, this message translates to:
  /// **'{crop} spoils quickly. Even a few days of waiting can cost weight and quality.'**
  String fcSpoilageWarning(String crop);

  /// No description provided for @fcPerQuintal.
  ///
  /// In en, this message translates to:
  /// **'{amount} per quintal'**
  String fcPerQuintal(String amount);

  /// No description provided for @fcGainLine.
  ///
  /// In en, this message translates to:
  /// **'After holding costs ({cost}): {amount}'**
  String fcGainLine(String cost, String amount);

  /// No description provided for @fcHoldingCosts.
  ///
  /// In en, this message translates to:
  /// **'Holding costs'**
  String get fcHoldingCosts;

  /// No description provided for @fcHoldingSummary.
  ///
  /// In en, this message translates to:
  /// **'Storage {storage}/q/day · spoilage {pct}%/day'**
  String fcHoldingSummary(String storage, String pct);

  /// No description provided for @fcEditCosts.
  ///
  /// In en, this message translates to:
  /// **'Change holding costs'**
  String get fcEditCosts;

  /// No description provided for @fcStorageLabel.
  ///
  /// In en, this message translates to:
  /// **'Storage cost (₹ per quintal per day)'**
  String get fcStorageLabel;

  /// No description provided for @fcSpoilageLabel.
  ///
  /// In en, this message translates to:
  /// **'Spoilage (% of value lost per day)'**
  String get fcSpoilageLabel;

  /// No description provided for @fcNeedMoney.
  ///
  /// In en, this message translates to:
  /// **'I need the money now'**
  String get fcNeedMoney;

  /// No description provided for @fcDefaultsNote.
  ///
  /// In en, this message translates to:
  /// **'Starting values are rough guesses. Change them to your real costs.'**
  String get fcDefaultsNote;

  /// No description provided for @fcUseDefaults.
  ///
  /// In en, this message translates to:
  /// **'Use starting values'**
  String get fcUseDefaults;

  /// No description provided for @fcSavedForecast.
  ///
  /// In en, this message translates to:
  /// **'Saved forecast from {date} (no internet)'**
  String fcSavedForecast(String date);

  /// No description provided for @fcMadeOn.
  ///
  /// In en, this message translates to:
  /// **'Forecast made on {date}'**
  String fcMadeOn(String date);

  /// No description provided for @fcLegend.
  ///
  /// In en, this message translates to:
  /// **'Bar = likely range · dot = middle · line = latest price'**
  String get fcLegend;

  /// No description provided for @fcNotSaved.
  ///
  /// In en, this message translates to:
  /// **'Forecast not saved on this phone. Connect to the internet to load it.'**
  String get fcNotSaved;

  /// No description provided for @fcShowDetails.
  ///
  /// In en, this message translates to:
  /// **'Show forecast details'**
  String get fcShowDetails;

  /// No description provided for @fcHideDetails.
  ///
  /// In en, this message translates to:
  /// **'Hide forecast details'**
  String get fcHideDetails;

  /// No description provided for @fcLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Forecast could not be loaded. Please try again later.'**
  String get fcLoadFailed;

  /// No description provided for @fcReasonNotReliable.
  ///
  /// In en, this message translates to:
  /// **'No reliable forecast: our tests show {crop} prices can\'t be forecast reliably yet.'**
  String fcReasonNotReliable(String crop);

  /// No description provided for @fcReasonHistory.
  ///
  /// In en, this message translates to:
  /// **'No reliable forecast: not enough price history for {crop} at this mandi yet.'**
  String fcReasonHistory(String crop);

  /// No description provided for @fcReasonStale.
  ///
  /// In en, this message translates to:
  /// **'No reliable forecast: the last forecast here ({date}) is out of date — this mandi has not reported prices recently.'**
  String fcReasonStale(String date);

  /// No description provided for @fcReasonNoVariety.
  ///
  /// In en, this message translates to:
  /// **'No reliable forecast: no {crop} variety is known at this mandi.'**
  String fcReasonNoVariety(String crop);

  /// No description provided for @fcRowNotReliable.
  ///
  /// In en, this message translates to:
  /// **'No reliable forecast this far ahead'**
  String get fcRowNotReliable;

  /// No description provided for @fcHeadSellReasonable.
  ///
  /// In en, this message translates to:
  /// **'No clear benefit in waiting — selling now looks reasonable'**
  String get fcHeadSellReasonable;

  /// No description provided for @fcSteady.
  ///
  /// In en, this message translates to:
  /// **'Price has been steady at {price} recently; small changes are possible.'**
  String fcSteady(String price);

  /// No description provided for @compareNoneWithin.
  ///
  /// In en, this message translates to:
  /// **'No {crop} prices within {km} km in the last 14 days.'**
  String compareNoneWithin(String crop, int km);

  /// No description provided for @compareNoneAll.
  ///
  /// In en, this message translates to:
  /// **'No {crop} prices anywhere in AP or Telangana in the last 14 days.'**
  String compareNoneAll(String crop);

  /// No description provided for @compareFartherQ.
  ///
  /// In en, this message translates to:
  /// **'Compare farther mandis?'**
  String get compareFartherQ;

  /// No description provided for @compareWiden.
  ///
  /// In en, this message translates to:
  /// **'Show {range}'**
  String compareWiden(String range);

  /// No description provided for @alertsTitle.
  ///
  /// In en, this message translates to:
  /// **'Alerts'**
  String get alertsTitle;

  /// No description provided for @inboxTab.
  ///
  /// In en, this message translates to:
  /// **'Inbox'**
  String get inboxTab;

  /// No description provided for @myAlertsTab.
  ///
  /// In en, this message translates to:
  /// **'My price alerts'**
  String get myAlertsTab;

  /// No description provided for @notifSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Notification settings'**
  String get notifSettingsTitle;

  /// No description provided for @openInbox.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get openInbox;

  /// No description provided for @unreadCount.
  ///
  /// In en, this message translates to:
  /// **'{count} unread'**
  String unreadCount(int count);

  /// No description provided for @inboxEmpty.
  ///
  /// In en, this message translates to:
  /// **'No notifications yet. Price alerts, pooling replies and payment reminders will appear here.'**
  String get inboxEmpty;

  /// No description provided for @inboxToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get inboxToday;

  /// No description provided for @inboxYesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get inboxYesterday;

  /// No description provided for @markAllRead.
  ///
  /// In en, this message translates to:
  /// **'Mark all read'**
  String get markAllRead;

  /// No description provided for @inboxSaved.
  ///
  /// In en, this message translates to:
  /// **'Showing notifications saved on this phone.'**
  String get inboxSaved;

  /// No description provided for @rulesEmpty.
  ///
  /// In en, this message translates to:
  /// **'No price alerts yet. Add one and we\'ll tell you when the price is right.'**
  String get rulesEmpty;

  /// No description provided for @addAlert.
  ///
  /// In en, this message translates to:
  /// **'Add price alert'**
  String get addAlert;

  /// No description provided for @ruleLimitMsg.
  ///
  /// In en, this message translates to:
  /// **'You can have up to 10 alerts. Delete one to add another.'**
  String get ruleLimitMsg;

  /// No description provided for @ruleCount.
  ///
  /// In en, this message translates to:
  /// **'{count} of 10 alerts'**
  String ruleCount(int count);

  /// No description provided for @ruleAbove.
  ///
  /// In en, this message translates to:
  /// **'{crop} goes above {price}'**
  String ruleAbove(String crop, String price);

  /// No description provided for @ruleBelow.
  ///
  /// In en, this message translates to:
  /// **'{crop} goes below {price}'**
  String ruleBelow(String crop, String price);

  /// No description provided for @ruleChange.
  ///
  /// In en, this message translates to:
  /// **'{crop} changes by {pct}% or more'**
  String ruleChange(String crop, String pct);

  /// No description provided for @ruleAtMandi.
  ///
  /// In en, this message translates to:
  /// **'at {mandi}'**
  String ruleAtMandi(String mandi);

  /// No description provided for @ruleWithinKm.
  ///
  /// In en, this message translates to:
  /// **'any mandi within {km} km'**
  String ruleWithinKm(String km);

  /// No description provided for @ruleOnOff.
  ///
  /// In en, this message translates to:
  /// **'Alert on or off'**
  String get ruleOnOff;

  /// No description provided for @newAlertTitle.
  ///
  /// In en, this message translates to:
  /// **'New price alert'**
  String get newAlertTitle;

  /// No description provided for @editAlertTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit price alert'**
  String get editAlertTitle;

  /// No description provided for @ruleWhereLabel.
  ///
  /// In en, this message translates to:
  /// **'Where'**
  String get ruleWhereLabel;

  /// No description provided for @ruleOneMandi.
  ///
  /// In en, this message translates to:
  /// **'One mandi'**
  String get ruleOneMandi;

  /// No description provided for @ruleNearMe.
  ///
  /// In en, this message translates to:
  /// **'Any mandi near me'**
  String get ruleNearMe;

  /// No description provided for @ruleChooseMandi.
  ///
  /// In en, this message translates to:
  /// **'Choose mandi'**
  String get ruleChooseMandi;

  /// No description provided for @ruleChangeMandi.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get ruleChangeMandi;

  /// No description provided for @ruleWhenLabel.
  ///
  /// In en, this message translates to:
  /// **'Tell me when the price'**
  String get ruleWhenLabel;

  /// No description provided for @ruleTypeAbove.
  ///
  /// In en, this message translates to:
  /// **'Goes above'**
  String get ruleTypeAbove;

  /// No description provided for @ruleTypeBelow.
  ///
  /// In en, this message translates to:
  /// **'Goes below'**
  String get ruleTypeBelow;

  /// No description provided for @ruleTypeChange.
  ///
  /// In en, this message translates to:
  /// **'Changes by %'**
  String get ruleTypeChange;

  /// No description provided for @rulePriceField.
  ///
  /// In en, this message translates to:
  /// **'Price (₹ per quintal)'**
  String get rulePriceField;

  /// No description provided for @rulePctField.
  ///
  /// In en, this message translates to:
  /// **'Change (%)'**
  String get rulePctField;

  /// No description provided for @ruleAtThresholdNote.
  ///
  /// In en, this message translates to:
  /// **'An alert also comes when the price is exactly this amount.'**
  String get ruleAtThresholdNote;

  /// No description provided for @ruleChangeHint.
  ///
  /// In en, this message translates to:
  /// **'Compared with the previous price at that mandi, up or down.'**
  String get ruleChangeHint;

  /// No description provided for @ruleLatestPrice.
  ///
  /// In en, this message translates to:
  /// **'Latest price here: {price}'**
  String ruleLatestPrice(String price);

  /// No description provided for @ruleCheckedDaily.
  ///
  /// In en, this message translates to:
  /// **'We check prices every evening after the new prices come in.'**
  String get ruleCheckedDaily;

  /// No description provided for @ruleSave.
  ///
  /// In en, this message translates to:
  /// **'Save alert'**
  String get ruleSave;

  /// No description provided for @ruleDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete alert'**
  String get ruleDelete;

  /// No description provided for @ruleDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete this alert?'**
  String get ruleDeleteConfirm;

  /// No description provided for @ruleSaved.
  ///
  /// In en, this message translates to:
  /// **'Alert saved.'**
  String get ruleSaved;

  /// No description provided for @ruleSavedOffline.
  ///
  /// In en, this message translates to:
  /// **'Saved on this phone. It goes online when you\'re connected.'**
  String get ruleSavedOffline;

  /// No description provided for @errThresholdMissing.
  ///
  /// In en, this message translates to:
  /// **'Enter a number'**
  String get errThresholdMissing;

  /// No description provided for @errThresholdInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a number above 0'**
  String get errThresholdInvalid;

  /// No description provided for @errPriceTooHigh.
  ///
  /// In en, this message translates to:
  /// **'That price is too high'**
  String get errPriceTooHigh;

  /// No description provided for @errPctRange.
  ///
  /// In en, this message translates to:
  /// **'Enter 0.5 to 100'**
  String get errPctRange;

  /// No description provided for @errNeedWhere.
  ///
  /// In en, this message translates to:
  /// **'Choose a mandi or a distance'**
  String get errNeedWhere;

  /// No description provided for @errNeedLocation.
  ///
  /// In en, this message translates to:
  /// **'Add your village location in your profile to use \'near me\'.'**
  String get errNeedLocation;

  /// No description provided for @alertMeButton.
  ///
  /// In en, this message translates to:
  /// **'Alert me when price goes above/below…'**
  String get alertMeButton;

  /// No description provided for @alertMeTooltip.
  ///
  /// In en, this message translates to:
  /// **'Price alert for this mandi'**
  String get alertMeTooltip;

  /// No description provided for @prefPriceAlerts.
  ///
  /// In en, this message translates to:
  /// **'Price alerts'**
  String get prefPriceAlerts;

  /// No description provided for @prefPriceAlertsDesc.
  ///
  /// In en, this message translates to:
  /// **'When one of your price alerts matches.'**
  String get prefPriceAlertsDesc;

  /// No description provided for @prefDigest.
  ///
  /// In en, this message translates to:
  /// **'Best mandi today'**
  String get prefDigest;

  /// No description provided for @prefDigestDesc.
  ///
  /// In en, this message translates to:
  /// **'Each evening: best price within 100 km compared with your nearest mandi.'**
  String get prefDigestDesc;

  /// No description provided for @prefForecast.
  ///
  /// In en, this message translates to:
  /// **'Sell-or-wait estimates'**
  String get prefForecast;

  /// No description provided for @prefForecastDesc.
  ///
  /// In en, this message translates to:
  /// **'Only when waiting may help, for your crops within 100 km. Estimates, not promises.'**
  String get prefForecastDesc;

  /// No description provided for @prefPooling.
  ///
  /// In en, this message translates to:
  /// **'Truck pooling'**
  String get prefPooling;

  /// No description provided for @prefPoolingDesc.
  ///
  /// In en, this message translates to:
  /// **'Trip requests, replies and cancelled trips.'**
  String get prefPoolingDesc;

  /// No description provided for @prefPayments.
  ///
  /// In en, this message translates to:
  /// **'Payment reminders'**
  String get prefPayments;

  /// No description provided for @prefPaymentsDesc.
  ///
  /// In en, this message translates to:
  /// **'A day before the due date, then every 3 days while overdue.'**
  String get prefPaymentsDesc;

  /// No description provided for @prefOffNote.
  ///
  /// In en, this message translates to:
  /// **'A type that is off still goes to your inbox, without a sound.'**
  String get prefOffNote;

  /// No description provided for @quietHours.
  ///
  /// In en, this message translates to:
  /// **'Quiet hours'**
  String get quietHours;

  /// No description provided for @quietHoursDesc.
  ///
  /// In en, this message translates to:
  /// **'Price, estimate, best-mandi and busy-mandi messages wait in the inbox. Pooling and payments still ring.'**
  String get quietHoursDesc;

  /// No description provided for @quietFrom.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get quietFrom;

  /// No description provided for @quietTo.
  ///
  /// In en, this message translates to:
  /// **'To'**
  String get quietTo;

  /// No description provided for @pushBlocked.
  ///
  /// In en, this message translates to:
  /// **'Notifications are off for MandiMitra on this phone. Turn them on in phone Settings > Apps > MandiMitra > Notifications.'**
  String get pushBlocked;

  /// No description provided for @pushAllow.
  ///
  /// In en, this message translates to:
  /// **'Allow notifications'**
  String get pushAllow;

  /// No description provided for @settingsAlerts.
  ///
  /// In en, this message translates to:
  /// **'Price alerts & inbox'**
  String get settingsAlerts;

  /// No description provided for @channelPriceAlerts.
  ///
  /// In en, this message translates to:
  /// **'Price alerts'**
  String get channelPriceAlerts;

  /// No description provided for @channelPriceAlertsDesc.
  ///
  /// In en, this message translates to:
  /// **'Your price alerts'**
  String get channelPriceAlertsDesc;

  /// No description provided for @channelPooling.
  ///
  /// In en, this message translates to:
  /// **'Pooling'**
  String get channelPooling;

  /// No description provided for @channelPoolingDesc.
  ///
  /// In en, this message translates to:
  /// **'Trip requests and replies'**
  String get channelPoolingDesc;

  /// No description provided for @channelPayments.
  ///
  /// In en, this message translates to:
  /// **'Payments'**
  String get channelPayments;

  /// No description provided for @channelPaymentsDesc.
  ///
  /// In en, this message translates to:
  /// **'Payment due reminders'**
  String get channelPaymentsDesc;

  /// No description provided for @channelForecastDigest.
  ///
  /// In en, this message translates to:
  /// **'Forecast & digest'**
  String get channelForecastDigest;

  /// No description provided for @channelForecastDigestDesc.
  ///
  /// In en, this message translates to:
  /// **'Sell-or-wait estimates and best mandi today'**
  String get channelForecastDigestDesc;

  /// No description provided for @notifPriceAlertTitle.
  ///
  /// In en, this message translates to:
  /// **'{crop} price alert'**
  String notifPriceAlertTitle(String crop);

  /// No description provided for @notifPriceAbove.
  ///
  /// In en, this message translates to:
  /// **'{mandi}: {crop} {price}/q — at or above your {threshold}.'**
  String notifPriceAbove(
    String mandi,
    String crop,
    String price,
    String threshold,
  );

  /// No description provided for @notifPriceBelow.
  ///
  /// In en, this message translates to:
  /// **'{mandi}: {crop} {price}/q — at or below your {threshold}.'**
  String notifPriceBelow(
    String mandi,
    String crop,
    String price,
    String threshold,
  );

  /// No description provided for @notifPriceChangeTitle.
  ///
  /// In en, this message translates to:
  /// **'{crop} price change'**
  String notifPriceChangeTitle(String crop);

  /// No description provided for @notifPriceUp.
  ///
  /// In en, this message translates to:
  /// **'{mandi}: {crop} {price}/q, up {pct}% from {prev}.'**
  String notifPriceUp(
    String mandi,
    String crop,
    String price,
    String pct,
    String prev,
  );

  /// No description provided for @notifPriceDown.
  ///
  /// In en, this message translates to:
  /// **'{mandi}: {crop} {price}/q, down {pct}% from {prev}.'**
  String notifPriceDown(
    String mandi,
    String crop,
    String price,
    String pct,
    String prev,
  );

  /// No description provided for @notifMoreMandis.
  ///
  /// In en, this message translates to:
  /// **'(+{count} more mandis)'**
  String notifMoreMandis(int count);

  /// No description provided for @notifSummaryTitle.
  ///
  /// In en, this message translates to:
  /// **'More price alerts'**
  String get notifSummaryTitle;

  /// No description provided for @notifSummaryBody.
  ///
  /// In en, this message translates to:
  /// **'{count} more alerts matched today.'**
  String notifSummaryBody(int count);

  /// No description provided for @notifDigestTitle.
  ///
  /// In en, this message translates to:
  /// **'Best mandis today (within 100 km)'**
  String get notifDigestTitle;

  /// No description provided for @notifDigestLine.
  ///
  /// In en, this message translates to:
  /// **'{crop}: {best} {price} ({km} km); nearest {nearest} {nprice} ({nkm} km)'**
  String notifDigestLine(
    String crop,
    String best,
    String price,
    String km,
    String nearest,
    String nprice,
    String nkm,
  );

  /// No description provided for @notifDigestSame.
  ///
  /// In en, this message translates to:
  /// **'{crop}: nearest mandi {best} is best, {price} ({km} km)'**
  String notifDigestSame(String crop, String best, String price, String km);

  /// No description provided for @notifDigestNote.
  ///
  /// In en, this message translates to:
  /// **'After a rough transport cost estimate.'**
  String get notifDigestNote;

  /// No description provided for @notifForecastTitle.
  ///
  /// In en, this message translates to:
  /// **'Waiting may help (estimate)'**
  String get notifForecastTitle;

  /// No description provided for @notifForecastBody.
  ///
  /// In en, this message translates to:
  /// **'{crop} at {mandi}: price may be {low}–{high} in {days} days (estimate; today {today}). Not a guarantee.'**
  String notifForecastBody(
    String crop,
    String mandi,
    String low,
    String high,
    int days,
    String today,
  );

  /// No description provided for @notifPayDueTitle.
  ///
  /// In en, this message translates to:
  /// **'Payment due tomorrow'**
  String get notifPayDueTitle;

  /// No description provided for @notifPayDueTrader.
  ///
  /// In en, this message translates to:
  /// **'{trader} owes you {amount} for {crop} (due {date}).'**
  String notifPayDueTrader(
    String trader,
    String amount,
    String crop,
    String date,
  );

  /// No description provided for @notifPayDueNoTrader.
  ///
  /// In en, this message translates to:
  /// **'You are owed {amount} for {crop} (due {date}).'**
  String notifPayDueNoTrader(String amount, String crop, String date);

  /// No description provided for @notifPayOverdueTitle.
  ///
  /// In en, this message translates to:
  /// **'Payment overdue'**
  String get notifPayOverdueTitle;

  /// No description provided for @notifPayOverdueBody.
  ///
  /// In en, this message translates to:
  /// **'{amount} for {crop} is {days} days overdue (due {date}).'**
  String notifPayOverdueBody(String amount, String crop, int days, String date);

  /// No description provided for @notifTripRequestTitle.
  ///
  /// In en, this message translates to:
  /// **'New pooling request'**
  String get notifTripRequestTitle;

  /// No description provided for @notifTripRequestBody.
  ///
  /// In en, this message translates to:
  /// **'{name} wants to send {qty} q to {mandi} on {date}.'**
  String notifTripRequestBody(
    String name,
    String qty,
    String mandi,
    String date,
  );

  /// No description provided for @notifAcceptedTitle.
  ///
  /// In en, this message translates to:
  /// **'Request accepted'**
  String get notifAcceptedTitle;

  /// No description provided for @notifAcceptedBody.
  ///
  /// In en, this message translates to:
  /// **'{owner} will take your {qty} q to {mandi} on {date}.'**
  String notifAcceptedBody(String owner, String qty, String mandi, String date);

  /// No description provided for @notifRejectedTitle.
  ///
  /// In en, this message translates to:
  /// **'Request declined'**
  String get notifRejectedTitle;

  /// No description provided for @notifRejectedBody.
  ///
  /// In en, this message translates to:
  /// **'{owner} can\'t take your load to {mandi} on {date}.'**
  String notifRejectedBody(String owner, String mandi, String date);

  /// No description provided for @notifCancelledTitle.
  ///
  /// In en, this message translates to:
  /// **'Trip cancelled'**
  String get notifCancelledTitle;

  /// No description provided for @notifCancelledBody.
  ///
  /// In en, this message translates to:
  /// **'{owner} cancelled the trip to {mandi} on {date}.'**
  String notifCancelledBody(String owner, String mandi, String date);

  /// No description provided for @notifAFarmer.
  ///
  /// In en, this message translates to:
  /// **'A farmer'**
  String get notifAFarmer;

  /// No description provided for @notifTripOwner.
  ///
  /// In en, this message translates to:
  /// **'The trip owner'**
  String get notifTripOwner;

  /// No description provided for @notifUpdate.
  ///
  /// In en, this message translates to:
  /// **'New update'**
  String get notifUpdate;

  /// No description provided for @chartGrade.
  ///
  /// In en, this message translates to:
  /// **'Grade: {grade}'**
  String chartGrade(String grade);

  /// No description provided for @chartGradeMixed.
  ///
  /// In en, this message translates to:
  /// **'Grade: FAQ where reported, otherwise the median of grades'**
  String get chartGradeMixed;

  /// No description provided for @statusTitle.
  ///
  /// In en, this message translates to:
  /// **'Live status'**
  String get statusTitle;

  /// No description provided for @crowdLow.
  ///
  /// In en, this message translates to:
  /// **'Low crowd'**
  String get crowdLow;

  /// No description provided for @crowdMedium.
  ///
  /// In en, this message translates to:
  /// **'Medium crowd'**
  String get crowdMedium;

  /// No description provided for @crowdHigh.
  ///
  /// In en, this message translates to:
  /// **'High crowd'**
  String get crowdHigh;

  /// No description provided for @crowdVeryHigh.
  ///
  /// In en, this message translates to:
  /// **'Very high crowd'**
  String get crowdVeryHigh;

  /// No description provided for @crowdChoiceLow.
  ///
  /// In en, this message translates to:
  /// **'Low'**
  String get crowdChoiceLow;

  /// No description provided for @crowdChoiceMedium.
  ///
  /// In en, this message translates to:
  /// **'Medium'**
  String get crowdChoiceMedium;

  /// No description provided for @crowdChoiceHigh.
  ///
  /// In en, this message translates to:
  /// **'High'**
  String get crowdChoiceHigh;

  /// No description provided for @crowdChoiceVeryHigh.
  ///
  /// In en, this message translates to:
  /// **'Very high'**
  String get crowdChoiceVeryHigh;

  /// No description provided for @badgeLow.
  ///
  /// In en, this message translates to:
  /// **'Not busy'**
  String get badgeLow;

  /// No description provided for @badgeMedium.
  ///
  /// In en, this message translates to:
  /// **'Some crowd'**
  String get badgeMedium;

  /// No description provided for @badgeHigh.
  ///
  /// In en, this message translates to:
  /// **'Busy'**
  String get badgeHigh;

  /// No description provided for @badgeVeryHigh.
  ///
  /// In en, this message translates to:
  /// **'Very busy'**
  String get badgeVeryHigh;

  /// No description provided for @waitHM.
  ///
  /// In en, this message translates to:
  /// **'{h} h {m} min'**
  String waitHM(int h, int m);

  /// No description provided for @waitH.
  ///
  /// In en, this message translates to:
  /// **'{h} h'**
  String waitH(int h);

  /// No description provided for @waitM.
  ///
  /// In en, this message translates to:
  /// **'{m} min'**
  String waitM(int m);

  /// No description provided for @agoJustNow.
  ///
  /// In en, this message translates to:
  /// **'just now'**
  String get agoJustNow;

  /// No description provided for @agoText.
  ///
  /// In en, this message translates to:
  /// **'{time} ago'**
  String agoText(String time);

  /// No description provided for @statusWait.
  ///
  /// In en, this message translates to:
  /// **'About {wait} unloading wait'**
  String statusWait(String wait);

  /// No description provided for @statusVehicles.
  ///
  /// In en, this message translates to:
  /// **'~{n} vehicles waiting'**
  String statusVehicles(int n);

  /// No description provided for @statusBuyers.
  ///
  /// In en, this message translates to:
  /// **'Buyers: {n}'**
  String statusBuyers(int n);

  /// No description provided for @statusOpen.
  ///
  /// In en, this message translates to:
  /// **'Market open'**
  String get statusOpen;

  /// No description provided for @statusClosed.
  ///
  /// In en, this message translates to:
  /// **'Market closed'**
  String get statusClosed;

  /// No description provided for @statusBasedOn.
  ///
  /// In en, this message translates to:
  /// **'Based on {count, plural, =1{1 report} other{{count} reports}} · newest {ago}'**
  String statusBasedOn(int count, String ago);

  /// No description provided for @statusNoReports.
  ///
  /// In en, this message translates to:
  /// **'No reports in the last 4 hours'**
  String get statusNoReports;

  /// No description provided for @statusNoReportsHint.
  ///
  /// In en, this message translates to:
  /// **'Are you at this mandi? Tell others how it is.'**
  String get statusNoReportsHint;

  /// No description provided for @statusFromFarmers.
  ///
  /// In en, this message translates to:
  /// **'Told by farmers at the mandi. May not be exact.'**
  String get statusFromFarmers;

  /// No description provided for @statusOfflineAt.
  ///
  /// In en, this message translates to:
  /// **'Last loaded {time} (offline)'**
  String statusOfflineAt(String time);

  /// No description provided for @statusLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load the live status.'**
  String get statusLoadFailed;

  /// No description provided for @reportNowButton.
  ///
  /// In en, this message translates to:
  /// **'Report how it is now'**
  String get reportNowButton;

  /// No description provided for @reportFormTitle.
  ///
  /// In en, this message translates to:
  /// **'How is it now?'**
  String get reportFormTitle;

  /// No description provided for @reportCrowdQ.
  ///
  /// In en, this message translates to:
  /// **'How crowded is it?'**
  String get reportCrowdQ;

  /// No description provided for @reportWaitQ.
  ///
  /// In en, this message translates to:
  /// **'Unloading wait'**
  String get reportWaitQ;

  /// No description provided for @reportVehiclesQ.
  ///
  /// In en, this message translates to:
  /// **'Vehicles waiting'**
  String get reportVehiclesQ;

  /// No description provided for @reportBuyersQ.
  ///
  /// In en, this message translates to:
  /// **'Buyers buying now'**
  String get reportBuyersQ;

  /// No description provided for @reportOpenQ.
  ///
  /// In en, this message translates to:
  /// **'Is the market open?'**
  String get reportOpenQ;

  /// No description provided for @reportOpenYes.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get reportOpenYes;

  /// No description provided for @reportOpenNo.
  ///
  /// In en, this message translates to:
  /// **'Closed'**
  String get reportOpenNo;

  /// No description provided for @notSure.
  ///
  /// In en, this message translates to:
  /// **'Not sure'**
  String get notSure;

  /// No description provided for @reportNoteLabel.
  ///
  /// In en, this message translates to:
  /// **'Short note (optional)'**
  String get reportNoteLabel;

  /// No description provided for @reportNoteHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Gate 2 is faster'**
  String get reportNoteHint;

  /// No description provided for @reportSend.
  ///
  /// In en, this message translates to:
  /// **'Send report'**
  String get reportSend;

  /// No description provided for @reportNeedCrowd.
  ///
  /// In en, this message translates to:
  /// **'Choose how crowded it is.'**
  String get reportNeedCrowd;

  /// No description provided for @reportNoteTooLong.
  ///
  /// In en, this message translates to:
  /// **'Keep the note under 140 letters.'**
  String get reportNoteTooLong;

  /// No description provided for @reportCheckingLocation.
  ///
  /// In en, this message translates to:
  /// **'Checking that you\'re at the mandi…'**
  String get reportCheckingLocation;

  /// No description provided for @reportSent.
  ///
  /// In en, this message translates to:
  /// **'Thank you! Your report is shared.'**
  String get reportSent;

  /// No description provided for @reportPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Others see only the values and the time — never your name or location.'**
  String get reportPrivacy;

  /// No description provided for @reportOnlyAtMandi.
  ///
  /// In en, this message translates to:
  /// **'You can report only when you\'re at the mandi (within 2 km).'**
  String get reportOnlyAtMandi;

  /// No description provided for @errTooFar.
  ///
  /// In en, this message translates to:
  /// **'You\'re about {km} km away. You can report only when you\'re at the mandi (within 2 km).'**
  String errTooFar(String km);

  /// No description provided for @errTooSoon.
  ///
  /// In en, this message translates to:
  /// **'You reported here a short while ago. You can report again in {min} min.'**
  String errTooSoon(int min);

  /// No description provided for @errDailyLimit.
  ///
  /// In en, this message translates to:
  /// **'You\'ve sent 10 reports today, the most allowed. Please try again tomorrow.'**
  String get errDailyLimit;

  /// No description provided for @errMandiUnverified.
  ///
  /// In en, this message translates to:
  /// **'This mandi\'s location isn\'t confirmed yet, so reports are off here.'**
  String get errMandiUnverified;

  /// No description provided for @errLocationDenied.
  ///
  /// In en, this message translates to:
  /// **'Allow location so we can check that you\'re at the mandi.'**
  String get errLocationDenied;

  /// No description provided for @errLocationOff.
  ///
  /// In en, this message translates to:
  /// **'Turn on location (GPS) and try again.'**
  String get errLocationOff;

  /// No description provided for @errLocationFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t get your location. Step into the open and try again.'**
  String get errLocationFailed;

  /// No description provided for @errOfflineReport.
  ///
  /// In en, this message translates to:
  /// **'You\'re offline. Reports can\'t be saved to send later — they\'d be out of date. Send it when you have internet.'**
  String get errOfflineReport;

  /// No description provided for @errOfflinePost.
  ///
  /// In en, this message translates to:
  /// **'You\'re offline. Tips and votes can be sent only with internet.'**
  String get errOfflinePost;

  /// No description provided for @errBadWords.
  ///
  /// In en, this message translates to:
  /// **'Please write politely — some words aren\'t allowed.'**
  String get errBadWords;

  /// No description provided for @errPostLimit.
  ///
  /// In en, this message translates to:
  /// **'You can write up to 3 tips a day.'**
  String get errPostLimit;

  /// No description provided for @errOwnReport.
  ///
  /// In en, this message translates to:
  /// **'You can\'t vote on your own report.'**
  String get errOwnReport;

  /// No description provided for @errOwnPost.
  ///
  /// In en, this message translates to:
  /// **'You can\'t report your own tip.'**
  String get errOwnPost;

  /// No description provided for @errReportExpired.
  ///
  /// In en, this message translates to:
  /// **'This report is too old to vote on.'**
  String get errReportExpired;

  /// No description provided for @errRemoved.
  ///
  /// In en, this message translates to:
  /// **'This was removed.'**
  String get errRemoved;

  /// No description provided for @recentReportsTitle.
  ///
  /// In en, this message translates to:
  /// **'Recent reports ({count})'**
  String recentReportsTitle(int count);

  /// No description provided for @reportWaitShort.
  ///
  /// In en, this message translates to:
  /// **'{wait} wait'**
  String reportWaitShort(String wait);

  /// No description provided for @reportVehiclesShort.
  ///
  /// In en, this message translates to:
  /// **'{n} vehicles'**
  String reportVehiclesShort(int n);

  /// No description provided for @reportBuyersShort.
  ///
  /// In en, this message translates to:
  /// **'{n} buyers'**
  String reportBuyersShort(int n);

  /// No description provided for @stillRight.
  ///
  /// In en, this message translates to:
  /// **'Still right?'**
  String get stillRight;

  /// No description provided for @voteYes.
  ///
  /// In en, this message translates to:
  /// **'Yes, still right'**
  String get voteYes;

  /// No description provided for @voteNo.
  ///
  /// In en, this message translates to:
  /// **'No, it has changed'**
  String get voteNo;

  /// No description provided for @voteNearOnly.
  ///
  /// In en, this message translates to:
  /// **'You can answer \"Still right?\" when you\'re at the mandi (within 2 km).'**
  String get voteNearOnly;

  /// No description provided for @voteNeedLocation.
  ///
  /// In en, this message translates to:
  /// **'Turn on location to answer \"Still right?\".'**
  String get voteNeedLocation;

  /// No description provided for @voteCheckLocation.
  ///
  /// In en, this message translates to:
  /// **'Check my location'**
  String get voteCheckLocation;

  /// No description provided for @ownReportTag.
  ///
  /// In en, this message translates to:
  /// **'Your report'**
  String get ownReportTag;

  /// No description provided for @voteThanks.
  ///
  /// In en, this message translates to:
  /// **'Thanks! It helps others trust the reports.'**
  String get voteThanks;

  /// No description provided for @postsTitle.
  ///
  /// In en, this message translates to:
  /// **'Tips from farmers'**
  String get postsTitle;

  /// No description provided for @postsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No tips yet. Share something useful about this mandi.'**
  String get postsEmpty;

  /// No description provided for @writeTip.
  ///
  /// In en, this message translates to:
  /// **'Write a tip'**
  String get writeTip;

  /// No description provided for @tipLabel.
  ///
  /// In en, this message translates to:
  /// **'Your tip'**
  String get tipLabel;

  /// No description provided for @tipHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Buyers leave by 2 pm'**
  String get tipHint;

  /// No description provided for @tipTooShort.
  ///
  /// In en, this message translates to:
  /// **'Write at least 5 letters.'**
  String get tipTooShort;

  /// No description provided for @tipCropLabel.
  ///
  /// In en, this message translates to:
  /// **'Crop (optional)'**
  String get tipCropLabel;

  /// No description provided for @tipAnyCrop.
  ///
  /// In en, this message translates to:
  /// **'Any crop'**
  String get tipAnyCrop;

  /// No description provided for @tipPost.
  ///
  /// In en, this message translates to:
  /// **'Post'**
  String get tipPost;

  /// No description provided for @tipPosted.
  ///
  /// In en, this message translates to:
  /// **'Tip posted. Thank you!'**
  String get tipPosted;

  /// No description provided for @tipRules.
  ///
  /// In en, this message translates to:
  /// **'Be polite. Up to 3 tips a day. Tips reported by 3 farmers are hidden.'**
  String get tipRules;

  /// No description provided for @tipMenu.
  ///
  /// In en, this message translates to:
  /// **'More options'**
  String get tipMenu;

  /// No description provided for @flagTip.
  ///
  /// In en, this message translates to:
  /// **'Report this tip'**
  String get flagTip;

  /// No description provided for @flagWhy.
  ///
  /// In en, this message translates to:
  /// **'What is wrong with it?'**
  String get flagWhy;

  /// No description provided for @flagWrongInfo.
  ///
  /// In en, this message translates to:
  /// **'Wrong information'**
  String get flagWrongInfo;

  /// No description provided for @flagAbusive.
  ///
  /// In en, this message translates to:
  /// **'Abusive'**
  String get flagAbusive;

  /// No description provided for @flagSpam.
  ///
  /// In en, this message translates to:
  /// **'Spam'**
  String get flagSpam;

  /// No description provided for @flagOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get flagOther;

  /// No description provided for @flagDone.
  ///
  /// In en, this message translates to:
  /// **'Thanks. Tips reported by 3 farmers are hidden.'**
  String get flagDone;

  /// No description provided for @flagHidden.
  ///
  /// In en, this message translates to:
  /// **'Thanks. This tip is now hidden.'**
  String get flagHidden;

  /// No description provided for @flaggedByYou.
  ///
  /// In en, this message translates to:
  /// **'You reported this tip'**
  String get flaggedByYou;

  /// No description provided for @yourTip.
  ///
  /// In en, this message translates to:
  /// **'Your tip'**
  String get yourTip;

  /// No description provided for @deleteTip.
  ///
  /// In en, this message translates to:
  /// **'Delete my tip'**
  String get deleteTip;

  /// No description provided for @deleteTipConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete this tip?'**
  String get deleteTipConfirm;

  /// No description provided for @tipDeleted.
  ///
  /// In en, this message translates to:
  /// **'Tip deleted.'**
  String get tipDeleted;

  /// No description provided for @statusBadge.
  ///
  /// In en, this message translates to:
  /// **'{word} · ~{wait} wait · {ago}'**
  String statusBadge(String word, String wait, String ago);

  /// No description provided for @statusBadgeNoWait.
  ///
  /// In en, this message translates to:
  /// **'{word} · {ago}'**
  String statusBadgeNoWait(String word, String ago);

  /// No description provided for @notifMandiBusyTitle.
  ///
  /// In en, this message translates to:
  /// **'{mandi} is busy'**
  String notifMandiBusyTitle(String mandi);

  /// No description provided for @notifMandiBusyBody.
  ///
  /// In en, this message translates to:
  /// **'About {wait} unloading wait now{vehicles}. Your trip is on {date}. Based on farmers\' reports.'**
  String notifMandiBusyBody(String wait, String vehicles, String date);

  /// No description provided for @notifVehiclesPart.
  ///
  /// In en, this message translates to:
  /// **' (~{n} vehicles)'**
  String notifVehiclesPart(int n);

  /// No description provided for @prefMandiBusy.
  ///
  /// In en, this message translates to:
  /// **'Busy mandi on my trip day'**
  String get prefMandiBusy;

  /// No description provided for @prefMandiBusyDesc.
  ///
  /// In en, this message translates to:
  /// **'When farmers report a long unloading wait (2 h or more) at the mandi of your trip today or tomorrow.'**
  String get prefMandiBusyDesc;

  /// No description provided for @channelMandiStatus.
  ///
  /// In en, this message translates to:
  /// **'Mandi crowd'**
  String get channelMandiStatus;

  /// No description provided for @channelMandiStatusDesc.
  ///
  /// In en, this message translates to:
  /// **'Long waits at the mandi of your trip'**
  String get channelMandiStatusDesc;

  /// No description provided for @tripMandiStatusTitle.
  ///
  /// In en, this message translates to:
  /// **'At the mandi now'**
  String get tripMandiStatusTitle;

  /// No description provided for @vaTitle.
  ///
  /// In en, this message translates to:
  /// **'Ask by voice'**
  String get vaTitle;

  /// No description provided for @vaListening.
  ///
  /// In en, this message translates to:
  /// **'Listening… speak now'**
  String get vaListening;

  /// No description provided for @vaTapMic.
  ///
  /// In en, this message translates to:
  /// **'Tap the mic and ask your question'**
  String get vaTapMic;

  /// No description provided for @vaExample.
  ///
  /// In en, this message translates to:
  /// **'For example: \"Where should I sell 50 quintals of chilli?\"'**
  String get vaExample;

  /// No description provided for @vaTypeInstead.
  ///
  /// In en, this message translates to:
  /// **'Type instead'**
  String get vaTypeInstead;

  /// No description provided for @vaTypeHint.
  ///
  /// In en, this message translates to:
  /// **'Type your question'**
  String get vaTypeHint;

  /// No description provided for @vaSend.
  ///
  /// In en, this message translates to:
  /// **'Ask'**
  String get vaSend;

  /// No description provided for @vaHeard.
  ///
  /// In en, this message translates to:
  /// **'You said'**
  String get vaHeard;

  /// No description provided for @vaUnderstood.
  ///
  /// In en, this message translates to:
  /// **'Understood'**
  String get vaUnderstood;

  /// No description provided for @vaEditHint.
  ///
  /// In en, this message translates to:
  /// **'Tap a chip to change it'**
  String get vaEditHint;

  /// No description provided for @vaThinking.
  ///
  /// In en, this message translates to:
  /// **'Thinking…'**
  String get vaThinking;

  /// No description provided for @vaOpenDetails.
  ///
  /// In en, this message translates to:
  /// **'Open details'**
  String get vaOpenDetails;

  /// No description provided for @vaStop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get vaStop;

  /// No description provided for @vaReplay.
  ///
  /// In en, this message translates to:
  /// **'Replay'**
  String get vaReplay;

  /// No description provided for @vaAskAgainButton.
  ///
  /// In en, this message translates to:
  /// **'Ask again'**
  String get vaAskAgainButton;

  /// No description provided for @vaSpeechLanguage.
  ///
  /// In en, this message translates to:
  /// **'Speech language'**
  String get vaSpeechLanguage;

  /// No description provided for @vaChipQty.
  ///
  /// In en, this message translates to:
  /// **'{qty} q'**
  String vaChipQty(String qty);

  /// No description provided for @vaChipOffer.
  ///
  /// In en, this message translates to:
  /// **'Offer {price}'**
  String vaChipOffer(String price);

  /// No description provided for @vaChipDays.
  ///
  /// In en, this message translates to:
  /// **'{days} days'**
  String vaChipDays(int days);

  /// No description provided for @vaEditQuantity.
  ///
  /// In en, this message translates to:
  /// **'Quantity (quintals)'**
  String get vaEditQuantity;

  /// No description provided for @vaEditOffer.
  ///
  /// In en, this message translates to:
  /// **'Trader\'s offer (₹ per quintal)'**
  String get vaEditOffer;

  /// No description provided for @vaEditMandi.
  ///
  /// In en, this message translates to:
  /// **'Mandi name'**
  String get vaEditMandi;

  /// No description provided for @vaOk.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get vaOk;

  /// No description provided for @vaCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get vaCancel;

  /// No description provided for @vaIntentWhere.
  ///
  /// In en, this message translates to:
  /// **'Where to sell'**
  String get vaIntentWhere;

  /// No description provided for @vaIntentPrice.
  ///
  /// In en, this message translates to:
  /// **'Price'**
  String get vaIntentPrice;

  /// No description provided for @vaIntentOffer.
  ///
  /// In en, this message translates to:
  /// **'Check offer'**
  String get vaIntentOffer;

  /// No description provided for @vaIntentWait.
  ///
  /// In en, this message translates to:
  /// **'Sell or wait'**
  String get vaIntentWait;

  /// No description provided for @vaIntentDues.
  ///
  /// In en, this message translates to:
  /// **'My dues'**
  String get vaIntentDues;

  /// No description provided for @vaIntentOpen.
  ///
  /// In en, this message translates to:
  /// **'Open screen'**
  String get vaIntentOpen;

  /// No description provided for @vaIntentHelp.
  ///
  /// In en, this message translates to:
  /// **'Help'**
  String get vaIntentHelp;

  /// No description provided for @vaIntentUnknown.
  ///
  /// In en, this message translates to:
  /// **'Not sure'**
  String get vaIntentUnknown;

  /// No description provided for @vaAskCrop.
  ///
  /// In en, this message translates to:
  /// **'Which crop is it?'**
  String get vaAskCrop;

  /// No description provided for @vaAskQuantity.
  ///
  /// In en, this message translates to:
  /// **'How many quintals?'**
  String get vaAskQuantity;

  /// No description provided for @vaAskOffer.
  ///
  /// In en, this message translates to:
  /// **'What price per quintal is the trader offering?'**
  String get vaAskOffer;

  /// No description provided for @vaAskAgain.
  ///
  /// In en, this message translates to:
  /// **'Sorry, I didn\'t understand. Please say it again.'**
  String get vaAskAgain;

  /// No description provided for @vaGiveUp.
  ///
  /// In en, this message translates to:
  /// **'I couldn\'t get all the details. Open the screen to fill them in.'**
  String get vaGiveUp;

  /// No description provided for @vaWhere.
  ///
  /// In en, this message translates to:
  /// **'Best for {qty} quintals of {crop} ({variety}): {mandi}, about {net} after costs. That is {more} more than the nearest mandi, {nearest}.'**
  String vaWhere(
    String qty,
    String crop,
    String variety,
    String mandi,
    String net,
    String more,
    String nearest,
  );

  /// No description provided for @vaWhereNearest.
  ///
  /// In en, this message translates to:
  /// **'Best for {qty} quintals of {crop} ({variety}): {mandi}, your nearest mandi, about {net} after costs.'**
  String vaWhereNearest(
    String qty,
    String crop,
    String variety,
    String mandi,
    String net,
  );

  /// No description provided for @vaWhereNone.
  ///
  /// In en, this message translates to:
  /// **'No recent {crop} prices near you within the Compare distance.'**
  String vaWhereNone(String crop);

  /// No description provided for @vaNeedLocation.
  ///
  /// In en, this message translates to:
  /// **'I need your location to compare mandis. Set your village in Settings.'**
  String get vaNeedLocation;

  /// No description provided for @vaNoTransport.
  ///
  /// In en, this message translates to:
  /// **'Your transport choice is incomplete. Open Compare to set it.'**
  String get vaNoTransport;

  /// No description provided for @vaPrice.
  ///
  /// In en, this message translates to:
  /// **'{crop} ({variety}) at {mandi}: {price} per quintal, {when}.'**
  String vaPrice(
    String crop,
    String variety,
    String mandi,
    String price,
    String when,
  );

  /// No description provided for @vaNearestNote.
  ///
  /// In en, this message translates to:
  /// **'(nearest mandi with a recent price)'**
  String get vaNearestNote;

  /// No description provided for @vaMandiNotFound.
  ///
  /// In en, this message translates to:
  /// **'I couldn\'t find a mandi called \"{name}\".'**
  String vaMandiNotFound(String name);

  /// No description provided for @vaNoPrice.
  ///
  /// In en, this message translates to:
  /// **'No recent price for {crop} at {mandi}.'**
  String vaNoPrice(String crop, String mandi);

  /// No description provided for @vaNoPriceNear.
  ///
  /// In en, this message translates to:
  /// **'No recent {crop} price near you.'**
  String vaNoPriceNear(String crop);

  /// No description provided for @vaWhenToday.
  ///
  /// In en, this message translates to:
  /// **'today'**
  String get vaWhenToday;

  /// No description provided for @vaWhenYesterday.
  ///
  /// In en, this message translates to:
  /// **'yesterday'**
  String get vaWhenYesterday;

  /// No description provided for @vaOffer.
  ///
  /// In en, this message translates to:
  /// **'Offer {offer} at {mandi}: {verdict}. Latest price there: {modal} per quintal, {when}.'**
  String vaOffer(
    String offer,
    String mandi,
    String verdict,
    String modal,
    String when,
  );

  /// No description provided for @vaOfferLess.
  ///
  /// In en, this message translates to:
  /// **'That is {diff} less per quintal.'**
  String vaOfferLess(String diff);

  /// No description provided for @vaOfferMore.
  ///
  /// In en, this message translates to:
  /// **'That is {diff} more per quintal.'**
  String vaOfferMore(String diff);

  /// No description provided for @vaOfferTotalLess.
  ///
  /// In en, this message translates to:
  /// **'For {qty} quintals: {total} less.'**
  String vaOfferTotalLess(String qty, String total);

  /// No description provided for @vaOfferTotalMore.
  ///
  /// In en, this message translates to:
  /// **'For {qty} quintals: {total} more.'**
  String vaOfferTotalMore(String qty, String total);

  /// No description provided for @vaOfferNoRef.
  ///
  /// In en, this message translates to:
  /// **'No recent price for {crop} at {mandi} to compare the offer with.'**
  String vaOfferNoRef(String crop, String mandi);

  /// No description provided for @vaWait.
  ///
  /// In en, this message translates to:
  /// **'{crop} at {mandi}: {headline}'**
  String vaWait(String crop, String mandi, String headline);

  /// No description provided for @vaDues.
  ///
  /// In en, this message translates to:
  /// **'Pending dues this season: {total} from {count} sales. {overdue, plural, =0{None is overdue.} =1{1 is overdue.} other{{overdue} are overdue.}}'**
  String vaDues(String total, int count, int overdue);

  /// No description provided for @vaDuesNone.
  ///
  /// In en, this message translates to:
  /// **'No pending dues this season.'**
  String get vaDuesNone;

  /// No description provided for @vaHelp.
  ///
  /// In en, this message translates to:
  /// **'You can ask: where to sell (\"Where should I sell 50 quintals of chilli?\"), the price at a mandi, whether a trader\'s offer is fair, whether to sell now or wait, and your pending dues.'**
  String get vaHelp;

  /// No description provided for @vaOpening.
  ///
  /// In en, this message translates to:
  /// **'Opening {screen}.'**
  String vaOpening(String screen);

  /// No description provided for @vaDisclaimerEstimate.
  ///
  /// In en, this message translates to:
  /// **'Estimate only. Check at the mandi before you sell.'**
  String get vaDisclaimerEstimate;

  /// No description provided for @vaOfflineData.
  ///
  /// In en, this message translates to:
  /// **'Offline: using saved data.'**
  String get vaOfflineData;

  /// No description provided for @vaOfflineSpeech.
  ///
  /// In en, this message translates to:
  /// **'Voice input may not work offline. Type your question instead.'**
  String get vaOfflineSpeech;

  /// No description provided for @vaMicExplain.
  ///
  /// In en, this message translates to:
  /// **'MandiMitra uses the microphone only while you ask. Only the words you say, as text, are sent to understand the question.'**
  String get vaMicExplain;

  /// No description provided for @vaAllowMic.
  ///
  /// In en, this message translates to:
  /// **'Allow microphone'**
  String get vaAllowMic;

  /// No description provided for @vaMicDenied.
  ///
  /// In en, this message translates to:
  /// **'Microphone permission is off. You can still type, or allow the microphone in phone Settings.'**
  String get vaMicDenied;

  /// No description provided for @vaSttUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Speech recognition is not available on this phone. Please type.'**
  String get vaSttUnavailable;

  /// No description provided for @vaNoSpeech.
  ///
  /// In en, this message translates to:
  /// **'I didn\'t hear anything. Tap the mic and try again, or type.'**
  String get vaNoSpeech;

  /// No description provided for @vaTtsMissing.
  ///
  /// In en, this message translates to:
  /// **'No Telugu voice on this phone, so the answer is shown as text. Add Telugu in Google Speech Services to hear it.'**
  String get vaTtsMissing;

  /// No description provided for @vaError.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Please try again.'**
  String get vaError;

  /// No description provided for @vaAnswerIn.
  ///
  /// In en, this message translates to:
  /// **'Answer in'**
  String get vaAnswerIn;

  /// No description provided for @vaAnswerAuto.
  ///
  /// In en, this message translates to:
  /// **'Same language as your question'**
  String get vaAnswerAuto;

  /// No description provided for @vaTtsOpenSettings.
  ///
  /// In en, this message translates to:
  /// **'Add Telugu voice'**
  String get vaTtsOpenSettings;

  /// No description provided for @vaWaitGainPerQ.
  ///
  /// In en, this message translates to:
  /// **'{mandi}: {crop} — waiting may help: about {amount} more per quintal {days, plural, =1{by tomorrow} other{in {days} days}} (not certain).'**
  String vaWaitGainPerQ(Object mandi, Object crop, Object amount, int days);

  /// No description provided for @vaWaitGainTotal.
  ///
  /// In en, this message translates to:
  /// **'{mandi}: {crop} — waiting may help: about {amount} more for {qty} q {days, plural, =1{by tomorrow} other{in {days} days}}, after holding costs (not certain).'**
  String vaWaitGainTotal(
    Object mandi,
    Object crop,
    Object amount,
    Object qty,
    int days,
  );

  /// No description provided for @vaWhenDayBefore.
  ///
  /// In en, this message translates to:
  /// **'the day before yesterday'**
  String get vaWhenDayBefore;

  /// No description provided for @vaWhenOnDate.
  ///
  /// In en, this message translates to:
  /// **'on {date}'**
  String vaWhenOnDate(int day, String date);

  /// No description provided for @vaWaitRange.
  ///
  /// In en, this message translates to:
  /// **'{mandi}: {crop} — we can\'t say clearly whether the price will go up or down.'**
  String vaWaitRange(Object mandi, Object crop);

  /// No description provided for @vaWaitRangeAsked.
  ///
  /// In en, this message translates to:
  /// **'For {days} days we can\'t say clearly whether the price will go up or down.'**
  String vaWaitRangeAsked(int days);

  /// No description provided for @welcomeSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get welcomeSkip;

  /// No description provided for @welcomeNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get welcomeNext;

  /// No description provided for @welcomePage.
  ///
  /// In en, this message translates to:
  /// **'Page {n} of {total}'**
  String welcomePage(int n, int total);

  /// No description provided for @welcome1Title.
  ///
  /// In en, this message translates to:
  /// **'Sell where you get the most money'**
  String get welcome1Title;

  /// No description provided for @welcome1Body.
  ///
  /// In en, this message translates to:
  /// **'MandiMitra compares nearby mandis by the money that reaches your hand: after transport, commission and other costs.'**
  String get welcome1Body;

  /// No description provided for @welcome2Title.
  ///
  /// In en, this message translates to:
  /// **'Prices, forecasts and alerts'**
  String get welcome2Title;

  /// No description provided for @welcome2Body.
  ///
  /// In en, this message translates to:
  /// **'Daily mandi prices, careful price forecasts, a fair-price check for trader offers, shared trucks with other farmers, and alerts when your price arrives. Ask by voice in Telugu or English.'**
  String get welcome2Body;

  /// No description provided for @welcome3Title.
  ///
  /// In en, this message translates to:
  /// **'Choose your language'**
  String get welcome3Title;

  /// No description provided for @welcomePermsTitle.
  ///
  /// In en, this message translates to:
  /// **'We ask for a permission only when you use the feature that needs it:'**
  String get welcomePermsTitle;

  /// No description provided for @welcomePermLocation.
  ///
  /// In en, this message translates to:
  /// **'Location: to measure the road distance to mandis'**
  String get welcomePermLocation;

  /// No description provided for @welcomePermNotif.
  ///
  /// In en, this message translates to:
  /// **'Notifications: for the price and payment alerts you set'**
  String get welcomePermNotif;

  /// No description provided for @welcomePermMic.
  ///
  /// In en, this message translates to:
  /// **'Microphone: to ask questions by voice'**
  String get welcomePermMic;

  /// No description provided for @permLocationTitle.
  ///
  /// In en, this message translates to:
  /// **'Use your location?'**
  String get permLocationTitle;

  /// No description provided for @permLocationBody.
  ///
  /// In en, this message translates to:
  /// **'MandiMitra uses your location only to measure the distance to mandis. Other farmers never see it.'**
  String get permLocationBody;

  /// No description provided for @permNotifTitle.
  ///
  /// In en, this message translates to:
  /// **'Allow notifications?'**
  String get permNotifTitle;

  /// No description provided for @permNotifBody.
  ///
  /// In en, this message translates to:
  /// **'We send only the alerts you set: prices, payments due and pooling requests. You can turn them off any time in Settings.'**
  String get permNotifBody;

  /// No description provided for @permContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get permContinue;

  /// No description provided for @permNotNow.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get permNotNow;

  /// No description provided for @aboutTitle.
  ///
  /// In en, this message translates to:
  /// **'About & privacy'**
  String get aboutTitle;

  /// No description provided for @aboutIntro.
  ///
  /// In en, this message translates to:
  /// **'MandiMitra helps farmers in Andhra Pradesh and Telangana decide where and when to sell red chilli, cotton, paddy, groundnut, tomato and onion.'**
  String get aboutIntro;

  /// No description provided for @aboutStoredTitle.
  ///
  /// In en, this message translates to:
  /// **'What we store and why'**
  String get aboutStoredTitle;

  /// No description provided for @aboutStoredBody.
  ///
  /// In en, this message translates to:
  /// **'• Google sign-in: your Google account\'s email and name, to sign you in.\n• Profile (name, village, district, crops, language, costs): to compare mandis from your village.\n• My Sales: your own record of sales and payments due.\n• Pooling trips and requests, and the phone number you give for a trip: shown only to farmers on that trip.\n• Alert rules and notifications: to send the alerts you set.\n• Device token: to deliver notifications to this phone.\n• Mandi status reports and posts: shown to others without your name.'**
  String get aboutStoredBody;

  /// No description provided for @aboutSharedTitle.
  ///
  /// In en, this message translates to:
  /// **'What we share'**
  String get aboutSharedTitle;

  /// No description provided for @aboutSharedBody.
  ///
  /// In en, this message translates to:
  /// **'• We never sell your data and show no ads.\n• Mandi reports and posts are anonymous.\n• Voice questions: only the text of your question goes to Google Gemini to understand it, never the audio, your name, phone number or location. Prices and amounts in answers come from MandiMitra\'s own data.\n• Road distances: mandi and village coordinates go to OpenRouteService.\n• Speech to text is done by your phone\'s speech recogniser (Android / Google). MandiMitra itself never records or stores audio.'**
  String get aboutSharedBody;

  /// No description provided for @aboutSourcesTitle.
  ///
  /// In en, this message translates to:
  /// **'Data sources'**
  String get aboutSourcesTitle;

  /// No description provided for @aboutSourcesBody.
  ///
  /// In en, this message translates to:
  /// **'• Mandi prices: Agmarknet via data.gov.in, Open Government Data License – India.\n• Map data: © OpenStreetMap contributors.\n• Road distances: OpenRouteService / HeiGIT.\n• Voice understanding: Google Gemini.'**
  String get aboutSourcesBody;

  /// No description provided for @aboutEstimates.
  ///
  /// In en, this message translates to:
  /// **'Estimates only: prices, costs, net amounts and forecasts are estimates to help you decide. Check at the mandi before you sell.'**
  String get aboutEstimates;

  /// No description provided for @aboutVersion.
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String aboutVersion(String version);

  /// No description provided for @aboutLicences.
  ///
  /// In en, this message translates to:
  /// **'Open-source licences'**
  String get aboutLicences;

  /// No description provided for @deleteAccount.
  ///
  /// In en, this message translates to:
  /// **'Delete my account'**
  String get deleteAccount;

  /// No description provided for @deleteAccountTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete your account?'**
  String get deleteAccountTitle;

  /// No description provided for @deleteAccountBody.
  ///
  /// In en, this message translates to:
  /// **'This permanently deletes your profile, sales, trips and requests, phone numbers, alert rules, notifications, mandi reports and posts. Your open trips are cancelled and the farmers on them are told. This cannot be undone.'**
  String get deleteAccountBody;

  /// No description provided for @deleteAccountConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete forever'**
  String get deleteAccountConfirm;

  /// No description provided for @deleteAccountOffline.
  ///
  /// In en, this message translates to:
  /// **'You need the internet to delete your account.'**
  String get deleteAccountOffline;

  /// No description provided for @deleteAccountDone.
  ///
  /// In en, this message translates to:
  /// **'Your account was deleted.'**
  String get deleteAccountDone;

  /// No description provided for @a11yDecrease.
  ///
  /// In en, this message translates to:
  /// **'Decrease'**
  String get a11yDecrease;

  /// No description provided for @a11yIncrease.
  ///
  /// In en, this message translates to:
  /// **'Increase'**
  String get a11yIncrease;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'te'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'te':
      return AppLocalizationsTe();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
