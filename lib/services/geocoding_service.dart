import 'dart:convert';
import 'dart:async';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'location_service.dart';
import '../config/api_config.dart';

/// Enhanced Geocoding service with location-aware results
/// 
/// Features:
/// - India-biased search results (countrycodes=in)
/// - GPS proximity-based result selection
/// - Distance filtering to avoid far-away matches
/// - Multiple result analysis for better accuracy
/// - Comprehensive logging for debugging
class GeocodingService {
  static final String _baseUrl = ApiConfig.nominatimBaseUrl;
  final LocationService _locationService = LocationService();
  
  // Configuration constants from ApiConfig
  static final int _maxResults = ApiConfig.geocodingMaxResults;
  static final double _maxDistanceKm = ApiConfig.maxAcceptableDistanceKm;
  static final String _countryCode = ApiConfig.geocodingCountryBias;
  
  /// Enhanced search with location awareness and India bias
  /// 
  /// This method:
  /// 1. Searches with India country bias (countrycodes=in)
  /// 2. Gets multiple results (limit=5) instead of just one
  /// 3. Calculates distance from user's GPS location
  /// 4. Selects the closest result within reasonable distance
  /// 5. Provides detailed logging for debugging
  Future<GeocodingResult?> searchPlace(String query) async {
    if (query.trim().isEmpty) return null;

    if (ApiConfig.enableGeocodingLogging) {
      print('\n🔍 ===== ENHANCED GEOCODING =====');
      print('📝 Query: "$query"');
    }
    
    try {
      // Step 1: Get user's current location for proximity filtering
      final userLocation = await _locationService.getCurrentLocation();
      LatLng? userCoords;
      
      if (userLocation?.latitude != null && userLocation?.longitude != null) {
        userCoords = LatLng(userLocation!.latitude!, userLocation.longitude!);
        if (ApiConfig.enableGeocodingLogging) {
          print('📍 User GPS: ${userCoords.latitude}, ${userCoords.longitude}');
        }
      } else {
        if (ApiConfig.enableGeocodingLogging) {
          print('⚠️  No GPS location available - using first result');
        }
      }
      
      // Step 2: Build enhanced Nominatim URL with India bias
      final url = Uri.parse(
        '$_baseUrl/search?'
        'q=${Uri.encodeComponent(query)}&'
        'format=json&'
        'limit=$_maxResults&'
        'countrycodes=$_countryCode&'
        'addressdetails=1'
      );

      if (ApiConfig.enableGeocodingLogging) {
        print('📤 Nominatim Request: $url');
      }

      // Step 3: Make HTTP request with proper timeout and error handling
      final response = await http.get(
        url,
        headers: {
          'User-Agent': 'WAYZE-App/1.0 (Enhanced Geocoding)',
        },
      ).timeout(Duration(seconds: ApiConfig.geocodingTimeoutSeconds));

      if (response.statusCode == 200) {
        final List<dynamic> results = json.decode(response.body);
        
        if (ApiConfig.enableGeocodingLogging) {
          print('📥 Nominatim Response: ${response.statusCode}');
          print('📊 Found ${results.length} results');
        }
        
        if (results.isEmpty) {
          if (ApiConfig.enableGeocodingLogging) {
            print('❌ No results found for "$query"');
          }
          throw GeocodingException('No results found for "$query"');
        }
        
        // Step 4: Parse all results and calculate distances
        final candidates = <GeocodingCandidate>[];
        
        for (int i = 0; i < results.length; i++) {
          final result = results[i];
          
          try {
            final candidate = GeocodingCandidate(
              displayName: result['display_name'] ?? query,
              latitude: double.parse(result['lat']),
              longitude: double.parse(result['lon']),
              address: _parseAddress(result['address']),
              importance: (result['importance'] ?? 0.0).toDouble(),
              placeRank: (result['place_rank'] ?? 30).toInt(),
            );
            
            // Calculate distance from user if GPS available
            if (userCoords != null) {
              candidate.distanceFromUser = _calculateDistance(
                userCoords,
                candidate.coordinates,
              );
            }
            
            candidates.add(candidate);
            
            if (ApiConfig.enableGeocodingLogging) {
              print('   ${i + 1}. ${candidate.shortName}');
              print('      📍 ${candidate.latitude}, ${candidate.longitude}');
              print('      📏 Distance: ${candidate.distanceFromUser?.toStringAsFixed(1) ?? 'Unknown'} km');
              print('      ⭐ Importance: ${candidate.importance.toStringAsFixed(3)}');
            }
            
          } catch (e) {
            if (ApiConfig.enableGeocodingLogging) {
              print('⚠️  Failed to parse result ${i + 1}: $e');
            }
          }
        }
        
        if (candidates.isEmpty) {
          if (ApiConfig.enableGeocodingLogging) {
            print('❌ No valid candidates found');
          }
          throw GeocodingException('No valid results could be parsed for "$query"');
        }
        
        // Step 5: Select best result using intelligent algorithm
        final selectedCandidate = _selectBestCandidate(candidates, userCoords);
        
        if (selectedCandidate == null) {
          if (ApiConfig.enableGeocodingLogging) {
            print('❌ No suitable result found within ${_maxDistanceKm}km');
          }
          return _showDistanceError(query, candidates);
        }
        
        if (ApiConfig.enableGeocodingLogging) {
          print('✅ Selected: ${selectedCandidate.shortName}');
          print('   📏 Distance: ${selectedCandidate.distanceFromUser?.toStringAsFixed(1) ?? 'Unknown'} km');
          print('   🎯 Reason: ${selectedCandidate.selectionReason}');
        }
        
        return GeocodingResult(
          displayName: selectedCandidate.displayName,
          latitude: selectedCandidate.latitude,
          longitude: selectedCandidate.longitude,
          address: selectedCandidate.address,
          distanceFromUser: selectedCandidate.distanceFromUser,
          selectionReason: selectedCandidate.selectionReason,
          alternativeCount: candidates.length - 1,
        );
        
      } else {
        if (ApiConfig.enableGeocodingLogging) {
          print('❌ Nominatim HTTP Error: ${response.statusCode} - ${response.body}');
        }
        throw GeocodingException('Geocoding service returned error ${response.statusCode}');
      }
    } on TimeoutException {
      if (ApiConfig.enableGeocodingLogging) {
        print('❌ Geocoding request timed out after ${ApiConfig.geocodingTimeoutSeconds} seconds');
      }
      throw GeocodingException('Geocoding request timed out. Please check your internet connection.');
    } on FormatException catch (e) {
      if (ApiConfig.enableGeocodingLogging) {
        print('❌ Invalid response format: $e');
      }
      throw GeocodingException('Invalid response from geocoding service');
    } catch (e) {
      if (ApiConfig.enableGeocodingLogging) {
        print('❌ Geocoding Exception: $e');
      }
      if (e is GeocodingException) {
        rethrow;
      }
      throw GeocodingException('Geocoding failed: ${e.toString()}');
    }
  }
  
