// DigJim NFC - datalaget (brugerappen OG admin-appen)                       version 261201l
//
// ALLE kald til databasen samles her. Resten af appen kender kun funktionerne nedenfor
// og typerne i modeller.dart. Ved skift af database (fx Azure) skal kun denne mappe
// (lib/data) skrives om - skærme og flow er uændrede.
//
// Regler:
//  * Ingen andre filer importerer databasepakken.
//  * Funktionerne har forretningsnavne og returnerer almindelige objekter (modeller.dart).
//  * Alle fejl oversættes til DataFeil med en norsk tekst. Regelbrud (fx "Produktet er ikke
//    på ordren") gives som DataFeil(avvist: true).
//  * Kommentaren "Sikkerhed:" ved hver funktion beskriver hvad databasen håndhæver i dag
//    (rækkeadgang pr. bruger = RLS, regler i databasefunktioner, triggere). Det SKAL
//    genskabes i et nyt API-lag, hvis databasen skiftes.
//
// Fælles sikkerhed (RLS) for alle tabeller: en indlogget bruger ser og ændrer kun rækker,
// hvor ejer = brugerens id. Ejer sættes automatisk ved oprettelse (standardværdi / trigger).
// Anonyme (kundesiden) har ingen direkte tabeladgang - kun de to kundeside-funktioner.

import 'package:supabase_flutter/supabase_flutter.dart';

import 'modeller.dart';
import 'oppsett.dart';

export 'modeller.dart';

/// Den ene forekomst af datalaget.
final datalag = Datalag._();

class Datalag {
  Datalag._();

  bool _startet = false;
  SupabaseClient get _db => Supabase.instance.client;
  SupabaseClient? _anonym;

  // Kundesiden testes/bruges som ægte anonym bruger: egen forbindelse uden login.
  SupabaseClient get _anon => _anonym ??= SupabaseClient(supabaseUrl, supabasePublishableKey);

  // ===========================================================================
  // Start og innlogging
  // ===========================================================================

  /// Er oppsett.dart udfyldt?
  bool get erKonfigurert => !supabaseUrl.contains('DIT-PROJEKT-ID') && !supabasePublishableKey.contains('INDSAET');

  /// Starter forbindelsen. Returnerer false hvis oppsett.dart ikke er udfyldt.
  Future<bool> start() async {
    if (!erKonfigurert) return false;
    if (_startet) return true;
    await Supabase.initialize(url: supabaseUrl, publishableKey: supabasePublishableKey);
    _startet = true;
    return true;
  }

  /// Sikkerhed: kun brugere oprettet af administrator (selvregistrering er slået fra).
  Future<void> loggInn(String epost, String passord) =>
      _kall(() => _db.auth.signInWithPassword(email: epost.trim(), password: passord));

  Future<void> loggUt() => _kall(() => _db.auth.signOut());

  bool get erInnlogget => _startet && _db.auth.currentSession != null;
  String get innloggetEpost => _startet ? (_db.auth.currentUser?.email ?? '') : '';
  String? get innloggetBrukerId => _startet ? _db.auth.currentUser?.id : null;

  /// Sender true/false når brugeren logger ind eller ud (også ved udløbet login).
  Stream<bool> get innloggingEndres => _db.auth.onAuthStateChange.map((s) => s.session != null);

  // ===========================================================================
  // Læsning
  // ===========================================================================

  static const _enhetFelter =
      'uid, batch, status, produceret, rettet, detaljer, produkt_id, prodordre_id, kundeordre_id, forsendelse_id, '
      'd3_produkter!produkt_id(id, varenr, navn, kategori, pris, aktiv)';

  /// Alle enheder, nyeste først.
  /// Sikkerhed: RLS - kun egne enheder.
  Future<List<Enhet>> hentEnheter() => _kall(() async {
        final r = await _db.from('d3_enheder').select(_enhetFelter).order('produceret', ascending: false);
        return r.map(_enhet).toList();
      });

  /// Én enhed med ordrer og forsendelse, eller null hvis den ikke findes.
  /// Sikkerhed: RLS - kun egne enheder (andres enheder findes "ikke").
  Future<Enhet?> hentEnhet(String uid) => _kall(() async {
        final r = await _db
            .from('d3_enheder')
            .select('$_enhetFelter, d3_prodordrer!prodordre_id(ordrenr), '
                'd3_kundeordrer!kundeordre_id(ordrenr, kundenr, kundenavn), d3_forsendelser!forsendelse_id(sendt, fragtnr)')
            .eq('uid', uid)
            .maybeSingle();
        return r == null ? null : _enhet(r);
      });

  /// Garantiregistrering for en enhed, eller null.
  /// Sikkerhed: RLS - kun egne (ejer arves fra enheden ved registrering fra kundesiden).
  Future<Registrering?> hentRegistrering(String uid) => _kall(() async {
        final r = await _db.from('d3_registreringer').select().eq('uid', uid).maybeSingle();
        return r == null ? null : _registrering(r);
      });

