// DigJim NFC Admin - admin-appen (APK og web /admin/)                       version 261201l
// Kun for administratorer (tabel d3_admin i databasen). Databasen afviser alle andre.
// Faner: Brukere (statistikk, aktivitet, nullstill, eksport) · Brikker (finn brikke, mistenkelige)
//        · NFC (læs brikker, opslag hos alle brugere) · System (status, adminlogg) · Selvtest (73 trinn).
// Alle datakald går gennem datalaget lib/data (samme som brugerappen). Tekster på norsk.
//
// Version 261201l: Første udgave som Flutter-app (APK + web). Erstatter HTML-admin-siden (261201k).
// Version 261219a: NFC-fanen gjenkjenner også brikker skrevet med ny kunde-URL (/tracking/id/).
// Version 261218b: System-fanen viser hendelsesstatistikk med periodevalg (7/30/90/egendefinert):
//                  oppsummering, pr. dag (søyler), pr. type og mest aktive brikker (klikk til Finn brikke).
//                  Kunde-URL rettet til /tracking/id/.
// Version 261201m: Nullstill-dialogen kan rulles, så tastaturet ikke dækker feltet og knapperne.
// Version 261201n: Tømning af brikker (SLETT ALT, Tøm) fjernet fra NFC-fanen - NFC Tools bruges i stedet.
// Version 261201o: Opdatering af gamle v3-links fjernet - NFC-fanen læser kun (v3 vises som "Demo 3").
// Version 261202a: NFC-fejl fra Android vises som kort norsk tekst.
// Version 261202b: Fejl vises i 10 sek. med knappen "Kopier" (hele fejlteksten til udklipsholderen).
// Version 261202f: System-fanen viser databasestørrelse mod 500 MB, aktivitet/pause, sikkerhedskopi og tabeller (kræver d3_12).
// Version 261202g: Finn brikke viser permanent historikk (overlever nullstilling, persondata krypteret i db - kræver d3_13).
// Version 261202i: System-fanen viser seneste "hold vågen"-kald (grøn under 4 dage, ellers rød - kræver d3_15).
// Version 261206a: System → Evaluering (d3_20): status + knap kun for udvikleren; EVALUERING-mærke i titlen.
// Version 261207c: Datoer vises i norsk format (dd.mm.åååå tt:mm).
// Version 261213c: Fælles versionsnummer i alle dele.
// Version 261213a: "i dag"/"i går"/"for N dager siden" regnes i kalenderdage (lokal tid), ikke hele døgn.
// Version 261207b: Selvtest trin 37 - under evaluering forventes ferdigmeldingen sendt automatisk (d3_22).
// Version 261207a: «Oversikt» heter nå «Sporing» (aktivitet, kilde-navn).
// Version 261205p: Ingen funktionsændring - test af ny OneDrive-struktur.
// Version 261205a: System → Demo: kontakt "Brukere kan nullstille selv"; NULLSTILL accepteres også med små bogstaver.
// Version 261202p: System → Aktivitet viser seneste aktivitet pr. bruker med tid og aktivitet (kræver d3_16).
import 'dart:convert';
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'data/datalag.dart';
import 'fil.dart';
import 'nfc_fane.dart';
import 'selvtest.dart';

const appNavn = 'DigJim NFC Admin';
const appVersion = '261219a';

// Kundesiden. Denne adresse skrives på brikken (samme som brugerappen).
const webSideUrl = 'https://digjim-as.github.io/tracking/id/';
const String? monoFont = kIsWeb ? null : 'monospace';

String kundeUrl(String uid) => '$webSideUrl?id=${uid.replaceAll(':', '')}';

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

const haendelseNavn = {
  'garanti_data': 'garantidata (kunde)',
  'slettet': 'slettet ved nullstilling',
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

const handlingNavn = {
  'nullstilt': 'Nullstilt bruker',
  'eksport': 'Eksport av bruker',
  'nfc_toemt': 'NFC: brikke tømt',
  'nfc_oppdatert': 'NFC: lenke oppdatert',
  'nfc_laast': 'NFC: brikke låst',
  'selvtest': 'Selvtest',
  'innlogget': 'Innlogget',
  'glemt_kunde': 'GDPR: kunde glemt i brikkeloggen',
  'innstilling': 'Innstilling endret',
};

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
void visFejl(BuildContext context, Object e) {
  final alt = e is DataFeil ? e.melding : e.toString();
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(fejlTekst(e)),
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

String _to(int n) => n.toString().padLeft(2, '0');

String tidTekst(dynamic v) {
  if (v == null) return '–';
  // Norsk visning: dd.mm.åååå tt:mm - en ren dato (åååå-mm-dd) vises som dd.mm.åååå
  final s = v.toString();
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(s);
  if (m != null) return '${m[3]}.${m[2]}.${m[1]}';
  final d = DateTime.tryParse(s)?.toLocal();
  if (d == null) return s;
  return '${_to(d.day)}.${_to(d.month)}.${d.year} ${_to(d.hour)}:${_to(d.minute)}';
}

String stempel() {
  final d = DateTime.now();
  return '${d.year}${_to(d.month)}${_to(d.day)}_${_to(d.hour)}${_to(d.minute)}';
}

Widget infoLinje(String navn, String vaerdi) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 130, child: Text(navn, style: const TextStyle(color: Colors.black54))),
        Expanded(child: SelectableText(vaerdi)),
      ]),
    );

/// Web: filen hentes ned. APK: indholdet kopieres til udklipsholderen (kan sættes ind i en e-mail).
Future<void> gemFil(BuildContext context, String navn, String tekst, String type) async {
  if (kanLasteNed) {
    lastNed(navn, tekst, type);
    visOk(context, 'Lagret: $navn');
  } else {
    await Clipboard.setData(ClipboardData(text: tekst));
    if (context.mounted) visOk(context, 'Kopiert til utklippstavlen ($navn) – lim inn i f.eks. en e-post');
  }
}

String csv(List<List<Object?>> linjer) {
  String felt(Object? v) {
    final s = v?.toString() ?? '';
    return RegExp(r'[;"\n\r]').hasMatch(s) ? '"${s.replaceAll('"', '""')}"' : s;
  }

  return '﻿${linjer.map((r) => r.map(felt).join(';')).join('\r\n')}\r\n';
}

/// Åbner Finn brikke for [uid] som egen side (fx fra NFC-fanen).
void aabnBrikke(BuildContext context, String uid) {
  Navigator.of(context).push(MaterialPageRoute(
    builder: (_) => Scaffold(appBar: AppBar(title: Text('Brikke $uid')), body: BrikkerFane(startId: uid)),
  ));
}

// ---------------------------------------------------------------------------
// App, login og adgang
// ---------------------------------------------------------------------------
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final configOk = await datalag.start();
  runApp(AdminApp(configOk: configOk));
}

