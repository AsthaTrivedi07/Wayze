import 'dart:async';
import 'dart:math' as math;
import 'package:latlong2/latlong.dart';
import '../models/traffic_models.dart';
import '../models/navigation_models.dart';
import 'hybrid_traffic_service.dart';
import 'routing_service.dart';

/// Intelligent Traffic-Based Rerouting Service
/// 
/// Features:
/// - Detects heavy traffic ahead on current route
/// - Calculates traffic delays and time savings
/// - Triggers automatic or suggested rerouting
/// - Prevents infinite rerouting loops
/// - Provides voice and visual alerts
class IntelligentReroutingService {
  final HybridTrafficService _trafficService = HybridTrafficService();
  final RoutingService _routingService = RoutingService();
  
  // Rerouting configuration
  static const double _lookAheadDistanceKm = 2.0; // Look ahead 2km
  static const double _heavyTrafficThreshold = 0.5; // 50% of segments must be heavy
  static const int _minTimeSavingSeconds = 120; // 2 minutes minimum saving
  static const Duration _reroutingCooldown = Duration(seconds: 30);
  static const int _maxReroutingAttempts = 3;
  
  // State management
  DateTime? _lastReroutingTime;
  int _reroutingAttempts = 0;
  String? _currentRouteId;
  
  /// Analyze current route for traffic ahead and suggest rerouting
  /// 
  /// Returns ReroutingAnalysis with:
  /// - Traffic detection results
  /// - Delay calculations
  /// - Alternative route suggestions
  /// - Rerouting recommendations
  Future<ReroutingAnalysis> analyzeRouteForRerouting({
    required List<LatLng> currentRoute,
    required LatLng currentPosition,
    required LatLng destination,
    required int currentStepIndex,
    String? routeId,
  }) async {
    print('\n🔄 ===== INTELLIGENT REROUTING ANALYSIS =====');
    print('📍 Current position: ${currentPosition.latitude}, ${currentPosition.longitude}');
    print('🎯 Destination: ${destination.latitude}, ${destination.longitude}');
    print('📊 Route points: ${currentRoute.length}');
    print('🚶 Current step: $currentStepIndex');
    
    // Step 1: Check rerouting cooldown
    if (_isInCooldown()) {
      print('⏰ Rerouting in cooldown period');
      return ReroutingAnalysis.noCooldown();
    }
    
    // Step 2: Check maximum attempts
    if (_hasExceededMaxAttempts(routeId)) {
      print('🚫 Maximum rerouting attempts reached');
      return ReroutingAnalysis.maxAttemptsReached();
    }
    
    // Step 3: Get route segment ahead
    final aheadSegment = _getRouteSegmentAhead(
      currentRoute, 
      currentPosition, 
      _lookAheadDistanceKm
    );
    
    if (aheadSegment.isEmpty) {
      print('📍 No significant route ahead to analyze');
      return ReroutingAnalysis.noTrafficAhead();
    }
    
    print('🔍 Analyzing ${aheadSegment.length} points ahead (${_lookAheadDistanceKm}km)');
    
    // Step 4: Analyze traffic for the ahead segment
    final trafficSegments = await _trafficService.analyzeRouteTraffic(aheadSegment);
    
    if (trafficSegments.isEmpty) {
      print('⚠️  No traffic data available for analysis');
      return ReroutingAnalysis.noTrafficData();
    }
    
    // Step 5: Detect heavy traffic
    final trafficAnalysis = _analyzeTrafficSeverity(trafficSegments);
    
    if (!trafficAnalysis.hasHeavyTraffic) {
      print('✅ No heavy traffic detected ahead');
      return ReroutingAnalysis.noHeavyTraffic(trafficAnalysis);
    }
    
    print('🚨 Heavy traffic detected ahead!');
    print('   📊 Heavy segments: ${trafficAnalysis.heavyTrafficSegments}/${trafficAnalysis.totalSegments}');
    print('   ⏱️  Estimated delay: ${trafficAnalysis.estimatedDelayMinutes.toStringAsFixed(1)} minutes');
    
    // Step 6: Calculate alternative route
    final alternativeRoute = await _calculateAlternativeRoute(
      currentPosition, 
      destination
    );
    
    if (alternativeRoute == null) {
      print('❌ No alternative route found');
      return ReroutingAnalysis.noAlternativeRoute(trafficAnalysis);
    }
    
    // Step 7: Compare routes and make recommendation
    final comparison = _compareRoutes(
      currentRoute: currentRoute,
      alternativeRoute: alternativeRoute,
      currentTrafficAnalysis: trafficAnalysis,
    );
    
    print('📊 Route comparison:');
    print('   🔄 Alternative route: ${alternativeRoute.formattedDistance}, ${alternativeRoute.formattedDuration}');
    print('   ⏱️  Time saving: ${comparison.timeSavingMinutes.toStringAsFixed(1)} minutes');
    print('   📏 Distance difference: ${comparison.distanceDifferenceKm.toStringAsFixed(1)} km');
    
    // Step 8: Make rerouting decision
    final recommendation = _makeReroutingDecision(comparison);
    
    return ReroutingAnalysis.complete(
      trafficAnalysis: trafficAnalysis,
      alternativeRoute: alternativeRoute,
      routeComparison: comparison,
      recommendation: recommendation,
    );
  }
  