  /// Alle garantiregistreringer.
  /// Sikkerhed: RLS - kun egne.
  Future<List<Registrering>> hentRegistreringer() => _kall(() async {
        final r = await _db.from('d3_registreringer').select();
        return r.map(_registrering).toList();
      });

  /// Hændelser for én enhed, nyeste først. [antall] = højst så mange.
  /// Sikkerhed: RLS - kun egne.
  Future<List<Hendelse>> hentHendelser(String uid, {int? antall}) => _kall(() async {
        final q = _db.from('d3_haendelser').select().eq('uid', uid).order('tid', ascending: false);
        final r = antall == null ? await q : await q.limit(antall);
        return r.map(_hendelse).toList();
      });

  /// Seneste hændelser for alle enheder, nyeste først.
  /// Sikkerhed: RLS - kun egne.
  Future<List<Hendelse>> hentSisteHendelser({int antall = 300}) => _kall(() async {
        final r = await _db.from('d3_haendelser').select().order('tid', ascending: false).limit(antall);
        return r.map(_hendelse).toList();
      });

  /// Hændelser i perioden [fra, til> (lokal tid), nyeste først - til statistikk.
  /// Sikkerhed: RLS (samme som hentSisteHendelser).
  Future<List<Hendelse>> hentHendelserIPeriode(DateTime fra, DateTime til) => _kall(() async {
        final r = await _db
            .from('d3_haendelser')
            .select()
            .gte('tid', fra.toUtc().toIso8601String())
            .lt('tid', til.toUtc().toIso8601String())
            .order('tid', ascending: false)
            .limit(50000);
        return r.map(_hendelse).toList();
      });

  /// Aktive produkter til valglister. Rækkefølge som hidtil i appen (varenr faldende).
  /// Sikkerhed: RLS - kun egne.
  Future<List<Produkt>> hentAktiveProdukter() => _kall(() async {
        final r = await _db.from('d3_produkter').select().eq('aktiv', true).order('varenr', ascending: false);
        return r.map(_produkt).toList();
      });

  /// Alle produkter (også inaktive), varenr stigende.
  /// Sikkerhed: RLS - kun egne.
  Future<List<Produkt>> hentProdukter() => _kall(() async {
        final r = await _db.from('d3_produkter').select().order('varenr', ascending: true);
        return r.map(_produkt).toList();
      });

  /// Åbne produktionsordrer. Rækkefølge som hidtil i appen (ordrenr faldende).
  /// Sikkerhed: RLS - kun egne.
  Future<List<Produksjonsordre>> hentAapneProduksjonsordrer() => _kall(() async {
        final r = await _db
            .from('d3_prodordrer')
            .select('*, d3_produkter!produkt_id(id, varenr, navn, kategori, pris, aktiv)')
            .eq('status', 'aaben')
            .order('ordrenr', ascending: false);
        return r.map(_prodordre).toList();
      });

  /// Alle produktionsordrer, nyeste først.
  /// Sikkerhed: RLS - kun egne.
  Future<List<Produksjonsordre>> hentProduksjonsordrer() => _kall(() async {
        final r = await _db
            .from('d3_prodordrer')
            .select('*, d3_produkter!produkt_id(id, varenr, navn, kategori, pris, aktiv)')
            .order('id', ascending: false);
        return r.map(_prodordre).toList();
      });

  static const _kundeordreFelter =
      '*, d3_ordrelinjer(antal, produkt_id, d3_produkter!produkt_id(id, varenr, navn, kategori, pris, aktiv))';

  /// Kundeordrer der kan plukkes (åbne eller plukkede). Rækkefølge som hidtil (ordrenr faldende).
  /// Sikkerhed: RLS - kun egne.
  Future<List<Kundeordre>> hentAapneKundeordrer() => _kall(() async {
        final r = await _db
            .from('d3_kundeordrer')
            .select(_kundeordreFelter)
            .inFilter('status', ['aaben', 'plukket'])
            .order('ordrenr', ascending: false);
        return r.map(_kundeordre).toList();
      });

  /// Alle kundeordrer, nyeste først.
  /// Sikkerhed: RLS - kun egne.
  Future<List<Kundeordre>> hentKundeordrer() => _kall(() async {
        final r = await _db.from('d3_kundeordrer').select(_kundeordreFelter).order('id', ascending: false);
        return r.map(_kundeordre).toList();
      });

  /// Alle forsendelser, nyeste først.
  /// Sikkerhed: RLS - kun egne.
  Future<List<Forsendelse>> hentForsendelser() => _kall(() async {
        final r = await _db
            .from('d3_forsendelser')
            .select('*, d3_kundeordrer!kundeordre_id(ordrenr, kundenr, kundenavn)')
            .order('id', ascending: false);
        return r.map(_forsendelse).toList();
      });

