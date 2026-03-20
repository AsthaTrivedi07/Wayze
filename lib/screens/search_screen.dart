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

  /// Search for places using OpenStreetMap Nominatim
  Future<
    void
  >
  _searchPlaces(
    String query,
  ) async {
    if (query.trim().isEmpty) {
      setState(
        () {
          _searchResults.clear();
          _errorMessage = '';
        },
      );
      return;
    }

    setState(
      () {
        _isSearching = true;
        _errorMessage = '';
      },
    );

    try {
      final result = await _geocodingService.searchPlace(
        query,
      );

      setState(
        () {
          _isSearching = false;
          if (result !=
              null) {
            _searchResults = [
              result,
            ];
            _errorMessage = '';
          } else {
            _searchResults.clear();
            _errorMessage = 'No results found for "$query"';
          }
        },
      );
    } catch (
      e
    ) {
      setState(
        () {
          _isSearching = false;
          _searchResults.clear();
          _errorMessage = 'Search failed: ${e.toString()}';
        },
      );
    }
  }

  /// Handle place selection
  void _selectPlace(
    GeocodingResult result,
  ) {
    Navigator.of(
      context,
    ).pop(
      {
        'name': result.shortName,
        'coordinates': result.coordinates,
        'fullName': result.displayName,
      },
    );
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
                leading: const Icon(
                  Icons.location_on,
                  color: Colors.red,
                ),
                title: Text(
                  result.shortName,
                ),
                subtitle: Text(
                  result.displayName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: const Icon(
                  Icons.arrow_forward_ios,
                  size: 16,
                ),
                onTap: () => _selectPlace(
                  result,
                ),
              ),
            );
          },
    );
  }
}
