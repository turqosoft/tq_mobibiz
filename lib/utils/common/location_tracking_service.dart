import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart';


class LocationTrackingService {
  static final LocationTrackingService _instance =
  LocationTrackingService._internal();

  factory LocationTrackingService() => _instance;

  LocationTrackingService._internal();

  StreamSubscription<Position>? _positionSubscription;

  Future<void> Function(
      double latitude,
      double longitude,
      String dateTime,
      )? onLocationCaptured;

  bool _isRunning = false;
  bool Function()? _canCapture;
  DateTime? _lastCapturedTime;

  bool get isRunning => _isRunning;

  // ============================================================
  // CHECK LOCATION SERVICE + PERMISSIONS
  // ============================================================

  Future<bool> ensureLocationReady(
      BuildContext context,
      ) async {
    // ----------------------------------------------------------
    // 1. Check whether device Location is ON
    // ----------------------------------------------------------

    bool serviceEnabled =
    await Geolocator.isLocationServiceEnabled();

    if (!serviceEnabled) {
      debugPrint(
        'LocationTracking: device location is OFF',
      );

      if (!context.mounted) {
        return false;
      }

      final openSettings = await _showLocationOffDialog(
        context,
      );

      if (!openSettings) {
        return false;
      }

      await Geolocator.openLocationSettings();

      // --------------------------------------------------------
      // Check again after returning from Location Settings
      // --------------------------------------------------------

      serviceEnabled =
      await Geolocator.isLocationServiceEnabled();

      if (!serviceEnabled) {
        debugPrint(
          'LocationTracking: device location '
              'is still OFF',
        );

        return false;
      }
    }

    // ----------------------------------------------------------
    // 2. Check current permission
    // ----------------------------------------------------------

    LocationPermission permission =
    await Geolocator.checkPermission();

    debugPrint(
      'LocationTracking: initial permission = $permission',
    );

    // ----------------------------------------------------------
    // 3. Request normal location permission
    // ----------------------------------------------------------

    if (permission == LocationPermission.denied) {
      permission =
      await Geolocator.requestPermission();

      debugPrint(
        'LocationTracking: permission after request = '
            '$permission',
      );

      if (permission == LocationPermission.denied) {
        return false;
      }
    }

    // ----------------------------------------------------------
    // 4. Permanently denied
    // ----------------------------------------------------------

    if (permission ==
        LocationPermission.deniedForever) {
      debugPrint(
        'LocationTracking: permission permanently denied',
      );

      if (!context.mounted) {
        return false;
      }

      final openSettings =
      await _showPermissionDeniedDialog(
        context,
      );

      if (!openSettings) {
        return false;
      }

      await Geolocator.openAppSettings();

      // Check again after returning
      permission =
      await Geolocator.checkPermission();

      if (permission ==
          LocationPermission.deniedForever) {
        return false;
      }
    }

    // ----------------------------------------------------------
    // 5. IMPORTANT:
    // User selected "While using the app"
    // ----------------------------------------------------------

    if (permission ==
        LocationPermission.whileInUse) {
      debugPrint(
        'LocationTracking: user selected '
            'While using the app',
      );

      if (!context.mounted) {
        return false;
      }

      final openSettings =
      await _showBackgroundLocationDialog(
        context,
      );

      if (!openSettings) {
        return false;
      }

      // --------------------------------------------------------
      // Open MobiBiz application settings
      //
      // User must select:
      //
      // Location
      //     ↓
      // Allow all the time
      // --------------------------------------------------------

      await Geolocator.openAppSettings();

      // --------------------------------------------------------
      // Check permission after returning
      // --------------------------------------------------------

      permission =
      await Geolocator.checkPermission();

      debugPrint(
        'LocationTracking: permission after '
            'settings = $permission',
      );

      // --------------------------------------------------------
      // User still did not select ALWAYS
      // --------------------------------------------------------

      if (permission !=
          LocationPermission.always) {
        debugPrint(
          'LocationTracking: ALWAYS permission '
              'was not granted',
        );

        return false;
      }
    }

    // ----------------------------------------------------------
    // 6. Final check
    // ----------------------------------------------------------

    if (permission != LocationPermission.always) {
      debugPrint(
        'LocationTracking: background location '
            'permission required. Current = $permission',
      );

      return false;
    }

    // ----------------------------------------------------------
    // 7. Final Location Service check
    // ----------------------------------------------------------

    serviceEnabled =
    await Geolocator.isLocationServiceEnabled();

    if (!serviceEnabled) {
      debugPrint(
        'LocationTracking: Location service disabled',
      );

      return false;
    }

    debugPrint(
      'LocationTracking: all requirements satisfied',
    );

    return true;
  }

  // ============================================================
  // START TRACKING
  // ============================================================

