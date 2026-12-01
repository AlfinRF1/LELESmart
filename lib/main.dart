import 'package:material_ui/material_ui.dart';
import 'pages/splash_page.dart';

void main() {
  runApp(const LELESmartApp());
}

class LELESmartApp extends StatelessWidget {
  const LELESmartApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'LELESmart',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: 'Poppins',
        colorSchemeSeed: const Color(0xFF1D6CE6),
        scaffoldBackgroundColor: const Color(0xFFF3F7FC),
      ),
      home: const SplashScreenPage(),
    );
  }
}