  /// Get route segment ahead of current position
  List<LatLng> _getRouteSegmentAhead(
    List<LatLng> route, 
    LatLng currentPosition, 
    double lookAheadKm
  ) {
    if (route.isEmpty) return [];
    
    // Find closest point on route to current position
    int closestIndex = 0;
    double minDistance = double.infinity;
    
    for (int i = 0; i < route.length; i++) {
      final distance = _calculateDistance(currentPosition, route[i]);
      if (distance < minDistance) {
        minDistance = distance;
        closestIndex = i;
      }
    }
    
    // Collect points ahead within lookAheadKm
    final aheadPoints = <LatLng>[];
    double accumulatedDistance = 0.0;
    
    for (int i = closestIndex; i < route.length - 1; i++) {
      aheadPoints.add(route[i]);
      
      final segmentDistance = _calculateDistance(route[i], route[i + 1]);
      accumulatedDistance += segmentDistance;
      
      if (accumulatedDistance >= lookAheadKm) {
        aheadPoints.add(route[i + 1]); // Include the endpoint
        break;
      }
    }
    
    return aheadPoints;
  }
  
  /// Analyze traffic severity in segments
  TrafficSeverityAnalysis _analyzeTrafficSeverity(List<EnhancedTrafficSegment> segments) {
    int totalSegments = segments.length;
    int heavyTrafficSegments = 0;
    double totalDelayMinutes = 0.0;
    
    for (final segment in segments) {
      if (segment.trafficLevel == TrafficLevel.high) {
        heavyTrafficSegments++;
      }
      
      // Calculate delay for this segment
      final segmentDelay = _calculateSegmentDelay(segment);
      totalDelayMinutes += segmentDelay;
    }
    
    final heavyTrafficRatio = heavyTrafficSegments / totalSegments;
    final hasHeavyTraffic = heavyTrafficRatio >= _heavyTrafficThreshold;
    
    return TrafficSeverityAnalysis(
      totalSegments: totalSegments,
      heavyTrafficSegments: heavyTrafficSegments,
      heavyTrafficRatio: heavyTrafficRatio,
      hasHeavyTraffic: hasHeavyTraffic,
      estimatedDelayMinutes: totalDelayMinutes,
      trafficSegments: segments,
    );
  }
  
