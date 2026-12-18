// A line: ordered stations with a fare for every pair of stations.
String fareKey(String a, String b) => a.compareTo(b) < 0 ? '$a|$b' : '$b|$a';

// ---------------------------------------------------------------------------
// Lines + app settings
// ---------------------------------------------------------------------------
class Line {
  final String id;
  String name;
  List<String> stations;
  Map<String, int> fares; // key = fareKey(a, b), same fare both directions

  Line({
    required this.id,
    required this.name,
    required this.stations,
    Map<String, int>? fares,
  }) : fares = fares ?? {};

  int fare(String a, String b) => fares[fareKey(a, b)] ?? 0;

  Map<String, dynamic> toJson() =>
      {'id': id, 'name': name, 'stations': stations, 'fares': fares};

  factory Line.fromJson(Map<String, dynamic> j) => Line(
    id: j['id'] as String,
    name: j['name'] as String,
    stations: List<String>.from(j['stations'] as List),
    fares: Map<String, int>.from(j['fares'] as Map),
  );

  // DEMO values: edit them from the settings screen.
  static Line demo() {
    const list = <List<Object>>[
      ['بنها', 'طوخ', 10],
      ['بنها', 'قها', 15],
      ['بنها', 'قليوب', 18],
      ['بنها', 'القاهرة', 20],
      ['طوخ', 'قها', 5],
      ['طوخ', 'قليوب', 8],
      ['طوخ', 'القاهرة', 10],
      ['قها', 'قليوب', 5],
      ['قها', 'القاهرة', 10],
      ['قليوب', 'القاهرة', 7],
    ];
    return Line(
      id: 'demo',
      name: 'بنها – القاهرة',
      stations: ['بنها', 'طوخ', 'قها', 'قليوب', 'القاهرة'],
      fares: {
        for (final r in list) fareKey(r[0] as String, r[1] as String): r[2] as int,
      },
    );
  }
}
