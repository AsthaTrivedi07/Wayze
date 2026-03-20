import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import '../models/navigation_models.dart';
import 'routing_service_mock.dart';

/// Routing service with dual-mode support:
/// 1. PRIMARY: OpenRouteService API with turn-by-turn instructions
/// 2. FALLBACK: Mock routing service for demo stability
class RoutingService {
  static const String _baseUrl = 'https://api.openrouteservice.org/v2';
  
  // IMPORTANT: Get your own FREE API key from https://openrouteservice.org/dev/#/signup
  // Replace this with your actual API key
  static const String _apiKey = 'YOUR_API_KEY_HERE';
  
  final MockRoutingService _mockService = MockRoutingService();

  /// Generate route with automatic fallback
  /// Tries OpenRouteService first, falls back to mock if it fails
  Future<RouteResult?> getRoute(
    LatLng start,
    LatLng end, {
    String profile = 'driving-car',
  }) async {
    print('\n🗺️  ===== ROUTING SERVICE (DUAL MODE) =====');
    print('📍 START: ${start.latitude}, ${start.longitude}');
    print('📍 END: ${end.latitude}, ${end.longitude}');
    
    // Try PRIMARY routing with OpenRouteService
    if (_apiKey != 'YOUR_API_KEY_HERE' && _apiKey.isNotEmpty) {
      print('🌐 Attempting OpenRouteService API...');
      try {
        final result = await _getRouteFromAPI(start, end, profile);
        if (result != null) {
          print('✅ OpenRouteService API successful!');
          print('   Navigation steps: ${result.navigationSteps.length}');
          return result;
        }
      } catch (e) {
        print('⚠️  OpenRouteService API failed: $e');
        print('   Falling back to mock routing...');
      }
    } else {
      print('ℹ️  No API key configured, using mock routing');
    }
    
    // FALLBACK to mock routing
    print('🎭 Using mock routing service...');
    final mockResult = await _mockService.getRoute(start, end);
    
    if (mockResult != null) {
      // Add mock navigation steps
      final steps = _generateMockNavigationSteps(
        start,
        end,
        mockResult.distance,
      );
      
      return RouteResult(
        coordinates: mockResult.coordinates,
        distance: mockResult.distance,
        duration: mockResult.duration,
        navigationSteps: steps,
      );
    }
    
    print('❌ Both routing methods failed');
    return null;
  }

  /// PRIMARY: Get route from OpenRouteService API
  Future<RouteResult?> _getRouteFromAPI(
    LatLng start,
    LatLng end,
    String profile,
  ) async {
    try {
      final url = Uri.parse('$_baseUrl/directions/$profile');
      
      // Request body with instructions enabled
      final body = json.encode({
        'coordinates': [
          [start.longitude, start.latitude],
          [end.longitude, end.latitude],
        ],
        'instructions': true,
        'geometry_format': 'polyline',
        'elevation': false,
        'units': 'km',
      });

      print('📤 API Request URL: $url');
      print('📤 Request body: $body');

      final response = await http.post(
        url,
        headers: {
          'Authorization': _apiKey,
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: body,
      ).timeout(const Duration(seconds: 10));

      print('📥 API Response: ${response.statusCode}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return _parseOpenRouteServiceResponse(data);
      } else {
        print('❌ API Error: ${response.statusCode} - ${response.body}');
        return null;
      }
    } catch (e) {
      print('❌ API Exception: $e');
      return null;
    }
  }

  /// Parse OpenRouteService response
  RouteResult _parseOpenRouteServiceResponse(Map<String, dynamic> json) {
    final routes = json['routes'] as List;
    if (routes.isEmpty) {
      throw Exception('No routes found in API response');
    }

    final route = routes[0];
    final segments = route['segments'] as List;
    
    // Parse coordinates from geometry
    final geometry = route['geometry'];
    List<LatLng> coordinates;
    
    if (geometry is String) {
      // Polyline format - decode it
      coordinates = _decodePolyline(geometry);
    } else if (geometry is Map && geometry['coordinates'] != null) {
      // GeoJSON format
      final coords = geometry['coordinates'] as List;
      coordinates = coords
          .map((coord) => LatLng(coord[1].toDouble(), coord[0].toDouble()))
          .toList();
    } else {
      throw Exception('Unknown geometry format');
    }

    // Parse navigation steps from all segments
    final List<NavigationStep> navigationSteps = [];
    for (final segment in segments) {
      final steps = segment['steps'] as List;
      for (final step in steps) {
        navigationSteps.add(NavigationStep.fromOpenRouteService(step));
      }
    }

    final summary = route['summary'];
    
    return RouteResult(
      coordinates: coordinates,
      distance: (summary['distance'] ?? 0).toDouble(),
      duration: (summary['duration'] ?? 0).toDouble(),
      navigationSteps: navigationSteps,
    );
  }

  /// Decode polyline string to coordinates
  List<LatLng> _decodePolyline(String encoded) {
    List<LatLng> points = [];
    int index = 0;
    int len = encoded.length;
    int lat = 0;
    int lng = 0;

    while (index < len) {
      int b;
      int shift = 0;
      int result = 0;
      do {
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20);
      int dlat = ((result & 1) != 0 ? ~(result >> 1) : (result >> 1));
      lat += dlat;

      shift = 0;
      result = 0;
      do {
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20);
      int dlng = ((result & 1) != 0 ? ~(result >> 1) : (result >> 1));
      lng += dlng;

      points.add(LatLng(lat / 1e5, lng / 1e5));
    }

    return points;
  }

  /// FALLBACK: Generate mock navigation steps
  List<NavigationStep> _generateMockNavigationSteps(
    LatLng start,
    LatLng end,
    double totalDistance,
  ) {
    final steps = <NavigationStep>[];
    
    // Calculate intermediate points along the route
    final lat1 = start.latitude;
    final lng1 = start.longitude;
    final lat2 = end.latitude;
    final lng2 = end.longitude;
    
    // Depart (at start)
    steps.add(NavigationStep(
      instruction: 'Head toward destination',
      distance: totalDistance * 0.1,
      duration: (totalDistance * 0.1 / 50) * 3600,
      roadName: 'Local Road',
      type: 11, // Depart
      coordinate: start,
    ));
    
    // Continue (25% along route)
    if (totalDistance > 20) {
      steps.add(NavigationStep(
        instruction: 'Continue on main road',
        distance: totalDistance * 0.6,
        duration: (totalDistance * 0.6 / 60) * 3600,
        roadName: 'NH-27',
        type: 0, // Straight
        coordinate: LatLng(
          lat1 + (lat2 - lat1) * 0.25,
          lng1 + (lng2 - lng1) * 0.25,
        ),
      ));
    }
    
    // Turn (75% along route)
    if (totalDistance > 10) {
      steps.add(NavigationStep(
        instruction: 'Turn right toward destination',
        distance: totalDistance * 0.2,
        duration: (totalDistance * 0.2 / 50) * 3600,
        roadName: 'State Highway',
        type: 1, // Right turn
        coordinate: LatLng(
          lat1 + (lat2 - lat1) * 0.75,
          lng1 + (lng2 - lng1) * 0.75,
        ),
      ));
    }
    
    // Arrive (at end)
    steps.add(NavigationStep(
      instruction: 'Arrive at destination',
      distance: totalDistance * 0.1,
      duration: (totalDistance * 0.1 / 40) * 3600,
      roadName: 'Destination Road',
      type: 10, // Destination
      coordinate: end,
    ));
    
    print('🎭 Generated ${steps.length} mock navigation steps with coordinates');
    return steps;
  }
}
