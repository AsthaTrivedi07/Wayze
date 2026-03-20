import 'package:flutter/material.dart';

/// KPI Dashboard for government traffic management system
class KpiDashboard
    extends
        StatelessWidget {
  final double? totalDistance;
  final int? estimatedTime;
  final String? trafficLevel;
  final int? routeSegments;

  const KpiDashboard({
    super.key,
    this.totalDistance,
    this.estimatedTime,
    this.trafficLevel,
    this.routeSegments,
  });

  @override
  Widget build(
    BuildContext context,
  ) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(
          24,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'ROUTE ANALYTICS',
              style:
                  Theme.of(
                    context,
                  ).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.5,
                  ),
            ),
            const SizedBox(
              height: 20,
            ),
            if (totalDistance !=
                null) ...[
              Row(
                children: [
                  Expanded(
                    child: _buildKpiCard(
                      'TOTAL DISTANCE',
                      '${totalDistance!.toStringAsFixed(1)} km',
                      Icons.straighten,
                      const Color(
                        0xFF00BCD4,
                      ),
                    ),
                  ),
                  const SizedBox(
                    width: 16,
                  ),
                  Expanded(
                    child: _buildKpiCard(
                      'ESTIMATED TIME',
                      '${estimatedTime ?? 0} min',
                      Icons.access_time,
                      const Color(
                        0xFF4FC3F7,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(
                height: 16,
              ),
              Row(
                children: [
                  Expanded(
                    child: _buildKpiCard(
                      'TRAFFIC LEVEL',
                      trafficLevel ??
                          'Unknown',
                      Icons.traffic,
                      _getTrafficColor(
                        trafficLevel,
                      ),
                    ),
                  ),
                  const SizedBox(
                    width: 16,
                  ),
                  Expanded(
                    child: _buildKpiCard(
                      'ROUTE SEGMENTS',
                      '${routeSegments ?? 0}',
                      Icons.timeline,
                      const Color(
                        0xFF9C27B0,
                      ),
                    ),
                  ),
                ],
              ),
            ] else ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(
                  32,
                ),
                decoration: BoxDecoration(
                  color: const Color(
                    0xFF0E1624,
                  ),
                  borderRadius: BorderRadius.circular(
                    8,
                  ),
                  border: Border.all(
                    color: const Color(
                      0xFF37474F,
                    ),
                    width: 0.5,
                  ),
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.analytics_outlined,
                      size: 48,
                      color: const Color(
                        0xFF78909C,
                      ),
                    ),
                    const SizedBox(
                      height: 16,
                    ),
                    Text(
                      'NO ROUTE DATA',
                      style:
                          Theme.of(
                            context,
                          ).textTheme.titleMedium?.copyWith(
                            color: const Color(
                              0xFF78909C,
                            ),
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                    const SizedBox(
                      height: 8,
                    ),
                    Text(
                      'Generate a route to view analytics',
                      style:
                          Theme.of(
                            context,
                          ).textTheme.bodyMedium?.copyWith(
                            color: const Color(
                              0xFF78909C,
                            ),
                          ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildKpiCard(
    String title,
    String value,
    IconData icon,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.all(
        16,
      ),
      decoration: BoxDecoration(
        color: const Color(
          0xFF0E1624,
        ),
        borderRadius: BorderRadius.circular(
          8,
        ),
        border: Border.all(
          color: const Color(
            0xFF37474F,
          ),
          width: 0.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                icon,
                size: 16,
                color: color,
              ),
              const SizedBox(
                width: 8,
              ),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Color(
                      0xFFB0BEC5,
                    ),
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(
            height: 8,
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Color _getTrafficColor(
    String? level,
  ) {
    switch (level?.toLowerCase()) {
      case 'light':
        return const Color(
          0xFF4CAF50,
        );
      case 'moderate':
        return const Color(
          0xFFFF9800,
        );
      case 'heavy':
        return const Color(
          0xFFFF5252,
        );
      default:
        return const Color(
          0xFF78909C,
        );
    }
  }
}
