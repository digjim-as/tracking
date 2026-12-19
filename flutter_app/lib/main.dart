// DigJim NFC - Android + web (Flutter)   (tidl. "NFC demo 3")
// Adskilt fra Demo 1 og 2 (eget projekt nfc_demo3_app, app-id dk.leifibsen.nfc_demo3, eget datasæt i databasen).
// Version 261127a: Første udgave.
//   Produktion: vælg åben produktionsordre (fra ERP), skriv URL til chippen, kontrollæs, gem.
//               Ordren lukkes automatisk når antallet er nået.
//   Lager:      scan enheder ind på lager (serie).
//   Pluk:       vælg kundeordre, scan enheder - kontrol af produkt og antal pr. linje.
//   Service:    scan enhed - historik, garanti, registrér for kunde, udskift, kassér, bestil, note.
//   Enheder:    oversigt med statusfilter, én enhed med alle hændelser og kundeside-link.
//   Simuleret chip (dialog) kun hvor NFC ikke findes (web, emulator) - som Demo 2.
// Version 261127c: Rettelser efter første test:
//   Lager stopper selv når intet venter. Afvisning (lager/pluk) skal bekræftes med OK + 3 vibrationer.
//   Vente-arket viser seneste resultat (grønt/rødt). Sessionslister: ID + tekst på hver sin linje,
//   tæller kun godkendte, afviste i rødt, fortryd noteres. "Fortryd" med tekst.
//   Simuleret dialog forudfylder første passende enhed. Besked ved løs scanning bruger aktuel status
//   og vises ikke lige efter en handling med samme chip. Siden Enhed har Registrér/Udskift/Bestil/Kassér.
// Version 261127d: Alle tekster i appen på norsk (bokmål). Interne navne/status i databasen uændrede.
// Version 261128a: Nyt navn "DigJim NFC" og nye adresser: kundeside https://digjim.github.io/id/, web-app /app/.
// Version 261128b: GitHub-navnet digjim var optaget - organisation digjim-as: https://digjim-as.github.io/id/
// Version 261129a: Eget projekt C:\dev\digjim_nfc_app (Flutter-navn digjim_nfc), app-id no.digjim.digjim_nfc.
//                  Selvstændig app ved siden af den gamle Demo 3 (nfc_demo3_app). Ingen ændring i funktioner.
// Version 261129b: Skjult selvtest (lib/selvtest.dart) - kun for leif.ibsen@gmail.com, åbnes med langt tryk
//                  på app-navnet i toppen. Ingen ændring i de øvrige funktioner.
// Version 261129c: Selvtest: sortering stigende (databasen sorterer som standard faldende) - 4 trin rettet.
// Version 261129d: Alle datakald samlet i lib/data (datalag.dart + modeller.dart + oppsett.dart).
//                  Skærmene bruger kun datalagets funktioner og typer. Listesortering uændret.
// Version 261130d: Statistik: app åbnet og opslag af enhed logges i aktivitetsloggen.
// Version 261130e: Statistik: app åbnet tælles ved hver start/login - ikke når appen kommer frem fra baggrunden.
// Version 261130f: Statistik: åbning af APK (app_aapnet) og webapp (webapp_aapnet) logges hver for sig.
// Version 261130h: Skjult værktøjsmenu (langt tryk, kun Leif): Selvtest og Tøm brikker (kun APK).
// Version 261130i: Tøm / oppdater brikker: gamle DigJim-links (nfc/v3) kan skrives om til nyeste URL.
// Version 261201b: Værktøjsmenu, selvtest og Tøm brikker fjernet fra appen - flyttet til admin-siden
//                  (digjim-as.github.io/admin/). Appen er nu ens for alle brugere.
// Version 261201c: Selvtest af appens datalag igen - som separat startfil (lib/selvtest_main.dart),
//                  kun til pc (scripts/koer_selvtest.bat). Ikke med i appen.
// Version 261201g: Web-appen bruger ægte NFC (Web NFC) i Chrome på Android: læs ID, skriv kundeside-URL.
//                  Simuleret brikke kun hvor browseren ikke har NFC (pc, iPhone). APK uændret (lib/web_nfc*.dart).
// Version 261201i: Web på Android Chrome: valg for HELE appen - ekte NFC eller simuleret brikke
//                  (knap øverst: NFC-ikon / kolbe). Erstatter valget i Produksjon fra 261201h.
// Version 261201n: "Produsert x av y" opdateres straks efter hver produceret enhed (også i serie).
// Version 261202a: NFC-fejl fra Android vises som kort norsk tekst i stedet for hele fejlstakken.
// Version 261202b: Fejl vises i 10 sek. med knappen "Kopier" (hele fejlteksten til udklipsholderen).
// Version 261202s: Skrivning i Produktion prøves op til 3 gange ved IOException; fejl vises altid kort.
// Version 261205a: Menu "Nullstill demodata" - brugeren nulstiller selv til startdata (kræver d3_17).
// Version 261205j: Enheter viser kundeordre + kunde for plukkede enheder ("→ KO-5001 · Test AS").
// Version 261205p: Ingen funktionsændring - test af ny OneDrive-struktur (versionsnummer i alle dele).
// Version 261219a: Kunde-URL rettet til /tracking/id/ - den gamle adresse peker på gamle sitet.
// Version 261213c: Fælles versionsnummer i alle dele.
// Version 261209a: Indbygget hjælp (hjelp.dart): «?» i topbjælken pr. fane, «Hva betyr dette?» ved fejl og
//   afvisninger (også røde linjer i loggen), og tomme skærme med vejledning og Oppdater-knap.
// Version 261207c: Datoer vises i norsk format (dd.mm.åååå tt:mm).
// Version 261207b: Selvtest trin 37 - under evaluering forventes ferdigmeldingen sendt automatisk (d3_22).
// Version 261207a: «Oversikt» heter nå «Sporing» i tekstene.
// Version 261206h: Tekster i Produksjon/Plukk henviser til DemoERP under evaluering (send, følgeseddel, opprett ordrer).
// Version 261206a: Evalueringsflag (d3_20): EVALUERING-mærke, brikke-URL med &e=1, Nullstill kun under evaluering.
import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:ndef_record/ndef_record.dart';
import 'package:nfc_manager/nfc_manager.dart';
import 'package:nfc_manager/nfc_manager_android.dart';
import 'package:url_launcher/url_launcher.dart';

import 'chip_info.dart';
import 'data/datalag.dart';
import 'hjelp.dart';
import 'web_nfc.dart';

const appVersion = '261219a';
const appNavn = 'DigJim NFC';

// Monospace kun på telefon: i browseren findes 'monospace' ikke
const String? monoFont = kIsWeb ? null : 'monospace';

// Kundesiden (GitHub Pages, organisation digjim-as, mappe id). Denne adresse skrives på brikken.
const webSideUrl = 'https://digjim-as.github.io/tracking/id/';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final configOk = await datalag.start();
  runApp(DemoApp(configOk: configOk));
}

class DemoApp extends StatelessWidget {
  const DemoApp({super.key, required this.configOk});
  final bool configOk;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: appNavn,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.teal, useMaterial3: true),
      home: configOk ? const AuthGate() : const ManglerConfig(),
      scrollBehavior: const MaterialScrollBehavior().copyWith(dragDevices: {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
      }),
      builder: kIsWeb
          ? (context, child) => ColoredBox(
                color: const Color(0xFFE6E2DC),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: Material(elevation: 4, child: child),
                  ),
                ),
              )
          : null,
    );
  }
}

class ManglerConfig extends StatelessWidget {
  const ManglerConfig({super.key});

  @override
  Widget build(BuildContext context) => const Scaffold(
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text('Rett lib/data/oppsett.dart:\nsett inn prosjekt-URL og publishable key,\nog start appen på nytt.',
                textAlign: TextAlign.center, style: TextStyle(fontSize: 18)),
          ),
        ),
      );
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) => StreamBuilder<bool>(
        stream: datalag.innloggingEndres,
        builder: (context, _) => datalag.erInnlogget ? const HovedSide() : const LoginSide(),
      );
}

// ---------------------------------------------------------------------------
// Hjælpere
// ---------------------------------------------------------------------------
String fejlTekst(Object e) {
  if (e is DataFeil) return e.melding;
  // NFC-fejl fra Android (fx kontakten med brikken blev brudt): kort norsk tekst i stedet for hele stakken
  if (e is PlatformException) {
    final m = (e.message ?? e.code).split('\n').first.trim();
    final kort = m.length > 120 ? '${m.substring(0, 120)}…' : m;
    return 'Kontakten med brikken ble brutt – hold brikken stille mot telefonen og prøv igjen ($kort)';
  }
  final t = e.toString();
  return t.length > 300 ? '${t.substring(0, 300)}…' : t;
}

// Fejl vises i 10 sekunder med knappen "Kopier", der kopierer HELE fejlteksten (inkl. teknisk
// detalje) til udklipsholderen - så den kan sættes ind i en e-mail/besked til fejlsøgning.
void visFejl(BuildContext context, Object e, {String foran = ''}) {
  final alt = foran + (e is DataFeil ? e.melding : e.toString());
  final vist = foran + fejlTekst(e);
  final forkl = forklarFeil('$vist $alt', evaluering);
  final messenger = ScaffoldMessenger.of(context);
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: forkl == null
          ? Text(vist)
          : Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(vist),
              InkWell(
                onTap: () {
                  messenger.hideCurrentSnackBar();
                  visForklaring(context, vist, forkl);
                },
                child: const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text('Hva betyr dette?',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, decoration: TextDecoration.underline)),
                ),
              ),
            ]),
      backgroundColor: Colors.red.shade700,
      duration: const Duration(seconds: 10),
      showCloseIcon: true,
      action: SnackBarAction(
        label: 'Kopier',
        textColor: Colors.white,
        onPressed: () => Clipboard.setData(ClipboardData(text: alt)),
      ),
    ));
}

void visOk(BuildContext context, String tekst) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(tekst), duration: const Duration(seconds: 3)));
}

