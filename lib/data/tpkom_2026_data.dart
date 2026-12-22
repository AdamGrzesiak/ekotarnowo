import '../models/schedule_dataset.dart';
import '../models/waste_models.dart';

/// Official verified 2026 TP-KOM schedule dataset for Gmina Tarnowo Podgórne.
class TpKom2026Data {
  static const String bundledVersion = '2026.1';
  static const String officialSourceUrl =
      'https://www.tp-kom.pl/wp-content/uploads/2026/01/NIERUCHOMOSCI-ZAMIESZKALE-Harmonogram-odpady-niesegregowane-segregowane-i-wielkogabarytowe-2026r_-_0-1.html';
  static const String hotlinePhone = '61-8146-430';
  static const String hotlineExtensions = 'wew. 434, 441';
  static const String websiteUrl = 'https://www.tp-kom.pl';

  static final ScheduleDataset bundledDataset = ScheduleDataset(
    schemaVersion: 1,
    version: bundledVersion,
    year: 2026,
    updatedAt: '2026-01-01T00:00:00Z',
    sourceUrl: officialSourceUrl,
    hotlinePhone: hotlinePhone,
    hotlineExtensions: hotlineExtensions,
    websiteUrl: websiteUrl,
    t1Mixed: t1Mixed,
    t2Segregated: t2Segregated,
    t2Bio: t2Bio,
    t2Trees: t2Trees,
    t3Bulky: t3Bulky,
    tpGroupA: tpGroupA,
    tpGroupB: tpGroupB,
    tpGroupC: tpGroupC,
    locations: locations,
  );

  static const List<String> monthsPl = [
    'Styczeń',
    'Luty',
    'Marzec',
    'Kwiecień',
    'Maj',
    'Czerwiec',
    'Lipiec',
    'Sierpień',
    'Wrzesień',
    'Październik',
    'Listopad',
    'Grudzień',
  ];

  static const List<String> monthsGenitive = [
    'stycznia',
    'lutego',
    'marca',
    'kwietnia',
    'maja',
    'czerwca',
    'lipca',
    'sierpnia',
    'września',
    'października',
    'listopada',
    'grudnia',
  ];

  static const List<String> monthsShort = [
    'Sty',
    'Lut',
    'Mar',
    'Kwi',
    'Maj',
    'Cze',
    'Lip',
    'Sie',
    'Wrz',
    'Paź',
    'Lis',
    'Gru',
  ];

  static const List<String> weekdaysPl = [
    'Poniedziałek',
    'Wtorek',
    'Środa',
    'Czwartek',
    'Piątek',
    'Sobota',
    'Niedziela',
  ];

  static const List<String> weekdaysShort = [
    'Pon',
    'Wt',
    'Śr',
    'Czw',
    'Pt',
    'Sob',
    'Nie',
  ];

  // Table 1: Odpady komunalne niesegregowane (11 zones)
  static const Map<String, List<List<int>>> t1Mixed = {
    'T1_1': [[5,19],[2,16],[2,16,30],[13,27],[11,25],[8,22],[6,20],[3,17,31],[14,28],[12,26],[9,23],[7,21]],
    'T1_2': [[7,20],[3,17],[3,17,31],[14,28],[12,26],[9,23],[7,21],[4,18],[1,15,29],[13,27],[10,24],[8,21]],
    'T1_3': [[7,21],[4,18],[4,18],[1,15,29],[13,27],[10,24],[8,22],[5,19],[2,16,30],[14,28],[12,25],[9,22]],
    'T1_4': [[8,22],[5,19],[5,19],[2,16,30],[14,28],[11,25],[9,23],[6,20],[3,17],[1,15,29],[12,26],[10,22]],
    'T1_5': [[9,23],[6,20],[6,20],[3,17,30],[15,29],[12,26],[10,24],[7,21],[4,18],[2,16,30],[13,27],[11,23]],
    'T1_6': [[12,26],[9,23],[9,23],[7,20],[4,18],[1,15,29],[13,27],[10,24],[7,21],[5,19],[2,16,30],[14,28]],
    'T1_7': [[13,27],[10,24],[10,24],[7,21],[5,19],[2,16,30],[14,28],[11,25],[8,22],[6,20],[3,17],[1,15,29]],
    'T1_8': [[14,28],[11,25],[11,25],[8,22],[6,20],[3,17],[1,15,29],[12,26],[9,23],[7,21],[4,18],[2,16,29]],
    'T1_9': [[2,15,29],[12,26],[12,26],[9,23],[7,21],[3,18],[2,16,30],[13,27],[10,24],[8,22],[5,19],[3,17,30]],
    'T1_10': [[2,16,30],[13,27],[13,27],[10,24],[8,22],[5,19],[3,17,31],[14,28],[11,25],[9,23],[6,20],[4,18,31]],
    'T1_11': [[2,9,16,23,30],[6,13,20,27],[6,13,20,27],[3,10,17,24,30],[8,15,22,29],[5,12,19,26],[3,10,17,24,31],[7,14,21,28],[4,11,18,25],[2,9,16,23,30],[6,13,20,27],[4,11,18,23,31]],
  };

