// DigJim NFC Admin - NFC-fanen: læs brikker og slå dem op hos alle brugere   version 261201o
// Skriver aldrig på brikkerne (tømning fjernet i 261201n, opdatering af v3-links i 261201o).
// Brug fx NFC Tools til at slette brikker.
// APK: nfc_manager (Android reader mode). Web: Web NFC (kun Chrome på Android).
// NFC startes når fanen åbnes og stoppes når den forlades (widgeten fjernes).
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:ndef_record/ndef_record.dart';
import 'package:nfc_manager/nfc_manager.dart';
import 'package:nfc_manager/nfc_manager_android.dart';

import 'chip_info.dart' show hexKolon, ndefTekst;
import 'data/datalag.dart';
import 'main.dart' show statusNavn, monoFont, aabnBrikke;
import 'web_nfc.dart';

class _Brikke {
  _Brikke(this.uid, this.innhold, this.kategori, {this.enhet, this.oppslagFeilet = false});
  final String uid;
  final String innhold;
  final String kategori; // DigJim NFC / Demo 3 / Demo 2 / Demo 1 / Tom / Annet innhold / Ikke formatert
  final Map<String, dynamic>? enhet; // fra finnBrikke (alle brugere), null = ikke en enhed
  final bool oppslagFeilet;
}

class _Logg {
  _Logg(this.tid, this.uid, this.tekst, this.ok);
  final DateTime tid;
  final String uid, tekst;
  final bool ok;
}

enum _Tilstand { starter, aktiv, travl, stoppet }

class NfcFane extends StatefulWidget {
  const NfcFane({super.key});

  @override
  State<NfcFane> createState() => _NfcFaneState();
}

