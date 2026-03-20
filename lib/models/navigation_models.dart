import 'package:latlong2/latlong.dart';

/// Navigation step with turn-by-turn instruction
class NavigationStep {
  final String instruction;
  final double distance; // in kilometers
  final double duration; // in seconds
  final String roadName;
  final int type; // instruction type for icon selection
  final LatLng? coordinate; // Location of this step

  NavigationStep({
    required this.instruction,
    required this.distance,
    required this.duration,
    required this.roadName,
    this.type = 0,
    this.coordinate,
  });

  String get formattedDistance {
    if (distance < 1) {
      return '${(distance * 1000).toStringAsFixed(0)} m';
    }
    return '${distance.toStringAsFixed(1)} km';
  }

  String get formattedDuration {
    final minutes = (duration / 60).round();
    if (minutes < 1) {
      return '${duration.toStringAsFixed(0)} sec';
    }
    return '$minutes min';
  }

  /// Get icon based on instruction type
  /// Types: 0=straight, 1=right, 2=left, 3=slight_right, 4=slight_left, 
  ///        5=sharp_right, 6=sharp_left, 10=destination, 11=depart
  String get directionIcon {
    switch (type) {
      case 1:
        return '➡️'; // Turn right
      case 2:
        return '⬅️'; // Turn left
      case 3:
        return '↗️'; // Slight right
      case 4:
        return '↖️'; // Slight left
      case 5:
        return '⤴️'; // Sharp right
      case 6:
        return '⤵️'; // Sharp left
      case 10:
        return '🏁'; // Destination
      case 11:
        return '🚀'; // Depart
      default:
        return '⬆️'; // Continue straight
    }
  }

  factory NavigationStep.fromOpenRouteService(Map<String, dynamic> json) {
    return NavigationStep(
      instruction: json['instruction'] ?? 'Continue',
      distance: (json['distance'] ?? 0) / 1000, // Convert m to km
      duration: (json['duration'] ?? 0).toDouble(),
      roadName: json['name'] ?? '',
      type: json['type'] ?? 0,
    );
  }

  factory NavigationStep.mock(String instruction, double distanceKm) {
    return NavigationStep(
      instruction: instruction,
      distance: distanceKm,
      duration: (distanceKm / 50) * 3600, // Assume 50 km/h
      roadName: '',
      type: 0,
    );
  }
}

/// Route result with navigation steps
class RouteResult {
  final List<LatLng> coordinates;
  final double distance; // in kilometers
  final double duration; // in seconds
  final List<NavigationStep> navigationSteps;

  RouteResult({
    required this.coordinates,
    required this.distance,
    required this.duration,
    this.navigationSteps = const [],
  });

  String get formattedDistance {
    if (distance < 1) {
      return '${(distance * 1000).toStringAsFixed(0)} m';
    }
    return '${distance.toStringAsFixed(1)} km';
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

  bool get hasNavigationSteps => navigationSteps.isNotEmpty;
}
