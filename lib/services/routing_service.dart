import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import '../models/navigation_models.dart';

/// Real OSRM routing service
/// Uses Open Source Routing Machine for real turn-by-turn navigation
class RoutingService {
  static const String _baseUrl = 'http://router.project-osrm.org/route/v1/driving';

  /// Generate route using OSRM API
  Future<RouteResult?> getRoute(
    LatLng start,
    LatLng end, {
    String profile = 'driving',
  }) async {
    print('\n🗺️  ===== OSRM ROUTING SERVICE =====');
    print('📍 START: ${start.latitude}, ${start.longitude}');
    print('📍 END: ${end.latitude}, ${end.longitude}');
    
    try {
      final result = await _getRouteFromOSRM(start, end);
      if (result != null) {
        print('✅ OSRM API successful!');
        print('   Route points: ${result.coordinates.length}');
        print('   Navigation steps: ${result.navigationSteps.length}');
        print('   Distance: ${result.formattedDistance}');
        print('   Duration: ${result.formattedDuration}');
        return result;
      }
    } catch (e) {
      print('❌ OSRM API failed: $e');
    }
    
    print('❌ OSRM routing failed');
    return null;
  }

  /// Get route from OSRM API
  Future<RouteResult?> _getRouteFromOSRM(
    LatLng start,
    LatLng end,
  ) async {
    try {
      // Build OSRM URL: /route/v1/driving/{lon1},{lat1};{lon2},{lat2}
      final url = Uri.parse(
        '$_baseUrl/${start.longitude},${start.latitude};${end.longitude},${end.latitude}'
        '?overview=full&geometries=geojson&steps=true'
      );

      print('📤 OSRM Request URL: $url');

      final response = await http.get(url).timeout(const Duration(seconds: 15));

      print('📥 OSRM Response: ${response.statusCode}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        
        // Check if OSRM found a route
        if (data['code'] != 'Ok') {
          print('❌ OSRM Error: ${data['code']} - ${data['message'] ?? 'Unknown error'}');
          return null;
        }
        
        return _parseOSRMResponse(data);
      } else {
        print('❌ HTTP Error: ${response.statusCode} - ${response.body}');
        return null;
      }
    } catch (e) {
      print('❌ OSRM Exception: $e');
      return null;
    }
  }

  /// Parse OSRM response to RouteResult
  RouteResult _parseOSRMResponse(Map<String, dynamic> json) {
    final routes = json['routes'] as List;
    if (routes.isEmpty) {
      throw Exception('No routes found in OSRM response');
    }

    final route = routes[0];
    
    // Extract geometry coordinates
    final geometry = route['geometry'];
    List<LatLng> coordinates = [];
    
    if (geometry != null && geometry['coordinates'] != null) {
      final coords = geometry['coordinates'] as List;
      coordinates = coords
          .map((coord) => LatLng(coord[1].toDouble(), coord[0].toDouble()))
          .toList();
    }

    // Extract navigation steps from legs
    final List<NavigationStep> navigationSteps = [];
    final legs = route['legs'] as List;
    
    for (final leg in legs) {
      final steps = leg['steps'] as List;
      for (final step in steps) {
        final navStep = _parseOSRMStep(step);
        if (navStep != null) {
          navigationSteps.add(navStep);
        }
      }
    }

    // Get route summary
    final distance = (route['distance'] ?? 0).toDouble() / 1000; // Convert m to km
    final duration = (route['duration'] ?? 0).toDouble(); // Already in seconds

    print('📊 Parsed route: ${coordinates.length} points, ${navigationSteps.length} steps');
    
    return RouteResult(
      coordinates: coordinates,
      distance: distance,
      duration: duration,
      navigationSteps: navigationSteps,
    );
  }

