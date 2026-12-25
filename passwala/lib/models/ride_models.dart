/// A place: from the place search, a tap on the map, or the phone's GPS.
class Place {
  final String name;
  final String address;
  final double lat;
  final double lng;

  const Place({
    required this.name,
    required this.address,
    required this.lat,
    required this.lng,
  });

  factory Place.fromJson(Map<String, dynamic> j) => Place(
    name: '${j['name'] ?? j['address'] ?? 'Place'}',
    address: '${j['address'] ?? j['name'] ?? ''}',
    lat: (j['lat'] as num).toDouble(),
    lng: (j['lng'] as num).toDouble(),
  );

  Map<String, dynamic> toJson() => {
    'name': name,
    'address': address,
    'lat': lat,
    'lng': lng,
  };

  /// What the server stores for pickup and drop.
  Map<String, dynamic> toRidePoint() => {
    'address': address.isEmpty ? name : address,
    'lat': lat,
    'lng': lng,
  };
}

/// The vehicles a customer can book.
enum RideVehicle {
  bike('bike', 'Bike', 'Fast and cheap'),
  auto('auto', 'Auto', 'Comfortable for 3'),
  car('car', 'Car', 'AC cab for 4');

  const RideVehicle(this.id, this.label, this.tagline);
  final String id;
  final String label;
  final String tagline;

  static RideVehicle fromId(String? id) => RideVehicle.values.firstWhere(
    (v) => v.id == id,
    orElse: () => RideVehicle.bike,
  );
}

class RideQuote {
  final RideVehicle vehicle;
  final double fare;
  final double multiplier;
  final String? note;

  const RideQuote({
    required this.vehicle,
    required this.fare,
    required this.multiplier,
    this.note,
  });
}

/// Prices from the server for one pickup and drop.
class RideQuotes {
  final double distanceKm;
  final String? surgeLabel;
  final double surgeMultiplier;
  final List<RideQuote> quotes;

  const RideQuotes({
    required this.distanceKm,
    required this.surgeLabel,
    required this.surgeMultiplier,
    required this.quotes,
  });

  factory RideQuotes.fromJson(Map<String, dynamic> j) => RideQuotes(
    distanceKm: (j['distanceKm'] as num).toDouble(),
    surgeLabel: (j['surge'] as Map?)?['label'] as String?,
    surgeMultiplier: ((j['surge'] as Map?)?['multiplier'] as num?)?.toDouble() ?? 1,
    quotes: [
      for (final q in (j['quotes'] as List? ?? const []).whereType<Map>())
        RideQuote(
          vehicle: RideVehicle.fromId(q['vehicleType'] as String?),
          fare: (q['fare'] as num).toDouble(),
          multiplier: (q['multiplier'] as num?)?.toDouble() ?? 1,
          note: q['note'] as String?,
        ),
    ],
  );

  RideQuote? of(RideVehicle v) {
    for (final q in quotes) {
      if (q.vehicle == v) return q;
    }
    return null;
  }
}

class RideRider {
  final String name;
  final String phone;
  final String? vehicleType;
  final String? vehicleNumber;
  final String? photoUrl;

  /// The rider's own UPI id: the customer can pay the fare to it.
  final String? upiId;

  const RideRider({
    required this.name,
    required this.phone,
    this.vehicleType,
    this.vehicleNumber,
    this.photoUrl,
    this.upiId,
  });
}

/// A ride as the customer sees it.
class Ride {
  final String id;
  final String reference;
  final String status; // requested accepted arrived started completed cancelled
  final RideVehicle vehicle;
  final Place pickup;
  final Place drop;
  final double distanceKm;
  final double fare;
  final String? fareNote;
  final bool forOther;
  final String? passengerName;
  final String? passengerPhone;
  final String? otp;
  final RideRider? rider;
  final String? cancelReason;
  final String? cancelledBy;
  final int? rating;

  const Ride({
    required this.id,
    required this.reference,
    required this.status,
    required this.vehicle,
    required this.pickup,
    required this.drop,
    required this.distanceKm,
    required this.fare,
    this.fareNote,
    this.forOther = false,
    this.passengerName,
    this.passengerPhone,
    this.otp,
    this.rider,
    this.cancelReason,
    this.cancelledBy,
    this.rating,
  });

  bool get isActive =>
      status == 'requested' ||
      status == 'accepted' ||
      status == 'arrived' ||
      status == 'started';

  factory Ride.fromJson(Map<String, dynamic> j) {
    Place point(dynamic p) {
      final m = Map<String, dynamic>.from(p as Map);
      return Place(
        name: '${m['address'] ?? ''}'.split(',').first,
        address: '${m['address'] ?? ''}',
        lat: (m['lat'] as num).toDouble(),
        lng: (m['lng'] as num).toDouble(),
      );
    }

    final r = j['rider'] as Map?;
    final pax = j['passenger'] as Map?;
    return Ride(
      id: '${j['id']}',
      reference: '${j['reference']}',
      status: '${j['status']}',
      vehicle: RideVehicle.fromId(j['vehicleType'] as String?),
      pickup: point(j['pickup']),
      drop: point(j['drop']),
      distanceKm: (j['distanceKm'] as num).toDouble(),
      fare: (j['fare'] as num).toDouble(),
      fareNote: j['fareNote'] as String?,
      forOther: j['forOther'] == true,
      passengerName: pax?['name'] as String?,
      passengerPhone: pax?['phone'] as String?,
      otp: j['otp'] as String?,
      rider: r == null
          ? null
          : RideRider(
              name: '${r['name'] ?? 'Rider'}',
              phone: '${r['phone'] ?? ''}',
              vehicleType: r['vehicleType'] as String?,
              vehicleNumber: r['vehicleNumber'] as String?,
              photoUrl: r['photoUrl'] as String?,
              upiId: r['upiId'] as String?,
            ),
      cancelReason: j['cancelReason'] as String?,
      cancelledBy: j['cancelledBy'] as String?,
      rating: (j['rating'] as num?)?.toInt(),
    );
  }
}
