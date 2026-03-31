import 'package:flutter/material.dart';
import '../services/geocoding_service.dart';

/// Smart location suggestions widget to replace blocking popups
class LocationSuggestionsWidget extends StatelessWidget {
  final List<GeocodingResult> suggestions;
  final Function(GeocodingResult) onLocationSelected;
  final VoidCallback onDismiss;
  final String searchQuery;
  final ScrollController scrollController;

  const LocationSuggestionsWidget({
    super.key,
    required this.suggestions,
    required this.onLocationSelected,
    required this.onDismiss,
    required this.searchQuery,
    required this.scrollController,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF1A2332),
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(16),
          topRight: Radius.circular(16),
        ),
        border: Border.all(color: const Color(0xFF37474F), width: 0.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.3),
            blurRadius: 8,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Column(
        children: [
          // Drag handle
          _buildDragHandle(),
          
          // Header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: const BoxDecoration(
              border: Border(
                bottom: BorderSide(color: Color(0xFF37474F), width: 0.5),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.location_searching,
                  color: Colors.orange,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Multiple locations found',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: onDismiss,
                  icon: const Icon(Icons.close, size: 18),
                  color: Colors.grey[400],
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
              ],
            ),
          ),
          
          // Suggestions list with proper expansion
          Expanded(
            child: ListView.builder(
              controller: scrollController,
              itemCount: suggestions.length,
              itemBuilder: (context, index) {
                final suggestion = suggestions[index];
                return Column(
                  children: [
                    _buildSuggestionTile(context, suggestion),
                    if (index < suggestions.length - 1)
                      const Divider(
                        height: 1,
                        color: Color(0xFF37474F),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  /// Build drag handle for better UX
  Widget _buildDragHandle() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Center(
        child: Container(
          width: 40,
          height: 4,
          decoration: BoxDecoration(
            color: Colors.grey[400],
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      ),
    );
  }

  Widget _buildSuggestionTile(BuildContext context, GeocodingResult suggestion) {
    final distanceText = suggestion.distanceFromUser != null
        ? '${suggestion.distanceFromUser!.toStringAsFixed(1)} km away'
        : null;
    
    final isDistant = suggestion.isDistanceWarning;
    
    return InkWell(
      onTap: () => onLocationSelected(suggestion),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            // Location icon with distance-based color
            Icon(
              Icons.location_on,
              color: _getLocationIconColor(suggestion),
              size: 20,
            ),
            const SizedBox(width: 12),
            
            // Location details
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    suggestion.shortName,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w500,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _formatAddress(suggestion.address),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Colors.grey[400],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (distanceText != null) ...[
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Icon(
                          Icons.straighten,
                          size: 12,
                          color: isDistant ? Colors.orange : Colors.grey[400],
                        ),
                        const SizedBox(width: 4),
                        Text(
                          distanceText,
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: isDistant ? Colors.orange : Colors.grey[400],
                            fontSize: 11,
                          ),
                        ),
                        if (isDistant) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.orange.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              'Far',
                              style: TextStyle(
                                color: Colors.orange,
                                fontSize: 10,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ],
              ),
            ),
            
            // Selection arrow
            Icon(
              Icons.arrow_forward_ios,
              size: 14,
              color: Colors.grey[400],
            ),
          ],
        ),
      ),
    );
  }

  Color _getLocationIconColor(GeocodingResult result) {
    if (result.isDistanceWarning) return Colors.orange;
    if (result.distanceFromUser == null) return Colors.blue;
    if (result.distanceFromUser! < 5.0) return Colors.green;
    if (result.distanceFromUser! < 25.0) return Colors.blue;
    return Colors.orange;
  }

  String _formatAddress(Map<String, String> address) {
    final parts = <String>[];
    if (address['city']?.isNotEmpty == true) parts.add(address['city']!);
    if (address['state']?.isNotEmpty == true) parts.add(address['state']!);
    if (parts.isEmpty && address['country']?.isNotEmpty == true) {
      parts.add(address['country']!);
    }
    return parts.join(', ');
  }
}

/// Inline suggestion widget for single distant location
class InlineLocationSuggestion extends StatelessWidget {
  final GeocodingResult suggestion;
  final String originalQuery;
  final VoidCallback onAccept;
  final VoidCallback onDismiss;

  const InlineLocationSuggestion({
    super.key,
    required this.suggestion,
    required this.originalQuery,
    required this.onAccept,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.orange.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.orange.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(
            Icons.info_outline,
            color: Colors.orange,
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Did you mean "${suggestion.shortName}"?',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w500,
                    color: Colors.orange,
                  ),
                ),
                Text(
                  '${suggestion.distanceFromUser?.toStringAsFixed(1)} km away',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Colors.grey[400],
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: onAccept,
            style: TextButton.styleFrom(
              foregroundColor: Colors.orange,
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
            child: const Text('Yes', style: TextStyle(fontSize: 12)),
          ),
          IconButton(
            onPressed: onDismiss,
            icon: const Icon(Icons.close, size: 16),
            color: Colors.grey[400],
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
          ),
        ],
      ),
    );
  }
}