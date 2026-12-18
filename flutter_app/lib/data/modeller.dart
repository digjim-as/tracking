// DigJim NFC - datamodeller (almindelige objekter, uafhængige af databasen)      version 261129d
// Skærmene kender kun disse typer - ikke database, tabeller eller kolonnenavne.
// Statuskoder (produceret, paa_lager, ...) og hændelsestyper er forretningsværdier og vises på norsk i appen.

/// Fejl fra datalaget. [melding] er altid en læsbar norsk tekst.
/// [avvist] = true: en forretningsregel afviste handlingen (fx forkert produkt ved plukning).
/// [avvist] = false: teknisk fejl (netværk, adgang, udløbet login ...).
class DataFeil implements Exception {
  DataFeil(this.melding, {this.avvist = false});
  final String melding;
  final bool avvist;
  @override
  String toString() => melding;
}

class Produkt {
  const Produkt({required this.id, required this.varenr, required this.navn, this.kategori, this.pris, this.aktiv = true});
  final int id;
  final String varenr;
  final String navn;
  final String? kategori;
  final double? pris;
  final bool aktiv;
  String get tekst => '$varenr $navn';
}

class Registrering {
  const Registrering(
      {required this.uid, required this.kundeNavn, this.epost, this.plassering, this.garantiStart, this.garantiSlutt});
  final String uid;
  final String kundeNavn;
  final String? epost;
  final String? plassering;
  final String? garantiStart; // ÅÅÅÅ-MM-DD
  final String? garantiSlutt; // ÅÅÅÅ-MM-DD
}

class Enhet {
  const Enhet({
    required this.uid,
    required this.status,
    this.batch,
    this.produsert,
    this.endret,
    this.detaljer,
    this.produktId,
    this.produksjonsordreId,
    this.kundeordreId,
    this.forsendelseId,
    this.produkt,
    this.produksjonsordreNr,
    this.kundeordreNr,
    this.kundenr,
    this.kundenavn,
    this.sendt,
    this.fraktnr,
  });
  final String uid;
  final String status;
  final String? batch;
  final String? produsert; // tidspunkt (ISO)
  final String? endret; // tidspunkt (ISO)
  final Map<String, dynamic>? detaljer; // brikkedetaljer (ChipInfo som JSON)
  final int? produktId;
  final int? produksjonsordreId;
  final int? kundeordreId;
  final int? forsendelseId;
  final Produkt? produkt;
  // Kun udfyldt af hentEnhet (detaljer):
  final String? produksjonsordreNr;
  final String? kundeordreNr;
  final String? kundenr;
  final String? kundenavn;
  final String? sendt; // tidspunkt (ISO)
  final String? fraktnr;
}

class Produksjonsordre {
  const Produksjonsordre({
    required this.id,
    required this.ordrenr,
    required this.produktId,
    required this.antall,
    required this.status,
    this.produkt,
    this.batch,
    this.leveringsdato,
    this.ferdig,
    this.eksportert,
  });
  final int id;
  final String ordrenr;
  final int produktId;
  final int antall;
  final String status; // aaben / faerdig / annulleret
  final Produkt? produkt;
  final String? batch;
  final String? leveringsdato;
  final String? ferdig; // tidspunkt
  final String? eksportert; // tidspunkt
}

class Ordrelinje {
  const Ordrelinje({required this.produktId, required this.antall, this.produkt});
  final int produktId;
  final int antall;
  final Produkt? produkt;
}

class Kundeordre {
  const Kundeordre({
    required this.id,
    required this.ordrenr,
    required this.status,
    this.kundenr,
    this.kundenavn,
    this.leveringsdato,
    this.linjer = const [],
  });
  final int id;
  final String ordrenr;
  final String status; // aaben / plukket / sendt / annulleret
  final String? kundenr;
  final String? kundenavn;
  final String? leveringsdato;
  final List<Ordrelinje> linjer;
}

class Forsendelse {
  const Forsendelse({
    required this.id,
    required this.kundeordreId,
    this.ordrenr,
    this.kundenr,
    this.kundenavn,
    this.sendt,
    this.fraktnr,
    this.eksportert,
  });
  final int id;
  final int kundeordreId;
  final String? ordrenr;
  final String? kundenr;
  final String? kundenavn;
  final String? sendt;
  final String? fraktnr;
  final String? eksportert;
}