class AdminApp extends StatelessWidget {
  const AdminApp({super.key, required this.configOk});
  final bool configOk;

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: appNavn,
        debugShowCheckedModeBanner: false,
        theme: ThemeData(colorSchemeSeed: const Color(0xFF8A3B2B), useMaterial3: true),
        home: configOk ? const AuthGate() : const ManglerConfig(),
        scrollBehavior: const MaterialScrollBehavior().copyWith(dragDevices: {
          PointerDeviceKind.touch,
          PointerDeviceKind.mouse,
          PointerDeviceKind.trackpad,
          PointerDeviceKind.stylus,
        }),
      );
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
        builder: (context, _) => datalag.erInnlogget ? AdminPort(key: ValueKey(datalag.innloggetEpost)) : const LoginSide(),
      );
}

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
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('$appNavn – logg inn')),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(24), children: [
              TextField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'E-post')),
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
              const Text('Kun for administratorer · versjon $appVersion',
                  textAlign: TextAlign.center, style: TextStyle(color: Colors.grey)),
            ]),
          ),
        ),
      );
}

/// Kontrollerer i databasen at brugeren er administrator.
class AdminPort extends StatefulWidget {
  const AdminPort({super.key});

  @override
  State<AdminPort> createState() => _AdminPortState();
}

class _AdminPortState extends State<AdminPort> {
  bool? _admin;

  @override
  void initState() {
    super.initState();
    datalag.erAdmin().then((ok) {
      if (!mounted) return;
      setState(() => _admin = ok);
      if (ok) datalag.loggAdminhandling('innlogget', 'admin ${kIsWeb ? 'web' : 'app'} $appVersion');
    });
  }

  @override
  Widget build(BuildContext context) {
    final a = _admin;
    if (a == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (a) return const AdminHoved();
    return Scaffold(
      appBar: AppBar(title: const Text(appNavn)),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.block, size: 48, color: Colors.red),
            const SizedBox(height: 12),
            Text('Ingen tilgang: ${datalag.innloggetEpost} er ikke administrator.', textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(onPressed: () => datalag.loggUt(), child: const Text('Logg ut')),
          ]),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Hovedside med faner
// ---------------------------------------------------------------------------
class AdminHoved extends StatefulWidget {
  const AdminHoved({super.key});

  @override
  State<AdminHoved> createState() => _AdminHovedState();
}

// Evalueringsflag (d3_20) - vises som mærke i titlen; opdateres fra System-fanen
final evalVis = ValueNotifier<bool>(true);

class _AdminHovedState extends State<AdminHoved> {
  int _fane = 0;

  @override
  void initState() {
    super.initState();
    datalag.evaluering().then((v) => evalVis.value = v);
  }

  @override
  Widget build(BuildContext context) {
    // Fanen bygges på ny ved skift: NFC-fanen starter NFC når den vises og stopper når den forlades.
    final Widget body = switch (_fane) {
      0 => const BrukereFane(),
      1 => const BrikkerFane(),
      2 => const NfcFane(),
      3 => const SystemFane(),
      _ => const SelvtestFane(),
    };
    return Scaffold(
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Text(appNavn),
            ValueListenableBuilder<bool>(
              valueListenable: evalVis,
              builder: (_, ja, __) => ja
                  ? Container(
                      margin: const EdgeInsets.only(left: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                      decoration: BoxDecoration(color: const Color(0xFFD9822B), borderRadius: BorderRadius.circular(4)),
                      child: const Text('EVALUERING',
                          style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: .5)),
                    )
                  : const SizedBox.shrink(),
            ),
          ]),
          Text('$appVersion  ·  ${datalag.innloggetEpost}',
              maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall),
        ]),
        actions: [
          IconButton(icon: const Icon(Icons.logout), tooltip: 'Logg ut', onPressed: () => datalag.loggUt()),
        ],
      ),
      body: Center(
        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1100), child: body),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _fane,
        onDestinationSelected: (i) => setState(() => _fane = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.people), label: 'Brukere'),
          NavigationDestination(icon: Icon(Icons.search), label: 'Brikker'),
          NavigationDestination(icon: Icon(Icons.nfc), label: 'NFC'),
          NavigationDestination(icon: Icon(Icons.monitor_heart), label: 'System'),
          NavigationDestination(icon: Icon(Icons.fact_check), label: 'Selvtest'),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Brukere
// ---------------------------------------------------------------------------
class BrukereFane extends StatefulWidget {
  const BrukereFane({super.key});

  @override
  State<BrukereFane> createState() => _BrukereFaneState();
}

class _BrukereFaneState extends State<BrukereFane> {
  List<Brukerstatistikk>? _liste;
  String? _fejl;

  @override
  void initState() {
    super.initState();
    _hent();
  }