  // Table 2: Odpady segregowane (10 zones)
  static const Map<String, List<List<int>>> t2Segregated = {
    'T2_1': [[5,12,26],[9,23],[9,23],[7,20],[4,18],[1,15,29],[13,27],[10,24],[7,21],[5,19],[2,16,30],[14,28]],
    'T2_2': [[7,13,27],[10,24],[10,24],[7,21],[5,19],[2,16,30],[14,28],[11,25],[8,22],[6,20],[3,17],[1,15,29]],
    'T2_3': [[7,14,28],[11,25],[11,25],[8,22],[6,20],[2,17],[1,15,29],[12,26],[9,23],[7,21],[4,18],[2,16,30]],
    'T2_4': [[8,15,29],[12,26],[12,26],[9,23],[7,21],[3,18],[2,16,30],[13,27],[10,24],[8,22],[5,19],[3,17,30]],
    'T2_5': [[9,16,30],[13,27],[13,27],[10,24],[8,22],[5,19],[3,17,31],[14,28],[11,25],[9,23],[6,20],[4,18,31]],
    'T2_6': [[5,19],[2,16],[2,16,30],[13,27],[11,25],[8,22],[6,20],[3,17,31],[14,28],[12,26],[9,23],[7,21]],
    'T2_7': [[7,20],[3,17],[3,17,31],[14,27],[12,26],[9,23],[7,21],[4,18],[1,15,29],[13,27],[10,24],[8,22]],
    'T2_8': [[7,21],[4,18],[4,18],[1,15,28],[13,27],[10,24],[8,22],[5,19],[2,16,30],[14,28],[12,25],[9,23]],
    'T2_9': [[8,22],[5,19],[5,19],[2,16,29],[14,28],[11,25],[9,23],[6,20],[3,17],[1,15,29],[12,26],[10,28]],
    'T2_10': [[9,23],[6,20],[6,20],[3,17,30],[15,29],[12,26],[10,24],[7,21],[4,18],[2,16,30],[13,27],[11,29]],
  };

  // Yellow-highlighted BIO dates from Table 2
  static const Map<String, List<List<int>>> t2Bio = {
    'T2_1': [[12],[23],[9,23],[7,20],[4,18],[1,15,29],[13,27],[10,24],[7,21],[5,19],[2,16,30],[14]],
    'T2_2': [[13],[24],[10,24],[7,21],[5,19],[2,16,30],[14,28],[11,25],[8,22],[6,20],[3,17],[1]],
    'T2_3': [[14],[25],[11,25],[8,22],[6,20],[2,17],[1,15,29],[12,26],[9,23],[7,21],[4,18],[2]],
    'T2_4': [[15],[26],[12,26],[9,23],[7,21],[3,18],[2,16,30],[13,27],[10,24],[8,22],[5,19],[3]],
    'T2_5': [[16],[27],[13,27],[10,24],[8,22],[5,19],[3,17,31],[14,28],[11,25],[9,23],[6,20],[4]],
    'T2_6': [[19],[16],[2,16,30],[13,27],[11,25],[8,22],[6,20],[3,17,31],[14,28],[12,26],[9,23],[7]],
    'T2_7': [[20],[17],[3,17,31],[14,27],[12,26],[9,23],[7,21],[4,18],[1,15,29],[13,27],[10,24],[8]],
    'T2_8': [[21],[18],[4,18],[1,15,28],[13,27],[10,24],[8,22],[5,19],[2,16,30],[14,28],[12,25],[9]],
    'T2_9': [[22],[19],[5,19],[2,16,29],[14,28],[11,25],[9,23],[6,20],[3,17],[1,15,29],[12,26],[10]],
    'T2_10': [[23],[20],[6,20],[3,17,30],[15,29],[12,26],[10,24],[7,21],[4,18],[2,16,30],[13,27],[11]],
  };

