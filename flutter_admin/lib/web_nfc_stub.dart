// DigJim NFC - Web NFC: tom udgave til APK (ingen browser)                  version 261201l
class WebBrikke {
  WebBrikke(this.uid, this.poster);
  final String uid; // AA:BB:CC:...
  final List<MapEntry<String, String>> poster; // (posttype, tekst)
}

class WebNfc {
  bool get findes => false;
  bool get aktiv => false;
  String? get sisteFeil => null;
  Future<bool> start(void Function(WebBrikke) onLest, void Function(String) onFejl) async => false;
  void stop() {}
  Future<void> skrivUrl(String url) async => throw UnsupportedError('Web NFC finnes ikke her');
  Future<void> skrivTom() async => throw UnsupportedError('Web NFC finnes ikke her');
  void vibrer() {}
}

final webNfc = WebNfc();