  /// Intelligent candidate selection algorithm
  GeocodingCandidate? _selectBestCandidate(
    List<GeocodingCandidate> candidates,
    LatLng? userCoords,
  ) {
    if (candidates.isEmpty) return null;
    
    // If no GPS location, use the most important result
    if (userCoords == null) {
      final best = candidates.reduce((a, b) => 
        a.importance > b.importance ? a : b
      );
      best.selectionReason = 'Highest importance (no GPS)';
      return best;
    }
    
    // Filter candidates by distance
    final nearbyResults = candidates.where((c) => 
      c.distanceFromUser != null && c.distanceFromUser! <= _maxDistanceKm
    ).toList();
    
    if (nearbyResults.isEmpty) {
      print('⚠️  All results are farther than ${_maxDistanceKm}km');
      return null;
    }
    
    // Sort by distance (closest first)
    nearbyResults.sort((a, b) => 
      (a.distanceFromUser ?? double.infinity).compareTo(
        b.distanceFromUser ?? double.infinity
      )
    );
    
    final closest = nearbyResults.first;
    
    // If closest result is very close (< 5km), select it immediately
    if (closest.distanceFromUser! < 5.0) {
      closest.selectionReason = 'Closest result (< 5km)';
      return closest;
    }
    
    // For medium distances, consider both distance and importance
    if (nearbyResults.length > 1) {
      final secondClosest = nearbyResults[1];
      
      // If second result is much more important and not much farther
      if (secondClosest.importance > closest.importance * 1.5 &&
          secondClosest.distanceFromUser! < closest.distanceFromUser! * 1.3) {
        secondClosest.selectionReason = 'Better importance vs distance balance';
        return secondClosest;
      }
    }
    
    closest.selectionReason = 'Closest result within ${_maxDistanceKm}km';
    return closest;
  }
  