  Future<void> _hent() async {
    try {
      final l = await datalag.hentBrukerstatistikk();
      if (mounted) setState(() {
        _liste = l;
        _fejl = null;
      });
    } catch (e) {
      if (mounted) setState(() => _fejl = fejlTekst(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = _liste;
    if (_fejl != null) return Center(child: Text(_fejl!, style: const TextStyle(color: Colors.red)));
    if (l == null) return const Center(child: CircularProgressIndicator());
    int sum(int Function(Brukerstatistikk) f) => l.fold(0, (s, b) => s + f(b));
    return RefreshIndicator(
      onRefresh: _hent,
      child: ListView(padding: const EdgeInsets.all(12), children: [
        Text('${l.length} brukere · enheter ${sum((b) => b.enheter)} · hendelser 30 d ${sum((b) => b.hendelser30)}'
            ' · kundesiden 30 d ${sum((b) => b.kundeside30)}',
            style: Theme.of(context).textTheme.titleSmall),
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 6),
          child: Text('«Hendelser» = brukerens egne handlinger (app, Sporing, ERP). «Kundesiden» = anonyme skanninger og '
              'registreringer på brukerens brikker. Test-brikker (7E:57…) er ikke med. Trykk på en bruker for aktivitet '
              'pr. dag, nullstilling og eksport.',
              style: TextStyle(color: Colors.black54, fontSize: 12.5)),
        ),
        for (final b in l)
          Card(
            child: ListTile(
              title: Text(b.epost, style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text('Sist innlogget ${tidTekst(b.sistInnlogget)} · siste aktivitet ${tidTekst(b.sisteAktivitet)}\n'
                  'Enheter ${b.enheter} · prod.ordrer ${b.produksjonsordrer} · kundeordrer ${b.kundeordrer}\n'
                  'Hendelser 7 d / 30 d: ${b.hendelser7} / ${b.hendelser30} · kundesiden 30 d: ${b.kundeside30}'),
              isThreeLine: true,
              trailing: const Icon(Icons.chevron_right),
              onTap: () async {
                await Navigator.of(context).push(MaterialPageRoute(builder: (_) => BrukerSide(epost: b.epost)));
                _hent();
              },
            ),
          ),
      ]),
    );
  }
}

// Kolonner i aktivitetstabellen (samme som den tidligere HTML-admin-side)
const _aktBruker = <(String, List<String>)>[
  ('Produsert', ['produceret', 'produktion_rettet']),
  ('På lager', ['paa_lager']),
  ('Plukket', ['plukket']),
  ('Angret', ['pluk_fortrudt']),
  ('Sendt', ['sendt']),
  ('Service', ['scannet']),
  ('Utlevert', ['udleveret']),
  ('Utskiftet', ['udskiftet']),
  ('Kassert', ['kasseret']),
  ('Notat', ['note']),
  ('Bestilt', ['bestilt']),
  ('Garanti (app)', ['registreret']),
  ('Import', ['import_']),
  ('App åpnet (telefon)', ['app_aapnet']),
  ('App åpnet (web)', ['webapp_aapnet']),
  ('Oppslag (app)', ['app_oppslag']),
  ('Sporing åpnet', ['dashboard_aapnet']),
  ('Eksport', ['eksport_']),
  ('Følgeseddel', ['foelgeseddel']),
  ('Nullstilt', ['nullstilt']),
];
const _aktKunde = <(String, List<String>)>[
  ('Kunder: skanning', ['scannet']),
  ('Kunder: garanti', ['registreret']),
];

String _aktKolonne(AktivitetLinje r) {
  final liste = r.kilde == 'web' ? _aktKunde : _aktBruker;
  for (final (navn, typer) in liste) {
    if (typer.any((t) => t.endsWith('_') ? r.type.startsWith(t) : r.type == t)) return navn;
  }
  return (r.kilde == 'web' ? 'Kunder: ' : '') + r.type;
}

const _kildeNavn = {'app': 'App', 'pc': 'Sporing', 'erp': 'ERP', 'admin': 'Admin'};

String sisteAktivitetTekst(String type, String kilde) {
  final navn = kilde == 'admin'
      ? (handlingNavn[type] ?? type)
      : _aktKolonne(AktivitetLinje(dato: '', type: type, kilde: kilde, antall: 0));
  return '$navn (${_kildeNavn[kilde] ?? kilde})';
}

class BrukerSide extends StatefulWidget {
  const BrukerSide({super.key, required this.epost});
  final String epost;

  @override
  State<BrukerSide> createState() => _BrukerSideState();
}

class _BrukerSideState extends State<BrukerSide> {
  int _dager = 30;
  List<AktivitetLinje>? _rader;
  String? _fejl;
  bool _arbejder = false;

  @override
  void initState() {
    super.initState();
    _hent();
  }

  Future<void> _hent() async {
    if (_rader != null) setState(() => _rader = null); // ikke i initState
    try {
      final r = await datalag.hentBrukeraktivitet(widget.epost, dager: _dager);
      if (mounted) setState(() {
        _rader = r;
        _fejl = null;
      });
    } catch (e) {
      if (mounted) setState(() => _fejl = fejlTekst(e));
    }
  }

  // Tabel: (kolonner, rækker [dato-tekst, dato, værdier...], sum)
  (List<String>, List<(String, String, Map<String, int>)>, Map<String, int>) _tabel(List<AktivitetLinje> rader) {
    final pr = <String, Map<String, int>>{};
    final brugt = <String>{};
    for (final r in rader) {
      final k = _aktKolonne(r);
      brugt.add(k);
      final dag = pr.putIfAbsent(r.dato, () => {});
      dag[k] = (dag[k] ?? 0) + r.antall;
    }
    final orden = [..._aktBruker.map((x) => x.$1), ..._aktKunde.map((x) => x.$1)];
    final kol = [...orden.where(brugt.contains), ...(brugt.where((k) => !orden.contains(k)).toList()..sort())];
    const ukedag = ['man', 'tir', 'ons', 'tor', 'fre', 'lør', 'søn'];
    final dage = <(String, String, Map<String, int>)>[];
    final sum = <String, int>{};
    for (var i = 0; i < _dager; i++) {
      final d = DateTime.now().subtract(Duration(days: i));
      final dato = '${d.year}-${_to(d.month)}-${_to(d.day)}';
      final o = pr[dato] ?? {};
      for (final k in kol) {
        sum[k] = (sum[k] ?? 0) + (o[k] ?? 0);
      }
      dage.add(('${_to(d.day)}.${_to(d.month)} ${ukedag[d.weekday - 1]}', dato, o));
    }
    return (kol, dage, sum);
  }

  int _iAlt(List<String> kol, Map<String, int> o) =>
      kol.where((k) => k != 'Nullstilt').fold(0, (s, k) => s + (o[k] ?? 0));

  Future<void> _csv() async {
    final r = _rader;
    if (r == null) return;
    final (kol, dage, sum) = _tabel(r);
    final linjer = <List<Object?>>[
      ['Dato', ...kol, 'I alt'],
      for (final (_, dato, o) in dage) [dato, ...kol.map((k) => o[k] ?? 0), _iAlt(kol, o)],
      ['Sum', ...kol.map((k) => sum[k] ?? 0), _iAlt(kol, sum)],
    ];
    await gemFil(context, 'aktivitet_${widget.epost.split('@').first}_${stempel()}.csv', csv(linjer),
        'text/csv;charset=utf-8');
  }

  Future<void> _eksport() async {
    setState(() => _arbejder = true);
    try {
      final d = await datalag.eksporterBruker(widget.epost);
      if (!mounted) return;
      await gemFil(context, 'digjim_${widget.epost.split('@').first}_${stempel()}.json',
          const JsonEncoder.withIndent('  ').convert(d), 'application/json');
    } catch (e) {
      if (mounted) visFejl(context, e);
    } finally {
      if (mounted) setState(() => _arbejder = false);
    }
  }

  Future<void> _nullstill() async {
    final ord = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, sett) => AlertDialog(
          scrollable: true, // tastaturet må ikke skjule feltet / knapperne
          title: const Text('Nullstill bruker'),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Alle DigJim NFC-data for ${widget.epost} erstattes med startdata. Enheter, hendelser, '
                'forsendelser, registreringer og importlogg slettes. Aktivitetsloggen beholdes. Kan ikke angres.\n\n'
                'Tips: eksporter brukerens data først.'),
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
    ord.dispose();
    if (ok != true || !mounted) return;
    setState(() => _arbejder = true);
    try {
      await datalag.nullstillBruker(widget.epost);
      if (mounted) visOk(context, '${widget.epost} er nullstilt til startdata');
      await _hent();
    } catch (e) {
      if (mounted) visFejl(context, e);
    } finally {
      if (mounted) setState(() => _arbejder = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = _rader;
    return Scaffold(
      appBar: AppBar(title: Text(widget.epost)),
      body: ListView(padding: const EdgeInsets.all(12), children: [
        Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 7, label: Text('7 d')),
              ButtonSegment(value: 30, label: Text('30 d')),
              ButtonSegment(value: 90, label: Text('90 d')),
            ],
            selected: {_dager},
            onSelectionChanged: (v) {
              setState(() => _dager = v.first);
              _hent();
            },
          ),
          OutlinedButton.icon(onPressed: r == null ? null : _csv, icon: const Icon(Icons.table_chart), label: const Text('CSV')),
          OutlinedButton.icon(
              onPressed: _arbejder ? null : _eksport, icon: const Icon(Icons.download), label: const Text('Eksporter alle data')),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: _arbejder ? null : _nullstill,
            icon: const Icon(Icons.restart_alt),
            label: const Text('Nullstill …'),
          ),
        ]),
        const SizedBox(height: 12),
        if (_fejl != null) Text(_fejl!, style: const TextStyle(color: Colors.red)),
        if (r == null && _fejl == null) const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator())),
        if (r != null) _aktivitetTabel(r),
      ]),
    );
  }

  Widget _aktivitetTabel(List<AktivitetLinje> r) {
    final (kol, dage, sum) = _tabel(r);
    if (kol.isEmpty) return const Padding(padding: EdgeInsets.all(16), child: Text('Ingen aktivitet i perioden'));
    const fed = TextStyle(fontWeight: FontWeight.bold);
    DataCell tal(int n, {bool f = false}) =>
        DataCell(Text('$n', style: n == 0 ? const TextStyle(color: Colors.black38) : (f ? fed : null)));
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        headingRowHeight: 48,
        dataRowMinHeight: 30,
        dataRowMaxHeight: 34,
        columnSpacing: 16,
        columns: [
          const DataColumn(label: Text('Dato')),
          for (final k in kol) DataColumn(label: Text(k), numeric: true),
          const DataColumn(label: Text('I alt'), numeric: true),
        ],
        rows: [
          for (final (vis, _, o) in dage)
            DataRow(cells: [DataCell(Text(vis)), for (final k in kol) tal(o[k] ?? 0), tal(_iAlt(kol, o), f: true)]),
          DataRow(cells: [
            DataCell(Text('Sum $_dager d', style: fed)),
            for (final k in kol) DataCell(Text('${sum[k] ?? 0}', style: fed)),
            DataCell(Text('${_iAlt(kol, sum)}', style: fed)),
          ]),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Brikker: finn brikke (alle brugere) og mistenkelige
// ---------------------------------------------------------------------------
class BrikkerFane extends StatefulWidget {
  const BrikkerFane({super.key, this.startId});
  final String? startId;

  @override
  State<BrikkerFane> createState() => _BrikkerFaneState();
}

class _BrikkerFaneState extends State<BrikkerFane> {
  final _id = TextEditingController();
  Map<String, dynamic>? _funn;
  List<Map<String, dynamic>>? _historikk; // permanent brik-log (overlever nulstilling)
  String? _historikkFejl;
  String? _fejl;
  bool _henter = false;
  int _mDager = 30;
  final _mMin = TextEditingController(text: '10');
  List<MistenkeligBrikke>? _mist;

  @override
  void initState() {
    super.initState();
    final s = widget.startId;
    if (s != null) {
      _id.text = s;
      WidgetsBinding.instance.addPostFrameCallback((_) => _finn());
    }
  }

  @override
  void dispose() {
    _id.dispose();
    _mMin.dispose();
    super.dispose();
  }

  Future<void> _finn() async {
    if (_id.text.trim().isEmpty) return;
    setState(() {
      _henter = true;
      _fejl = null;
    });
    try {
      final m = await datalag.finnBrikke(_id.text.trim());
      List<Map<String, dynamic>>? h;
      String? hf;
      try {
        h = await datalag.hentBrikkehistorikk(_id.text.trim());
      } catch (e) {
        hf = fejlTekst(e);
      }
      if (mounted) {
        setState(() {
          _funn = m;
          _historikk = h;
          _historikkFejl = hf;
        });
      }
    } catch (e) {
      if (mounted) setState(() {
        _funn = null;
        _fejl = fejlTekst(e);
      });
    } finally {
      if (mounted) setState(() => _henter = false);
    }
  }

  Future<void> _hentMist() async {
    try {
      final l = await datalag.hentMistenkelige(dager: _mDager, minimum: int.tryParse(_mMin.text) ?? 10);
      if (mounted) setState(() => _mist = l);
    } catch (e) {
      if (mounted) visFejl(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final f = _funn;
    final tema = Theme.of(context);
    return ListView(padding: const EdgeInsets.all(12), children: [
      Text('Finn brikke (alle brukere)', style: tema.textTheme.titleMedium),
      const SizedBox(height: 8),
      Row(children: [
        Expanded(
          child: TextField(
            controller: _id,
            style: TextStyle(fontFamily: monoFont),
            decoration: const InputDecoration(labelText: 'Brikke-ID', hintText: '04:D7:12:… eller 04D712…', border: OutlineInputBorder()),
            onSubmitted: (_) => _finn(),
          ),
        ),
        const SizedBox(width: 8),
        FilledButton(onPressed: _henter ? null : _finn, child: const Text('Finn')),
      ]),
      const SizedBox(height: 8),
      if (_fejl != null) Text(_fejl!, style: const TextStyle(color: Colors.red)),
      if (f != null && f['funnet'] != true)
        Text('${f['uid']}: finnes ikke hos noen bruker nå.', style: const TextStyle(color: Colors.red)),
      if (f != null && f['funnet'] == true) ..._visFunn(f),
      if (f != null) ..._visHistorikk(),
      const Divider(height: 32),
      Text('Mistenkelige brikker', style: tema.textTheme.titleMedium),
      const Text('Mange anonyme skanninger på kundesiden – kan være kopierte brikker eller misbruk. '
          'Høyst én skanning pr. minutt logges pr. brikke.',
          style: TextStyle(color: Colors.black54, fontSize: 12.5)),
      const SizedBox(height: 8),
      Wrap(spacing: 10, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
        DropdownButton<int>(
          value: _mDager,
          items: [for (final d in [7, 30, 90, 365]) DropdownMenuItem(value: d, child: Text('Siste $d dager'))],
          onChanged: (v) => setState(() => _mDager = v ?? 30),
        ),
        SizedBox(
          width: 130,
          child: TextField(
            controller: _mMin,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Minst skanninger', isDense: true),
          ),
        ),
        OutlinedButton(onPressed: _hentMist, child: const Text('Hent')),
      ]),
      if (_mist != null && _mist!.isEmpty) const Padding(padding: EdgeInsets.all(8), child: Text('Ingen brikker over grensen')),
      for (final m in _mist ?? const <MistenkeligBrikke>[])
        ListTile(
          dense: true,
          title: Text(m.uid, style: TextStyle(fontFamily: monoFont)),
          subtitle: Text('${m.eier ?? '?'} · ${m.skanninger} skanninger på ${m.dager} dager · '
              '${tidTekst(m.forste)} – ${tidTekst(m.siste)}'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () {
            _id.text = m.uid;
            _finn();
          },
        ),
    ]);
  }

  // Permanent historik: alt der er sket med brikken, også før nulstillinger. Persondata vises kun her.
  List<Widget> _visHistorikk() {
    final h = _historikk;
    return [
      Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 4),
        child: Text('Permanent historikk${h == null ? '' : ' (${h.length})'} – overlever nullstilling',
            style: Theme.of(context).textTheme.titleSmall),
      ),
      if (_historikkFejl != null)
        Text('Ikke tilgjengelig: $_historikkFejl (er d3_13_brikkelogg.sql installert?)',
            style: const TextStyle(color: Colors.black54)),
      if (h != null && h.isEmpty) const Text('Ingen linjer'),
      for (final l in h ?? const <Map<String, dynamic>>[])
        ListTile(
          dense: true,
          visualDensity: VisualDensity.compact,
          leading: Icon(
              l['type'] == 'slettet'
                  ? Icons.delete_outline
                  : l['type'] == 'garanti_data'
                      ? Icons.person
                      : Icons.history,
              size: 20),
          title: Text('${tidTekst(l['tid'])}  ${haendelseNavn[l['type']] ?? l['type']}'),
          subtitle: Text([
            '${l['bruker'] ?? '?'} · ${l['kilde'] == 'web' ? 'kundeside' : l['kilde'] ?? ''}',
            if (l['tekst'] != null) '${l['tekst']}',
            if (l['person'] is Map)
              (l['person'] as Map).containsKey('slettet')
                  ? 'Kundens opplysninger er slettet (GDPR)'
                  : 'Kunde: ${(l['person'] as Map)['navn'] ?? ''}'
                      '${(l['person'] as Map)['epost'] != null ? ' · ${(l['person'] as Map)['epost']}' : ''}'
                      '${(l['person'] as Map)['plassering'] != null ? ' · ${(l['person'] as Map)['plassering']}' : ''}'
                      ' · garanti ${tidTekst((l['person'] as Map)['garanti_start'])} – ${tidTekst((l['person'] as Map)['garanti_slutt'])}',
          ].join('\n')),
        ),
    ];
  }

  List<Widget> _visFunn(Map<String, dynamic> b) {
    final reg = b['registrering'] is Map ? Map<String, dynamic>.from(b['registrering'] as Map) : null;
    final hendelser = (b['hendelser'] as List?) ?? const [];
    final uid = '${b['uid']}';
    return [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            infoLinje('Brikke-ID', uid),
            infoLinje('Eier (bruker)', '${b['eier'] ?? '–'}'),
            infoLinje('Status', '${statusNavn[b['status']] ?? b['status'] ?? '–'}${b['test'] == true ? '  (test-brikke)' : ''}'),
            infoLinje('Produkt', '${b['varenr'] ?? ''} ${b['produkt'] ?? ''}'.trim()),
            infoLinje('Batch', '${b['batch'] ?? '–'}'),
            infoLinje('Produsert', tidTekst(b['produsert'])),
            infoLinje('Sist endret', tidTekst(b['endret'])),
            infoLinje('Produksjonsordre', '${b['prodordre'] ?? '–'}'),
            infoLinje('Kundeordre', b['kundeordre'] == null ? '–' : '${b['kundeordre']} – ${b['kunde'] ?? ''}'),
            infoLinje('Sendt', b['sendt'] == null ? '–' : '${tidTekst(b['sendt'])}${b['fraktnr'] != null ? '  fraktnr ${b['fraktnr']}' : ''}'),
            infoLinje(
                'Garanti',
                reg == null
                    ? '–'
                    : '${reg['kunde_navn']}${reg['email'] != null ? ' · ${reg['email']}' : ''}'
                        '${reg['placering'] != null ? ' · ${reg['placering']}' : ''} · ${reg['garanti_start']} – ${reg['garanti_slut'] ?? ''}'),
            infoLinje('Skanninger kundeside', '${b['web_skanninger'] ?? 0}'),
            infoLinje('Kundeside', kundeUrl(uid)),
          ]),
        ),
      ),
      Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 4),
        child: Text('Hendelser (${hendelser.length})', style: Theme.of(context).textTheme.titleSmall),
      ),
      if (hendelser.isEmpty) const Text('Ingen hendelser'),
      for (final h in hendelser)
        ListTile(
          dense: true,
          visualDensity: VisualDensity.compact,
          title: Text('${tidTekst((h as Map)['tid'])}  ${haendelseNavn[h['type']] ?? h['type']}'),
          subtitle: Text('${h['kilde'] == 'web' ? 'kundeside' : h['kilde']}${h['tekst'] != null ? ' · ${h['tekst']}' : ''}'),
        ),
    ];
  }
}

