// Analyse af en scannet NFC-chip (Android).
// Samler ID, teknologier, NFC-A-data, chipmodel (GET_VERSION) og NDEF-indhold.
import 'dart:convert';
import 'dart:typed_data';

import 'package:ndef_record/ndef_record.dart';
import 'package:nfc_manager/nfc_manager.dart';
import 'package:nfc_manager/nfc_manager_android.dart';

typedef Felt = MapEntry<String, String>;
typedef Sektion = MapEntry<String, List<Felt>>;

class ChipInfo {
  ChipInfo({
    required this.uid,
    required this.chipType,
    required this.sektioner,
    DateTime? tid,
  }) : tid = tid ?? DateTime.now();

  /// Til lagring i databasen (kolonnen noter.detaljer, jsonb)
  Map<String, dynamic> toJson() => {
        'version': 1,
        'uid': uid,
        'chipType': chipType,
        'tid': tid.toUtc().toIso8601String(),
        'sektioner': [
          for (final s in sektioner)
            {
              'navn': s.key,
              'felter': [
                for (final f in s.value) {'navn': f.key, 'vaerdi': f.value},
              ],
            },
        ],
      };

  /// Genskab fra databasen
  factory ChipInfo.fromJson(Map<String, dynamic> j) => ChipInfo(
        uid: (j['uid'] ?? '') as String,
        chipType: (j['chipType'] ?? 'Ukjent') as String,
        tid: DateTime.tryParse((j['tid'] ?? '') as String)?.toLocal(),
        sektioner: [
          for (final s in (j['sektioner'] as List? ?? const []))
            Sektion((s['navn'] ?? '') as String, [
              for (final f in (s['felter'] as List? ?? const []))
                Felt((f['navn'] ?? '') as String, (f['vaerdi'] ?? '') as String),
            ]),
        ],
      );

  final String uid;
  final String chipType;
  final List<Sektion> sektioner;
  final DateTime tid;

  /// Hele analysen som tekst (til kopiering)
  String somTekst() {
    final b = StringBuffer()
      ..writeln('NFC-brikke skannet ${_to2(tid.day)}.${_to2(tid.month)}.${tid.year} ${_to2(tid.hour)}:${_to2(tid.minute)}:${_to2(tid.second)}')
      ..writeln('UID: $uid')
      ..writeln('Brikketype: $chipType');
    for (final s in sektioner) {
      b.writeln('\n[${s.key}]');
      for (final f in s.value) {
        b.writeln(f.value.isEmpty ? f.key : '${f.key}: ${f.value}');
      }
    }
    return b.toString();
  }
}

// ---------------------------------------------------------------------------
// Hjaelpere
// ---------------------------------------------------------------------------
String hexKolon(List<int> b) =>
    b.map((x) => x.toRadixString(16).padLeft(2, '0')).join(':').toUpperCase();

String hexMellemrum(List<int> b) =>
    b.map((x) => x.toRadixString(16).padLeft(2, '0')).join(' ').toUpperCase();

String hexByte(int x) => '0x${x.toRadixString(16).padLeft(2, '0').toUpperCase()}';

// Producentkode = foerste byte i et 7-byte UID (ISO/IEC 7816-6)
String producent(int kode) {
  const kendte = {
    0x01: 'Motorola',
    0x02: 'STMicroelectronics',
    0x03: 'Hitachi',
    0x04: 'NXP Semiconductors',
    0x05: 'Infineon Technologies',
    0x06: 'Cylink',
    0x07: 'Texas Instruments',
    0x08: 'Fujitsu',
    0x09: 'Matsushita',
    0x0A: 'NEC',
    0x0B: 'Oki Electric',
    0x0C: 'Toshiba',
    0x0D: 'Mitsubishi Electric',
    0x0E: 'Samsung Electronics',
    0x0F: 'Hynix',
    0x10: 'LG Semiconductors',
    0x16: 'EM Microelectronic-Marin',
  };
  return '${kendte[kode] ?? 'Ukjent'} (${hexByte(kode)})';
}

