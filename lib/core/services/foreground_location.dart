import 'package:geolocator/geolocator.dart';

import 'api_client.dart';

Future<Position> captureForegroundLocation() async {
  if (!await Geolocator.isLocationServiceEnabled()) {
    throw const ApiException(
      message: 'Turn on location services and try again.',
      statusCode: 422,
    );
  }
  var permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.denied) {
    permission = await Geolocator.requestPermission();
  }
  if (permission != LocationPermission.whileInUse &&
      permission != LocationPermission.always) {
    throw const ApiException(
      message: 'Allow precise location in your device settings and try again.',
      statusCode: 422,
    );
  }

  final Position location;
  try {
    location = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 15),
      ),
    );
  } catch (_) {
    throw const ApiException(
      message: 'Could not get a fresh GPS reading. Try again outdoors.',
      statusCode: 422,
    );
  }
  if (location.isMocked) {
    throw const ApiException(
      message: 'Use your device GPS and turn off simulated location.',
      statusCode: 422,
    );
  }
  return location;
}

Map<String, Object> locationEvidence(Position location) => {
  'latitude': location.latitude,
  'longitude': location.longitude,
  'accuracy_m': location.accuracy,
  'captured_at': location.timestamp.toUtc().toIso8601String(),
  'mocked': location.isMocked,
};
