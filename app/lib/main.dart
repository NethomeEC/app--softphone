import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/softphone_controller.dart';
import 'l10n/gen/app_localizations.dart';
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

  static const _seed = Color(0xFF0B5FFF);

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller.settings,
      builder: (context, _) => MaterialApp(
        onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
        debugShowCheckedModeBanner: false,
        locale: controller.settings.locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        theme: ThemeData(colorSchemeSeed: _seed, useMaterial3: true),
        darkTheme: ThemeData(
          colorSchemeSeed: _seed,
          brightness: Brightness.dark,
          useMaterial3: true,
        ),
        home: HomeScreen(controller: controller),
      ),
    );
  }
}
