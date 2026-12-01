import 'package:flutter/material.dart';
import 'screens/auth/login_screen.dart';
import 'services/customer_repository.dart';
import 'utils/constants.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Pre-load data dari backend saat app start
  try {
    await CustomerRepository().fetchAllCustomers();
    debugPrint('[Main] Data berhasil dimuat dari backend API');
  } catch (e) {
    debugPrint('[Main] Gagal load data awal: $e');
  }

  runApp(const MitraMediaDataApp());
}

class MitraMediaDataApp extends StatelessWidget {
  const MitraMediaDataApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppConstants.primaryColor,
          primary: AppConstants.primaryColor,
          secondary: AppConstants.secondaryColor,
          surface: Colors.white,
        ),
        scaffoldBackgroundColor: AppConstants.backgroundColor,
        appBarTheme: const AppBarTheme(
          centerTitle: false,
          elevation: 0,
        ),
        cardTheme: CardThemeData(
          elevation: 2,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        fontFamily: 'Roboto',
      ),
      home: const LoginScreen(),
    );
  }
}