  /// Importloggen, nyeste først.
  /// Sikkerhed: RLS - kun egne.
  Future<List<ImportloggPost>> hentImportlogg({int antall = 100}) => _kall(() async {
        final r = await _db.from('d3_importlog').select().order('id', ascending: false).limit(antall);
        return r
            .map((x) => ImportloggPost(
                tid: '${x['tid']}',
                filtype: '${x['filtype']}',
                filnavn: x['filnavn'] as String?,
                nye: _int(x['nye']),
                oppdatert: _int(x['opdateret']),
                hoppetOver: _int(x['sprunget']),
                feil: _int(x['fejl'])))
            .toList();
      });

  /// Kontrol af adgangsreglerne: antal synlige rækker (produkter, kundeordrer, hændelser)
  /// der IKKE tilhører den indloggede bruger. Skal altid være 0.
  /// Sikkerhed: RLS - det er netop det, der kontrolleres.
  Future<int> antallFremmedeRader() => _kall(() async {
        final mig = innloggetBrukerId ?? '';
        var n = 0;
        for (final t in ['d3_produkter', 'd3_kundeordrer', 'd3_haendelser']) {
          n += (await _db.from(t).select('ejer').neq('ejer', mig)).length;
        }
        return n;
      });

  /// Logger brug i aktivitetsloggen (statistik): 'app_aapnet' / 'webapp_aapnet' (hver start/login) eller 'app_oppslag'.
  /// Venter ikke og ignorerer fejl - må aldrig forstyrre brugeren.
  /// Sikkerhed: databasefunktion d3_logg_aktivitet - kun indloggede, kun kendte typer.
  /// Gemmer kun bruger, tid, type og kilde.
  void loggAktivitet(String type) {
    if (!erInnlogget) return;
    _db.rpc('d3_logg_aktivitet', params: {'p_type': type}).then((_) {}, onError: (_) {});
  }

  // ===========================================================================
  // Flow: produktion, lager, plukning, sending
  // ===========================================================================

  /// Registrerer en (nyskrevet) brikke som produceret på en produktionsordre.
  /// [brikkeinfo] = brikkedetaljer som JSON (ChipInfo.toJson), kan være null.
  /// Sikkerhed: RLS. Databasefunktion d3_producer: ordren skal være åben og ikke fuld,
  /// enheden må ikke allerede have en senere status; lukker ordren når antallet er nået; logger hændelse.
  Future<ProduksjonResultat> produserEnhet(String uid, int produksjonsordreId, Map<String, dynamic>? brikkeinfo) =>
      _kall(() async {
        final s = _svar(await _db.rpc('d3_producer',
            params: {'p_uid': uid, 'p_prodordre': produksjonsordreId, 'p_detaljer': brikkeinfo}));
        return ProduksjonResultat(
            uid: '${s['uid']}',
            ny: s['ny'] == true,
            produsert: _int(s['produceret']),
            antall: _int(s['antal']),
            ferdig: s['faerdig'] == true);
      });

  /// Lægger en produceret enhed på lager.
  /// Sikkerhed: RLS. Databasefunktion d3_paa_lager: kun fra status produceret; logger hændelse.
  Future<LagerResultat> leggPaaLager(String uid) => _kall(() async {
        final s = _svar(await _db.rpc('d3_paa_lager', params: {'p_uid': uid}));
        return LagerResultat(uid: '${s['uid']}', alleredePaaLager: s['allerede'] == true);
      });

  /// Plukker en enhed til en kundeordre.
  /// Sikkerhed: RLS. Databasefunktion d3_pluk: produktet skal være på ordren, ikke plukket for mange,
  /// enheden skal være produceret/på lager og ikke plukket til en anden ordre; markerer ordren plukket.
  Future<PlukkResultat> plukkEnhet(int kundeordreId, String uid) => _kall(() async {
        final s = _svar(await _db.rpc('d3_pluk', params: {'p_kundeordre': kundeordreId, 'p_uid': uid}));
        return PlukkResultat(mangler: _int(s['mangler']), ferdig: s['faerdig'] == true);
      });

  /// Fortryder plukning: enheden tilbage på lager, ordren åben igen.
  /// Sikkerhed: RLS. Databasefunktion d3_fortryd_pluk: kun plukkede enheder; logger hændelse.
  Future<void> angrePlukk(String uid) => _kall(() async {
        _svar(await _db.rpc('d3_fortryd_pluk', params: {'p_uid': uid}));
      });

  /// Sender en færdigplukket kundeordre: opretter forsendelse, alle enheder -> sendt.
  /// Sikkerhed: RLS. Databasefunktion d3_send: kun ordrer med status plukket; logger hændelser.
  Future<SendResultat> sendOrdre(int kundeordreId, String? fraktnr) => _kall(() async {
        final s = _svar(await _db.rpc('d3_send', params: {'p_kundeordre': kundeordreId, 'p_fragtnr': fraktnr}));
        return SendResultat(forsendelseId: _int(s['forsendelse']), antallEnheter: _int(s['enheder']));
      });

