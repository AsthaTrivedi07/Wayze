import 'dart:math' show atan2, sqrt, pi;
import 'package:latlong2/latlong.dart';
import '../models/route_history.dart';

/// AI-Simulated Traffic Intelligence for Indian Roads
///
/// INSPIRATION: Google Maps Traffic System
/// This service simulates intelligent traffic prediction based on:
/// 1. Proximity to crowded places (stations, markets, IT hubs)
/// 2. Time-of-day patterns
/// 3. Indian traffic characteristics
///
/// FUTURE ML INTEGRATION:
/// This mock logic can be replaced with:
/// - Real-time traffic APIs
/// - Machine Learning models trained on Indian traffic data
/// - Historical traffic pattern analysis
/// - Live GPS data from users
///
/// ACADEMIC DISCLAIMER:
/// This is simulated traffic for demonstration purposes.
/// Real traffic apps use live data from multiple sources.
class TrafficIntelligence {
  // MOCK DATASET: Major crowded places in India
  // In production, this would be a comprehensive database
  static final List<
    CrowdedPlace
  >
  _crowdedPlaces = [
    // Railway Stations - Always heavy traffic
    CrowdedPlace(
      'Kanpur Central',
      LatLng(
        26.4499,
        80.3319,
      ),
      PlaceType.railwayStation,
      2.0,
    ),
    CrowdedPlace(
      'Gorakhpur Junction',
      LatLng(
        26.7606,
        83.3732,
      ),
      PlaceType.railwayStation,
      2.5,
    ),
    CrowdedPlace(
      'Lucknow Junction',
      LatLng(
        26.8467,
        80.9462,
      ),
      PlaceType.railwayStation,
      2.0,
    ),
    CrowdedPlace(
      'Allahabad Junction',
      LatLng(
        25.4358,
        81.8463,
      ),
      PlaceType.railwayStation,
      2.0,
    ),
    CrowdedPlace(
      'New Delhi Railway Station',
      LatLng(
        28.6428,
        77.2197,
      ),
      PlaceType.railwayStation,
      3.0,
    ),

    // Bus Terminals
    CrowdedPlace(
      'Kanpur Bus Station',
      LatLng(
        26.4478,
        80.3463,
      ),
      PlaceType.busTerminal,
      1.5,
    ),
    CrowdedPlace(
      'Gorakhpur Bus Stand',
      LatLng(
        26.7588,
        83.3697,
      ),
      PlaceType.busTerminal,
      1.5,
    ),

    // City Centers & Markets
    CrowdedPlace(
      'Kanpur Mall Road',
      LatLng(
        26.4607,
        80.3261,
      ),
      PlaceType.cityCenter,
      1.0,
    ),
    CrowdedPlace(
      'Gorakhpur City Center',
      LatLng(
        26.7606,
        83.3732,
      ),
      PlaceType.cityCenter,
      1.0,
    ),
    CrowdedPlace(
      'Connaught Place Delhi',
      LatLng(
        28.6315,
        77.2167,
      ),
      PlaceType.cityCenter,
      2.0,
    ),
    CrowdedPlace(
      'Chandni Chowk',
      LatLng(
        28.6506,
        77.2334,
      ),
      PlaceType.market,
      1.5,
    ),

    // IT Hubs (time-sensitive traffic)
    CrowdedPlace(
      'Sector 62 Noida',
      LatLng(
        28.6271,
        77.3716,
      ),
      PlaceType.itHub,
      2.0,
    ),
    CrowdedPlace(
      'Cyber City Gurgaon',
      LatLng(
        28.4595,
        77.0266,
      ),
      PlaceType.itHub,
      2.5,
    ),
    CrowdedPlace(
      'Electronic City Bangalore',
      LatLng(
        12.8456,
        77.6603,
      ),
      PlaceType.itHub,
      2.0,
    ),

    // Major Highways (generally less congested)
    CrowdedPlace(
      'NH-2 Delhi-Kolkata',
      LatLng(
        27.5706,
        80.0982,
      ),
      PlaceType.highway,
      5.0,
    ),
    CrowdedPlace(
      'NH-1 Delhi-Amritsar',
      LatLng(
        28.7041,
        77.1025,
      ),
      PlaceType.highway,
      4.0,
    ),
  ];