  /// Parse individual OSRM step to NavigationStep
  NavigationStep? _parseOSRMStep(Map<String, dynamic> stepJson) {
    try {
      // Extract step data
      final maneuver = stepJson['maneuver'] as Map<String, dynamic>?;
      final distance = (stepJson['distance'] ?? 0).toDouble() / 1000; // Convert m to km
      final duration = (stepJson['duration'] ?? 0).toDouble();
      final name = stepJson['name'] ?? '';
      
      // Get instruction and type from maneuver
      String instruction = 'Continue straight';
      int instructionType = 0; // Default: continue straight
      LatLng? coordinate;
      
      if (maneuver != null) {
        // Extract coordinate
        final location = maneuver['location'] as List?;
        if (location != null && location.length >= 2) {
          coordinate = LatLng(location[1].toDouble(), location[0].toDouble());
        }
        
        // Parse maneuver type to instruction
        final type = maneuver['type'] as String? ?? '';
        final modifier = maneuver['modifier'] as String? ?? '';
        
        final parsedInstruction = _parseManeuverToInstruction(type, modifier, name);
        instruction = parsedInstruction['instruction'];
        instructionType = parsedInstruction['type'];
      }

      return NavigationStep(
        instruction: instruction,
        distance: distance,
        duration: duration,
        roadName: name,
        type: instructionType,
        coordinate: coordinate,
      );
    } catch (e) {
      print('⚠️ Failed to parse OSRM step: $e');
      return null;
    }
  }

  /// Convert OSRM maneuver type to instruction and type code
  Map<String, dynamic> _parseManeuverToInstruction(String type, String modifier, String roadName) {
    String instruction;
    int instructionType;

    switch (type) {
      case 'depart':
        instruction = roadName.isNotEmpty ? 'Start on $roadName' : 'Start journey';
        instructionType = 11; // Depart
        break;
        
      case 'arrive':
        instruction = 'Arrive at destination';
        instructionType = 10; // Destination
        break;
        
      case 'turn':
        switch (modifier) {
          case 'left':
            instruction = roadName.isNotEmpty ? 'Turn left onto $roadName' : 'Turn left';
            instructionType = 2; // Turn left
            break;
          case 'right':
            instruction = roadName.isNotEmpty ? 'Turn right onto $roadName' : 'Turn right';
            instructionType = 1; // Turn right
            break;
          case 'sharp left':
            instruction = roadName.isNotEmpty ? 'Sharp left onto $roadName' : 'Sharp left turn';
            instructionType = 6; // Sharp left
            break;
          case 'sharp right':
            instruction = roadName.isNotEmpty ? 'Sharp right onto $roadName' : 'Sharp right turn';
            instructionType = 5; // Sharp right
            break;
          case 'slight left':
            instruction = roadName.isNotEmpty ? 'Slight left onto $roadName' : 'Slight left';
            instructionType = 4; // Slight left
            break;
          case 'slight right':
            instruction = roadName.isNotEmpty ? 'Slight right onto $roadName' : 'Slight right';
            instructionType = 3; // Slight right
            break;
          default:
            instruction = roadName.isNotEmpty ? 'Turn onto $roadName' : 'Turn';
            instructionType = 0; // Continue straight (fallback)
        }
        break;
        
      case 'merge':
        instruction = roadName.isNotEmpty ? 'Merge onto $roadName' : 'Merge';
        instructionType = 0; // Continue straight
        break;
        
      case 'on ramp':
        instruction = roadName.isNotEmpty ? 'Take ramp onto $roadName' : 'Take ramp';
        instructionType = 3; // Slight right
        break;
        
      case 'off ramp':
        instruction = roadName.isNotEmpty ? 'Take exit onto $roadName' : 'Take exit';
        instructionType = 3; // Slight right
        break;
        
      case 'fork':
        switch (modifier) {
          case 'left':
            instruction = roadName.isNotEmpty ? 'Keep left onto $roadName' : 'Keep left';
            instructionType = 4; // Slight left
            break;
          case 'right':
            instruction = roadName.isNotEmpty ? 'Keep right onto $roadName' : 'Keep right';
            instructionType = 3; // Slight right
            break;
          default:
            instruction = roadName.isNotEmpty ? 'Continue on $roadName' : 'Continue straight';
            instructionType = 0; // Continue straight
        }
        break;
        
      case 'continue':
      case 'new name':
        instruction = roadName.isNotEmpty ? 'Continue on $roadName' : 'Continue straight';
        instructionType = 0; // Continue straight
        break;
        
      case 'roundabout':
        instruction = roadName.isNotEmpty ? 'Enter roundabout and exit onto $roadName' : 'Enter roundabout';
        instructionType = 1; // Turn right (roundabout)
        break;
        
      default:
        instruction = roadName.isNotEmpty ? 'Continue on $roadName' : 'Continue straight';
        instructionType = 0; // Continue straight
    }

    return {
      'instruction': instruction,
      'type': instructionType,
    };
  }
}