  // ===========================================================================
  // Service og garanti
  // ===========================================================================

  /// Registrerer garanti (12 måneder) for en sendt/leveret enhed - fra appen.
  /// Sikkerhed: databasefunktion d3_registrer (samme som kundesiden): kun status sendt/leveret,
  /// navn påkrævet, gyldig e-post, højst 30 registreringer i timen i alt.
  Future<GarantiResultat> registrerGaranti(String uid, String navn, String? epost, String? plassering) =>
      _kall(() async {
        final s = _svar(await _db.rpc('d3_registrer',
            params: {'p_id': uid, 'p_navn': navn, 'p_email': epost, 'p_placering': plassering}));
        return GarantiResultat(uid: '${s['uid']}', garantiSlutt: s['garanti_slut'] as String?);
      });

  /// Skifter en enhed ud med en ny. Den nye overtager kunde, plassering og ny garanti.
  /// Sikkerhed: RLS. Databasefunktion d3_udskift: den gamle må ikke være udskiftet/kasseret,
  /// den nye skal være produceret og ikke registreret; logger hændelser (også "udleveret").
  Future<UtskiftingResultat> skiftUtEnhet(String gammelUid, String nyUid) => _kall(() async {
        final s = _svar(await _db.rpc('d3_udskift', params: {'p_gammel': gammelUid, 'p_ny': nyUid}));
        return UtskiftingResultat(gammel: '${s['gammel']}', ny: '${s['ny']}', kunde: s['kunde'] as String?);
      });

  /// Kasserer en enhed (garantien afsluttes) og logger hændelsen med årsag.
  /// Sikkerhed: RLS - kun egne enheder. (Ingen databaseregel - status sættes direkte.)
  Future<void> kasserEnhet(String uid, String? aarsag) => _kall(() async {
        await _db
            .from('d3_enheder')
            .update({'status': 'kasseret', 'rettet': DateTime.now().toUtc().toIso8601String()}).eq('uid', uid);
        await _log(uid, 'kasseret', aarsag);
      });

  /// Logger at enheden er skannet i service.
  /// Sikkerhed: RLS. Ejer sættes automatisk (trigger d3_arv_ejer).
  Future<void> loggSkanning(String uid, String tekst) => _kall(() => _log(uid, 'scannet', tekst));

  /// Gemmer et notat på enheden.
  /// Sikkerhed: RLS. Ejer sættes automatisk.
  Future<void> lagreNotat(String uid, String tekst) => _kall(() => _log(uid, 'note', tekst));

  /// Registrerer en bestilling (sendes videre til ERP) som hændelse på enheden.
  /// Sikkerhed: RLS. Ejer sættes automatisk.
  Future<void> registrerBestilling(String uid, String tekst) => _kall(() => _log(uid, 'bestilt', tekst));

  Future<void> _log(String uid, String type, String? tekst) async {
    await _db.rpc('d3_log', params: {
      'p_uid': uid,
      'p_type': type,
      'p_tekst': (tekst == null || tekst.trim().isEmpty) ? null : tekst.trim(),
      'p_kilde': 'app'
    });
  }

  // ===========================================================================
  // ERP: import og eksport-markering
  // ===========================================================================

  /// Importerer produkter. Rækker: varenr, navn, kategori, pris (decimalkomma ok), aktiv (1/0).
  /// [prove] = true: kun kontrol og rapport - intet gemmes.
  /// Sikkerhed: RLS. Databasefunktion d3_import_produkter: kontrol pr. linje, kendt varenr opdateres, importlog.
  Future<ImportRapport> importerProdukter(List<Map<String, String>> rader, {required bool prove, String? filnavn}) =>
      _import('d3_import_produkter', rader, prove, filnavn);

  /// Importerer produktionsordrer. Rækker: ordrenr, varenr, antall, batch, leveringsdato (ÅÅÅÅ-MM-DD).
  /// Sikkerhed: RLS. Databasefunktion d3_import_prodordrer: kendte ordrenumre springes over, aktivt varenr krævet.
  Future<ImportRapport> importerProduksjonsordrer(List<Map<String, String>> rader, {required bool prove, String? filnavn}) =>
      _import('d3_import_prodordrer', rader, prove, filnavn);

  /// Importerer kundeordrer (én række pr. ordrelinje). Rækker: ordrenr, kundenr, kundenavn, varenr, antall, leveringsdato.
  /// Sikkerhed: RLS. Databasefunktion d3_import_kundeordrer: kendte ordrenumre springes over.
  Future<ImportRapport> importerKundeordrer(List<Map<String, String>> rader, {required bool prove, String? filnavn}) =>
      _import('d3_import_kundeordrer', rader, prove, filnavn);

