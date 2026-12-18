import 'package:flutter/material.dart';

import 'core/softphone_controller.dart';
import 'src/rust/frb_generated.dart';
import 'ui/home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await RustLib.init();
  final controller = SoftphoneController();
  runApp(SoftphoneApp(controller: controller));
  await controller.start();
}

class SoftphoneApp extends StatelessWidget {
  const SoftphoneApp({super.key, required this.controller});

  final SoftphoneController controller;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Nethome Softphone',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: const Color(0xFF0B5FFF), useMaterial3: true),
      darkTheme: ThemeData(
        colorSchemeSeed: const Color(0xFF0B5FFF),
        brightness: Brightness.dark,
        useMaterial3: true,
      ),
      home: HomeScreen(controller: controller),
    );
  }
}
