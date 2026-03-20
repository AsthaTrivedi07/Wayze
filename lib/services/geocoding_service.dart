import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

/// Geocoding service using OpenStreetMap Nominatim API
/// This service converts place names to coordinates without requiring API keys
/// Uses the free Nominatim service provided by OpenStreetMap
class GeocodingService {
  static const String _baseUrl = 'https://nominatim.openstreetmap.org';

  /// Search for a place and return its coordinates
  /// Uses OpenStreetMap Nominatim API - completely free, no API key required
  /// This is why we chose OpenStreetMap over Google Maps for this academic project
  Future<
    GeocodingResult?
  >
  searchPlace(
    String query,
  ) async {
    if (query.trim().isEmpty) return null;

    try {
      // Construct the Nominatim search URL
      // format=json returns JSON response
      // limit=1 returns only the best match
      // addressdetails=1 includes detailed address information
      final url = Uri.parse(
        '$_baseUrl/search?q=${Uri.encodeComponent(query)}&format=json&limit=1&addressdetails=1',
      );

      print(
        'Geocoding request: $url',
      );

      final response = await http.get(
        url,
        headers: {
          'User-Agent': 'WAYZE-App/1.0 (Academic Project)', // Required by Nominatim
        },
      );

      if (response.statusCode ==
          200) {
        final List<
          dynamic
        >
        results = json.decode(
          response.body,
        );

        if (results.isNotEmpty) {
          final result = results[0];

          return GeocodingResult(
            displayName:
                result['display_name'] ??
                query,
            latitude: double.parse(
              result['lat'],
            ),
            longitude: double.parse(
              result['lon'],
            ),
            address: _parseAddress(
              result['address'],
            ),
          );
        }
      } else {
        print(
          'Geocoding error: ${response.statusCode} - ${response.body}',
        );
      }
    } catch (
      e
    ) {
      print(
        'Geocoding exception: $e',
      );
    }

    return null;
  }

  /// Parse address components from Nominatim response
  Map<
    String,
    String
  >
  _parseAddress(
    Map<
      String,
      dynamic
    >?
    address,
  ) {
    if (address ==
        null) {
      return {};
    }

    return {
      'city':
          address['city'] ??
          address['town'] ??
          address['village'] ??
          '',
      'state':
          address['state'] ??
          '',
      'country':
          address['country'] ??
          '',
      'postcode':
          address['postcode'] ??
          '',
    };
  }

  /// Reverse geocoding - convert coordinates to place name
  Future<
    String?
  >
  reverseGeocode(
    double latitude,
    double longitude,
  ) async {
    try {
      final url = Uri.parse(
        '$_baseUrl/reverse?lat=$latitude&lon=$longitude&format=json&addressdetails=1',
      );

      final response = await http.get(
        url,
        headers: {
          'User-Agent': 'WAYZE-App/1.0 (Academic Project)',
        },
      );

      if (response.statusCode ==
          200) {
        final result = json.decode(
          response.body,
        );
        return result['display_name'] ??
            'Unknown Location';
      }
    } catch (
      e
    ) {
      print(
        'Reverse geocoding exception: $e',
      );
    }

    return null;
  }
}

/// Result from geocoding search
class GeocodingResult {
  final String displayName;
  final double latitude;
  final double longitude;
  final Map<
    String,
    String
  >
  address;

  GeocodingResult({
    required this.displayName,
    required this.latitude,
    required this.longitude,
    required this.address,
  });

  LatLng get coordinates => LatLng(
    latitude,
    longitude,
  );

  String get shortName {
    final city = address['city'];
    final state = address['state'];
    if (city !=
            null &&
        city.isNotEmpty) {
      return state !=
                  null &&
              state.isNotEmpty
          ? '$city, $state'
          : city;
    }
    return displayName
        .split(
          ',',
        )
        .first;
  }
}
