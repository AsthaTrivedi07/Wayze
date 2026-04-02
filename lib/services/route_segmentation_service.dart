import 'package:latlong2/latlong.dart';
import 'dart:math' as math;
import '../models/traffic_models.dart';
import '../models/navigation_models.dart';
import 'ai_traffic_service.dart';

/// Service for breaking routes into segments for traffic visualization
class RouteSegmentationService {
  
  /// Build route segments from route coordinates
  /// Each segment represents a chunk of the route for traffic mapping
  static List<RouteSegment> buildSegments(List<LatLng> points, {
    double maxSegmentDistance = 1.0, // Maximum segment length in km
    int chunkSize = 20, // Number of points per segment for better visualization
  }) {
    if (points.length < 2) {
      return [];
    }

    print('\n🔧 ===== ROUTE SEGMENTATION (CHUNKED) =====');
    print('📊 Input: ${points.length} route points');
    print('🎯 Chunk size: $chunkSize points per segment');

    final List<RouteSegment> segments = [];
    int segmentIndex = 0;

    // 🎯 FIXED APPROACH: Ensure each segment has enough points for curves
    for (int i = 0; i < points.length; i += chunkSize) {
      final chunkEnd = math.min(i + chunkSize, points.length);
      
      // 🔧 FIX: Ensure minimum segment size to preserve curves
      if (chunkEnd - i < 3) {
        // If remaining points are too few, merge with previous segment or skip
        if (segments.isNotEmpty && i > 0) {
          // Extend the last segment to include remaining points
          final lastSegment = segments.removeLast();
          final extendedPoints = points.sublist(lastSegment.segmentIndex * chunkSize, chunkEnd);
          
          // Recalculate distance for extended segment
          double totalDistance = 0.0;
          for (int j = 0; j < extendedPoints.length - 1; j++) {
            totalDistance += RouteSegment.calculateDistance(extendedPoints[j], extendedPoints[j + 1]);
          }
          
          segments.add(RouteSegment(
            start: extendedPoints.first,
            end: extendedPoints.last,
            traffic: lastSegment.traffic,
            distance: totalDistance,
            segmentIndex: lastSegment.segmentIndex,
            points: extendedPoints, // All points preserved
          ));
        }
        break;
      }
      
      final start = points[i];
      final end = points[chunkEnd - 1]; // Fix: use chunkEnd - 1
      
      // Calculate total distance for this chunk
      double totalDistance = 0.0;
      for (int j = i; j < chunkEnd - 1; j++) {
        totalDistance += RouteSegment.calculateDistance(points[j], points[j + 1]);
      }
      
      // Skip very short segments (< 50 meters total) to avoid clutter
      if (totalDistance < 0.05) {
        continue;
      }

      // 🔧 FIX: Create segment with all points in the chunk (preserving curves)
      final chunkPoints = points.sublist(i, chunkEnd);
      
      print('🔍 Segment $segmentIndex: ${chunkPoints.length} points (${totalDistance.toStringAsFixed(3)}km)');
      
      segments.add(RouteSegment(
        start: start,
        end: end,
        traffic: TrafficLevel.low, // Default to low traffic (will be overridden by AI)
        distance: totalDistance,
        segmentIndex: segmentIndex,
        points: chunkPoints, // 🎯 CRITICAL: Store all points for curve preservation
      ));
      
      segmentIndex++;
    }

    print('✅ Generated ${segments.length} chunked segments (reduced from ${points.length - 1} point-to-point)');
    print('📈 Reduction ratio: ${((1 - segments.length / (points.length - 1)) * 100).toStringAsFixed(1)}%');
    print('🎨 Average points per segment: ${(points.length / segments.length).toStringAsFixed(1)}');
    
    // 🔧 VALIDATION: Check for segments with too few points
    int invalidSegments = 0;
    for (final segment in segments) {
      if (segment.points.length < 3) {
        invalidSegments++;
        print('⚠️  WARNING: Segment ${segment.segmentIndex} has only ${segment.points.length} points');
      }
    }
    
    if (invalidSegments == 0) {
      print('✅ All segments have sufficient points for curve rendering');
    } else {
      print('❌ Found $invalidSegments segments with insufficient points');
    }
    
    print('=====================================\n');

    return segments;
  }