  Future<ImportRapport> _import(String funktion, List<Map<String, String>> rader, bool prove, String? filnavn) =>
      _kall(() async {
        // Neutrale feltnavne -> databasens: antall -> antal
        final ud = [
          for (final r in rader) {for (final e in r.entries) (e.key == 'antall' ? 'antal' : e.key): e.value}
        ];
        final s = Map<String, dynamic>.from(
            await _db.rpc(funktion, params: {'p_rader': ud, 'p_test': prove, 'p_filnavn': filnavn}) as Map);
        return ImportRapport(
          nye: _int(s['nye']),
          oppdatert: _int(s['opdateret']),
          uendret: _int(s['uaendret']),
          hoppetOver: _int(s['sprunget']),
          linjer: _int(s['linjer']),
          feil: [for (final f in (s['fejl'] as List? ?? const [])) ImportFeil(_int(f['linje']), '${f['fejl']}')],
          lagret: s['gemt'] == true,
        );
      });

  /// Markerer ferdigmelding for produktionsordrer som eksporteret til ERP.
  /// Sikkerhed: RLS - kun egne ordrer.
  Future<void> merkFerdigmeldingEksportert(List<int> produksjonsordreIder) => _kall(() async {
        if (produksjonsordreIder.isEmpty) return;
        await _db
            .from('d3_prodordrer')
            .update({'eksporteret': DateTime.now().toUtc().toIso8601String()}).inFilter('id', produksjonsordreIder);
      });

  /// Markerer forsendelser som eksporteret (fakturagrunnlag) til ERP.
  /// Sikkerhed: RLS - kun egne forsendelser.
  Future<void> merkForsendelserEksportert(List<int> forsendelseIder) => _kall(() async {
        if (forsendelseIder.isEmpty) return;
        await _db
            .from('d3_forsendelser')
            .update({'eksporteret': DateTime.now().toUtc().toIso8601String()}).inFilter('id', forsendelseIder);
      });

  // ===========================================================================
  // Demo
  // ===========================================================================

  /// Sletter den indloggede brugers Demo 3-data og lægger startdata ind.
  /// Sikkerhed: databasefunktion d3_nulstil - kan kun ramme den indloggede brugers egne data.
  /// kilde = 'app' eller 'pc' (vises i aktivitetsloggen). Ikke-admin: kun hvis admin tillader det
  /// (d3_innstillinger "demo_nullstill") og højst 10 gange pr. døgn - kræver d3_17_nullstill_selv.sql.
  Future<void> nullstillDemo({String kilde = 'app'}) => _kall(() async {
        _svar(await _db.rpc('d3_nulstil', params: {'p_kilde': kilde}));
      });

  /// Evalueringsflag (d3_20): true = evalueringsversjon med begrænsninger. true ved fejl / gammel database.
  Future<bool> evaluering() async {
    try {
      return (await _db.rpc('d3_evaluering')) != false;
    } catch (_) {
      return true;
    }
  }

  /// Admin: status for evalueringsflaget {evaluering, er_udvikler, endret, endret_av}. null hvis d3_20 mangler.
  Future<Map<String, dynamic>?> hentEvalueringStatus() async {
    try {
      final r = await _db.rpc('d3_evaluering_status');
      return r is Map ? Map<String, dynamic>.from(r) : null;
    } catch (_) {
      return null;
    }
  }

  /// Kun udvikleren (tabellen d3_udvikler): slå evaluering til/fra. Sikkerhed: d3_sett_evaluering.
  Future<void> settEvaluering(bool evaluering) => _kall(() async {
        _svar(await _db.rpc('d3_sett_evaluering', params: {'p_evaluering': evaluering}));
      });

  /// Må den indloggede bruger selv nulstille til startdata? (false ved fejl / gammel database)
  Future<bool> demoNullstillTillatt() async {
    try {
      return (await _db.rpc('d3_demo_nullstill_tillatt')) == true;
    } catch (_) {
      return false;
    }
  }

  /// Admin: slå "brugerne kan nulstille selv" til/fra. Sikkerhed: d3_sett_demo_nullstill - kun admin.
  Future<void> settDemoNullstill(bool tillatt) => _kall(() async {
        _svar(await _db.rpc('d3_sett_demo_nullstill', params: {'p_tillatt': tillatt}));
      });

  // ===========================================================================
  // Kundesiden (anonym - ingen login)
  // ===========================================================================

