import '../models/route_history.dart';

/// PART 4 - Global history service for trip tracking
/// Provides centralized storage and management of completed trips
class HistoryService {
  // Global storage for trip history (in-memory)
  static final List<RouteHistory> _history = [];

  /// Add a completed trip to history
  static void add(RouteHistory route) {
    _history.add(route);
    print('💾 Trip saved to history: ${route.source} → ${route.destination}');
  }

  /// Get all trip history (most recent first)
  static List<RouteHistory> getAll() {
    // Return reversed list to show most recent trips first
    return _history.reversed.toList();
  }

  /// Get trip count
  static int getCount() {
    return _history.length;
  }

  /// Clear all history
  static void clear() {
    _history.clear();
    print('🗑️ Trip history cleared');
  }

  /// Get trips from a specific date
  static List<RouteHistory> getTripsFromDate(DateTime date) {
    return _history.where((trip) {
      return trip.timestamp.year == date.year &&
             trip.timestamp.month == date.month &&
             trip.timestamp.day == date.day;
    }).toList();
  }

  /// Get total distance traveled
  static double getTotalDistance() {
    return _history.fold(0.0, (sum, trip) => sum + trip.distance);
  }

  /// Get total time traveled
  static double getTotalDuration() {
    return _history.fold(0.0, (sum, trip) => sum + trip.duration);
  }
}