import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'dart:math' as math;
import '../config/api_config.dart';

/// Traffic level enumeration for visual representation
enum TrafficLevel {
  low,    // Green - Free flow traffic
  medium, // Orange - Moderate congestion
  high,   // Red - Heavy congestion
}

/// Route segment for per-segment traffic visualization
class RouteSegment {
  final LatLng start;
  final LatLng end;
  final TrafficLevel traffic;
  final double distance; // in kilometers
  final int segmentIndex;
  final String? roadName;
  final List<LatLng>? _points; // Optional: store all points for better polyline rendering

  RouteSegment({
    required this.start,
    required this.end,
    required this.traffic,
    required this.distance,
    required this.segmentIndex,
    this.roadName,
    List<LatLng>? points, // Optional: for chunked segments with multiple points
  }) : _points = points;

  /// Get segment as a list of points for polyline rendering
  /// Returns stored points if available, otherwise just start and end
  List<LatLng> get points => _points ?? [start, end];

  /// Get traffic color for visualization
  Color get trafficColor {
    switch (traffic) {
      case TrafficLevel.low:
        return const Color(0xFF4CAF50); // Green
      case TrafficLevel.medium:
        return const Color(0xFFFF9800); // Orange
      case TrafficLevel.high:
        return const Color(0xFFF44336); // Red
    }
  }

  /// Calculate distance between start and end points
  static double calculateDistance(LatLng start, LatLng end) {
    const double earthRadius = 6371; // Earth's radius in kilometers
    
    final double lat1Rad = start.latitude * (math.pi / 180);
    final double lat2Rad = end.latitude * (math.pi / 180);
    final double deltaLatRad = (end.latitude - start.latitude) * (math.pi / 180);
    final double deltaLngRad = (end.longitude - start.longitude) * (math.pi / 180);

    final double a = math.sin(deltaLatRad / 2) * math.sin(deltaLatRad / 2) +
        math.cos(lat1Rad) * math.cos(lat2Rad) *
        math.sin(deltaLngRad / 2) * math.sin(deltaLngRad / 2);
    final double c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));

    return earthRadius * c;
  }

  @override
  String toString() => 'RouteSegment($segmentIndex: ${start.latitude.toStringAsFixed(4)},${start.longitude.toStringAsFixed(4)} -> ${end.latitude.toStringAsFixed(4)},${end.longitude.toStringAsFixed(4)}, ${traffic.name}, ${distance.toStringAsFixed(2)}km)';
}

/// HERE Traffic API flow data model
class HereTrafficFlow {
  final String roadName;
  final double speedLimit;
  final double currentSpeed;
  final double jamFactor; // 0.0 to 10.0 (higher = more congested)
  final double confidence; // 0.0 to 1.0 (higher = more reliable)
  final List<LatLng> shape; // Road segment coordinates
  final TrafficLevel trafficLevel;

  HereTrafficFlow({
    required this.roadName,
    required this.speedLimit,
    required this.currentSpeed,
    required this.jamFactor,
    required this.confidence,
    required this.shape,
    required this.trafficLevel,
  });

  /// Calculate speed ratio (current speed / speed limit)
  double get speedRatio => speedLimit > 0 ? currentSpeed / speedLimit : 1.0;

  /// Factory constructor from HERE API response
  factory HereTrafficFlow.fromJson(Map<String, dynamic> json) {
    final currentFlow = json['currentFlow'] ?? {};
    final speedLimit = (currentFlow['speedLimit'] ?? 50.0).toDouble();
    final speed = (currentFlow['speed'] ?? speedLimit).toDouble();
    final jamFactor = (currentFlow['jamFactor'] ?? 0.0).toDouble();
    final confidence = (currentFlow['confidence'] ?? 0.5).toDouble();
    
    // Extract shape coordinates
    final shapeCoords = <LatLng>[];
    final location = json['location'];
    if (location != null && location['shape'] != null) {
      final shapePoints = location['shape']['links'] as List? ?? [];
      for (final link in shapePoints) {
        final points = link['points'] as List? ?? [];
        for (final point in points) {
          if (point['lat'] != null && point['lng'] != null) {
            shapeCoords.add(LatLng(
              point['lat'].toDouble(),
              point['lng'].toDouble(),
            ));
          }
        }
      }
    }

    // Calculate traffic level based on speed ratio
    final speedRatio = speedLimit > 0 ? speed / speedLimit : 1.0;
    TrafficLevel level;
    if (speedRatio > ApiConfig.lowTrafficThreshold) {
      level = TrafficLevel.low;
    } else if (speedRatio > ApiConfig.mediumTrafficThreshold) {
      level = TrafficLevel.medium;
    } else {
      level = TrafficLevel.high;
    }

    return HereTrafficFlow(
      roadName: location?['description'] ?? 'Unknown Road',
      speedLimit: speedLimit,
      currentSpeed: speed,
      jamFactor: jamFactor,
      confidence: confidence,
      shape: shapeCoords,
      trafficLevel: level,
    );
  }
}

