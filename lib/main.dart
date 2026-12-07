import 'dart:async';
import 'dart:ui';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'core/config/api_config.dart';
import 'core/router/app_router.dart';
import 'core/services/fcm_push_adapter.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/app_update_prompt.dart';
import 'core/widgets/connectivity_gate.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // These three are independent, so start them together instead of one after
  // another; the splash screen stays up only as long as the slowest.
  await Future.wait([
    Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform),
    ApiConfig.init(),
    Supabase.initialize(
      url: 'https://luklinptoewincftfpse.supabase.co',
      publishableKey: 'sb_publishable_x29m8ohDHQAZEF-2VR62NA_vPFhHtS4',
    ),
  ]);
  FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

  FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
  PlatformDispatcher.instance.onError = (error, stack) {
    FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
    return true;
  };

  // Fire-and-forget /health ping so Cloud Run starts waking up immediately on app launch.
  unawaited(ApiConfig.warmUpServer());

  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.dark);
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp, DeviceOrientation.portraitDown]);
  runApp(const ProviderScope(child: BlueDotApp()));
}

class BlueDotApp extends ConsumerWidget {
  const BlueDotApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    return MaterialApp.router(
      title: 'One blue',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      routerConfig: router,
      builder: (context, child) => ConnectivityGate(
        child: AppUpdatePrompt(
          router: router,
          child: child ?? const SizedBox.shrink(),
        ),
      ),
    );
  }
}
