import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:location/location.dart';
import 'package:flutter_tts/flutter_tts.dart';
import '../services/routing_service.dart';
import '../services/traffic_intelligence.dart';
import '../services/hybrid_traffic_service.dart';
import '../services/intelligent_rerouting_service.dart';
import '../services/history_service.dart';
import '../models/route_history.dart';
import '../models/navigation_models.dart';
import '../models/traffic_models.dart';
import '../widgets/rerouting_widgets.dart';

class MapScreen extends StatefulWidget {
  final LatLng sourceCoords;
  final LatLng destCoords;
  final String sourceName;
  final String destName;

  const MapScreen({
    super.key,
    required this.sourceCoords,
    required this.destCoords,
    required this.sourceName,
    required this.destName,
  });

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  final RoutingService _routingService = RoutingService();
  final HybridTrafficService _hybridTrafficService = HybridTrafficService();
  final IntelligentReroutingService _reroutingService = IntelligentReroutingService();
  final MapController _mapController = MapController();
  
  RouteResult? _routeResult;
  bool _isLoading = true;
  String? _error;
  bool _showTrafficLegend = false; // Hidden by default
  List<TrafficSegment> _trafficSegments = [];
  List<EnhancedTrafficSegment> _enhancedTrafficSegments = [];
  List<RouteSegment> _routeSegments = []; // AI-powered route segments
  bool _showNavigationPanel = false;
  int? _highlightedSegmentIndex; // Track highlighted segment for interaction
  List<List<LatLng>> _navigationSegments = []; // Route split by navigation steps
  
  // 🎯 NAVIGATION MODE LOGIC
  bool _isPreviewMode = false; // Preview mode vs Live navigation mode
  
  // Intelligent Rerouting State
  ReroutingAnalysis? _currentReroutingAnalysis;
  bool _showTrafficAlert = false;
  bool _showReroutingProgress = false;
  bool _showReroutingAnimation = false;
  Timer? _reroutingAnalysisTimer;
  
  // GPS-based navigation - REAL location tracking with intelligent behavior
  bool _isNavigating = false;
  Location _location = Location();
  StreamSubscription<LocationData>? _locationSubscription;
  
  // Single Source of Truth for car position - GPS driven
  LatLng? _carPosition; // Updated by GPS stream
  LatLng? _previousCarPosition; // For bearing calculation and smooth movement
  List<LatLng> _routePoints = []; // Route coordinates for snapping
  double _currentBearing = 0.0;
  int _currentStepIndex = 0;
  
  // Intelligent navigation features
  bool _isOffRoute = false;
  bool _isRecalculating = false;
  DateTime? _lastRecalculationTime;
  Timer? _smoothMovementTimer;
  
  // 🔊 VOICE NAVIGATION
  FlutterTts _flutterTts = FlutterTts();
  bool _voiceEnabled = true;
  String? _lastSpokenInstruction;
  
  // 📊 TRIP ANALYTICS
  DateTime? _tripStartTime;
  double _totalDistanceTraveled = 0.0;
  double _currentSpeed = 0.0; // km/h
  int _offRouteCount = 0;
  int _recalculationCount = 0;
  List<LatLng> _travelPath = []; // Track actual path taken
  
  // 📷 SMART CAMERA ZOOM
  double _currentZoom = 15.0;
  Timer? _zoomUpdateTimer;
  
  // GPS settings
  static const double _snapThreshold = 50.0; // meters - snap to route within this distance
  static const double _offRouteThreshold = 50.0; // meters - trigger recalculation
  static const double _arrivalThreshold = 30.0; // meters - trip completion threshold
  static const Duration _recalculationCooldown = Duration(seconds: 10); // Prevent spam recalculation
  static const Duration _smoothMovementDuration = Duration(milliseconds: 400); // Smooth animation
  static const double _voiceDistanceThreshold = 100.0; // meters - speak instruction distance
  
  // Camera follow toggle
  bool _isFollowing = true;

  @override
  void initState() {
    super.initState();
    
    // 🎯 DETERMINE NAVIGATION MODE
    // Preview Mode: Custom source → destination (e.g., "Agra" → "Ayodhya")
    // Live Navigation Mode: GPS → destination (e.g., "Current Location" → "Ayodhya")
    _isPreviewMode = widget.sourceName != 'Current Location';
    
    print('\n🎯 ===== NAVIGATION MODE DETECTION =====');
    print('📍 Source: ${widget.sourceName}');
    print('📍 Destination: ${widget.destName}');
    print('🎯 Mode: ${_isPreviewMode ? "PREVIEW MODE" : "LIVE NAVIGATION MODE"}');
    
    if (_isPreviewMode) {
      print('📋 Preview Mode Features:');
      print('   ✅ Show full route visualization');
      print('   ✅ Display source and destination markers');
      print('   ✅ Fit camera to route bounds');
      print('   ❌ No GPS tracking');
      print('   ❌ No off-route detection');
      print('   ❌ No voice navigation');
    } else {
      print('🚗 Live Navigation Features:');
      print('   ✅ GPS-based navigation');
      print('   ✅ Off-route detection and rerouting');
      print('   ✅ Voice navigation');
      print('   ✅ Real-time position tracking');
    }
    print('=====================================\n');
    
    _loadRoute();
    _initializeTTS();
  }

  /// Initialize Text-to-Speech for voice navigation
  void _initializeTTS() async {
    await _flutterTts.setLanguage("en-US");
    await _flutterTts.setSpeechRate(0.8);
    await _flutterTts.setVolume(1.0);
    await _flutterTts.setPitch(1.0);
    
    print('🔊 Voice navigation initialized');
  }

  @override
  void dispose() {
    // Cancel GPS location subscription and timers
    _locationSubscription?.cancel();
    _smoothMovementTimer?.cancel();
    _zoomUpdateTimer?.cancel();
    _reroutingAnalysisTimer?.cancel();
    _flutterTts.stop();
    _reroutingService.resetReroutingState();
    super.dispose();
  }

  Future<void> _loadRoute() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final route = await _routingService.getRoute(
        widget.sourceCoords,
        widget.destCoords,
      );

