import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:math';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Safe & Fast Routes',
      theme: ThemeData(primarySwatch: Colors.blue),
      home: const MapPage(),
      debugShowCheckedModeBanner: false,
    );
  }
}

class MapPage extends StatefulWidget {
  const MapPage({super.key});

  @override
  State<MapPage> createState() => _MapPageState();
}

class _MapPageState extends State<MapPage> {
  LatLng? start;
  LatLng? end;
  String startName = '';
  String endName = '';

  List<LatLng> fastestRoute = [];
  List<LatLng> safestRoute = [];

  double fastestDistance = 0; // meters
  double safestDistance = 0; // meters

  int fastestRouteLights = 0;
  int safestRouteLights = 0;
  int safestRouteCrowd = 0;
  int safestRouteCrime = 0;
  int safestRouteScore = 0;

  final Random random = Random();
  bool showFastest = true;
  bool showSafest = true;
  bool nightMode = false;

  // Reverse geocoding using OSM Nominatim API
  Future<String> getPlaceName(LatLng point) async {
    final url =
        'https://nominatim.openstreetmap.org/reverse?lat=${point.latitude}&lon=${point.longitude}&format=json';
    final response = await http.get(Uri.parse(url), headers: {
      'User-Agent': 'flutter-app'
    });
    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      return data['display_name'] ?? '';
    } else {
      return '';
    }
  }

  // Get multiple routes from OSRM
  Future<List<Map<String, dynamic>>> getRoutes(LatLng start, LatLng end) async {
    final url =
        'https://router.project-osrm.org/route/v1/driving/${start.longitude},${start.latitude};${end.longitude},${end.latitude}?overview=full&geometries=geojson&alternatives=true';
    final response = await http.get(Uri.parse(url));
    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      List<Map<String, dynamic>> routes = [];
      for (var route in data['routes']) {
        final coords = route['geometry']['coordinates'] as List;
        final points = coords.map((c) => LatLng(c[1], c[0])).toList();
        routes.add({
          'points': points,
          'distance': route['distance'],
          'duration': route['duration'],
        });
      }
      return routes;
    } else {
      return [];
    }
  }

  int simulateStreetLights(List<LatLng> points) {
    int total = 0;
    for (var i = 0; i < points.length - 1; i++) {
      total += 1 + random.nextInt(4);
    }
    return total;
  }

  int simulateCrowdDensity(List<LatLng> points) {
    int total = 0;
    for (var i = 0; i < points.length - 1; i++) {
      total += random.nextInt(6);
    }
    return total;
  }

  int simulateCrimeScore(List<LatLng> points) {
    int total = 0;
    for (var i = 0; i < points.length - 1; i++) {
      total += random.nextInt(6);
    }
    return total;
  }

  int computeSafetyScore(int lights, int crowd, int crime) {
    return (lights * 2) + (crowd * 1) + ((15 - crime) * 3);
  }

  void onMapTap(TapPosition tapPosition, LatLng point) async {
    if (start == null) {
      start = point;
      startName = await getPlaceName(point);
    } else if (end == null) {
      end = point;
      endName = await getPlaceName(point);

      final routes = await getRoutes(start!, end!);
      if (routes.isNotEmpty) {
        // Fastest route by distance
        routes.sort((a, b) =>
            (a['distance'] as double).compareTo(b['distance'] as double));
        fastestRoute = routes[0]['points'];
        fastestDistance = routes[0]['distance'];
        fastestRouteLights = simulateStreetLights(fastestRoute);

        // Safest route by safety score
        safestRouteScore = -1;
        for (var route in routes) {
          List<LatLng> points = route['points'];
          int lights = simulateStreetLights(points);
          int crowd = simulateCrowdDensity(points);
          int crime = simulateCrimeScore(points);
          int score = computeSafetyScore(lights, crowd, crime);

          if (score > safestRouteScore) {
            safestRouteScore = score;
            safestRoute = points;
            safestDistance = route['distance'];
            safestRouteLights = lights;
            safestRouteCrowd = crowd;
            safestRouteCrime = crime;
          }
        }
      }
    } else {
      // Reset
      start = point;
      end = null;
      startName = await getPlaceName(point);
      endName = '';
      fastestRoute = [];
      safestRoute = [];
      fastestDistance = 0;
      safestDistance = 0;
      fastestRouteLights = 0;
      safestRouteLights = 0;
      safestRouteCrowd = 0;
      safestRouteCrime = 0;
      safestRouteScore = 0;
    }

    setState(() {});
  }

  String formatDistance(double meters) {
    if (meters >= 1000) {
      return "${(meters / 1000).toStringAsFixed(2)} km";
    }
    return "${meters.toStringAsFixed(0)} m";
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          FlutterMap(
            options: MapOptions(
              initialCenter: LatLng(9.9312, 76.2673),
              initialZoom: 14.0,
              onTap: onMapTap,
            ),
            children: [
              TileLayer(
                urlTemplate: nightMode
                    ? "https://tile.stamen.com/toner-lite/{z}/{x}/{y}.png"
                    : "https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png",
                subdomains: const ['a', 'b', 'c'],
                userAgentPackageName: 'com.example.yourapp',
              ),
              MarkerLayer(
                markers: [
                  if (start != null)
                    Marker(
                      point: start!,
                      width: 80,
                      height: 80,
                      child: const Icon(
                        Icons.location_pin,
                        size: 50,
                        color: Colors.green,
                      ),
                    ),
                  if (end != null)
                    Marker(
                      point: end!,
                      width: 80,
                      height: 80,
                      child: const Icon(
                        Icons.location_pin,
                        size: 50,
                        color: Colors.red,
                      ),
                    ),
                ],
              ),
              if (showFastest && fastestRoute.isNotEmpty)
                PolylineLayer(
                  polylines: [
                    Polyline(
                      points: fastestRoute,
                      color: Colors.orange.withOpacity(0.8),
                      strokeWidth: 6,
                    ),
                  ],
                ),
              if (showSafest && safestRoute.isNotEmpty)
                PolylineLayer(
                  polylines: [
                    Polyline(
                      points: safestRoute,
                      color: Colors.blue.withOpacity(0.8),
                      strokeWidth: 6,
                    ),
                  ],
                ),
            ],
          ),
          Positioned(
            top: 40,
            left: 16,
            right: 16,
            child: Card(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
              elevation: 8,
              color: Colors.white.withOpacity(0.95),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Start: ${startName.isEmpty ? 'Tap map' : startName}',
                      style: const TextStyle(fontSize: 14),
                    ),
                    Text(
                      'End: ${endName.isEmpty ? 'Tap map' : endName}',
                      style: const TextStyle(fontSize: 14),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        FilterChip(
                          label: const Text('Fastest'),
                          selected: showFastest,
                          onSelected: (val) {
                            setState(() {
                              showFastest = val;
                            });
                          },
                        ),
                        const SizedBox(width: 8),
                        FilterChip(
                          label: const Text('Safest'),
                          selected: showSafest,
                          onSelected: (val) {
                            setState(() {
                              showSafest = val;
                            });
                          },
                        ),
                        const SizedBox(width: 8),
                        FilterChip(
                          label: const Text('Night Mode'),
                          selected: nightMode,
                          onSelected: (val) {
                            setState(() {
                              nightMode = val;
                            });
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          DraggableScrollableSheet(
            initialChildSize: 0.1,
            minChildSize: 0.1,
            maxChildSize: 0.25,
            builder: (context, scrollController) {
              return Container(
                decoration: const BoxDecoration(
                  color: Colors.white70,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                  boxShadow: [
                    BoxShadow(
                        color: Colors.black26,
                        blurRadius: 8,
                        offset: Offset(0, -2))
                  ],
                ),
                child: SingleChildScrollView(
                  controller: scrollController,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 5,
                          decoration: BoxDecoration(
                              color: Colors.grey,
                              borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (fastestRoute.isNotEmpty)
                        Text(
                          'Fastest Route (orange): ${formatDistance(fastestDistance)}, Lights: $fastestRouteLights',
                          style: const TextStyle(fontSize: 14),
                        ),
                      if (safestRoute.isNotEmpty)
                        Text(
                          'Safest Route (blue): ${formatDistance(safestDistance)}, Lights: $safestRouteLights, Crowd: $safestRouteCrowd, Crime Score: $safestRouteCrime, Safety Score: $safestRouteScore',
                          style: const TextStyle(fontSize: 14),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