  /// Slår en enhed op som kunden gør (anonymt). [nettleser] logges som kort tekst.
  /// Sikkerhed: anonym adgang kun via databasefunktion d3_opslag (security definer):
  /// returnerer kun udvalgte felter, kundens navn forkortet; logger højst én web-skanning pr. minut.
  Future<KundesideOppslag> slaaOppEnhet(String uid, String nettleser) => _kall(() async {
        final s = Map<String, dynamic>.from(
            await _anon.rpc('d3_opslag', params: {'p_id': uid, 'p_browser': nettleser}) as Map);
        if (s['fejl'] != null) throw DataFeil('${s['fejl']}', avvist: true);
        return KundesideOppslag(
          funnet: s['fundet'] == true,
          uid: '${s['uid'] ?? uid}',
          status: s['status'] as String?,
          varenr: s['varenr'] as String?,
          produkt: s['produkt'] as String?,
          kategori: s['kategori'] as String?,
          batch: s['batch'] as String?,
          produsert: s['produceret'] as String?,
          sendt: s['sendt'] as String?,
          solgt: s['solgt'] == true,
          registrert: s['registreret'] == true,
          garantiAktiv: s['garanti_aktiv'] == true,
          kunde: s['kunde'] as String?,
          plassering: s['placering'] as String?,
          garantiStart: s['garanti_start'] as String?,
          garantiSlutt: s['garanti_slut'] as String?,
          webSkanninger: s['web_scanninger'] == null ? null : _int(s['web_scanninger']),
        );
      });

  /// Kunden registrerer garanti (anonymt).
  /// Sikkerhed: anonym adgang kun via databasefunktion d3_registrer (security definer):
  /// kun sendt/leveret, navn påkrævet, gyldig e-post, højst 30 registreringer i timen i alt.
  Future<GarantiResultat> registrerGarantiSomKunde(String uid, String navn, String? epost, String? plassering) =>
      _kall(() async {
        final s = _svar(await _anon.rpc('d3_registrer',
            params: {'p_id': uid, 'p_navn': navn, 'p_email': epost, 'p_placering': plassering}));
        return GarantiResultat(uid: '${s['uid']}', garantiSlutt: s['garanti_slut'] as String?);
      });

  /// Kontrol: kan en anonym bruger læse tabellerne direkte? Skal være false.
  /// Sikkerhed: anonym har ingen tabelrettigheder (revoke) - det er netop det, der kontrolleres.
  Future<bool> anonymKanLeseTabeller() async {
    try {
      await _anon.from('d3_enheder').select('uid').limit(1);
      return true;
    } catch (_) {
      return false;
    }
  }

  // ===========================================================================
  // Admin (kun appen "DigJim NFC Admin" - brugerappen kalder dem ikke)
  // Sikkerhed for HELE afsnittet: databasefunktionerne (security definer) kontrollerer selv,
  // at den indloggede står på admin-listen (tabel d3_admin), og afviser alle andre med
  // "Ingen tilgang". Appen giver ingen adgang i sig selv.
  // ===========================================================================

  /// Er den indloggede administrator? Sikkerhed: d3_er_admin (admin-listen).
  Future<bool> erAdmin() async {
    try {
      return (await _db.rpc('d3_er_admin')) == true;
    } catch (_) {
      return false;
    }
  }

  /// Én linje pr. bruger. Test-brikker (7E:57…) tælles ikke. Sikkerhed: d3_brugerstatistik - kun admin.
  Future<List<Brukerstatistikk>> hentBrukerstatistikk() => _kall(() async {
        final r = await _db.rpc('d3_brugerstatistik') as List;
        return [
          for (final x in r)
            () {
              final m = Map<String, dynamic>.from(x as Map);
              return Brukerstatistikk(
                epost: '${m['epost']}',
                opprettet: _str(m['oprettet']),
                sistInnlogget: _str(m['sidst_login']),
                sisteAktivitet: _str(m['sidste_aktivitet']),
                enheter: _int(m['enheder']),
                produksjonsordrer: _int(m['prodordrer']),
                kundeordrer: _int(m['kundeordrer']),
                hendelser7: _int(m['haendelser_7']),
                hendelser30: _int(m['haendelser_30']),
                kundeside30: _int(m['kundeside_30']),
              );
            }(),
        ];
      });

  /// Aktivitet for én bruger pr. dag og type de sidste [dager] dage (1–92). Kilde "web" = anonym kunde.
  /// Sikkerhed: d3_brukeraktivitet - kun admin. Aktivitetsloggen overlever nulstilling (3 måneder).
  Future<List<AktivitetLinje>> hentBrukeraktivitet(String epost, {int dager = 30}) => _kall(() async {
        final r = await _db.rpc('d3_brukeraktivitet', params: {'p_epost': epost, 'p_dager': dager}) as List;
        return [
          for (final x in r)
            AktivitetLinje(
              dato: '${(x as Map)['dato']}',
              type: '${x['type']}',
              kilde: '${x['kilde']}',
              antall: _int(x['antall']),
            ),
        ];
      });

  /// Nulstiller én brugers data til startdata. Aktivitetsloggen bevares.
  /// Sikkerhed: d3_nullstill_bruker - kun admin; logges i admin-loggen.
  Future<void> nullstillBruker(String epost) => _kall(() async {
        _svar(await _db.rpc('d3_nullstill_bruker', params: {'p_epost': epost}));
      });