  /// Analyze traffic for a route segment
  ///
  /// ALGORITHM:
  /// 1. Check proximity to crowded places
  /// 2. Apply time-of-day multipliers
  /// 3. Consider place type characteristics
  /// 4. Return traffic level with reasoning
  static TrafficAnalysis analyzeSegmentTraffic(
    LatLng point,
    DateTime currentTime,
  ) {
    final hour = currentTime.hour;
    final isWeekend =
        currentTime.weekday >=
        6;

    // Find nearest crowded place
    CrowdedPlace? nearestPlace;
    double minDistance = double.infinity;

    for (final place in _crowdedPlaces) {
      final distance = _calculateDistance(
        point,
        place.location,
      );
      if (distance <
              place.radiusKm &&
          distance <
              minDistance) {
        minDistance = distance;
        nearestPlace = place;
      }
    }

    // Base traffic level
    TrafficStatus baseTraffic = TrafficStatus.low;
    String reason = 'Open road';

    if (nearestPlace !=
        null) {
      // Apply place-specific traffic rules
      baseTraffic = _getPlaceTraffic(
        nearestPlace,
        hour,
        isWeekend,
      );
      reason = 'Near ${nearestPlace.name}';
    }

    // Apply time-of-day multipliers
    final adjustedTraffic = _applyTimeMultiplier(
      baseTraffic,
      hour,
      isWeekend,
    );

    return TrafficAnalysis(
      trafficLevel: adjustedTraffic,
      reason: reason,
      nearestPlace: nearestPlace?.name,
      timeOfDay: _getTimeOfDayDescription(
        hour,
      ),
    );
  }

  /// Get traffic level for a specific place type
  static TrafficStatus _getPlaceTraffic(
    CrowdedPlace place,
    int hour,
    bool isWeekend,
  ) {
    switch (place.type) {
      case PlaceType.railwayStation:
        // Railway stations: Always busy, peak during commute hours
        if (hour >=
                    7 &&
                hour <=
                    10 ||
            hour >=
                    17 &&
                hour <=
                    20) {
          return TrafficStatus.high;
        }
        return TrafficStatus.medium;

      case PlaceType.busTerminal:
        // Bus terminals: Moderate traffic, higher during day
        if (hour >=
                6 &&
            hour <=
                22) {
          return TrafficStatus.medium;
        }
        return TrafficStatus.low;

      case PlaceType.cityCenter:
        // City centers: Busy during day, less at night
        if (isWeekend &&
            hour >=
                10 &&
            hour <=
                22) {
          return TrafficStatus.high;
        }
        if (hour >=
                9 &&
            hour <=
                21) {
          return TrafficStatus.medium;
        }
        return TrafficStatus.low;

      case PlaceType.market:
        // Markets: Very busy during day, closed at night
        if (hour >=
                10 &&
            hour <=
                20) {
          return TrafficStatus.high;
        }
        return TrafficStatus.low;

      case PlaceType.itHub:
        // IT hubs: Peak during office hours
        if (!isWeekend &&
            (hour >=
                        8 &&
                    hour <=
                        11 ||
                hour >=
                        17 &&
                    hour <=
                        21)) {
          return TrafficStatus.high;
        }
        if (!isWeekend &&
            hour >=
                9 &&
            hour <=
                18) {
          return TrafficStatus.medium;
        }
        return TrafficStatus.low;

      case PlaceType.highway:
        // Highways: Generally free-flowing
        if (hour >=
                6 &&
            hour <=
                22) {
          return TrafficStatus.low;
        }
        return TrafficStatus.low;
    }
  }

