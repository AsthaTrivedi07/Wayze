import 'package:latlong2/latlong.dart';
import 'dart:math' show sqrt, sin, cos, atan2, pi;
import '../models/navigation_models.dart';

/// Mock routing service for testing without API keys
/// Generates a simple straight-line route with waypoints
class MockRoutingService {
  /// Generate a mock route between two points
  Future<RouteResult?> getRoute(
    LatLng start,
    LatLng end,
  ) async {
    print('\n🗺️  ===== MOCK ROUTING SERVICE =====');
    print('📍 START: ${start.latitude}, ${start.longitude}');
    print('📍 END: ${end.latitude}, ${end.longitude}');
    
    // Simulate API delay
    await Future.delayed(const Duration(milliseconds: 500));

    // Generate waypoints along the route
    final coordinates = _generateWaypoints(start, end, 30);
    print('✅ Generated ${coordinates.length} waypoints');
    
    // Calculate straight-line distance
    final straightDistance = _calculateDistance(start, end);
    print('📏 Straight-line distance: ${straightDistance.toStringAsFixed(2)} km');
    
    // Add 20-30% for road curves and detours (realistic road distance)
    final roadDistance = straightDistance * 1.25;
    print('🛣️  Road distance (with curves): ${roadDistance.toStringAsFixed(2)} km');
    
    // Estimate duration (assuming 50 km/h average speed in cities, 70 km/h on highways)
    final avgSpeed = straightDistance > 100 ? 70.0 : 50.0;
    final duration = (roadDistance / avgSpeed) * 3600; // in seconds
    final hours = (duration / 3600).floor();
    final minutes = ((duration % 3600) / 60).round();
    print('⏱️  Estimated duration: ${hours}h ${minutes}min (avg speed: ${avgSpeed.toStringAsFixed(0)} km/h)');
    print('===== ROUTING COMPLETE =====\n');

    return RouteResult(
      coordinates: coordinates,
      distance: roadDistance,
      duration: duration,
      navigationSteps: [], // Will be added by RoutingService
    );
  }

  /// Generate waypoints between start and end (made public for step generation)
  List<LatLng> generateWaypoints(LatLng start, LatLng end, int count) {
    final waypoints = <LatLng>[];
    
    // Create a slight curve perpendicular to the direct line
    final perpLat = -(end.longitude - start.longitude) * 0.05;
    final perpLng = (end.latitude - start.latitude) * 0.05;
    
    for (int i = 0; i <= count; i++) {
      final t = i / count;
      
      // Linear interpolation
      final lat = start.latitude + (end.latitude - start.latitude) * t;
      final lng = start.longitude + (end.longitude - start.longitude) * t;
      
      // Add parabolic curve for realistic road path
      final curveAmount = 4 * t * (1 - t); // Maximum at t=0.5
      final curveLat = lat + perpLat * curveAmount;
      final curveLng = lng + perpLng * curveAmount;
      
      waypoints.add(LatLng(curveLat, curveLng));
    }
    
    return waypoints;
  }

  /// Generate waypoints between start and end (private method for internal use)
  List<LatLng> _generateWaypoints(LatLng start, LatLng end, int count) {
    return generateWaypoints(start, end, count);
  }

  /// Calculate distance between two points (Haversine formula)
  double _calculateDistance(LatLng start, LatLng end) {
    const double earthRadius = 6371; // km

    final lat1 = _toRadians(start.latitude);
    final lat2 = _toRadians(end.latitude);
    final dLat = _toRadians(end.latitude - start.latitude);
    final dLng = _toRadians(end.longitude - start.longitude);

    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(lat1) * cos(lat2) * sin(dLng / 2) * sin(dLng / 2);

    final c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return earthRadius * c;
  }

  double _toRadians(double degrees) => degrees * (pi / 180);
}
