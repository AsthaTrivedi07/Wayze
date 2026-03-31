import 'package:flutter/material.dart';
import '../services/intelligent_rerouting_service.dart';

/// Traffic Alert Banner Widget
/// Shows when heavy traffic is detected ahead
class TrafficAlertBanner extends StatelessWidget {
  final TrafficSeverityAnalysis trafficAnalysis;
  final VoidCallback? onDismiss;
  final VoidCallback? onReroute;
  final bool showRerouteButton;

  const TrafficAlertBanner({
    super.key,
    required this.trafficAnalysis,
    this.onDismiss,
    this.onReroute,
    this.showRerouteButton = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.red.shade100,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.red.shade300),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(
                  Icons.warning,
                  color: Colors.red.shade700,
                  size: 24,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Heavy Traffic Ahead',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          color: Colors.red.shade800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '+${trafficAnalysis.estimatedDelayMinutes.toStringAsFixed(0)} min delay • ${trafficAnalysis.severityDescription}',
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.red.shade700,
                        ),
                      ),
                    ],
                  ),
                ),
                if (onDismiss != null)
                  IconButton(
                    icon: Icon(Icons.close, color: Colors.red.shade600),
                    onPressed: onDismiss,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
              ],
            ),
            if (showRerouteButton && onReroute != null) ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: onReroute,
                  icon: const Icon(Icons.alt_route),
                  label: const Text('Find Better Route'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Rerouting Suggestion Dialog
/// Shows when alternative route is available
class ReroutingSuggestionDialog extends StatelessWidget {
  final ReroutingAnalysis analysis;
  final VoidCallback onAccept;
  final VoidCallback onDecline;

  const ReroutingSuggestionDialog({
    super.key,
    required this.analysis,
    required this.onAccept,
    required this.onDecline,
  });

  @override
  Widget build(BuildContext context) {
    final recommendation = analysis.recommendation!;
    final comparison = analysis.routeComparison!;
    
    return AlertDialog(
      title: Row(
        children: [
          Icon(
            Icons.alt_route,
            color: Colors.blue.shade700,
          ),
          const SizedBox(width: 8),
          const Text('Better Route Found'),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'We found a faster route that saves ${recommendation.timeSavingMinutes.toStringAsFixed(0)} minutes.',
            style: const TextStyle(fontSize: 16),
          ),
          const SizedBox(height: 16),
          _buildRouteComparison(comparison),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.blue.shade50,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.blue.shade200),
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline, color: Colors.blue.shade700, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    recommendation.reason,
                    style: TextStyle(
                      color: Colors.blue.shade800,
                      fontSize: 14,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: onDecline,
          child: const Text('Keep Current Route'),
        ),
        ElevatedButton(
          onPressed: onAccept,
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.blue,
            foregroundColor: Colors.white,
          ),
          child: const Text('Use Better Route'),
        ),
      ],
    );
  }

  Widget _buildRouteComparison(RouteComparison comparison) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Column(
        children: [
          _buildRouteRow(
            'Current Route',
            '${comparison.currentRouteTimeMinutes.toStringAsFixed(0)} min',
            '${comparison.currentRouteDistanceKm.toStringAsFixed(1)} km',
            Colors.orange,
            Icons.route,
          ),
          const SizedBox(height: 8),
          _buildRouteRow(
            'Alternative Route',
            '${comparison.alternativeRouteTimeMinutes.toStringAsFixed(0)} min',
            '${comparison.alternativeRouteDistanceKm.toStringAsFixed(1)} km',
            Colors.green,
            Icons.alt_route,
          ),
        ],
      ),
    );
  }

  Widget _buildRouteRow(
    String label,
    String time,
    String distance,
    Color color,
    IconData icon,
  ) {
    return Row(
      children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontWeight: FontWeight.w500,
              color: color,
            ),
          ),
        ),
        Text(
          time,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        const SizedBox(width: 8),
        Text(
          distance,
          style: TextStyle(
            fontSize: 12,
            color: Colors.grey.shade600,
          ),
        ),
      ],
    );
  }
}

/// Rerouting Progress Indicator
/// Shows when calculating alternative route
class ReroutingProgressIndicator extends StatelessWidget {
  final String message;

  const ReroutingProgressIndicator({
    super.key,
    this.message = 'Finding better route...',
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.blue.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.blue.shade200),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(Colors.blue.shade700),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: Colors.blue.shade800,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Traffic Delay Indicator
/// Shows estimated delay in navigation panel
class TrafficDelayIndicator extends StatelessWidget {
  final double delayMinutes;
  final bool isVisible;

  const TrafficDelayIndicator({
    super.key,
    required this.delayMinutes,
    this.isVisible = true,
  });

  @override
  Widget build(BuildContext context) {
    if (!isVisible || delayMinutes <= 0) {
      return const SizedBox.shrink();
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.red.shade100,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.red.shade300),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.schedule,
            size: 16,
            color: Colors.red.shade700,
          ),
          const SizedBox(width: 4),
          Text(
            '+${delayMinutes.toStringAsFixed(0)}m',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: Colors.red.shade800,
            ),
          ),
        ],
      ),
    );
  }
}

/// Rerouting Animation Overlay
/// Shows animated indicator during rerouting
class ReroutingAnimationOverlay extends StatefulWidget {
  final bool isVisible;
  final String message;

  const ReroutingAnimationOverlay({
    super.key,
    required this.isVisible,
    this.message = 'Switching to better route...',
  });

  @override
  State<ReroutingAnimationOverlay> createState() => _ReroutingAnimationOverlayState();
}

class _ReroutingAnimationOverlayState extends State<ReroutingAnimationOverlay>
    with TickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  late Animation<double> _opacityAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    );

    _scaleAnimation = Tween<double>(
      begin: 0.8,
      end: 1.2,
    ).animate(CurvedAnimation(
      parent: _controller,
      curve: Curves.easeInOut,
    ));

    _opacityAnimation = Tween<double>(
      begin: 0.3,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _controller,
      curve: Curves.easeInOut,
    ));

    if (widget.isVisible) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(ReroutingAnimationOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isVisible && !oldWidget.isVisible) {
      _controller.repeat(reverse: true);
    } else if (!widget.isVisible && oldWidget.isVisible) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.isVisible) {
      return const SizedBox.shrink();
    }

    return Positioned.fill(
      child: Container(
        color: Colors.black.withValues(alpha: 0.3),
        child: Center(
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, child) {
              return Transform.scale(
                scale: _scaleAnimation.value,
                child: Opacity(
                  opacity: _opacityAnimation.value,
                  child: Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.2),
                          blurRadius: 16,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.alt_route,
                          size: 48,
                          color: Colors.blue.shade700,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          widget.message,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}