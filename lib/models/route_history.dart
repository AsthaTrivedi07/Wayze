import 'package:latlong2/latlong.dart';

/// Route history model for storing completed trips with analytics
class RouteHistory {
  final String source;
  final String destination;
  final double distance;
  final double duration;
  final DateTime timestamp;
  
  // Trip analytics
  final double actualDistanceTraveled;
  final double actualDuration;
  final double averageSpeed;
  final int offRouteCount;
  final int recalculationCount;

  RouteHistory({
    required this.source,
    required this.destination,
    required this.distance,
    required this.duration,
    required this.timestamp,
    this.actualDistanceTraveled = 0.0,
    this.actualDuration = 0.0,
    this.averageSpeed = 0.0,
    this.offRouteCount = 0,
    this.recalculationCount = 0,
  });

  String get formattedDistance {
    if (distance < 1) {
      return '${(distance * 1000).round()} m';
    }
    return '${distance.toStringAsFixed(1)} km';
  }

  String get formattedActualDistance {
    if (actualDistanceTraveled < 1) {
      return '${(actualDistanceTraveled * 1000).round()} m';
    }
    return '${actualDistanceTraveled.toStringAsFixed(1)} km';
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

  String get formattedActualDuration {
    final minutes = (actualDuration / 60).round();
    if (minutes < 60) {
      return '$minutes min';
    }
    final hours = minutes ~/ 60;
    final remainingMinutes = minutes % 60;
    return '$hours h $remainingMinutes min';
  }

  String get formattedAverageSpeed {
    return '${averageSpeed.toStringAsFixed(1)} km/h';
  }

  String get formattedDate {
    final now = DateTime.now();
    final difference = now.difference(timestamp);

    if (difference.inMinutes < 60) {
      return '${difference.inMinutes} min ago';
    } else if (difference.inHours < 24) {
      return '${difference.inHours} hr ago';
    } else {
      return '${difference.inDays} days ago';
    }
  }
}

/// Legacy route history model for storing previous searches (preserved for compatibility)
class RouteHistoryItem {
  final String id;
  final String sourceName;
  final String destinationName;
  final LatLng sourceCoordinates;
  final LatLng destinationCoordinates;
  final TrafficStatus trafficLevel;
  final double distance;
  final DateTime timestamp;

  RouteHistoryItem({
    required this.id,
    required this.sourceName,
    required this.destinationName,
    required this.sourceCoordinates,
    required this.destinationCoordinates,
    required this.trafficLevel,
    required this.distance,
    required this.timestamp,
  });

  String get formattedDistance {
    if (distance < 1) {
      return '${(distance * 1000).round()} m';
    }
    return '${distance.toStringAsFixed(1)} km';
  }

  String get formattedDate {
    final now = DateTime.now();
    final difference = now.difference(timestamp);

    if (difference.inMinutes < 60) {
      return '${difference.inMinutes} min ago';
    } else if (difference.inHours < 24) {
      return '${difference.inHours} hr ago';
    } else {
      return '${difference.inDays} days ago';
    }
  }
}

/// Traffic status enum
enum TrafficStatus {
  low,
  medium,
  high,
}

/// Extension for traffic status
extension TrafficStatusExtension
    on
        TrafficStatus {
  String get displayName {
    switch (this) {
      case TrafficStatus.low:
        return 'Light Traffic';
      case TrafficStatus.medium:
        return 'Moderate Traffic';
      case TrafficStatus.high:
        return 'Heavy Traffic';
    }
  }

  String get colorName {
    switch (this) {
      case TrafficStatus.low:
        return 'Green';
      case TrafficStatus.medium:
        return 'Orange';
      case TrafficStatus.high:
        return 'Red';
    }
  }
}