// Chipfamilie ud fra SAK (NFC-A)
String sakTekst(int sak) {
  switch (sak) {
    case 0x00:
      return 'MIFARE Ultralight / NTAG (NFC Forum Type 2)';
    case 0x08:
      return 'MIFARE Classic 1K';
    case 0x09:
      return 'MIFARE Mini';
    case 0x10:
      return 'MIFARE Plus 2K (SL2)';
    case 0x11:
      return 'MIFARE Plus 4K (SL2)';
    case 0x18:
      return 'MIFARE Classic 4K';
    case 0x20:
      return 'ISO 14443-4 (f.eks. DESFire, NTAG 424, betalingskort)';
    case 0x28:
      return 'ISO 14443-4 + MIFARE Classic 1K-emulering';
    case 0x38:
      return 'ISO 14443-4 + MIFARE Classic 4K-emulering';
    case 0x88:
      return 'MIFARE Classic 1K (Infineon)';
    default:
      return 'Ukjent (${hexByte(sak)})';
  }
}

// Fortolkning af GET_VERSION (0x60) fra NTAG / Ultralight EV1
(String, String) ntagVersion(Uint8List v) {
  final produkt = v[2];
  final str = v[6];
  if (produkt == 0x04) {
    const ntag = {
      0x0B: ('NTAG210', '48 bytes'),
      0x0E: ('NTAG212', '128 bytes'),
      0x0F: ('NTAG213', '144 bytes'),
      0x11: ('NTAG215', '504 bytes'),
      0x13: ('NTAG216', '888 bytes'),
    };
    if (v[3] == 0x05) return ('NTAG I2C (storage ${hexByte(str)})', '–');
    final n = ntag[str];
    if (n != null) return n;
    return ('NTAG (ukjent variant, storage ${hexByte(str)})', '–');
  }
  if (produkt == 0x03) {
    if (str == 0x0B) return ('MIFARE Ultralight EV1 (MF0UL11)', '48 bytes');
    if (str == 0x0E) return ('MIFARE Ultralight EV1 (MF0UL21)', '128 bytes');
    return ('MIFARE Ultralight-familien (storage ${hexByte(str)})', '–');
  }
  return ('Ukjent produkt ${hexByte(produkt)}', '–');
}

// DESFire-native GetVersion (90 60 00 00 00) - NTAG 424 DNA / DESFire
String desfireVersion(Uint8List r) {
  final hw = r[1], sub = r[2], major = r[3];
  if (hw == 0x04) {
    if (sub == 0x02 && major == 0x30) return 'NTAG 424 DNA';
    if (sub == 0x08 && major == 0x30) return 'NTAG 424 DNA TagTamper';
    return 'NTAG 4xx-familien (subtype ${hexByte(sub)}, v${hexByte(major)})';
  }
  if (hw == 0x01) {
    const ev = {0x00: 'EV0', 0x01: 'EV1', 0x12: 'EV2', 0x33: 'EV3'};
    return 'MIFARE DESFire ${ev[major] ?? '(v${hexByte(major)})'}';
  }
  return 'NXP ISO 14443-4 chip (HW-type ${hexByte(hw)})';
}

// NDEF-post som laesbar tekst
String ndefTekst(Uint8List type, Uint8List payload) {
  final t = ascii.decode(type, allowInvalid: true);
  try {
    if (t == 'U' && payload.isNotEmpty) {
      const praefiks = [
        '', 'http://www.', 'https://www.', 'http://', 'https://', 'tel:',
        'mailto:', 'ftp://anonymous:anonymous@', 'ftp://ftp.', 'ftps://',
        'sftp://', 'smb://', 'nfs://', 'ftp://', 'dav://', 'news:',
        'telnet://', 'imap:', 'rtsp://', 'urn:', 'pop:', 'sip:', 'sips:',
        'tftp:', 'btspp://', 'btl2cap://', 'btgoep://', 'tcpobex://',
        'irdaobex://', 'file://', 'urn:epc:id:', 'urn:epc:tag:',
        'urn:epc:pat:', 'urn:epc:raw:', 'urn:epc:', 'urn:nfc:',
      ];
      final p = payload[0] < praefiks.length ? praefiks[payload[0]] : '';
      return 'URL: $p${utf8.decode(payload.sublist(1), allowMalformed: true)}';
    }
    if (t == 'T' && payload.isNotEmpty) {
      final sprogLaengde = payload[0] & 0x3F;
      final sprog = ascii.decode(payload.sublist(1, 1 + sprogLaengde), allowInvalid: true);
      final tekst = utf8.decode(payload.sublist(1 + sprogLaengde), allowMalformed: true);
      return 'Tekst ($sprog): $tekst';
    }
  } catch (_) {
    // falder igennem til raa visning
  }
  return 'Type "$t", ${payload.length} bytes';
}

