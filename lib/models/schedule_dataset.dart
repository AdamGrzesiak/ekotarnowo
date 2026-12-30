import 'dart:convert';
import '../data/tpkom_2026_data.dart';
import 'waste_models.dart';

class ScheduleAnnouncement {
  const ScheduleAnnouncement({
    required this.id,
    required this.title,
    required this.body,
    this.severity = 'info',
    this.expiresAt,
    this.targetLocationIds = const [],
  });

  final String id;
  final String title;
  final String body;
  final String severity; // 'info' | 'warning' | 'urgent'
  final String? expiresAt; // YYYY-MM-DD
  final List<String> targetLocationIds; // empty = all locations

  bool isActiveOn(DateTime refDate) {
    if (expiresAt == null || expiresAt!.isEmpty) return true;
    final parsed = DateTime.tryParse(expiresAt!);
    if (parsed == null) return true;
    final today = DateTime(refDate.year, refDate.month, refDate.day);
    final exp = DateTime(parsed.year, parsed.month, parsed.day);
    return !today.isAfter(exp);
  }

  bool appliesToLocation(String locationId) {
    if (targetLocationIds.isEmpty) return true;
    return targetLocationIds.contains(locationId);
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'body': body,
        'severity': severity,
        if (expiresAt != null) 'expiresAt': expiresAt,
        if (targetLocationIds.isNotEmpty) 'targetLocationIds': targetLocationIds,
      };

  factory ScheduleAnnouncement.fromJson(Map<String, dynamic> json) {
    final rawTargets = json['targetLocationIds'];
    final targets = rawTargets is List
        ? rawTargets
            .map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toList()
        : const <String>[];
    return ScheduleAnnouncement(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      body: json['body']?.toString() ?? '',
      severity: json['severity']?.toString() ?? 'info',
      expiresAt: json['expiresAt']?.toString(),
      targetLocationIds: targets,
    );
  }
}

/// Complete, versioned waste schedule dataset that can be bundled offline
/// or updated over-the-air (OTA) from a hosted `schedule.json` file.
class ScheduleDataset {
  ScheduleDataset({
    required this.schemaVersion,
    required this.version,
    required this.year,
    required this.updatedAt,
    required this.sourceUrl,
    required this.hotlinePhone,
    required this.hotlineExtensions,
    required this.websiteUrl,
    required this.t1Mixed,
    required this.t2Segregated,
    required this.t2Bio,
    required this.t2Trees,
    required this.t3Bulky,
    required this.tpGroupA,
    required this.tpGroupB,
    required this.tpGroupC,
    required this.locations,
    this.announcements = const [],
  });

  final int schemaVersion;
  final String version;
  final int year;
  final String updatedAt;
  final String sourceUrl;
  final String hotlinePhone;
  final String hotlineExtensions;
  final String websiteUrl;

  final Map<String, List<List<int>>> t1Mixed;
  final Map<String, List<List<int>>> t2Segregated;
  final Map<String, List<List<int>>> t2Bio;
  final Map<String, List<List<int>>> t2Trees;
  final Map<String, List<String>> t3Bulky;

  final List<String> tpGroupA;
  final List<String> tpGroupB;
  final List<String> tpGroupC;
  final List<WasteLocation> locations;
  final List<ScheduleAnnouncement> announcements;

  late final List<LocationSearchEntry> searchIndex = _buildSearchIndex();

  List<ScheduleAnnouncement> activeAnnouncements(
    DateTime now, {
    String? locationId,
  }) =>
      announcements
          .where(
            (a) =>
                a.isActiveOn(now) &&
                (locationId == null || a.appliesToLocation(locationId)),
          )
          .toList();

  WasteLocation findById(String? id) {
    return locations.firstWhere(
      (l) => l.id == id,
      orElse: () => locations.first,
    );
  }

  List<LocationSearchEntry> _buildSearchIndex() {
    final entries = <LocationSearchEntry>[];
    for (final loc in locations) {
      entries.add(
        LocationSearchEntry(
          isStreet: false,
          locationId: loc.id,
          title: loc.name,
          subtitle: loc.group,
          searchKey: TpKom2026Data.normalizePolish(
            '${loc.name} ${loc.shortName} ${loc.keywords}',
          ),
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
            searchKey: TpKom2026Data.normalizePolish('Tarnowo Podgorne ul. $st'),
          ),
        );
      }
    }

