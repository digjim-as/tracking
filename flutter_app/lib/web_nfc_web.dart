// DigJim NFC - Web NFC i browseren (NDEFReader)                             version 261201l
// Virker kun i Chrome (og Samsung Internet / Opera) på Android med NFC slået til.
// Ingen ekstra pakker: dart:js_interop. Kan læse brikkens ID og NDEF-indhold og skrive en URL.
// Kan IKKE: chiptype/hukommelse/signatur (kun ID og indhold), låse eller programmere nøgler.
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

class WebBrikke {
  WebBrikke(this.uid, this.poster);
  final String uid; // AA:BB:CC:...
  final List<MapEntry<String, String>> poster; // (posttype, tekst)
}

class WebNfc {
  JSObject? _leser;
  JSObject? _stopper;
  String? _sisteFeil;

  bool get findes {
    try {
      return globalContext.has('NDEFReader');
    } catch (_) {
      return false;
    }
  }

  bool get aktiv => _leser != null;
  String? get sisteFeil => _sisteFeil;

  /// Starter læsning. Første gang spørger Chrome om lov (kræver et tryk lige før).
  /// Returnerer false ved fejl (se sisteFeil).
  Future<bool> start(void Function(WebBrikke) onLest, void Function(String) onFejl) async {
    if (_leser != null) return true;
    if (!findes) {
      _sisteFeil = 'Denne nettleseren har ikke NFC (bruk Chrome på Android)';
      return false;
    }
    try {
      final leser = (globalContext['NDEFReader'] as JSFunction).callAsConstructor<JSObject>();
      final stopper = (globalContext['AbortController'] as JSFunction).callAsConstructor<JSObject>();
      leser['onreading'] = ((JSObject ev) {
        try {
          onLest(_brikke(ev));
        } catch (e) {
          onFejl('Brikken kunne ikke leses: $e');
        }
      }).toJS;
      leser['onreadingerror'] =
          ((JSObject _) => onFejl('Brikken kunne ikke leses (ikke NDEF-formatert eller for kort kontakt)')).toJS;
      final valg = JSObject()..['signal'] = stopper['signal'];
      await leser.callMethod<JSPromise<JSAny?>>('scan'.toJS, valg).toDart;
      _leser = leser;
      _stopper = stopper;
      _sisteFeil = null;
      return true;
    } catch (e) {
      _sisteFeil = _feiltekst(e);
      return false;
    }
  }

  void stop() {
    try {
      _stopper?.callMethod<JSAny?>('abort'.toJS);
    } catch (_) {}
    _leser = null;
    _stopper = null;
  }

  /// Skriver kundesidens URL på brikken, der holdes mod telefonen (kaldes fra onLest).
  Future<void> skrivUrl(String url) async {
    final leser = _leser;
    if (leser == null) throw 'NFC er ikke startet';
    final besked = {
      'records': [
        {'recordType': 'url', 'data': url},
      ],
    }.jsify();
    try {
      await leser.callMethod<JSPromise<JSAny?>>('write'.toJS, besked, {'overwrite': true}.jsify()).toDart;
    } catch (e) {
      throw 'Skriving feilet: ${_feiltekst(e)}';
    }
  }

  /// Tømmer brikken, der holdes mod telefonen (én tom post). Kaldes fra onLest.
  Future<void> skrivTom() async {
    final leser = _leser;
    if (leser == null) throw 'NFC er ikke startet';
    final besked = {
      'records': [
        {'recordType': 'empty'},
      ],
    }.jsify();
    try {
      await leser.callMethod<JSPromise<JSAny?>>('write'.toJS, besked, {'overwrite': true}.jsify()).toDart;
    } catch (e) {
      throw 'Skriving feilet: ${_feiltekst(e)}';
    }
  }

  void vibrer() {
    try {
      (globalContext['navigator'] as JSObject).callMethod<JSAny?>('vibrate'.toJS, 200.toJS);
    } catch (_) {}
  }

  static WebBrikke _brikke(JSObject ev) {
    final sn = (ev['serialNumber'] as JSString?)?.toDart ?? '';
    final hex = sn.toUpperCase().replaceAll(RegExp('[^0-9A-F]'), '');
    final uid = hex.replaceAllMapped(RegExp(r'(..)(?=.)'), (m) => '${m[1]}:');
    final poster = <MapEntry<String, String>>[];
    final msg = ev['message'] as JSObject?;
    final records = msg?['records'] as JSArray<JSObject>?;
    if (records != null) {
      final dekoder = (globalContext['TextDecoder'] as JSFunction).callAsConstructor<JSObject>();
      for (final r in records.toDart) {
        final type = (r['recordType'] as JSString?)?.toDart ?? '?';
        final data = r['data'];
        var tekst = '';
        if (data != null && type != 'empty') {
          try {
            tekst = (dekoder.callMethod<JSString>('decode'.toJS, data)).toDart;
          } catch (_) {
            tekst = '(binære data)';
          }
        }
        final medie = (r['mediaType'] as JSString?)?.toDart;
        poster.add(MapEntry(medie == null || medie.isEmpty ? type : '$type ($medie)', tekst));
      }
    }
    return WebBrikke(uid, poster);
  }

  static String _feiltekst(Object e) {
    try {
      final o = e as JSObject;
      final navn = (o['name'] as JSString?)?.toDart ?? '';
      final tekst = (o['message'] as JSString?)?.toDart ?? '';
      if (navn == 'NotAllowedError') return 'NFC ikke tillatt – trykk igjen og tillat NFC for siden';
      if (navn == 'NotReadableError') return 'NFC er slått av på telefonen – slå på NFC';
      if (navn == 'NotSupportedError') return 'NFC finnes ikke på denne enheten';
      return navn.isEmpty ? '$e' : '$navn: $tekst';
    } catch (_) {
      return '$e';
    }
  }
}

final webNfc = WebNfc();
