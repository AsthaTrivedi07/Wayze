/// API Configuration for WAYZE Navigation System
/// 
/// This file contains API keys and configuration for external services.
/// 
/// IMPORTANT: 
/// - Replace placeholder API keys with your actual keys
/// - Add this file to .gitignore to keep keys secure
/// - Use environment variables in production
class ApiConfig {
  /// HERE Traffic API Configuration
  /// 
  /// Get your free HERE API key from: https://developer.here.com/
  /// 
  /// Features included:
  /// - Real-time traffic flow data
  /// - Speed and jam factor information
  /// - Road segment geometry
  /// - Up to 250,000 requests/month (free tier)
  static const String hereApiKey = 'YOUR_HERE_API_KEY';
  
  /// HERE API Base URLs
  static const String hereTrafficBaseUrl = 'https://data.traffic.hereapi.com/v7/flow';
  static const String hereRoutingBaseUrl = 'https://router.hereapi.com/v8/routes';
  static const String hereGeocodingBaseUrl = 'https://geocode.search.hereapi.com/v1';
  
  /// API Request Timeouts (in seconds)
  static const int trafficApiTimeout = 10;
  static const int routingApiTimeout = 15;
  static const int geocodingApiTimeout = 8;
  
  /// Traffic Data Configuration
  static const Duration trafficCacheExpiry = Duration(minutes: 5);
  static const double trafficMatchThreshold = 50.0; // meters
  static const double routeBoundingBoxPadding = 0.005; // degrees
  
  /// Traffic Level Thresholds (speed ratio)
  static const double lowTrafficThreshold = 0.7;   // > 70% of speed limit
  static const double mediumTrafficThreshold = 0.4; // 40-70% of speed limit
  // < 40% of speed limit = high traffic
  
  /// API Feature Flags
  static const bool enableHereTraffic = true;
  static const bool enableHereRouting = false; // Keep using OSRM for now
  static const bool enableHereGeocoding = false; // Keep using Nominatim for now
  
  /// Development/Debug Settings
  static const bool enableTrafficLogging = true;
  static const bool enableApiCaching = true;
  static const bool showDataSourceInUI = true;
  
  /// Geocoding Configuration
  static const String nominatimBaseUrl = 'https://nominatim.openstreetmap.org';
  static const String geocodingCountryBias = 'in'; // India bias
  static const int geocodingMaxResults = 5;
  static const double maxAcceptableDistanceKm = 100.0;
  static const int geocodingTimeoutSeconds = 10;
  
  /// Geocoding Feature Flags
  static const bool enableLocationBiasedSearch = true;
  static const bool enableDistanceFiltering = true;
  static const bool enableGeocodingLogging = true;
  static const bool showDistanceInResults = true;
  
  /// Validate API configuration
  static bool get isHereApiConfigured => hereApiKey != 'YOUR_HERE_API_KEY';
  
  /// Get HERE API key with validation
  static String? get validatedHereApiKey {
    if (isHereApiConfigured) {
      return hereApiKey;
    }
    return null;
  }
  
  /// API usage limits (free tier)
  static const Map<String, int> apiLimits = {
    'here_traffic_monthly': 250000,
    'here_routing_monthly': 250000,
    'here_geocoding_monthly': 250000,
  };
  
  /// Get API configuration summary for debugging
  static Map<String, dynamic> getConfigSummary() {
    return {
      'here_api_configured': isHereApiConfigured,
      'traffic_enabled': enableHereTraffic,
      'routing_enabled': enableHereRouting,
      'geocoding_enabled': enableHereGeocoding,
      'cache_expiry_minutes': trafficCacheExpiry.inMinutes,
      'match_threshold_meters': trafficMatchThreshold,
      'logging_enabled': enableTrafficLogging,
    };
  }
}