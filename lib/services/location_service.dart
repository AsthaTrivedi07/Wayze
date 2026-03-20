import 'package:location/location.dart';
import 'dart:math'
    show
        atan2,
        sqrt,
        pi;

class LocationService {
  static final LocationService _instance = LocationService._internal();
  factory LocationService() => _instance;
  LocationService._internal();

  final Location _location = Location();
  LocationData? _currentLocation;

  /// Get current location data
  LocationData? get currentLocation => _currentLocation;

  /// Check if location service is enabled
  Future<
    bool
  >
  isLocationServiceEnabled() async {
    try {
      return await _location.serviceEnabled();
    } catch (
      e
    ) {
      print(
        'Error checking location service: $e',
      );
      return false;
    }
  }

  /// Request location service to be enabled
  Future<
    bool
  >
  requestLocationService() async {
    try {
      bool serviceEnabled = await _location.serviceEnabled();
      if (!serviceEnabled) {
        serviceEnabled = await _location.requestService();
      }
      return serviceEnabled;
    } catch (
      e
    ) {
      print(
        'Error requesting location service: $e',
      );
      return false;
    }
  }

  /// Check location permission status
  Future<
    PermissionStatus
  >
  checkLocationPermission() async {
    try {
      return await _location.hasPermission();
    } catch (
      e
    ) {
      print(
        'Error checking location permission: $e',
      );
      return PermissionStatus.denied;
    }
  }

  /// Request location permission
  Future<
    PermissionStatus
  >
  requestLocationPermission() async {
    try {
      PermissionStatus permission = await _location.hasPermission();

      if (permission ==
          PermissionStatus.denied) {
        permission = await _location.requestPermission();
      }

      return permission;
    } catch (
      e
    ) {
      print(
        'Error requesting location permission: $e',
      );
      return PermissionStatus.denied;
    }
  }

  /// Get current location with proper error handling and validation
  Future<
    LocationData?
  >
  getCurrentLocation() async {
    try {
      // Check if location service is enabled
      bool serviceEnabled = await requestLocationService();
      if (!serviceEnabled) {
        print('❌ Location service is not enabled');
        throw Exception(
          'Location service is not enabled',
        );
      }

      // Check and request permission
      PermissionStatus permission = await requestLocationPermission();
      if (permission ==
              PermissionStatus.denied ||
          permission ==
              PermissionStatus.deniedForever) {
        print('❌ Location permission denied');
        throw Exception(
          'Location permission denied',
        );
      }

      // Get location data
      _currentLocation = await _location.getLocation();
      
      // Validate coordinates
      if (_currentLocation != null) {
        final lat = _currentLocation!.latitude;
        final lng = _currentLocation!.longitude;
        
        print('📍 GPS Location Retrieved: Lat=$lat, Lng=$lng');
        
        // Validate coordinate ranges
        if (lat == null || lng == null) {
          print('❌ GPS returned null coordinates');
          return null;
        }
        
        if (!isValidCoordinate(lat, lng)) {
          print('❌ GPS coordinates out of valid range: Lat=$lat, Lng=$lng');
          return null;
        }
        
        // Check if coordinates are realistic for India
        if (!isRealisticForIndia(lat, lng)) {
          print('⚠️ Warning: GPS coordinates not in India region: Lat=$lat, Lng=$lng');
          print('   This may cause incorrect distance calculations.');
        } else {
          print('✅ GPS coordinates validated successfully');
        }
      }
      
      return _currentLocation;
    } catch (
      e
    ) {
      print(
        '❌ Error getting current location: $e',
      );
      return null;
    }
  }

  /// Validate if coordinates are within valid ranges
  bool isValidCoordinate(double latitude, double longitude) {
    return latitude >= -90 && 
           latitude <= 90 && 
           longitude >= -180 && 
           longitude <= 180;
  }

  /// Check if coordinates are realistic for India
  /// India bounds: Lat 8°N to 37°N, Lng 68°E to 97°E
  bool isRealisticForIndia(double latitude, double longitude) {
    return latitude >= 8.0 && 
           latitude <= 37.0 && 
           longitude >= 68.0 && 
           longitude <= 97.0;
  }

  /// Listen to location changes
  Stream<
    LocationData
  >
  getLocationStream() {
    return _location.onLocationChanged;
  }

  /// Get formatted location string
  String getLocationString(
    LocationData? locationData,
  ) {
    if (locationData ==
        null) {
      return 'Location unavailable';
    }

    return 'Lat: ${locationData.latitude?.toStringAsFixed(6)}, '
        'Lng: ${locationData.longitude?.toStringAsFixed(6)}';
  }

  /// Calculate distance between two points (in kilometers)
  double calculateDistance(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const double earthRadius = 6371; // Earth's radius in kilometers

    double dLat = _degreesToRadians(
      lat2 -
          lat1,
    );
    double dLon = _degreesToRadians(
      lon2 -
          lon1,
    );

    double a =
        (dLat /
                2) *
            (dLat /
                2) +
        _degreesToRadians(
              lat1,
            ) *
            _degreesToRadians(
              lat2,
            ) *
            (dLon /
                2) *
            (dLon /
                2);

    double c =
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

  /// Convert degrees to radians
  double _degreesToRadians(
    double degrees,
  ) {
    return degrees *
        (pi /
            180);
  }
}
