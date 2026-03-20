import 'package:latlong2/latlong.dart';

/// Route history model for storing previous searches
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
    if (distance <
        1) {
      return '${(distance * 1000).round()} m';
    }
    return '${distance.toStringAsFixed(1)} km';
  }

  String get formattedDate {
    final now = DateTime.now();
    final difference = now.difference(
      timestamp,
    );

    if (difference.inMinutes <
        60) {
      return '${difference.inMinutes} min ago';
    } else if (difference.inHours <
        24) {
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
