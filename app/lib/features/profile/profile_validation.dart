enum ProfileError { nameRequired, villageRequired, districtRequired, cropsRequired }

ProfileError? validateName(String? v) =>
    (v == null || v.trim().isEmpty) ? ProfileError.nameRequired : null;

ProfileError? validateVillage(String? v) =>
    (v == null || v.trim().isEmpty) ? ProfileError.villageRequired : null;

ProfileError? validateDistrict(String? v) =>
    (v == null || v.isEmpty) ? ProfileError.districtRequired : null;

ProfileError? validateCrops(Iterable<String> crops) =>
    crops.isEmpty ? ProfileError.cropsRequired : null;

Set<ProfileError> validateProfileFields({
  required String? name,
  required String? village,
  required String? district,
  required Iterable<String> crops,
}) =>
    {
      validateName(name),
      validateVillage(village),
      validateDistrict(district),
      validateCrops(crops),
    }.whereType<ProfileError>().toSet();
