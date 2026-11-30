import 'package:bluedot_app/core/services/api_client.dart';
import 'package:bluedot_app/core/services/storage_service.dart';
import 'package:bluedot_app/features/profile/pages/impact_profile_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Impact profile fits a narrow screen with enlarged text', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 560));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [apiClientProvider.overrideWithValue(_ImpactApi())],
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: const TextScaler.linear(1.8),
              disableAnimations: true,
            ),
            child: child!,
          ),
          home: const ImpactProfilePage(reference: 'member'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Asha Narayan'), findsOneWidget);
    expect(find.text('Ranger'), findsOneWidget);
    expect(find.text('1,250'), findsOneWidget);

    for (final label in [
      'Trees tagged',
      'Species tagged',
      'Drives attended',
      'Badges earned',
    ]) {
      await tester.scrollUntilVisible(find.text(label).hitTestable(), 140);
      expect(find.text(label).hitTestable(), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });
}

class _ImpactApi extends ApiClient {
  _ImpactApi() : super(StorageService());

  @override
  Future<dynamic> get(
    String url, {
    bool requireAuth = true,
    Map<String, String>? query,
  }) async {
    expect(url, endsWith('/leaderboard/profiles/member'));
    expect(requireAuth, isTrue);
    return {
      'name': 'Asha Narayan',
      'level': 'Ranger',
      'points': 1250,
      'trees': 19,
      'species': 9,
      'drives_attended': 2,
      'badges': 3,
    };
  }
}
