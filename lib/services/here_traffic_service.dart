import 'dart:convert';
import 'dart:math' as math;
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import '../models/traffic_models.dart';
import '../config/api_config.dart';

/// HERE Traffic API service for real-time traffic data
/// 
/// Features:
/// - Bounding box approach to minimize API calls
/// - Traffic flow data with speed and jam factor
/// - Intelligent caching to avoid redundant requests
/// - Fallback handling for API failures
class HereTrafficService {
  static final String _baseUrl = ApiConfig.hereTrafficBaseUrl;
  
  // Cache management
  static final Map<String, _CachedTrafficData> _cache = {};
  static final Duration _cacheExpiry = ApiConfig.trafficCacheExpiry;
  
  /// Fetch traffic data for route using bounding box approach
  /// 
  /// This method:
  /// 1. Calculates bounding box from route points
  /// 2. Makes single API call to HERE Traffic API
  /// 3. Caches response for 5 minutes
  /// 4. Returns traffic flow data for the area
  Future<List<HereTrafficFlow>> getTrafficForRoute(
    List<LatLng> routePoints,
  ) async {
    if (routePoints.isEmpty) {
      if (ApiConfig.enableTrafficLogging) {
        print('⚠️  HERE Traffic: Empty route points');
      }
      return [];
    }

    final apiKey = ApiConfig.validatedHereApiKey;
    if (apiKey == null) {
      if (ApiConfig.enableTrafficLogging) {
        print('⚠️  HERE Traffic: API key not configured');
      }
      return [];
    }

    if (!ApiConfig.enableHereTraffic) {
      if (ApiConfig.enableTrafficLogging) {
        print('⚠️  HERE Traffic: Service disabled in configuration');
      }
      return [];
    }

    try {
      // Step 1: Calculate bounding box
      final bbox = BoundingBox.fromRoute(routePoints, padding: ApiConfig.routeBoundingBoxPadding);
      final cacheKey = bbox.toHereFormat();
      
      if (ApiConfig.enableTrafficLogging) {
        print('\n🌐 ===== HERE TRAFFIC API =====');
        print('📍 Route points: ${routePoints.length}');
        print('📦 Bounding box: $bbox');
      }
      
      // Step 2: Check cache first
      if (ApiConfig.enableApiCaching && _cache.containsKey(cacheKey)) {
        final cached = _cache[cacheKey]!;
        if (DateTime.now().difference(cached.timestamp) < _cacheExpiry) {
          if (ApiConfig.enableTrafficLogging) {
            print('💾 Using cached traffic data (${cached.flows.length} flows)');
          }
          return cached.flows;
        } else {
          _cache.remove(cacheKey);
          if (ApiConfig.enableTrafficLogging) {
            print('🗑️  Cache expired, fetching fresh data');
          }
        }
      }
      
      // Step 3: Build HERE API URL
      final url = Uri.parse(
        '$_baseUrl?in=bbox:${bbox.toHereFormat()}'
        '&locationReferencing=shape'
        '&apiKey=$apiKey'
      );
      
      if (ApiConfig.enableTrafficLogging) {
        print('📤 HERE Request: $url');
      }
      
      // Step 4: Make API call
      final response = await http.get(url).timeout(
        Duration(seconds: ApiConfig.trafficApiTimeout),
      );
      
      if (ApiConfig.enableTrafficLogging) {
        print('📥 HERE Response: ${response.statusCode}');
      }
      
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final flows = _parseTrafficResponse(data);
        
        // Step 5: Cache the response
        if (ApiConfig.enableApiCaching) {
          _cache[cacheKey] = _CachedTrafficData(
            flows: flows,
            timestamp: DateTime.now(),
          );
        }
        
        if (ApiConfig.enableTrafficLogging) {
          print('✅ HERE Traffic successful! (${flows.length} traffic flows)');
        }
        return flows;
      } else {
        if (ApiConfig.enableTrafficLogging) {
          print('❌ HERE API Error: ${response.statusCode} - ${response.body}');
        }
        return [];
      }
    } catch (e) {
      if (ApiConfig.enableTrafficLogging) {
        print('❌ HERE Traffic Exception: $e');
      }
      return [];
    }
  }
  
  /// Parse HERE Traffic API response
  List<HereTrafficFlow> _parseTrafficResponse(Map<String, dynamic> data) {
    final flows = <HereTrafficFlow>[];
    
    try {
      final results = data['results'] as List? ?? [];
      
      for (final result in results) {
        try {
          final flow = HereTrafficFlow.fromJson(result);
          flows.add(flow);
        } catch (e) {
          print('⚠️  Failed to parse traffic flow: $e');
        }
      }
    } catch (e) {
      print('❌ Failed to parse HERE response: $e');
    }
    
    return flows;
  }
  
  /// Map HERE traffic data to route segments
  /// 
  /// For each route point, finds the nearest traffic flow data
  /// and assigns traffic level based on speed ratio
  List<EnhancedTrafficSegment> mapTrafficToRoute(
    List<LatLng> routePoints,
    List<HereTrafficFlow> trafficFlows,
  ) {
    if (routePoints.isEmpty || trafficFlows.isEmpty) {
      return [];
    }
    
    if (ApiConfig.enableTrafficLogging) {
      print('\n🗺️  ===== TRAFFIC MAPPING =====');
      print('📍 Route points: ${routePoints.length}');
      print('🚦 Traffic flows: ${trafficFlows.length}');
    }
    
    final segments = <EnhancedTrafficSegment>[];
    final matchThreshold = ApiConfig.trafficMatchThreshold;
    
    // Group consecutive route points with same traffic level
    TrafficLevel? currentLevel;
    List<LatLng> currentSegment = [];
    HereTrafficFlow? currentFlow;
    
    for (int i = 0; i < routePoints.length; i++) {
      final point = routePoints[i];
      
      // Find nearest traffic flow
      HereTrafficFlow? nearestFlow;
      double minDistance = double.infinity;
      
      for (final flow in trafficFlows) {
        if (flow.shape.isEmpty) continue;
        
        // Find closest point in traffic flow shape
        for (final shapePoint in flow.shape) {
          final distance = _calculateDistance(point, shapePoint);
          if (distance < minDistance) {
            minDistance = distance;
            nearestFlow = flow;
          }
        }
      }
      
      // Determine traffic level for this point
      TrafficLevel pointLevel = TrafficLevel.low; // Default
      HereTrafficFlow? matchedFlow;
      
      if (nearestFlow != null && minDistance <= matchThreshold) {
        pointLevel = nearestFlow.trafficLevel;
        matchedFlow = nearestFlow;
      }
      
      // Group consecutive points with same traffic level
      if (currentLevel == pointLevel && currentFlow == matchedFlow) {
        // Continue current segment
        currentSegment.add(point);
      } else {
        // Start new segment
        if (currentSegment.isNotEmpty) {
          // Save previous segment
          segments.add(EnhancedTrafficSegment.fromHereFlow(
            HereTrafficFlow(
              roadName: currentFlow?.roadName ?? 'Unknown Road',
              speedLimit: currentFlow?.speedLimit ?? 50.0,
              currentSpeed: currentFlow?.currentSpeed ?? 50.0,
              jamFactor: currentFlow?.jamFactor ?? 0.0,
              confidence: currentFlow?.confidence ?? 0.5,
              shape: List.from(currentSegment),
              trafficLevel: currentLevel!,
            ),
          ));
        }
        
        // Start new segment
        currentLevel = pointLevel;
        currentFlow = matchedFlow;
        currentSegment = [point];
      }
    }
    
    // Add final segment
    if (currentSegment.isNotEmpty && currentLevel != null) {
      segments.add(EnhancedTrafficSegment.fromHereFlow(
        HereTrafficFlow(
          roadName: currentFlow?.roadName ?? 'Unknown Road',
          speedLimit: currentFlow?.speedLimit ?? 50.0,
          currentSpeed: currentFlow?.currentSpeed ?? 50.0,
          jamFactor: currentFlow?.jamFactor ?? 0.0,
          confidence: currentFlow?.confidence ?? 0.5,
          shape: List.from(currentSegment),
          trafficLevel: currentLevel,
        ),
      ));
    }
    
    if (ApiConfig.enableTrafficLogging) {
      print('✅ Traffic mapping complete: ${segments.length} segments');
      _logTrafficSummary(segments);
    }
    
    return segments;
  }
  
  /// Calculate distance between two points using Haversine formula
  double _calculateDistance(LatLng point1, LatLng point2) {
    const double earthRadius = 6371000; // meters
    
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
  
  /// Log traffic summary for debugging
  void _logTrafficSummary(List<EnhancedTrafficSegment> segments) {
    final lowCount = segments.where((s) => s.trafficLevel == TrafficLevel.low).length;
    final mediumCount = segments.where((s) => s.trafficLevel == TrafficLevel.medium).length;
    final highCount = segments.where((s) => s.trafficLevel == TrafficLevel.high).length;
    
    print('📊 Traffic Summary:');
    print('   🟢 Low traffic: $lowCount segments');
    print('   🟡 Medium traffic: $mediumCount segments');
    print('   🔴 High traffic: $highCount segments');
  }
  
  /// Clear traffic cache (useful for testing)
  static void clearCache() {
    _cache.clear();
    print('🗑️  HERE Traffic cache cleared');
  }
  
  /// Get cache statistics
  static Map<String, dynamic> getCacheStats() {
    final now = DateTime.now();
    int validEntries = 0;
    int expiredEntries = 0;
    
    for (final entry in _cache.values) {
      if (now.difference(entry.timestamp) < _cacheExpiry) {
        validEntries++;
      } else {
        expiredEntries++;
      }
    }
    
    return {
      'totalEntries': _cache.length,
      'validEntries': validEntries,
      'expiredEntries': expiredEntries,
      'cacheExpiryMinutes': _cacheExpiry.inMinutes,
    };
  }
}

/// Internal class for caching traffic data
class _CachedTrafficData {
  final List<HereTrafficFlow> flows;
  final DateTime timestamp;
  
  _CachedTrafficData({
    required this.flows,
    required this.timestamp,
  });
}