  // Blue-highlighted Christmas tree dates from Table 2
  static const Map<String, List<List<int>>> t2Trees = {
    'T2_1': [[26],[],[],[],[],[],[],[],[],[],[],[]],
    'T2_2': [[27],[],[],[],[],[],[],[],[],[],[],[]],
    'T2_3': [[28],[],[],[],[],[],[],[],[],[],[],[]],
    'T2_4': [[29],[],[],[],[],[],[],[],[],[],[],[]],
    'T2_5': [[30],[],[],[],[],[],[],[],[],[],[],[]],
    'T2_6': [[],[2],[],[],[],[],[],[],[],[],[],[]],
    'T2_7': [[],[3],[],[],[],[],[],[],[],[],[],[]],
    'T2_8': [[],[4],[],[],[],[],[],[],[],[],[],[]],
    'T2_9': [[],[5],[],[],[],[],[],[],[],[],[],[]],
    'T2_10': [[],[6],[],[],[],[],[],[],[],[],[],[]],
  };

  // Table 3: Odpady wielkogabarytowe oraz RTV/AGD
  static const Map<String, List<String>> t3Bulky = {
    'T3_1': ['2026-03-23', '2026-10-05'],
    'T3_2': ['2026-03-30', '2026-10-14'],
    'T3_3': ['2026-03-09', '2026-10-12'],
    'T3_4': ['2026-03-04', '2026-10-07'],
    'T3_5': ['2026-03-11', '2026-11-02'],
    'T3_6': ['2026-03-18', '2026-10-28'],
    'T3_7': ['2026-03-02', '2026-10-26'],
    'T3_8': ['2026-03-25', '2026-10-19'],
    'T3_9': ['2026-03-16', '2026-10-21'],
    'T3_10': ['2026-04-07', '2026-11-16'],
  };

  // 107 streets of Tarnowo Podgórne grouped accurately by T1 + T2 combinations
  static const List<String> tpGroupA = [
    'Agrestowa','Aksamitkowa','Aroniowa','Astrowa','Bolzańska','Bratkowa','Cicha','Czereśniowa','Daleka','Działkowa',
    'Faceliowa','Florencka','Gerberowa','Jabłoniowa','Jęczmienna','Kalinowa','Karolewska','Kolorowa','Kręta','Krótka',
    'Ks. Cz. Niklewicza','ks. Z. Sasa','Licealna','Łąkowa','Łanowa','Marianowska','Mediolańska','Mieczykowa','Modrakowa',
    'Narcyza Derdy','Narcyzowa','Nowa','Okrężna','Ostatnia','Ostróżkowa','Piaskowa','Poznańska – parzyste','Przecznica',
    'Przedszkolna','Rokietnicka','Rolna','Rzymska','Sadowa','Sasankowa','Sezamkowa','Siewna','Skrzypowa','Spółdzielcza',
    'Sportowa','Stanisława Dorczyka','Szkolna','Turyńska','Tymotkowa','Uprawna','Wąska','Wenecka','Wesoła','Wierzbowa',
    'Wiśniowy Sad','Wł. Jeszke','Wrzosowa','Zachodnia','Zaściankowa','Zbożowa','Zielona','Żurawinowa','27 Grudnia',
  ];