class Hendelse {
  const Hendelse({required this.id, required this.type, required this.kilde, required this.tid, this.uid, this.tekst});
  final int id;
  final String? uid;
  final String type;
  final String kilde; // app / web / pc / erp
  final String tid;
  final String? tekst;
}

class ImportloggPost {
  const ImportloggPost(
      {required this.tid, required this.filtype, this.filnavn, this.nye = 0, this.oppdatert = 0, this.hoppetOver = 0, this.feil = 0});
  final String tid;
  final String filtype;
  final String? filnavn;
  final int nye, oppdatert, hoppetOver, feil;
}

class ImportFeil {
  const ImportFeil(this.linje, this.tekst);
  final int linje; // 1 = første datalinje
  final String tekst;
}

class ImportRapport {
  const ImportRapport(
      {this.nye = 0, this.oppdatert = 0, this.uendret = 0, this.hoppetOver = 0, this.linjer = 0, this.feil = const [], this.lagret = false});
  final int nye, oppdatert, uendret, hoppetOver, linjer;
  final List<ImportFeil> feil;
  final bool lagret;
}

class ProduksjonResultat {
  const ProduksjonResultat(
      {required this.uid, required this.ny, required this.produsert, required this.antall, required this.ferdig});
  final String uid;
  final bool ny; // false = eksisterende enhet rettet
  final int produsert, antall;
  final bool ferdig;
}

class LagerResultat {
  const LagerResultat({required this.uid, required this.alleredePaaLager});
  final String uid;
  final bool alleredePaaLager;
}

class PlukkResultat {
  const PlukkResultat({required this.mangler, required this.ferdig});
  final int mangler;
  final bool ferdig;
}

class SendResultat {
  const SendResultat({required this.forsendelseId, required this.antallEnheter});
  final int forsendelseId;
  final int antallEnheter;
}

class UtskiftingResultat {
  const UtskiftingResultat({required this.gammel, required this.ny, this.kunde});
  final String gammel, ny;
  final String? kunde;
}

class GarantiResultat {
  const GarantiResultat({required this.uid, this.garantiSlutt});
  final String uid;
  final String? garantiSlutt;
}

/// Det kundesiden ser (anonymt opslag).
class KundesideOppslag {
  const KundesideOppslag({
    required this.funnet,
    required this.uid,
    this.status,
    this.varenr,
    this.produkt,
    this.kategori,
    this.batch,
    this.produsert,
    this.sendt,
    this.solgt = false,
    this.registrert = false,
    this.garantiAktiv = false,
    this.kunde,
    this.plassering,
    this.garantiStart,
    this.garantiSlutt,
    this.webSkanninger,
  });
  final bool funnet;
  final String uid;
  final String? status, varenr, produkt, kategori, batch, produsert, sendt;
  final bool solgt, registrert, garantiAktiv;
  final String? kunde, plassering, garantiStart, garantiSlutt;
  final int? webSkanninger;
}

// ---------------------------------------------------------------------------
// Admin (kun admin-appen)
// ---------------------------------------------------------------------------
class Brukerstatistikk {
  const Brukerstatistikk({
    required this.epost,
    this.opprettet,
    this.sistInnlogget,
    this.sisteAktivitet,
    this.enheter = 0,
    this.produksjonsordrer = 0,
    this.kundeordrer = 0,
    this.hendelser7 = 0,
    this.hendelser30 = 0,
    this.kundeside30 = 0,
  });
  final String epost;
  final String? opprettet, sistInnlogget, sisteAktivitet;
  final int enheter, produksjonsordrer, kundeordrer, hendelser7, hendelser30, kundeside30;
}

class AktivitetLinje {
  const AktivitetLinje({required this.dato, required this.type, required this.kilde, required this.antall});
  final String dato; // ÅÅÅÅ-MM-DD (norsk tid)
  final String type, kilde;
  final int antall;
}

class MistenkeligBrikke {
  const MistenkeligBrikke({required this.uid, this.eier, this.skanninger = 0, this.dager = 0, this.forste, this.siste});
  final String uid;
  final String? eier;
  final int skanninger, dager;
  final String? forste, siste;
}

class AdminloggPost {
  const AdminloggPost({this.tid, required this.admin, required this.handling, this.detaljer});
  final String? tid;
  final String admin, handling;
  final String? detaljer;
}