String tidTekst(dynamic v) {
  if (v == null) return '–';
  // Norsk visning: dd.mm.åååå tt:mm - en ren dato (åååå-mm-dd) vises som dd.mm.åååå
  final s = v.toString();
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(s);
  if (m != null) return '${m[3]}.${m[2]}.${m[1]}';
  final d = DateTime.tryParse(s)?.toLocal();
  if (d == null) return s;
  String to(int n) => n.toString().padLeft(2, '0');
  return '${to(d.day)}.${to(d.month)}.${d.year} ${to(d.hour)}:${to(d.minute)}';
}

String? normaliserUid(String s) {
  final h = s.toUpperCase().replaceAll(RegExp(r'[^0-9A-F]'), '');
  if (h.length < 8 || h.length > 20 || h.length.isOdd) return null;
  return [for (var i = 0; i < h.length; i += 2) h.substring(i, i + 2)].join(':');
}

// Næste simulerede ID: 00:NN:xx:xx:xx:xx:xx (7 bytes), NN = 01..99 (00 = ingen chip-producent)
String naesteSimUid(List<Enhet> enheder) {
  var max = 0;
  final moenster = RegExp(r'^00:(\d\d):');
  for (final e in enheder) {
    final m = moenster.firstMatch(e.uid);
    if (m == null) continue;
    final n = int.parse(m.group(1)!);
    if (n > max) max = n;
  }
  final nr = (max < 1 || max >= 99) ? 1 : max + 1;
  final r = Random();
  return ['00', nr.toString().padLeft(2, '0'),
    for (var i = 0; i < 5; i++) r.nextInt(256).toRadixString(16).padLeft(2, '0').toUpperCase()].join(':');
}

// Evalueringsflag (d3_20) - sættes ved start. Under evaluering får brikkens URL mærket &e=1,
// så brikker skrevet i testfasen altid kan kendes fra rigtige brikker.
bool evaluering = true;
String kundeUrl(String uid) => '$webSideUrl?id=${uid.replaceAll(':', '')}${evaluering ? '&e=1' : ''}';

Future<void> aabnKundeside(BuildContext context, String uid) async {
  final ok = await launchUrl(Uri.parse(kundeUrl(uid)),
      mode: LaunchMode.externalApplication, webOnlyWindowName: '_blank');
  if (!ok && context.mounted) visFejl(context, 'Kunne ikke åpne ${kundeUrl(uid)}');
}

Future<void> kopierKundeUrl(BuildContext context, String uid) async {
  await Clipboard.setData(ClipboardData(text: kundeUrl(uid)));
  if (context.mounted) visOk(context, 'Lenke kopiert: ${kundeUrl(uid)}');
}

Widget kundesideKnap(BuildContext context, String uid) => GestureDetector(
      onLongPress: () => kopierKundeUrl(context, uid),
      child: TextButton.icon(
        onPressed: () => aabnKundeside(context, uid),
        icon: const Icon(Icons.open_in_new),
        label: const Text('Kundeside'),
      ),
    );

String produktTekst(Produkt? p) => p == null ? 'ukjent produkt' : p.tekst;

const statusNavn = {
  'produceret': 'produsert',
  'paa_lager': 'på lager',
  'plukket': 'plukket',
  'sendt': 'sendt',
  'leveret': 'levert',
  'registreret': 'registrert',
  'udskiftet': 'utskiftet',
  'kasseret': 'kassert',
};

// Hendelsestyper (lagret på dansk i databasen) vist på norsk
const haendelseNavn = {
  'produceret': 'produsert',
  'produktion_rettet': 'produksjon endret',
  'paa_lager': 'på lager',
  'plukket': 'plukket',
  'pluk_fortrudt': 'plukk angret',
  'sendt': 'sendt',
  'udleveret': 'utlevert',
  'registreret': 'registrert',
  'udskiftet': 'utskiftet',
  'kasseret': 'kassert',
  'scannet': 'skannet',
  'note': 'notat',
  'bestilt': 'bestilt',
};
String hTekst(dynamic type) => haendelseNavn['$type'] ?? '$type';

const statusFarve = {
  'produceret': Colors.blue,
  'paa_lager': Colors.teal,
  'plukket': Colors.purple,
  'sendt': Colors.brown,
  'leveret': Colors.brown,
  'registreret': Colors.green,
  'udskiftet': Colors.grey,
  'kasseret': Colors.red,
};

Widget statusMaerke(String status) {
  final f = statusFarve[status] ?? Colors.black;
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: f.withValues(alpha: 0.12),
      border: Border.all(color: f),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Text(statusNavn[status] ?? status, style: TextStyle(color: f, fontSize: 12)),
  );
}

Widget infoLinje(String navn, String vaerdi) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 120, child: Text(navn, style: const TextStyle(color: Colors.black54))),
        Expanded(child: Text(vaerdi)),
      ]),
    );

Widget storKnap(String tekst, IconData ikon, VoidCallback? onPressed) => FilledButton.icon(
      onPressed: onPressed,
      icon: Icon(ikon),
      label: Text(tekst),
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 18),
        textStyle: const TextStyle(fontSize: 18),
      ),
    );

Widget overskrift(BuildContext context, String tekst) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 16, 4, 6),
      child: Text(tekst,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(color: Theme.of(context).colorScheme.primary)),
    );

// Garanti-tekst ud fra registrering og status
String garantiTekst(Registrering? reg, String? status) {
  if (reg == null) return 'ikke registrert';
  if (status == 'udskiftet' || status == 'kasseret') return 'avsluttet (${statusNavn[status]})';
  final slut = DateTime.tryParse(reg.garantiSlutt ?? '');
  if (slut == null) return 'fra ${tidTekst(reg.garantiStart)}';
  final idag = DateTime.now();
  final aktiv = !slut.isBefore(DateTime(idag.year, idag.month, idag.day));
  return '${aktiv ? 'aktiv til' : 'utløpt'} ${tidTekst(reg.garantiSlutt)}';
}

// ---------------------------------------------------------------------------
// Login
// ---------------------------------------------------------------------------
class LoginSide extends StatefulWidget {
  const LoginSide({super.key});

  @override
  State<LoginSide> createState() => _LoginSideState();
}

class _LoginSideState extends State<LoginSide> {
  final _email = TextEditingController(text: kIsWeb ? '' : 'leif.ibsen@gmail.com');
  final _kode = TextEditingController();
  bool _arbejder = false;

