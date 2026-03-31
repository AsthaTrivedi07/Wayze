import 'dart:io';
import 'dart:convert';

// Standalone OSRM test without Flutter dependencies
void main() async {
  print('🧪 Testing OSRM API Integration...');
  
  // Test coordinates: Delhi to Agra
  final startLat = 28.6139;
  final startLng = 77.2090;
  final endLat = 27.1767;
  final endLng = 78.0081;
  
  print('\n📍 Testing route: Delhi → Agra');
  print('   Start: $startLat, $startLng');
  print('   End: $endLat, $endLng');
  
  try {
    // Create HTTP client
    final client = HttpClient();
    
    // Build OSRM URL with polyline geometry
    final url = 'router.project-osrm.org';
    final path = '/route/v1/driving/$startLng,$startLat;$endLng,$endLat?overview=full&geometries=polyline&steps=true';
    
    print('\n🌐 Making OSRM API request...');
    print('URL: https://$url$path');
    
    // Make request
    final request = await client.getUrl(Uri.https(url, path));
    final response = await request.close();
    
    print('✅ Response Status: ${response.statusCode}');
    
    if (response.statusCode == 200) {
      // Read response
      final responseBody = await response.transform(utf8.decoder).join();
      print('📦 Response length: ${responseBody.length} characters');
      
      // Parse JSON
      final jsonData = json.decode(responseBody);
      
      if (jsonData['code'] == 'Ok' && jsonData['routes'] != null && jsonData['routes'].isNotEmpty) {
        final route = jsonData['routes'][0];
        final geometry = route['geometry'];
        final distance = route['distance'];
        final duration = route['duration'];
        
        print('\n🎯 ROUTE INFORMATION:');
        print('   Distance: ${(distance / 1000).toStringAsFixed(1)} km');
        print('   Duration: ${(duration / 60).toStringAsFixed(0)} minutes');
        print('   Geometry: ${geometry.substring(0, 50)}...');
        
        // Analyze geometry quality
        final geometryLength = geometry.length;
        print('   Geometry length: $geometryLength characters');
        
        if (geometryLength > 1000) {
          print('✅ Route quality: EXCELLENT (very detailed geometry)');
        } else if (geometryLength > 500) {
          print('✅ Route quality: GOOD (detailed geometry)');
        } else if (geometryLength > 100) {
          print('⚠️  Route quality: MODERATE (basic geometry)');
        } else {
          print('❌ Route quality: POOR (minimal geometry)');
        }
        
        // Check navigation steps
        final legs = route['legs'] as List? ?? [];
        int totalSteps = 0;
        for (final leg in legs) {
          final steps = leg['steps'] as List? ?? [];
          totalSteps += steps.length;
        }
        
        print('   Navigation steps: $totalSteps');
        
        if (totalSteps > 10) {
          print('✅ Navigation: DETAILED turn-by-turn instructions');
        } else if (totalSteps > 5) {
          print('⚠️  Navigation: BASIC instructions');
        } else {
          print('❌ Navigation: MINIMAL instructions');
        }
        
        print('\n✅ OSRM API Test PASSED - Full routing functionality confirmed');
        
      } else {
        print('❌ OSRM API Error: ${jsonData['code']} - ${jsonData['message'] ?? 'No routes found'}');
      }
      
    } else {
      print('❌ OSRM API Error: ${response.statusCode}');
    }
    
    client.close();
    
  } catch (e) {
    print('❌ Test FAILED - Exception: $e');
  }
}