// ---------------------------------------------------------------------------
// Hendelsesstatistikk (System-fanen): hendelser i valgt periode (261218b).
// ---------------------------------------------------------------------------

class HendelseStatKort extends StatefulWidget {
  const HendelseStatKort({super.key});

  @override
  State<HendelseStatKort> createState() => _HendelseStatKortState();
}

class _HendelseStatKortState extends State<HendelseStatKort> {
  static const _dager = [7, 30, 90];
  int _valgt = 1; // indeks i _dager; -1 = egendefinert periode
  DateTime? _egenFra, _egenTil;
  bool _laster = true;
  String? _fejl;
  List<Hendelse> _na = const [], _forrige = const [];
  DateTime _fra = DateTime.now(), _til = DateTime.now();

  @override
  void initState() {
    super.initState();
    _hent();
  }

  Future<void> _hent() async {
    final n = DateTime.now();
    DateTime fra, til;
    if (_valgt >= 0) {
      til = DateTime(n.year, n.month, n.day).add(const Duration(days: 1)); // eksklusiv slutt
      fra = til.subtract(Duration(days: _dager[_valgt]));
    } else {
      fra = DateTime(_egenFra!.year, _egenFra!.month, _egenFra!.day);
      til = DateTime(_egenTil!.year, _egenTil!.month, _egenTil!.day).add(const Duration(days: 1));
    }
    setState(() {
      _laster = true;
      _fejl = null;
    });
    try {
      final na = await datalag.hentHendelserIPeriode(fra, til);
      final fo = await datalag.hentHendelserIPeriode(fra.subtract(til.difference(fra)), fra);
      if (!mounted) return;
      setState(() {
        _na = na;
        _forrige = fo;
        _fra = fra;
        _til = DateTime(til.year, til.month, til.day).subtract(const Duration(days: 1));
        _laster = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _fejl = fejlTekst(e);
          _laster = false;
        });
      }
    }
  }

  Future<void> _velgEgendefinert() async {
    final n = DateTime.now();
    final fra = await showDatePicker(
        context: context,
        initialDate: _egenFra ?? n.subtract(const Duration(days: 30)),
        firstDate: DateTime(2024),
        lastDate: n);
    if (fra == null || !mounted) return;
    final til = await showDatePicker(context: context, initialDate: _egenTil ?? n, firstDate: fra, lastDate: n);
    if (til == null || !mounted) return;
    setState(() {
      _egenFra = fra;
      _egenTil = til;
      _valgt = -1;
    });
    _hent();
  }

  static String _nokkel(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static String _dagKort(String nokkel) {
    final d = DateTime.tryParse(nokkel);
    return d == null ? nokkel : '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}';
  }

  /// Antall hendelser pr. dag (UTC-dato, samme nøkkel som perioden).
  Map<String, int> get _prDag {
    final m = <String, int>{};
    for (var d = DateTime.utc(_fra.year, _fra.month, _fra.day);
        !d.isAfter(DateTime.utc(_til.year, _til.month, _til.day));
        d = d.add(const Duration(days: 1))) {
      m[_nokkel(d)] = 0;
    }
    for (final x in _na) {
      final d = DateTime.tryParse(x.tid)?.toUtc();
      if (d == null) continue;
      final k = _nokkel(d);
      if (m.containsKey(k)) m[k] = m[k]! + 1;
    }
    return m;
  }

  Map<String, int> get _prType {
    final m = <String, int>{};
    for (final x in _na) {
      m[x.type] = (m[x.type] ?? 0) + 1;
    }
    final e = m.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return Map.fromEntries(e);
  }

  Map<String, int> get _topUid {
    final m = <String, int>{};
    final siste = <String, String>{};
    for (final x in _na) {
      final u = x.uid;
      if (u == null || u.isEmpty) continue;
      m[u] = (m[u] ?? 0) + 1;
      siste.putIfAbsent(u, () => x.tid);
    }
    final e = m.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return Map.fromEntries(e.take(10));
  }

  Widget _rad(String venstre, String midt, String hoyre, {VoidCallback? onTap}) {
    final r = Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(children: [
        Expanded(flex: 5, child: Text(venstre, overflow: TextOverflow.ellipsis, style: monoFont != null ? const TextStyle(fontFamily: 'monospace') : null)),
        Expanded(flex: 2, child: Text(midt, textAlign: TextAlign.right)),
        Expanded(flex: 4, child: Text(hoyre, textAlign: TextAlign.right, style: const TextStyle(color: Colors.black54))),
      ]),
    );
    return onTap == null ? r : InkWell(onTap: onTap, child: r);
  }

  Widget _soyler(Map<String, int> prDag) {
    final dager = prDag.entries.toList();
    final maks = dager.fold<int>(0, (m, e) => e.value > m ? e.value : m);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(
        height: 80,
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (final e in dager)
            Expanded(
              child: Tooltip(
                message: '${_dagKort(e.key)}: ${e.value}',
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Container(
                    height: maks == 0 ? 2.0 : 2.0 + (e.value / maks) * 76.0,
                    margin: const EdgeInsets.symmetric(horizontal: 1),
                    color: e.value == 0 ? Colors.grey.shade300 : const Color(0xFF1F5F8B),
                  ),
                ),
              ),
            ),
        ]),
      ),
      const SizedBox(height: 2),
      Text('maks $maks pr. dag', style: const TextStyle(color: Colors.black54, fontSize: 12)),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final total = _na.length;
    final brikker = _na.map((x) => x.uid).where((u) => u != null && u!.isNotEmpty).toSet().length;
    final antDager = _til.difference(_fra).inDays + 1;
    final snitt = (total / antDager).toStringAsFixed(1);
    String endring = '–';
    Color endrFarve = Colors.black54;
    if (_forrige.isNotEmpty) {
      final p = ((total - _forrige.length) / _forrige.length * 100).round();
      endring = p >= 0 ? '▲ $p %' : '▼ ${-p} %';
      endrFarve = p >= 0 ? Colors.green.shade700 : Colors.red.shade700;
    } else if (_forrige.isEmpty && total > 0) {
      endring = 'ny aktivitet';
    }
    final prDag = _prDag;
    final prType = _prType;
    final top = _topUid;
    final periodeTekst = '${_dagKort(_nokkel(_fra))} – ${_dagKort(_nokkel(_til))}';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Row(children: [
            Icon(Icons.bar_chart, color: Colors.green),
            SizedBox(width: 8),
            Expanded(child: Text('Hendelsesstatistikk', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16))),
          ]),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (var i = 0; i < _dager.length; i++)
                ChoiceChip(
                  label: Text(_dager[i] == 7 ? '7 dager' : _dager[i] == 30 ? '30 dager' : '90 dager'),
                  selected: _valgt == i,
                  onSelected: (_) {
                    setState(() => _valgt = i);
                    _hent();
                  },
                ),
              ChoiceChip(
                label: Text(_valgt == -1 ? periodeTekst : 'Egendefinert'),
                selected: _valgt == -1,
                onSelected: (_) => _velgEgendefinert(),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (_laster)
            const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Center(child: CircularProgressIndicator()))
          else if (_fejl != null)
            Text(_fejl!, style: const TextStyle(color: Colors.red))
          else ...[
            Row(children: [
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('$total', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
                const Text('hendelser', style: TextStyle(color: Colors.black54, fontSize: 12)),
              ]),
              const SizedBox(width: 24),
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('$brikker', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
                const Text('aktive brikker', style: TextStyle(color: Colors.black54, fontSize: 12)),
              ]),
              const SizedBox(width: 24),
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(snitt, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
                Text('snitt pr. dag', style: const TextStyle(color: Colors.black54, fontSize: 12)),
              ]),
              const SizedBox(width: 24),
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(endring, style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: endrFarve)),
                const Text('vs. forrige periode', style: TextStyle(color: Colors.black54, fontSize: 12)),
              ]),
            ]),
            const SizedBox(height: 12),
            const Text('Pr. dag', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            _soyler(prDag),
            const SizedBox(height: 12),
            const Text('Pr. type', style: TextStyle(fontWeight: FontWeight.bold)),
            if (prType.isEmpty) const Text('Ingen hendelser i perioden', style: TextStyle(color: Colors.black54)),
            for (final e in prType.entries)
              _rad(haendelseNavn[e.key] ?? e.key, '${e.value}',
                  total == 0 ? '' : '${(e.value / total * 100).toStringAsFixed(0)} %'),
            if (top.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Text('Mest aktive brikker (klikk for detaljer)', style: TextStyle(fontWeight: FontWeight.bold)),
              for (final e in top.entries)
                _rad(e.key, '${e.value}', _dagKort(_nokkel(DateTime.tryParse(sisteTidFor(e.key)) ?? DateTime.now())),
                    onTap: () => aabnBrikke(context, e.key)),
            ],
          ],
        ]),
      ),
    );
  }

  String sisteTidFor(String uid) {
    for (final x in _na) {
      if (x.uid == uid) return x.tid;
    }
    return '';
  }
}

