// DigJim NFC - startfil KUN til selvtest af appens datalag                  version 261201c
// Køres fra pc'en:  flutter run -d chrome -t lib\selvtest_main.dart   (eller scripts\koer_selvtest.bat)
// Den normale app (lib/main.dart) importerer hverken denne fil eller selvtest.dart,
// så selvtesten kommer aldrig med i APK eller web-build til brugerne.
import 'package:flutter/material.dart';

import 'data/datalag.dart';
import 'main.dart' show LoginSide, ManglerConfig;
import 'selvtest.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final ok = await datalag.start();
  runApp(MaterialApp(
    title: 'DigJim NFC – selvtest',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(colorSchemeSeed: Colors.deepOrange, useMaterial3: true),
    home: ok
        ? StreamBuilder<bool>(
            stream: datalag.innloggingEndres,
            builder: (context, _) => datalag.erInnlogget ? const SelvtestSide() : const LoginSide(),
          )
        : const ManglerConfig(),
  ));
}
