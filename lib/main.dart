import 'package:flutter/foundation.dart'
    show debugPrint, defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';
import 'view_models/auth_viewmodel.dart';
import 'MV/settings_controller.dart';
import 'navigation/nav_controller.dart';
import 'firebase_options.dart';
import 'services/preferences_service.dart';
import 'services/firestore_service.dart';
import 'views/splash_screen.dart';
import ' utils/app_theme.dart';
import ' utils/app_translations.dart';
import ' utils/app_messenger.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await _initFirestoreForDesktop();
  await PreferencesService.init();
  FirestoreService.warmEventCache();
  runApp(const MyApp());
}

Future<void> _initFirestoreForDesktop() async {
  final isWindows =
      !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;
  if (!isWindows) return;

  FirebaseFirestore.instance.settings = const Settings(
    persistenceEnabled: false,
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<PreferencesService>.value(value: PreferencesService.instance),
        ChangeNotifierProvider(create: (_) => AuthViewModel()),
        ChangeNotifierProvider(create: (_) => SettingsController()..init()),
        ChangeNotifierProvider(create: (_) => NavController()),
      ],
      child: Consumer<SettingsController>(
        builder: (context, settings, _) {
          final isUrdu = settings.language == 'Urdu';
          return MaterialApp(
            scaffoldMessengerKey: rootScaffoldMessengerKey,
            title: 'EventFlow',
            debugShowCheckedModeBanner: false,
            // Material widgets (TextField, dialogs) use English delegates.
            // App UI strings use SettingsController + .tr(context).
            locale: const Locale('en', 'US'),
            supportedLocales: const [
              Locale('en', 'US'),
            ],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            themeMode: settings.materialThemeMode,
            theme: buildAppLightTheme(),
            darkTheme: buildAppDarkTheme(),
            builder: (context, child) {
              return AppLocale(
                language: settings.language,
                child: Directionality(
                  textDirection:
                      isUrdu ? TextDirection.rtl : TextDirection.ltr,
                  child: child ?? const SizedBox.shrink(),
                ),
              );
            },
            home: const SplashScreen(),
          );
        },
      ),
    );
  }
}