  /// Calculate delay for a traffic segment
  double _calculateSegmentDelay(EnhancedTrafficSegment segment) {
    if (segment.speedRatio == null || segment.points.isEmpty) {
      return 0.0; // No delay data available
    }
    
    // Calculate segment distance
    double segmentDistance = 0.0;
    for (int i = 0; i < segment.points.length - 1; i++) {
      segmentDistance += _calculateDistance(segment.points[i], segment.points[i + 1]);
    }
    
    // Assume normal speed of 50 km/h for urban areas
    const double normalSpeedKmh = 50.0;
    final currentSpeedKmh = normalSpeedKmh * segment.speedRatio!;
    
    // Calculate time difference
    final normalTimeHours = segmentDistance / normalSpeedKmh;
    final currentTimeHours = segmentDistance / currentSpeedKmh;
    final delayHours = currentTimeHours - normalTimeHours;
    
    return delayHours * 60; // Convert to minutes
  }
  
  /// Calculate alternative route
  Future<RouteResult?> _calculateAlternativeRoute(
    LatLng currentPosition, 
    LatLng destination
  ) async {
    try {
      print('🔄 Calculating alternative route...');
      
      // For now, use OSRM's default alternative calculation
      // In the future, this could be enhanced with:
      // - Waypoint manipulation to avoid traffic areas
      // - Multiple route requests with different parameters
      // - HERE Routing API integration for better alternatives
      
      final alternativeRoute = await _routingService.getRoute(
        currentPosition, 
        destination
      );
      
      if (alternativeRoute != null) {
        print('✅ Alternative route calculated successfully');
      } else {
        print('❌ Failed to calculate alternative route');
      }
      
      return alternativeRoute;
    } catch (e) {
      print('❌ Alternative route calculation error: $e');
      return null;
    }
  }
  
  /// Compare current route with alternative route
  RouteComparison _compareRoutes({
    required List<LatLng> currentRoute,
    required RouteResult alternativeRoute,
    required TrafficSeverityAnalysis currentTrafficAnalysis,
  }) {
    // Calculate current route remaining distance (simplified)
    double currentRemainingDistance = 0.0;
    for (int i = 0; i < currentRoute.length - 1; i++) {
      currentRemainingDistance += _calculateDistance(currentRoute[i], currentRoute[i + 1]);
    }
    
    // Estimate current route time with traffic delays
    const double normalSpeedKmh = 50.0;
    final currentRouteNormalTimeMinutes = (currentRemainingDistance / normalSpeedKmh) * 60;
    final currentRouteWithTrafficMinutes = currentRouteNormalTimeMinutes + currentTrafficAnalysis.estimatedDelayMinutes;
    
    // Alternative route time (assume no traffic for simplicity)
    final alternativeRouteMinutes = alternativeRoute.duration / 60;
    
    // Calculate differences
    final timeSavingMinutes = currentRouteWithTrafficMinutes - alternativeRouteMinutes;
    final distanceDifferenceKm = alternativeRoute.distance - currentRemainingDistance;
    
    return RouteComparison(
      currentRouteTimeMinutes: currentRouteWithTrafficMinutes,
      alternativeRouteTimeMinutes: alternativeRouteMinutes,
      timeSavingMinutes: timeSavingMinutes,
      distanceDifferenceKm: distanceDifferenceKm,
      currentRouteDistanceKm: currentRemainingDistance,
      alternativeRouteDistanceKm: alternativeRoute.distance,
    );
  }
  
  /// Make rerouting decision based on route comparison
  ReroutingRecommendation _makeReroutingDecision(RouteComparison comparison) {
    final timeSavingSeconds = comparison.timeSavingMinutes * 60;
    
    if (timeSavingSeconds >= _minTimeSavingSeconds) {
      // Significant time saving - recommend automatic rerouting
      return ReroutingRecommendation(
        action: ReroutingAction.automaticReroute,
        reason: 'Saves ${comparison.timeSavingMinutes.toStringAsFixed(1)} minutes',
        timeSavingMinutes: comparison.timeSavingMinutes,
        shouldShowAlert: true,
        shouldSpeak: true,
      );
    } else if (timeSavingSeconds > 30) {
      // Minor time saving - suggest to user
      return ReroutingRecommendation(
        action: ReroutingAction.suggestReroute,
        reason: 'Saves ${comparison.timeSavingMinutes.toStringAsFixed(1)} minutes',
        timeSavingMinutes: comparison.timeSavingMinutes,
        shouldShowAlert: true,
        shouldSpeak: false,
      );
    } else {
      // No significant benefit
      return ReroutingRecommendation(
        action: ReroutingAction.noReroute,
        reason: 'Alternative route not significantly faster',
        timeSavingMinutes: comparison.timeSavingMinutes,
        shouldShowAlert: false,
        shouldSpeak: false,
      );
    }
  }
  
