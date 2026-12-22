import 'package:material_ui/material_ui.dart';

enum WasteFraction {
  mixed,
  segregated,
  bio,
  trees,
  bulky;

  String get id => name;

  String get label {
    switch (this) {
      case WasteFraction.mixed:
        return 'Niesegregowane';
      case WasteFraction.segregated:
        return 'Segregowane';
      case WasteFraction.bio:
        return 'BIO';
      case WasteFraction.trees:
        return 'Choinki';
      case WasteFraction.bulky:
        return 'Wielkogabarytowe';
    }
  }

  String get shortLabel {
    switch (this) {
      case WasteFraction.mixed:
        return 'Zmiesz.';
      case WasteFraction.segregated:
        return 'Segreg.';
      case WasteFraction.bio:
        return 'BIO';
      case WasteFraction.trees:
        return 'Choinki';
      case WasteFraction.bulky:
        return 'Gabaryty';
    }
  }

  String get subtitle {
    switch (this) {
      case WasteFraction.mixed:
        return 'Odpady zmieszane (czarny pojemnik)';
      case WasteFraction.segregated:
        return 'Papier, plastik/metal, szkło';
      case WasteFraction.bio:
        return 'Wyłącznie z pojemników na bioodpady';
      case WasteFraction.trees:
        return 'Choinki świąteczne bez ziemi i doniczek';
      case WasteFraction.bulky:
        return 'Meble, dywany, RTV/AGD, do 4 opon osobowych';
    }
  }

  String get pickupInstruction {
    switch (this) {
      case WasteFraction.mixed:
        return 'Wystaw pojemnik przed posesję do godz. 7:00 w łatwo dostępnym miejscu.';
      case WasteFraction.segregated:
        return 'Wystaw worki lub pojemniki z odpadami segregowanymi przed posesję do godz. 7:00.';
      case WasteFraction.bio:
        return 'Odpady BIO odbierane są wyłącznie z pojemników (wystaw do godz. 7:00).';
      case WasteFraction.trees:
        return 'Jednorazowy odbiór choinek świątecznych – wyłącznie bez ziemi i doniczek, do godz. 7:00.';
      case WasteFraction.bulky:
        return 'Wystaw do godz. 7:00. Bez odpadów remontowych i pobudowlanych!';
    }
  }

  IconData get icon {
    switch (this) {
      case WasteFraction.mixed:
        return Icons.delete_outline_rounded;
      case WasteFraction.segregated:
        return Icons.recycling_rounded;
      case WasteFraction.bio:
        return Icons.eco_rounded;
      case WasteFraction.trees:
        return Icons.park_rounded;
      case WasteFraction.bulky:
        return Icons.chair_outlined;
    }
  }

  static WasteFraction? fromId(String id) {
    for (final value in WasteFraction.values) {
      if (value.id == id) return value;
    }
    return null;
  }
}

class WasteLocation {
  const WasteLocation({
    required this.id,
    required this.name,
    required this.shortName,
    required this.group,
    required this.t1Key,
    this.t2Key,
    this.t3Keys = const [],
    this.t3Labels = const [],
    this.keywords = '',
    this.note,
  });

  final String id;
  final String name;
  final String shortName;
  final String group;
  final String t1Key;
  final String? t2Key;
  final List<String> t3Keys;
  final List<String> t3Labels;
  final String keywords;
  final String? note;
}

class CollectionItem {
  const CollectionItem({
    required this.fraction,
    this.note = '',
  });

  final WasteFraction fraction;
  final String note;
}

class CollectionDay {
  const CollectionDay({
    required this.date,
    required this.items,
  });

  final DateTime date;
  final List<CollectionItem> items;

  String get isoKey =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  bool hasFraction(WasteFraction f) => items.any((e) => e.fraction == f);

  String summaryLabel({Set<WasteFraction>? only}) {
    final list = only == null
        ? items
        : items.where((i) => only.contains(i.fraction)).toList();
    return list
        .map((i) => i.note.isEmpty ? i.fraction.label : '${i.fraction.label} (${i.note})')
        .join(' + ');
  }
}

class LocationSearchEntry {
  const LocationSearchEntry({
    required this.isStreet,
    required this.locationId,
    required this.title,
    required this.subtitle,
    required this.searchKey,
    this.streetName,
  });

  final bool isStreet;
  final String locationId;
  final String title;
  final String subtitle;
  final String searchKey;
  final String? streetName;
}
