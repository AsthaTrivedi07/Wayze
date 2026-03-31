import 'package:latlong2/latlong.dart';
import 'dart:math' as math;
import '../models/traffic_models.dart';

/// AI-powered traffic level assignment service
/// Uses hybrid logic to simulate realistic traffic patterns
class AITrafficService {
  
  /// Get traffic level for a specific segment using AI logic
  static TrafficLevel getTrafficForSegment(LatLng point, {
    DateTime? currentTime,
    String? roadType,
    double? speedLimit,
  }) {
    final time = currentTime ?? DateTime.now();
    final hour = time.hour;
    final dayOfWeek = time.weekday; // 1 = Monday, 7 = Sunday
    
    // Base traffic score (0.0 = no traffic, 1.0 = maximum traffic)
    double trafficScore = 0.0;
    
    // 1. TIME-BASED TRAFFIC PATTERNS
    trafficScore += _getTimeBasedTraffic(hour, dayOfWeek);
    
    // 2. LOCATION-BASED TRAFFIC PATTERNS
    trafficScore += _getLocationBasedTraffic(point);
    
    // 3. ROAD TYPE INFLUENCE
    trafficScore += _getRoadTypeTraffic(roadType, speedLimit);
    
    // 4. RANDOM VARIATION (simulate real-world unpredictability)
    trafficScore += _getRandomVariation(point);
    
    // 5. SPECIAL CONDITIONS
    trafficScore += _getSpecialConditions(time, point);
    
    // Normalize score to 0.0-1.0 range
    trafficScore = math.max(0.0, math.min(1.0, trafficScore));
    
    // Convert score to traffic level
    return _scoreToTrafficLevel(trafficScore);
  }
  
  /// Apply AI traffic logic to all segments
  static List<RouteSegment> applyAITraffic(List<RouteSegment> segments, {
    DateTime? currentTime,
  }) {
    final time = currentTime ?? DateTime.now();
    
    return segments.map((segment) {
      final traffic = getTrafficForSegment(
        segment.start,
        currentTime: time,
        roadType: _inferRoadType(segment),
        speedLimit: _inferSpeedLimit(segment),
      );
      
      return RouteSegment(
        start: segment.start,
        end: segment.end,
        traffic: traffic,
        distance: segment.distance,
        segmentIndex: segment.segmentIndex,
        roadName: segment.roadName,
      );
    }).toList();
  }
  
  /// Time-based traffic patterns (rush hours, weekends, etc.)
  static double _getTimeBasedTraffic(int hour, int dayOfWeek) {
    double score = 0.0;
    
    // Weekend traffic is generally lighter
    if (dayOfWeek >= 6) { // Saturday = 6, Sunday = 7
      score -= 0.2;
      
      // Weekend evening traffic (shopping, entertainment)
      if (hour >= 18 && hour <= 21) {
        score += 0.3;
      }
    } else {
      // Weekday traffic patterns
      
      // Morning rush hour (8-10 AM)
      if (hour >= 8 && hour <= 10) {
        score += 0.6;
      }
      
      // Evening rush hour (5-8 PM)
      if (hour >= 17 && hour <= 20) {
        score += 0.7;
      }
      
      // Lunch hour traffic (12-1 PM)
      if (hour >= 12 && hour <= 13) {
        score += 0.3;
      }
      
      // Late night traffic is minimal
      if (hour >= 23 || hour <= 5) {
        score -= 0.3;
      }
    }
    
    return score;
  }
  
