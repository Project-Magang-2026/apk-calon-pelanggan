import 'services/app_branding_service.dart';
import 'services/notification_center_service.dart';
import 'services/settings_service.dart';
import 'package:firebase_core/firebase_core.dart';
import 'services/fcm_service.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'firebase_options.dart';
import 'screens/auth/login_screen.dart';
import 'utils/constants.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await SettingsService().getApiBaseUrl();
  await AppBrandingService().init();
  await NotificationCenterService().init();

  await FcmService.initialize();

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      systemNavigationBarColor: AppConstants.surfacePrimary,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: AppConstants.brandNavy,
      brightness: Brightness.light,
      primary: AppConstants.brandNavy,
      onPrimary: Colors.white,
      secondary: AppConstants.brandRed,
      onSecondary: Colors.white,
      error: AppConstants.brandRed,
      onError: Colors.white,
      surface: AppConstants.surfacePrimary,
      onSurface: AppConstants.textPrimary,
    );

    final branding = AppBrandingService();
    return ListenableBuilder(
      listenable: branding,
      builder: (context, _) => MaterialApp(
        title: branding.appName,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: colorScheme,
        scaffoldBackgroundColor: AppConstants.canvasBackground,
        splashFactory: InkSparkle.splashFactory,
        appBarTheme: const AppBarTheme(
          backgroundColor: AppConstants.surfacePrimary,
          foregroundColor: AppConstants.textPrimary,
          elevation: 0,
          scrolledUnderElevation: 0,
          surfaceTintColor: Colors.transparent,
          centerTitle: false,
          titleTextStyle: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.3,
            color: AppConstants.textPrimary,
          ),
          shape: Border(
            bottom: BorderSide(color: AppConstants.hairlineBorder, width: 1),
          ),
        ),
        cardTheme: CardThemeData(
          color: AppConstants.surfacePrimary,
          elevation: 0,
          margin: EdgeInsets.zero,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppStyle.radiusCard),
            side: const BorderSide(
              color: AppConstants.hairlineBorder,
              width: 1,
            ),
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppConstants.brandNavy,
            foregroundColor: Colors.white,
            disabledBackgroundColor: const Color(0xFFD1D5DB),
            disabledForegroundColor: Colors.white,
            elevation: 0,
            shadowColor: Colors.transparent,
            minimumSize: const Size(0, 48),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            textStyle: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.1,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppStyle.radiusControl),
            ),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: AppConstants.brandNavy,
            backgroundColor: AppConstants.surfacePrimary,
            side: const BorderSide(
              color: AppConstants.hairlineBorderStrong,
              width: 1,
            ),
            minimumSize: const Size(0, 44),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            textStyle: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.1,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppStyle.radiusControl),
            ),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            foregroundColor: AppConstants.brandNavy,
            textStyle: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: AppConstants.surfaceSecondary,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 14,
          ),
          hintStyle: const TextStyle(
            fontSize: 14,
            color: AppConstants.textTertiary,
            fontWeight: FontWeight.w400,
          ),
          labelStyle: const TextStyle(
            fontSize: 13,
            color: AppConstants.textSecondary,
            fontWeight: FontWeight.w500,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppStyle.radiusControl),
            borderSide: const BorderSide(
              color: AppConstants.hairlineBorder,
              width: 1,
            ),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppStyle.radiusControl),
            borderSide: const BorderSide(
              color: AppConstants.hairlineBorder,
              width: 1,
            ),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppStyle.radiusControl),
            borderSide: const BorderSide(
              color: AppConstants.brandNavy,
              width: 1.5,
            ),
          ),
          errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppStyle.radiusControl),
            borderSide: const BorderSide(
              color: AppConstants.brandRed,
              width: 1.2,
            ),
          ),
          focusedErrorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppStyle.radiusControl),
            borderSide: const BorderSide(
              color: AppConstants.brandRed,
              width: 1.5,
            ),
          ),
        ),
        bottomSheetTheme: const BottomSheetThemeData(
          backgroundColor: AppConstants.surfacePrimary,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(AppStyle.radiusSheet),
            ),
          ),
        ),
        dialogTheme: DialogThemeData(
          backgroundColor: AppConstants.surfacePrimary,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppStyle.radiusSheet),
            side: const BorderSide(
              color: AppConstants.hairlineBorder,
              width: 1,
            ),
          ),
        ),
        dividerTheme: const DividerThemeData(
          color: AppConstants.hairlineBorder,
          thickness: 1,
          space: 1,
        ),
        snackBarTheme: SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
          backgroundColor: AppConstants.textPrimary,
          contentTextStyle: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: Colors.white,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppStyle.radiusControl),
          ),
        ),
      ),
      home: const LoginScreen(),
      ),
    );
  }
}
