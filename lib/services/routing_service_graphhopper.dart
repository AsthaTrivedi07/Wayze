import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

/// Alternative routing service using GraphHopper API
/// This is a backup if OpenRouteService doesn't work
class GraphHopperRoutingService {
  static const String _baseUrl = 'https://graphhopper.com/api/1';
  
  // Free API key - get your own at https://graphhopper.com/dashboard/
  static const String _apiKey = 'YOUR_GRAPHHOPPER_KEY';

  /// Generate route between two points
  Future<RouteResult?> getRoute(
    LatLng start,
    LatLng end,
  ) async {
    try {
      final url = Uri.parse(
        '$_baseUrl/route?'
        'point=${start.latitude},${start.longitude}&'
        'point=${end.latitude},${end.longitude}&'
        'vehicle=car&'
        'locale=en&'
        'key=$_apiKey'
      );

      final response = await http.get(url);

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return RouteResult.fromGraphHopperJson(data);
      } else {
        print('GraphHopper routing error: ${response.statusCode} - ${response.body}');
      }
    } catch (e) {
      print('GraphHopper routing exception: $e');
    }

    return null;
  }
}

/// Simple route result
class RouteResult {
  final List<LatLng> coordinates;
  final double distance; // in kilometers
  final double duration; // in seconds

  RouteResult({
    required this.coordinates,
    required this.distance,
    required this.duration,
  });

  factory RouteResult.fromGraphHopperJson(Map<String, dynamic> json) {
    final paths = json['paths'] as List;
    if (paths.isEmpty) {
      throw Exception('No routes found');
    }

    final path = paths[0];
    final points = path['points']['coordinates'] as List;
    
    return RouteResult(
      coordinates: points
          .map((coord) => LatLng(coord[1].toDouble(), coord[0].toDouble()))
          .toList(),
      distance: (path['distance'] / 1000).toDouble(),
      duration: (path['time'] / 1000).toDouble(),
    );
  }

  String get formattedDistance {
    if (distance < 1) {
      return '${(distance * 1000).toStringAsFixed(0)} m';
    }
    return '${distance.toStringAsFixed(1)} km';
  }

  String get formattedDuration {
    final minutes = (duration / 60).round();
    if (minutes < 60) {
      return '$minutes min';
    }
    final hours = minutes ~/ 60;
    final remainingMinutes = minutes % 60;
    return '$hours h $remainingMinutes min';
  }
}
