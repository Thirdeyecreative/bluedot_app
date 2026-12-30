import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../../../core/constants/app_colors.dart';

/// Step 2 of 2: User walks right up to touch the tree trunk while watching live
/// GPS accuracy, then taps "Lock Tree Location & Save" to record the exact trunk coordinates.
class WalkToTreePage extends StatefulWidget {
  final List<File> photos;
  final String treeName;

  const WalkToTreePage({
    super.key,
    required this.photos,
    required this.treeName,
  });

  @override
  State<WalkToTreePage> createState() => _WalkToTreePageState();
}

class _WalkToTreePageState extends State<WalkToTreePage> {
  StreamSubscription<Position>? _posSub;
  Position? _latestPosition;
  String? _locationError;

  @override
  void initState() {
    super.initState();
    _startGpsStream();
  }

  @override
  void dispose() {
    _posSub?.cancel();
    super.dispose();
  }

  Future<void> _startGpsStream() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      if (mounted) {
        setState(() => _locationError = 'Turn on location services to lock tree coordinates.');
      }
      return;
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission != LocationPermission.whileInUse &&
        permission != LocationPermission.always) {
      if (mounted) {
        setState(() => _locationError = 'Allow precise location in device settings.');
      }
      return;
    }

    _posSub = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.bestForNavigation,
        distanceFilter: 0,
      ),
    ).listen(
      (pos) {
        if (!mounted) return;
        if (pos.isMocked) {
          setState(() => _locationError = 'Turn off mock/simulated location.');
          return;
        }
        setState(() {
          _locationError = null;
          _latestPosition = pos;
        });
      },
      onError: (_) {
        if (mounted) {
          setState(() => _locationError = 'Waiting for GPS signal outdoors...');
        }
      },
    );
  }

  void _confirmLocation() {
    final pos = _latestPosition;
    if (pos == null) return;
    Navigator.of(context).pop(pos);
  }

  @override
  Widget build(BuildContext context) {
    final pos = _latestPosition;
    final accuracy = pos?.accuracy;
    final isAccurate = accuracy != null && accuracy <= 10.0;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Step 2 of 2: Walk & Touch Tree'),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: (isAccurate ? Colors.green : Colors.orange).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: (isAccurate ? Colors.green : Colors.orange).withValues(alpha: 0.4),
                  ),
                ),
                child: Column(
                  children: [
                    Icon(
                      isAccurate ? Icons.gps_fixed : Icons.directions_walk_rounded,
                      size: 52,
                      color: isAccurate ? Colors.green.shade700 : Colors.orange.shade800,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Walk up & touch the ${widget.treeName} trunk',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Stand right next to the trunk so we save the exact location of the tree, not where you took the photo.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.textMedium, fontSize: 13),
                    ),
                    const SizedBox(height: 18),
                    if (_locationError != null)
                      Text(
                        _locationError!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: AppColors.errorRed, fontWeight: FontWeight.w600),
                      )
                    else if (pos == null)
                      const Text('Acquiring live GPS signal...')
                    else
                      Column(
                        children: [
                          Text(
                            'Live GPS Accuracy: ${accuracy!.toStringAsFixed(1)} m',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: isAccurate ? Colors.green.shade800 : Colors.orange.shade900,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            isAccurate
                                ? 'Signal locked — ready to save trunk coordinates'
                                : 'Move to open sky / wait a moment for tighter GPS lock',
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 12, color: AppColors.textMedium),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
              const Spacer(),
              FilledButton.icon(
                onPressed: pos != null && _locationError == null ? _confirmLocation : null,
                icon: const Icon(Icons.my_location),
                label: const Text('Lock Tree Location & Save'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(54),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