  Future<bool> start({
    required BuildContext context,
    required Future<void> Function(
        double latitude,
        double longitude,
        String dateTime,
        ) onCapture,
    bool Function()? canCapture,            // NEW
  }) async {
    try {
      _canCapture = canCapture;             // NEW

      if (_isRunning) {
        debugPrint('LocationTracking: already running');
        return true;
      }

      // --------------------------------------------------------
      // Check location + permissions
      // --------------------------------------------------------

      final ready =
      await ensureLocationReady(context);

      if (!ready) {
        debugPrint(
          'LocationTracking: location is not ready',
        );

        return false;
      }

      onLocationCaptured = onCapture;

      _isRunning = true;

      _lastCapturedTime = null;

      // --------------------------------------------------------
      // Android foreground location service
      // --------------------------------------------------------

      final locationSettings = AndroidSettings(
        accuracy: LocationAccuracy.high,

        // GPS updates approximately every minute.
        //
        // We only send to ERPNext every 5 minutes.
        intervalDuration:
        const Duration(minutes: 1),

        distanceFilter: 0,

        foregroundNotificationConfig:
        ForegroundNotificationConfig(
          notificationTitle:
          'MobiBiz Location Tracking',

          notificationText:
          'Location tracking is active for '
              'Executive Tracker.',

          notificationChannelName:
          'MobiBiz Location Tracking',

          enableWakeLock: true,

          setOngoing: true,
        ),
      );

      // --------------------------------------------------------
      // Start location stream
      // --------------------------------------------------------

      _positionSubscription =
          Geolocator.getPositionStream(
            locationSettings: locationSettings,
          ).listen(
                (Position position) async {
              await _handlePosition(position);
            },
            onError: (error) {
              debugPrint(
                'LocationTracking stream error: $error',
              );
            },
          );

      debugPrint(
        'LocationTrackingService: STARTED',
      );

      return true;
    } catch (e) {
      debugPrint(
        'LocationTrackingService start error: $e',
      );

      _isRunning = false;

      return false;
    }
  }

  // ============================================================
  // HANDLE LOCATION
  // ============================================================

  Future<void> _handlePosition(Position position) async {
    try {
      final now = DateTime.now();
      if (_canCapture != null && !_canCapture!()) {
        debugPrint('LocationTracking: outside tracking window, skipped');
        return;
      }
      // --------------------------------------------------------
      // Only send one location every 5 minutes
      // --------------------------------------------------------

      if (_lastCapturedTime != null) {
        final difference =
        now.difference(
          _lastCapturedTime!,
        );

        if (difference <
            const Duration(minutes: 5)) {
          return;
        }
      }

      _lastCapturedTime = now;

      final dateTime =
      DateFormat(
        'yyyy-MM-dd HH:mm:ss',
      ).format(now);

      debugPrint(
        'LocationTracking: capturing location '
            '${position.latitude}, '
            '${position.longitude} '
            'at $dateTime',
      );

      await onLocationCaptured?.call(
        position.latitude,
        position.longitude,
        dateTime,
      );
    } catch (e) {
      debugPrint(
        'LocationTracking handle error: $e',
      );
    }
  }

  // ============================================================
  // STOP TRACKING
  // ============================================================

  void stop() {
    _positionSubscription?.cancel();

    _positionSubscription = null;

    onLocationCaptured = null;

    _isRunning = false;
    _canCapture = null;
    _lastCapturedTime = null;

    debugPrint(
      'LocationTrackingService: STOPPED',
    );
  }

  // ============================================================
  // LOCATION OFF DIALOG
  // ============================================================

  Future<bool> _showLocationOffDialog(
      BuildContext context,
      ) async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text(
            'Location is turned off',
          ),
          content: const Text(
            'Location Tracking requires your device '
                'location to be turned on.\n\n'
                'Please turn on Location to continue.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext)
                    .pop(false);
              },
              child: const Text('CANCEL'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.of(dialogContext)
                    .pop(true);
              },
              child: const Text(
                'TURN ON LOCATION',
              ),
            ),
          ],
        );
      },
    );

    return result == true;
  }

  // ============================================================
  // PERMISSION DENIED DIALOG
  // ============================================================

  Future<bool> _showPermissionDeniedDialog(
      BuildContext context,
      ) async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text(
            'Location Permission Required',
          ),
          content: const Text(
            'MobiBiz needs location permission '
                'to track your location.\n\n'
                'Please allow location permission in '
                'the application settings.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext)
                    .pop(false);
              },
              child: const Text('CANCEL'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.of(dialogContext)
                    .pop(true);
              },
              child: const Text(
                'OPEN SETTINGS',
              ),
            ),
          ],
        );
      },
    );

    return result == true;
  }

  // ============================================================
  // BACKGROUND LOCATION DIALOG
  // ============================================================

  Future<bool> _showBackgroundLocationDialog(
      BuildContext context,
      ) async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text(
            'Background Location Required',
          ),
          content: const Text(
            'You selected "While using the app".\n\n'
                'Location Tracking needs to capture your '
                'location even when MobiBiz is running '
                'in the background.\n\n'
                'Please open the MobiBiz location settings '
                'and select "Allow all the time".',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext)
                    .pop(false);
              },
              child: const Text('CANCEL'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.of(dialogContext)
                    .pop(true);
              },
              child: const Text(
                'OPEN LOCATION SETTINGS',
              ),
            ),
          ],
        );
      },
    );

    return result == true;
  }

}
