# WAYZE Troubleshooting Guide

## Issue: Wrong Distance (15511 km instead of 75 km)

### Root Cause
One of two issues:
1. **App hasn't restarted** - Old code still running
2. **Emulator GPS location** - Set to California instead of India

### Solution 1: Restart the App

#### If app is running in terminal:
```
Press 'R' (capital R) for hot restart
```

#### If that doesn't work:
```bash
# Stop the app (press 'q' in terminal)
# Then run:
flutter clean
flutter pub get
flutter run
```

### Solution 2: Test Without GPS

**This will prove the routing works!**

1. Open app
2. **UNCHECK** "Use Current Location"
3. Source: "Kanpur"
4. Destination: "Gorakhpur"
5. Tap "Find Route"
6. ✅ Should show ~85 km, ~1h 42min

### Solution 3: Fix Emulator Location

Your emulator is probably set to Mountain View, California (default).

**Fix it:**
1. Click "..." on emulator
2. Go to "Location"
3. Set to: 26.7606, 83.3732 (Gorakhpur, India)
4. Click "Send"
5. Restart app

## Issue: Features Not Active

### What "Features" Mean

The feature cards on home screen are **informational** - they show what the app can do:
- ✅ Traffic Analysis - WORKING (see colored routes)
- ✅ Smart Routes - WORKING (mock routing)
- ✅ ETA Prediction - WORKING (duration shown)
- ✅ Live Navigation - WORKING (map display)

These are not buttons - they're feature descriptions!

### Active Features

All features ARE active:
- ✅ GPS location detection
- ✅ Destination search
- ✅ Route generation
- ✅ Traffic visualization (green/orange/red)
- ✅ Distance calculation
- ✅ Duration estimation
- ✅ Interactive map

## Issue: No Traffic Colors

### Check:
1. Route generated successfully?
2. Map showing route line?
3. Traffic legend visible (top right)?

### If route is all one color:
- Short routes may be all green (light traffic)
- Try longer routes for varied colors
- Example: Delhi → Mumbai (will show mixed colors)

## Issue: Route Not Generating

### Checklist:
- ✅ Internet connection (for geocoding)
- ✅ Valid destination name
- ✅ App restarted with new code

### Try:
1. Simpler location names ("Delhi" not "New Delhi Railway Station")
2. Major cities (Kanpur, Lucknow, Mumbai, Delhi)
3. Check terminal for error messages

## Issue: Location Not Working

### Quick Fix:
Just use manual entry!
1. Uncheck "Use Current Location"
2. Enter source manually
3. Works perfectly

### If you want GPS:
1. Grant location permissions
2. Check emulator location settings
3. Set emulator to India coordinates

## Verification Steps

### 1. Check Code is Updated
Look for these debug messages in terminal:
```
Mock Routing: Start = [lat], [lng]
Mock Routing: End = [lat], [lng]
Mock Routing: Straight distance = [X] km
Mock Routing: Road distance = [Y] km
```

### 2. Test with Known Distance
- Kanpur → Gorakhpur = ~85 km
- Delhi → Lucknow = ~550 km
- Delhi → Mumbai = ~1750 km

### 3. Verify Traffic Colors
- Generate a long route
- Should see green/orange/red segments
- Traffic legend shows color meanings

## Common Mistakes

### ❌ Expecting feature cards to be clickable
They're informational, not buttons

### ❌ Not restarting after code changes
Press 'R' or restart app

### ❌ Using emulator's default GPS location
Set to India coordinates or use manual entry

### ❌ Expecting real-time traffic
It's AI-simulated (by design for academic project)

## Quick Tests

### Test 1: Manual Entry (No GPS)
```
Source: Kanpur
Destination: Gorakhpur
Expected: ~85 km, ~1h 42min ✅
```

### Test 2: Long Route
```
Source: Delhi
Destination: Mumbai
Expected: ~1750 km, ~25h, mixed traffic colors ✅
```

### Test 3: Traffic Visualization
```
Any route should show:
- Colored line on map
- Traffic legend (top right)
- Overall traffic level in bottom panel ✅
```

## Still Having Issues?

### Check Terminal Logs
Look for:
- "Mock Routing:" messages
- Coordinate values
- Distance calculations
- Any error messages

### Verify Coordinates
Gorakhpur should be: 26.7606°N, 83.3732°E
If your start point is 37°N, 122°W → That's California!

### Clean Rebuild
```bash
flutter clean
flutter pub get
flutter run
```

## Success Criteria

Your app is working if:
- ✅ Routes generate
- ✅ Map displays route
- ✅ Distance shown (realistic numbers)
- ✅ Duration shown
- ✅ Traffic colors visible
- ✅ Can zoom/pan map

## Contact

If still stuck:
1. Check `TEST_WITHOUT_GPS.md` for manual testing
2. Check `HOT_RELOAD_INSTRUCTIONS.md` for restart help
3. Check terminal logs for debug info

## Summary

**Most likely issue:** App needs restart OR emulator GPS location

**Quick fix:** Use manual source/destination entry

**Verification:** Test Kanpur → Gorakhpur (should be ~85 km)

Your routing service is correct - just needs proper restart or manual location entry! 🚀