  /// Build segments from RouteResult
  static List<RouteSegment> buildSegmentsFromRoute(RouteResult route, {
    double maxSegmentDistance = 1.0,
    int chunkSize = 20, // 🎯 NEW: Chunk size for better visualization
  }) {
    return buildSegments(
      route.coordinates, 
      maxSegmentDistance: maxSegmentDistance,
      chunkSize: chunkSize,
    );
  }

  /// Apply traffic data to segments based on proximity to traffic flows
  /// Only overrides AI traffic when real traffic data is available and close enough
  static List<RouteSegment> applyTrafficData(
    List<RouteSegment> segments,
    List<EnhancedTrafficSegment> trafficData,
  ) {
    print('\n🔄 ===== APPLYING REAL TRAFFIC DATA OVERLAY =====');
    print('📊 Processing ${segments.length} segments with ${trafficData.length} real traffic sources');
    
    final updatedSegments = <RouteSegment>[];
    int overriddenCount = 0;
    int preservedCount = 0;

    for (int i = 0; i < segments.length; i++) {
      final segment = segments[i];
      
      // Start with AI-assigned traffic (preserve it by default)
      TrafficLevel finalTraffic = segment.traffic;
      String? roadName = segment.roadName;

      // Try to find matching real traffic data
      double minDistance = double.infinity;
      TrafficLevel? realTraffic;
      String? realRoadName;
      
      for (final trafficSegment in trafficData) {
        final distance = _calculateDistanceToTrafficSegment(segment, trafficSegment);
        if (distance < minDistance) {
          minDistance = distance;
          realTraffic = trafficSegment.trafficLevel;
          realRoadName = trafficSegment.roadName;
        }
      }

      // 🎯 FIXED LOGIC: Only override AI traffic if real data is close enough
      if (minDistance <= 0.1 && realTraffic != null) { // Within 100 meters
        finalTraffic = realTraffic;
        roadName = realRoadName;
        overriddenCount++;
        print('   Segment $i: AI ${segment.traffic.name} → Real ${realTraffic.name} (${(minDistance * 1000).toInt()}m)');
      } else {
        // ✅ PRESERVE AI TRAFFIC when no real data available
        preservedCount++;
        print('   Segment $i: Keeping AI ${segment.traffic.name} (no real data within 100m)');
      }

      updatedSegments.add(RouteSegment(
        start: segment.start,
        end: segment.end,
        traffic: finalTraffic, // Use final traffic (AI preserved or real override)
        distance: segment.distance,
        segmentIndex: segment.segmentIndex,
        roadName: roadName,
        points: segment.points, // 🔧 FIX: Preserve original route points to avoid straight lines
      ));
    }
    
    print('✅ Real traffic overlay complete:');
    print('   Overridden with real data: $overriddenCount segments');
    print('   Preserved AI traffic: $preservedCount segments');
    print('=====================================\n');

    return updatedSegments;
  }

  /// Calculate distance from route segment to traffic segment
  static double _calculateDistanceToTrafficSegment(
    RouteSegment routeSegment,
    EnhancedTrafficSegment trafficSegment,
  ) {
    if (trafficSegment.points.isEmpty) {
      return double.infinity;
    }

    // Find the closest point in the traffic segment to the route segment midpoint
    final routeMidpoint = LatLng(
      (routeSegment.start.latitude + routeSegment.end.latitude) / 2,
      (routeSegment.start.longitude + routeSegment.end.longitude) / 2,
    );

    double minDistance = double.infinity;
    for (final trafficPoint in trafficSegment.points) {
      final distance = RouteSegment.calculateDistance(routeMidpoint, trafficPoint);
      if (distance < minDistance) {
        minDistance = distance;
      }
    }

    return minDistance;
  }

