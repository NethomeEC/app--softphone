import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/licenses.dart';
import 'core/softphone_controller.dart';
import 'l10n/gen/app_localizations.dart';
import 'src/rust/frb_generated.dart';
import 'ui/home_screen.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  registerThirdPartyLicenses();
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
        theme: appTheme(Brightness.light),
        darkTheme: appTheme(Brightness.dark),
        home: HomeScreen(controller: controller),
      ),
    );
  }
}
