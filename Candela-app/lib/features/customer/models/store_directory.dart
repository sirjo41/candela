import 'package:geolocator/geolocator.dart';

typedef StoreCoordinates = ({double latitude, double longitude});

StoreCoordinates? storeCoordinates(Map store) {
  final latitude = double.tryParse('${store['latitude'] ?? store['lat']}');
  final longitude = double.tryParse('${store['longitude'] ?? store['lng']}');
  if (latitude == null ||
      longitude == null ||
      !latitude.isFinite ||
      !longitude.isFinite ||
      latitude.abs() > 90 ||
      longitude.abs() > 180) {
    return null;
  }
  return (latitude: latitude, longitude: longitude);
}

List<Map> rankStoresByDistance(List<Map> stores, StoreCoordinates origin) {
  final ranked = stores.map((store) {
    final branchData = store['branches'];
    final branches = branchData is List ? branchData.whereType<Map>() : <Map>[];
    Map? nearest;
    var meters = double.infinity;
    for (final location in [...branches, store]) {
      final target = storeCoordinates(location);
      if (target == null) continue;
      final distance = Geolocator.distanceBetween(
        origin.latitude,
        origin.longitude,
        target.latitude,
        target.longitude,
      );
      if (distance < meters) {
        nearest = location;
        meters = distance;
      }
    }
    if (nearest == null) return store;
    final target = storeCoordinates(nearest)!;
    return {
      ...store,
      'latitude': target.latitude,
      'longitude': target.longitude,
      'address': nearest['address'] ?? store['address'],
      'open_hours': nearest['open_hours'] ?? store['open_hours'],
      'distance_km': meters / 1000,
    };
  }).toList();
  ranked.sort((a, b) {
    final aDistance = (a['distance_km'] as num?) ?? double.infinity;
    final bDistance = (b['distance_km'] as num?) ?? double.infinity;
    final order = aDistance.compareTo(bDistance);
    if (order != 0) return order;
    return '${a['store_name'] ?? a['name']}'
        .compareTo('${b['store_name'] ?? b['name']}');
  });
  return ranked;
}
