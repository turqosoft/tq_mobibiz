import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:mobibiz/view/home/widgets/LocationBlockingScreen.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:mobibiz/utils/app_colors.dart';
import 'package:mobibiz/provider/provider.dart';
import 'package:mobibiz/utils/common/session_manager.dart';
import 'package:mobibiz/utils/sharedpreference.dart';
import 'package:mobibiz/view/home/widgets/version_watermark.dart';
import 'package:mobibiz/view/login.dart';
import 'package:mobibiz/view/pick_list/PickList.dart';
import 'package:mobibiz/view/splash_screen.dart';
import 'package:provider/provider.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
FlutterLocalNotificationsPlugin();


bool isPastSplash = false;

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
  const iosInit = DarwinInitializationSettings(
    requestAlertPermission: true,
    requestBadgePermission: true,
    requestSoundPermission: true,
  );
  const initSettings = InitializationSettings(android: androidInit, iOS: iosInit);

  await flutterLocalNotificationsPlugin.initialize(
    initSettings,
    onDidReceiveNotificationResponse: (NotificationResponse response) {
      if (response.payload == "open_picklist") {
        navigatorKey.currentState?.push(
          MaterialPageRoute(builder: (_) => PickListPage()),
        );
      }
    },
  );

  await _requestNotificationPermission();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => SalesOrderProvider()),
      ],
      child: const MyApp(),
    ),
  );
}

Future<void> _requestNotificationPermission() async {
  var status = await Permission.notification.status;
  if (!status.isGranted) {
    await Permission.notification.request();
  }
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  StreamSubscription<void>? _sessionExpiredSub;
  bool _isCheckingSession = false;
  bool _gateShowing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _sessionExpiredSub =
        SessionManager.instance.onSessionExpired.listen((_) {
          _handleSessionExpired();
        });
  }
  Future<void> _checkSessionOnResume() async {
    if (_isCheckingSession) return;
    _isCheckingSession = true;
    try {
      final context = navigatorKey.currentContext;
      if (context == null) return;

      final provider = Provider.of<SalesOrderProvider>(context, listen: false);
      final apiService = provider.apiService;
      if (apiService == null) return;

      final isValid = await apiService.checkSessionValid();
      if (!isValid) {
        SessionManager.instance.notifySessionExpired();
        return;
      }

      if (!_gateShowing) {
        _gateShowing = true;
        await runTrackerGate(context);
        _gateShowing = false;
      }
    } finally {
      _isCheckingSession = false;
    }
  }
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);

    // Only check when app comes back to foreground, and only
    // after splash has already finished its own initial flow.
    if (state == AppLifecycleState.resumed && isPastSplash) {
      _checkSessionOnResume();
    }
  }

  // Future<void> _checkSessionOnResume() async {
  //   if (_isCheckingSession) return;
  //   _isCheckingSession = true;
  //
  //   try {
  //     final context = navigatorKey.currentContext;
  //     if (context == null) return;
  //
  //     final provider = Provider.of<SalesOrderProvider>(context, listen: false);
  //     final apiService = provider.apiService;
  //     if (apiService == null) return;
  //
  //     final isValid = await apiService.checkSessionValid();
  //     if (!isValid) {
  //       SessionManager.instance.notifySessionExpired();
  //     }
  //   } finally {
  //     _isCheckingSession = false;
  //   }
  // }

  Future<void> _handleSessionExpired() async {
    final context = navigatorKey.currentContext;
    if (context == null) return;

    // Clear stored session so SplashScreen/login flow doesn't auto-login again.
    await SharedPrefService().clearSession();

    // Show a dialog first so field users don't lose context silently.
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Session Expired'),
        content: const Text(
            'Your session has expired. Please log in again to continue.'),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
            },
            child: const Text('OK'),
          ),
        ],
      ),
    );

    // Redirect to login, clearing the entire navigation stack.
    navigatorKey.currentState?.pushNamedAndRemoveUntil(
      '/login',
          (route) => false,
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sessionExpiredSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: navigatorKey,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primaryColor: AppColors.primaryColor,
        primarySwatch: Colors.blue,
      ),
      locale: const Locale('en', 'GB'),
      supportedLocales: const [
        Locale('en', 'US'),
        Locale('en', 'GB'),
      ],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) => VersionWatermark(child: child!),
      // routes required for pushNamedAndRemoveUntil('/login') to work:
      routes: {
        '/login': (context) => LoginScreen(), // swap in your actual login widget
      },
      home: SplashScreen(),
    );
  }
}