/// Bounding box for HERE Traffic API requests
class BoundingBox {
  final double minLat;
  final double minLng;
  final double maxLat;
  final double maxLng;

  BoundingBox({
    required this.minLat,
    required this.minLng,
    required this.maxLat,
    required this.maxLng,
  });

  /// Create bounding box from route points with padding
  factory BoundingBox.fromRoute(List<LatLng> routePoints, {double padding = 0.01}) {
    if (routePoints.isEmpty) {
      throw ArgumentError('Route points cannot be empty');
    }

    double minLat = routePoints.first.latitude;
    double maxLat = routePoints.first.latitude;
    double minLng = routePoints.first.longitude;
    double maxLng = routePoints.first.longitude;

    for (final point in routePoints) {
      minLat = math.min(minLat, point.latitude);
      maxLat = math.max(maxLat, point.latitude);
      minLng = math.min(minLng, point.longitude);
      maxLng = math.max(maxLng, point.longitude);
    }

    return BoundingBox(
      minLat: minLat - padding,
      minLng: minLng - padding,
      maxLat: maxLat + padding,
      maxLng: maxLng + padding,
    );
  }

  /// Convert to HERE API format: "minLat,minLng,maxLat,maxLng"
  String toHereFormat() => '$minLat,$minLng,$maxLat,$maxLng';

  @override
  String toString() => 'BoundingBox($minLat, $minLng, $maxLat, $maxLng)';
}

/// Enhanced traffic segment with HERE data integration
class EnhancedTrafficSegment {
  final List<LatLng> points;
  final TrafficLevel trafficLevel;
  final String source; // 'here' or 'ai'
  final double? speedRatio;
  final double? jamFactor;
  final double? confidence;
  final String? roadName;

  EnhancedTrafficSegment({
    required this.points,
    required this.trafficLevel,
    required this.source,
    this.speedRatio,
    this.jamFactor,
    this.confidence,
    this.roadName,
  });

  /// Create from HERE traffic flow data
  factory EnhancedTrafficSegment.fromHereFlow(HereTrafficFlow flow) {
    return EnhancedTrafficSegment(
      points: flow.shape,
      trafficLevel: flow.trafficLevel,
      source: 'here',
      speedRatio: flow.speedRatio,
      jamFactor: flow.jamFactor,
      confidence: flow.confidence,
      roadName: flow.roadName,
    );
  }

  /// Create from AI traffic analysis (fallback)
  factory EnhancedTrafficSegment.fromAI(
    List<LatLng> points,
    TrafficLevel level,
    String reason,
  ) {
    return EnhancedTrafficSegment(
      points: points,
      trafficLevel: level,
      source: 'ai',
      roadName: reason,
    );
  }

  /// Get traffic description for UI
  String get trafficDescription {
    switch (trafficLevel) {
      case TrafficLevel.low:
        return source == 'here' 
            ? 'Free flow (${(speedRatio! * 100).toInt()}% speed)'
            : 'Light traffic';
      case TrafficLevel.medium:
        return source == 'here'
            ? 'Moderate traffic (${(speedRatio! * 100).toInt()}% speed)'
            : 'Moderate traffic';
      case TrafficLevel.high:
        return source == 'here'
            ? 'Heavy congestion (${(speedRatio! * 100).toInt()}% speed)'
            : 'Heavy traffic';
    }
  }
}