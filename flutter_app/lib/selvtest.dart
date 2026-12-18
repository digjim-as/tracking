// DigJim NFC - selvtest af APPENS datalag (lib/data/datalag.dart)          version 261201c
// Er IKKE en del af appen: main.dart importerer ikke denne fil, så den kommer aldrig med i APK/web-build.
// Køres kun fra pc'en via egen startfil:  flutter run -d chrome -t lib\selvtest_main.dart
//   (eller scripts\koer_selvtest.bat). Samme 73 trin som selvtesten på admin-siden, men gennem
//   appens Dart-datalag - fanger fejl i appens oversættelse af data (fx sortering, feltnavne).
// Kundesiden testes som ægte anonym bruger (datalagets anonyme forbindelse).
// OBS: Den indloggede brugers DigJim NFC-data nulstilles til startdata ved start (og evt. igen til sidst).
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'data/datalag.dart';
import 'main.dart' show fejlTekst, appVersion;

const selvtestVersion = '261201c';

class Trinn {
  Trinn(this.omr, this.trinn, this.forv, this.fakt);
  final String omr, trinn, forv, fakt;
  bool get ok => forv == fakt;
}

const _st = {
  'produceret': 'produsert', 'paa_lager': 'på lager', 'plukket': 'plukket', 'sendt': 'sendt', 'leveret': 'levert',
  'registreret': 'registrert', 'udskiftet': 'utskiftet', 'kasseret': 'kassert', 'aaben': 'åpen', 'faerdig': 'ferdig',
  'annulleret': 'annullert',
};
String _n(Object? s) => s == null ? '(tom)' : (_st[s] ?? '$s');
String _v(Object? x) => x == null ? '(tom)' : '$x';
String _kr(num? x) => x == null ? '(tom)' : x.toStringAsFixed(2);

/// Kører [f] og returnerer afvisningsteksten, hvis datalaget afviste handlingen.
/// Tekniske fejl sendes videre (testen stopper).
Future<String> _avvisning(Future<void> Function() f) async {
  try {
    await f();
    return '(ikke avvist)';
  } on DataFeil catch (e) {
    if (e.avvist) return e.melding;
    rethrow;
  }
}

class SelvtestSide extends StatefulWidget {
  const SelvtestSide({super.key});
  @override
  State<SelvtestSide> createState() => _SelvtestSideState();
}

class _SelvtestSideState extends State<SelvtestSide> {
  final List<Trinn> _r = [];
  bool _koerer = false;
  bool _ferdig = false;
  bool _nulstilEfter = true;
  String _slut = '';
  DateTime? _start;
  Duration _tid = Duration.zero;

  int get _okAntal => _r.where((t) => t.ok).length;

  void _t(String omr, String trinn, String forv, String fakt) {
    if (!mounted) return;
    setState(() => _r.add(Trinn(omr, trinn, forv, fakt)));
  }

