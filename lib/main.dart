import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:provider/provider.dart';
import 'package:workmanager/workmanager.dart';
import 'firebase_options.dart';
import 'core/supabase/supabase_config.dart';
import 'core/theme/app_theme.dart';
import 'providers/auth_provider.dart';
import 'providers/report_provider.dart';
import 'providers/bin_provider.dart';
import 'providers/schedule_provider.dart';
import 'providers/notification_provider.dart';
import 'services/auth_service.dart';
import 'services/report_service.dart';
import 'services/bin_service.dart';
import 'services/schedule_service.dart';
import 'services/storage_service.dart';
import 'services/location_service.dart';
import 'services/notification_service.dart';
import 'screens/auth/splash_screen.dart';

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  print('FCM background message received: ${message.messageId}');
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 1. Initialize Supabase (auth, database, storage)
  await SupabaseConfig.initialize();

  // Firebase is kept solely for Cloud Messaging (push notification delivery)
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Register FCM background handler
  try {
    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
  } catch (e) {
    print('FCM background handler registration skipped: $e');
  }

  // Initialize background location tracking via Workmanager
  try {
    await Workmanager().initialize(
      callbackDispatcher,
      isInDebugMode: false,
    );
    print('Workmanager: Initialized successfully.');
  } catch (e) {
    print('Workmanager Warning: Failed to initialize: $e');
  }

  // 2. Request FCM permissions safely (survives non-supported environments)
  try {
    await FirebaseMessaging.instance.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
  } catch (e) {
    print('FCM not supported on this platform: $e');
  }

  // 3. Construct Services with strict Constructor-based Dependency Injection
  final authService = AuthService();
  final notificationService = NotificationService();
  final storageService = StorageService();
  final reportService = ReportService(notificationService, storageService);
  final binService = BinService(notificationService);
  final scheduleService = ScheduleService();
  final locationService = LocationService();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>(
          create: (_) => AuthProvider(authService),
        ),
        ChangeNotifierProvider<ReportProvider>(
          create: (_) => ReportProvider(reportService),
        ),
        ChangeNotifierProvider<BinProvider>(
          create: (_) => BinProvider(binService),
        ),
        ChangeNotifierProvider<ScheduleProvider>(
          create: (_) => ScheduleProvider(scheduleService),
        ),
        ChangeNotifierProvider<NotificationProvider>(
          create: (_) => NotificationProvider(notificationService),
        ),
        Provider<LocationService>.value(
          value: locationService,
        ),
      ],
      child: const PolyCleanApp(),
    ),
  );
}

class PolyCleanApp extends StatelessWidget {
  const PolyCleanApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PolyClean',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: const SplashScreen(),
    );
  }
}