// ---------------------------------------------------------------------------
// System
// ---------------------------------------------------------------------------
class SystemFane extends StatefulWidget {
  const SystemFane({super.key});

  @override
  State<SystemFane> createState() => _SystemFaneState();
}

class _SystemFaneState extends State<SystemFane> {
  Map<String, dynamic>? _s;
  List<AdminloggPost>? _logg;
  String? _fejl;
  Map<String, dynamic>? _eval; // evalueringsflag (d3_20): {evaluering, er_udvikler, endret, endret_av}

  // Kun udvikleren: skift evaluering. Bekræft ved at skrive LIVE / EVALUERING (store/små bogstaver ligegyldigt).
  Future<void> _skiftEvaluering(bool tilEvaluering) async {
    final ord = tilEvaluering ? 'EVALUERING' : 'LIVE';
    final c = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, sett) => AlertDialog(
          scrollable: true,
          title: Text(tilEvaluering ? 'Tilbake til evaluering' : 'Gå live'),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tilEvaluering
                ? 'Begrensningene, EVALUERING-merket og demo-funksjonene slås på igjen for alle brukere.'
                : 'ALLE begrensninger oppheves for alle brukere: ingen tak på brukere/enheter/ordrer, '
                    'kundedata slettes ikke, «Nullstill demodata», eksempelfiler og ERP (demo) forsvinner, '
                    'og brikker skrives uten evalueringsmerke. Gjør dette først når løsningen virkelig skal i drift.'),
            const SizedBox(height: 12),
            TextField(
              controller: c,
              autofocus: true,
              decoration: InputDecoration(labelText: 'Skriv $ord for å bekrefte'),
              onChanged: (_) => sett(() {}),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Avbryt')),
            FilledButton(
              onPressed: c.text.trim().toUpperCase() == ord ? () => Navigator.pop(ctx, true) : null,
              child: Text(tilEvaluering ? 'Slå på evaluering' : 'Gå live'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await datalag.settEvaluering(tilEvaluering);
      evalVis.value = tilEvaluering;
      await _hent();
    } catch (e) {
      if (mounted) visFejl(context, e);
    }
  }

  @override
  void initState() {
    super.initState();
    _hent();
  }

  Future<void> _hent() async {
    try {
      final s = await datalag.hentSystemstatus();
      final l = await datalag.hentAdminlogg();
      final d = await datalag.hentEvalueringStatus();
      if (mounted) setState(() {
        _s = s;
        _logg = l;
        _eval = d;
        if (d != null) evalVis.value = d['evaluering'] != false;
        _fejl = null;
      });
    } catch (e) {
      if (mounted) setState(() => _fejl = fejlTekst(e));
    }
  }

  static String _mb(dynamic b) => b == null ? '–' : '${((b as num) / 1048576).toStringAsFixed(1)} MB';

  // Antal kalenderdage siden v (lokal tid): 0 = i dag, 1 = i går. UTC-datoer undgår sommertidsfejl.
  static int? _dagerSiden(dynamic v) {
    final d = v == null ? null : DateTime.tryParse(v.toString())?.toLocal();
    if (d == null) return null;
    final n = DateTime.now();
    return DateTime.utc(n.year, n.month, n.day).difference(DateTime.utc(d.year, d.month, d.day)).inDays;
  }

  static String _dagTekst(int dager) =>
      dager <= 0 ? 'i dag' : dager == 1 ? 'i går' : 'for $dager dager siden';

  Widget _kort(String titel, IconData ikon, Color? farve, List<Widget> innhold) => Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(ikon, color: farve ?? Colors.green.shade700),
              const SizedBox(width: 8),
              Expanded(child: Text(titel, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16))),
            ]),
            const SizedBox(height: 8),
            ...innhold,
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final s = _s;
    if (_fejl != null) return Center(child: Text(_fejl!, style: const TextStyle(color: Colors.red)));
    if (s == null) return const Center(child: CircularProgressIndicator());

    // Database mod gratisplanens 500 MB
    final dbB = (s['db_bytes'] as num?)?.toDouble() ?? 0;
    final grense = (s['db_grense_bytes'] as num?)?.toDouble() ?? 524288000;
    final double andel = grense > 0 ? (dbB / grense).clamp(0.0, 1.0).toDouble() : 0.0;
    final Color dbFarve = andel >= 0.9 ? Colors.red.shade700 : andel >= 0.7 ? Colors.orange.shade800 : Colors.green.shade700;

    // Pause efter 7 dages inaktivitet (gratisplan)
    final inaktiv = _dagerSiden(s['siste_aktivitet']);
    final Color pauseFarve = inaktiv == null ? Colors.grey : inaktiv >= 6 ? Colors.red.shade700 : inaktiv >= 4 ? Colors.orange.shade800 : Colors.green.shade700;

    // "Hold vågen" (GitHub-opgave hver dag, ofte mange timer forsinket)
    final vaagenDager = _dagerSiden(s['siste_hold_vaagen']);
    final Color vaagenFarve = vaagenDager != null && vaagenDager < 4 ? Colors.green.shade700 : Colors.red.shade700;

    // Sikkerhedskopi (eksport)
    final eksportDager = _dagerSiden(s['siste_eksport']);
    final Color eksportFarve = eksportDager == null || eksportDager > 30 ? Colors.orange.shade800 : Colors.green.shade700;

    final akt = Map<String, dynamic>.from((s['aktivitet_7d'] as Map?) ?? const {});
    final tabeller = (s['tabeller'] as List?) ?? const [];
    final reg1t = (s['registreringer_1t'] as num?)?.toInt() ?? 0;

    final tal = [
      ('Brukere', s['brukere']),
      ('Enheter', s['enheter']),
      ('Registreringer', s['registreringer']),
      ('Hendelser', s['hendelser']),
    ];
    return RefreshIndicator(
      onRefresh: _hent,
      child: ListView(padding: const EdgeInsets.all(12), children: [
        _kort('Database (gratisplan: 500 MB)', Icons.storage, dbFarve, [
          LinearProgressIndicator(value: andel, minHeight: 10, color: dbFarve, backgroundColor: Colors.grey.shade300),
          const SizedBox(height: 6),
          Text('${_mb(s['db_bytes'])} av ${_mb(s['db_grense_bytes'])} brukt (${(andel * 100).toStringAsFixed(1)} %)'),
          if (andel >= 0.7)
            Text('Nær grensen – vurder å rydde i logger eller oppgradere til Pro.', style: TextStyle(color: dbFarve)),
          const SizedBox(height: 4),
          const Text('Størrelsen omfatter hele databasen (også innlogging og Supabase-systemtabeller).',
              style: TextStyle(color: Colors.black54, fontSize: 12)),
        ]),
        _kort('Aktivitet og pause', Icons.bedtime, pauseFarve, [
          Text('Siste aktivitet: ${tidTekst(s['siste_aktivitet'])}'
              '${inaktiv == null ? '' : '  (${_dagTekst(inaktiv)})'}'),
          Text(
              inaktiv != null && inaktiv >= 4
                  ? 'Gratisprosjekter settes på pause etter 7 dager uten aktivitet – bruk systemet snart, '
                      'ellers må prosjektet startes igjen i Supabase.'
                  : 'Gratisprosjekter settes på pause etter 7 dager uten aktivitet.',
              style: TextStyle(color: inaktiv != null && inaktiv >= 4 ? pauseFarve : Colors.black54, fontSize: 12.5)),
          const SizedBox(height: 6),
          Row(children: [
            Icon(vaagenDager != null && vaagenDager < 4 ? Icons.check_circle : Icons.error, color: vaagenFarve, size: 18),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                  s['siste_hold_vaagen'] == null
                      ? 'Hold-vågen-kall: aldri registrert (GitHub-opgaven eller d3_15 mangler)'
                      : 'Siste hold-vågen-kall: ${tidTekst(s['siste_hold_vaagen'])}'
                          '${vaagenDager == null ? '' : '  (${_dagTekst(vaagenDager)})'}'
                          '${vaagenDager != null && vaagenDager >= 4 ? ' – sjekk GitHub → Actions' : ''}',
                  style: TextStyle(color: vaagenFarve)),
            ),
          ]),
          const SizedBox(height: 6),
          Text('Siste 7 dager: app ${akt['app'] ?? 0} · Sporing ${akt['pc'] ?? 0} · ERP ${akt['erp'] ?? 0}'
              ' · kundesiden ${akt['web'] ?? 0} (skanninger ${s['web_skanninger_7d'] ?? 0})'),
          Text('Kundesiden siste 24 t: ${s['web_skanninger_24t'] ?? 0} skanninger · garantiregistreringer siste time: $reg1t av maks 30',
              style: TextStyle(color: reg1t >= 25 ? Colors.red.shade700 : null)),
          const SizedBox(height: 8),
          const Text('Siste aktivitet pr. bruker', style: TextStyle(fontWeight: FontWeight.bold)),
          if ((s['brukere_siste'] as List?) == null)
            const Text('Krever d3_16_siste_aktivitet.sql', style: TextStyle(color: Colors.black54, fontSize: 12.5))
          else
            for (final b in (s['brukere_siste'] as List).cast<Map>())
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(flex: 4, child: Text('${b['epost']}', overflow: TextOverflow.ellipsis)),
                  Expanded(flex: 3, child: Text(b['tid'] == null ? 'ingen aktivitet' : tidTekst(b['tid']))),
                  Expanded(flex: 4, child: Text(b['tid'] == null ? '' : sisteAktivitetTekst('${b['type']}', '${b['kilde']}'))),
                ]),
              ),
        ]),
        HendelseStatKort(),
        _kort('Evaluering', Icons.science, const Color(0xFFD9822B), [
          if (_eval == null)
            const Text('Krever d3_20_evaluering.sql', style: TextStyle(color: Colors.black54))
          else ...[
            Text(_eval!['evaluering'] != false
                ? 'EVALUERINGSVERSJON – begrensningene er aktive'
                : 'LIVE – begrensningene er opphevet',
                style: TextStyle(fontWeight: FontWeight.bold,
                    color: _eval!['evaluering'] != false ? const Color(0xFFA0521A) : Colors.green.shade800)),
            const SizedBox(height: 4),
            const Text('Under evaluering: maks. 10 brukere, 500 enheter og 200 ordrer per bruker · 30 garantiregistreringer '
                'per time · kundedata slettes etter 30 dager · «Nullstill demodata», eksempelfiler og ERP (demo) · '
                'EVALUERING-merke og EVAL_ på eksport · brikke-URL merket &e=1.',
                style: TextStyle(fontSize: 12.5, color: Colors.black54)),
            if (_eval!['endret_av'] != null)
              Text('Sist endret ${tidTekst(_eval!['endret'])} av ${_eval!['endret_av']}',
                  style: const TextStyle(fontSize: 12.5, color: Colors.black54)),
            const SizedBox(height: 8),
            if (_eval!['er_udvikler'] == true)
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                      backgroundColor: _eval!['evaluering'] != false ? Colors.red.shade700 : const Color(0xFFD9822B)),
                  icon: Icon(_eval!['evaluering'] != false ? Icons.rocket_launch : Icons.science),
                  label: Text(_eval!['evaluering'] != false ? 'Gå live (opphev begrensninger) …' : 'Tilbake til evaluering …'),
                  onPressed: () => _skiftEvaluering(_eval!['evaluering'] == false),
                ),
              )
            else
              const Text('Kun utvikleren kan endre dette.', style: TextStyle(fontSize: 12.5, color: Colors.black54)),
          ],
        ]),
        _kort('Sikkerhetskopi', Icons.backup, eksportFarve, [
          Text('Siste eksport av brukerdata: ${s['siste_eksport'] == null ? 'aldri' : tidTekst(s['siste_eksport'])}'
              '${eksportDager == null ? '' : '  (${_dagTekst(eksportDager)})'}'),
          const Text('Gratisplanen har ingen automatisk sikkerhetskopi. Eksporter brukerne jevnlig (Brukere → bruker → Eksporter).',
              style: TextStyle(color: Colors.black54, fontSize: 12.5)),
          Text('Siste selvtest: ${s['siste_selvtest'] == null ? 'aldri' : tidTekst(s['siste_selvtest'])}'),
        ]),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final (navn, v) in tal)
            Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${v ?? '–'}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                  Text(navn, style: const TextStyle(fontSize: 12, color: Colors.black54)),
                ]),
              ),
            ),
        ]),
        const SizedBox(height: 8),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: Text('Tabeller (${tabeller.length})', style: Theme.of(context).textTheme.titleSmall),
          children: [
            for (final t in tabeller)
              ListTile(
                dense: true,
                visualDensity: VisualDensity.compact,
                title: Text('${(t as Map)['navn']}'),
                trailing: Text('${t['rader']} rader · ${_mb(t['bytes'])}'),
              ),
          ],
        ),
        infoLinje('Administratorer', ((s['administratorer'] as List?) ?? const []).join(', ')),
        infoLinje('Test-enheter', '${s['testenheter']} (7E:57…)'),
        infoLinje('Aktivitetslogg', '${s['aktivitetslinjer']} linjer, eldste ${tidTekst(s['eldste_aktivitet'])}'),
        infoLinje('Admin-app', '$appVersion (${kIsWeb ? 'web' : 'app'})'),
        infoLinje('Serverens tid', tidTekst(s['tid'])),
        infoLinje('Ikke målt her', 'Datatrafikk (5 GB/mnd) og pause-status – se Supabase → Usage. '
            'Websidene ligger på GitHub Pages (ingen målinger).'),
        const Divider(height: 28),
        Text('Adminlogg (12 måneder)', style: Theme.of(context).textTheme.titleMedium),
        if ((_logg ?? const []).isEmpty) const Padding(padding: EdgeInsets.all(8), child: Text('Tom')),
        for (final l in _logg ?? const <AdminloggPost>[])
          ListTile(
            dense: true,
            visualDensity: VisualDensity.compact,
            title: Text('${tidTekst(l.tid)}  ${handlingNavn[l.handling] ?? l.handling}'),
            subtitle: Text('${l.admin}${l.detaljer != null ? ' · ${l.detaljer}' : ''}'),
          ),
      ]),
    );
  }
}

// ---------------------------------------------------------------------------
// Selvtest
// ---------------------------------------------------------------------------
class SelvtestFane extends StatelessWidget {
  const SelvtestFane({super.key});

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
        const Text('Automatisk test av hele flyten gjennom datalaget: produksjon, lager, plukking, sending, eksport, '
            'kundeside (som anonym bruker), service, historikk og import – 73 trinn.'),
        const SizedBox(height: 8),
        Text('Dine egne DigJim NFC-data (${datalag.innloggetEpost}) nullstilles til startdata før testen. '
            'Andre brukeres data berøres ikke.',
            style: TextStyle(color: Colors.red.shade700, fontWeight: FontWeight.w600)),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: () async {
            await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SelvtestSide()));
            datalag.loggAdminhandling('selvtest', 'åpnet i ${kIsWeb ? 'web' : 'app'} $appVersion');
          },
          icon: const Icon(Icons.play_arrow),
          label: const Text('Åpne selvtest'),
        ),
      ]);
}
