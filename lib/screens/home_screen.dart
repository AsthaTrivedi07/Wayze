import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import '../services/location_service.dart';
import '../services/geocoding_service.dart';
import '../widgets/location_suggestions_widget.dart';
import 'map_screen.dart';
import 'history_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final LocationService _locationService = LocationService();
  final GeocodingService _geocodingService = GeocodingService();
  
  final TextEditingController _sourceController = TextEditingController();
  final TextEditingController _destinationController = TextEditingController();
  
  bool _isLoadingLocation = false;
  bool _useCurrentLocation = true;
  String? _locationError;
  LatLng? _currentPosition;

  @override
  void initState() {
    super.initState();
    _initializeLocation();
  }

  Future<void> _initializeLocation() async {
    setState(() {
      _isLoadingLocation = true;
      _locationError = null;
    });

    try {
      final locationData = await _locationService.getCurrentLocation();
      if (locationData != null && 
          locationData.latitude != null && 
          locationData.longitude != null) {
        
        final lat = locationData.latitude!;
        final lng = locationData.longitude!;
        
        // Validate coordinates
        if (_locationService.isValidCoordinate(lat, lng)) {
          // Check if realistic for India
          if (_locationService.isRealisticForIndia(lat, lng)) {
            if (mounted) {
              setState(() {
                _currentPosition = LatLng(lat, lng);
                _sourceController.text = 'Current Location';
                _isLoadingLocation = false;
                _locationError = null;
              });
              print('✅ GPS location set successfully: $lat, $lng');
            }
          } else {
            // GPS works but location is not in India
            if (mounted) {
              setState(() {
                _currentPosition = null;
                _useCurrentLocation = false;
                _sourceController.clear();
                _locationError = 'GPS location detected outside India. Please enter source manually.';
                _isLoadingLocation = false;
              });
              print('⚠️ GPS location outside India: $lat, $lng');
            }
          }
        } else {
          // Invalid coordinates
          if (mounted) {
            setState(() {
              _currentPosition = null;
              _useCurrentLocation = false;
              _sourceController.clear();
              _locationError = 'Invalid GPS coordinates. Please enter source manually.';
              _isLoadingLocation = false;
            });
            print('❌ Invalid GPS coordinates: $lat, $lng');
          }
        }
      } else {
        if (mounted) {
          setState(() {
            _currentPosition = null;
            _useCurrentLocation = false;
            _sourceController.clear();
            _locationError = 'Unable to detect GPS location. Please enter source manually.';
            _isLoadingLocation = false;
          });
          print('❌ GPS returned null location data');
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _currentPosition = null;
          _useCurrentLocation = false;
          _sourceController.clear();
          _locationError = 'Unable to detect GPS location. Please enter source manually.';
          _isLoadingLocation = false;
        });
        print('❌ GPS initialization error: ${e.toString()}');
      }
    }
  }

  Future<void> _navigateToRoute() async {
    if (_destinationController.text.trim().isEmpty) {
      _showError('Please enter a destination');
      return;
    }

    // Show loading
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(
        child: CircularProgressIndicator(),
      ),
    );

    try {
      print('\n🚀 ===== ROUTE GENERATION STARTED =====');
      
      // Get source coordinates
      LatLng? sourceCoords;
      String sourceName = '';
      
      if (_useCurrentLocation) {
        if (_currentPosition != null) {
          sourceCoords = _currentPosition;
          sourceName = 'Current Location';
          print('📍 Using GPS location as source');
        } else {
          if (mounted) Navigator.pop(context);
          _showAlertDialog(
            'GPS Location Unavailable',
            'Unable to detect GPS location. Please uncheck "Use Current Location" and enter source manually.',
          );
          print('❌ GPS location not available');
          return;
        }
      } else {
        // Manual source entry
        if (_sourceController.text.trim().isEmpty) {
          if (mounted) Navigator.pop(context);
          _showError('Please enter a source location');
          print('❌ Source location not entered');
          return;
        }
        
        print('🔍 Geocoding source: ${_sourceController.text.trim()}');
        
        // Get source suggestions
        List<GeocodingResult> sourceSuggestions = [];
        try {
          sourceSuggestions = await _geocodingService.getLocationSuggestions(
            _sourceController.text.trim(),
          );
        } catch (e) {
          if (mounted) Navigator.pop(context);
          _showAlertDialog(
            'Source Location Error',
            'Failed to search for source location: ${e.toString()}',
          );
          print('❌ Source geocoding error: $e');
          return;
        }
        
        if (sourceSuggestions.isEmpty) {
          if (mounted) Navigator.pop(context);
          _showAlertDialog(
            'Source Not Found',
            'Could not find source location "${_sourceController.text.trim()}". Please try a different location name or be more specific.',
          );
          print('❌ Source geocoding failed');
          return;
        }
        
        GeocodingResult? sourceResult;
        
        // If multiple results or distance warning, show smart suggestions
        if (sourceSuggestions.length > 1 || sourceSuggestions.first.isDistanceWarning) {
          if (mounted) Navigator.pop(context);
          
          // Show suggestions and wait for user selection
          sourceResult = await _showLocationSuggestions(sourceSuggestions);
          if (sourceResult == null) return; // User cancelled
          
          _showLoadingDialog('Preparing route...');
        } else {
          // Single good result, use it directly
          sourceResult = sourceSuggestions.first;
        }
        
        sourceCoords = sourceResult.coordinates;
        sourceName = sourceResult.shortName;
        print('✅ Source geocoded: ${sourceResult.displayName}');
        if (sourceResult.distanceFromUser != null) {
          print('   📏 Distance from GPS: ${sourceResult.distanceString}');
        }
        if (sourceResult.selectionReason != null) {
          print('   🎯 Selection reason: ${sourceResult.selectionReason}');
        }
      }

      // Validate source coordinates
      if (sourceCoords == null) {
        if (mounted) Navigator.pop(context);
        _showAlertDialog(
          'Unable to Detect Source Location',
          'Could not determine source location. Please try again or enter source manually.',
        );
        print('❌ Source coordinates are null');
        return;
      }

      if (!_locationService.isValidCoordinate(
        sourceCoords!.latitude, 
        sourceCoords!.longitude
      )) {
        if (mounted) Navigator.pop(context);
        _showAlertDialog(
          'Invalid Source Coordinates',
          'Source coordinates are out of valid range.\nLat: ${sourceCoords!.latitude}\nLng: ${sourceCoords!.longitude}',
        );
        print('❌ Invalid source coordinates: ${sourceCoords!.latitude}, ${sourceCoords!.longitude}');
        return;
      }

      // Get destination coordinates with smart suggestions
      print('🔍 Geocoding destination: ${_destinationController.text.trim()}');
      
      // First try to get multiple suggestions
      List<GeocodingResult> suggestions = [];
      try {
        suggestions = await _geocodingService.getLocationSuggestions(
          _destinationController.text.trim(),
        );
      } catch (e) {
        if (mounted) Navigator.pop(context);
        _showAlertDialog(
          'Destination Location Error',
          'Failed to search for destination: ${e.toString()}',
        );
        print('❌ Destination geocoding error: $e');
        return;
      }
      
      if (suggestions.isEmpty) {
        if (mounted) Navigator.pop(context);
        _showAlertDialog(
          'Destination Not Found',
          'Could not find destination "${_destinationController.text.trim()}". Please try a different location name or be more specific.',
        );
        print('❌ Destination geocoding failed');
        return;
      }
      
      GeocodingResult? destResult;
      
      // If multiple results or distance warning, show smart suggestions
      if (suggestions.length > 1 || suggestions.first.isDistanceWarning) {
        if (mounted) Navigator.pop(context);
        
        // Show suggestions and wait for user selection
        destResult = await _showLocationSuggestions(suggestions);
        if (destResult == null) return; // User cancelled
        
        _showLoadingDialog('Preparing route...');
      } else {
        // Single good result, use it directly
        destResult = suggestions.first;
      }
      
      print('✅ Destination geocoded: ${destResult.displayName}');
      if (destResult.distanceFromUser != null) {
        print('   📏 Distance from GPS: ${destResult.distanceString}');
      }
      if (destResult.selectionReason != null) {
        print('   🎯 Selection reason: ${destResult.selectionReason}');
      }

      // Validate destination coordinates
      if (!_locationService.isValidCoordinate(
        destResult.coordinates.latitude, 
        destResult.coordinates.longitude
      )) {
        if (mounted) Navigator.pop(context);
        _showAlertDialog(
          'Invalid Destination Coordinates',
          'Destination coordinates are out of valid range.\nLat: ${destResult.coordinates.latitude}\nLng: ${destResult.coordinates.longitude}',
        );
        print('❌ Invalid destination coordinates: ${destResult.coordinates.latitude}, ${destResult.coordinates.longitude}');
        return;
      }

      // Debug logging before routing
      print('\n📊 ROUTING REQUEST:');
      print('   SOURCE: ${sourceCoords!.latitude}, ${sourceCoords!.longitude}');
      print('   DESTINATION: ${destResult.coordinates.latitude}, ${destResult.coordinates.longitude}');
      print('   Source Name: $sourceName');
      print('   Destination Name: ${destResult.shortName}');
      
      // Calculate expected distance for validation
      final expectedDistance = _locationService.calculateDistance(
        sourceCoords!.latitude,
        sourceCoords!.longitude,
        destResult.coordinates.latitude,
        destResult.coordinates.longitude,
      );
      print('   Expected straight-line distance: ${expectedDistance.toStringAsFixed(1)} km');
      print('===== ROUTING REQUEST PREPARED =====\n');

      // Navigate to map screen
      if (mounted) {
        Navigator.pop(context); // Close loading dialog
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => MapScreen(
              sourceCoords: sourceCoords!,
              destCoords: destResult!.coordinates,
              sourceName: sourceName,
              destName: destResult!.shortName,
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context);
        _showAlertDialog(
          'Route Generation Error',
          'Unable to generate route. Please check your internet connection or try different locations.\n\nError: ${e.toString()}',
        );
        print('❌ Route generation error: ${e.toString()}');
      }
    }
  }

  void _showAlertDialog(String title, String message) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }
  
  /// Show loading dialog with custom message
  void _showLoadingDialog(String message) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        content: Row(
          children: [
            const CircularProgressIndicator(),
            const SizedBox(width: 16),
            Expanded(child: Text(message)),
          ],
        ),
      ),
    );
  }
  
  /// Show smart location suggestions with draggable bottom sheet
  Future<GeocodingResult?> _showLocationSuggestions(List<GeocodingResult> suggestions) async {
    final controller = DraggableScrollableController();
    
    return await showModalBottomSheet<GeocodingResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext context) {
        return DraggableScrollableSheet(
          controller: controller,
          initialChildSize: 0.35,  // Increased from 0.25
          minChildSize: 0.25,     // Increased from 0.2
          maxChildSize: 0.9,      // Increased from 0.6 for full screen
          builder: (context, scrollController) {
            // Auto-expand if more than 3 results for better UX
            if (suggestions.length > 3) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (controller.isAttached) {
                  controller.animateTo(
                    0.6,
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeOut,
                  );
                }
              });
            }
            
            return LocationSuggestionsWidget(
              suggestions: suggestions,
              searchQuery: _destinationController.text.trim(),
              scrollController: scrollController,
              onLocationSelected: (result) {
                Navigator.of(context).pop(result);
              },
              onDismiss: () {
                Navigator.of(context).pop();
              },
            );
          },
        );
      },
    );
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Icon(Icons.navigation, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 12),
            const Text('WAYZE'),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.history),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const HistoryScreen(),
                ),
              );
            },
            tooltip: 'Route History',
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              _buildHeader(),
              const SizedBox(height: 32),
              
              // Location Status Card
              _buildLocationStatusCard(),
              const SizedBox(height: 24),
              
              // Source Input
              _buildSourceInput(),
              const SizedBox(height: 16),
              
              // Destination Input
              _buildDestinationInput(),
              const SizedBox(height: 24),
              
              // Navigate Button
              _buildNavigateButton(),
              const SizedBox(height: 32),
              
              // Features Grid
              _buildFeaturesGrid(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Smart Traffic Management',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 8),
        Text(
          'AI-powered navigation with real-time traffic intelligence',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ],
    );
  }

  Widget _buildLocationStatusCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Row(
          children: [
            Icon(
              _isLoadingLocation
                  ? Icons.location_searching
                  : _currentPosition != null
                      ? Icons.location_on
                      : Icons.location_off,
              color: _currentPosition != null
                  ? Colors.green
                  : Colors.orange,
              size: 32,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _isLoadingLocation
                        ? 'Getting location...'
                        : _currentPosition != null
                            ? 'Location Active'
                            : 'Location Unavailable',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  if (_locationError != null)
                    Text(
                      _locationError!,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Colors.red,
                          ),
                    ),
                ],
              ),
            ),
            if (!_isLoadingLocation && _currentPosition == null)
              IconButton(
                icon: const Icon(Icons.refresh),
                onPressed: _initializeLocation,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildSourceInput() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Checkbox(
              value: _useCurrentLocation,
              onChanged: (value) {
                setState(() {
                  _useCurrentLocation = value ?? true;
                  if (_useCurrentLocation) {
                    _sourceController.text = 'Current Location';
                  } else {
                    _sourceController.clear();
                  }
                });
              },
            ),
            Text(
              'Use Current Location',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _sourceController,
          enabled: !_useCurrentLocation,
          decoration: InputDecoration(
            labelText: 'Starting Point',
            hintText: 'Enter source location',
            prefixIcon: const Icon(Icons.my_location),
            suffixIcon: !_useCurrentLocation && _sourceController.text.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear),
                    onPressed: () => _sourceController.clear(),
                  )
                : null,
          ),
        ),
      ],
    );
  }

  Widget _buildDestinationInput() {
    return TextField(
      controller: _destinationController,
      decoration: InputDecoration(
        labelText: 'Destination',
        hintText: 'Where do you want to go?',
        prefixIcon: const Icon(Icons.location_on),
        suffixIcon: _destinationController.text.isNotEmpty
            ? IconButton(
                icon: const Icon(Icons.clear),
                onPressed: () => _destinationController.clear(),
              )
            : null,
      ),
      onChanged: (value) => setState(() {}),
      textInputAction: TextInputAction.go,
      onSubmitted: (_) => _navigateToRoute(),
    );
  }

  Widget _buildNavigateButton() {
    return ElevatedButton(
      onPressed: _destinationController.text.trim().isNotEmpty
          ? _navigateToRoute
          : null,
      style: ElevatedButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 18),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: const [
          Icon(Icons.navigation),
          SizedBox(width: 12),
          Text('Find Route'),
        ],
      ),
    );
  }

  Widget _buildFeaturesGrid() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Features',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 16),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.5,
          children: [
            _buildFeatureCard(
              icon: Icons.traffic,
              title: 'Traffic Analysis',
              subtitle: 'Real-time updates',
            ),
            _buildFeatureCard(
              icon: Icons.route,
              title: 'Smart Routes',
              subtitle: 'AI-optimized paths',
            ),
            _buildFeatureCard(
              icon: Icons.speed,
              title: 'ETA Prediction',
              subtitle: 'Accurate timing',
            ),
            _buildFeatureCard(
              icon: Icons.map,
              title: 'Live Navigation',
              subtitle: 'Turn-by-turn',
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildFeatureCard({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 32,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 8),
            Text(
              title,
              style: Theme.of(context).textTheme.titleSmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _sourceController.dispose();
    _destinationController.dispose();
    super.dispose();
  }
}