  /// Location-based traffic patterns (urban vs rural, major cities)
  static double _getLocationBasedTraffic(LatLng point) {
    double score = 0.0;
    
    // Major Indian cities with higher traffic
    final majorCities = [
      {'name': 'Delhi', 'lat': 28.6139, 'lng': 77.2090, 'radius': 0.5},
      {'name': 'Mumbai', 'lat': 19.0760, 'lng': 72.8777, 'radius': 0.4},
      {'name': 'Bangalore', 'lat': 12.9716, 'lng': 77.5946, 'radius': 0.3},
      {'name': 'Chennai', 'lat': 13.0827, 'lng': 80.2707, 'radius': 0.3},
      {'name': 'Kolkata', 'lat': 22.5726, 'lng': 88.3639, 'radius': 0.3},
      {'name': 'Hyderabad', 'lat': 17.3850, 'lng': 78.4867, 'radius': 0.3},
      {'name': 'Pune', 'lat': 18.5204, 'lng': 73.8567, 'radius': 0.2},
      {'name': 'Ahmedabad', 'lat': 23.0225, 'lng': 72.5714, 'radius': 0.2},
      {'name': 'Lucknow', 'lat': 26.8467, 'lng': 80.9462, 'radius': 0.2},
      {'name': 'Gorakhpur', 'lat': 26.7606, 'lng': 83.3732, 'radius': 0.1},
    ];
    
    // Check proximity to major cities
    for (final city in majorCities) {
      final distance = _calculateDistance(
        point,
        LatLng(city['lat'] as double, city['lng'] as double),
      );
      
      if (distance <= (city['radius'] as double)) {
        // Closer to city center = more traffic
        final proximityFactor = 1.0 - (distance / (city['radius'] as double));
        score += 0.4 * proximityFactor;
        break;
      }
    }
    
    // 🎯 ENHANCED LOCATION VARIATION - Create realistic traffic hotspots
    
    // 1. Coordinate-based traffic variation (creates natural hotspots)
    final latNoise = (point.latitude * 1000) % 1.0;
    final lngNoise = (point.longitude * 1000) % 1.0;
    final combinedNoise = (latNoise + lngNoise) / 2.0;
    
    // Create traffic hotspots at specific coordinate patterns
    if (combinedNoise > 0.8) {
      score += 0.5; // High traffic hotspot
    } else if (combinedNoise > 0.6) {
      score += 0.3; // Medium traffic area
    } else if (combinedNoise < 0.2) {
      score -= 0.2; // Low traffic area
    }
    
    // 2. Junction/intersection simulation (coordinate intersections)
    final latInt = (point.latitude * 100).floor();
    final lngInt = (point.longitude * 100).floor();
    if ((latInt % 5 == 0) || (lngInt % 5 == 0)) {
      score += 0.3; // Intersections have higher traffic
    }
    
    // 3. Commercial area simulation (specific coordinate patterns)
    final commercialPattern = ((point.latitude + point.longitude) * 100) % 10;
    if (commercialPattern >= 7 && commercialPattern <= 8) {
      score += 0.4; // Commercial areas have high traffic
    }
    
    // 4. Industrial area simulation
    final industrialPattern = (point.latitude * point.longitude * 1000) % 10;
    if (industrialPattern >= 8.5) {
      score += 0.2; // Industrial areas have moderate traffic
    }
    
    // 5. Residential area variation
    final residentialPattern = (math.sin(point.latitude * 10) + math.cos(point.longitude * 10));
    if (residentialPattern > 1.5) {
      score += 0.1; // Dense residential areas
    } else if (residentialPattern < -1.5) {
      score -= 0.1; // Sparse residential areas
    }
    
    // Highway patterns (using coordinate patterns to identify highways)
    if (_isLikelyHighway(point)) {
      score += 0.2; // Highways generally have moderate traffic
    }
    
    // Urban density estimation (simplified)
    final urbanDensity = _estimateUrbanDensity(point);
    score += urbanDensity * 0.3;
    
    return score;
  }
  