class _NfcFaneState extends State<NfcFane> with WidgetsBindingObserver {
  static const _aktivTekst = 'NFC AKTIV – hold en brikke mot telefonen';
  _Tilstand _tilstand = _Tilstand.starter;
  String _statusTekst = 'Starter NFC …';
  bool _aktiv = false;
  bool _arbejder = false;
  _Brikke? _sist;
  String? _sidstUid;
  DateTime _sidstTid = DateTime(2000);
  final List<_Logg> _logg = [];
  final Map<String, Map<String, dynamic>?> _enhetCache = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _start()); // setState må ikke kaldes i initState
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopNfc();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _start();
    } else if (state == AppLifecycleState.paused) {
      _stop(tekst: 'NFC pauset – appen er ikke synlig', tilstand: _Tilstand.starter);
    }
  }

  void _vis(_Tilstand t, String tekst) {
    if (!mounted) return;
    setState(() {
      _tilstand = t;
      _statusTekst = tekst;
    });
  }

  // ---------------- start / stop ----------------
  Future<void> _start() async {
    if (_aktiv) return;
    _vis(_Tilstand.starter, 'Starter NFC …');
    if (kIsWeb) {
      if (!webNfc.findes) {
        _vis(_Tilstand.stoppet, 'NFC finnes ikke i denne nettleseren – bruk Chrome på Android eller admin-appen');
        return;
      }
      _aktiv = await webNfc.start(_webLest, (fejl) => _log('?', fejl, false));
      if (!mounted) {
        _stopNfc();
        return;
      }
      if (_aktiv) {
        _vis(_Tilstand.aktiv, _aktivTekst);
      } else {
        _vis(_Tilstand.stoppet, webNfc.sisteFeil ?? 'NFC kunne ikke startes');
      }
      return;
    }
    try {
      final st = await NfcManager.instance.checkAvailability();
      if (st != NfcAvailability.enabled) {
        _vis(_Tilstand.stoppet,
            st == NfcAvailability.unsupported ? 'Denne telefonen har ikke NFC' : 'NFC er slått av – slå på NFC i Innstillinger');
        return;
      }
      _aktiv = true;
      await NfcManager.instance.startSession(
        pollingOptions: {NfcPollingOption.iso14443, NfcPollingOption.iso15693},
        onDiscovered: _apkLest,
      );
      if (!mounted) {
        _stopNfc();
        return;
      }
      _vis(_Tilstand.aktiv, _aktivTekst);
    } catch (e) {
      _aktiv = false;
      _vis(_Tilstand.stoppet, 'NFC kunne ikke startes: $e');
    }
  }

  void _stopNfc() {
    if (!_aktiv) return;
    _aktiv = false;
    if (kIsWeb) {
      webNfc.stop();
    } else {
      NfcManager.instance.stopSession().catchError((_) {});
    }
  }

  void _stop({String tekst = 'NFC STOPPET – trykk Start', _Tilstand tilstand = _Tilstand.stoppet}) {
    _stopNfc();
    _vis(tilstand, tekst);
  }

  // ---------------- læsning ----------------
  static String _kategori(String tekst, bool tom) {
    if (tom) return 'Tom';
    final lav = tekst.toLowerCase();
    if (lav.contains('digjim-as.github.io/tracking/id') || lav.contains('digjim-as.github.io/id')) return 'DigJim NFC';
    if (lav.contains('leifibsen.github.io/nfc/v3')) return 'Demo 3';
    if (lav.contains('leifibsen.github.io/nfc/v2')) return 'Demo 2';
    if (lav.contains('leifibsen.github.io/nfc')) return 'Demo 1';
    return 'Annet innhold';
  }

  /// Slår brikken op hos alle brugere. Returnerer (enhed eller null, opslagFeilet).
  Future<(Map<String, dynamic>?, bool)> _slaaOp(String uid) async {
    if (_enhetCache.containsKey(uid)) return (_enhetCache[uid], false);
    try {
      final m = await datalag.finnBrikke(uid);
      final e = m['funnet'] == true ? m : null;
      _enhetCache[uid] = e;
      return (e, false);
    } catch (_) {
      return (null, true); // ikke gemt - prøves igen næste gang
    }
  }

  /// Fælles for APK og web: slå op og vis.
  Future<void> _behandl(String uid, String tekst, String kategori) async {
    if (uid == _sidstUid && DateTime.now().difference(_sidstTid).inMilliseconds < 1500) return;
    if (_arbejder) return;
    _arbejder = true;
    _vis(_Tilstand.travl, 'Leser $uid …');
    try {
      final (enhet, feilet) = await _slaaOp(uid);
      if (feilet) _log(uid, 'Oppslag i databasen feilet', false);
      if (!kIsWeb) HapticFeedback.mediumImpact();
      if (mounted) setState(() => _sist = _Brikke(uid, tekst, kategori, enhet: enhet, oppslagFeilet: feilet));
      _log(uid, enhet == null ? kategori : '$kategori · ${enhet['eier'] ?? '?'} · ${statusNavn[enhet['status']] ?? enhet['status']}',
          true);
    } finally {
      _sidstUid = uid;
      _sidstTid = DateTime.now();
      _arbejder = false;
      if (_aktiv) _vis(_Tilstand.aktiv, _aktivTekst);
    }
  }

  static bool _erTom(NdefMessage? m) =>
      m == null ||
      m.records.isEmpty ||
      m.records.every((r) => r.typeNameFormat == TypeNameFormat.empty || (r.payload.isEmpty && r.type.isEmpty));

  Future<void> _apkLest(NfcTag tag) async {
    final id = NfcTagAndroid.from(tag)?.id;
    if (id == null || id.isEmpty) {
      _log('?', 'Brikkens ID kunne ikke leses', false);
      return;
    }
    final uid = hexKolon(id);
    final ndef = NdefAndroid.from(tag);
    if (ndef == null) {
      await _behandl(uid, 'Ingen NDEF-data (ikke formatert)', 'Ikke formatert');
      return;
    }
    final m = ndef.cachedNdefMessage;
    final tom = _erTom(m);
    final tekst = (tom || m == null) ? 'Tom' : m.records.map((r) => ndefTekst(r.type, r.payload)).join('\n');
    await _behandl(uid, tekst, _kategori(tekst, tom));
  }

  Future<void> _webLest(WebBrikke w) async {
    if (w.uid.isEmpty) {
      _log('?', 'Brikkens ID kunne ikke leses', false);
      return;
    }
    final tom = w.poster.isEmpty || w.poster.every((p) => p.key == 'empty' || p.value.isEmpty);
    final tekst = tom ? 'Tom' : w.poster.map((p) => p.value.isEmpty ? '[${p.key}]' : p.value).join('\n');
    await _behandl(w.uid, tekst, _kategori(tekst, tom));
  }

  // ---------------- UI ----------------
  void _log(String uid, String tekst, bool ok) {
    if (!mounted) return;
    setState(() => _logg.insert(0, _Logg(DateTime.now(), uid, tekst, ok)));
  }

  Color get _farve => switch (_tilstand) {
        _Tilstand.aktiv => Colors.green.shade700,
        _Tilstand.travl => Colors.blue.shade700,
        _Tilstand.starter => Colors.grey.shade600,
        _Tilstand.stoppet => Colors.red.shade700,
      };

  String _tid(DateTime d) {
    String to(int n) => n.toString().padLeft(2, '0');
    return '${to(d.hour)}:${to(d.minute)}:${to(d.second)}';
  }

  @override
  Widget build(BuildContext context) {
    final b = _sist;
    final tema = Theme.of(context);
    final enhet = b?.enhet;
    return ListView(padding: const EdgeInsets.all(12), children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(color: _farve, borderRadius: BorderRadius.circular(10)),
        child: Row(children: [
          Icon(
              switch (_tilstand) {
                _Tilstand.aktiv => Icons.nfc,
                _Tilstand.travl => Icons.sync,
                _Tilstand.starter => Icons.hourglass_empty,
                _Tilstand.stoppet => Icons.block,
              },
              color: Colors.white),
          const SizedBox(width: 10),
          Expanded(
              child: Text(_statusTekst,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15))),
          const SizedBox(width: 8),
          FilledButton.tonal(
            onPressed: _aktiv ? () => _stop() : _start,
            child: Text(_aktiv ? 'Stopp' : 'Start'),
          ),
        ]),
      ),
      const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: Text('Les en brikke: innhold og hvem den tilhører (alle brukere). '
            'Brikkene endres ikke – bruk f.eks. NFC Tools til å slette dem.',
            style: TextStyle(color: Colors.black54)),
      ),
      if (b != null)
        Card(
          color: enhet != null ? Colors.orange.shade50 : null,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SelectableText(b.uid, style: tema.textTheme.titleLarge?.copyWith(fontFamily: monoFont)),
              const SizedBox(height: 4),
              Text('Type: ${b.kategori}'),
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  enhet != null
                      ? 'DigJim-enhet hos ${enhet['eier'] ?? '?'} · ${statusNavn[enhet['status']] ?? enhet['status'] ?? ''}'
                          ' · ${enhet['varenr'] ?? ''} ${enhet['produkt'] ?? ''}'
                      : b.oppslagFeilet
                          ? 'Oppslag i databasen feilet'
                          : 'Ikke produsert hos noen bruker',
                  style: TextStyle(color: enhet != null ? Colors.blue.shade800 : Colors.black54),
                ),
              ),
              const SizedBox(height: 6),
              Text(b.innhold, style: tema.textTheme.bodySmall),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => aabnBrikke(context, b.uid),
                icon: const Icon(Icons.search),
                label: const Text('Vis i Brikker'),
              ),
            ]),
          ),
        ),
      if (_logg.isNotEmpty) ...[
        const SizedBox(height: 8),
        Text('Logg', style: tema.textTheme.titleSmall),
        for (final l in _logg)
          ListTile(
            dense: true,
            visualDensity: VisualDensity.compact,
            leading: Icon(l.ok ? Icons.check : Icons.close, color: l.ok ? Colors.green : Colors.red),
            title: Text('${_tid(l.tid)}  ${l.uid}', style: TextStyle(fontFamily: monoFont)),
            subtitle: Text(l.tekst),
          ),
      ],
    ]);
  }
}
