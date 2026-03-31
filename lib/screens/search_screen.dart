import 'package:flutter/material.dart';
import '../services/geocoding_service.dart';

class SearchScreen
    extends
        StatefulWidget {
  const SearchScreen({
    super.key,
  });

  @override
  State<
    SearchScreen
  >
  createState() => _SearchScreenState();
}

class _SearchScreenState
    extends
        State<
          SearchScreen
        > {
  final TextEditingController _searchController = TextEditingController();
  final GeocodingService _geocodingService = GeocodingService();

  List<
    GeocodingResult
  >
  _searchResults = [];
  bool _isSearching = false;
  String _errorMessage = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// Search for places using enhanced geocoding with multiple results
  Future<void> _searchPlaces(String query) async {
    if (query.trim().isEmpty) {
      setState(() {
        _searchResults.clear();
        _errorMessage = '';
      });
      return;
    }

    setState(() {
      _isSearching = true;
      _errorMessage = '';
    });

    try {
      // Use the new multiple suggestions method for better results
      final results = await _geocodingService.getMultipleSuggestions(query);

      setState(() {
        _isSearching = false;
        if (results.isNotEmpty) {
          _searchResults = results;
          _errorMessage = '';
        } else {
          _searchResults.clear();
          _errorMessage = 'No results found for "$query".\nTry being more specific or check spelling.';
        }
      });
    } catch (e) {
      setState(() {
        _isSearching = false;
        _searchResults.clear();
        // Provide user-friendly error messages
        if (e.toString().contains('timed out')) {
          _errorMessage = 'Search timed out. Please check your internet connection and try again.';
        } else if (e.toString().contains('No results found')) {
          _errorMessage = 'No results found for "$query".\nTry being more specific or check spelling.';
        } else {
          _errorMessage = 'Search failed. Please check your internet connection and try again.';
        }
      });
    }
  }

  /// Handle place selection
  void _selectPlace(GeocodingResult result) {
    Navigator.of(context).pop({
      'name': result.shortName,
      'coordinates': result.coordinates,
      'fullName': result.displayName,
    });
  }
  
  /// Get location icon color based on distance
  Color _getLocationIconColor(GeocodingResult result) {
    if (result.isDistanceWarning) return Colors.orange;
    if (result.distanceFromUser == null) return Colors.blue;
    if (result.distanceFromUser! < 5.0) return Colors.green;
    if (result.distanceFromUser! < 25.0) return Colors.blue;
    return Colors.orange;
  }

  @override
  Widget build(
    BuildContext context,
  ) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Search Places',
        ),
        backgroundColor: Theme.of(
          context,
        ).scaffoldBackgroundColor,
        elevation: 0,
      ),
      body: Column(
        children: [
          // Search input
          Padding(
            padding: const EdgeInsets.all(
              16,
            ),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                labelText: 'Search for a place',
                hintText: 'e.g., Gorakhpur, New York, Paris',
                prefixIcon: const Icon(
                  Icons.search,
                ),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(
                          Icons.clear,
                        ),
                        onPressed: () {
                          _searchController.clear();
                          setState(
                            () {
                              _searchResults.clear();
                              _errorMessage = '';
                            },
                          );
                        },
                      )
                    : null,
                border: const OutlineInputBorder(),
              ),
              onChanged:
                  (
                    value,
                  ) {
                    setState(
                      () {},
                    );
                    // Debounce search
                    Future.delayed(
                      const Duration(
                        milliseconds: 500,
                      ),
                      () {
                        if (_searchController.text ==
                            value) {
                          _searchPlaces(
                            value,
                          );
                        }
                      },
                    );
                  },
              onSubmitted: _searchPlaces,
            ),
          ),

          // Search results
          Expanded(
            child: _buildSearchResults(),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchResults() {
    if (_isSearching) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(),
            SizedBox(
              height: 16,
            ),
            Text(
              'Searching places...',
            ),
          ],
        ),
      );
    }

    if (_errorMessage.isNotEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.error_outline,
              size: 64,
              color: Colors.grey[600],
            ),
            const SizedBox(
              height: 16,
            ),
            Text(
              _errorMessage,
              style: TextStyle(
                color: Colors.grey[600],
                fontSize: 16,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(
              height: 16,
            ),
            ElevatedButton(
              onPressed: () => _searchPlaces(
                _searchController.text,
              ),
              child: const Text(
                'Retry',
              ),
            ),
          ],
        ),
      );
    }

    if (_searchResults.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.location_searching,
              size: 64,
              color: Colors.grey[600],
            ),
            const SizedBox(
              height: 16,
            ),
            Text(
              'Search for places worldwide',
              style: TextStyle(
                color: Colors.grey[600],
                fontSize: 16,
              ),
            ),
            const SizedBox(
              height: 8,
            ),
            Text(
              'Using OpenStreetMap data',
              style: TextStyle(
                color: Colors.grey[500],
                fontSize: 12,
              ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      itemCount: _searchResults.length,
      itemBuilder:
          (
            context,
            index,
          ) {
            final result = _searchResults[index];
            return Card(
              margin: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 4,
              ),
              child: ListTile(
                leading: Icon(
                  Icons.location_on,
                  color: _getLocationIconColor(result),
                ),
                title: Text(result.shortName),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      result.displayName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (result.distanceFromUser != null) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Text(
                            result.qualityIndicator,
                            style: const TextStyle(fontSize: 12),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            result.distanceString,
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey[600],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
                trailing: const Icon(
                  Icons.arrow_forward_ios,
                  size: 16,
                ),
                onTap: () => _selectPlace(result),
              ),
            );
          },
    );
  }
}