  static const List<String> tpGroupB = [
    '23 Października','Bardzka','Bławatkowa','Chabrowa','Fiołkowa','Irysowa','Jasna','Jesienna','Konwaliowa','Krokusowa',
    'Liliowa','Magnoliowa','Makowa','Malwowa','Nasturcjowa','Pl. Margaretek','Przebiśniegowa','Solankowa',
    'Słonecznikowa','Tulipanowa','Żonkilowa',
  ];

  static const List<String> tpGroupC = [
    'Chlebowa','Dobrej Inwestycji','Fabryczna','Krucza','Ks. J. Bryzy','Kwiatowa','Nad Strumykiem','Ogrodowa','Owocowa',
    'Pocztowa','Poznańska – nieparzyste','Promienista','Puszczyka','Różana','Słoneczna','Sowia','St. Zbierskiego',
    'Szumin','Zb. Romaszewskiego',
  ];

  static const List<WasteLocation> locations = [
    WasteLocation(
      id: 'tp-a',
      name: 'Tarnowo Podgórne (strefa A – ul. Ostatnia, Poznańska parzyste i in.)',
      shortName: 'Tarnowo Podgórne (A)',
      group: 'Tarnowo Podgórne',
      t1Key: 'T1_7',
      t2Key: 'T2_6',
      t3Keys: ['T3_2', 'T3_3'],
      t3Labels: ['płn. od ul. Poznańskiej', 'płd. od ul. Poznańskiej'],
      note: 'Gabaryty zależą od strony ul. Poznańskiej: północna (30 III, 14 X), południowa (9 III, 12 X).',
    ),
    WasteLocation(
      id: 'tp-b',
      name: 'Tarnowo Podgórne (strefa B – ul. 23 Października, Makowa, Malwowa i in.)',
      shortName: 'Tarnowo Podgórne (B)',
      group: 'Tarnowo Podgórne',
      t1Key: 'T1_7',
      t2Key: 'T2_7',
      t3Keys: ['T3_2', 'T3_3'],
      t3Labels: ['płn. od ul. Poznańskiej', 'płd. od ul. Poznańskiej'],
      note: 'Te 21 ulic ma zmieszane w grupie I, a segregowane/BIO w grupie II – daty są już połączone.',
    ),
    WasteLocation(
      id: 'tp-c',
      name: 'Tarnowo Podgórne (strefa C – ul. Różana, Poznańska nieparzyste i in.)',
      shortName: 'Tarnowo Podgórne (C)',
      group: 'Tarnowo Podgórne',
      t1Key: 'T1_8',
      t2Key: 'T2_7',
      t3Keys: ['T3_2', 'T3_3'],
      t3Labels: ['płn. od ul. Poznańskiej', 'płd. od ul. Poznańskiej'],
      note: 'Gabaryty zależą od strony ul. Poznańskiej: północna (30 III, 14 X), południowa (9 III, 12 X).',
    ),
    WasteLocation(
      id: 'baranowo',
      name: 'Baranowo (pozostałe ulice)',
      shortName: 'Baranowo',
      group: 'Baranowo',
      t1Key: 'T1_1',
      t2Key: 'T2_2',
      t3Keys: ['T3_8'],
    ),
    WasteLocation(
      id: 'baranowo-biale',
      name: 'Baranowo – Os. Białe, Platynowa, Wierzbowa, Szamotulska (85–61, 44–32)',
      shortName: 'Baranowo · Os. Białe',
      group: 'Baranowo',
      t1Key: 'T1_1',
      t2Key: 'T2_1',
      t3Keys: ['T3_8'],
      keywords: 'Os. Biale Platynowa Wierzbowa Szamotulska',
    ),
    WasteLocation(
      id: 'baranowo-rubinowe',
      name: 'Baranowo – Os. Rubinowe',
      shortName: 'Baranowo · Os. Rubinowe',
      group: 'Baranowo',
      t1Key: 'T1_1',
      t2Key: 'T2_3',
      t3Keys: ['T3_8'],
      keywords: 'Os. Rubinowe',
    ),
    WasteLocation(
      id: 'baranowo-budowlanych',
      name: 'Baranowo – ul. Budowlanych i Graniczna',
      shortName: 'Baranowo · Budowlanych',
      group: 'Baranowo',
      t1Key: 'T1_2',
      t2Key: 'T2_2',
      t3Keys: ['T3_8'],
      keywords: 'Budowlanych Graniczna',
    ),
    WasteLocation(
      id: 'przezmierowo-wsch',
      name: 'Przeźmierowo – część wschodnia',
      shortName: 'Przeźmierowo (wsch.)',
      group: 'Przeźmierowo',
      t1Key: 'T1_2',
      t2Key: 'T2_3',
      t3Keys: ['T3_9'],
    ),
    WasteLocation(
      id: 'przezmierowo-zach',
      name: 'Przeźmierowo – część zachodnia (bez Os. Ptasiego)',
      shortName: 'Przeźmierowo (zach.)',
      group: 'Przeźmierowo',
      t1Key: 'T1_4',
      t2Key: 'T2_4',
      t3Keys: ['T3_10'],
    ),
    WasteLocation(
      id: 'przezmierowo-ptasie',
      name: 'Przeźmierowo – Os. Ptasie',
      shortName: 'Przeźmierowo · Os. Ptasie',
      group: 'Przeźmierowo',
      t1Key: 'T1_4',
      t2Key: 'T2_5',
      t3Keys: ['T3_10'],
      keywords: 'Os. Ptasie',
    ),
    WasteLocation(id: 'batorowo', name: 'Batorowo', shortName: 'Batorowo', group: 'Miejscowości', t1Key: 'T1_5', t2Key: 'T2_5', t3Keys: ['T3_1']),
    WasteLocation(id: 'ceradz', name: 'Ceradz Kościelny', shortName: 'Ceradz Kościelny', group: 'Miejscowości', t1Key: 'T1_9', t2Key: 'T2_10', t3Keys: ['T3_6']),
    WasteLocation(id: 'chyby', name: 'Chyby', shortName: 'Chyby', group: 'Miejscowości', t1Key: 'T1_1', t2Key: 'T2_1', t3Keys: ['T3_7']),
    WasteLocation(id: 'gora', name: 'Góra', shortName: 'Góra', group: 'Miejscowości', t1Key: 'T1_3', t2Key: 'T2_8', t3Keys: ['T3_3']),
    WasteLocation(id: 'jankowice', name: 'Jankowice (bez ul. Zamorskiej)', shortName: 'Jankowice', group: 'Miejscowości', t1Key: 'T1_5', t2Key: 'T2_5', t3Keys: ['T3_6']),
    WasteLocation(
      id: 'jankowice-zamorska',
      name: 'Jankowice – ul. Zamorska',
      shortName: 'Jankowice · Zamorska',
      group: 'Miejscowości',
      t1Key: 'T1_10',
      t2Key: 'T2_9',
      t3Keys: ['T3_6'],
      keywords: 'Zamorska',
      note: 'Ul. Zamorska w Jankowicach ma odbiór wspólnie z Lusówkiem.',
    ),
    WasteLocation(id: 'kokoszczyn', name: 'Kokoszczyn', shortName: 'Kokoszczyn', group: 'Miejscowości', t1Key: 'T1_3', t2Key: 'T2_8', t3Keys: ['T3_3']),
    WasteLocation(id: 'lusowo', name: 'Lusowo', shortName: 'Lusowo', group: 'Miejscowości', t1Key: 'T1_9', t2Key: 'T2_8', t3Keys: ['T3_4']),
    WasteLocation(id: 'lusowko', name: 'Lusówko', shortName: 'Lusówko', group: 'Miejscowości', t1Key: 'T1_10', t2Key: 'T2_9', t3Keys: ['T3_5']),
    WasteLocation(id: 'rumianek', name: 'Rumianek', shortName: 'Rumianek', group: 'Miejscowości', t1Key: 'T1_5', t2Key: 'T2_5', t3Keys: ['T3_6']),
    WasteLocation(id: 'sady', name: 'Sady', shortName: 'Sady', group: 'Miejscowości', t1Key: 'T1_6', t2Key: 'T2_7', t3Keys: ['T3_1']),
    WasteLocation(id: 'sieroslaw', name: 'Sierosław', shortName: 'Sierosław', group: 'Miejscowości', t1Key: 'T1_9', t2Key: 'T2_10', t3Keys: ['T3_6']),
    WasteLocation(id: 'swadzim', name: 'Swadzim', shortName: 'Swadzim', group: 'Miejscowości', t1Key: 'T1_6', t2Key: 'T2_5', t3Keys: ['T3_1']),
    WasteLocation(id: 'wysogotowo', name: 'Wysogotowo', shortName: 'Wysogotowo', group: 'Miejscowości', t1Key: 'T1_4', t2Key: 'T2_2', t3Keys: ['T3_4']),
    WasteLocation(
      id: 'wspolnoty',
      name: 'Zabudowa wielorodzinna – Wspólnoty Mieszkaniowe (pojemniki 1100L)',
      shortName: 'Wspólnoty (1100L)',
      group: 'Zabudowa wielorodzinna',
      t1Key: 'T1_11',
      t2Key: null,
      t3Keys: [],
      note: 'Cotygodniowy odbiór odpadów niesegregowanych (pojemniki 1100L). Segregowane wg strefy miejscowości.',
    ),
  ];

