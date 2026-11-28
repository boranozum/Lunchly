/// Cars & seats on a day the group drives (F-35).
library;

/// Why closing picked a driver, against the first car owner left out.
enum DriverRule {
  /// Longest since they last drove (or never drove).
  lastDrove,

  /// Same last drive; fewer drives.
  fewestDrives,

  /// Level on both; drawn.
  random,

  /// Every car among the people going was needed; no reason is shown.
  onlyCars;

  static DriverRule fromKey(Object? key) => switch (key) {
    'last_drove' => DriverRule.lastDrove,
    'fewest_drives' => DriverRule.fewestDrives,
    'only_cars' => DriverRule.onlyCars,
    _ => DriverRule.random,
  };

  String get key => switch (this) {
    DriverRule.lastDrove => 'last_drove',
    DriverRule.fewestDrives => 'fewest_drives',
    DriverRule.random => 'random',
    DriverRule.onlyCars => 'only_cars',
  };
}

class CarDriver {
  const CarDriver({
    required this.userId,
    required this.seats,
    required this.pickOrder,
    required this.rule,
    this.lastDrove,
  });

  final String userId;

  /// Seats including the driver's.
  final int seats;
  final int pickOrder;
  final DriverRule rule;

  /// The last day they drove for the group before today; null if never.
  final DateTime? lastDrove;

  /// Passenger seat numbers, front first: 1 .. seats - 1.
  Iterable<int> get passengerSeats sync* {
    for (var i = 1; i < seats; i++) {
      yield i;
    }
  }

  /// Seat rows: the driver (0) and the front seat, then the rest. A 7-seater
  /// has a middle row of three.
  List<List<int>> get rows => switch (seats) {
    <= 2 => [
      [0, 1],
    ],
    4 => [
      [0, 1],
      [2, 3],
    ],
    5 => [
      [0, 1],
      [2, 3, 4],
    ],
    7 => [
      [0, 1],
      [2, 3, 4],
      [5, 6],
    ],
    _ => [
      [0, 1],
      [for (var i = 2; i < seats; i++) i],
    ],
  };

  factory CarDriver.fromJson(Map<String, dynamic> json) => CarDriver(
    userId: json['user_id'] as String,
    seats: (json['seats'] as num).toInt(),
    pickOrder: (json['pick_order'] as num).toInt(),
    rule: DriverRule.fromKey(json['rule']),
    lastDrove: switch (json['last_drove']) {
      final String d => DateTime.parse(d),
      _ => null,
    },
  );

  Map<String, dynamic> toJson() => {
    'user_id': userId,
    'seats': seats,
    'pick_order': pickOrder,
    'rule': rule.key,
    'last_drove': lastDrove?.toIso8601String(),
  };
}

class CarSeat {
  const CarSeat({
    required this.driverId,
    required this.seatNo,
    required this.userId,
    this.auto = false,
  });

  final String driverId;
  final int seatNo;
  final String userId;

  /// Placed by "Yola çıkıyoruz" rather than picked.
  final bool auto;

  factory CarSeat.fromJson(Map<String, dynamic> json) => CarSeat(
    driverId: json['driver_id'] as String,
    seatNo: (json['seat_no'] as num).toInt(),
    userId: json['user_id'] as String,
    auto: json['auto'] as bool? ?? false,
  );

  Map<String, dynamic> toJson() => {
    'driver_id': driverId,
    'seat_no': seatNo,
    'user_id': userId,
    'auto': auto,
  };
}

/// Today's cars: drivers in pick order, taken seats, and who's going.
class CarDay {
  const CarDay({
    this.drivers = const [],
    this.seats = const [],
    this.going = const {},
  });

  final List<CarDriver> drivers;
  final List<CarSeat> seats;

  /// Going (true) or not ("Gelmiyorum", false), by user id.
  final Map<String, bool> going;

  bool get isEmpty => drivers.isEmpty;

  CarDriver? driver(String userId) =>
      drivers.where((d) => d.userId == userId).firstOrNull;

  CarSeat? seatOf(String userId) =>
      seats.where((s) => s.userId == userId).firstOrNull;

  CarSeat? at(String driverId, int seatNo) => seats
      .where((s) => s.driverId == driverId && s.seatNo == seatNo)
      .firstOrNull;

  bool isGoing(String userId) => going[userId] ?? false;

  /// People going who neither drive nor have a seat yet.
  List<String> get unseated => [
    for (final MapEntry(key: id, value: on) in going.entries)
      if (on && driver(id) == null && seatOf(id) == null) id,
  ];

  int get totalSeats => drivers.fold(0, (sum, d) => sum + d.seats);

  int get goingCount => going.values.where((on) => on).length;

  factory CarDay.fromJson(Map<String, dynamic> json) => CarDay(
    drivers: [
      for (final d in json['drivers'] as List? ?? const [])
        CarDriver.fromJson(d as Map<String, dynamic>),
    ],
    seats: [
      for (final s in json['seats'] as List? ?? const [])
        CarSeat.fromJson(s as Map<String, dynamic>),
    ],
    going: {
      for (final MapEntry(:key, :value)
          in (json['going'] as Map? ?? const {}).entries)
        key as String: value as bool,
    },
  );

  Map<String, dynamic> toJson() => {
    'drivers': [for (final d in drivers) d.toJson()],
    'seats': [for (final s in seats) s.toJson()],
    'going': going,
  };
}