  /// Road type influence on traffic
  static double _getRoadTypeTraffic(String? roadType, double? speedLimit) {
    double score = 0.0;
    
    if (roadType != null) {
      switch (roadType.toLowerCase()) {
        case 'highway':
        case 'trunk':
          score += 0.2; // Highways have moderate base traffic
          break;
        case 'primary':
          score += 0.3; // Primary roads have higher traffic
          break;
        case 'secondary':
          score += 0.2;
          break;
        case 'residential':
          score += 0.1; // Residential roads have lower traffic
          break;
        case 'service':
          score -= 0.1; // Service roads have minimal traffic
          break;
      }
    }
    
    // Speed limit influence
    if (speedLimit != null) {
      if (speedLimit >= 80) {
        score += 0.1; // High-speed roads tend to have more traffic
      } else if (speedLimit <= 30) {
        score -= 0.1; // Low-speed roads have less traffic
      }
    }
    
    return score;
  }
  
  /// Random variation to simulate real-world unpredictability
  static double _getRandomVariation(LatLng point) {
    // Use coordinates as seed for consistent randomness
    final seed = (point.latitude * 1000 + point.longitude * 1000).toInt();
    final random = math.Random(seed);
    
    // 🎯 ENHANCED RANDOM VARIATION - Create more diverse patterns
    
    // 1. Base random variation (-0.15 to +0.15)
    double variation = (random.nextDouble() - 0.5) * 0.3;
    
    // 2. Coordinate-based pseudo-random patterns
    final latPattern = (point.latitude * 137.5) % 1.0; // Golden ratio for natural distribution
    final lngPattern = (point.longitude * 137.5) % 1.0;
    
    // Create traffic clusters and gaps
    if (latPattern > 0.85 || lngPattern > 0.85) {
      variation += 0.2; // Traffic cluster
    } else if (latPattern < 0.15 || lngPattern < 0.15) {
      variation -= 0.2; // Traffic gap
    }
    
    // 3. Sine wave patterns for natural variation
    final sineVariation = math.sin(point.latitude * 50) * math.cos(point.longitude * 50) * 0.1;
    variation += sineVariation;
    
    // 4. Distance-based variation (segments further apart have more variation)
    final distanceHash = ((point.latitude + point.longitude) * 1000).toInt() % 100;
    if (distanceHash > 80) {
      variation += 0.15; // Occasional traffic spike
    } else if (distanceHash < 10) {
      variation -= 0.15; // Occasional clear road
    }
    
    return variation;
  }
  
  /// Special conditions (weather, events, construction)
  static double _getSpecialConditions(DateTime time, LatLng point) {
    double score = 0.0;
    
    // Simulate weather impact (monsoon season in India: June-September)
    if (time.month >= 6 && time.month <= 9) {
      score += 0.1; // Monsoon increases traffic congestion
    }
    
    // Simulate festival impact (simplified)
    if (_isFestivalSeason(time)) {
      score += 0.2;
    }
    
    // Simulate construction zones (using coordinate patterns)
    if (_isConstructionZone(point)) {
      score += 0.3;
    }
    
    return score;
  }
  
  /// Convert traffic score to traffic level
  static TrafficLevel _scoreToTrafficLevel(double score) {
    // 🎯 ENHANCED THRESHOLDS - Create more varied traffic distribution
    
    // Adjust thresholds for better variation
    if (score >= 0.65) {
      return TrafficLevel.high;
    } else if (score >= 0.25) {
      return TrafficLevel.medium;
    } else {
      return TrafficLevel.low;
    }
  }
  
  /// Infer road type from segment characteristics
  static String _inferRoadType(RouteSegment segment) {
    final distance = segment.distance;
    
    // Long segments are likely highways
    if (distance > 2.0) {
      return 'highway';
    } else if (distance > 0.5) {
      return 'primary';
    } else {
      return 'secondary';
    }
  }
  
  /// Infer speed limit from road type and location
  static double _inferSpeedLimit(RouteSegment segment) {
    final roadType = _inferRoadType(segment);
    
    switch (roadType) {
      case 'highway':
        return 80.0;
      case 'primary':
        return 60.0;
      case 'secondary':
        return 40.0;
      default:
        return 30.0;
    }
  }
  