  /// Alle data for én bruger som JSON-objekt (til fil). Sikkerhed: d3_admin_eksport - kun admin; logges.
  Future<Map<String, dynamic>> eksporterBruker(String epost) => _kall(() async {
        final d = _svar(await _db.rpc('d3_admin_eksport', params: {'p_epost': epost}));
        _db.rpc('d3_admin_eksport_logg', params: {'p_epost': epost}).then((_) {}, onError: (_) {});
        return d;
      });

  /// Finder en brik på tværs af alle brugere. Returnerer {funnet: false, uid} hvis ukendt, ellers
  /// eier, status, varenr, produkt, batch, produsert, endret, prodordre, kundeordre, kunde, sendt,
  /// fraktnr, test, registrering{...}, web_skanninger, hendelser[{tid,type,kilde,tekst}].
  /// Sikkerhed: d3_finn_brikke - kun admin.
  Future<Map<String, dynamic>> finnBrikke(String id) => _kall(() async {
        final m = Map<String, dynamic>.from(await _db.rpc('d3_finn_brikke', params: {'p_id': id}) as Map);
        if (m['fejl'] != null) throw DataFeil('${m['fejl']}', avvist: true);
        return m;
      });

  /// Permanent historik for én brik (overlever nulstilling). Liste af {tid, bruker, type, kilde, tekst,
  /// person} - person = {navn, epost, plassering, garanti_start, garanti_slutt} ved garantiregistrering.
  /// Tekst og person er krypteret i databasen og dekrypteres her kun for admin.
  /// Sikkerhed: d3_brikkehistorikk - kun admin (kræver d3_13_brikkelogg.sql).
  Future<List<Map<String, dynamic>>> hentBrikkehistorikk(String id) => _kall(() async {
        final m = Map<String, dynamic>.from(await _db.rpc('d3_brikkehistorikk', params: {'p_id': id}) as Map);
        if (m['fejl'] != null) throw DataFeil('${m['fejl']}', avvist: true);
        return [for (final l in (m['linjer'] as List? ?? const [])) Map<String, dynamic>.from(l as Map)];
      });

  /// Brikker med mange anonyme skanninger på kundesiden. Sikkerhed: d3_mistenkelige - kun admin.
  Future<List<MistenkeligBrikke>> hentMistenkelige({int dager = 30, int minimum = 10}) => _kall(() async {
        final r = await _db.rpc('d3_mistenkelige', params: {'p_dager': dager, 'p_min': minimum}) as List;
        return [
          for (final x in r)
            MistenkeligBrikke(
              uid: '${(x as Map)['uid']}',
              eier: _str(x['eier']),
              skanninger: _int(x['skanninger']),
              dager: _int(x['dager_med_skanning']),
              forste: _str(x['forste']),
              siste: _str(x['siste']),
            ),
        ];
      });

  /// Tal for hele systemet (JSON). Sikkerhed: d3_systemstatus - kun admin.
  Future<Map<String, dynamic>> hentSystemstatus() =>
      _kall(() async => Map<String, dynamic>.from(await _db.rpc('d3_systemstatus') as Map));

  /// Admin-loggen, nyeste først. Sikkerhed: d3_hent_adminlogg - kun admin.
  Future<List<AdminloggPost>> hentAdminlogg({int antall = 200}) => _kall(() async {
        final r = await _db.rpc('d3_hent_adminlogg', params: {'p_antall': antall}) as List;
        return [
          for (final x in r)
            AdminloggPost(
              tid: _str((x as Map)['tid']),
              admin: '${x['admin']}',
              handling: '${x['handling']}',
              detaljer: _str(x['detaljer']),
            ),
        ];
      });

  /// Logger en admin-handling (nfc_toemt, nfc_oppdatert, nfc_laast, selvtest, innlogget). Fejl ignoreres.
  /// Sikkerhed: d3_admin_logg - kun admin, kun kendte handlinger.
  void loggAdminhandling(String handling, [String? detaljer]) {
    if (!erInnlogget) return;
    _db.rpc('d3_admin_logg', params: {'p_handling': handling, 'p_detaljer': detaljer}).then((_) {}, onError: (_) {});
  }

  // ===========================================================================
  // Intern: fejl og omsætning fra databasens rækker til modeller
  // ===========================================================================

  Future<T> _kall<T>(Future<T> Function() f) async {
    try {
      return await f();
    } on DataFeil {
      rethrow;
    } catch (e) {
      throw DataFeil(_oversett(e));
    }
  }

  /// Svar fra en databasefunktion: {ok:false, fejl:...} bliver til DataFeil(avvist).
  Map<String, dynamic> _svar(dynamic svar) {
    final m = Map<String, dynamic>.from(svar as Map);
    if (m['ok'] == false) throw DataFeil('${m['fejl'] ?? 'Avvist'}', avvist: true);
    return m;
  }

