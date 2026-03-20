import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../services/routing_service.dart';
import '../services/traffic_intelligence.dart';
import '../models/route_history.dart';
import '../models/navigation_models.dart';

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
  final MapController _mapController = MapController();
  
  RouteResult? _routeResult;
  bool _isLoading = true;
  String? _error;
  bool _showTrafficLegend = true;
  List<TrafficSegment> _trafficSegments = [];
  bool _showNavigationPanel = false;
  int _currentStepIndex = 0; // Track current navigation step
  int? _highlightedSegmentIndex; // Track highlighted segment for interaction
  List<List<LatLng>> _navigationSegments = []; // Route split by navigation steps
  
  // Navigation simulation
  bool _isNavigating = false;
  Timer? _navigationTimer;
  int _currentWaypointIndex = 0;
  LatLng? _currentUserPosition;
  double _currentBearing = 0.0;

  @override
  void initState() {
    super.initState();
    _loadRoute();
  }

  @override
  void dispose() {
    _navigationTimer?.cancel();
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
        // Analyze traffic for the route
        final trafficSegments = TrafficIntelligence.analyzeRouteTraffic(
          route.coordinates,
        );
        
        setState(() {
          _routeResult = route;
          _trafficSegments = trafficSegments;
          _isLoading = false;
        });
        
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

  /// Start navigation simulation
  void _startNavigation() {
    if (_routeResult == null || _routeResult!.coordinates.isEmpty) return;

    setState(() {
      _isNavigating = true;
      _currentWaypointIndex = 0;
      _currentUserPosition = _routeResult!.coordinates[0];
      _currentStepIndex = 0;
    });

    // Start timer to move along route
    _navigationTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      _updateNavigationPosition();
    });

    print('🚗 Navigation started!');
  }

  /// Stop navigation simulation
  void _stopNavigation() {
    _navigationTimer?.cancel();
    setState(() {
      _isNavigating = false;
      _currentWaypointIndex = 0;
      _currentUserPosition = null;
      _currentBearing = 0.0;
    });

    print('🛑 Navigation stopped');
  }

  /// Update user position along route
  void _updateNavigationPosition() {
    if (_routeResult == null || _currentWaypointIndex >= _routeResult!.coordinates.length - 1) {
      // Reached destination
      _stopNavigation();
      _showArrivalDialog();
      return;
    }

    // Move to next waypoint
    _currentWaypointIndex++;
    final newPosition = _routeResult!.coordinates[_currentWaypointIndex];

    // Calculate bearing for map rotation
    if (_currentUserPosition != null) {
      _currentBearing = _calculateBearing(_currentUserPosition!, newPosition);
    }

    setState(() {
      _currentUserPosition = newPosition;
    });

    // Update camera to follow user
    _mapController.move(newPosition, 16.0);
    _mapController.rotate(_currentBearing);

    // Check if reached a navigation step
    _checkNavigationStepReached();

    print('🚗 Position: ${_currentWaypointIndex}/${_routeResult!.coordinates.length}, Bearing: ${_currentBearing.toStringAsFixed(1)}°');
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

  /// Check if user reached a navigation step
  void _checkNavigationStepReached() {
    if (_routeResult == null || _currentUserPosition == null) return;

    final steps = _routeResult!.navigationSteps;
    if (_currentStepIndex >= steps.length) return;

    final currentStep = steps[_currentStepIndex];
    if (currentStep.coordinate == null) return;

    // Check if close to step coordinate
    final distance = _calculateDistance(_currentUserPosition!, currentStep.coordinate!);
    final threshold = 0.0001; // Approximately 10-20 meters

    if (distance < threshold) {
      // Reached this step, move to next
      setState(() {
        _currentStepIndex++;
      });

      print('✅ Reached step ${_currentStepIndex}: ${currentStep.instruction}');

      // Show notification
      if (_currentStepIndex < steps.length) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                Icon(
                  _getNavigationIcon(steps[_currentStepIndex].type),
                  color: Colors.white,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    steps[_currentStepIndex].instruction,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            duration: const Duration(seconds: 2),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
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
          IconButton(
            icon: Icon(_showTrafficLegend ? Icons.layers : Icons.layers_outlined),
            onPressed: () {
              setState(() {
                _showTrafficLegend = !_showTrafficLegend;
              });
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
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.wayze.app',
              ),
              
              // Route polylines - Navigation segments with different shades
              if (_navigationSegments.isNotEmpty)
                PolylineLayer(
                  polylines: _navigationSegments.asMap().entries.map((entry) {
                    final index = entry.key;
                    final segment = entry.value;
                    final isHighlighted = _highlightedSegmentIndex == index;
                    
                    // Alternate colors for visual distinction
                    final baseColor = Theme.of(context).colorScheme.primary;
                    final segmentColor = isHighlighted
                        ? Colors.orange // Highlighted segment
                        : _getSegmentColor(index, baseColor);
                    
                    return Polyline(
                      points: segment,
                      strokeWidth: isHighlighted ? 8 : 6,
                      color: segmentColor,
                      borderStrokeWidth: 2,
                      borderColor: Colors.white.withValues(alpha: 0.7),
                    );
                  }).toList(),
                )
              // Fallback: Traffic segments
              else if (_trafficSegments.isNotEmpty)
                PolylineLayer(
                  polylines: _trafficSegments.map((segment) {
                    return Polyline(
                      points: segment.points,
                      strokeWidth: 6,
                      color: _getTrafficColor(segment.trafficLevel),
                      borderStrokeWidth: 2,
                      borderColor: Colors.white.withValues(alpha: 0.5),
                    );
                  }).toList(),
                )
              // Fallback: Single route polyline
              else if (_routeResult != null)
                PolylineLayer(
                  polylines: [
                    Polyline(
                      points: _routeResult!.coordinates,
                      strokeWidth: 5,
                      color: Colors.blue,
                      borderStrokeWidth: 2,
                      borderColor: Colors.white,
                    ),
                  ],
                ),
              
              // Markers
              MarkerLayer(
                markers: [
                  // Simulated user location marker (navigation arrow)
                  Marker(
                    point: widget.sourceCoords,
                    width: 50,
                    height: 50,
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.blue,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white,
                          width: 3,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.4),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.navigation,
                        color: Colors.white,
                        size: 28,
                      ),
                    ),
                  ),
                  // Source marker (green)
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
                  // Destination marker (red)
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
                  // Navigation step markers
                  if (_routeResult != null)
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
          
          // Next turn banner (Google Maps style)
          if (_routeResult != null && !_isLoading)
            Positioned(
              top: 16,
              left: 16,
              right: 16,
              child: _buildNextTurnBanner(),
            ),
          
          // Route info panel
          if (_routeResult != null)
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: _buildRouteInfoPanel(),
            ),
          
          // Traffic legend
          if (_showTrafficLegend && _routeResult != null)
            Positioned(
              top: 16,
              right: 16,
              child: _buildTrafficLegend(),
            ),
        ],
      ),
    );
  }

  Color _getTrafficColor(TrafficStatus status) {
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

  /// Build next turn banner (Google Maps style)
  Widget _buildNextTurnBanner() {
    if (_routeResult == null || _routeResult!.navigationSteps.isEmpty) {
      return const SizedBox.shrink();
    }

    // Get the next step (current step index)
    final nextStep = _currentStepIndex < _routeResult!.navigationSteps.length
        ? _routeResult!.navigationSteps[_currentStepIndex]
        : _routeResult!.navigationSteps.last;

    return Card(
      elevation: 8,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: Container(
        padding: const EdgeInsets.all(16.0),
        child: Row(
          children: [
            // Turn icon
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                _getNavigationIcon(nextStep.type),
                color: Theme.of(context).colorScheme.primary,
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
                  Text(
                    'Next Turn',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Colors.grey[600],
                          fontWeight: FontWeight.w500,
                        ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    nextStep.instruction,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (nextStep.roadName.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4.0),
                      child: Text(
                        nextStep.roadName,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: Theme.of(context).colorScheme.primary,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                    ),
                ],
              ),
            ),
            
            // Distance
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  nextStep.formattedDistance,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                ),
                Text(
                  nextStep.formattedDuration,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Colors.grey[600],
                      ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRouteInfoPanel() {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardTheme.color,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.2),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag handle
          Container(
            margin: const EdgeInsets.symmetric(vertical: 8),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          
          Padding(
            padding: const EdgeInsets.all(20.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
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
                
                // Show Directions button
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      setState(() {
                        _showNavigationPanel = !_showNavigationPanel;
                      });
                    },
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                    icon: Icon(_showNavigationPanel ? Icons.expand_less : Icons.directions),
                    label: Text(_showNavigationPanel ? 'Hide Directions' : 'Show Directions'),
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

  Widget _buildNavigationPanel() {
    final hasSteps = _routeResult != null && 
                     _routeResult!.navigationSteps.isNotEmpty;
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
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
          // Navigation steps list
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _routeResult!.navigationSteps.length,
            separatorBuilder: (context, index) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final step = _routeResult!.navigationSteps[index];
              return _buildNavigationStep(step, index + 1);
            },
          ),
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
  }) {
    return Column(
      children: [
        Icon(
          icon,
          color: color ?? Theme.of(context).colorScheme.primary,
          size: 28,
        ),
        const SizedBox(height: 8),
        Text(
          value,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: color,
              ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall,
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
}
