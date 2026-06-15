class PickedLocation {
  final String address;
  final double latitude;
  final double longitude;

  const PickedLocation({
    required this.address,
    required this.latitude,
    required this.longitude,
  });
}

class GeocodingPlace {
  final String displayName;
  final double latitude;
  final double longitude;

  const GeocodingPlace({
    required this.displayName,
    required this.latitude,
    required this.longitude,
  });
}
