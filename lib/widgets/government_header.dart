import 'package:flutter/material.dart';

/// Government-style header for WAYZE Traffic Management System
class GovernmentHeader
    extends
        StatelessWidget {
  final bool routingEngineActive;
  final bool trafficIntelligenceRunning;
  final bool gpsConnected;

  const GovernmentHeader({
    super.key,
    required this.routingEngineActive,
    required this.trafficIntelligenceRunning,
    required this.gpsConnected,
  });

  @override
  Widget build(
    BuildContext context,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 24,
        vertical: 16,
      ),
      decoration: const BoxDecoration(
        color: Color(
          0xFF1A2332,
        ),
        border: Border(
          bottom: BorderSide(
            color: Color(
              0xFF37474F,
            ),
            width: 0.5,
          ),
        ),
      ),
      child: Row(
        children: [
          // WAYZE Logo
          _buildLogo(
            context,
          ),
          const Spacer(),
          // System Status Indicators
          _buildStatusIndicators(),
        ],
      ),
    );
  }

  Widget _buildLogo(
    BuildContext context,
  ) {
    return Row(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: const Color(
              0xFF00BCD4,
            ),
            borderRadius: BorderRadius.circular(
              6,
            ),
          ),
          child: const Icon(
            Icons.route,
            color: Colors.white,
            size: 20,
          ),
        ),
        const SizedBox(
          width: 12,
        ),
        Text(
          'WAYZE',
          style:
              Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
              ),
        ),
      ],
    );
  }

  Widget _buildStatusIndicators() {
    return Row(
      children: [
        _buildStatusIndicator(
          'Routing Engine',
          routingEngineActive,
        ),
        const SizedBox(
          width: 16,
        ),
        _buildStatusIndicator(
          'Traffic Intelligence',
          trafficIntelligenceRunning,
        ),
        const SizedBox(
          width: 16,
        ),
        _buildStatusIndicator(
          'GPS',
          gpsConnected,
        ),
      ],
    );
  }

  Widget _buildStatusIndicator(
    String label,
    bool active,
  ) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: active
                ? const Color(
                    0xFF4CAF50,
                  )
                : const Color(
                    0xFF757575,
                  ),
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(
          width: 6,
        ),
        Text(
          label,
          style: TextStyle(
            color: active
                ? const Color(
                    0xFFE8EAF6,
                  )
                : const Color(
                    0xFF757575,
                  ),
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
