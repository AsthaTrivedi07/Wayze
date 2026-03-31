import 'package:latlong2/latlong.dart';
import 'lib/services/routing_service.dart';

void main() async {
  print('🧪 Testing OSRM Routing Service...');
  
  final routingService = RoutingService();
  
  // Test route: Delhi to Agra (should be a good test route)
  final start = LatLng(28.6139, 77.2090); // Delhi
  final end = LatLng(27.1767, 78.0081);   // Agra
  
  print('\n📍 Testing route: Delhi → Agra');
  print('   Start: ${start.latitude}, ${start.longitude}');
  print('   End: ${end.latitude}, ${end.longitude}');
  
  try {
    final route = await routingService.getRoute(start, end);
    
    if (route != null) {
      print('\n✅ OSRM Routing Test PASSED!');
      print('📊 Route Details:');
      print('   Points: ${route.coordinates.length}');
      print('   Distance: ${route.formattedDistance}');
      print('   Duration: ${route.formattedDuration}');
      print('   Navigation steps: ${route.navigationSteps.length}');
      
      // Validate route quality
      if (route.coordinates.length > 100) {
        print('✅ Route quality: GOOD (${route.coordinates.length} points - follows roads)');
      } else if (route.coordinates.length > 10) {
        print('⚠️  Route quality: MODERATE (${route.coordinates.length} points)');
      } else {
        print('❌ Route quality: POOR (${route.coordinates.length} points - likely straight line)');
      }
      
      // Test route segmentation
      print('\n🔧 Testing route segmentation...');
      final segments = routingService.generateRouteSegments(route);
      print('✅ Generated ${segments.length} segments');
      
      // Test AI traffic assignment
      print('\n🤖 Testing AI traffic assignment...');
      final segmentsWithTraffic = routingService.applyAITrafficToSegments(segments);
      print('✅ Applied AI traffic to ${segmentsWithTraffic.length} segments');
      
      // Show traffic distribution
      final lowCount = segmentsWithTraffic.where((s) => s.traffic.name == 'low').length;
      final mediumCount = segmentsWithTraffic.where((s) => s.traffic.name == 'medium').length;
      final highCount = segmentsWithTraffic.where((s) => s.traffic.name == 'high').length;
      
      print('📈 Traffic Distribution:');
      print('   Low: $lowCount (${(lowCount/segmentsWithTraffic.length*100).toStringAsFixed(1)}%)');
      print('   Medium: $mediumCount (${(mediumCount/segmentsWithTraffic.length*100).toStringAsFixed(1)}%)');
      print('   High: $highCount (${(highCount/segmentsWithTraffic.length*100).toStringAsFixed(1)}%)');
      
    } else {
      print('❌ OSRM Routing Test FAILED - No route returned');
    }
    
  } catch (e) {
    print('❌ OSRM Routing Test FAILED - Exception: $e');
  }
}