  String _oversett(Object e) {
    if (e is AuthException) {
      final m = e.message.toLowerCase();
      if (m.contains('invalid login')) return 'Feil e-post eller passord';
      if (m.contains('not confirmed')) return 'E-posten er ikke bekreftet';
      return 'Innlogging: ${e.message}';
    }
    if (e is PostgrestException) {
      final m = e.message.toLowerCase();
      if (m.contains('jwt') && m.contains('expired')) return 'Innloggingen er utløpt – logg inn på nytt';
      if (e.code == '42501' || m.contains('permission denied')) return 'Ingen tilgang';
      return e.message;
    }
    final t = e.toString();
    if (t.contains('SocketException') || t.contains('Failed host lookup') || t.contains('ClientException') ||
        t.contains('XMLHttpRequest')) {
      return 'Ingen forbindelse til serveren – sjekk nettet';
    }
    return t;
  }

  static int _int(dynamic v) => v == null ? 0 : (v as num).toInt();
  static int? _intN(dynamic v) => v == null ? null : (v as num).toInt();
  static String? _str(dynamic v) => v?.toString();
  static Map<String, dynamic>? _map(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : null;

  Produkt _produkt(Map<String, dynamic> r) => Produkt(
        id: _int(r['id']),
        varenr: '${r['varenr']}',
        navn: '${r['navn']}',
        kategori: r['kategori'] as String?,
        pris: r['pris'] == null ? null : (r['pris'] as num).toDouble(),
        aktiv: r['aktiv'] != false,
      );

  Produkt? _produktN(dynamic v) {
    final m = _map(v);
    return m == null ? null : _produkt(m);
  }

  Enhet _enhet(Map<String, dynamic> r) {
    final po = _map(r['d3_prodordrer']);
    final ko = _map(r['d3_kundeordrer']);
    final fs = _map(r['d3_forsendelser']);
    return Enhet(
      uid: '${r['uid']}',
      status: '${r['status']}',
      batch: r['batch'] as String?,
      produsert: _str(r['produceret']),
      endret: _str(r['rettet']),
      detaljer: _map(r['detaljer']),
      produktId: _intN(r['produkt_id']),
      produksjonsordreId: _intN(r['prodordre_id']),
      kundeordreId: _intN(r['kundeordre_id']),
      forsendelseId: _intN(r['forsendelse_id']),
      produkt: _produktN(r['d3_produkter']),
      produksjonsordreNr: po?['ordrenr'] as String?,
      kundeordreNr: ko?['ordrenr'] as String?,
      kundenr: ko?['kundenr'] as String?,
      kundenavn: ko?['kundenavn'] as String?,
      sendt: _str(fs?['sendt']),
      fraktnr: fs?['fragtnr'] as String?,
    );
  }

  Registrering _registrering(Map<String, dynamic> r) => Registrering(
        uid: '${r['uid']}',
        kundeNavn: '${r['kunde_navn']}',
        epost: r['email'] as String?,
        plassering: r['placering'] as String?,
        garantiStart: _str(r['garanti_start']),
        garantiSlutt: _str(r['garanti_slut']),
      );

  Hendelse _hendelse(Map<String, dynamic> r) => Hendelse(
        id: _int(r['id']),
        uid: r['uid'] as String?,
        type: '${r['type']}',
        tekst: r['tekst'] as String?,
        kilde: '${r['kilde']}',
        tid: '${r['tid']}',
      );

  Produksjonsordre _prodordre(Map<String, dynamic> r) => Produksjonsordre(
        id: _int(r['id']),
        ordrenr: '${r['ordrenr']}',
        produktId: _int(r['produkt_id']),
        antall: _int(r['antal']),
        status: '${r['status']}',
        produkt: _produktN(r['d3_produkter']),
        batch: r['batch'] as String?,
        leveringsdato: _str(r['leveringsdato']),
        ferdig: _str(r['faerdig']),
        eksportert: _str(r['eksporteret']),
      );

  Kundeordre _kundeordre(Map<String, dynamic> r) => Kundeordre(
        id: _int(r['id']),
        ordrenr: '${r['ordrenr']}',
        status: '${r['status']}',
        kundenr: r['kundenr'] as String?,
        kundenavn: r['kundenavn'] as String?,
        leveringsdato: _str(r['leveringsdato']),
        linjer: [
          for (final l in (r['d3_ordrelinjer'] as List? ?? const []))
            Ordrelinje(
                produktId: _int(l['produkt_id']), antall: _int(l['antal']), produkt: _produktN(l['d3_produkter'])),
        ],
      );

  Forsendelse _forsendelse(Map<String, dynamic> r) {
    final ko = _map(r['d3_kundeordrer']);
    return Forsendelse(
      id: _int(r['id']),
      kundeordreId: _int(r['kundeordre_id']),
      ordrenr: ko?['ordrenr'] as String?,
      kundenr: ko?['kundenr'] as String?,
      kundenavn: ko?['kundenavn'] as String?,
      sendt: _str(r['sendt']),
      fraktnr: r['fragtnr'] as String?,
      eksportert: _str(r['eksporteret']),
    );
  }
}