  Future<void> _bekraeftOgStart() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Start selvtest?'),
        content: Text('Dine DigJim NFC-data (${datalag.innloggetEpost}) (produkter, ordrer, enheter, hendelser, importlogg) '
            'nullstilles til startdata før testen.\n\nAndre brukeres data berøres ikke.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Avbryt')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Nullstill og start')),
        ],
      ),
    );
    if (ok == true) await _koer();
  }

  Future<void> _koer() async {
    setState(() {
      _r.clear();
      _koerer = true;
      _ferdig = false;
      _slut = '';
      _start = DateTime.now();
    });
    try {
      await _test();
    } catch (e) {
      _t('Stopp', 'Uventet feil – testen ble avbrutt her', '(ingen feil)', fejlTekst(e));
    }
    if (_nulstilEfter) {
      try {
        await datalag.nullstillDemo();
        _slut = 'Dataene er nullstilt til startdata igjen.';
      } catch (e) {
        _slut = 'Nullstilling feilet: ${fejlTekst(e)}';
      }
    } else {
      _slut = 'Testdataene er beholdt – se dem i appen og i Sporing. Nullstill med en ny test.';
    }
    if (!mounted) return;
    setState(() {
      _koerer = false;
      _ferdig = true;
      _tid = DateTime.now().difference(_start!);
    });
  }

  // ---------------------------------------------------------------------------
  // Selve testen - kun datalagets funktioner (samme som appen og oversigten)
  // ---------------------------------------------------------------------------
  Future<void> _test() async {
    final d = datalag;
    Future<String> status(String uid) async => _n((await d.hentEnhet(uid))?.status);
    Future<String> poStatus(String nr) async =>
        _n((await d.hentProduksjonsordrer()).where((o) => o.ordrenr == nr).firstOrNull?.status);
    Future<String> koStatus(String nr) async =>
        _n((await d.hentKundeordrer()).where((o) => o.ordrenr == nr).firstOrNull?.status);
    Future<String> hendelser(String uid) async {
      final h = await d.hentHendelser(uid);
      h.sort((a, b) => a.id.compareTo(b.id));
      return h.map((x) => x.type).join(', ');
    }

    const u1 = '7E:57:00:00:00:00:01', u2 = '7E:57:00:00:00:00:02', u3 = '7E:57:00:00:00:00:03';
    const u4 = '7E:57:00:00:00:00:04', u9 = '7E:57:00:00:00:00:99';
    const nettleser = 'selvtest $selvtestVersion';

    // ---------- A. Nullstilling ----------
    const kA = 'A Nullstilling';
    await d.nullstillDemo();
    _t(kA, 'Nullstill til startdata', 'true', 'true');
    final po0 = await d.hentProduksjonsordrer();
    final ko0 = await d.hentKundeordrer();
    _t(kA, 'Startdata: produkter / prod.ordrer / kundeordrer / ordrelinjer', '4 / 3 / 2 / 3',
        '${(await d.hentProdukter()).length} / ${po0.where((o) => o.status == 'aaben').length} / '
            '${ko0.where((o) => o.status == 'aaben').length} / ${ko0.fold<int>(0, (s, o) => s + o.linjer.length)}');
    _t(kA, 'Tomt: enheter / hendelser / forsendelser / registreringer / importlogg', '0 / 0 / 0 / 0 / 0',
        '${(await d.hentEnheter()).length} / ${(await d.hentSisteHendelser()).length} / ${(await d.hentForsendelser()).length} / '
            '${(await d.hentRegistreringer()).length} / ${(await d.hentImportlogg()).length}');
    _t(kA, 'Ser bare egne data (alle rader har brukeren som eier)', '0', '${await d.antallFremmedeRader()}');

    int poId(String nr) => po0.firstWhere((o) => o.ordrenr == nr).id;
    int koId(String nr) => ko0.firstWhere((o) => o.ordrenr == nr).id;
    final po1 = poId('PO-1001'), po2 = poId('PO-1002'), po3 = poId('PO-1003');
    final ko1 = koId('KO-5001'), ko2 = koId('KO-5002');

    // ---------- B. Produksjon ----------
    const kB = 'B Produksjon';
    var p = await d.produserEnhet('7E5700000000 01', po1, {'selvtest': true});
    _t(kB, 'PO-1001 enhet 1 (ID med mellomrom renses)', 'true / $u1 / 1/3', 'true / ${p.uid} / ${p.produsert}/${p.antall}');
    p = await d.produserEnhet(u2, po1, null);
    _t(kB, 'PO-1001 enhet 2', 'true / 2/3', 'true / ${p.produsert}/${p.antall}');
    p = await d.produserEnhet(u3, po1, null);
    _t(kB, 'PO-1001 enhet 3 – ordren ferdig', 'true / 3/3 / ferdig',
        'true / ${p.produsert}/${p.antall} / ${p.ferdig ? 'ferdig' : 'ikke ferdig'}');
    _t(kB, 'PO-1001 status', 'ferdig', await poStatus('PO-1001'));
    _t(kB, 'Avvis: enhet nr. 4 på ferdig ordre', 'Produksjonsordren er ferdig',
        await _avvisning(() => d.produserEnhet(u9, po1, null)));
    _t(kB, 'Avvis: ugyldig brikke-ID', 'Ugyldig enhets-ID', await _avvisning(() => d.produserEnhet('XYZ', po2, null)));
    p = await d.produserEnhet(u4, po3, null);
    _t(kB, 'PO-1003 én enhet (P-200) – ordren ferdig', 'true / 1/1 / ferdig',
        'true / ${p.produsert}/${p.antall} / ${await poStatus('PO-1003')}');
    final enh = await d.hentEnheter();
    final grp = <String, int>{};
    for (final e in enh) {
      final k = '${e.produkt?.varenr} ${e.batch}';
      grp[k] = (grp[k] ?? 0) + 1;
    }
    _t(kB, 'Enhetene har produkt og batch fra ordren', 'P-100 B2612-01 ×3, P-200 B2612-03 ×1',
        (grp.entries.map((e) => '${e.key} ×${e.value}').toList()..sort()).join(', '));
    _t(kB, 'Status «produsert» på alle 4', '4', '${enh.where((e) => e.status == 'produceret').length}');

    // ---------- C. Lager ----------
    const kC = 'C Lager';
    var n = 0;
    for (final x in [u1, u2, u3, u4]) {
      await d.leggPaaLager(x);
      n++;
    }
    _t(kC, 'Skann inn 4 enheter på lager', '4 ok', '$n ok');
    _t(kC, 'Status «på lager» på alle 4', '4', '${(await d.hentEnheter()).where((e) => e.status == 'paa_lager').length}');
    final l = await d.leggPaaLager(u1);
    _t(kC, 'Samme enhet igjen – godtas som «allerede på lager»', 'true / true', 'true / ${l.alleredePaaLager}');
    _t(kC, 'Avvis: ukjent enhet', 'Ukjent enhet – ikke produsert', await _avvisning(() => d.leggPaaLager(u9)));

    // ---------- D. Plukk ----------
    const kD = 'D Plukk';
    _t(kD, 'Avvis: sende før ordren er plukket', 'Ordren må være ferdig plukket før sending (status: åpen)',
        await _avvisning(() => d.sendOrdre(ko1, 'FR-0')));
    var pk = await d.plukkEnhet(ko1, u1);
    _t(kD, 'KO-5001 plukk P-100 nr. 1', 'true / mangler 2', 'true / mangler ${pk.mangler}');
    pk = await d.plukkEnhet(ko1, u2);
    _t(kD, 'KO-5001 plukk P-100 nr. 2', 'true / mangler 1', 'true / mangler ${pk.mangler}');
    _t(kD, 'Avvis: samme enhet en gang til', 'Allerede plukket til KO-5001', await _avvisning(() => d.plukkEnhet(ko1, u1)));
    _t(kD, 'Avvis: tredje P-100 (ordren vil ha 2)', 'Det er allerede plukket nok av dette produktet',
        await _avvisning(() => d.plukkEnhet(ko1, u3)));
    _t(kD, 'Avvis: P-100 på KO-5002 (som vil ha P-110)', 'Produktet er ikke på ordren',
        await _avvisning(() => d.plukkEnhet(ko2, u3)));
    pk = await d.plukkEnhet(ko1, u4);
    _t(kD, 'KO-5001 plukk P-200 – ordren ferdig plukket', 'true / mangler 0 / plukket',
        'true / mangler ${pk.mangler} / ${await koStatus('KO-5001')}');
    _t(kD, 'Avvis: enhet plukket til en annen ordre', 'Allerede plukket til en annen ordre (KO-5001)',
        await _avvisning(() => d.plukkEnhet(ko2, u2)));
    await d.angrePlukk(u2);
    _t(kD, 'Angre plukk: enheten tilbake på lager, ordren åpen igjen', 'true / på lager / åpen',
        'true / ${await status(u2)} / ${await koStatus('KO-5001')}');
    _t(kD, 'Avvis: angre på enhet som ikke er plukket', 'Enheten er ikke plukket', await _avvisning(() => d.angrePlukk(u2)));
    await d.plukkEnhet(ko1, u2);
    _t(kD, 'Plukk på nytt – ordren ferdig plukket igjen', 'true / plukket', 'true / ${await koStatus('KO-5001')}');

    // ---------- E. Sending ----------
    const kE = 'E Sending';
    final sendt = await d.sendOrdre(ko1, ' FR-1 ');
    final fs1 = sendt.forsendelseId;
    _t(kE, 'Send KO-5001 med fraktnr FR-1', 'true / 3 enheter', 'true / ${sendt.antallEnheter} enheter');
    _t(kE, 'Kundeordre og enheter har status sendt', 'sendt / 3 sendt',
        '${await koStatus('KO-5001')} / ${(await d.hentEnheter()).where((e) => e.status == 'sendt').length} sendt');
    final fs = (await d.hentForsendelser()).where((f) => f.id == fs1).firstOrNull;
    _t(kE, 'Forsendelsen: fraktnr (renset) og kunde', 'FR-1 / Test AS', fs == null ? '(tom)' : '${fs.fraktnr} / ${fs.kundenavn}');
    final iFs = (await d.hentEnheter()).where((e) => e.forsendelseId == fs1).map((e) => e.uid).toList()..sort();
    _t(kE, 'Følgeseddel: brikke-ID-ene i forsendelsen', '$u1, $u2, $u4', iFs.join(', '));
    _t(kE, 'Avvis: sende samme ordre to ganger', 'Ordren må være ferdig plukket før sending (status: sendt)',
        await _avvisning(() => d.sendOrdre(ko1, 'FR-2')));

    // ---------- F. Eksport (som oversikten) ----------
    const kF = 'F Eksport';
    Future<(String, String)> faktura() async {
      final ant = <String, int>{}, pris = <String, double?>{};
      double sum = 0;
      for (final e in (await d.hentEnheter()).where((e) => e.forsendelseId == fs1)) {
        final v = e.produkt?.varenr ?? '?';
        ant[v] = (ant[v] ?? 0) + 1;
        pris[v] = e.produkt?.pris;
        sum += e.produkt?.pris ?? 0;
      }
      final linjer = (ant.keys.toList()..sort()).map((k) => '$k ${ant[k]} × ${_kr(pris[k])}').join(', ');
      return (linjer, _kr(sum));
    }

    final (fl, fsum) = await faktura();
    _t(kF, 'Fakturagrunnlag: linjer', 'P-100 2 × 540.00, P-200 1 × 1250.50', fl);
    _t(kF, 'Fakturagrunnlag: beløp i alt', '2330.50', fsum);
    await d.merkForsendelserEksportert(
        (await d.hentForsendelser()).where((f) => f.eksportert == null).map((f) => f.id).toList());
    _t(kF, 'Forsendelser markert som eksportert', '0 ikke eksportert',
        '${(await d.hentForsendelser()).where((f) => f.eksportert == null).length} ikke eksportert');
    final ferdige = (await d.hentProduksjonsordrer()).where((o) => o.status == 'faerdig').toList()
      ..sort((a, b) => a.ordrenr.compareTo(b.ordrenr));
    if (await d.evaluering()) {
      // Under evaluering sendes ferdigmeldingen automatisk til DemoERP (d3_22) - ordrene er allerede markert.
      _t(kF, 'Ferdigmelding: sendt automatisk til DemoERP', 'PO-1001, PO-1003',
          ferdige.where((o) => o.eksportert != null).map((o) => o.ordrenr).join(', '));
    } else {
      final klar = ferdige.where((o) => o.eksportert == null).toList();
      _t(kF, 'Ferdigmelding: ferdige ordrer klar til eksport', 'PO-1001, PO-1003', klar.map((o) => o.ordrenr).join(', '));
      await d.merkFerdigmeldingEksportert(klar.map((o) => o.id).toList());
    }
    _t(kF, 'Ferdigmelding markert – ingen igjen', '0',
        '${(await d.hentProduksjonsordrer()).where((o) => o.status == 'faerdig' && o.eksportert == null).length}');

    // ---------- G. Kundesiden (ekte anonym bruker) ----------
    const kG = 'G Kundeside';
    _t(kG, 'Anonym: ingen direkte lesing av tabeller', 'avvist', await d.anonymKanLeseTabeller() ? 'kan lese' : 'avvist');
    var ks = await d.slaaOppEnhet(u1, nettleser);
    _t(kG, 'Anonym: oppslag sendt enhet – ekte, solgt, ikke registrert', 'true / P-100 / true / false',
        '${ks.funnet} / ${ks.varenr} / ${ks.solgt} / ${ks.registrert}');
    final reg = await _avvisning(() => d.registrerGarantiSomKunde(u1, 'Selvtest Kunde', 'selvtest@example.com', 'Gravemaskin 7'));
    if (reg == 'For mange registreringer – prøv igjen senere') {
      _t(kG, 'Registrer garanti (OBS: grensen 30/time er nådd – ikke en systemfeil)', 'true', 'grense nådd');
    } else {
      final r1 = await d.hentRegistrering(u1);
      var forvSlut = '(ingen registrering)';
      if (r1?.garantiStart != null) {
        final st = DateTime.parse(r1!.garantiStart!);
        final sl = DateTime(st.year + 1, st.month, st.month == 2 && st.day == 29 ? 28 : st.day);
        forvSlut = '${sl.year}-${sl.month.toString().padLeft(2, '0')}-${sl.day.toString().padLeft(2, '0')}';
      }
      _t(kG, 'Anonym: registrer garanti – 12 måneder', 'true / $forvSlut',
          '${reg == '(ikke avvist)'} / ${r1?.garantiSlutt}');
    }
    ks = await d.slaaOppEnhet(u1, nettleser);
    _t(kG, 'Oppslag etter registrering: garanti aktiv, navn forkortet', 'true / true / S… / Gravemaskin 7',
        '${ks.registrert} / ${ks.garantiAktiv} / ${ks.kunde} / ${ks.plassering}');
    _t(kG, 'Avvis: registrere samme enhet to ganger', 'Produktet er allerede registrert (status: registrert)',
        await _avvisning(() => d.registrerGarantiSomKunde(u1, 'Annen Kunde', null, null)));
    ks = await d.slaaOppEnhet(u3, nettleser);
    _t(kG, 'Enhet på lager: ekte, men ikke solgt ennå', 'true / false / paa_lager', '${ks.funnet} / ${ks.solgt} / ${ks.status}');
    _t(kG, 'Avvis: registrere enhet som ikke er solgt', 'Produktet er ikke registrert som solgt fra produsent – kontakt forhandler',
        await _avvisning(() => d.registrerGarantiSomKunde(u3, 'Selvtest Kunde', null, null)));
    ks = await d.slaaOppEnhet(u9, nettleser);
    _t(kG, 'Ukjent brikke: ikke funnet', 'false', '${ks.funnet}');
    _t(kG, 'Avvis: ugyldig e-postadresse', 'Ugyldig e-postadresse',
        await _avvisning(() => d.registrerGarantiSomKunde(u2, 'Selvtest', 'ikke-en-epost', null)));
    _t(kG, 'Avvis: navn mangler', 'Navn mangler (maks. 100 tegn)',
        await _avvisning(() => d.registrerGarantiSomKunde(u2, '  ', null, null)));

    // ---------- H. Service (som appen) ----------
    const kH = 'H Service';
    _t(kH, 'Avvis: skift ut med samme enhet', 'Det er den samme enheten – skann den NYE',
        await _avvisning(() => d.skiftUtEnhet(u1, u1)));
    final ut = await d.skiftUtEnhet(u1, u3);
    _t(kH, 'Skift ut registrert enhet med enhet fra lager', 'true / Selvtest Kunde', 'true / ${ut.kunde}');
    _t(kH, 'Gammel enhet utskiftet, ny registrert', 'utskiftet / registrert', '${await status(u1)} / ${await status(u3)}');
    final r3 = await d.hentRegistrering(u3);
    final r1b = await d.hentRegistrering(u1);
    _t(kH, 'Ny enhet overtar kunde, plassering og garantitid', 'Selvtest Kunde / Gravemaskin 7 / ${_v(r1b?.garantiSlutt)}',
        r3 == null ? '(tom)' : '${r3.kundeNavn} / ${r3.plassering} / ${r3.garantiSlutt}');
    _t(kH, 'Ny enhet fra lager får hendelse «utlevert»', '1',
        '${(await d.hentHendelser(u3)).where((h) => h.type == 'udleveret').length}');
    ks = await d.slaaOppEnhet(u1, nettleser);
    _t(kH, 'Kundesiden: gammel enhet har ikke lenger aktiv garanti', 'udskiftet / false', '${ks.status} / ${ks.garantiAktiv}');
    _t(kH, 'Avvis: skifte ut en enhet som allerede er utskiftet', 'Den gamle enheten er allerede utskiftet',
        await _avvisning(() => d.skiftUtEnhet(u1, u2)));
    await d.lagreNotat(u3, 'Selvtest: notat');
    await d.registrerBestilling(u3, '1 × P-100 Slitedel standard – Selvtest Kunde');
    await d.kasserEnhet(u2, 'Selvtest: kassert');
    final alleH = await d.hentSisteHendelser();
    int typ(String t) => alleH.where((h) => h.type == t).length;
    _t(kH, 'Notat, Bestill ny og Kasser registrert som hendelser', 'note 1 / bestilt 1 / kasseret 1',
        'note ${alleH.where((h) => h.type == 'note' && h.tekst == 'Selvtest: notat').length} / bestilt ${typ('bestilt')} / kasseret ${typ('kasseret')}');
    _t(kH, 'Kassert enhet har status kassert', 'kassert', await status(u2));
    _t(kH, 'Avvis: garanti på kassert enhet', 'Produktet er allerede registrert (status: kassert)',
        await _avvisning(() => d.registrerGarantiSomKunde(u2, 'Selvtest Kunde', null, null)));

    // ---------- I. Historikk ----------
    const kI = 'I Historikk';
    _t(kI, 'Hendelsesforløp for enhet 1', 'produceret, paa_lager, plukket, sendt, scannet, registreret, udskiftet', await hendelser(u1));
    _t(kI, 'Hendelsesforløp for erstatningsenheten', 'produceret, paa_lager, scannet, udleveret, registreret, note, bestilt',
        await hendelser(u3));
    _t(kI, 'Alle hendelser har brukeren som eier', '0', '${await d.antallFremmedeRader()}');
    final pr = <String, int>{};
    for (final x in await d.hentEnheter()) {
      pr[_n(x.status)] = (pr[_n(x.status)] ?? 0) + 1;
    }
    _t(kI, 'Enheter pr. status', 'kassert 1, registrert 1, sendt 1, utskiftet 1',
        (pr.keys.toList()..sort()).map((k) => '$k ${pr[k]}').join(', '));

    // ---------- J. Import (samme indhold som eksempelfilene) ----------
    const kJ = 'J Import';
    final varer = [
      {'varenr': 'P-120', 'navn': 'Slitedel smal', 'kategori': 'Slitedel', 'pris': '610,00', 'aktiv': '1'},
      {'varenr': 'P-400', 'navn': 'Slitedel ekstra lang', 'kategori': 'Slitedel', 'pris': '820,00', 'aktiv': '1'},
      {'varenr': 'P-100', 'navn': 'Slitedel standard', 'kategori': 'Slitedel', 'pris': '560,00', 'aktiv': '1'},
    ];
    var ir = await d.importerProdukter(varer, prove: true, filnavn: 'selvtest_1_varer_nye.csv');
    _t(kJ, '1_varer_nye – prøve: 2 nye, 1 oppdateres, intet lagret', '2 / 1 / 0 feil / false / 4 produkter',
        '${ir.nye} / ${ir.oppdatert} / ${ir.feil.length} feil / ${ir.lagret} / ${(await d.hentProdukter()).length} produkter');
    ir = await d.importerProdukter(varer, prove: false, filnavn: 'selvtest_1_varer_nye.csv');
    final prod = await d.hentProdukter();
    _t(kJ, '1_varer_nye – lagret: 6 produkter, P-100 ny pris (desimalkomma)', 'true / 6 / 560.00',
        '${ir.lagret} / ${prod.length} / ${_kr(prod.firstWhere((x) => x.varenr == 'P-100').pris)}');
    _t(kJ, 'Kjent begrensning: fakturagrunnlag regnes med dagens pris (560 i stedet for 540)', '2370.50', (await faktura()).$2);
    final po45 = [
      {'ordrenr': 'PO-1004', 'varenr': 'P-120', 'antall': '2', 'batch': 'B2612-04', 'leveringsdato': '2026-12-15'},
      {'ordrenr': 'PO-1005', 'varenr': 'P-400', 'antall': '1', 'batch': 'B2612-05', 'leveringsdato': '2026-12-17'},
    ];
    ir = await d.importerProduksjonsordrer(po45, prove: false, filnavn: 'selvtest_2_produksjonsordrer_nye.csv');
    _t(kJ, '2_produksjonsordrer_nye: 2 nye', '2 / 0 / 0 feil', '${ir.nye} / ${ir.hoppetOver} / ${ir.feil.length} feil');
    ir = await d.importerProduksjonsordrer(po45, prove: false, filnavn: 'selvtest_2_produksjonsordrer_nye.csv');
    _t(kJ, 'Samme fil igjen: kjente ordrer hoppes over (ingen dubletter)', '0 / 2 / 5 ordrer',
        '${ir.nye} / ${ir.hoppetOver} / ${(await d.hentProduksjonsordrer()).length} ordrer');
    ir = await d.importerKundeordrer([
      {'ordrenr': 'KO-5003', 'kundenr': 'K-30', 'kundenavn': 'Vest Anlegg AS', 'varenr': 'P-120', 'antall': '2', 'leveringsdato': '2026-12-20'},
      {'ordrenr': 'KO-5003', 'kundenr': 'K-30', 'kundenavn': 'Vest Anlegg AS', 'varenr': 'P-400', 'antall': '1', 'leveringsdato': '2026-12-20'},
    ], prove: false, filnavn: 'selvtest_3_kundeordrer_nye.csv');
    final ko3 = (await d.hentKundeordrer()).where((x) => x.ordrenr == 'KO-5003').firstOrNull;
    final koLinjer = ko3 == null
        ? '(tom)'
        : (ko3.linjer.map((x) => '${x.produkt?.varenr} ×${x.antall}').toList()..sort()).join(', ');
    _t(kJ, '3_kundeordrer_nye: 1 ordre med 2 linjer', '1 / 2 / Vest Anlegg AS / P-120 ×2, P-400 ×1',
        '${ir.nye} / ${ir.linjer} / ${ko3?.kundenavn} / $koLinjer');
    ir = await d.importerProdukter([
      {'varenr': 'P-500', 'navn': 'Slitedel kort', 'kategori': 'Slitedel', 'pris': '480,00', 'aktiv': '1'},
      {'varenr': '', 'navn': 'Mangler varenr', 'kategori': 'Slitedel', 'pris': '100,00', 'aktiv': '1'},
      {'varenr': 'P-510', 'navn': 'Feil pris', 'kategori': 'Slitedel', 'pris': 'abc', 'aktiv': '1'},
      {'varenr': 'P-300', 'navn': 'Låsesett', 'kategori': 'Tilbehør', 'pris': '85,00', 'aktiv': '0'},
    ], prove: false, filnavn: 'selvtest_4_varer_med_feil.csv');
    _t(kJ, '4_varer_med_feil: 1 ny, 1 oppdateres, 2 feil', '1 / 1 / 2 feil', '${ir.nye} / ${ir.oppdatert} / ${ir.feil.length} feil');
    _t(kJ, 'Feilmeldinger med linjenummer', 'linje 2: Varenr og navn må fylles ut | linje 3: Ugyldig pris: abc',
        ir.feil.map((f) => 'linje ${f.linje}: ${f.tekst}').join(' | '));
    _t(kJ, 'P-300 er deaktivert (Aktiv=0)', 'false', '${(await d.hentProdukter()).firstWhere((x) => x.varenr == 'P-300').aktiv}');
    ir = await d.importerProduksjonsordrer([
      {'ordrenr': 'PO-1006', 'varenr': 'P-300', 'antall': '1'},
      {'ordrenr': 'PO-1007', 'varenr': 'P-100', 'antall': '0'},
      {'ordrenr': 'PO-1008', 'varenr': 'P-100', 'antall': '1', 'leveringsdato': '15.12.2026'},
    ], prove: true);
    _t(kJ, 'Avvis i prod.ordrer: inaktivt varenr, antall 0, feil datoformat',
        'Ukjent eller inaktivt varenr: P-300 | Ugyldig antall | Ugyldig dato (bruk ÅÅÅÅ-MM-DD)', ir.feil.map((f) => f.tekst).join(' | '));
    _t(kJ, 'Importlogg: 5 lagrede importer (prøver logges ikke)', '5', '${(await d.hentImportlogg()).length}');
  }

  String _somTekst() {
    final b = StringBuffer()
      ..writeln('DigJim NFC – selvtest $selvtestVersion, app-datalag (app $appVersion) · ${DateTime.now().toString().substring(0, 16)}')
      ..writeln('$_okAntal av ${_r.length} trinn bestått · ${(_tid.inMilliseconds / 1000).toStringAsFixed(1)} s')
      ..writeln(_slut)
      ..writeln();
    for (var i = 0; i < _r.length; i++) {
      final t = _r[i];
      b.writeln('${(i + 1).toString().padLeft(2)}  ${t.ok ? 'OK  ' : 'FEIL'}  ${t.omr} · ${t.trinn}');
      if (!t.ok) b.writeln('          forventet: ${t.forv}\n          faktisk:   ${t.fakt}');
    }
    return b.toString();
  }

  @override
  Widget build(BuildContext context) {
    final alleOk = _ferdig && _r.isNotEmpty && _okAntal == _r.length;
    return Scaffold(
      appBar: AppBar(
        title: Text('Selvtest (app-datalag) · ${datalag.innloggetEpost}', overflow: TextOverflow.ellipsis),
        actions: [
          if (!_koerer)
            IconButton(icon: const Icon(Icons.logout), tooltip: 'Logg ut', onPressed: () => datalag.loggUt()),
          if (_ferdig)
            IconButton(
              icon: const Icon(Icons.copy),
              tooltip: 'Kopier resultat',
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: _somTekst()));
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Resultatet er kopiert')));
                }
              },
            ),
        ],
      ),
      body: Column(children: [
        if (!_koerer && !_ferdig)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Automatisk test av hele flyten: produksjon, lager, plukking, sending, eksport, '
                  'kundeside (som anonym bruker), service, historikk og import – 73 trinn.'),
              const SizedBox(height: 8),
              Text('Dine DigJim NFC-data nullstilles til startdata før testen.',
                  style: TextStyle(color: Colors.red.shade700, fontWeight: FontWeight.w600)),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _nulstilEfter,
                onChanged: (v) => setState(() => _nulstilEfter = v ?? true),
                title: const Text('Nullstill igjen etter testen'),
                subtitle: const Text('Av: testdataene beholdes, så de kan ses i appen og i Sporing'),
              ),
              FilledButton.icon(onPressed: _bekraeftOgStart, icon: const Icon(Icons.play_arrow), label: const Text('Start selvtest')),
            ]),
          ),
        if (_koerer || _ferdig)
          Container(
            width: double.infinity,
            color: _koerer ? Colors.blueGrey.shade50 : (alleOk ? Colors.green.shade50 : Colors.red.shade50),
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                if (_koerer) const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.5)),
                if (_ferdig) Icon(alleOk ? Icons.check_circle : Icons.error, color: alleOk ? Colors.green : Colors.red),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _koerer
                        ? 'Kjører … ${_r.length} trinn'
                        : '$_okAntal av ${_r.length} trinn bestått · ${(_tid.inMilliseconds / 1000).toStringAsFixed(1)} s',
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                  ),
                ),
              ]),
              if (_ferdig && _slut.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(_slut)),
              if (_ferdig)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: OutlinedButton.icon(onPressed: _bekraeftOgStart, icon: const Icon(Icons.replay), label: const Text('Kjør igjen')),
                ),
            ]),
          ),
        Expanded(
          child: ListView.builder(
            itemCount: _r.length,
            itemBuilder: (context, i) {
              final t = _r[i];
              return ListTile(
                dense: true,
                leading: Icon(t.ok ? Icons.check : Icons.close, color: t.ok ? Colors.green : Colors.red),
                title: Text('${i + 1}. ${t.trinn}'),
                subtitle: t.ok
                    ? Text(t.omr)
                    : Text('${t.omr}\nForventet: ${t.forv}\nFaktisk:   ${t.fakt}', style: TextStyle(color: Colors.red.shade800)),
                isThreeLine: !t.ok,
              );
            },
          ),
        ),
      ]),
    );
  }
}
