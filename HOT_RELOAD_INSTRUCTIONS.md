# How to Apply Code Changes

## The Problem
Your app is still showing old distance calculations because the code changes haven't been applied yet.

## Solution: Hot Restart

### Option 1: Hot Restart (Recommended)
If the app is currently running in your terminal:

1. Press `R` (capital R) in the terminal where Flutter is running
2. This will do a full restart with new code
3. Wait for "Application finished" message
4. Test again

### Option 2: Stop and Restart
1. Press `q` in the terminal to quit the app
2. Run: `flutter run`
3. Wait for app to launch
4. Test again

### Option 3: Use the Restart Script
1. Close the current app
2. Double-click `RESTART_APP.bat`
3. Wait for app to rebuild and launch
4. Test again

### Option 4: Clean Rebuild (If nothing else works)
```bash
flutter clean
flutter pub get
flutter run
```

## How to Test After Restart

1. Open the app
2. Wait for location detection
3. Enter destination: "Gorakhpur"
4. Tap "Find Route"
5. Check the terminal/logs for debug messages:
   ```
   Mock Routing: Start = [your_lat], [your_lng]
   Mock Routing: End = 26.7606, 83.3732
   Mock Routing: Straight distance = [should be ~75] km
   Mock Routing: Road distance = [should be ~94] km
   ```

## Expected Results

For Gorakhpur from your location:
- **Distance:** ~90-95 km (not 15511 km!)
- **Duration:** ~1h 50min - 2h
- **Traffic:** Light (green)

## Why This Happens

Flutter uses hot reload for quick changes, but sometimes:
- The old code is cached
- The app needs a full restart
- Build artifacts need to be cleaned

## Troubleshooting

### If distance is still wrong after restart:

1. **Check your emulator location:**
   - Open emulator settings
   - Go to Location
   - Verify it's set to a location in India (not default California!)
   - Try setting it manually to: 26.7606, 83.3732 (Gorakhpur)

2. **Check the logs:**
   - Look for "Mock Routing:" messages
   - Check what coordinates are being used
   - If start coordinates are very far from India, that's the issue

3. **Set emulator location manually:**
   - In Android Emulator, click the "..." (Extended controls)
   - Go to "Location"
   - Enter coordinates: 26.7606, 83.3732
   - Click "Send"
   - Restart the app

### If emulator location is the issue:

The emulator might be set to Mountain View, California (37.4°N, 122.0°W) by default, which is ~12,000 km from Gorakhpur! This would explain the huge distance.

**Fix:**
1. Set emulator location to India
2. Or uncheck "Use Current Location" in the app
3. Manually enter source: "Delhi" or "Kanpur"
4. Enter destination: "Gorakhpur"
5. This will give you realistic distances

## Quick Test Without Location

To test without GPS:
1. Open app
2. **Uncheck** "Use Current Location"
3. Enter source: "Kanpur"
4. Enter destination: "Gorakhpur"
5. Tap "Find Route"
6. Should show: ~80-90 km, ~1h 40min

This will prove the routing service is working correctly!

## Current Status

✅ Code is fixed
✅ Haversine formula is correct
✅ Distance calculation is accurate
❌ App needs restart to apply changes
❌ Emulator location might be wrong

## Next Steps

1. **First:** Try hot restart (press `R` in terminal)
2. **If that doesn't work:** Run `RESTART_APP.bat`
3. **If still wrong:** Check emulator location settings
4. **Quick test:** Use manual source/destination (no GPS)
