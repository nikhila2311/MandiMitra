import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../../core/permission_rationale.dart';

enum LocationOutcome { ok, denied, serviceOff, failed }

class LocationResult {
  const LocationResult(this.outcome, {this.lat, this.lng});
  final LocationOutcome outcome;
  final double? lat;
  final double? lng;
}

abstract class LocationService {
  Future<LocationResult> current();
}

class GeolocatorLocationService implements LocationService {
  GeolocatorLocationService([this._explain]);
  final PermissionExplainer? _explain;

  @override
  Future<LocationResult> current() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return const LocationResult(LocationOutcome.serviceOff);
      }
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        // plain-words reason first; "Not now" = no system dialog
        if (_explain != null && !await _explain(AppPermission.location)) {
          return const LocationResult(LocationOutcome.denied);
        }
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
        return const LocationResult(LocationOutcome.denied);
      }
      final p = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 20),
        ),
      );
      return LocationResult(LocationOutcome.ok, lat: p.latitude, lng: p.longitude);
    } catch (_) {
      return const LocationResult(LocationOutcome.failed);
    }
  }
}

final locationServiceProvider =
    Provider<LocationService>((ref) => GeolocatorLocationService(ref.read(permissionExplainerProvider)));