  /// Get traffic statistics for segments
  static Map<String, dynamic> getTrafficStatistics(List<RouteSegment> segments) {
    if (segments.isEmpty) {
      return {
        'totalSegments': 0,
        'lowTrafficSegments': 0,
        'mediumTrafficSegments': 0,
        'highTrafficSegments': 0,
        'totalDistance': 0.0,
        'averageSegmentLength': 0.0,
      };
    }

    int lowCount = 0;
    int mediumCount = 0;
    int highCount = 0;
    double totalDistance = 0.0;

    for (final segment in segments) {
      totalDistance += segment.distance;
      switch (segment.traffic) {
        case TrafficLevel.low:
          lowCount++;
          break;
        case TrafficLevel.medium:
          mediumCount++;
          break;
        case TrafficLevel.high:
          highCount++;
          break;
      }
    }

    return {
      'totalSegments': segments.length,
      'lowTrafficSegments': lowCount,
      'mediumTrafficSegments': mediumCount,
      'highTrafficSegments': highCount,
      'totalDistance': totalDistance,
      'averageSegmentLength': totalDistance / segments.length,
      'lowTrafficPercentage': (lowCount / segments.length * 100).toStringAsFixed(1),
      'mediumTrafficPercentage': (mediumCount / segments.length * 100).toStringAsFixed(1),
      'highTrafficPercentage': (highCount / segments.length * 100).toStringAsFixed(1),
    };
  }

  /// Filter segments by traffic level
  static List<RouteSegment> filterSegmentsByTraffic(
    List<RouteSegment> segments,
    TrafficLevel trafficLevel,
  ) {
    return segments.where((segment) => segment.traffic == trafficLevel).toList();
  }

  /// Get segments within a specific distance range
  static List<RouteSegment> getSegmentsInRange(
    List<RouteSegment> segments,
    double minDistance,
    double maxDistance,
  ) {
    return segments.where((segment) => 
      segment.distance >= minDistance && segment.distance <= maxDistance
    ).toList();
  }

  /// Apply AI-powered traffic levels to segments
  static List<RouteSegment> applyAITrafficLevels(
    List<RouteSegment> segments, {
    DateTime? currentTime,
  }) {
    print('\n🤖 ===== AI TRAFFIC ASSIGNMENT =====');
    print('📊 Processing ${segments.length} segments');
    
    final segmentsWithAITraffic = AITrafficService.applyAITraffic(
      segments,
      currentTime: currentTime,
    );
    
    // Log AI traffic statistics
    final stats = getTrafficStatistics(segmentsWithAITraffic);
    print('✅ AI traffic levels assigned');
    print('📈 AI Traffic Distribution:');
    print('   Low traffic: ${stats['lowTrafficSegments']} (${stats['lowTrafficPercentage']}%)');
    print('   Medium traffic: ${stats['mediumTrafficSegments']} (${stats['mediumTrafficPercentage']}%)');
    print('   High traffic: ${stats['highTrafficSegments']} (${stats['highTrafficPercentage']}%)');
    
    return segmentsWithAITraffic;
  }