// ---------------------------------------------------------------------------
// Selve analysen
// ---------------------------------------------------------------------------
Future<ChipInfo> analyserChip(NfcTag tag) async {
  final t = NfcTagAndroid.from(tag);
  final id = t?.id ?? Uint8List(0);
  final uid = id.isEmpty ? '' : hexKolon(id);
  final sektioner = <Sektion>[];
  var chipType = 'Ukjent';

  // Identifikation
  final ident = <Felt>[
    Felt('UID', uid.isEmpty ? '–' : uid),
    Felt('UID-lengde', '${id.length} bytes'),
  ];
  if (id.length == 7) {
    ident.add(Felt('Produsent', producent(id[0])));
  } else if (id.length == 4) {
    ident.add(Felt('UID-type', id[0] == 0x08
        ? 'Tilfeldig UID – endres ved hver skanning'
        : 'Fast 4-byte UID (NUID)'));
  }
  sektioner.add(Sektion('Identifikasjon', ident));

  // Teknologier
  if (t != null) {
    sektioner.add(Sektion('Teknologier', [
      Felt('Android', t.techList.map((s) => s.split('.').last).join(', ')),
    ]));
  }

  // NFC-A
  final a = NfcAAndroid.from(tag);
  if (a != null) {
    chipType = sakTekst(a.sak);
    final felter = <Felt>[
      Felt('ATQA', hexMellemrum(a.atqa)),
      Felt('SAK', '${hexByte(a.sak)} – ${sakTekst(a.sak)}'),
    ];
    try {
      felter.add(Felt('Maks. transceive', '${await a.getMaxTransceiveLength()} bytes'));
    } catch (_) {}
    sektioner.add(Sektion('NFC-A (ISO 14443-3A)', felter));

    // GET_VERSION for Type 2-chips (NTAG / Ultralight EV1)
    if (a.sak == 0x00) {
      try {
        final v = await a.transceive(Uint8List.fromList([0x60]));
        if (v.length >= 8) {
          final (navn, hukommelse) = ntagVersion(v);
          chipType = navn;
          sektioner.add(Sektion('Chipmodel (GET_VERSION)', [
            Felt('Model', navn),
            Felt('Brukerminne', hukommelse),
            Felt('Produsent', producent(v[1])),
            Felt('Version', '${v[4]}.${v[5]}'),
            Felt('Rå svar', hexMellemrum(v)),
          ]));
        }
      } catch (_) {
        sektioner.add(Sektion('Chipmodel (GET_VERSION)', [
          Felt('Svar', 'Ikke støttet (f.eks. original Ultralight eller Ultralight C)'),
        ]));
      }
    }
  }

  // MIFARE Ultralight
  final ul = MifareUltralightAndroid.from(tag);
  if (ul != null) {
    sektioner.add(Sektion('MIFARE Ultralight', [Felt('Android-type', ul.type.name)]));
  }

  // MIFARE Classic
  final mc = MifareClassicAndroid.from(tag);
  if (mc != null) {
    sektioner.add(Sektion('MIFARE Classic', [
      Felt('Type', mc.type.name),
      Felt('Størrelse', '${mc.size} bytes'),
      Felt('Sektorer / blokker', '${mc.sectorCount} / ${mc.blockCount}'),
    ]));
  }

  // ISO-DEP (ISO 14443-4)
  final iso = IsoDepAndroid.from(tag);
  if (iso != null) {
    final felter = <Felt>[
      Felt('Historical bytes',
          iso.historicalBytes == null ? '–' : hexMellemrum(iso.historicalBytes!)),
      Felt('Hi-layer response',
          iso.hiLayerResponse == null ? '–' : hexMellemrum(iso.hiLayerResponse!)),
      Felt('Extended APDU', iso.isExtendedLengthApduSupported ? 'ja' : 'nei'),
    ];
    // Kun NXP-chips med 7-byte UID spoerges om version (ikke betalingskort)
    if (id.length == 7 && id[0] == 0x04) {
      try {
        final r = await iso.transceive(Uint8List.fromList([0x90, 0x60, 0x00, 0x00, 0x00]));
        if (r.length >= 9 && r[r.length - 2] == 0x91 && r[r.length - 1] == 0xAF) {
          final navn = desfireVersion(r);
          chipType = navn;
          felter.add(Felt('Model (GetVersion)', navn));
          felter.add(Felt('Rå svar', hexMellemrum(r)));
        }
      } catch (_) {}
    }
    sektioner.add(Sektion('ISO-DEP (ISO 14443-4)', felter));
  }

  // NFC-V (ISO 15693)
  final v = NfcVAndroid.from(tag);
  if (v != null) {
    chipType = 'ISO 15693 (NFC-V / vicinity)';
    sektioner.add(Sektion('NFC-V (ISO 15693)', [
      Felt('DSF ID', hexByte(v.dsfId)),
      Felt('Response flags', hexByte(v.responseFlags)),
    ]));
  }

  // NDEF
  final n = NdefAndroid.from(tag);
  if (n != null) {
    final felter = <Felt>[
      Felt('NDEF-type', n.type),
      Felt('Maks. størrelse', '${n.maxSize} bytes'),
      Felt('Skrivbar', n.isWritable ? 'ja' : 'nei'),
      Felt('Kan låses permanent', n.canMakeReadOnly ? 'ja' : 'nei'),
    ];
    final msg = n.cachedNdefMessage;
    if (msg == null || msg.records.isEmpty) {
      felter.add(Felt('Innhold', 'tomt (ingen NDEF-data)'));
    } else {
      for (var i = 0; i < msg.records.length; i++) {
        final r = msg.records[i];
        felter.add(Felt('Post ${i + 1}', ndefTekst(r.type, r.payload)));
      }
    }
    sektioner.add(Sektion('NDEF', felter));
  } else if (t != null && t.techList.any((s) => s.endsWith('NdefFormatable'))) {
    sektioner.add(Sektion('NDEF', [Felt('Status', 'Ikke formatert – kan formateres til NDEF')]));
  }

  return ChipInfo(uid: uid, chipType: chipType, sektioner: sektioner);
}


