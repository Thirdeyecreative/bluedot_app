import 'package:bluedot_app/features/auth/pages/login_page.dart';
import 'package:bluedot_app/features/auth/pages/otp_page.dart';
import 'package:bluedot_app/features/auth/providers/auth_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

class _OnboardingAuth extends AuthNotifier {
  String? destination;

  @override
  AsyncValue<void> build() => const AsyncData(null);

  @override
  Future<void> sendOtp(String phone) async => destination = phone;
}

void main() {
  testWidgets('Phone and code screens fit with the keyboard open', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final auth = _OnboardingAuth();
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, _) => const LoginPage()),
        GoRoute(
          path: '/otp',
          builder: (_, state) =>
              OtpPage(phone: state.uri.queryParameters['phone']!),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [authNotifierProvider.overrideWith(() => auth)],
        child: MaterialApp.router(
          routerConfig: router,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(viewInsets: const EdgeInsets.only(bottom: 230)),
            child: child!,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final number = find.byType(TextFormField);
    await tester.ensureVisible(number);
    await tester.enterText(number, '9876543210');
    final send = find.text('Send code');
    await tester.ensureVisible(send);
    await tester.tap(send);
    await tester.pumpAndSettle();

    expect(auth.destination, '+919876543210');
    expect(find.text('Verify your number'), findsOneWidget);
    expect(find.byType(TextFormField), findsNWidgets(6));
    await tester.ensureVisible(find.text('Verify & Continue'));
    expect(find.text('Verify & Continue').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
