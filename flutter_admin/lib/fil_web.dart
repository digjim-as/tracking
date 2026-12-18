// DigJim NFC Admin - gem fil i browseren (download)                          version 261201l
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

bool get kanLasteNed => true;

/// Henter [tekst] ned som filen [navn] (type fx "text/csv;charset=utf-8").
void lastNed(String navn, String tekst, String type) {
  final blob = (globalContext['Blob'] as JSFunction).callAsConstructor<JSObject>([tekst.toJS].toJS, {'type': type}.jsify());
  final url = (globalContext['URL'] as JSObject).callMethod<JSString>('createObjectURL'.toJS, blob);
  final doc = globalContext['document'] as JSObject;
  final a = doc.callMethod<JSObject>('createElement'.toJS, 'a'.toJS);
  a['href'] = url;
  a['download'] = navn.toJS;
  (doc['body'] as JSObject).callMethod<JSAny?>('appendChild'.toJS, a);
  a.callMethod<JSAny?>('click'.toJS);
  a.callMethod<JSAny?>('remove'.toJS);
}