// ---------------------------------------------------------------------------
// Erstat NDEF-afsnittet i en analyse med det, der faktisk staar paa chippen nu
// (bruges efter skrivning, hvor chippen er kontrollaest med getNdefMessage).
// ---------------------------------------------------------------------------
ChipInfo medNdef(ChipInfo info, NdefAndroid? n, NdefMessage? msg, {String? note}) {
  final felter = <Felt>[
    if (n != null) Felt('NDEF-type', n.type),
    if (n != null) Felt('Maks. størrelse', '${n.maxSize} bytes'),
    if (n != null) Felt('Skrivbar', n.isWritable ? 'ja' : 'nei'),
    if (n != null) Felt('Kan låses permanent', n.canMakeReadOnly ? 'ja' : 'nei'),
  ];
  if (msg == null || msg.records.isEmpty) {
    felter.add(Felt('Innhold', 'tomt (ingen NDEF-data)'));
  } else {
    felter.add(Felt('Størrelse', '${msg.byteLength} bytes'));
    for (var i = 0; i < msg.records.length; i++) {
      final r = msg.records[i];
      felter.add(Felt('Post ${i + 1}', ndefTekst(r.type, r.payload)));
    }
  }
  if (note != null) felter.add(Felt('Merk', note));
  final sektioner = [
    for (final s in info.sektioner)
      if (s.key != 'NDEF') s,
    Sektion('NDEF', felter),
  ];
  return ChipInfo(uid: info.uid, chipType: info.chipType, sektioner: sektioner);
}

String _to2(int n) => n.toString().padLeft(2, '0');
