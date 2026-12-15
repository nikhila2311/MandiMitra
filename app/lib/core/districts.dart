import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../features/auth/session.dart';

/// Agmarknet (price data) spellings -> the official district names the profile uses
/// (core/crops.dart kDistricts). Keys are lower-case letters only.
const _dataToOfficial = {
  'vijayanagaram': 'Vizianagaram',
  'vizianagaram': 'Vizianagaram',
  'chittor': 'Chittoor',
  'ananthapuramu': 'Anantapur',
  'anantapuramu': 'Anantapur',
  'ananthapur': 'Anantapur',
  'spsrnellore': 'Sri Potti Sriramulu Nellore',
  'nellore': 'Sri Potti Sriramulu Nellore',
  'ysrkadapa': 'YSR Kadapa',
  'kadapa': 'YSR Kadapa',
  'cuddapah': 'YSR Kadapa',
  'tirupathi': 'Tirupati',
  'anakapally': 'Anakapalli',
  'drbrakonaseema': 'Dr. B.R. Ambedkar Konaseema',
  'konaseema': 'Dr. B.R. Ambedkar Konaseema',
  'visakhapatnam': 'Visakhapatnam',
  'vishakhapatnam': 'Visakhapatnam',
  'hanamkonda': 'Hanumakonda',
  'bhupalapally': 'Jayashankar Bhupalpally',
  'bhupalpally': 'Jayashankar Bhupalpally',
  'asifabad': 'Kumuram Bheem Asifabad',
  'komarambheemasifabad': 'Kumuram Bheem Asifabad',
  'rajannasiricilla': 'Rajanna Sircilla',
  'mahbubnagar': 'Mahabubnagar',
  'medchalmalkajgiri': 'Medchal-Malkajgiri',
  'jagitial': 'Jagtial',
  'rangareddi': 'Ranga Reddy',
  'yadadri': 'Yadadri Bhuvanagiri',
  'bhadradrikothagudem': 'Bhadradri Kothagudem',
  'jogulambagadwal': 'Jogulamba Gadwal',
};

String _letters(String s) => s.toLowerCase().replaceAll(RegExp('[^a-z]'), '');

/// One key per real district, whatever the spelling.
String districtKey(String name) {
  final k = _letters(name);
  final official = _dataToOfficial[k];
  return official == null ? k : _letters(official);
}

/// [dataName] as shown to the farmer: their own district in their profile's spelling
/// ("Vijayanagaram" -> "Vizianagaram"), any other district as the data spells it.
String displayDistrict(String dataName, String? profileDistrict) {
  if (profileDistrict == null || profileDistrict.trim().isEmpty || dataName.isEmpty) return dataName;
  return districtKey(dataName) == districtKey(profileDistrict) ? profileDistrict : dataName;
}

/// [displayDistrict] for the signed-in farmer, usable from any widget.
String shownDistrict(BuildContext context, String dataName) {
  final mine = ProviderScope.containerOf(context, listen: false).read(sessionProvider).profile?.district;
  return displayDistrict(dataName, mine);
}
