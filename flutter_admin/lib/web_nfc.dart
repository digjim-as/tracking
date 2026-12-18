// DigJim NFC - ægte NFC i web-appen (Web NFC, kun Chrome på Android)        version 261201g
// I APK'en bruges stub'en (webNfc.findes = false) - APK'en bruger nfc_manager som før.
// På web: den rigtige implementering i web_nfc_web.dart (dart:js_interop, ingen ekstra pakker).
export 'web_nfc_stub.dart' if (dart.library.js_interop) 'web_nfc_web.dart';