    addStreets(tpGroupA, 'tp-a', 'Ulica w Tarnowie Podgórnym · strefa A');
    addStreets(
      tpGroupB,
      'tp-b',
      'Ulica w Tarnowie Podgórnym · strefa B (połączone grupy)',
    );
    addStreets(tpGroupC, 'tp-c', 'Ulica w Tarnowie Podgórnym · strefa C');
    return entries;
  }

  List<LocationSearchEntry> search(String query) {
    final q = TpKom2026Data.normalizePolish(query.trim());
    if (q.isEmpty) {
      return searchIndex.where((e) => !e.isStreet).toList();
    }
    final terms = q.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
    final matches = searchIndex
        .where((e) => terms.every((t) => e.searchKey.contains(t)))
        .toList();
    matches.sort((a, b) {
      final aBase = TpKom2026Data.normalizePolish(a.streetName ?? a.title);
      final bBase = TpKom2026Data.normalizePolish(b.streetName ?? b.title);
      final aStarts = aBase.startsWith(q) ? 0 : 1;
      final bStarts = bBase.startsWith(q) ? 0 : 1;
      if (aStarts != bStarts) return aStarts.compareTo(bStarts);
      if (a.isStreet != b.isStreet) return a.isStreet ? 1 : -1;
      return a.title.compareTo(b.title);
    });
    return matches.take(30).toList();
  }

  List<CollectionDay> buildSchedule(WasteLocation loc) {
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
      for (int m = 0; m < mixedMonths.length && m < 12; m++) {
        for (final day in mixedMonths[m]) {
          add(DateTime(year, m + 1, day), WasteFraction.mixed);
        }
      }
    }

    if (loc.t2Key != null) {
      final segMonths = t2Segregated[loc.t2Key!];
      final bioMonths = t2Bio[loc.t2Key!];
      final treeMonths = t2Trees[loc.t2Key!];
      if (segMonths != null) {
        for (int m = 0; m < segMonths.length && m < 12; m++) {
          for (final day in segMonths[m]) {
            add(DateTime(year, m + 1, day), WasteFraction.segregated);
          }
        }
      }
      if (bioMonths != null) {
        for (int m = 0; m < bioMonths.length && m < 12; m++) {
          for (final day in bioMonths[m]) {
            add(DateTime(year, m + 1, day), WasteFraction.bio);
          }
        }
      }
      if (treeMonths != null) {
        for (int m = 0; m < treeMonths.length && m < 12; m++) {
          for (final day in treeMonths[m]) {
            add(DateTime(year, m + 1, day), WasteFraction.trees);
          }
        }
      }
    }

    for (int i = 0; i < loc.t3Keys.length; i++) {
      final dates = t3Bulky[loc.t3Keys[i]] ?? const [];
      final label = i < loc.t3Labels.length ? loc.t3Labels[i] : '';
      for (final iso in dates) {
        final parsed = DateTime.tryParse(iso);
        if (parsed != null) {
          add(
            DateTime(parsed.year, parsed.month, parsed.day),
            WasteFraction.bulky,
            label,
          );
        }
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

  /// Compares dotted numeric versions like "2026.1" vs "2026.2" or "2027.1".
  static int compareVersions(String a, String b) {
    final pa = a.split('.').map((s) => int.tryParse(s) ?? 0).toList();
    final pb = b.split('.').map((s) => int.tryParse(s) ?? 0).toList();
    final len = pa.length > pb.length ? pa.length : pb.length;
    for (int i = 0; i < len; i++) {
      final va = i < pa.length ? pa[i] : 0;
      final vb = i < pb.length ? pb[i] : 0;
      if (va != vb) return va.compareTo(vb);
    }
    return 0;
  }

  bool isNewerThan(String otherVersion) => compareVersions(version, otherVersion) > 0;

  Map<String, dynamic> toJson() => {
        'schemaVersion': schemaVersion,
        'version': version,
        'year': year,
        'updatedAt': updatedAt,
        'sourceUrl': sourceUrl,
        'hotlinePhone': hotlinePhone,
        'hotlineExtensions': hotlineExtensions,
        'websiteUrl': websiteUrl,
        't1Mixed': t1Mixed,
        't2Segregated': t2Segregated,
        't2Bio': t2Bio,
        't2Trees': t2Trees,
        't3Bulky': t3Bulky,
        'tpGroupA': tpGroupA,
        'tpGroupB': tpGroupB,
        'tpGroupC': tpGroupC,
        'locations': locations
            .map(
              (l) => {
                'id': l.id,
                'name': l.name,
                'shortName': l.shortName,
                'group': l.group,
                't1Key': l.t1Key,
                if (l.t2Key != null) 't2Key': l.t2Key,
                't3Keys': l.t3Keys,
                't3Labels': l.t3Labels,
                if (l.keywords.isNotEmpty) 'keywords': l.keywords,
                if (l.note != null) 'note': l.note,
              },
            )
            .toList(),
        'announcements': announcements.map((a) => a.toJson()).toList(),
      };

  String encode() => jsonEncode(toJson());

  static Map<String, List<List<int>>> _parseMonthTable(dynamic raw) {
    final map = <String, List<List<int>>>{};
    if (raw is! Map) return map;
    for (final entry in raw.entries) {
      final months = (entry.value as List<dynamic>)
          .map(
            (m) => (m as List<dynamic>).map((d) => (d as num).toInt()).toList(),
          )
          .toList();
      if (months.length != 12) {
        throw FormatException('Table ${entry.key} must have 12 months');
      }
      map[entry.key.toString()] = months;
    }
    return map;
  }

  static Map<String, List<String>> _parseStringListMap(dynamic raw) {
    final map = <String, List<String>>{};
    if (raw is! Map) return map;
    for (final entry in raw.entries) {
      map[entry.key.toString()] =
          (entry.value as List<dynamic>).map((e) => e.toString()).toList();
    }
    return map;
  }

  factory ScheduleDataset.fromJson(Map<String, dynamic> json) {
    final schemaVersion = (json['schemaVersion'] as num?)?.toInt() ?? 0;
    if (schemaVersion != 1) {
      throw FormatException('Unsupported schemaVersion: $schemaVersion');
    }
    final version = json['version']?.toString() ?? '';
    final year = (json['year'] as num?)?.toInt() ?? 2026;
    if (version.isEmpty || year < 2025 || year > 2100) {
      throw const FormatException('Invalid version or year');
    }

    final t1 = _parseMonthTable(json['t1Mixed']);
    final t2 = _parseMonthTable(json['t2Segregated']);
    final bio = _parseMonthTable(json['t2Bio']);
    final trees = _parseMonthTable(json['t2Trees']);
    final bulky = _parseStringListMap(json['t3Bulky']);

    if (t1.isEmpty) {
      throw const FormatException('t1Mixed cannot be empty');
    }

    final rawLocs = json['locations'] as List<dynamic>? ?? const [];
    if (rawLocs.isEmpty) {
      throw const FormatException('locations cannot be empty');
    }

    final locs = rawLocs.map((item) {
      final m = item as Map<String, dynamic>;
      return WasteLocation(
        id: m['id'].toString(),
        name: m['name'].toString(),
        shortName: m['shortName'].toString(),
        group: m['group'].toString(),
        t1Key: m['t1Key'].toString(),
        t2Key: m['t2Key']?.toString(),
        t3Keys: (m['t3Keys'] as List<dynamic>? ?? const [])
            .map((e) => e.toString())
            .toList(),
        t3Labels: (m['t3Labels'] as List<dynamic>? ?? const [])
            .map((e) => e.toString())
            .toList(),
        keywords: m['keywords']?.toString() ?? '',
        note: m['note']?.toString(),
      );
    }).toList();

    final rawAnn = json['announcements'] as List<dynamic>? ?? const [];
    final anns = rawAnn
        .map((e) => ScheduleAnnouncement.fromJson(e as Map<String, dynamic>))
        .toList();

    return ScheduleDataset(
      schemaVersion: schemaVersion,
      version: version,
      year: year,
      updatedAt: json['updatedAt']?.toString() ?? '',
      sourceUrl: json['sourceUrl']?.toString() ?? '',
      hotlinePhone: json['hotlinePhone']?.toString() ?? TpKom2026Data.hotlinePhone,
      hotlineExtensions:
          json['hotlineExtensions']?.toString() ?? TpKom2026Data.hotlineExtensions,
      websiteUrl: json['websiteUrl']?.toString() ?? TpKom2026Data.websiteUrl,
      t1Mixed: t1,
      t2Segregated: t2,
      t2Bio: bio,
      t2Trees: trees,
      t3Bulky: bulky,
      tpGroupA: (json['tpGroupA'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      tpGroupB: (json['tpGroupB'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      tpGroupC: (json['tpGroupC'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      locations: locs,
      announcements: anns,
    );
  }

  static ScheduleDataset decode(String raw) {
    return ScheduleDataset.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }
}
