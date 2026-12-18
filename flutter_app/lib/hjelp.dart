// Indbygget hjælp i DigJim NFC-appen (version 261209a)
//   1. «?»-knappen i topbjælken: kort hjælp til den fane, man står i (hjelpFane / visHjelp).
//   2. «Hva betyr dette?» ved fejl og afvisninger: årsag og løsning (forklarFeil / visForklaring).
//   3. Tomme skærme med «sådan gør du» og en Oppdater-knap (TomSkjerm).
// Alle tekster står her, så de er lette at rette. Teksterne følger flaget evaluering
// (DemoERP under evaluering, ERP/Sporing live). Ingen netværk – virker offline.
import 'package:flutter/material.dart';

class HjelpSide {
  final String titel;
  final IconData ikon;
  final List<String> punkter;
  const HjelpSide(this.titel, this.ikon, this.punkter);
}

HjelpSide hjelpFane(int fane, bool eval) {
  final erp = eval ? 'DemoERP' : 'ERP';
  final send = eval ? 'Send ordren og skriv ut følgeseddel i DemoERP.' : 'Send ordren og skriv ut følgeseddel i ERP eller i Sporing (web).';
  switch (fane) {
    case 0:
      return HjelpSide('Produksjon – skrive brikker', Icons.precision_manufacturing, [
        'Velg en åpen produksjonsordre øverst. Ordrene kommer fra $erp.',
        'Trykk «Skriv og lagre enhet» og hold en ny brikke stille mot baksiden av telefonen til den vibrerer.',
        'Brikken skrives, kontrolleses og lagres. Telleren øker, f.eks. 2/3.',
        eval
            ? 'Når antallet er nådd, lukkes ordren, og ferdigmeldingen går automatisk til DemoERP.'
            : 'Når antallet er nådd, lukkes ordren og kan ferdigmeldes til ERP.',
        'Feil ved skriving? Hold brikken helt stille og prøv igjen. En brikke som er sendt eller registrert, kan ikke skrives på nytt.',
      ]);
    case 1:
      return HjelpSide('Lager – skanne inn', Icons.inventory_2, [
        'Øverst ser du hvor mange enheter som venter på lager.',
        'Trykk «Skann inn på lager» og hold enhetene mot telefonen én etter én.',
        'Grønn = lagt på lager. Rød boks = avvist (f.eks. ukjent eller allerede plukket) – trykk OK før neste.',
        'Trykk «Avbryt / ferdig» når du er ferdig. Skanningen stopper selv når ingenting venter.',
      ]);
    case 2:
      return HjelpSide('Plukk – til kundeordre', Icons.shopping_basket, [
        'Velg kundeordren øverst. Linjene viser hva som skal plukkes, og hvor mye som mangler.',
        'Trykk «Skann og plukk» og hold enhetene mot telefonen én etter én.',
        'Grønn = plukket. Rød boks = avvist: feil vare, allerede plukket eller ikke produsert.',
        'Feil plukket? Trykk «Angre» ved enheten under ordren – den legges tilbake på lager.',
        'Når ordren er ferdig plukket: $send',
      ]);
    case 3:
      return HjelpSide('Service – oppslag og tiltak', Icons.build, [
        'Trykk «Skann enhet» og hold enheten mot telefonen.',
        'Du ser produkt, status, kunde, garanti og alle hendelser.',
        'Tiltak: Registrer kunde, Skift ut (ny enhet overtar kunde og plassering), Bestill ny, Notat og Kasser.',
        '«Kundeside» viser det kunden ser, når de holder mobilen mot brikken.',
      ]);
    default:
      return HjelpSide('Enheter', Icons.list, [
        'Alle dine enheter med status. Velg status øverst for å filtrere.',
        'Trykk en enhet for å se alle hendelser og åpne kundesiden.',
        'Dra listen ned for å oppdatere.',
      ]);
  }
}

Future<void> visHjelp(BuildContext context, int fane, bool eval) {
  final h = hjelpFane(fane, eval);
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(h.ikon, color: Theme.of(ctx).colorScheme.primary),
            const SizedBox(width: 10),
            Expanded(child: Text(h.titel, style: Theme.of(ctx).textTheme.titleMedium)),
          ]),
          const SizedBox(height: 12),
          for (var i = 0; i < h.punkter.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(width: 24, child: Text('${i + 1}.', style: const TextStyle(fontWeight: FontWeight.w600))),
                Expanded(child: Text(h.punkter[i])),
              ]),
            ),
          const Divider(height: 20),
          const Text('Ved feil: trykk «Hva betyr dette?» i meldingen. «Kopier» kopierer hele feilteksten, '
              'så den kan sendes til leverandøren.',
              style: TextStyle(fontSize: 12.5, color: Colors.black54)),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK')),
          ),
        ]),
      ),
    ),
  );
}

