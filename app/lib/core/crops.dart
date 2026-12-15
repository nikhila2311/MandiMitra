import '../l10n/app_localizations.dart';

/// Canonical crop names — must match `crops.canonical_name` from Module 1.
const kCrops = ['red_chilli', 'cotton', 'paddy', 'groundnut', 'tomato', 'onion'];

String cropLabel(AppLocalizations l, String crop) => switch (crop) {
      'red_chilli' => l.cropRedChilli,
      'cotton' => l.cropCotton,
      'paddy' => l.cropPaddy,
      'groundnut' => l.cropGroundnut,
      'tomato' => l.cropTomato,
      'onion' => l.cropOnion,
      _ => crop,
    };

const kStateAP = 'Andhra Pradesh';
const kStateTS = 'Telangana';
const kStates = [kStateAP, kStateTS];

String stateLabel(AppLocalizations l, String state) =>
    state == kStateTS ? l.stateTS : l.stateAP;

/// Official district names (data, stored as-is in `profiles.district`).
const kDistricts = <String, List<String>>{
  kStateAP: [
    'Alluri Sitharama Raju', 'Anakapalli', 'Anantapur', 'Annamayya', 'Bapatla',
    'Chittoor', 'Dr. B.R. Ambedkar Konaseema', 'East Godavari', 'Eluru', 'Guntur',
    'Kakinada', 'Krishna', 'Kurnool', 'Nandyal', 'NTR', 'Palnadu',
    'Parvathipuram Manyam', 'Prakasam', 'Sri Potti Sriramulu Nellore', 'Sri Sathya Sai',
    'Srikakulam', 'Tirupati', 'Visakhapatnam', 'Vizianagaram', 'West Godavari',
    'YSR Kadapa',
  ],
  kStateTS: [
    'Adilabad', 'Bhadradri Kothagudem', 'Hanumakonda', 'Hyderabad', 'Jagtial', 'Jangaon',
    'Jayashankar Bhupalpally', 'Jogulamba Gadwal', 'Kamareddy', 'Karimnagar', 'Khammam',
    'Kumuram Bheem Asifabad', 'Mahabubabad', 'Mahabubnagar', 'Mancherial', 'Medak',
    'Medchal-Malkajgiri', 'Mulugu', 'Nagarkurnool', 'Nalgonda', 'Narayanpet', 'Nirmal',
    'Nizamabad', 'Peddapalli', 'Rajanna Sircilla', 'Ranga Reddy', 'Sangareddy',
    'Siddipet', 'Suryapet', 'Vikarabad', 'Wanaparthy', 'Warangal', 'Yadadri Bhuvanagiri',
  ],
};