  /// Check if rerouting is in cooldown period
  bool _isInCooldown() {
    if (_lastReroutingTime == null) return false;
    return DateTime.now().difference(_lastReroutingTime!) < _reroutingCooldown;
  }
  
  /// Check if maximum rerouting attempts exceeded
  bool _hasExceededMaxAttempts(String? routeId) {
    if (routeId != _currentRouteId) {
      // New route, reset attempts
      _currentRouteId = routeId;
      _reroutingAttempts = 0;
      return false;
    }
    return _reroutingAttempts >= _maxReroutingAttempts;
  }
  
  /// Record rerouting attempt
  void recordReroutingAttempt() {
    _lastReroutingTime = DateTime.now();
    _reroutingAttempts++;
    print('📊 Rerouting attempt recorded: $_reroutingAttempts/$_maxReroutingAttempts');
  }
  
  /// Reset rerouting state (call when route completed or new route started)
  void resetReroutingState() {
    _lastReroutingTime = null;
    _reroutingAttempts = 0;
    _currentRouteId = null;
    print('🔄 Rerouting state reset');
  }
  
  /// Calculate distance between two points
  double _calculateDistance(LatLng point1, LatLng point2) {
    const double earthRadius = 6371; // km
    
    final lat1Rad = point1.latitude * math.pi / 180;
    final lat2Rad = point2.latitude * math.pi / 180;
    final deltaLatRad = (point2.latitude - point1.latitude) * math.pi / 180;
    final deltaLngRad = (point2.longitude - point1.longitude) * math.pi / 180;
    
    final a = math.sin(deltaLatRad / 2) * math.sin(deltaLatRad / 2) +
        math.cos(lat1Rad) * math.cos(lat2Rad) *
        math.sin(deltaLngRad / 2) * math.sin(deltaLngRad / 2);
    
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    
    return earthRadius * c;
  }
}

/// Traffic severity analysis result
class TrafficSeverityAnalysis {
  final int totalSegments;
  final int heavyTrafficSegments;
  final double heavyTrafficRatio;
  final bool hasHeavyTraffic;
  final double estimatedDelayMinutes;
  final List<EnhancedTrafficSegment> trafficSegments;
  
  TrafficSeverityAnalysis({
    required this.totalSegments,
    required this.heavyTrafficSegments,
    required this.heavyTrafficRatio,
    required this.hasHeavyTraffic,
    required this.estimatedDelayMinutes,
    required this.trafficSegments,
  });
  
  String get severityDescription {
    if (heavyTrafficRatio >= 0.8) return 'Severe traffic congestion';
    if (heavyTrafficRatio >= 0.6) return 'Heavy traffic ahead';
    if (heavyTrafficRatio >= 0.4) return 'Moderate traffic congestion';
    return 'Light traffic conditions';
  }
}

/// Route comparison result
class RouteComparison {
  final double currentRouteTimeMinutes;
  final double alternativeRouteTimeMinutes;
  final double timeSavingMinutes;
  final double distanceDifferenceKm;
  final double currentRouteDistanceKm;
  final double alternativeRouteDistanceKm;
  
  RouteComparison({
    required this.currentRouteTimeMinutes,
    required this.alternativeRouteTimeMinutes,
    required this.timeSavingMinutes,
    required this.distanceDifferenceKm,
    required this.currentRouteDistanceKm,
    required this.alternativeRouteDistanceKm,
  });
  
