import 'package:latlong2/latlong.dart';
import 'package:flutter/material.dart';
import '../models/traffic_models.dart';
import '../models/route_history.dart';
import 'here_traffic_service.dart';
import 'traffic_intelligence.dart';

/// Hybrid Traffic Service with intelligent fallback
/// 
/// Priority system:
/// 1. HERE Traffic API (real-time data)
/// 2. AI Traffic Intelligence (fallback)
/// 
/// Features:
/// - Automatic fallback when HERE API fails
/// - Seamless integration with existing AI system
/// - Performance optimization with caching
/// - Detailed logging for debugging
class HybridTrafficService {
  final HereTrafficService _hereService = HereTrafficService();
  
  /// Analyze traffic for route with hybrid approach
  /// 
  /// This method:
  /// 1. Attempts to fetch real traffic data from HERE API
  /// 2. Maps traffic data to route segments
  /// 3. Falls back to AI traffic analysis for unmatched segments
  /// 4. Returns enhanced traffic segments with source attribution
  Future<List<EnhancedTrafficSegment>> analyzeRouteTraffic(
    List<LatLng> routePoints,
  ) async {
    if (routePoints.isEmpty) {
      print('⚠️  Hybrid Traffic: Empty route points');
      return [];
    }
    
    print('\n🔄 ===== HYBRID TRAFFIC ANALYSIS =====');
    print('📍 Analyzing ${routePoints.length} route points');
    
    final segments = <EnhancedTrafficSegment>[];
    
    try {
      // Step 1: Attempt HERE Traffic API
      print('🌐 Step 1: Fetching HERE Traffic data...');
      final hereFlows = await _hereService.getTrafficForRoute(routePoints);
      
      if (hereFlows.isNotEmpty) {
        // Step 2: Map HERE data to route
        print('🗺️  Step 2: Mapping HERE data to route...');
        final hereSegments = _hereService.mapTrafficToRoute(routePoints, hereFlows);
        
        if (hereSegments.isNotEmpty) {
          segments.addAll(hereSegments);
          print('✅ HERE Traffic successful: ${hereSegments.length} segments');
          
          // Check coverage - if we have good coverage, return HERE data
          final coverage = _calculateRouteCoverage(routePoints, hereSegments);
          print('📊 HERE coverage: ${(coverage * 100).toStringAsFixed(1)}%');
          
          if (coverage > 0.7) { // 70% coverage threshold
            print('✅ Sufficient HERE coverage, using real traffic data');
            return segments;
          } else {
            print('⚠️  Insufficient HERE coverage, adding AI fallback');
          }
        }
      }
      
      // Step 3: Fallback to AI Traffic Intelligence
      print('🧠 Step 3: Using AI Traffic Intelligence fallback...');
      final aiSegments = _generateAIFallbackSegments(routePoints, segments);
      segments.addAll(aiSegments);
      
      print('✅ Hybrid analysis complete:');
      print('   🌐 HERE segments: ${segments.where((s) => s.source == 'here').length}');
      print('   🧠 AI segments: ${segments.where((s) => s.source == 'ai').length}');
      
      return segments;
      
    } catch (e) {
      print('❌ Hybrid Traffic error: $e');
      
      // Complete fallback to AI system
      print('🧠 Complete fallback to AI Traffic Intelligence...');
      return _generateFullAIFallback(routePoints);
    }
  }
  
  /// Calculate how much of the route is covered by HERE data
  double _calculateRouteCoverage(
    List<LatLng> routePoints,
    List<EnhancedTrafficSegment> hereSegments,
  ) {
    if (routePoints.isEmpty || hereSegments.isEmpty) return 0.0;
    
    int coveredPoints = 0;
    for (final segment in hereSegments) {
      coveredPoints += segment.points.length;
    }
    
    return coveredPoints / routePoints.length;
  }
  