  /// Apply hybrid traffic (AI + real data)
  static List<RouteSegment> applyHybridTraffic(
    List<RouteSegment> segments,
    List<EnhancedTrafficSegment> realTrafficData, {
    DateTime? currentTime,
  }) {
    print('\n🔄 ===== HYBRID TRAFFIC ASSIGNMENT =====');
    print('📊 Input: ${segments.length} segments, ${realTrafficData.length} real traffic sources');
    
    // First apply AI traffic as baseline
    print('\n🤖 Step 1: Applying AI traffic baseline...');
    var hybridSegments = applyAITrafficLevels(segments, currentTime: currentTime);
    
    // Log AI baseline statistics
    final aiStats = getTrafficStatistics(hybridSegments);
    print('📈 AI Baseline Distribution:');
    print('   Low traffic: ${aiStats['lowTrafficSegments']} (${aiStats['lowTrafficPercentage']}%)');
    print('   Medium traffic: ${aiStats['mediumTrafficSegments']} (${aiStats['mediumTrafficPercentage']}%)');
    print('   High traffic: ${aiStats['highTrafficSegments']} (${aiStats['highTrafficPercentage']}%)');
    
    // Then overlay with real traffic data where available (preserving AI where not)
    if (realTrafficData.isNotEmpty) {
      print('\n🌐 Step 2: Overlaying real traffic data (preserving AI where no real data)...');
      hybridSegments = applyTrafficData(hybridSegments, realTrafficData);
    } else {
      print('\n⚠️  No real traffic data available - keeping AI baseline');
    }
    
    // Log final hybrid statistics
    final finalStats = getTrafficStatistics(hybridSegments);
    print('\n✅ Hybrid traffic assignment complete');
    print('📈 Final Hybrid Distribution:');
    print('   Low traffic: ${finalStats['lowTrafficSegments']} (${finalStats['lowTrafficPercentage']}%)');
    print('   Medium traffic: ${finalStats['mediumTrafficSegments']} (${finalStats['mediumTrafficPercentage']}%)');
    print('   High traffic: ${finalStats['highTrafficSegments']} (${finalStats['highTrafficPercentage']}%)');
    
    // Debug: Show per-segment traffic levels
    print('\n🔍 Per-Segment Traffic Levels:');
    for (int i = 0; i < hybridSegments.length && i < 10; i++) { // Show first 10 segments
      final segment = hybridSegments[i];
      print('   Segment $i → ${segment.traffic.name.toUpperCase()}');
    }
    if (hybridSegments.length > 10) {
      print('   ... and ${hybridSegments.length - 10} more segments');
    }
    print('=====================================\n');
    
    return hybridSegments;
  }

  /// Get traffic explanation for a specific segment
  static String getSegmentTrafficExplanation(RouteSegment segment, {
    DateTime? currentTime,
  }) {
    return AITrafficService.getTrafficExplanation(
      segment.start,
      segment.traffic,
      currentTime: currentTime,
    );
  }

  /// Analyze traffic patterns across the route
  static Map<String, dynamic> analyzeTrafficPatterns(
    List<RouteSegment> segments, {
    DateTime? currentTime,
  }) {
    final time = currentTime ?? DateTime.now();
    final stats = getTrafficStatistics(segments);
    
    // Find traffic hotspots (consecutive high traffic segments)
    final hotspots = <Map<String, dynamic>>[];
    int hotspotStart = -1;
    
    for (int i = 0; i < segments.length; i++) {
      if (segments[i].traffic == TrafficLevel.high) {
        if (hotspotStart == -1) {
          hotspotStart = i;
        }
      } else {
        if (hotspotStart != -1) {
          // End of hotspot
          hotspots.add({
            'startIndex': hotspotStart,
            'endIndex': i - 1,
            'segmentCount': i - hotspotStart,
            'distance': segments.sublist(hotspotStart, i)
                .fold(0.0, (sum, seg) => sum + seg.distance),
          });
          hotspotStart = -1;
        }
      }
    }
    
    // Handle hotspot that extends to end of route
    if (hotspotStart != -1) {
      hotspots.add({
        'startIndex': hotspotStart,
        'endIndex': segments.length - 1,
        'segmentCount': segments.length - hotspotStart,
        'distance': segments.sublist(hotspotStart)
            .fold(0.0, (sum, seg) => sum + seg.distance),
      });
    }
    
    return {
      ...stats,
      'analysisTime': time.toIso8601String(),
      'timeOfDay': _getTimeOfDayDescription(time.hour),
      'dayType': time.weekday <= 5 ? 'weekday' : 'weekend',
      'trafficHotspots': hotspots,
      'hotspotCount': hotspots.length,
      'longestHotspot': hotspots.isNotEmpty 
          ? hotspots.reduce((a, b) => 
              (a['distance'] as double) > (b['distance'] as double) ? a : b)
          : null,
    };
  }

  /// Get time of day description
  static String _getTimeOfDayDescription(int hour) {
    if (hour >= 6 && hour < 12) return 'morning';
    if (hour >= 12 && hour < 17) return 'afternoon';
    if (hour >= 17 && hour < 21) return 'evening';
    return 'night';
  }
}