  /// Show error when all results are too far
  GeocodingResult? _showDistanceError(String query, List<GeocodingCandidate> candidates) {
    if (candidates.isEmpty) return null;
    
    final closest = candidates.reduce((a, b) => 
      (a.distanceFromUser ?? double.infinity).compareTo(
        b.distanceFromUser ?? double.infinity
      ) < 0 ? a : b
    );
    
    print('⚠️  Closest result "${closest.shortName}" is ${closest.distanceFromUser?.toStringAsFixed(1)}km away');
    print('💡 Suggestion: Try refining your search with more specific terms');
    
    // Return the closest result but mark it as potentially incorrect
    return GeocodingResult(
      displayName: closest.displayName,
      latitude: closest.latitude,
      longitude: closest.longitude,
      address: closest.address,
      distanceFromUser: closest.distanceFromUser,
      selectionReason: 'WARNING: Result may be too far (${closest.distanceFromUser?.toStringAsFixed(1)}km)',
      alternativeCount: candidates.length - 1,
      isDistanceWarning: true,
    );
  }
  
  /// Calculate distance between two points using Haversine formula
  double _calculateDistance(LatLng point1, LatLng point2) {
    return _locationService.calculateDistance(
      point1.latitude,
      point1.longitude,
      point2.latitude,
      point2.longitude,
    );
  }

  /// Parse address components from Nominatim response
  Map<String, String> _parseAddress(Map<String, dynamic>? address) {
    if (address == null) return {};

    return {
      'city': address['city'] ?? 
              address['town'] ?? 
              address['village'] ?? 
              address['hamlet'] ?? '',
      'state': address['state'] ?? '',
      'country': address['country'] ?? '',
      'postcode': address['postcode'] ?? '',
      'district': address['state_district'] ?? address['county'] ?? '',
      'suburb': address['suburb'] ?? address['neighbourhood'] ?? '',
    };
  }

  /// Reverse geocoding with enhanced error handling
  Future<String?> reverseGeocode(double latitude, double longitude) async {
    try {
      if (ApiConfig.enableGeocodingLogging) {
        print('\n🔄 Reverse Geocoding: $latitude, $longitude');
      }
      
      final url = Uri.parse(
        '$_baseUrl/reverse?'
        'lat=$latitude&'
        'lon=$longitude&'
        'format=json&'
        'addressdetails=1&'
        'zoom=18'
      );

      final response = await http.get(
        url,
        headers: {
          'User-Agent': 'WAYZE-App/1.0 (Reverse Geocoding)',
        },
      ).timeout(Duration(seconds: ApiConfig.geocodingTimeoutSeconds));

      if (response.statusCode == 200) {
        final result = json.decode(response.body);
        final displayName = result['display_name'] ?? 'Unknown Location';
        
        if (ApiConfig.enableGeocodingLogging) {
          print('✅ Reverse geocoding successful: $displayName');
        }
        return displayName;
      } else {
        if (ApiConfig.enableGeocodingLogging) {
          print('❌ Reverse geocoding HTTP error: ${response.statusCode}');
        }
        throw GeocodingException('Reverse geocoding service returned error ${response.statusCode}');
      }
    } on TimeoutException {
      if (ApiConfig.enableGeocodingLogging) {
        print('❌ Reverse geocoding request timed out');
      }
      throw GeocodingException('Reverse geocoding request timed out');
    } on FormatException {
      if (ApiConfig.enableGeocodingLogging) {
        print('❌ Invalid reverse geocoding response format');
      }
      throw GeocodingException('Invalid response from reverse geocoding service');
    } catch (e) {
      if (ApiConfig.enableGeocodingLogging) {
        print('❌ Reverse geocoding exception: $e');
      }
      if (e is GeocodingException) {
        rethrow;
      }
      throw GeocodingException('Reverse geocoding failed: ${e.toString()}');
    }
  }
  