  /// Apply time-of-day traffic multipliers
  static TrafficStatus _applyTimeMultiplier(
    TrafficStatus baseTraffic,
    int hour,
    bool isWeekend,
  ) {
    // Rush hour multiplier (7-10 AM, 5-8 PM on weekdays)
    if (!isWeekend &&
        (hour >=
                    7 &&
                hour <=
                    10 ||
            hour >=
                    17 &&
                hour <=
                    20)) {
      // Increase traffic level during rush hours
      switch (baseTraffic) {
        case TrafficStatus.low:
          return TrafficStatus.medium;
        case TrafficStatus.medium:
          return TrafficStatus.high;
        case TrafficStatus.high:
          return TrafficStatus.high; // Already at max
      }
    }

    // Late night reduction (11 PM - 5 AM)
    if (hour >=
            23 ||
        hour <=
            5) {
      switch (baseTraffic) {
        case TrafficStatus.high:
          return TrafficStatus.medium;
        case TrafficStatus.medium:
          return TrafficStatus.low;
        case TrafficStatus.low:
          return TrafficStatus.low; // Already at min
      }
    }

    return baseTraffic;
  }

  /// Calculate distance between two points in kilometers
  static double _calculateDistance(
    LatLng point1,
    LatLng point2,
  ) {
    const double earthRadius = 6371; // Earth's radius in km

    final dLat = _degreesToRadians(
      point2.latitude -
          point1.latitude,
    );
    final dLng = _degreesToRadians(
      point2.longitude -
          point1.longitude,
    );

    final a =
        (dLat /
                2) *
            (dLat /
                2) +
        _degreesToRadians(
              point1.latitude,
            ) *
            _degreesToRadians(
              point2.latitude,
            ) *
            (dLng /
                2) *
            (dLng /
                2);

    final c =
        2 *
        atan2(
          sqrt(
            a,
          ),
          sqrt(
            1 -
                a,
          ),
        );
    return earthRadius *
        c;
  }

  static double
  _degreesToRadians(
    double degrees,
  ) =>
      degrees *
      (pi /
          180);

  /// Get time of day description
  static String _getTimeOfDayDescription(
    int hour,
  ) {
    if (hour >=
            5 &&
        hour <
            12) {
      return 'Morning';
    }
    if (hour >=
            12 &&
        hour <
            17) {
      return 'Afternoon';
    }
    if (hour >=
            17 &&
        hour <
            21) {
      return 'Evening';
    }
    return 'Night';
  }

  /// Analyze entire route and return traffic segments
  ///
  /// GOOGLE MAPS INSPIRATION:
  /// This mimics how Google Maps colors route segments based on traffic
  static List<
    TrafficSegment
  >
  analyzeRouteTraffic(
    List<
      LatLng
    >
    routePoints,
  ) {
    final segments =
        <
          TrafficSegment
        >[];
    final currentTime = DateTime.now();

    // Analyze traffic every 10 points to create segments
    const segmentSize = 10;

    for (
      int i = 0;
      i <
          routePoints.length;
      i += segmentSize
    ) {
      final endIndex =
          (i +
                  segmentSize <
              routePoints.length)
          ? i +
                segmentSize
          : routePoints.length;

      final segmentPoints = routePoints.sublist(
        i,
        endIndex,
      );
      final midPoint =
          segmentPoints[segmentPoints.length ~/
              2];

      final analysis = analyzeSegmentTraffic(
        midPoint,
        currentTime,
      );

      segments.add(
        TrafficSegment(
          points: segmentPoints,
          trafficLevel: analysis.trafficLevel,
          reason: analysis.reason,
        ),
      );
    }

    return segments;
  }
}

/// Represents a crowded place that affects traffic
class CrowdedPlace {
  final String name;
  final LatLng location;
  final PlaceType type;
  final double radiusKm; // Radius of influence

  CrowdedPlace(
    this.name,
    this.location,
    this.type,
    this.radiusKm,
  );
}

/// Types of places that affect traffic differently
enum PlaceType {
  railwayStation,
  busTerminal,
  cityCenter,
  market,
  itHub,
  highway,
}

/// Result of traffic analysis for a point
class TrafficAnalysis {
  final TrafficStatus trafficLevel;
  final String reason;
  final String? nearestPlace;
  final String timeOfDay;

  TrafficAnalysis({
    required this.trafficLevel,
    required this.reason,
    this.nearestPlace,
    required this.timeOfDay,
  });
}

/// A segment of route with uniform traffic level
class TrafficSegment {
  final List<
    LatLng
  >
  points;
  final TrafficStatus trafficLevel;
  final String reason;

  TrafficSegment({
    required this.points,
    required this.trafficLevel,
    required this.reason,
  });
}
