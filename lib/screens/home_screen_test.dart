import 'package:flutter/material.dart';
import '../widgets/government_header.dart';

class HomeScreenTest
    extends
        StatefulWidget {
  const HomeScreenTest({
    super.key,
  });

  @override
  State<
    HomeScreenTest
  >
  createState() => _HomeScreenTestState();
}

class _HomeScreenTestState
    extends
        State<
          HomeScreenTest
        > {
  @override
  Widget build(
    BuildContext context,
  ) {
    return Scaffold(
      backgroundColor: const Color(
        0xFF0E1624,
      ),
      body: Column(
        children: [
          GovernmentHeader(
            routingEngineActive: true,
            trafficIntelligenceRunning: true,
            gpsConnected: false,
          ),
          Expanded(
            child: Center(
              child: Text(
                'WAYZE - Government Traffic Management System',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