      if (route != null && mounted) {
        // Analyze traffic using hybrid system (HERE + AI fallback)
        print('\n🔄 Starting hybrid traffic analysis...');
        final enhancedTrafficSegments = await _hybridTrafficService.analyzeRouteTraffic(
          route.coordinates,
        );
        
        // Fallback to legacy AI system if hybrid fails
        List<TrafficSegment> legacyTrafficSegments = [];
        if (enhancedTrafficSegments.isEmpty) {
          print('⚠️  Hybrid traffic failed, using legacy AI system');
          legacyTrafficSegments = TrafficIntelligence.analyzeRouteTraffic(
            route.coordinates,
          );
        }
        
        // Generate AI-powered route segments for detailed traffic visualization
        print('\n🤖 Generating AI-powered route segments...');
        print('🔍 Route coordinates: ${route.coordinates.length} points');
        if (route.coordinates.length >= 2) {
          print('   First point: ${route.coordinates.first.latitude.toStringAsFixed(6)}, ${route.coordinates.first.longitude.toStringAsFixed(6)}');
          print('   Last point: ${route.coordinates.last.latitude.toStringAsFixed(6)}, ${route.coordinates.last.longitude.toStringAsFixed(6)}');
        }
        
        final routeSegments = _routingService.generateRouteSegments(route);
        final segmentsWithAITraffic = _routingService.applyHybridTrafficToSegments(
          routeSegments,
          enhancedTrafficSegments,
        );
        
        print('🔍 Generated segments: ${segmentsWithAITraffic.length}');
        if (segmentsWithAITraffic.isNotEmpty) {
          final firstSegment = segmentsWithAITraffic.first;
          print('   First segment points: ${firstSegment.points.length}');
          if (firstSegment.points.length == 2) {
            print('⚠️  WARNING: First segment has only 2 points (straight line detected!)');
          }
        }
        
        setState(() {
          _routeResult = route;
          _enhancedTrafficSegments = enhancedTrafficSegments;
          _trafficSegments = legacyTrafficSegments;
          _routeSegments = segmentsWithAITraffic;
          _isLoading = false;
        });
        
        // ✅ FIX 5: Initialize route points and car position when route is generated
        _onRouteGenerated(route.coordinates);
        
        // Align navigation steps with route coordinates
        _alignStepsWithRoute();
        
        // Split route into navigation segments
        _splitRouteIntoSegments();
        
        // Fit bounds to show entire route
        _fitRouteBounds();
      } else {
        setState(() {
          _error = 'Could not generate route';
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Error: ${e.toString()}';
          _isLoading = false;
        });
      }
    }
  }

  void _fitRouteBounds() {
    if (_routeResult == null) return;

    // 🎯 CAMERA BEHAVIOR BASED ON NAVIGATION MODE
    if (_isPreviewMode) {
      // Preview Mode: Show full route bounds
      print('📷 Preview Mode: Fitting camera to full route bounds');
      final bounds = LatLngBounds.fromPoints([
        widget.sourceCoords,
        widget.destCoords,
        ..._routeResult!.coordinates,
      ]);

      _mapController.fitCamera(
        CameraFit.bounds(
          bounds: bounds,
          padding: const EdgeInsets.all(50),
        ),
      );
    } else {
      // Live Navigation Mode: Center on current GPS position (will be set later)
      print('📷 Live Navigation Mode: Camera will follow GPS position');
      // Initial camera position - will be updated when GPS position is available
      _mapController.move(widget.sourceCoords, 15);
    }
  }

  /// Initialize route points and get initial position based on navigation mode
  void _onRouteGenerated(List<LatLng> points) async {
    setState(() {
      _routePoints = points;
      _currentStepIndex = 0;
    });
    
    // 🎯 DIFFERENT STARTING POINT LOGIC BASED ON MODE
    if (_isPreviewMode) {
      // Preview Mode: Use custom source coordinates (no GPS needed)
      print('📍 Preview Mode: Using custom source coordinates');
      setState(() {
        _carPosition = null; // No car position in preview mode
      });
    } else {
      // Live Navigation Mode: Get GPS position
      print('📍 Live Navigation Mode: Getting GPS position');
      try {
        final locationData = await _location.getLocation();
        final gpsPosition = LatLng(locationData.latitude!, locationData.longitude!);
        
        // Snap initial position to route or use GPS directly
        final snappedPosition = _snapToRoute(gpsPosition, _routePoints);
        
        setState(() {
          _carPosition = snappedPosition;
        });
        
        // Center map on current GPS position
        _mapController.move(_carPosition!, 15);
        print('🗺️ Route generated: ${points.length} points, GPS position: $_carPosition');
      } catch (e) {
        print('❌ Failed to get initial GPS position: $e');
        // Fallback to route start
        setState(() {
          _carPosition = points.first;
        });
        _mapController.move(_carPosition!, 15);
      }
    }
  }

  /// Align navigation steps with route coordinates - PART 2 FIX
  void _alignStepsWithRoute() {
    if (_routeResult == null || _routeResult!.navigationSteps.isEmpty) return;

    final steps = _routeResult!.navigationSteps;
    final routeCoordinates = _routeResult!.coordinates;

    // Assign coordinates FROM route to ensure steps lie ON the route
    for (int i = 0; i < steps.length; i++) {
      int index = (i * routeCoordinates.length / steps.length).floor();
      // Ensure index is within bounds
      if (index >= routeCoordinates.length) {
        index = routeCoordinates.length - 1;
      }
      
      // Create new step with aligned coordinate
      final originalStep = steps[i];
      steps[i] = NavigationStep(
        instruction: originalStep.instruction,
        distance: originalStep.distance,
        duration: originalStep.duration,
        roadName: originalStep.roadName,
        type: originalStep.type,
        coordinate: routeCoordinates[index], // Assign coordinate FROM route
      );
    }

    print('🗺️  Aligned ${steps.length} navigation steps with route coordinates');
  }

  /// Split route polyline into segments based on navigation steps
  void _splitRouteIntoSegments() {
    if (_routeResult == null || _routeResult!.navigationSteps.isEmpty) {
      _navigationSegments = [];
      return;
    }

    final segments = <List<LatLng>>[];
    final allCoords = _routeResult!.coordinates;
    final steps = _routeResult!.navigationSteps;

    // Find closest route coordinate for each step coordinate
    List<int> stepIndices = [];
    for (final step in steps) {
      if (step.coordinate != null) {
        int closestIndex = _findClosestCoordinateIndex(step.coordinate!, allCoords);
        stepIndices.add(closestIndex);
      }
    }

    // Create segments between step indices
    for (int i = 0; i < stepIndices.length - 1; i++) {
      final startIdx = stepIndices[i];
      final endIdx = stepIndices[i + 1];
      
      if (startIdx < endIdx && endIdx <= allCoords.length) {
        segments.add(allCoords.sublist(startIdx, endIdx + 1));
      }
    }

    setState(() {
      _navigationSegments = segments;
    });

    print('🗺️  Split route into ${segments.length} navigation segments');
  }

  /// Find the closest coordinate index in the route
  int _findClosestCoordinateIndex(LatLng target, List<LatLng> coordinates) {
    double minDistance = double.infinity;
    int closestIndex = 0;

    for (int i = 0; i < coordinates.length; i++) {
      final distance = _calculateDistance(target, coordinates[i]);
      if (distance < minDistance) {
        minDistance = distance;
        closestIndex = i;
      }
    }

    return closestIndex;
  }

  /// Calculate distance between two points (simple approximation)
  double _calculateDistance(LatLng p1, LatLng p2) {
    final latDiff = p1.latitude - p2.latitude;
    final lngDiff = p1.longitude - p2.longitude;
    return latDiff * latDiff + lngDiff * lngDiff; // Squared distance is sufficient for comparison
  }

  /// Calculate distance between two points in meters (Haversine formula)
  double _calculateDistanceInMeters(LatLng p1, LatLng p2) {
    const double earthRadius = 6371000; // Earth's radius in meters
    
    final lat1Rad = p1.latitude * math.pi / 180;
    final lat2Rad = p2.latitude * math.pi / 180;
    final deltaLatRad = (p2.latitude - p1.latitude) * math.pi / 180;
    final deltaLngRad = (p2.longitude - p1.longitude) * math.pi / 180;

    final a = math.sin(deltaLatRad / 2) * math.sin(deltaLatRad / 2) +
        math.cos(lat1Rad) * math.cos(lat2Rad) *
        math.sin(deltaLngRad / 2) * math.sin(deltaLngRad / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));

    return earthRadius * c;
  }

  /// Snap GPS position to nearest route point
  LatLng _snapToRoute(LatLng gpsPosition, List<LatLng> routePoints) {
    if (routePoints.isEmpty) return gpsPosition;

    double minDistance = double.infinity;
    LatLng nearestPoint = gpsPosition;

    for (final routePoint in routePoints) {
      final distance = _calculateDistanceInMeters(gpsPosition, routePoint);
      if (distance < minDistance) {
        minDistance = distance;
        nearestPoint = routePoint;
      }
    }

    // Only snap if within threshold, otherwise use GPS directly
    if (minDistance <= _snapThreshold) {
      print('📍 GPS snapped to route: ${minDistance.toStringAsFixed(1)}m away');
      return nearestPoint;
    } else {
      print('📍 GPS too far from route: ${minDistance.toStringAsFixed(1)}m, using GPS directly');
      return gpsPosition;
    }
  }

  /// Start Trip - GPS-based navigation with analytics
  void _startTrip() async {
    if (_routePoints.isEmpty) return;

    // Check location permissions
    bool serviceEnabled = await _location.serviceEnabled();
    if (!serviceEnabled) {
      serviceEnabled = await _location.requestService();
      if (!serviceEnabled) {
        _showLocationError('Location services are disabled');
        return;
      }
    }

    PermissionStatus permissionGranted = await _location.hasPermission();
    if (permissionGranted == PermissionStatus.denied) {
      permissionGranted = await _location.requestPermission();
      if (permissionGranted != PermissionStatus.granted) {
        _showLocationError('Location permission denied');
        return;
      }
    }

    // 📊 Initialize trip analytics
    _tripStartTime = DateTime.now();
    _totalDistanceTraveled = 0.0;
    _currentSpeed = 0.0;
    _offRouteCount = 0;
    _recalculationCount = 0;
    _travelPath.clear();

    setState(() {
      _isNavigating = true;
      _currentStepIndex = 0;
      _isFollowing = true;
    });

    // Configure location settings for navigation
    await _location.changeSettings(
      accuracy: LocationAccuracy.high,
      interval: 2000, // Update every 2 seconds
      distanceFilter: 5, // Update when moved 5 meters
    );

    // Start GPS location stream
    _locationSubscription = _location.onLocationChanged.listen(
      _onLocationUpdate,
      onError: (error) {
        print('❌ GPS error: $error');
        _showLocationError('GPS error: $error');
      },
    );

    // 📷 Start smart camera zoom updates
    _startSmartCameraZoom();

    // 🔊 Speak initial instruction
    if (_voiceEnabled && _routeResult != null && _routeResult!.navigationSteps.isNotEmpty) {
      final firstStep = _routeResult!.navigationSteps[0];
      _speakInstruction(firstStep.instruction);
    }

    print('🚗 Advanced GPS navigation started!');
    print('📊 Route has ${_routePoints.length} points, ${_routeResult?.navigationSteps.length ?? 0} steps');
  }

  /// Handle GPS location updates with advanced intelligent navigation
  void _onLocationUpdate(LocationData locationData) {
    if (!_isNavigating) return;
    
    if (locationData.latitude == null || locationData.longitude == null) {
      print('❌ Invalid GPS data received');
      return;
    }

    final gpsPosition = LatLng(locationData.latitude!, locationData.longitude!);
    
    // Store previous position for bearing calculation
    _previousCarPosition = _carPosition;
    
    // 📊 UPDATE TRIP ANALYTICS
    if (_carPosition != null) {
      _updateTripAnalytics(gpsPosition);
    }
    
    // 📍 1. OFF-ROUTE DETECTION (Only in Live Navigation Mode)
    final distanceToRoute = _getDistanceToNearestRoutePoint(gpsPosition);
    
    if (!_isPreviewMode && distanceToRoute > _offRouteThreshold) {
      if (!_isOffRoute) {
        print('🚨 User went off-route! Distance: ${distanceToRoute.toStringAsFixed(1)}m');
        _offRouteCount++; // Analytics
        setState(() {
          _isOffRoute = true;
        });
        
        // 📍 2. TRIGGER ROUTE RECALCULATION (Only in Live Navigation Mode)
        _triggerRouteRecalculation(gpsPosition);
      }
    } else {
      if (_isOffRoute) {
        print('✅ User back on route! Distance: ${distanceToRoute.toStringAsFixed(1)}m');
        setState(() {
          _isOffRoute = false;
        });
      }
    }
    
    // Snap GPS position to route (or use GPS directly if off-route)
    final targetPosition = _isOffRoute ? gpsPosition : _snapToRoute(gpsPosition, _routePoints);
    
    // 📍 3. CALCULATE BEARING FOR MARKER ROTATION
    if (_previousCarPosition != null) {
      _currentBearing = _calculateBearing(_previousCarPosition!, targetPosition);
    }

    // 📍 4. SMOOTH MOVEMENT ANIMATION
    _animateCarToPosition(targetPosition);

    // 🔊 5. VOICE NAVIGATION - Check if should speak instruction (Only in Live Navigation Mode)
    if (!_isPreviewMode) {
      _checkVoiceInstruction();
    }

    // 🚦 6. INTELLIGENT REROUTING - Analyze traffic ahead (Only in Live Navigation Mode)
    if (!_isPreviewMode) {
      _analyzeTrafficForRerouting();
    }

    // Update step progress based on GPS position
    _checkStepReached();

    // Check if arrived at destination
    _checkArrival();

    // Debug logs
    print('📍 GPS Update: ${gpsPosition.latitude.toStringAsFixed(6)}, ${gpsPosition.longitude.toStringAsFixed(6)}');
    print('📏 Distance to route: ${distanceToRoute.toStringAsFixed(1)}m');
    print('🧭 Bearing: ${_currentBearing.toStringAsFixed(1)}°');
    print('🚨 Off-route: $_isOffRoute');
    print('⚡ Speed: ${_currentSpeed.toStringAsFixed(1)} km/h');
    print('📊 Distance traveled: ${_totalDistanceTraveled.toStringAsFixed(2)} km');
    print('🧭 Step Index: $_currentStepIndex / ${_routeResult?.navigationSteps.length ?? 0}');
  }

  /// Get distance from GPS position to nearest route point
  double _getDistanceToNearestRoutePoint(LatLng gpsPosition) {
    if (_routePoints.isEmpty) return 0.0;

    double minDistance = double.infinity;
    for (final routePoint in _routePoints) {
      final distance = _calculateDistanceInMeters(gpsPosition, routePoint);
      if (distance < minDistance) {
        minDistance = distance;
      }
    }
    return minDistance;
  }

  /// Trigger route recalculation when off-route with analytics
  void _triggerRouteRecalculation(LatLng currentPosition) async {
    // Prevent spam recalculation
    if (_isRecalculating) return;
    
    final now = DateTime.now();
    if (_lastRecalculationTime != null && 
        now.difference(_lastRecalculationTime!) < _recalculationCooldown) {
      print('⏳ Recalculation on cooldown, skipping...');
      return;
    }

    setState(() {
      _isRecalculating = true;
    });
    
    _lastRecalculationTime = now;
    _recalculationCount++; // Analytics
    
    print('🔄 Recalculating route from current position... (Attempt #$_recalculationCount)');
    
    try {
      // Call OSRM API with current GPS location as new source
      final newRoute = await _routingService.getRoute(
        currentPosition, // Use current GPS as new start
        widget.destCoords, // Same destination
      );

      if (newRoute != null && mounted) {
        print('✅ Route recalculated successfully!');
        print('   New route: ${newRoute.coordinates.length} points, ${newRoute.navigationSteps.length} steps');
        
        setState(() {
          _routeResult = newRoute;
          _routePoints = newRoute.coordinates;
          _currentStepIndex = 0; // Reset step index
          _isRecalculating = false;
        });
        
        // Update traffic analysis for new route
        final trafficSegments = TrafficIntelligence.analyzeRouteTraffic(newRoute.coordinates);
        setState(() {
          _trafficSegments = trafficSegments;
        });
        
        // Update navigation segments
        _alignStepsWithRoute();
        _splitRouteIntoSegments();
        
        // 🔊 Speak new route instruction
        if (_voiceEnabled && newRoute.navigationSteps.isNotEmpty) {
          _speakInstruction('Route recalculated. ${newRoute.navigationSteps[0].instruction}');
        }
        
        // Show recalculation notification
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Row(
              children: [
                Icon(Icons.route, color: Colors.white),
                SizedBox(width: 12),
                Text('Route recalculated', style: TextStyle(fontWeight: FontWeight.bold)),
              ],
            ),
            backgroundColor: Colors.blue,
            duration: Duration(seconds: 2),
            behavior: SnackBarBehavior.floating,
          ),
        );
      } else {
        print('❌ Route recalculation failed');
        setState(() {
          _isRecalculating = false;
        });
      }
    } catch (e) {
      print('❌ Route recalculation error: $e');
      setState(() {
        _isRecalculating = false;
      });
    }
  }

  /// Animate car marker to new position smoothly
  void _animateCarToPosition(LatLng targetPosition) {
    if (_carPosition == null) {
      // First position - no animation needed
      setState(() {
        _carPosition = targetPosition;
      });
      _followCarWithCamera();
      return;
    }

    // Cancel any existing animation
    _smoothMovementTimer?.cancel();

    final startPosition = _carPosition!;
    final startTime = DateTime.now();
    
    _smoothMovementTimer = Timer.periodic(const Duration(milliseconds: 16), (timer) {
      final elapsed = DateTime.now().difference(startTime);
      final progress = (elapsed.inMilliseconds / _smoothMovementDuration.inMilliseconds).clamp(0.0, 1.0);
      
      if (progress >= 1.0) {
        // Animation complete
        timer.cancel();
        setState(() {
          _carPosition = targetPosition;
        });
        _followCarWithCamera();
      } else {
        // Interpolate position
        final lat = startPosition.latitude + (targetPosition.latitude - startPosition.latitude) * progress;
        final lng = startPosition.longitude + (targetPosition.longitude - startPosition.longitude) * progress;
        
        setState(() {
          _carPosition = LatLng(lat, lng);
        });
        _followCarWithCamera();
      }
    });
  }

  /// 🔊 VOICE NAVIGATION - Speak navigation instruction
  void _speakInstruction(String instruction) async {
    if (!_voiceEnabled || instruction == _lastSpokenInstruction) return;
    
    _lastSpokenInstruction = instruction;
    
    try {
      await _flutterTts.speak(instruction);
      print('🔊 Speaking: $instruction');
    } catch (e) {
      print('❌ TTS Error: $e');
    }
  }

  /// 🔊 Check if should speak upcoming instruction
  void _checkVoiceInstruction() {
    if (!_voiceEnabled || _routeResult == null || _carPosition == null) return;
    
    final steps = _routeResult!.navigationSteps;
    if (_currentStepIndex >= steps.length - 1) return;
    
    final nextStep = steps[_currentStepIndex + 1];
    if (nextStep.coordinate != null) {
      final distanceToNextStep = _calculateDistanceInMeters(_carPosition!, nextStep.coordinate!);
      
      if (distanceToNextStep <= _voiceDistanceThreshold) {
        final distanceText = distanceToNextStep > 50 
            ? 'In ${distanceToNextStep.round()} meters'
            : 'Now';
        
        _speakInstruction('$distanceText, ${nextStep.instruction}');
      }
    }
  }

  /// 📷 SMART CAMERA ZOOM - Start zoom updates based on speed
  void _startSmartCameraZoom() {
    _zoomUpdateTimer = Timer.periodic(const Duration(seconds: 3), (timer) {
      if (!_isNavigating) {
        timer.cancel();
        return;
      }
      
      _updateCameraZoomBasedOnSpeed();
    });
  }

  /// 📷 Update camera zoom based on current speed
  void _updateCameraZoomBasedOnSpeed() {
    double targetZoom;
    
    if (_currentSpeed < 20) {
      // Slow speed - zoom in for detail
      targetZoom = 17.5;
    } else if (_currentSpeed < 60) {
      // Medium speed - balanced view
      targetZoom = 15.5;
    } else {
      // High speed - zoom out for overview
      targetZoom = 13.5;
    }
    
    // Smooth zoom transition
    if ((_currentZoom - targetZoom).abs() > 0.5) {
      _currentZoom = targetZoom;
      if (_isFollowing && _carPosition != null) {
        _mapController.move(_carPosition!, _currentZoom);
      }
      print('📷 Camera zoom adjusted to ${_currentZoom.toStringAsFixed(1)} (speed: ${_currentSpeed.toStringAsFixed(1)} km/h)');
    }
  }

  /// 📊 Calculate current speed from GPS data
  void _calculateSpeed(LatLng newPosition) {
    if (_previousCarPosition == null || _tripStartTime == null) {
      _currentSpeed = 0.0;
      return;
    }
    
    final distance = _calculateDistanceInMeters(_previousCarPosition!, newPosition);
    final timeDiff = DateTime.now().difference(_tripStartTime!).inSeconds;
    
    if (timeDiff > 0) {
      // Convert m/s to km/h
      _currentSpeed = (distance / 2) * 3.6; // Assuming 2-second GPS updates
      _currentSpeed = _currentSpeed.clamp(0.0, 200.0); // Reasonable speed limits
    }
  }

  /// 📊 Update trip analytics
  void _updateTripAnalytics(LatLng newPosition) {
    if (_previousCarPosition != null) {
      final distance = _calculateDistanceInMeters(_previousCarPosition!, newPosition);
      _totalDistanceTraveled += distance / 1000; // Convert to km
    }
    
    // Add to travel path
    _travelPath.add(newPosition);
    
    // Calculate speed
    _calculateSpeed(newPosition);
  }

  /// Show location error dialog
  void _showLocationError(String message) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.location_off, color: Colors.red),
            SizedBox(width: 12),
            Text('Location Error'),
          ],
        ),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  /// Stop Trip - Cancel GPS tracking and cleanup intelligent navigation
  void _stopTrip() {
    print("🛑 Trip manually stopped");
    
    _stopGPSTracking();
    _saveToHistory();
    
    setState(() {
      _isNavigating = false;
      _carPosition = null;
      _previousCarPosition = null;
      _currentBearing = 0.0;
      _currentStepIndex = 0;
      _isFollowing = true;
      // Cleanup intelligent navigation state
      _isOffRoute = false;
      _isRecalculating = false;
      _lastRecalculationTime = null;
    });

    // Cancel smooth movement timer
    _smoothMovementTimer?.cancel();

    // Show trip stopped snackbar
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Row(
          children: [
            Icon(Icons.stop, color: Colors.white),
            SizedBox(width: 12),
            Text('Trip Stopped', style: TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
        backgroundColor: Colors.orange,
        duration: Duration(seconds: 3),
        behavior: SnackBarBehavior.floating,
      ),
    );

    print('🛑 GPS tracking and intelligent navigation stopped');
  }

  /// Save completed trip to history with analytics
  void _saveToHistory() {
    if (_routeResult == null) return;

    // Calculate trip analytics
    final actualDuration = _tripStartTime != null 
        ? DateTime.now().difference(_tripStartTime!).inSeconds.toDouble()
        : _routeResult!.duration;
    
    final averageSpeed = actualDuration > 0 
        ? (_totalDistanceTraveled / (actualDuration / 3600))
        : 0.0;

    final history = RouteHistory(
      source: widget.sourceName,
      destination: widget.destName,
      distance: _routeResult!.distance,
      duration: _routeResult!.duration,
      timestamp: DateTime.now(),
      // Trip analytics
      actualDistanceTraveled: _totalDistanceTraveled,
      actualDuration: actualDuration,
      averageSpeed: averageSpeed,
      offRouteCount: _offRouteCount,
      recalculationCount: _recalculationCount,
    );

    // Save to history service
    HistoryService.add(history);
    
    print('📊 Trip analytics saved:');
    print('   Planned: ${_routeResult!.formattedDistance}, ${_routeResult!.formattedDuration}');
    print('   Actual: ${history.formattedActualDistance}, ${history.formattedActualDuration}');
    print('   Average speed: ${history.formattedAverageSpeed}');
    print('   Off-route events: $_offRouteCount');
    print('   Recalculations: $_recalculationCount');
  }

  /// Legacy method - no longer needed for GPS navigation
  void _updateCarPosition() {
    // This method has been replaced by GPS-based location updates
    // GPS updates happen in _onLocationUpdate() method
  }

  /// Legacy method - no longer needed for GPS navigation
  void _manualNextStep() {
    // Manual step control not needed with GPS navigation
    // GPS automatically updates position based on real movement
  }

  /// Complete trip when arrived at destination with voice and analytics
  void _completeTrip() {
    print("🏁 Destination reached!");
    
    // 🔊 Speak arrival announcement
    _speakInstruction('You have arrived at your destination');
    
    _stopGPSTracking();
    _saveToHistory();
    _showArrivalDialog();
    
    // Reset state after completion
    setState(() {
      _isNavigating = false;
      _carPosition = null;
      _previousCarPosition = null;
      _currentBearing = 0.0;
      _currentStepIndex = 0;
      _isFollowing = true;
      // Cleanup intelligent navigation state
      _isOffRoute = false;
      _isRecalculating = false;
      _lastRecalculationTime = null;
    });

    // Cancel timers
    _smoothMovementTimer?.cancel();
    _zoomUpdateTimer?.cancel();

    // Show trip completed snackbar
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Row(
          children: [
            Icon(Icons.flag, color: Colors.white),
            SizedBox(width: 12),
            Text('Trip Completed', style: TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
        backgroundColor: Colors.green,
        duration: Duration(seconds: 3),
        behavior: SnackBarBehavior.floating,
      ),
    );

    print('🛑 Trip completed with advanced navigation features');
  }

  /// Stop GPS tracking
  void _stopGPSTracking() {
    _locationSubscription?.cancel();
    _locationSubscription = null;
  }

  /// Check if arrived at destination
  void _checkArrival() {
    if (_carPosition == null) return;

    final distanceToDestination = _calculateDistanceInMeters(_carPosition!, widget.destCoords);
    
    print('📏 Distance to destination: ${distanceToDestination.toStringAsFixed(1)}m');
    
    if (distanceToDestination <= _arrivalThreshold) {
      _completeTrip();
    }
  }

  /// Stop simulation timer
  void _stopSimulationTimer() {
    // Legacy method - no longer needed for GPS navigation
    // GPS tracking is stopped via _stopGPSTracking()
  }

  /// ✅ FIX 4: Camera follow logic - camera follows marker
  void _followCarWithCamera() {
    if (_carPosition != null && _isFollowing) {
      _mapController.move(_carPosition!, _mapController.camera.zoom);
    }
  }

  /// Calculate bearing between two points
  double _calculateBearing(LatLng from, LatLng to) {
    final lat1 = from.latitude * math.pi / 180;
    final lat2 = to.latitude * math.pi / 180;
    final dLng = (to.longitude - from.longitude) * math.pi / 180;

    final y = math.sin(dLng) * math.cos(lat2);
    final x = math.cos(lat1) * math.sin(lat2) -
        math.sin(lat1) * math.cos(lat2) * math.cos(dLng);

    final bearing = math.atan2(y, x) * 180 / math.pi;
    return (bearing + 360) % 360; // Normalize to 0-360
  }

  /// Check step reached based on GPS position with voice navigation
  void _checkStepReached() {
    // Guard against navigation without movement
    if (!_isNavigating) return;
    
    // Safety handling
    if (_routeResult == null || _carPosition == null) return;

    final steps = _routeResult!.navigationSteps;
    
    if (steps.isEmpty) return;
    if (_currentStepIndex >= steps.length - 1) return; // Already at last step

    // Check if we're close to the next step's coordinate
    final nextStepIndex = _currentStepIndex + 1;
    if (nextStepIndex < steps.length) {
      final nextStep = steps[nextStepIndex];
      if (nextStep.coordinate != null) {
        final distanceToNextStep = _calculateDistanceInMeters(_carPosition!, nextStep.coordinate!);
        
        // Trigger next step when within 50 meters
        if (distanceToNextStep <= 50.0) {
          setState(() {
            _currentStepIndex = nextStepIndex;
          });

          print('✅ Reached step $_currentStepIndex: ${nextStep.instruction}');

          // 🔊 Speak the instruction immediately when step is reached
          _speakInstruction(nextStep.instruction);

          // Show notification with current turn instruction
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  Icon(
                    _getNavigationIcon(nextStep.type),
                    color: Colors.white,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      nextStep.instruction,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              duration: const Duration(seconds: 3),
              behavior: SnackBarBehavior.floating,
              backgroundColor: Colors.blue,
            ),
          );
        }
      }
    }
    
    // Steps do NOT control trip completion - that's handled by _checkArrival()
  }

  /// Show arrival dialog
  void _showArrivalDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.flag, color: Colors.green, size: 32),
            SizedBox(width: 12),
            Text('Arrived!'),
          ],
        ),
        content: Text('You have reached ${widget.destName}'),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              Navigator.of(context).pop(); // Return to home
            },
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Route Navigation'),
        actions: [
          // Camera follow toggle button
          if (_isNavigating)
            IconButton(
              icon: Icon(_isFollowing ? Icons.my_location : Icons.location_disabled),
              onPressed: () {
                setState(() {
                  _isFollowing = !_isFollowing;
                });
                if (_isFollowing) {
                  _followCarWithCamera(); // Re-center immediately
                }
              },
              tooltip: _isFollowing ? 'Following GPS' : 'Follow GPS',
            ),
          IconButton(
            icon: Icon(_showTrafficLegend ? Icons.traffic : Icons.traffic_outlined),
            onPressed: () {
              setState(() {
                _showTrafficLegend = !_showTrafficLegend;
              });
              
              // Auto-hide after 5 seconds when shown
              if (_showTrafficLegend) {
                Future.delayed(const Duration(seconds: 5), () {
                  if (mounted) {
                    setState(() {
                      _showTrafficLegend = false;
                    });
                  }
                });
              }
            },
            tooltip: 'Toggle Traffic Legend',
          ),
        ],
      ),
      body: Stack(
        children: [
          // Map
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: widget.sourceCoords,
              initialZoom: 13,
              minZoom: 3,
              maxZoom: 18,
              // ✅ FIX 7: Handle user interaction properly
              onPositionChanged: (position, hasGesture) {
                // ✅ CRITICAL: DO NOTHING to carPosition here
                // User panning should NOT affect marker position
                if (hasGesture && _isNavigating) {
                  // User is manually panning during navigation
                  setState(() {
                    _isFollowing = false; // Disable auto-follow
                  });
                }
              },
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.wayze.app',
              ),
              
              // 🚦 TRAFFIC-COLORED ROUTE SEGMENTS CUT AT TURN POINTS
              if (_routeResult != null)
                PolylineLayer(
                  polylines: [
                    // Background route line (shadow effect)
                    Polyline(
                      points: _routeResult!.coordinates,
                      strokeWidth: 14,
                      color: Colors.black.withValues(alpha: 0.2),
                    ),
                    // Traffic-colored segments cut at navigation turns
                    ..._buildTurnBasedTrafficSegments(),
                  ],
                ),
              
              // Markers
              MarkerLayer(
                markers: [
                  // 🎯 NAVIGATION MODE SPECIFIC MARKERS
                  
                  // Live Navigation Mode: GPS marker (only when navigating)
                  if (!_isPreviewMode && _isNavigating && _carPosition != null)
                    Marker(
                      point: _carPosition!, // GPS-driven position
                      width: 50,
                      height: 50,
                      child: Transform.rotate(
                        angle: _currentBearing * math.pi / 180, // Convert degrees to radians
                        child: Container(
                          decoration: BoxDecoration(
                            color: _isOffRoute ? Colors.orange : Colors.blue, // Orange when off-route
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: _isOffRoute ? Colors.red : Colors.white, // Red border when off-route
                              width: _isOffRoute ? 4 : 3, // Thicker border when off-route
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.4),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              Icon(
                                Icons.navigation,
                                color: Colors.white,
                                size: 28,
                              ),
                              // Recalculating indicator
                              if (_isRecalculating)
                                Positioned(
                                  top: 2,
                                  right: 2,
                                  child: Container(
                                    width: 12,
                                    height: 12,
                                    decoration: const BoxDecoration(
                                      color: Colors.yellow,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.refresh,
                                      color: Colors.black,
                                      size: 8,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  
                  // Preview Mode: Source marker (always shown in preview mode)
                  if (_isPreviewMode)
                    Marker(
                      point: widget.sourceCoords,
                      width: 40,
                      height: 40,
                      child: const Icon(
                        Icons.location_on,
                        color: Colors.green,
                        size: 40,
                      ),
                    ),
                  
                  // Live Navigation Mode: Source marker (only when not navigating)
                  if (!_isPreviewMode && !_isNavigating)
                    Marker(
                      point: widget.sourceCoords,
                      width: 40,
                      height: 40,
                      child: const Icon(
                        Icons.location_on,
                        color: Colors.green,
                        size: 40,
                      ),
                    ),
                  
                  // Destination marker (always shown in both modes)
                  Marker(
                    point: widget.destCoords,
                    width: 40,
                    height: 40,
                    child: const Icon(
                      Icons.location_on,
                      color: Colors.red,
                      size: 40,
                    ),
                  ),
                  
                  // Navigation step markers (show in preview mode or when not navigating)
                  if (_routeResult != null && (_isPreviewMode || !_isNavigating))
                    ..._buildNavigationMarkers(),
                ],
              ),
            ],
          ),
          
          // Loading overlay
          if (_isLoading)
            Container(
              color: Colors.black54,
              child: const Center(
                child: CircularProgressIndicator(),
              ),
            ),
          
          // Error message
          if (_error != null)
            Positioned(
              top: 16,
              left: 16,
              right: 16,
              child: Card(
                color: Colors.red,
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Text(
                    _error!,
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
              ),
            ),
          
          // Off-route status banner
          if (_isNavigating && _isOffRoute)
            Positioned(
              top: 16,
              left: 16,
              right: 16,
              child: Card(
                elevation: 8,
                color: Colors.orange,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.warning,
                        color: Colors.white,
                        size: 24,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text(
                              'Off Route',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                            Text(
                              _isRecalculating ? 'Recalculating route...' : 'Searching for new route',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_isRecalculating)
                        const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          
          // Next turn banner (Google Maps style)
          if (_routeResult != null && !_isLoading)
            Positioned(
              top: _isNavigating && _isOffRoute ? 80 : 16, // Move down if off-route banner is shown
              left: 16,
              right: 16,
              child: _buildNextTurnBanner(),
            ),
          
          // Route info panel with draggable sheet
          if (_routeResult != null)
            DraggableScrollableSheet(
              initialChildSize: 0.3,
              minChildSize: 0.2,
              maxChildSize: 0.85,
              builder: (context, scrollController) {
                return _buildRouteInfoPanel(scrollController);
              },
            ),
          
          // Enhanced Traffic legend with HERE + AI data
          if (_showTrafficLegend && (_routeSegments.isNotEmpty || _enhancedTrafficSegments.isNotEmpty || _trafficSegments.isNotEmpty))
            Positioned(
              top: 16,
              right: 16,
              child: _buildEnhancedTrafficLegend(),
            ),
          
          // 🚦 INTELLIGENT REROUTING UI COMPONENTS
          
          // Traffic Alert Banner
          if (_showTrafficAlert && _currentReroutingAnalysis?.trafficAnalysis != null)
            Positioned(
              top: _isNavigating && _isOffRoute ? 140 : 100,
              left: 0,
              right: 0,
              child: TrafficAlertBanner(
                trafficAnalysis: _currentReroutingAnalysis!.trafficAnalysis!,
                onDismiss: _dismissTrafficAlert,
                onReroute: _currentReroutingAnalysis?.alternativeRoute != null 
                    ? _showRerouteFromAlert 
                    : null,
                showRerouteButton: _currentReroutingAnalysis?.alternativeRoute != null,
              ),
            ),
          
          // Rerouting Progress Indicator
          if (_showReroutingProgress)
            const Positioned(
              top: 100,
              left: 0,
              right: 0,
              child: ReroutingProgressIndicator(
                message: 'Switching to better route...',
              ),
            ),
          
          // Rerouting Animation Overlay
          ReroutingAnimationOverlay(
            isVisible: _showReroutingAnimation,
            message: 'Switching to faster route...',
          ),
        ],
      ),
    );
  }

  /// Get legacy traffic color for backward compatibility
  Color _getLegacyTrafficColor(TrafficStatus status) {
    switch (status) {
      case TrafficStatus.low:
        return Colors.green;
      case TrafficStatus.medium:
        return Colors.orange;
      case TrafficStatus.high:
        return Colors.red;
    }
  }

  /// Get color for navigation segment with alternating shades
  Color _getSegmentColor(int index, Color baseColor) {
    // Use distinct cyan/teal colors for clear visual differentiation
    final colors = [
      const Color(0xFF00BCD4), // Cyan
      const Color(0xFF26C6DA), // Light cyan
      const Color(0xFF4DD0E1), // Lighter cyan
      const Color(0xFF80DEEA), // Very light cyan
    ];
    return colors[index % colors.length];
  }

  String _getOverallTrafficLevel() {
    if (_trafficSegments.isEmpty) return 'Unknown';
    
    final highCount = _trafficSegments.where((s) => s.trafficLevel == TrafficStatus.high).length;
    final mediumCount = _trafficSegments.where((s) => s.trafficLevel == TrafficStatus.medium).length;
    final total = _trafficSegments.length;
    
    if (highCount > total * 0.3) return 'Heavy';
    if (mediumCount > total * 0.3) return 'Moderate';
    return 'Light';
  }

  Color _getOverallTrafficColor() {
    final level = _getOverallTrafficLevel();
    switch (level) {
      case 'Heavy':
        return Colors.red;
      case 'Moderate':
        return Colors.orange;
      case 'Light':
        return Colors.green;
      default:
        return Colors.grey;
    }
  }

  /// Build navigation markers for turn points
  List<Marker> _buildNavigationMarkers() {
    if (_routeResult == null || _routeResult!.navigationSteps.isEmpty) {
      return [];
    }

    final markers = <Marker>[];
    
    for (int i = 0; i < _routeResult!.navigationSteps.length; i++) {
      final step = _routeResult!.navigationSteps[i];
      
      // Skip if no coordinate
      if (step.coordinate == null) continue;
      
      // Skip first (start) and last (destination) as they're already shown
      if (i == 0 || i == _routeResult!.navigationSteps.length - 1) continue;
      
      markers.add(
        Marker(
          point: step.coordinate!,
          width: 80,
          height: 80,
          child: GestureDetector(
            onTap: () => _onMarkerTapped(i),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Marker icon
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: _highlightedSegmentIndex == i - 1
                          ? Colors.orange
                          : Theme.of(context).colorScheme.primary,
                      width: _highlightedSegmentIndex == i - 1 ? 3 : 2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.3),
                        blurRadius: 4,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Center(
                    child: Icon(
                      _getNavigationIcon(step.type),
                      color: _highlightedSegmentIndex == i - 1
                          ? Colors.orange
                          : Theme.of(context).colorScheme.primary,
                      size: 18,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                // Distance label
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: _highlightedSegmentIndex == i - 1
                          ? Colors.orange
                          : Theme.of(context).colorScheme.primary,
                      width: 1,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.2),
                        blurRadius: 2,
                        offset: const Offset(0, 1),
                      ),
                    ],
                  ),
                  child: Text(
                    step.formattedDistance,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: _highlightedSegmentIndex == i - 1
                          ? Colors.orange
                          : Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }
    
    print('📍 Added ${markers.length} navigation markers to map');
    return markers;
  }

  /// Handle marker tap - highlight segment and zoom to it
  void _onMarkerTapped(int stepIndex) {
    // Segment index is stepIndex - 1 (since we skip first step)
    final segmentIndex = stepIndex - 1;
    
    if (segmentIndex < 0 || segmentIndex >= _navigationSegments.length) {
      return;
    }

    setState(() {
      _highlightedSegmentIndex = segmentIndex;
      _currentStepIndex = stepIndex;
    });

    // Zoom to the segment
    final segment = _navigationSegments[segmentIndex];
    if (segment.isNotEmpty) {
      final bounds = LatLngBounds.fromPoints(segment);
      _mapController.fitCamera(
        CameraFit.bounds(
          bounds: bounds,
          padding: const EdgeInsets.all(80),
        ),
      );
    }

    // Show step instruction in snackbar
    if (stepIndex < _routeResult!.navigationSteps.length) {
      final step = _routeResult!.navigationSteps[stepIndex];
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(
                _getNavigationIcon(step.type),
                color: Colors.white,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      step.instruction,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    if (step.roadName.isNotEmpty)
                      Text(
                        step.roadName,
                        style: const TextStyle(fontSize: 12),
                      ),
                  ],
                ),
              ),
              Text(
                step.formattedDistance,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ],
          ),
          duration: const Duration(seconds: 3),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }

    print('🎯 Highlighted segment $segmentIndex (step $stepIndex)');
  }

  /// Get icon for navigation step type
  IconData _getNavigationIcon(int type) {
    switch (type) {
      case 1: // Turn right
        return Icons.turn_right;
      case 2: // Turn left
        return Icons.turn_left;
      case 3: // Slight right
        return Icons.turn_slight_right;
      case 4: // Slight left
        return Icons.turn_slight_left;
      case 5: // Sharp right
        return Icons.turn_sharp_right;
      case 6: // Sharp left
        return Icons.turn_sharp_left;
      case 10: // Destination
        return Icons.flag;
      case 11: // Depart
        return Icons.navigation;
      default: // Continue straight
        return Icons.arrow_upward;
    }
  }

  /// Build enhanced next turn banner with multi-step preview
  Widget _buildNextTurnBanner() {
    if (_routeResult == null || _routeResult!.navigationSteps.isEmpty) {
      return const SizedBox.shrink();
    }

    final steps = _routeResult!.navigationSteps;
    final currentStep = _currentStepIndex < steps.length
        ? steps[_currentStepIndex]
        : steps.last;
    
    // Get next step for preview
    final nextStep = _currentStepIndex + 1 < steps.length
        ? steps[_currentStepIndex + 1]
        : null;

    return Card(
      elevation: _isNavigating ? 12 : 8,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: Container(
        padding: const EdgeInsets.all(16.0),
        decoration: _isNavigating ? BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: _isOffRoute ? Colors.orange : Colors.blue,
            width: 2,
          ),
        ) : null,
        child: Column(
          children: [
            // Current instruction
            Row(
              children: [
                // Turn icon
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: _isNavigating 
                        ? (_isOffRoute ? Colors.orange : Colors.blue).withValues(alpha: 0.2)
                        : Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    _getNavigationIcon(currentStep.type),
                    color: _isNavigating 
                        ? (_isOffRoute ? Colors.orange : Colors.blue) 
                        : Theme.of(context).colorScheme.primary,
                    size: 32,
                  ),
                ),
                const SizedBox(width: 16),
                
                // Turn details
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Text(
                            _isNavigating ? 'Current' : 'Next Turn',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                  color: _isNavigating 
                                      ? (_isOffRoute ? Colors.orange : Colors.blue) 
                                      : Colors.grey[600],
                                  fontWeight: FontWeight.w500,
                                ),
                          ),
                          if (_isNavigating && _currentSpeed > 0)
                            Padding(
                              padding: const EdgeInsets.only(left: 8.0),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.grey[200],
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  '${_currentSpeed.toStringAsFixed(0)} km/h',
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        currentStep.instruction,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: _isNavigating 
                                  ? (_isOffRoute ? Colors.orange : Colors.blue) 
                                  : null,
                            ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (currentStep.roadName.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 4.0),
                          child: Text(
                            currentStep.roadName,
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                  color: _isNavigating 
                                      ? (_isOffRoute ? Colors.orange : Colors.blue) 
                                      : Theme.of(context).colorScheme.primary,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                        ),
                    ],
                  ),
                ),
                
                // Distance and status
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (_isNavigating)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: _isOffRoute ? Colors.orange : Colors.blue,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          _isOffRoute ? 'OFF ROUTE' : 'NAVIGATING',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    const SizedBox(height: 4),
                    Text(
                      currentStep.formattedDistance,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: _isNavigating 
                                ? (_isOffRoute ? Colors.orange : Colors.blue) 
                                : Theme.of(context).colorScheme.primary,
                          ),
                    ),
                    Text(
                      currentStep.formattedDuration,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Colors.grey[600],
                          ),
                    ),
                  ],
                ),
              ],
            ),
            
            // 🧭 MULTI-STEP PREVIEW - Show next instruction
            if (_isNavigating && nextStep != null)
              Column(
                children: [
                  const SizedBox(height: 12),
                  const Divider(height: 1),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      // Small next turn icon
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: Colors.grey[200],
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          _getNavigationIcon(nextStep.type),
                          color: Colors.grey[600],
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Next: ${nextStep.instruction}',
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    color: Colors.grey[700],
                                    fontWeight: FontWeight.w500,
                                  ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (nextStep.roadName.isNotEmpty)
                              Text(
                                nextStep.roadName,
                                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: Colors.grey[600],
                                    ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                          ],
                        ),
                      ),
                      Text(
                        'in ${nextStep.formattedDistance}',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: Colors.grey[600],
                              fontWeight: FontWeight.w500,
                            ),
                      ),
                    ],
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildRouteInfoPanel(ScrollController scrollController) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardTheme.color,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: ListView(
        controller: scrollController,
        children: [
          // Drag handle
          _buildDragHandle(),
          
          Padding(
            padding: const EdgeInsets.all(20.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                // Route summary
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.destName,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'From ${widget.sourceName}',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                
                const SizedBox(height: 16),
                const Divider(),
                const SizedBox(height: 16),
                
                // Route stats
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildStatItem(
                      icon: Icons.straighten,
                      label: 'Distance',
                      value: _routeResult!.formattedDistance,
                    ),
                    _buildStatItem(
                      icon: Icons.access_time,
                      label: 'Duration',
                      value: _routeResult!.formattedDuration,
                      additionalWidget: _currentReroutingAnalysis?.trafficAnalysis != null
                          ? TrafficDelayIndicator(
                              delayMinutes: _currentReroutingAnalysis!.trafficAnalysis!.estimatedDelayMinutes,
                              isVisible: _currentReroutingAnalysis!.trafficAnalysis!.hasHeavyTraffic,
                            )
                          : null,
                    ),
                    _buildStatItem(
                      icon: Icons.traffic,
                      label: 'Traffic',
                      value: _getOverallTrafficLevel(),
                      color: _getOverallTrafficColor(),
                    ),
                  ],
                ),
                
                const SizedBox(height: 16),
                
                // 🎯 NAVIGATION MODE SPECIFIC BUTTONS
                if (!_isNavigating)
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Start Trip button - only available in Live Navigation Mode
                      if (!_isPreviewMode)
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: _startTrip,
                            style: ElevatedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              backgroundColor: Colors.green,
                              foregroundColor: Colors.white,
                            ),
                            icon: const Icon(Icons.play_arrow),
                            label: const Text('Start Trip', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                          ),
                        ),
                      
                      // Preview Mode: Show info that this is preview only
                      if (_isPreviewMode)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
                          decoration: BoxDecoration(
                            color: Colors.blue.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.blue.withValues(alpha: 0.3)),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.preview, color: Colors.blue),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Preview Mode',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: Colors.blue,
                                      ),
                                    ),
                                    Text(
                                      'Showing route from ${widget.sourceName} to ${widget.destName}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.blue.withValues(alpha: 0.8),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      
                      if (!_isPreviewMode) const SizedBox(height: 12),
                      
                      // Show Directions button - available in both modes
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () {
                            setState(() {
                              _showNavigationPanel = !_showNavigationPanel;
                            });
                          },
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                          ),
                          icon: Icon(_showNavigationPanel ? Icons.expand_less : Icons.directions),
                          label: Text(_showNavigationPanel ? 'Hide Directions' : 'Show Directions'),
                        ),
                      ),
                    ],
                  )
                else
                  // Stop Trip button (when navigating) - only in Live Navigation Mode
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _stopTrip,
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        backgroundColor: Colors.red,
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.stop),
                      label: const Text('Stop Trip', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    ),
                  ),
                
                // Navigation steps panel
                if (_showNavigationPanel)
                  _buildNavigationPanel(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Build drag handle for bottom sheet
  Widget _buildDragHandle() {
    return Center(
      child: Container(
        width: 40,
        height: 5,
        margin: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: Colors.grey,
          borderRadius: BorderRadius.circular(10),
        ),
      ),
    );
  }

  Widget _buildNavigationPanel() {
    final hasSteps = _routeResult != null && 
                     _routeResult!.navigationSteps.isNotEmpty;
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 16),
        const Divider(),
        const SizedBox(height: 16),
        
        Text(
          'Turn-by-Turn Directions',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
        ),
        const SizedBox(height: 12),
        
        // Show steps or empty message
        if (!hasSteps)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 20.0),
            child: Center(
              child: Text(
                'No navigation instructions available',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Colors.grey,
                    ),
              ),
            ),
          )
        else
          // Navigation steps as individual widgets (no nested ListView)
          ...(_routeResult!.navigationSteps.asMap().entries.map((entry) {
            final index = entry.key;
            final step = entry.value;
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildNavigationStep(step, index + 1),
                if (index < _routeResult!.navigationSteps.length - 1)
                  const Divider(height: 1),
              ],
            );
          }).toList()),
      ],
    );
  }

  Widget _buildNavigationStep(NavigationStep step, int stepNumber) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Step number with icon
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primary.withOpacity(0.1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Center(
              child: Text(
                step.directionIcon,
                style: const TextStyle(fontSize: 20),
              ),
            ),
          ),
          const SizedBox(width: 12),
          
          // Instruction details
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      '$stepNumber. ',
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                    ),
                    Expanded(
                      child: Text(
                        step.instruction,
                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                              fontWeight: FontWeight.w500,
                            ),
                      ),
                    ),
                  ],
                ),
                if (step.roadName.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4.0),
                    child: Text(
                      step.roadName,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context).colorScheme.primary,
                            fontWeight: FontWeight.w500,
                          ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.only(top: 4.0),
                  child: Text(
                    step.formattedDistance,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Colors.grey,
                        ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem({
    required IconData icon,
    required String label,
    required String value,
    Color? color,
    Widget? additionalWidget,
  }) {
    return Column(
      children: [
        Icon(
          icon,
          color: color ?? Theme.of(context).colorScheme.primary,
          size: 28,
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              value,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
            ),
            if (additionalWidget != null) ...[
              const SizedBox(width: 4),
              additionalWidget,
            ],
          ],
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }

  /// Enhanced traffic legend with HERE + AI data source indication
  Widget _buildEnhancedTrafficLegend() {
    final hasHereData = _enhancedTrafficSegments.any((s) => s.source == 'here');
    final hasAIData = _enhancedTrafficSegments.any((s) => s.source == 'ai') || _trafficSegments.isNotEmpty;
    
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.traffic,
                  size: 16,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 4),
                Text(
                  'Traffic',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ],
            ),
            const SizedBox(height: 8),
            
            // Traffic levels
            _buildEnhancedLegendItem(
              HybridTrafficService.getTrafficColor(TrafficLevel.low),
              'Light',
              Icons.check_circle,
            ),
            const SizedBox(height: 4),
            _buildEnhancedLegendItem(
              HybridTrafficService.getTrafficColor(TrafficLevel.medium),
              'Moderate',
              Icons.warning,
            ),
            const SizedBox(height: 4),
            _buildEnhancedLegendItem(
              HybridTrafficService.getTrafficColor(TrafficLevel.high),
              'Heavy',
              Icons.error,
            ),
            
            // Data source indicators
            if (hasHereData || hasAIData) ...[
              const SizedBox(height: 8),
              const Divider(height: 1),
              const SizedBox(height: 8),
              Text(
                'Data Sources:',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 4),
            ],
            
            if (hasHereData)
              _buildDataSourceItem(
                Colors.blue,
                'HERE Traffic',
                'Real-time data',
              ),
            
            if (hasAIData) ...[
              if (hasHereData) const SizedBox(height: 2),
              _buildDataSourceItem(
                Colors.grey,
                'AI Traffic',
                'Intelligent prediction',
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildEnhancedLegendItem(Color color, String label, IconData icon) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 20,
          height: 4,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Icon(icon, size: 12, color: color),
        const SizedBox(width: 4),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
  
  Widget _buildDataSourceItem(Color color, String source, String description) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.3),
            border: Border.all(color: color, width: 1),
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              source,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w500,
              ),
            ),
            Text(
              description,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontSize: 10,
                color: Theme.of(context).textTheme.bodySmall?.color?.withValues(alpha: 0.7),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildTrafficLegend() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Traffic',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            _buildLegendItem(Colors.green, 'Light'),
            const SizedBox(height: 4),
            _buildLegendItem(Colors.orange, 'Moderate'),
            const SizedBox(height: 4),
            _buildLegendItem(Colors.red, 'Heavy'),
          ],
        ),
      ),
    );
  }

  Widget _buildLegendItem(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 20,
          height: 4,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
  
  /// Analyze traffic ahead for intelligent rerouting
  void _analyzeTrafficForRerouting() {
    if (!_isNavigating || _carPosition == null || _routeResult == null) return;
    
    // Throttle analysis to every 30 seconds
    _reroutingAnalysisTimer?.cancel();
    _reroutingAnalysisTimer = Timer(const Duration(seconds: 30), () async {
      try {
        print('\n🚦 Starting intelligent rerouting analysis...');
        
        final analysis = await _reroutingService.analyzeRouteForRerouting(
          currentRoute: _routeResult!.coordinates,
          currentPosition: _carPosition!,
          destination: widget.destCoords,
          currentStepIndex: _currentStepIndex,
          routeId: _routeResult.hashCode.toString(),
        );
        
        if (mounted) {
          _handleReroutingAnalysis(analysis);
        }
      } catch (e) {
        print('❌ Rerouting analysis error: $e');
      }
    });
  }
  
  /// Handle rerouting analysis results
  void _handleReroutingAnalysis(ReroutingAnalysis analysis) {
    setState(() {
      _currentReroutingAnalysis = analysis;
    });
    
    switch (analysis.status) {
      case ReroutingStatus.complete:
        final recommendation = analysis.recommendation!;
        
        // Show traffic alert
        if (analysis.trafficAnalysis?.hasHeavyTraffic == true) {
          setState(() {
            _showTrafficAlert = true;
          });
        }
        
        // Handle rerouting recommendation
        switch (recommendation.action) {
          case ReroutingAction.automaticReroute:
            _performAutomaticReroute(analysis);
            break;
          case ReroutingAction.suggestReroute:
            _showReroutingSuggestion(analysis);
            break;
          case ReroutingAction.noReroute:
            // Just show traffic alert if heavy traffic detected
            break;
        }
        
        // Voice alert for heavy traffic
        if (recommendation.shouldSpeak) {
          _speakTrafficAlert(analysis.trafficAnalysis!);
        }
        break;
        
      case ReroutingStatus.noHeavyTraffic:
        // Clear any existing traffic alerts
        setState(() {
          _showTrafficAlert = false;
        });
        break;
        
      default:
        // Other statuses don't require UI updates
        break;
    }
  }
  
  /// Perform automatic rerouting
  void _performAutomaticReroute(ReroutingAnalysis analysis) async {
    if (analysis.alternativeRoute == null) return;
    
    print('🔄 Performing automatic reroute...');
    
    setState(() {
      _showReroutingAnimation = true;
    });
    
    // Record rerouting attempt
    _reroutingService.recordReroutingAttempt();
    
    // Voice announcement
    _speakInstruction('Switching to faster route to avoid traffic');
    
    // Wait for animation
    await Future.delayed(const Duration(seconds: 2));
    
    // Update route
    _updateRouteWithAlternative(analysis.alternativeRoute!);
    
    setState(() {
      _showReroutingAnimation = false;
      _showTrafficAlert = false;
    });
    
    print('✅ Automatic reroute completed');
  }
  
  /// Show rerouting suggestion dialog
  void _showReroutingSuggestion(ReroutingAnalysis analysis) {
    showDialog(
      context: context,
      builder: (context) => ReroutingSuggestionDialog(
        analysis: analysis,
        onAccept: () {
          Navigator.of(context).pop();
          _acceptReroutingSuggestion(analysis);
        },
        onDecline: () {
          Navigator.of(context).pop();
          _declineReroutingSuggestion();
        },
      ),
    );
  }
  
  /// Accept rerouting suggestion
  void _acceptReroutingSuggestion(ReroutingAnalysis analysis) async {
    if (analysis.alternativeRoute == null) return;
    
    print('✅ User accepted rerouting suggestion');
    
    setState(() {
      _showReroutingProgress = true;
    });
    
    // Record rerouting attempt
    _reroutingService.recordReroutingAttempt();
    
    // Voice announcement
    _speakInstruction('Switching to better route');
    
    // Update route
    _updateRouteWithAlternative(analysis.alternativeRoute!);
    
    setState(() {
      _showReroutingProgress = false;
      _showTrafficAlert = false;
    });
    
    print('✅ User-accepted reroute completed');
  }
  
  /// Decline rerouting suggestion
  void _declineReroutingSuggestion() {
    print('❌ User declined rerouting suggestion');
    // Keep current route, just dismiss alerts after a delay
    Timer(const Duration(seconds: 10), () {
      if (mounted) {
        setState(() {
          _showTrafficAlert = false;
        });
      }
    });
  }
  
  /// Update route with alternative route
  void _updateRouteWithAlternative(RouteResult alternativeRoute) {
    setState(() {
      _routeResult = alternativeRoute;
      _routePoints = alternativeRoute.coordinates;
      _currentStepIndex = 0;
    });
    
    // Recalculate traffic for new route
    _loadTrafficForRoute(alternativeRoute.coordinates);
    
    // Realign navigation steps
    _alignStepsWithRoute();
    
    // Split route into segments
    _splitRouteIntoSegments();
    
    print('🔄 Route updated with alternative');
  }
  
  /// Load traffic data for route
  void _loadTrafficForRoute(List<LatLng> routePoints) async {
    try {
      final enhancedTrafficSegments = await _hybridTrafficService.analyzeRouteTraffic(routePoints);
      
      if (mounted) {
        setState(() {
          _enhancedTrafficSegments = enhancedTrafficSegments;
        });
      }
    } catch (e) {
      print('❌ Error loading traffic for new route: $e');
    }
  }
  
  /// Speak traffic alert
  void _speakTrafficAlert(TrafficSeverityAnalysis trafficAnalysis) {
    if (!_voiceEnabled) return;
    
    final delayMinutes = trafficAnalysis.estimatedDelayMinutes.toStringAsFixed(0);
    final message = 'Heavy traffic ahead. ${delayMinutes} minute delay detected. Finding better route.';
    
    _speakInstruction(message);
  }
  
  /// Dismiss traffic alert
  void _dismissTrafficAlert() {
    setState(() {
      _showTrafficAlert = false;
    });
  }
  
  /// Show reroute button in traffic alert
  void _showRerouteFromAlert() {
    if (_currentReroutingAnalysis?.alternativeRoute != null) {
      _showReroutingSuggestion(_currentReroutingAnalysis!);
    }
  }

  /// Build traffic-colored route segments cut at navigation turn points
  List<Polyline> _buildTurnBasedTrafficSegments() {
    if (_routeResult == null || _routeResult!.navigationSteps.isEmpty) {
      // Fallback: create traffic segments without turn points
      return _createTrafficAwareSegments(_routeResult!.coordinates).map((segment) {
        return Polyline(
          points: segment['points'] as List<LatLng>,
          strokeWidth: 10,
          color: segment['color'] as Color,
          borderStrokeWidth: 2,
          borderColor: Colors.white,
        );
      }).toList();
    }

    final polylines = <Polyline>[];
    final routePoints = _routeResult!.coordinates;
    final navigationSteps = _routeResult!.navigationSteps;
    
    // Find route indices for each navigation step
    final stepIndices = <int>[];
    for (final step in navigationSteps) {
      if (step.coordinate != null) {
        final closestIndex = _findClosestRouteIndex(step.coordinate!, routePoints);
        stepIndices.add(closestIndex);
      }
    }
    
    // Create segments between turn points with traffic colors
    for (int i = 0; i < stepIndices.length - 1; i++) {
      final startIndex = stepIndices[i];
      final endIndex = stepIndices[i + 1];
      
      if (startIndex < endIndex && endIndex < routePoints.length) {
        final segmentPoints = routePoints.sublist(startIndex, endIndex + 1);
        
        if (segmentPoints.length >= 2) {
          // Assign traffic color to this segment
          final trafficColor = _getTrafficColorForSegment(i);
          
          polylines.add(
            Polyline(
              points: segmentPoints,
              strokeWidth: 10,
              color: trafficColor,
              borderStrokeWidth: 2,
              borderColor: Colors.white,
            ),
          );
        }
      }
    }
    
    print('🚦 Created ${polylines.length} turn-based traffic segments');
    return polylines;
  }

  /// Find the closest route point index for a navigation step coordinate
  int _findClosestRouteIndex(LatLng stepCoordinate, List<LatLng> routePoints) {
    double minDistance = double.infinity;
    int closestIndex = 0;
    
    for (int i = 0; i < routePoints.length; i++) {
      final distance = _calculateDistanceInMeters(stepCoordinate, routePoints[i]);
      if (distance < minDistance) {
        minDistance = distance;
        closestIndex = i;
      }
    }
    
    return closestIndex;
  }

  /// Get traffic color for a specific segment (simulated traffic)
  Color _getTrafficColorForSegment(int segmentIndex) {
    // Simulate realistic traffic distribution
    final random = math.Random(segmentIndex * 42); // Deterministic seed
    final trafficValue = random.nextDouble();
    
    if (trafficValue < 0.6) {
      return const Color(0xFF34A853); // Green - no traffic (60% chance)
    } else if (trafficValue < 0.85) {
      return const Color(0xFFFBBC04); // Yellow - moderate traffic (25% chance)
    } else {
      return const Color(0xFFEA4335); // Red - heavy traffic (15% chance)
    }
  }

  /// Create traffic-aware segments that preserve OSRM route geometry
  List<Map<String, dynamic>> _createTrafficAwareSegments(List<LatLng> routePoints) {
    final segments = <Map<String, dynamic>>[];
    
    if (routePoints.length < 2) return segments;
    
    // Create segments that follow the actual route curves
    final segmentSize = math.max(10, (routePoints.length / 8).ceil()); // Smaller segments for better curves
    
    for (int i = 0; i < routePoints.length; i += segmentSize) {
      final endIndex = math.min(i + segmentSize + 5, routePoints.length); // Overlap for smooth curves
      final segmentPoints = routePoints.sublist(i, endIndex);
      
      if (segmentPoints.length < 2) continue;
      
      // Simulate traffic levels with some logic based on position
      final random = math.Random(i); // Deterministic for consistent colors
      final trafficValue = random.nextDouble();
      
      Color segmentColor;
      if (trafficValue < 0.6) {
        segmentColor = const Color(0xFF34A853); // Green - no traffic (60% chance)
      } else if (trafficValue < 0.85) {
        segmentColor = const Color(0xFFFBBC04); // Yellow - moderate traffic (25% chance)
      } else {
        segmentColor = const Color(0xFFEA4335); // Red - heavy traffic (15% chance)
      }
      
      segments.add({
        'points': segmentPoints,
        'color': segmentColor,
      });
    }
    
    print('🚦 Generated ${segments.length} traffic-aware segments with proper geometry');
    return segments;
  }
}