  /// Get multiple suggestions for smart location selection
  Future<List<GeocodingResult>> getLocationSuggestions(String query) async {
    if (query.trim().isEmpty) return [];
    
    try {
      // Get user location for distance calculation
      final userLocation = await _locationService.getCurrentLocation();
      LatLng? userCoords;
      
      if (userLocation?.latitude != null && userLocation?.longitude != null) {
        userCoords = LatLng(userLocation!.latitude!, userLocation.longitude!);
      }
      
      final url = Uri.parse(
        '$_baseUrl/search?'
        'q=${Uri.encodeComponent(query)}&'
        'format=json&'
        'limit=10&'
        'countrycodes=$_countryCode&'
        'addressdetails=1'
      );

      final response = await http.get(
        url,
        headers: {
          'User-Agent': 'WAYZE-App/1.0 (Location Suggestions)',
        },
      ).timeout(Duration(seconds: ApiConfig.geocodingTimeoutSeconds));

      if (response.statusCode == 200) {
        final List<dynamic> results = json.decode(response.body);
        final suggestions = <GeocodingResult>[];
        
        for (final result in results) {
          try {
            final suggestion = GeocodingResult(
              displayName: result['display_name'] ?? query,
              latitude: double.parse(result['lat']),
              longitude: double.parse(result['lon']),
              address: _parseAddress(result['address']),
            );
            
            // Calculate distance from user if GPS available
            if (userCoords != null) {
              suggestion.distanceFromUser = _calculateDistance(
                userCoords,
                suggestion.coordinates,
              );
              
              // Mark as distance warning if > 100km
              if (suggestion.distanceFromUser! > 100.0) {
                suggestion.isDistanceWarning = true;
              }
            }
            
            suggestions.add(suggestion);
          } catch (e) {
            if (ApiConfig.enableGeocodingLogging) {
              print('⚠️  Failed to parse suggestion: $e');
            }
          }
        }
        
        // Sort by distance (closest first) if GPS available
        if (userCoords != null) {
          suggestions.sort((a, b) {
            final distA = a.distanceFromUser ?? double.infinity;
            final distB = b.distanceFromUser ?? double.infinity;
            return distA.compareTo(distB);
          });
        }
        
        return suggestions.take(3).toList(); // Return top 3 suggestions
      } else {
        throw GeocodingException('Location suggestions service returned error ${response.statusCode}');
      }
    } on TimeoutException {
      throw GeocodingException('Location suggestions request timed out');
    } on FormatException {
      throw GeocodingException('Invalid response from suggestions service');
    } catch (e) {
      if (e is GeocodingException) {
        rethrow;
      }
      throw GeocodingException('Location suggestions failed: ${e.toString()}');
    }
  }

  /// Get multiple suggestions for ambiguous queries (legacy method)
  Future<List<GeocodingResult>> getMultipleSuggestions(String query) async {
    return getLocationSuggestions(query);
  }
}

/// Internal candidate class for result analysis
class GeocodingCandidate {
  final String displayName;
  final double latitude;
  final double longitude;
  final Map<String, String> address;
  final double importance;
  final int placeRank;
  double? distanceFromUser;
  String selectionReason = '';

  GeocodingCandidate({
    required this.displayName,
    required this.latitude,
    required this.longitude,
    required this.address,
    required this.importance,
    required this.placeRank,
  });

  LatLng get coordinates => LatLng(latitude, longitude);

  String get shortName {
    final city = address['city'];
    final state = address['state'];
    if (city != null && city.isNotEmpty) {
      return state != null && state.isNotEmpty ? '$city, $state' : city;
    }
    return displayName.split(',').first.trim();
  }
}

/// Enhanced result from geocoding search
class GeocodingResult {
  final String displayName;
  final double latitude;
  final double longitude;
  final Map<String, String> address;
  double? distanceFromUser;
  final String? selectionReason;
  final int? alternativeCount;
  bool isDistanceWarning;

  GeocodingResult({
    required this.displayName,
    required this.latitude,
    required this.longitude,
    required this.address,
    this.distanceFromUser,
    this.selectionReason,
    this.alternativeCount,
    this.isDistanceWarning = false,
  });

  LatLng get coordinates => LatLng(latitude, longitude);

  String get shortName {
    final city = address['city'];
    final state = address['state'];
    if (city != null && city.isNotEmpty) {
      return state != null && state.isNotEmpty ? '$city, $state' : city;
    }
    return displayName.split(',').first.trim();
  }
  
  /// Get formatted distance string
  String get distanceString {
    if (distanceFromUser == null) return '';
    if (distanceFromUser! < 1.0) {
      return '${(distanceFromUser! * 1000).toInt()}m away';
    }
    return '${distanceFromUser!.toStringAsFixed(1)}km away';
  }
  
  /// Get result quality indicator
  String get qualityIndicator {
    if (isDistanceWarning) return '⚠️ Far';
    if (distanceFromUser == null) return '📍';
    if (distanceFromUser! < 5.0) return '✅ Near';
    if (distanceFromUser! < 25.0) return '📍 Moderate';
    return '⚠️ Far';
  }
}

/// Custom exception for geocoding errors
class GeocodingException implements Exception {
  final String message;
  
  GeocodingException(this.message);
  
  @override
  String toString() => 'GeocodingException: $message';
}