  Future<void> _logInd() async {
    setState(() => _arbejder = true);
    try {
      await datalag.loggInn(_email.text.trim(), _kode.text);
    } catch (e) {
      if (mounted) visFejl(context, e);
    } finally {
      if (mounted) setState(() => _arbejder = false);
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _kode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('$appNavn – logg inn')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(labelText: 'E-post'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _kode,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'Passord'),
            onSubmitted: (_) => _logInd(),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _arbejder ? null : _logInd,
            child: _arbejder
                ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Logg inn'),
          ),
          const SizedBox(height: 32),
          const Text('Version $appVersion', textAlign: TextAlign.center, style: TextStyle(color: Colors.grey)),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Hovedside: faner Produktion, Lager, Pluk, Service, Enheder. Holder NFC-sessionen.
// ---------------------------------------------------------------------------
class HovedSide extends StatefulWidget {
  const HovedSide({super.key});

  @override
  State<HovedSide> createState() => _HovedSideState();
}

typedef SkriveResultat = (String uid, ChipInfo? info);

class LaestUid {
  const LaestUid(this.uid);
  final String uid;
}

// Linje i sessionslisten. ok: true = godkendt, false = afvist, null = info
class LogPost {
  const LogPost(this.uid, this.tekst, [this.ok]);
  final String uid;
  final String tekst;
  final bool? ok;
}

class _HovedSideState extends State<HovedSide> with WidgetsBindingObserver {
  int _fane = 0;

  // Data
  List<Enhet> _enheder = [];
  List<Produksjonsordre> _prodordrer = []; // åbne
  List<Kundeordre> _kundeordrer = []; // åbne/plukkede
  List<Produkt> _produkter = []; // aktive
  bool _henter = true;

  // Produktion
  int? _poId;
  bool _serie = true;
  final List<LogPost> _logProd = [];

  // Lager / pluk
  final List<LogPost> _logLager = [];
  int? _koId;
  final List<LogPost> _logPluk = [];

  // Senest behandlede chip: ingen "løs scanning"-besked for den lige efter handlingen
  String? _senesteUid;
  DateTime _senesteTid = DateTime(2000);
  void _handlet(String uid) {
    _senesteUid = uid;
    _senesteTid = DateTime.now();
  }

  // Enheder
  String _filter = 'alle';

  // NFC
  bool _nfcAktiv = false;
  Completer<SkriveResultat>? _skriver;
  Completer<String>? _laeser;
  String? _ignorerUid; // serie: netop behandlet chip ignoreres til en anden kommer
  bool _nfcFindes = false;
  bool _sim = false;
  bool _simValgt = false; // web i Chrome på Android: brugeren har valgt simuleret brikke for hele appen
  ChipInfo? _sidste;
  bool _kanNullstille = false; // admin tillader at brugeren selv nulstiller til startdata (d3_17)

  // Service
  String? _svcUid; // senest skannede enhed i Service (også hvis ukendt)
  Enhet? _svc; // null = ukendt enhed
  Registrering? _svcReg;
  List<Hendelse> _svcH = [];
  bool _svcHenter = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // hver start eller login (ikke ved retur fra baggrunden) - webapp og APK hver for sig
    datalag.loggAktivitet(kIsWeb ? 'webapp_aapnet' : 'app_aapnet');
    _hent();
    _tjekNfc();
    // evaluering styrer "Nullstill demodata", EVALUERING-mærket og brikkens URL-mærke
    datalag.evaluering().then((v) {
      evaluering = v;
      if (mounted) setState(() => _kanNullstille = v);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startNfc();
    } else if (state == AppLifecycleState.paused) {
      _stopNfc();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopNfc();
    super.dispose();
  }

  Future<void> _hent() async {
    try {
      final res = await Future.wait<Object>([
        datalag.hentEnheter(),
        datalag.hentAapneProduksjonsordrer(),
        datalag.hentAapneKundeordrer(),
        datalag.hentAktiveProdukter(),
      ]);
      if (!mounted) return;
      setState(() {
        _enheder = res[0] as List<Enhet>;
        _prodordrer = res[1] as List<Produksjonsordre>;
        _kundeordrer = res[2] as List<Kundeordre>;
        _produkter = res[3] as List<Produkt>;
        _prodAntal.clear(); // listen er nu opdateret fra databasen
        if (_poId != null && !_prodordrer.any((o) => o.id == _poId)) _poId = null;
        _poId ??= _prodordrer.isEmpty ? null : _prodordrer.first.id;
        if (_koId != null && !_kundeordrer.any((o) => o.id == _koId)) _koId = null;
        _koId ??= _kundeordrer.isEmpty ? null : _kundeordrer.first.id;
      });
    } catch (e) {
      if (mounted) visFejl(context, e);
    } finally {
      if (mounted) setState(() => _henter = false);
    }
  }

  Enhet? _enhed(String uid) {
    for (final e in _enheder) {
      if (e.uid == uid) return e;
    }
    return null;
  }

  // Antal produceret pr. ordre fra databasens svar - vises med det samme, før listen er hentet igen
  final Map<int, int> _prodAntal = {};
  int _produceret(int poId) {
    final n = _enheder.where((e) => e.produksjonsordreId == poId).length;
    final svar = _prodAntal[poId] ?? 0;
    return svar > n ? svar : n;
  }

  Produksjonsordre? get _po {
    for (final o in _prodordrer) {
      if (o.id == _poId) return o;
    }
    return null;
  }

  Kundeordre? get _ko {
    for (final o in _kundeordrer) {
      if (o.id == _koId) return o;
    }
    return null;
  }

  String _poTekst(Produksjonsordre o) => '${o.ordrenr} · ${produktTekst(o.produkt)} · ${_produceret(o.id)}/${o.antall}';

  // Plukkede pr. produkt for kundeordren
  List<(Produkt? produkt, int produktId, int antal, int plukket)> _koLinjer(Kundeordre o) {
    final linjer = <(Produkt?, int, int, int)>[];
    for (final l in o.linjer) {
      final pluk = _enheder.where((e) => e.kundeordreId == o.id && e.produktId == l.produktId).length;
      linjer.add((l.produkt, l.produktId, l.antall, pluk));
    }
    return linjer;
  }

  // ---------------- NFC ----------------
  Future<void> _tjekNfc() async {
    final st = await _nfcStatus();
    if (!mounted) return;
    setState(() {
      if (kIsWeb) {
        _nfcFindes = webNfc.findes; // Web NFC: kun Chrome på Android
        _sim = !webNfc.findes || _simValgt;
      } else {
        _nfcFindes = st == NfcAvailability.enabled;
        _sim = st == null || st == NfcAvailability.unsupported; // kun når NFC slet ikke findes
      }
    });
    if (_nfcFindes) _startNfc();
  }

  Future<NfcAvailability?> _nfcStatus() async {
    if (kIsWeb) return null;
    try {
      return await NfcManager.instance.checkAvailability();
    } catch (_) {
      return null;
    }
  }

  Future<bool> _nfcKlar() async => kIsWeb ? webNfc.findes : await _nfcStatus() == NfcAvailability.enabled;

  void _tjekSimIgen() {
    _tjekNfc().then((_) {
      if (!mounted) return;
      if (_nfcFindes) {
        setState(() => _sim = false);
        visOk(context, 'NFC funnet – ekte brikker brukes');
      } else {
        visOk(context, 'Ingen NFC – brikke-ID skrives inn eller velges i en dialog');
      }
    });
  }

  // Web i Chrome på Android: skift mellem ægte NFC og simuleret brikke for hele appen
  // (Produksjon, Lager, Plukk, Service, Utskift). Trykket bruges også til Chromes NFC-tilladelse.
  Future<void> _skiftSim() async {
    setState(() {
      _simValgt = !_simValgt;
      _sim = _simValgt || !webNfc.findes;
    });
    if (_sim) {
      await _stopNfc();
      if (mounted) visOk(context, 'Simulert brikke – brikke-ID skrives inn eller velges i en dialog');
    } else {
      await _startNfc();
      if (!mounted) return;
      if (_nfcAktiv) {
        visOk(context, 'Ekte NFC – hold brikkene mot telefonen');
      } else {
        visFejl(context, webNfc.sisteFeil ?? 'NFC kunne ikke startes');
      }
    }
  }

  Future<void> _startNfc() async {
    if (_nfcAktiv) return;
    if (kIsWeb) {
      if (_simValgt) return;
      // Første gang kræver Chrome et tryk (tilladelse) - ellers startes NFC ved første handling
      if (!webNfc.findes) return;
      _nfcAktiv = await webNfc.start(_webChipFundet, (fejl) {
        if (mounted) visFejl(context, fejl);
      });
      return;
    }
    try {
      if (await NfcManager.instance.checkAvailability() != NfcAvailability.enabled) return;
      _nfcAktiv = true;
      await NfcManager.instance.startSession(
        pollingOptions: {NfcPollingOption.iso14443, NfcPollingOption.iso15693},
        onDiscovered: _chipFundet,
      );
    } catch (_) {
      _nfcAktiv = false;
    }
  }

  Future<void> _stopNfc() async {
    if (!_nfcAktiv) return;
    _nfcAktiv = false;
    if (kIsWeb) {
      webNfc.stop();
      return;
    }
    try {
      await NfcManager.instance.stopSession();
    } catch (_) {}
  }

  Future<void> _chipFundet(NfcTag tag) async {
    final id = NfcTagAndroid.from(tag)?.id;
    final uid = (id == null || id.isEmpty) ? null : hexKolon(id);
    if (uid != null && uid == _ignorerUid && (_laeser != null || _skriver != null)) return;

    final laes = _laeser;
    if (laes != null && !laes.isCompleted) {
      if (uid == null) {
        laes.completeError('Brikkens ID kunne ikke leses');
      } else {
        laes.complete(uid);
      }
      return;
    }
    final skriv = _skriver;
    if (skriv != null && !skriv.isCompleted) {
      try {
        skriv.complete(await _skrivChip(tag));
      } catch (e) {
        if (!skriv.isCompleted) skriv.completeError(e);
      }
      return;
    }

    // Chip holdt mod telefonen uden en igangværende handling: vis den
    ChipInfo? info;
    try {
      info = await analyserChip(tag);
    } catch (_) {
      info = null;
    }
    if (info == null || info.uid.isEmpty || !mounted) return;
    await _visFundet(info);
  }

  // Chip holdt mod telefonen uden en igangværende handling: vis den (APK og web)
  Future<void> _visFundet(ChipInfo info) async {
    setState(() => _sidste = info);
    if (info.uid == _senesteUid && DateTime.now().difference(_senesteTid).inSeconds < 10) return;
    Enhet? fundet;
    try {
      fundet = await datalag.hentEnhet(info.uid);
    } catch (_) {
      fundet = _enhed(info.uid);
    }
    if (!mounted) return;
    final kendt = fundet;
    if (kendt != null) datalag.loggAktivitet('app_oppslag');
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(kendt == null
            ? 'Ukjent brikke ${info.uid} (${info.chipType}).'
            : '${info.uid} – ${produktTekst(kendt.produkt)} – ${statusNavn[kendt.status]}'),
        duration: const Duration(seconds: 5),
        action: kendt == null
            ? SnackBarAction(label: 'Detaljer', onPressed: () => _visDetaljer(info))
            : SnackBarAction(label: 'Vis', onPressed: () => _aabnEnhed(info.uid)),
      ));
  }

  // ---------------- Web NFC (web-appen i Chrome på Android) ----------------
  ChipInfo _webInfo(WebBrikke b, {String? skrevet}) => ChipInfo(uid: b.uid, chipType: 'NFC-brikke (Web NFC)', sektioner: [
        MapEntry('Brikke', [
          MapEntry('ID', b.uid),
          const MapEntry('Lest med', 'Chrome på Android (Web NFC) – chiptype og hukommelse vises ikke'),
        ]),
        MapEntry('Innhold (NDEF)', [
          if (skrevet != null)
            MapEntry('URL (skrevet)', skrevet)
          else if (b.poster.isEmpty)
            const MapEntry('Innhold', 'Tom')
          else
            for (final p in b.poster) MapEntry(p.key, p.value.isEmpty ? '(tom post)' : p.value),
        ]),
      ]);

  Future<void> _webChipFundet(WebBrikke b) async {
    final uid = b.uid.isEmpty ? null : b.uid;
    if (uid != null && uid == _ignorerUid && (_laeser != null || _skriver != null)) return;
    final laes = _laeser;
    if (laes != null && !laes.isCompleted) {
      if (uid == null) {
        laes.completeError('Brikkens ID kunne ikke leses');
      } else {
        webNfc.vibrer();
        laes.complete(uid);
      }
      return;
    }
    final skriv = _skriver;
    if (skriv != null && !skriv.isCompleted) {
      try {
        if (uid == null) throw 'Brikkens ID kunne ikke leses';
        final status = _enhed(uid)?.status;
        if (status != null && status != 'produceret') {
          throw 'Enheten har status "${statusNavn[status]}" – den kan ikke produseres på nytt';
        }
        final url = kundeUrl(uid);
        await webNfc.skrivUrl(url);
        webNfc.vibrer();
        skriv.complete((uid, _webInfo(b, skrevet: url)));
      } catch (e) {
        if (!skriv.isCompleted) skriv.completeError(e);
      }
      return;
    }
    if (uid == null || !mounted) return;
    await _visFundet(_webInfo(b));
  }

  // Skriv kundesidens URL til chippen og kontrollæs. Intet netværk mens chippen holdes.
  Future<SkriveResultat> _skrivChip(NfcTag tag) async {
    final id = NfcTagAndroid.from(tag)?.id;
    if (id == null || id.isEmpty) throw 'Brikkens ID kunne ikke leses';
    final uid = hexKolon(id);
    final status = _enhed(uid)?.status;
    if (status != null && status != 'produceret') {
      throw 'Enheten har status "${statusNavn[status]}" – den kan ikke produseres på nytt';
    }
    final url = kundeUrl(uid);
    final payload = Uint8List.fromList([0x04, ...utf8.encode(url.replaceFirst('https://', ''))]);
    final besked = NdefMessage(records: [
      NdefRecord(
        typeNameFormat: TypeNameFormat.wellKnown,
        type: Uint8List.fromList([0x55]),
        identifier: Uint8List(0),
        payload: payload,
      ),
    ]);
    ChipInfo? foer;
    try {
      foer = await analyserChip(tag);
    } catch (_) {
      foer = null;
    }
    final ndef = NdefAndroid.from(tag);
    NdefMessage? lest;
    String? note;
    if (ndef != null) {
      if (!ndef.isWritable) throw 'Brikken er skrivebeskyttet (låst)';
      if (besked.byteLength > ndef.maxSize) {
        throw 'URL-en er ${besked.byteLength} bytes – brikken har bare plass til ${ndef.maxSize}';
      }
      // Android kan kaste IOException ved connect, hvis brikken lige har været åbnet med en anden
      // teknologi (analyse) eller blev rykket et øjeblik. Prøv op til 3 gange med en kort pause.
      lest = await _medForsoeg(() async {
        await ndef.writeNdefMessage(besked);
        return ndef.getNdefMessage();
      });
      final ok = lest != null && lest.records.isNotEmpty && _sammeBytes(lest.records.first.payload, payload);
      if (!ok) throw 'Kontrollesing feilet – URL-en står ikke på brikken';
    } else {
      final f = NdefFormatableAndroid.from(tag);
      if (f == null) throw 'Brikken støtter ikke NDEF';
      await _medForsoeg(() => f.format(besked));
      lest = besked;
      note = 'Ny brikke formatert – ikke kontrollest';
    }
    final info = foer == null ? null : medNdef(foer, ndef, lest, note: note);
    HapticFeedback.heavyImpact();
    return (uid, info);
  }

  static Future<T> _medForsoeg<T>(Future<T> Function() f) async {
    for (var i = 1;; i++) {
      try {
        return await f();
      } on PlatformException {
        if (i >= 3) rethrow;
        await Future.delayed(Duration(milliseconds: 150 * i));
      }
    }
  }

  static bool _sammeBytes(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  // Dialog i stedet for NFC. nyt=true: forslag til nyt simuleret ID. valg: kendte enheder at vælge imellem.
  Future<String?> _simDialog(String titel, String tekst,
      {bool nyt = false, List<Enhet> valg = const []}) async {
    final felt = TextEditingController(text: nyt ? naesteSimUid(_enheder) : (valg.isNotEmpty ? valg.first.uid : ''));
    String? fejl;
    return showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setD) {
        void brug(String v) {
          if (v.trim().isEmpty) {
            setD(() => fejl = 'Skriv inn eller velg et brikke-ID');
            return;
          }
          final u = normaliserUid(v);
          if (u == null) {
            setD(() => fejl = 'Ugyldig ID – 4-10 bytes hex, f.eks. 04:A1:B2:C3:D4:E5:F6');
          } else {
            Navigator.pop(ctx, u);
          }
        }

        return AlertDialog(
          title: const Row(children: [
            Icon(Icons.science, color: Colors.deepOrange),
            SizedBox(width: 8),
            Expanded(child: Text('Simulert brikke')),
          ]),
          content: SizedBox(
            width: double.maxFinite,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(titel, style: const TextStyle(fontWeight: FontWeight.bold)),
                Text(tekst),
                const SizedBox(height: 12),
                TextField(
                  controller: felt,
                  autofocus: true,
                  style: const TextStyle(fontFamily: monoFont),
                  textCapitalization: TextCapitalization.characters,
                  decoration: InputDecoration(
                    labelText: 'Brikke-ID',
                    hintText: '00:01:A1:B2:C3:D4:E5',
                    errorText: fejl,
                    suffixIcon: nyt
                        ? IconButton(
                            icon: const Icon(Icons.casino),
                            tooltip: 'Neste løpenummer',
                            onPressed: () => setD(() {
                              felt.text = naesteSimUid(_enheder);
                              fejl = null;
                            }),
                          )
                        : null,
                  ),
                  onSubmitted: brug,
                ),
                if (valg.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Text(nyt ? '… eller velg en kjent enhet:' : 'Velg enhet:',
                      style: const TextStyle(color: Colors.black54)),
                  Flexible(
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        for (final e in valg.take(40))
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: Text(e.uid, style: const TextStyle(fontFamily: monoFont)),
                            subtitle: Text(produktTekst(e.produkt)),
                            trailing: statusMaerke(e.status),
                            onTap: () => Navigator.pop(ctx, e.uid),
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Avbryt')),
            FilledButton(onPressed: () => brug(felt.text), child: const Text('Bruk ID')),
          ],
        );
      }),
    );
  }

  Widget _ventArk(BuildContext ctx, IconData ikon, String titel, String tekst, {String? lille, LogPost? sidst}) {
    final fejl = sidst?.ok == false;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (sidst != null) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: (fejl ? Colors.red : Colors.green).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text('Sist: ${sidst.uid}\n${sidst.tekst}',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: fejl ? Colors.red.shade800 : Colors.green.shade800)),
              ),
              const SizedBox(height: 14),
            ],
            Icon(ikon, size: 56),
            const SizedBox(height: 12),
            Text(titel, textAlign: TextAlign.center, style: const TextStyle(fontSize: 18)),
            const SizedBox(height: 8),
            Text(tekst, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.bold)),
            if (lille != null) ...[
              const SizedBox(height: 6),
              Text(lille, textAlign: TextAlign.center, style: const TextStyle(fontFamily: monoFont, fontSize: 12)),
            ],
            const SizedBox(height: 20),
            const CircularProgressIndicator(),
            const SizedBox(height: 28),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => Navigator.pop(ctx),
                icon: const Icon(Icons.close),
                label: const Text('Avbryt / ferdig'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  textStyle: const TextStyle(fontSize: 16),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Læs kun en chips ID. Returnerer LaestUid, fejl (Object) eller null = annulleret.
  Future<Object?> _laesUid(IconData ikon, String titel, String tekst,
      {List<Enhet> valg = const [], LogPost? sidst}) async {
    if (_sim) {
      final u = await _simDialog(
          titel, sidst == null ? tekst : '$tekst\nSist: ${sidst.uid} – ${sidst.tekst}',
          valg: valg);
      return u == null ? null : LaestUid(u);
    }
    if (!await _nfcKlar()) return 'NFC er slått av. Slå på NFC under Innstillinger → Tilkoblinger.';
    await _startNfc();
    if (!mounted) return null;
    if (kIsWeb && !_nfcAktiv) return webNfc.sisteFeil ?? 'NFC kunne ikke startes';
    final laes = Completer<String>();
    _laeser = laes;
    BuildContext? arkCtx;
    Object? resultat;
    void luk(Object r) {
      resultat = r;
      final c = arkCtx;
      if (c != null && c.mounted) Navigator.of(c).pop();
    }

    laes.future.then((u) => luk(LaestUid(u)), onError: (Object e) => luk(e));
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (ctx) {
        arkCtx = ctx;
        return _ventArk(ctx, ikon, titel, tekst, sidst: sidst);
      },
    );
    arkCtx = null;
    _laeser = null;
    if (!laes.isCompleted) laes.completeError('annulleret');
    return resultat;
  }

  // Vent på én chip der skal skrives (produktion)
  Future<Object?> _ventPaaSkriv(String titel, String tekst, {bool sim = false}) async {
    if (sim || _sim) {
      final u = await _simDialog(titel, tekst,
          nyt: true, valg: _enheder.where((e) => e.status == 'produceret').toList());
      if (u == null) return null;
      final st = _enhed(u)?.status;
      if (st != null && st != 'produceret') {
        return 'Enheten har status "${statusNavn[st]}" – den kan ikke produseres på nytt';
      }
      return (u, ChipInfo(uid: u, chipType: 'Simulert brikke', sektioner: [
        MapEntry('Simulering', [
          const MapEntry('Merk', 'Ingen fysisk brikke – opprettet i simulert modus'),
          MapEntry('URL', kundeUrl(u)),
        ]),
      ])) as SkriveResultat;
    }
    final skriv = Completer<SkriveResultat>();
    _skriver = skriv;
    BuildContext? arkCtx;
    Object? resultat;
    void luk(Object r) {
      resultat = r;
      final c = arkCtx;
      if (c != null && c.mounted) Navigator.of(c).pop();
    }

    skriv.future.then(luk, onError: (Object e) => luk(e));
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (ctx) {
        arkCtx = ctx;
        return _ventArk(
            ctx,
            Icons.precision_manufacturing,
            _ignorerUid == null
                ? 'Hold brikken stille mot telefonen\ntil den vibrerer'
                : 'Fjern brikken – hold den NESTE brikken mot telefonen',
            '$titel\n$tekst',
            lille: '$webSideUrl?id=<brikkens ID>');
      },
    );
    arkCtx = null;
    _skriver = null;
    if (!skriv.isCompleted) skriv.completeError('annulleret');
    return resultat;
  }

  Future<bool> _nfcParat() async {
    if (_sim) return true;
    if (kIsWeb) {
      await _startNfc(); // kaldes lige efter et tryk, så Chrome kan spørge om lov til NFC
      if (mounted && !_nfcAktiv) visFejl(context, webNfc.sisteFeil ?? 'NFC kunne ikke startes');
      return mounted && _nfcAktiv;
    }
    if (!await _nfcKlar()) {
      if (mounted) visFejl(context, 'NFC er slått av. Slå på NFC under Innstillinger → Tilkoblinger.');
      return false;
    }
    await _startNfc();
    return mounted && _nfcAktiv;
  }

  // Afvist enhed: 3 vibrationer + rød boks der skal bekræftes, før næste scanning
  Future<void> _visAfvisning(String uid, String fejl) async {
    for (var i = 0; i < 3; i++) {
      HapticFeedback.heavyImpact();
      await Future.delayed(const Duration(milliseconds: 180));
    }
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        icon: Icon(Icons.block, color: Colors.red.shade700, size: 40),
        title: Text('Avvist', style: TextStyle(color: Colors.red.shade800)),
        content: Text('$uid\n\n$fejl', textAlign: TextAlign.center),
        actions: [
          if (forklarFeil(fejl, evaluering) != null)
            TextButton(
                onPressed: () => visForklaring(ctx, fejl, forklarFeil(fejl, evaluering)!),
                child: const Text('Hva betyr dette?')),
          FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK')),
        ],
      ),
    );
  }

  // ---------------- Produktion ----------------
  Future<void> _produktionFlow() async {
    final po = _po;
    if (po == null) {
      visFejl(context, 'Velg en produksjonsordre');
      return;
    }
    final sim = _sim;
    if (!sim && !await _nfcParat()) return;
    _ignorerUid = null;
    try {
      while (mounted) {
        final o = _po;
        if (o == null) return;
        final r = await _ventPaaSkriv('Ordre ${o.ordrenr}',
            '${produktTekst(o.produkt)}\nbatch ${o.batch ?? '–'} · ${_produceret(o.id)}/${o.antall}',
            sim: sim);
        if (!mounted || r == null) return;
        if (r is! SkriveResultat) {
          visFejl(context, r, foran: 'Ikke lagret: ');
          return;
        }
        final (uid, info) = r;
        ProduksjonResultat svar;
        try {
          svar = await datalag.produserEnhet(uid, o.id, info?.toJson());
        } catch (e) {
          final avvist = e is DataFeil && e.avvist;
          if (mounted) visFejl(context, avvist ? 'Ikke lagret: ${fejlTekst(e)}' : 'Skrevet, men ikke lagret: ${fejlTekst(e)}');
          return;
        }
        if (!mounted) return;
        if (info != null) _sidste = info;
        _handlet(uid);
        final hvad = svar.ny ? 'ny' : 'endret';
        setState(() {
          _prodAntal[o.id] = svar.produsert; // "Produsert x av y" opdateres straks
          _logProd.insert(
              0, LogPost(uid, '${o.ordrenr}  ·  ${svar.produsert}/${svar.antall}${hvad == 'endret' ? '  ·  endret' : ''}', true));
        });
        await _hent();
        if (!mounted) return;
        if (svar.ferdig) {
          visOk(context, 'Ordre ${o.ordrenr} er ferdig (${svar.antall} stk.) – ' + (evaluering ? 'ferdigmelding er sendt til DemoERP' : 'klar for ferdigmelding i Sporing'));
          return;
        }
        visOk(context, sim ? '$uid lagret ($hvad) – simulert brikke' : '$uid skrevet, kontrollert og lagret ($hvad)');
        if (!_serie) return;
        if (!sim) _ignorerUid = uid;
      }
    } finally {
      _ignorerUid = null;
    }
  }

  // ---------------- Lager ----------------
  Future<void> _lagerFlow() async {
    if (!_enheder.any((e) => e.status == 'produceret')) {
      visOk(context, 'Ingen produserte enheter venter på lager');
      return;
    }
    if (!await _nfcParat()) return;
    _ignorerUid = null;
    LogPost? sidst;
    try {
      while (mounted) {
        final venter = _enheder.where((e) => e.status == 'produceret').toList();
        final r = await _laesUid(Icons.inventory_2, 'Hold enheten mot telefonen',
            'Legg på lager  ·  ${venter.length} venter',
            valg: venter, sidst: sidst);
        if (!mounted || r == null) return;
        if (r is! LaestUid) {
          visFejl(context, r);
          return;
        }
        _ignorerUid = r.uid;
        _handlet(r.uid);
        LagerResultat? s;
        String? avvist;
        try {
          s = await datalag.leggPaaLager(r.uid);
        } catch (e) {
          if (e is DataFeil && e.avvist) {
            avvist = e.melding;
          } else {
            if (mounted) visFejl(context, e);
            return;
          }
        }
        if (!mounted) return;
        final enh = _enhed(r.uid);
        final vnr = enh == null ? '' : '${enh.produkt?.varenr ?? ''}  ·  ';
        final LogPost post;
        if (s != null) {
          HapticFeedback.mediumImpact();
          post = s.alleredePaaLager
              ? LogPost(r.uid, '${vnr}var allerede på lager')
              : LogPost(r.uid, '${vnr}på lager', true);
        } else {
          post = LogPost(r.uid, 'Avvist: $avvist', false);
        }
        sidst = post;
        setState(() => _logLager.insert(0, post));
        if (s == null) await _visAfvisning(r.uid, avvist ?? '');
        await _hent();
        if (!mounted) return;
        if (!_enheder.any((x) => x.status == 'produceret')) {
          visOk(context, 'Alle produserte enheter er nå på lager');
          return;
        }
      }
    } finally {
      _ignorerUid = null;
    }
  }

  // ---------------- Pluk ----------------
  Future<void> _plukFlow() async {
    final ko = _ko;
    if (ko == null) {
      visFejl(context, 'Velg en kundeordre');
      return;
    }
    if (!await _nfcParat()) return;
    _ignorerUid = null;
    LogPost? sidst;
    try {
      while (mounted) {
        final o = _ko;
        if (o == null) return;
        final mangler = _koLinjer(o).fold<int>(0, (s, l) => s + max(0, l.$3 - l.$4));
        if (mangler == 0) {
          visOk(context, 'Ordre ${o.ordrenr} er ferdig plukket – ' + (evaluering ? 'send fra DemoERP' : 'send fra Sporing'));
          return;
        }
        final pids = {for (final l in _koLinjer(o)) l.$2};
        final r = await _laesUid(Icons.shopping_basket, 'Hold enheten mot telefonen',
            'Plukk til ${o.ordrenr} – ${o.kundenavn ?? ''}\nmangler $mangler',
            valg: _enheder
                .where((e) => (e.status == 'paa_lager' || e.status == 'produceret') && pids.contains(e.produktId))
                .toList(),
            sidst: sidst);
        if (!mounted || r == null) return;
        if (r is! LaestUid) {
          visFejl(context, r);
          return;
        }
        _ignorerUid = r.uid;
        _handlet(r.uid);
        PlukkResultat? s;
        String? avvist;
        try {
          s = await datalag.plukkEnhet(o.id, r.uid);
        } catch (e) {
          if (e is DataFeil && e.avvist) {
            avvist = e.melding;
          } else {
            if (mounted) visFejl(context, e);
            return;
          }
        }
        if (!mounted) return;
        final post = s != null
            ? LogPost(r.uid, '${o.ordrenr}  ·  plukket  ·  mangler ${s.mangler}', true)
            : LogPost(r.uid, 'Avvist: $avvist', false);
        sidst = post;
        setState(() => _logPluk.insert(0, post));
        if (s != null) {
          HapticFeedback.mediumImpact();
        } else {
          await _visAfvisning(r.uid, avvist ?? '');
        }
        await _hent();
      }
    } finally {
      _ignorerUid = null;
    }
  }

  Future<void> _fortrydPluk(String uid) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Angre plukking'),
        content: Text('$uid legges tilbake på lager.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Avbryt')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Angre')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await datalag.angrePlukk(uid);
      if (!mounted) return;
      setState(() => _logPluk.insert(0, LogPost(uid, 'Angret – lagt tilbake på lager')));
      visOk(context, '$uid lagt tilbake på lager');
    } catch (e) {
      if (mounted) visFejl(context, e);
    }
    if (mounted) await _hent();
  }

  // ---------------- Service ----------------
  Future<void> _hentService(String uid) async {
    setState(() => _svcHenter = true);
    try {
      final e = await datalag.hentEnhet(uid);
      final r = await datalag.hentRegistrering(uid);
      final h = await datalag.hentHendelser(uid, antall: 8);
      if (!mounted) return;
      setState(() {
        _svcUid = uid;
        _svc = e;
        _svcReg = r;
        _svcH = h;
      });
    } catch (e) {
      if (mounted) visFejl(context, e);
    } finally {
      if (mounted) setState(() => _svcHenter = false);
    }
  }

  Future<void> _serviceScan() async {
    final r = await _laesUid(Icons.build, 'Hold enheten mot telefonen', 'Service – oppslag', valg: _enheder);
    if (!mounted || r == null) return;
    if (r is! LaestUid) {
      visFejl(context, r);
      return;
    }
    _handlet(r.uid);
    if (_enhed(r.uid) != null) {
      try {
        await datalag.loggSkanning(r.uid, 'Service-skanning');
      } catch (_) {}
    }
    if (mounted) await _hentService(r.uid);
  }

  Future<void> _registrer() async {
    final uid = _svc?.uid;
    if (uid == null) return;
    final kunde = _svc?.kundenavn;
    final navn = TextEditingController(text: kunde ?? '');
    final email = TextEditingController();
    final plac = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Registrer garanti'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('Registrerer $uid for kunden (som kundesiden gjør). Garanti 12 måneder fra i dag.'),
            TextField(controller: navn, decoration: const InputDecoration(labelText: 'Kunde *')),
            TextField(
                controller: email,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'E-post')),
            TextField(controller: plac, decoration: const InputDecoration(labelText: 'Plassering / maskin')),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Avbryt')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Registrer')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      final s = await datalag.registrerGaranti(uid, navn.text.trim(), email.text.trim(), plac.text.trim());
      if (!mounted) return;
      visOk(context, 'Registrert – garanti til ${tidTekst(s.garantiSlutt)}');
      await _hentService(uid);
      await _hent();
    } catch (e) {
      if (mounted) visFejl(context, e);
    }
  }

  Future<void> _udskift() async {
    final gammel = _svc?.uid;
    if (gammel == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Skift ut enhet'),
        content: Text('Den gamle enheten $gammel merkes som utskiftet.\n\n'
            'Skann deretter den NYE enheten. Den må være produsert og overtar kunde, '
            'plassering og en ny garanti på 12 måneder.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Avbryt')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Skann ny enhet')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final r = await _laesUid(Icons.swap_horiz, 'Hold den NYE enheten mot telefonen', 'Erstatter $gammel',
        valg: _enheder
            .where((e) => ['produceret', 'paa_lager', 'plukket', 'sendt'].contains(e.status) && e.uid != gammel)
            .toList());
    if (!mounted || r == null) return;
    if (r is! LaestUid) {
      visFejl(context, r);
      return;
    }
    try {
      _handlet(r.uid);
      final m = await datalag.skiftUtEnhet(gammel, r.uid);
      if (!mounted) return;
      visOk(context, 'Skiftet ut: ${r.uid} erstatter $gammel${m.kunde == null ? '' : ' hos ${m.kunde}'}');
      await _hentService(r.uid);
      await _hent();
    } catch (e) {
      if (mounted) visFejl(context, e);
    }
  }

  Future<void> _kasser() async {
    final uid = _svc?.uid;
    if (uid == null) return;
    final aarsag = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Kasser enhet'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('$uid merkes som kassert. Garantien avsluttes.'),
          TextField(controller: aarsag, decoration: const InputDecoration(labelText: 'Årsak')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Avbryt')),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Kasser')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await datalag.kasserEnhet(uid, aarsag.text.trim());
      if (!mounted) return;
      visOk(context, '$uid kassert');
      await _hentService(uid);
      await _hent();
    } catch (e) {
      if (mounted) visFejl(context, e);
    }
  }

  // Bestilling registreres som hændelse - i Demo 3 kommer kundeordren fra ERP
  Future<void> _bestil() async {
    final e = _svc;
    if (e == null || _produkter.isEmpty) return;
    int? pid = e.produkt?.id;
    if (!_produkter.any((p) => p.id == pid)) pid = _produkter.first.id;
    var antal = 1;
    final kunde = TextEditingController(text: _svcReg?.kundeNavn ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Bestill ny'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            DropdownButtonFormField<int>(
              initialValue: pid,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Produkt'),
              items: [for (final p in _produkter) DropdownMenuItem(value: p.id, child: Text(produktTekst(p)))],
              onChanged: (v) => setD(() => pid = v),
            ),
            TextField(controller: kunde, decoration: const InputDecoration(labelText: 'Kunde')),
            const SizedBox(height: 12),
            Row(children: [
              const Text('Antall'),
              const Spacer(),
              IconButton(
                  icon: const Icon(Icons.remove_circle_outline),
                  onPressed: antal > 1 ? () => setD(() => antal--) : null),
              Text('$antal', style: const TextStyle(fontSize: 18)),
              IconButton(icon: const Icon(Icons.add_circle_outline), onPressed: () => setD(() => antal++)),
            ]),
            const Text('Bestillingen lagres som hendelse og sendes videre til ERP, der kundeordren opprettes.',
                style: TextStyle(color: Colors.black54, fontSize: 12)),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Avbryt')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Bestill')),
          ],
        ),
      ),
    );
    if (ok != true || pid == null || !mounted) return;
    final p = _produkter.firstWhere((x) => x.id == pid);
    final k = kunde.text.trim();
    try {
      await datalag.registrerBestilling(e.uid, '$antal × ${produktTekst(p)}${k.isEmpty ? '' : ' – $k'}');
      if (!mounted) return;
      visOk(context, 'Bestilling registrert: $antal × ${p.varenr}');
      await _hentService(e.uid);
    } catch (x) {
      if (mounted) visFejl(context, x);
    }
  }

  void _visDetaljer(ChipInfo info) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => ChipDetaljeSide(info: info)));
  }

  // Knapper på siden Enhed: hent enheden som i Service og udfør handlingen
  Future<void> _handlingFraEnhed(String uid, String h) async {
    await _hentService(uid);
    if (!mounted || _svc?.uid != uid) return;
    switch (h) {
      case 'registrer':
        await _registrer();
      case 'udskift':
        await _udskift();
      case 'bestil':
        await _bestil();
      case 'kasser':
        await _kasser();
    }
  }

  Future<void> _aabnEnhed(String uid) async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => EnhedSide(uid: uid, handling: _handlingFraEnhed)));
    _hent();
    if (_svc?.uid == uid) _hentService(uid);
  }

  // ---------------- UI ----------------
  Widget _logListe(String titel, List<LogPost> log) {
    final ok = log.where((p) => p.ok == true).length;
    final afvist = log.where((p) => p.ok == false).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 20),
        Text('$titel: $ok${afvist > 0 ? '  ·  avvist: $afvist' : ''}', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 6),
        for (final p in log.take(30))
          InkWell(
            onTap: p.ok == false && forklarFeil(p.tekst, evaluering) != null
                ? () => visForklaring(context, p.tekst, forklarFeil(p.tekst, evaluering)!)
                : null,
            child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(
                p.ok == true ? Icons.check_circle : (p.ok == false ? Icons.cancel : Icons.info_outline),
                size: 18,
                color: p.ok == true ? Colors.green : (p.ok == false ? Colors.red : Colors.grey),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(p.uid, style: const TextStyle(fontFamily: monoFont, fontSize: 12)),
                  Text(p.tekst,
                      style: TextStyle(fontSize: 12, color: p.ok == false ? Colors.red.shade700 : Colors.black54)),
                ]),
              ),
              if (p.ok == false && forklarFeil(p.tekst, evaluering) != null)
                Icon(Icons.help_outline, size: 18, color: Colors.red.shade300),
            ]),
          ),
          ),
      ],
    );
  }

  Widget _tomBesked(String tittel, List<String> punkter) => TomSkjerm(tittel: tittel, punkter: punkter, onOppdater: _hent);

  Widget _produktionFane() {
    final po = _po;
    return RefreshIndicator(
      onRefresh: _hent,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          DropdownButtonFormField<int>(
            key: ValueKey('po${_prodordrer.length}$_poId-${po == null ? 0 : _produceret(po.id)}'),
            initialValue: _poId,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Produksjonsordre', border: OutlineInputBorder()),
            items: [
              for (final o in _prodordrer)
                DropdownMenuItem(value: o.id, child: Text(_poTekst(o), overflow: TextOverflow.ellipsis)),
            ],
            onChanged: (v) => setState(() => _poId = v),
          ),
          if (po != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
              child: Column(children: [
                infoLinje('Produkt', produktTekst(po.produkt)),
                infoLinje('Batch', po.batch ?? '–'),
                infoLinje('Levering', tidTekst(po.leveringsdato)),
                infoLinje('Produsert', '${_produceret(po.id)} av ${po.antall}'),
                const SizedBox(height: 6),
                LinearProgressIndicator(value: _produceret(po.id) / po.antall),
              ]),
            ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Serie'),
            subtitle: const Text('Klar for neste brikke automatisk – stopper når ordren er ferdig'),
            value: _serie,
            onChanged: (v) => setState(() => _serie = v),
          ),
          storKnap(_sim ? 'Lagre enhet (simulert brikke)' : 'Skriv og lagre enhet', Icons.nfc,
              po == null ? null : _produktionFlow),
          if (_prodordrer.isEmpty && !_henter)
            _tomBesked('Ingen åpne produksjonsordrer', [
              evaluering
                  ? 'Opprett en produksjonsordre i DemoERP (fanen Produksjonsordrer) – eller bruk Nullstill demodata i menyen for å få startdataene tilbake.'
                  : 'Importer produksjonsordrer fra ERP i Sporing (web).',
              'Trykk Oppdater her.',
              'Velg ordren øverst og trykk «Skriv og lagre enhet».',
            ]),
          _logListe('Produsert i denne økten', _logProd),
        ],
      ),
    );
  }

  Widget _lagerFane() {
    final klar = _enheder.where((e) => e.status == 'produceret').length;
    final lager = _enheder.where((e) => e.status == 'paa_lager').length;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        infoLinje('Venter på lager', '$klar enhet(er) produsert'),
        infoLinje('På lager', '$lager enhet(er)'),
        const SizedBox(height: 12),
        storKnap('Skann inn på lager', Icons.inventory_2, _lagerFlow),
        const Padding(
          padding: EdgeInsets.only(top: 8),
          child: Text('Skann enhetene én etter én. Trykk «Avbryt / ferdig» når du er ferdig.',
              style: TextStyle(color: Colors.black54)),
        ),
        _logListe('Lagt på lager i denne økten', _logLager),
      ],
    );
  }

  Widget _plukFane() {
    final ko = _ko;
    final linjer = ko == null ? const <(Produkt?, int, int, int)>[] : _koLinjer(ko);
    return RefreshIndicator(
      onRefresh: _hent,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          DropdownButtonFormField<int>(
            key: ValueKey('ko${_kundeordrer.length}$_koId'),
            initialValue: _koId,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Kundeordre', border: OutlineInputBorder()),
            items: [
              for (final o in _kundeordrer)
                DropdownMenuItem(
                    value: o.id,
                    child: Text('${o.ordrenr} · ${o.kundenavn ?? ''}${o.status == 'plukket' ? ' · plukket' : ''}',
                        overflow: TextOverflow.ellipsis)),
            ],
            onChanged: (v) => setState(() => _koId = v),
          ),
          if (ko != null) ...[
            const SizedBox(height: 8),
            infoLinje('Kunde', '${ko.kundenavn ?? '–'} ${ko.kundenr == null ? '' : '(${ko.kundenr})'}'),
            infoLinje('Levering', tidTekst(ko.leveringsdato)),
            Card(
              child: Column(children: [
                for (final l in linjer)
                  ListTile(
                    dense: true,
                    leading: Icon(l.$4 >= l.$3 ? Icons.check_circle : Icons.radio_button_unchecked,
                        color: l.$4 >= l.$3 ? Colors.green : null),
                    title: Text(produktTekst(l.$1)),
                    trailing: Text('${l.$4} / ${l.$3}', style: const TextStyle(fontSize: 16)),
                  ),
              ]),
            ),
            for (final e in _enheder.where((e) => e.kundeordreId == ko.id && e.status == 'plukket'))
              ListTile(
                dense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                title: Text(e.uid, style: const TextStyle(fontFamily: monoFont)),
                subtitle: Text(produktTekst(e.produkt)),
                trailing: TextButton.icon(
                  icon: const Icon(Icons.undo),
                  label: const Text('Angre'),
                  onPressed: () => _fortrydPluk(e.uid),
                ),
              ),
          ],
          const SizedBox(height: 8),
          storKnap(ko?.status == 'plukket' ? 'Ferdig plukket' : 'Skann og plukk', Icons.shopping_basket,
              ko == null || ko.status == 'plukket' ? null : _plukFlow),
          if (ko?.status == 'plukket')
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(evaluering ? 'Send og skriv ut følgeseddel i DemoERP.' : 'Send og skriv ut følgeseddel i Sporing (web).',
                  style: const TextStyle(color: Colors.black54)),
            ),
          if (_kundeordrer.isEmpty && !_henter)
            _tomBesked('Ingen åpne kundeordrer', [
              evaluering
                  ? 'Opprett en kundeordre i DemoERP (fanen Kundeordrer) – eller bruk Nullstill demodata i menyen.'
                  : 'Importer kundeordrer fra ERP i Sporing (web).',
              'Trykk Oppdater her.',
              'Velg ordren øverst og trykk «Skann og plukk».',
            ]),
          _logListe('Plukket i denne økten', _logPluk),
        ],
      ),
    );
  }

  Widget _serviceFane() {
    final en = _svc;
    final tema = Theme.of(context);
    final ukendt = _svcUid != null && en == null;
    final status = en?.status ?? '';
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        storKnap('Skann enhet', Icons.nfc, _svcHenter ? null : _serviceScan),
        const SizedBox(height: 16),
        if (_svcHenter) const Center(child: CircularProgressIndicator()),
        if (!_svcHenter && _svcUid == null)
          const Padding(
            padding: EdgeInsets.only(top: 24),
            child: Text('Skann en enhet for å se historikk og garanti,\nregistrere, skifte ut eller bestille ny.',
                textAlign: TextAlign.center, style: TextStyle(color: Colors.black54)),
          ),
        if (!_svcHenter && ukendt)
          Card(
            color: Colors.red.shade50,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Ukjent enhet', style: tema.textTheme.titleMedium?.copyWith(color: Colors.red.shade800)),
                const SizedBox(height: 6),
                Text('$_svcUid er ikke produsert i systemet – mulig kopi.'),
              ]),
            ),
          ),
        if (!_svcHenter && en != null) ...[
          Card(
            color: tema.colorScheme.primaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(
                      child: Text(en.uid, style: tema.textTheme.titleMedium?.copyWith(fontFamily: monoFont))),
                  statusMaerke(status),
                ]),
                const SizedBox(height: 10),
                infoLinje('Produkt', produktTekst(en.produkt)),
                infoLinje('Batch', en.batch ?? '–'),
                infoLinje('Kundeordre', en.kundeordreNr == null ? '–' : '${en.kundeordreNr} ${en.kundenavn ?? ''}'),
                infoLinje('Kunde', _svcReg?.kundeNavn ?? 'ikke registrert'),
                infoLinje('Plassering', _svcReg?.plassering ?? '–'),
                infoLinje('Garanti', garantiTekst(_svcReg, status)),
              ]),
            ),
          ),
          if (status == 'produceret' || status == 'paa_lager' || status == 'plukket')
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 4),
              child: Text('Ikke sendt fra produsent – garanti kan først registreres etter forsendelse.',
                  style: TextStyle(color: Colors.deepOrange)),
            ),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            FilledButton.tonalIcon(
              onPressed: status == 'sendt' || status == 'leveret' ? _registrer : null,
              icon: const Icon(Icons.verified),
              label: const Text('Registrer garanti'),
            ),
            FilledButton.tonalIcon(
              onPressed: status == 'udskiftet' || status == 'kasseret' ? null : _udskift,
              icon: const Icon(Icons.swap_horiz),
              label: const Text('Skift ut'),
            ),
            FilledButton.tonalIcon(onPressed: _bestil, icon: const Icon(Icons.shopping_cart), label: const Text('Bestill ny')),
            FilledButton.tonalIcon(
              onPressed: status == 'udskiftet' || status == 'kasseret' ? null : _kasser,
              icon: const Icon(Icons.delete_outline),
              label: const Text('Kasser'),
            ),
          ]),
          Wrap(alignment: WrapAlignment.center, children: [
            TextButton.icon(
              onPressed: () => _aabnEnhed(en.uid),
              icon: const Icon(Icons.history),
              label: const Text('Vis alt / legg til notat'),
            ),
            kundesideKnap(context, en.uid),
          ]),
          overskrift(context, 'Siste hendelser'),
          for (final h in _svcH)
            ListTile(
              dense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              title: Text('${hTekst(h.type)}  ·  ${h.kilde}  ·  ${tidTekst(h.tid)}'),
              subtitle: h.tekst == null ? null : Text('${h.tekst}'),
            ),
        ],
      ],
    );
  }

  Widget _enhederFane() {
    if (_henter) return const Center(child: CircularProgressIndicator());
    final liste = _enheder.where((e) => _filter == 'alle' || e.status == _filter).toList();
    final antal = <String, int>{};
    for (final e in _enheder) {
      antal[e.status] = (antal[e.status] ?? 0) + 1;
    }
    return Column(children: [
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
        child: Row(children: [
          for (final s in ['alle', ...statusNavn.keys])
            if (s == 'alle' || (antal[s] ?? 0) > 0)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  label: Text(s == 'alle' ? 'alle (${_enheder.length})' : '${statusNavn[s]} (${antal[s]})'),
                  selected: _filter == s,
                  onSelected: (_) => setState(() => _filter = s),
                ),
              ),
        ]),
      ),
      Expanded(
        child: RefreshIndicator(
          onRefresh: _hent,
          child: liste.isEmpty
              ? ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.all(16), children: [
                  TomSkjerm(tittel: 'Ingen enheter ennå', onOppdater: _hent, punkter: const [
                    'Enheter blir til når brikker skrives i Produksjon.',
                    'Gå til Produksjon, velg en ordre og trykk «Skriv og lagre enhet».',
                    'Står et filter øverst på noe annet enn «alle»? Velg «alle».',
                  ]),
                ])
              : ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  itemCount: liste.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, i) {
                    final e = liste[i];
                    // plukket/sendt: vis hvilken kundeordre enheden hører til
                    final ko = e.kundeordreId == null
                        ? null
                        : _kundeordrer.where((k) => k.id == e.kundeordreId).firstOrNull;
                    return ListTile(
                      title: Text(e.uid, style: const TextStyle(fontFamily: monoFont)),
                      subtitle: Text.rich(TextSpan(children: [
                        TextSpan(text: '${produktTekst(e.produkt)}  ·  batch ${e.batch ?? '–'}\n'
                            'produsert ${tidTekst(e.produsert)}'),
                        if (ko != null)
                          TextSpan(
                              text: '\n→ ${ko.ordrenr} · ${ko.kundenavn ?? ''}',
                              style: const TextStyle(color: Colors.purple, fontWeight: FontWeight.w500)),
                      ])),
                      isThreeLine: true,
                      trailing: statusMaerke(e.status),
                      onTap: () => _aabnEnhed(e.uid),
                    );
                  },
                ),
        ),
      ),
    ]);
  }

  // Brugeren nulstiller selv sine demodata til startdata (skriv NULLSTILL - store/små bogstaver ligegyldigt)
  Future<void> _nullstillDemo() async {
    final ord = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, sett) => AlertDialog(
          scrollable: true,
          icon: Icon(Icons.restart_alt, color: Colors.red.shade700, size: 36),
          title: const Text('Nullstill demodata'),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Alle dine enheter, hendelser, ordrer, forsendelser og importer slettes, '
                'og startdataene legges inn igjen:\n'
                '• produktene P-100, P-110, P-200 og P-300\n'
                '• produksjonsordrene PO-1001, PO-1002 og PO-1003\n'
                '• kundeordrene KO-5001 og KO-5002\n\n'
                'Brikkene trenger ikke tømmes – de kan produseres på nytt. '
                'Andre brukeres data berøres ikke.'),
            const SizedBox(height: 12),
            TextField(
              controller: ord,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Skriv NULLSTILL for å bekrefte'),
              onChanged: (_) => sett(() {}),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Avbryt')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
              onPressed: ord.text.trim().toUpperCase() == 'NULLSTILL' ? () => Navigator.pop(ctx, true) : null,
              child: const Text('Nullstill'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await datalag.nullstillDemo(kilde: 'app');
      if (!mounted) return;
      setState(() {
        _poId = null;
        _koId = null;
        _prodAntal.clear();
        _sidste = null;
        _svcUid = null;
        _svc = null;
        _svcReg = null;
        _svcH = [];
        _fane = 0;
      });
      await _hent();
      if (mounted) visOk(context, 'Startdata er lagt inn – du kan starte på Produksjon');
    } catch (e) {
      if (mounted) visFejl(context, e, foran: 'Ikke nullstilt: ');
    }
  }

  Future<void> _loggUt() async {
    try {
      await datalag.loggUt();
    } catch (e) {
      if (mounted) visFejl(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final email = datalag.innloggetEpost;
    final smal = MediaQuery.sizeOf(context).width < 430;
    return Scaffold(
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Text(appNavn),
            if (_kanNullstille)
              Container(
                margin: const EdgeInsets.only(left: 8),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(color: const Color(0xFFD9822B), borderRadius: BorderRadius.circular(4)),
                child: const Text('EVALUERING',
                    style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: .5)),
              ),
          ]),
          Text('$appVersion${_sim ? '  ·  SIMULERT BRIKKE' : ''}  ·  $email',
              maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall),
        ]),
        actions: [
          IconButton(icon: const Icon(Icons.help_outline), tooltip: 'Hjelp', onPressed: () => visHjelp(context, _fane, evaluering)),
          if (kIsWeb && webNfc.findes)
            IconButton(
              icon: Icon(_sim ? Icons.science : Icons.nfc),
              color: _sim ? Colors.deepOrange : null,
              tooltip: _sim ? 'Simulert brikke – trykk for ekte NFC' : 'Ekte NFC – trykk for simulert brikke',
              onPressed: _skiftSim,
            )
          else if (_sim)
            IconButton(
              icon: const Icon(Icons.science),
              color: Colors.deepOrange,
              tooltip: 'Simulert brikke (ingen NFC)',
              onPressed: _tjekSimIgen,
            ),
          if (!smal) ...[
            IconButton(
              icon: const Icon(Icons.memory),
              tooltip: 'Sist skannede brikke',
              onPressed: _sidste == null ? null : () => _visDetaljer(_sidste!),
            ),
            IconButton(icon: const Icon(Icons.refresh), tooltip: 'Oppdater', onPressed: _hent),
            IconButton(icon: const Icon(Icons.logout), tooltip: 'Logg ut', onPressed: _loggUt),
            if (_kanNullstille)
              PopupMenuButton<String>(
                tooltip: 'Mer',
                onSelected: (_) => _nullstillDemo(),
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'nullstill', child: ListTile(leading: Icon(Icons.restart_alt), title: Text('Nullstill demodata'))),
                ],
              ),
          ] else
            PopupMenuButton<String>(
              tooltip: 'Menu',
              onSelected: (v) {
                switch (v) {
                  case 'sidste':
                    if (_sidste != null) _visDetaljer(_sidste!);
                  case 'opdater':
                    _hent();
                  case 'nullstill':
                    _nullstillDemo();
                  case 'logud':
                    _loggUt();
                }
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: 'sidste',
                  enabled: _sidste != null,
                  child: const ListTile(leading: Icon(Icons.memory), title: Text('Sist skannede brikke')),
                ),
                const PopupMenuItem(value: 'opdater', child: ListTile(leading: Icon(Icons.refresh), title: Text('Oppdater'))),
                if (_kanNullstille)
                  const PopupMenuItem(value: 'nullstill', child: ListTile(leading: Icon(Icons.restart_alt), title: Text('Nullstill demodata'))),
                const PopupMenuItem(value: 'logud', child: ListTile(leading: Icon(Icons.logout), title: Text('Logg ut'))),
              ],
            ),
        ],
      ),
      body: switch (_fane) {
        0 => _produktionFane(),
        1 => _lagerFane(),
        2 => _plukFane(),
        3 => _serviceFane(),
        _ => _enhederFane(),
      },
      bottomNavigationBar: NavigationBar(
        selectedIndex: _fane,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        onDestinationSelected: (i) {
          setState(() => _fane = i);
          if (i != 3) _hent(); // altid friske data (ordrer kan være importeret i oversigten)
        },
        destinations: [
          const NavigationDestination(icon: Icon(Icons.precision_manufacturing), label: 'Produksjon'),
          const NavigationDestination(icon: Icon(Icons.inventory_2), label: 'Lager'),
          const NavigationDestination(icon: Icon(Icons.shopping_basket), label: 'Plukk'),
          const NavigationDestination(icon: Icon(Icons.build), label: 'Service'),
          NavigationDestination(icon: const Icon(Icons.list), label: 'Enheter (${_enheder.length})'),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Én enhed: data, ordrer, registrering, hændelser
// ---------------------------------------------------------------------------
class EnhedSide extends StatefulWidget {
  const EnhedSide({super.key, required this.uid, this.handling});
  final String uid;
  final Future<void> Function(String uid, String handling)? handling;

  @override
  State<EnhedSide> createState() => _EnhedSideState();
}

class _EnhedSideState extends State<EnhedSide> {
  Enhet? _e;
  Registrering? _reg;
  List<Hendelse> _h = [];
  bool _henter = true;

  @override
  void initState() {
    super.initState();
    datalag.loggAktivitet('app_oppslag');
    _hent();
  }

  Future<void> _hent() async {
    try {
      final e = await datalag.hentEnhet(widget.uid);
      final r = await datalag.hentRegistrering(widget.uid);
      final h = await datalag.hentHendelser(widget.uid);
      if (!mounted) return;
      setState(() {
        _e = e;
        _reg = r;
        _h = h;
      });
    } catch (e) {
      if (mounted) visFejl(context, e);
    } finally {
      if (mounted) setState(() => _henter = false);
    }
  }

  Future<void> _tilfoejNote() async {
    final c = TextEditingController();
    final tekst = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Notat til enheten'),
        content: TextField(
          controller: c,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'Tekst'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Avbryt')),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: const Text('Lagre')),
        ],
      ),
    );
    if (tekst == null || tekst.isEmpty) return;
    try {
      await datalag.lagreNotat(widget.uid, tekst);
      await _hent();
    } catch (e) {
      if (mounted) visFejl(context, e);
    }
  }

  Future<void> _udfoer(String h) async {
    final f = widget.handling;
    if (f == null) return;
    await f(widget.uid, h);
    if (mounted) await _hent();
  }

  ChipInfo? get _detaljer {
    final d = _e?.detaljer;
    if (d == null) return null;
    try {
      return ChipInfo.fromJson(d);
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final e = _e;
    final det = _detaljer;
    final st = e?.status;
    final afsluttet = st == 'udskiftet' || st == 'kasseret';
    return Scaffold(
      appBar: AppBar(
        title: const Text('Enhet'),
        actions: [
          IconButton(
              icon: const Icon(Icons.open_in_new),
              tooltip: 'Åpne kundeside',
              onPressed: () => aabnKundeside(context, widget.uid)),
          IconButton(
              icon: const Icon(Icons.link),
              tooltip: 'Kopier lenke til kundeside',
              onPressed: () => kopierKundeUrl(context, widget.uid)),
          IconButton(
            icon: const Icon(Icons.memory),
            tooltip: 'Brikkedetaljer',
            onPressed: det == null
                ? null
                : () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ChipDetaljeSide(info: det))),
          ),
        ],
      ),
      floatingActionButton: e == null
          ? null
          : FloatingActionButton.extended(
              onPressed: _tilfoejNote, icon: const Icon(Icons.note_add), label: const Text('Notat')),
      body: _henter
          ? const Center(child: CircularProgressIndicator())
          : e == null
              ? const Center(child: Text('Enheten finnes ikke i databasen'))
              : RefreshIndicator(
                  onRefresh: _hent,
                  child: ListView(
                    padding: const EdgeInsets.all(12),
                    children: [
                      Card(
                        color: tema.colorScheme.primaryContainer,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Row(children: [
                              Expanded(
                                  child: SelectableText(e.uid,
                                      style: tema.textTheme.titleMedium?.copyWith(fontFamily: monoFont))),
                              statusMaerke(e.status),
                            ]),
                            const SizedBox(height: 10),
                            infoLinje('Produkt', produktTekst(e.produkt)),
                            infoLinje('Kategori', e.produkt?.kategori ?? '–'),
                            infoLinje('Batch', e.batch ?? '–'),
                            infoLinje('Produsert', tidTekst(e.produsert)),
                            infoLinje('Endret', tidTekst(e.endret)),
                            infoLinje('Brikketype', det?.chipType ?? '–'),
                          ]),
                        ),
                      ),
                      if (widget.handling != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Wrap(spacing: 8, runSpacing: 8, children: [
                            FilledButton.tonalIcon(
                              onPressed: st == 'sendt' || st == 'leveret' ? () => _udfoer('registrer') : null,
                              icon: const Icon(Icons.verified),
                              label: const Text('Registrer garanti'),
                            ),
                            FilledButton.tonalIcon(
                              onPressed: afsluttet ? null : () => _udfoer('udskift'),
                              icon: const Icon(Icons.swap_horiz),
                              label: const Text('Skift ut'),
                            ),
                            FilledButton.tonalIcon(
                              onPressed: () => _udfoer('bestil'),
                              icon: const Icon(Icons.shopping_cart),
                              label: const Text('Bestill ny'),
                            ),
                            FilledButton.tonalIcon(
                              onPressed: afsluttet ? null : () => _udfoer('kasser'),
                              icon: const Icon(Icons.delete_outline),
                              label: const Text('Kasser'),
                            ),
                          ]),
                        ),
                      overskrift(context, 'Ordrer'),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(children: [
                            infoLinje('Produksjonsordre', e.produksjonsordreNr ?? '–'),
                            infoLinje('Kundeordre',
                                e.kundeordreNr == null ? '–' : '${e.kundeordreNr} – ${e.kundenavn ?? ''} ${e.kundenr ?? ''}'),
                            infoLinje('Sendt', e.sendt == null ? '–' : '${tidTekst(e.sendt)}  ${e.fraktnr ?? ''}'),
                          ]),
                        ),
                      ),
                      overskrift(context, 'Kunde / garanti'),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: _reg == null
                              ? const Text('Ikke registrert hos kunde ennå')
                              : Column(children: [
                                  infoLinje('Kunde', _reg!.kundeNavn),
                                  infoLinje('E-mail', _reg!.epost ?? '–'),
                                  infoLinje('Plassering', _reg!.plassering ?? '–'),
                                  infoLinje('Garanti', garantiTekst(_reg, e.status)),
                                ]),
                        ),
                      ),
                      overskrift(context, 'Hendelser (${_h.length})'),
                      Card(
                        child: Column(children: [
                          for (final h in _h)
                            ListTile(
                              dense: true,
                              title: Text('${hTekst(h.type)}  ·  ${h.kilde}'),
                              subtitle: Text('${tidTekst(h.tid)}${h.tekst == null ? '' : '\n${h.tekst}'}'),
                            ),
                          if (_h.isEmpty) const Padding(padding: EdgeInsets.all(14), child: Text('Ingen hendelser')),
                        ]),
                      ),
                      const SizedBox(height: 80),
                    ],
                  ),
                ),
    );
  }
}