  /// Generate AI fallback segments for uncovered route parts
  List<EnhancedTrafficSegment> _generateAIFallbackSegments(
    List<LatLng> routePoints,
    List<EnhancedTrafficSegment> existingSegments,
  ) {
    final aiSegments = <EnhancedTrafficSegment>[];
    
    // Find route points not covered by HERE data
    final coveredPoints = <LatLng>{};
    for (final segment in existingSegments) {
      coveredPoints.addAll(segment.points);
    }
    
    final uncoveredPoints = routePoints.where((point) => 
      !coveredPoints.contains(point)
    ).toList();
    
    if (uncoveredPoints.isEmpty) {
      return aiSegments;
    }
    
    print('🧠 Generating AI fallback for ${uncoveredPoints.length} uncovered points');
    
    // Use existing AI system to analyze uncovered segments
    final aiTrafficSegments = TrafficIntelligence.analyzeRouteTraffic(uncoveredPoints);
    
    // Convert to enhanced segments
    for (final aiSegment in aiTrafficSegments) {
      TrafficLevel level;
      switch (aiSegment.trafficLevel) {
        case TrafficStatus.low:
          level = TrafficLevel.low;
          break;
        case TrafficStatus.medium:
          level = TrafficLevel.medium;
          break;
        case TrafficStatus.high:
          level = TrafficLevel.high;
          break;
      }
      
      aiSegments.add(EnhancedTrafficSegment.fromAI(
        aiSegment.points,
        level,
        aiSegment.reason,
      ));
    }
    
    return aiSegments;
  }
  
  /// Generate complete AI fallback when HERE API fails
  List<EnhancedTrafficSegment> _generateFullAIFallback(List<LatLng> routePoints) {
    print('🧠 Generating complete AI fallback for ${routePoints.length} points');
    
    final aiTrafficSegments = TrafficIntelligence.analyzeRouteTraffic(routePoints);
    final enhancedSegments = <EnhancedTrafficSegment>[];
    
    for (final aiSegment in aiTrafficSegments) {
      TrafficLevel level;
      switch (aiSegment.trafficLevel) {
        case TrafficStatus.low:
          level = TrafficLevel.low;
          break;
        case TrafficStatus.medium:
          level = TrafficLevel.medium;
          break;
        case TrafficStatus.high:
          level = TrafficLevel.high;
          break;
      }
      
      enhancedSegments.add(EnhancedTrafficSegment.fromAI(
        aiSegment.points,
        level,
        aiSegment.reason,
      ));
    }
    
    print('✅ AI fallback complete: ${enhancedSegments.length} segments');
    return enhancedSegments;
  }
  
  /// Get traffic color for UI rendering
  static Color getTrafficColor(TrafficLevel level) {
    switch (level) {
      case TrafficLevel.low:
        return const Color(0xFF4CAF50); // Green
      case TrafficLevel.medium:
        return const Color(0xFFFF9800); // Orange
      case TrafficLevel.high:
        return const Color(0xFFF44336); // Red
    }
  }
  
  /// Get traffic legend data for UI
  static List<Map<String, dynamic>> getTrafficLegend() {
    return [
      {
        'level': TrafficLevel.low,
        'color': getTrafficColor(TrafficLevel.low),
        'label': 'Light Traffic',
        'description': 'Free flowing traffic',
      },
      {
        'level': TrafficLevel.medium,
        'color': getTrafficColor(TrafficLevel.medium),
        'label': 'Moderate Traffic',
        'description': 'Some congestion',
      },
      {
        'level': TrafficLevel.high,
        'color': getTrafficColor(TrafficLevel.high),
        'label': 'Heavy Traffic',
        'description': 'Significant delays',
      },
    ];
  }
  
  /// Clear all caches
  void clearCache() {
    HereTrafficService.clearCache();
    print('🗑️  Hybrid Traffic cache cleared');
  }
  
  /// Get service statistics
  Map<String, dynamic> getStats() {
    final hereStats = HereTrafficService.getCacheStats();
    
    return {
      'service': 'Hybrid Traffic Service',
      'hereCache': hereStats,
      'fallbackSystem': 'AI Traffic Intelligence',
    };
  }
}