  /// Check if location is likely a highway
  static bool _isLikelyHighway(LatLng point) {
    // Simplified: highways often follow straight lines
    // In real implementation, this would use road network data
    final latPattern = (point.latitude * 100) % 10;
    final lngPattern = (point.longitude * 100) % 10;
    
    return (latPattern < 2 || lngPattern < 2);
  }
  
  /// Estimate urban density based on location
  static double _estimateUrbanDensity(LatLng point) {
    // Simplified urban density estimation
    // In real implementation, this would use population density data
    
    // Areas with more decimal precision in coordinates tend to be more urban
    final latPrecision = _getCoordinatePrecision(point.latitude);
    final lngPrecision = _getCoordinatePrecision(point.longitude);
    
    final avgPrecision = (latPrecision + lngPrecision) / 2;
    return math.min(1.0, avgPrecision / 4.0);
  }
  
  /// Get coordinate precision (number of significant decimal places)
  static int _getCoordinatePrecision(double coordinate) {
    final str = coordinate.toString();
    final decimalIndex = str.indexOf('.');
    if (decimalIndex == -1) return 0;
    
    return str.length - decimalIndex - 1;
  }
  
  /// Check if current time is festival season
  static bool _isFestivalSeason(DateTime time) {
    // Major Indian festivals (simplified)
    final month = time.month;
    
    // Diwali season (October-November)
    if (month == 10 || month == 11) return true;
    
    // Holi season (March)
    if (month == 3) return true;
    
    // Durga Puja season (September-October)
    if (month == 9 || month == 10) return true;
    
    return false;
  }
  
  /// Check if location is in construction zone
  static bool _isConstructionZone(LatLng point) {
    // Simplified construction zone detection
    // In real implementation, this would use construction data APIs
    
    final hash = (point.latitude * 1000 + point.longitude * 1000).toInt();
    return (hash % 100) < 5; // 5% of segments are in construction zones
  }
  
  /// Calculate distance between two points
  static double _calculateDistance(LatLng point1, LatLng point2) {
    return RouteSegment.calculateDistance(point1, point2);
  }
  
  /// Get traffic explanation for debugging/UI
  static String getTrafficExplanation(LatLng point, TrafficLevel traffic, {
    DateTime? currentTime,
  }) {
    final time = currentTime ?? DateTime.now();
    final hour = time.hour;
    final dayOfWeek = time.weekday;
    
    final reasons = <String>[];
    
    // Time-based reasons
    if (dayOfWeek <= 5) { // Weekday
      if (hour >= 8 && hour <= 10) {
        reasons.add('Morning rush hour');
      } else if (hour >= 17 && hour <= 20) {
        reasons.add('Evening rush hour');
      } else if (hour >= 12 && hour <= 13) {
        reasons.add('Lunch hour traffic');
      }
    } else {
      reasons.add('Weekend traffic');
    }
    
    // Location-based reasons
    if (_isNearMajorCity(point)) {
      reasons.add('Near major city');
    }
    
    if (_isLikelyHighway(point)) {
      reasons.add('Highway traffic');
    }
    
    // Special conditions
    if (_isFestivalSeason(time)) {
      reasons.add('Festival season');
    }
    
    if (time.month >= 6 && time.month <= 9) {
      reasons.add('Monsoon season');
    }
    
    if (_isConstructionZone(point)) {
      reasons.add('Construction zone');
    }
    
    if (reasons.isEmpty) {
      reasons.add('Normal traffic conditions');
    }
    
    return reasons.join(', ');
  }
  
  /// Check if point is near a major city
  static bool _isNearMajorCity(LatLng point) {
    final majorCities = [
      LatLng(28.6139, 77.2090), // Delhi
      LatLng(19.0760, 72.8777), // Mumbai
      LatLng(12.9716, 77.5946), // Bangalore
      LatLng(13.0827, 80.2707), // Chennai
      LatLng(22.5726, 88.3639), // Kolkata
    ];
    
    for (final city in majorCities) {
      if (_calculateDistance(point, city) <= 0.5) {
        return true;
      }
    }
    
    return false;
  }
}