// ---------------------------------------------------------------------------
// Chip-detaljer (samme som Demo 1 og 2)
// ---------------------------------------------------------------------------
class ChipDetaljeSide extends StatelessWidget {
  const ChipDetaljeSide({super.key, required this.info});
  final ChipInfo info;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final t = info.tid;
    String to(int n) => n.toString().padLeft(2, '0');
    final tid = '${to(t.day)}.${to(t.month)}.${t.year} ${to(t.hour)}:${to(t.minute)}:${to(t.second)}';
    return Scaffold(
      appBar: AppBar(
        title: const Text('Brikkedetaljer'),
        actions: [
          IconButton(
            icon: const Icon(Icons.copy),
            tooltip: 'Kopier alt',
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: info.somTekst()));
              if (context.mounted) visOk(context, 'Kopiert til utklippstavlen');
            },
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            Card(
              color: tema.colorScheme.primaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(info.chipType, style: tema.textTheme.titleLarge),
                  const SizedBox(height: 8),
                  SelectableText(info.uid.isEmpty ? '–' : info.uid,
                      style: tema.textTheme.titleMedium?.copyWith(fontFamily: monoFont)),
                  const SizedBox(height: 4),
                  Text('Skannet $tid', style: tema.textTheme.bodySmall),
                ]),
              ),
            ),
            for (final s in info.sektioner) ...[
              overskrift(context, s.key),
              Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  child: Column(children: [
                    for (final f in s.value)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          SizedBox(
                            width: 130,
                            child: Text(f.key,
                                style: tema.textTheme.bodyMedium?.copyWith(color: tema.colorScheme.onSurfaceVariant)),
                          ),
                          Expanded(child: SelectableText(f.value)),
                        ]),
                      ),
                  ]),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
