import 'dart:math' as math;

/// The vehicles a rider can come on, with the base rate per km shown in the
/// app (an estimate, not a quote).
enum RiderVehicle {
  bike('Bike', 5.5, 20),
  auto('Auto', 6.5, 30),
  car('Car', 10, 50);

  const RiderVehicle(this.label, this.ratePerKm, this.minFare);
  final String label;
  final double ratePerKm;
  final double minFare;

  /// Google Maps travel mode for this vehicle.
  String get travelMode =>
      this == RiderVehicle.bike ? 'two-wheeler' : 'driving';
}

/// Straight-line distance in km between two points.
double straightKm(double lat1, double lon1, double lat2, double lon2) {
  const r = 6371.0;
  double rad(double d) => d * math.pi / 180;
  final dLat = rad(lat2 - lat1);
  final dLon = rad(lon2 - lon1);
  final a =
      math.pow(math.sin(dLat / 2), 2) +
      math.cos(rad(lat1)) *
          math.cos(rad(lat2)) *
          math.pow(math.sin(dLon / 2), 2);
  return 2 * r * math.asin(math.sqrt(a));
}

/// Roads are longer than a straight line; this is a rough allowance.
double roadKm(double straight) => straight * 1.3;

/// Estimated fare for [km] on [vehicle], rounded to whole rupees.
double estimateFare(RiderVehicle vehicle, double km) =>
    math.max(vehicle.minFare, (km * vehicle.ratePerKm).roundToDouble());

/// A Google Maps link with directions from [fromLat],[fromLng] to the drop.
/// Google Maps with a pin on exactly this point (what the pickup or drop is).
Uri googleMapsPin(double lat, double lng) => Uri.https('www.google.com', '/maps/search/', {
  'api': '1',
  'query': '${lat.toStringAsFixed(6)},${lng.toStringAsFixed(6)}',
});

Uri googleMapsDirections({
  required double fromLat,
  required double fromLng,
  required double toLat,
  required double toLng,
  String travelMode = 'driving',
}) => Uri.https('www.google.com', '/maps/dir/', {
  'api': '1',
  'origin': '${fromLat.toStringAsFixed(6)},${fromLng.toStringAsFixed(6)}',
  'destination': '${toLat.toStringAsFixed(6)},${toLng.toStringAsFixed(6)}',
  'travelmode': travelMode,
});