  static const List<String> popularLocationIds = [
    'tp-a',
    'baranowo',
    'przezmierowo-wsch',
    'przezmierowo-zach',
    'lusowo',
    'lusowko',
    'chyby',
    'wysogotowo',
    'sady',
  ];

  static WasteLocation findById(String? id) {
    return locations.firstWhere(
      (l) => l.id == id,
      orElse: () => locations.first,
    );
  }

  static String normalizePolish(String input) {
    const map = {
      'ą': 'a',
      'ć': 'c',
      'ę': 'e',
      'ł': 'l',
      'ń': 'n',
      'ó': 'o',
      'ś': 's',
      'ź': 'z',
      'ż': 'z',
    };
    final lower = input.toLowerCase();
    final sb = StringBuffer();
    for (int i = 0; i < lower.length; i++) {
      final ch = lower[i];
      sb.write(map[ch] ?? ch);
    }
    return sb.toString();
  }

  static final List<LocationSearchEntry> searchIndex = _buildSearchIndex();

  static List<LocationSearchEntry> _buildSearchIndex() {
    final entries = <LocationSearchEntry>[];
    for (final loc in locations) {
      entries.add(
        LocationSearchEntry(
          isStreet: false,
          locationId: loc.id,
          title: loc.name,
          subtitle: loc.group,
          searchKey: normalizePolish('${loc.name} ${loc.shortName} ${loc.keywords}'),
        ),
      );
    }
    void addStreets(List<String> streets, String locId, String zoneDesc) {
      for (final st in streets) {
        entries.add(
          LocationSearchEntry(
            isStreet: true,
            locationId: locId,
            streetName: st,
            title: 'Tarnowo Podgórne – ul. $st',
            subtitle: zoneDesc,
            searchKey: normalizePolish('Tarnowo Podgorne ul. $st'),
          ),
        );
      }
    }

    addStreets(tpGroupA, 'tp-a', 'Ulica w Tarnowie Podgórnym · strefa A');
    addStreets(tpGroupB, 'tp-b', 'Ulica w Tarnowie Podgórnym · strefa B (połączone grupy)');
    addStreets(tpGroupC, 'tp-c', 'Ulica w Tarnowie Podgórnym · strefa C');
    return entries;
  }

