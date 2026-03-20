import 'package:flutter/material.dart';
import '../models/route_history.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // Mock data for demonstration
    // In production, this would come from local storage or database
    final List<RouteHistoryItem> routeHistory = [];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Route History'),
      ),
      body: routeHistory.isEmpty
          ? _buildEmptyState()
          : _buildHistoryList(routeHistory),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.history,
            size: 64,
            color: Colors.grey[600],
          ),
          const SizedBox(height: 16),
          Text(
            'No route history yet',
            style: TextStyle(
              color: Colors.grey[600],
              fontSize: 18,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Your searched routes will appear here',
            style: TextStyle(
              color: Colors.grey[500],
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryList(List<RouteHistoryItem> routeHistory) {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: routeHistory.length,
      itemBuilder: (context, index) {
        final route = routeHistory[routeHistory.length - 1 - index];
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: ListTile(
            contentPadding: const EdgeInsets.all(16),
            leading: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: _getTrafficColor(route.trafficLevel).withOpacity(0.2),
                borderRadius: BorderRadius.circular(24),
              ),
              child: Icon(
                Icons.route,
                color: _getTrafficColor(route.trafficLevel),
              ),
            ),
            title: Row(
              children: [
                Expanded(
                  child: Text(
                    route.sourceName,
                    style: const TextStyle(fontWeight: FontWeight.w500),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const Icon(Icons.arrow_forward, size: 16),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    route.destinationName,
                    style: const TextStyle(fontWeight: FontWeight.w500),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 8),
                Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: _getTrafficColor(route.trafficLevel),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      route.trafficLevel.displayName,
                      style: TextStyle(
                        color: _getTrafficColor(route.trafficLevel),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      route.formattedDistance,
                      style: const TextStyle(fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  route.formattedDate,
                  style: TextStyle(
                    color: Colors.grey[600],
                    fontSize: 12,
                  ),
                ),
              ],
            ),
            trailing: const Icon(Icons.replay, color: Colors.teal),
            onTap: () {
              // TODO: Implement route replay
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Route replay coming soon!'),
                ),
              );
            },
          ),
        );
      },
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
}
