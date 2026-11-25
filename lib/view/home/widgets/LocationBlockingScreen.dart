import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';
import '../../../main.dart';
import '../../../provider/provider.dart';
import '../../../utils/sharedpreference.dart';

// e.g. in a utils file
Future<bool> runTrackerGate(BuildContext context) async {
  final provider = context.read<SalesOrderProvider>();
  final ok = await provider.enforceTrackerPolicy(context);
  if (ok) return true;

  final cleared = await Navigator.of(context).push<bool>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => const TrackerRequiredScreen(),
    ),
  );
  return cleared == true;
}
class TrackerRequiredScreen extends StatefulWidget {
  const TrackerRequiredScreen({super.key});
  @override
  State<TrackerRequiredScreen> createState() => _TrackerRequiredScreenState();
}

class _TrackerRequiredScreenState extends State<TrackerRequiredScreen> {
  bool _busy = false;

  Future<void> _retry() async {
    setState(() => _busy = true);
    final provider = context.read<SalesOrderProvider>();
    final ok = await provider.enforceTrackerPolicy(context);
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.of(context).pop(true);   // gate cleared
  }

  Future<void> _logout() async {
    await SharedPrefService().clearSession();
    navigatorKey.currentState
        ?.pushNamedAndRemoveUntil('/login', (r) => false);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false, // blocks the back button
      child: Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.location_off, size: 64, color: Colors.orange),
              const SizedBox(height: 16),
              const Text(
                'Location Tracking Required',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                'Your organization requires Executive Tracking to be ON. '
                    'Please enable location (Always) to continue.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _busy ? null : _retry,
                child: _busy
                    ? const SizedBox(
                    height: 18, width: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('Enable & Continue'),
              ),
              TextButton(
                onPressed: () => Geolocator.openAppSettings(), // or permission_handler's openAppSettings()
                child: const Text('Open App Settings'),
              ),
              TextButton(onPressed: _logout, child: const Text('Logout')),
            ],
          ),
        ),
      ),
    );
  }
}