  static List<LocationSearchEntry> search(String query) {
    final q = normalizePolish(query.trim());
    if (q.isEmpty) {
      return searchIndex.where((e) => !e.isStreet).toList();
    }
    final terms = q.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
    final matches = searchIndex
        .where((e) => terms.every((t) => e.searchKey.contains(t)))
        .toList();
    matches.sort((a, b) {
      final aBase = normalizePolish(a.streetName ?? a.title);
      final bBase = normalizePolish(b.streetName ?? b.title);
      final aStarts = aBase.startsWith(q) ? 0 : 1;
      final bStarts = bBase.startsWith(q) ? 0 : 1;
      if (aStarts != bStarts) return aStarts.compareTo(bStarts);
      if (a.isStreet != b.isStreet) return a.isStreet ? 1 : -1;
      return a.title.compareTo(b.title);
    });
    return matches.take(30).toList();
  }

  /// Build sorted list of all 2026 collection days for a given [WasteLocation].
  static List<CollectionDay> buildSchedule(WasteLocation loc) {
    final map = <String, List<CollectionItem>>{};

    void add(DateTime dt, WasteFraction fraction, [String note = '']) {
      final key =
          '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
      final list = map.putIfAbsent(key, () => []);
      if (!list.any((i) => i.fraction == fraction && i.note == note)) {
        list.add(CollectionItem(fraction: fraction, note: note));
      }
    }

    final mixedMonths = t1Mixed[loc.t1Key];
    if (mixedMonths != null) {
      for (int m = 0; m < 12; m++) {
        for (final day in mixedMonths[m]) {
          add(DateTime(2026, m + 1, day), WasteFraction.mixed);
        }
      }
    }

    if (loc.t2Key != null) {
      final segMonths = t2Segregated[loc.t2Key!];
      final bioMonths = t2Bio[loc.t2Key!];
      final treeMonths = t2Trees[loc.t2Key!];
      if (segMonths != null) {
        for (int m = 0; m < 12; m++) {
          for (final day in segMonths[m]) {
            add(DateTime(2026, m + 1, day), WasteFraction.segregated);
          }
        }
      }
      if (bioMonths != null) {
        for (int m = 0; m < 12; m++) {
          for (final day in bioMonths[m]) {
            add(DateTime(2026, m + 1, day), WasteFraction.bio);
          }
        }
      }
      if (treeMonths != null) {
        for (int m = 0; m < 12; m++) {
          for (final day in treeMonths[m]) {
            add(DateTime(2026, m + 1, day), WasteFraction.trees);
          }
        }
      }
    }

    for (int i = 0; i < loc.t3Keys.length; i++) {
      final dates = t3Bulky[loc.t3Keys[i]] ?? const [];
      final label = i < loc.t3Labels.length ? loc.t3Labels[i] : '';
      for (final iso in dates) {
        final parts = iso.split('-').map(int.parse).toList();
        add(DateTime(parts[0], parts[1], parts[2]), WasteFraction.bulky, label);
      }
    }

    final result = map.entries.map((entry) {
      final parts = entry.key.split('-').map(int.parse).toList();
      return CollectionDay(
        date: DateTime(parts[0], parts[1], parts[2]),
        items: entry.value,
      );
    }).toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    return result;
  }

  static String formatPolishDate(DateTime dt, {bool withWeekday = true, bool withYear = true}) {
    final dayMonth = '${dt.day} ${monthsGenitive[dt.month - 1]}';
    final base = withYear ? '$dayMonth ${dt.year}' : dayMonth;
    if (!withWeekday) return base;
    return '${weekdaysPl[dt.weekday - 1]}, $base';
  }

  static String formatShortDate(DateTime dt) {
    return '${weekdaysShort[dt.weekday - 1]}, ${dt.day} ${monthsShort[dt.month - 1]}';
  }

  static String formatRelativeDays(int diff) {
    if (diff == 0) return 'Dzisiaj';
    if (diff == 1) return 'Jutro';
    if (diff == -1) return 'Wczoraj';
    if (diff > 1) return 'za $diff dni';
    return '${diff.abs()} dni temu';
  }

  static int dayDifference(DateTime from, DateTime to) {
    final a = DateTime(from.year, from.month, from.day);
    final b = DateTime(to.year, to.month, to.day);
    return b.difference(a).inDays;
  }
}