  bool get isFaster => timeSavingMinutes > 0;
  bool get isShorter => distanceDifferenceKm < 0;
}

/// Rerouting recommendation
class ReroutingRecommendation {
  final ReroutingAction action;
  final String reason;
  final double timeSavingMinutes;
  final bool shouldShowAlert;
  final bool shouldSpeak;
  
  ReroutingRecommendation({
    required this.action,
    required this.reason,
    required this.timeSavingMinutes,
    required this.shouldShowAlert,
    required this.shouldSpeak,
  });
}

/// Rerouting action types
enum ReroutingAction {
  automaticReroute,  // Switch automatically
  suggestReroute,    // Show suggestion to user
  noReroute,         // No action needed
}

/// Complete rerouting analysis result
class ReroutingAnalysis {
  final ReroutingStatus status;
  final TrafficSeverityAnalysis? trafficAnalysis;
  final RouteResult? alternativeRoute;
  final RouteComparison? routeComparison;
  final ReroutingRecommendation? recommendation;
  final String message;
  
  ReroutingAnalysis._({
    required this.status,
    this.trafficAnalysis,
    this.alternativeRoute,
    this.routeComparison,
    this.recommendation,
    required this.message,
  });
  
  factory ReroutingAnalysis.complete({
    required TrafficSeverityAnalysis trafficAnalysis,
    required RouteResult alternativeRoute,
    required RouteComparison routeComparison,
    required ReroutingRecommendation recommendation,
  }) {
    return ReroutingAnalysis._(
      status: ReroutingStatus.complete,
      trafficAnalysis: trafficAnalysis,
      alternativeRoute: alternativeRoute,
      routeComparison: routeComparison,
      recommendation: recommendation,
      message: 'Rerouting analysis complete',
    );
  }
  
  factory ReroutingAnalysis.noCooldown() {
    return ReroutingAnalysis._(
      status: ReroutingStatus.cooldown,
      message: 'Rerouting in cooldown period',
    );
  }
  
  factory ReroutingAnalysis.maxAttemptsReached() {
    return ReroutingAnalysis._(
      status: ReroutingStatus.maxAttempts,
      message: 'Maximum rerouting attempts reached',
    );
  }
  
  factory ReroutingAnalysis.noTrafficAhead() {
    return ReroutingAnalysis._(
      status: ReroutingStatus.noTrafficAhead,
      message: 'No significant route ahead to analyze',
    );
  }
  
  factory ReroutingAnalysis.noTrafficData() {
    return ReroutingAnalysis._(
      status: ReroutingStatus.noTrafficData,
      message: 'No traffic data available',
    );
  }
  
  factory ReroutingAnalysis.noHeavyTraffic(TrafficSeverityAnalysis analysis) {
    return ReroutingAnalysis._(
      status: ReroutingStatus.noHeavyTraffic,
      trafficAnalysis: analysis,
      message: 'No heavy traffic detected ahead',
    );
  }
  
  factory ReroutingAnalysis.noAlternativeRoute(TrafficSeverityAnalysis analysis) {
    return ReroutingAnalysis._(
      status: ReroutingStatus.noAlternativeRoute,
      trafficAnalysis: analysis,
      message: 'No alternative route available',
    );
  }
  
  bool get shouldReroute => 
      status == ReroutingStatus.complete && 
      recommendation?.action != ReroutingAction.noReroute;
      
  bool get shouldShowAlert => 
      recommendation?.shouldShowAlert == true;
      
  bool get shouldSpeak => 
      recommendation?.shouldSpeak == true;
}

/// Rerouting analysis status
enum ReroutingStatus {
  complete,           // Analysis completed successfully
  cooldown,           // In cooldown period
  maxAttempts,        // Maximum attempts reached
  noTrafficAhead,     // No route ahead to analyze
  noTrafficData,      // No traffic data available
  noHeavyTraffic,     // No heavy traffic detected
  noAlternativeRoute, // No alternative route found
}