// ---- 2. Forklaring af fejl og afvisninger ----
// (søgeord i lille skrift, forklaring). Første match vinder.
List<(List<String>, String)> _forklaringer(bool eval) => [
      (['nfc er slått av', 'nfc er av', 'nfc is disabled'], 'NFC er slått av på telefonen. Slå det på under Innstillinger → Tilkoblinger → NFC.'),
      (['skrivebeskyttet', 'støtter ikke ndef'], 'Brikken kan ikke skrives. Bruk en annen brikke.'),
      (['kontrollesing', 'kontakten med brikken ble brutt', 'tag was lost', 'kunne ikke leses'],
          'Brikken ble flyttet for tidlig. Hold den helt stille mot baksiden av telefonen til den vibrerer, og prøv igjen.'),
      (['kan ikke produseres på nytt'], 'Brikken er allerede i bruk lenger ute i flyten (f.eks. sendt eller registrert hos kunde). Bruk en ny brikke.'),
      (['kan ikke flyttes', 'ordren er allerede ferdig produsert'], 'Brikken hører til en produksjonsordre som er ferdig. Bruk en ny brikke.'),
      (['ikke på ordren'], 'Denne varen står ikke på kundeordren. Sjekk at du har riktig enhet – eller riktig ordre valgt øverst.'),
      (['allerede plukket'], 'Enheten er plukket før. Velg en annen enhet – eller angre den første plukkingen («Angre» ved enheten under ordren).'),
      (['ikke plukket'], 'Enheten er ikke plukket, så den kan ikke angres.'),
      (['ferdig plukket før sending'], 'Ordren har enheter som mangler. Plukk dem først i Plukk-fanen.'),
      (['ukjent enhet', 'ukjent brikke', 'finnes ikke i databasen', 'ukjent produkt'],
          'Brikken finnes ikke i systemet. Den er ikke produsert her – eller den kan være en kopi. Kontakt kontoret hvis du er i tvil.'),
      (['evalueringsversjon'],
          'Grensen i evalueringsversjonen er nådd (antall enheter, ordrer eller brukere). Nullstill demodata (meny), eller slett ordrer du ikke trenger i DemoERP.'),
      (['for mange registreringer'], 'Kundesiden tillater et begrenset antall registreringer i timen. Vent litt og prøv igjen.'),
      (['ingen forbindelse', 'socket', 'failed host lookup', 'network', 'timeout', 'timed out'],
          'Telefonen har ikke kontakt med serveren. Sjekk Wi-Fi eller mobildata og prøv igjen.'),
      (['jwt', 'utløpt', 'expired', 'ikke logget inn'], 'Innloggingen er utløpt. Logg ut og inn igjen.'),
      (['ingen tilgang', 'permission', 'not allowed'], 'Brukeren din har ikke tilgang til dette. Kontakt administrator.'),
      (['ingen åpne produksjonsordrer', 'ingen åpne kundeordrer'],
          eval ? 'Opprett ordrer i DemoERP, og trykk Oppdater i appen.' : 'Importer ordrer fra ERP i Sporing (web), og trykk Oppdater i appen.'),
    ];

String? forklarFeil(String melding, bool eval) {
  final m = melding.toLowerCase();
  for (final (ord, tekst) in _forklaringer(eval)) {
    if (ord.any(m.contains)) return tekst;
  }
  return null;
}

Future<void> visForklaring(BuildContext context, String melding, String forklaring) => showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.help_outline, size: 36),
        title: const Text('Hva betyr dette?'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(melding, style: TextStyle(color: Colors.red.shade800, fontSize: 13)),
          const SizedBox(height: 12),
          Text(forklaring),
        ]),
        actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
      ),
    );

// ---- 3. Tom skærm med vejledning ----
class TomSkjerm extends StatelessWidget {
  const TomSkjerm({super.key, required this.tittel, required this.punkter, this.onOppdater});
  final String tittel;
  final List<String> punkter;
  final VoidCallback? onOppdater;

  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.only(top: 12),
        color: Colors.amber.shade50,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(Icons.info_outline, color: Colors.amber.shade900),
              const SizedBox(width: 8),
              Expanded(child: Text(tittel, style: TextStyle(fontWeight: FontWeight.w600, color: Colors.amber.shade900))),
            ]),
            const SizedBox(height: 8),
            for (var i = 0; i < punkter.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text('${i + 1}. ${punkter[i]}', style: const TextStyle(fontSize: 13.5)),
              ),
            if (onOppdater != null)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(onPressed: onOppdater, icon: const Icon(Icons.refresh), label: const Text('Oppdater')),
              ),
          ]),
        ),
      );
}
