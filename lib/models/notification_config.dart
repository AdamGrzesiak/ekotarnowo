import 'dart:convert';
import 'waste_models.dart';

/// How often reminder notifications should repeat before the collection.
enum RepeatFrequency {
  once,
  every2Hours,
  every3Hours,
  every6Hours,
  dailyUntilPickup;

  String get label {
    switch (this) {
      case RepeatFrequency.once:
        return 'Jednorazowo';
      case RepeatFrequency.every2Hours:
        return 'Co 2 godziny';
      case RepeatFrequency.every3Hours:
        return 'Co 3 godziny';
      case RepeatFrequency.every6Hours:
        return 'Co 6 godzin';
      case RepeatFrequency.dailyUntilPickup:
        return 'Codziennie do dnia odbioru';
    }
  }

  String get shortLabel {
    switch (this) {
      case RepeatFrequency.once:
        return '1×';
      case RepeatFrequency.every2Hours:
        return 'co 2h';
      case RepeatFrequency.every3Hours:
        return 'co 3h';
      case RepeatFrequency.every6Hours:
        return 'co 6h';
      case RepeatFrequency.dailyUntilPickup:
        return 'codziennie';
    }
  }

  static RepeatFrequency fromName(String? value) {
    for (final v in RepeatFrequency.values) {
      if (v.name == value) return v;
    }
    return RepeatFrequency.once;
  }
}

class NotificationConfig {
  const NotificationConfig({
    this.enabled = true,
    this.daysBefore = 1,
    this.hour = 19,
    this.minute = 0,
    this.repeatFrequency = RepeatFrequency.once,
    this.maxRepeats = 2,
    this.morningOfReminder = true,
    this.morningHour = 6,
    this.morningMinute = 15,
    this.quietHoursEnabled = true,
    this.quietStartHour = 22,
    this.quietEndHour = 6,
    this.enabledFractions = const {
      WasteFraction.mixed,
      WasteFraction.segregated,
      WasteFraction.bio,
      WasteFraction.trees,
      WasteFraction.bulky,
    },
    this.customMonthlyEnabled = false,
    this.customMonthlyDay = 15,
    this.customMonthlyHour = 10,
    this.customMonthlyMinute = 0,
    this.customMonthlyLabel = 'Opłata za odbiór odpadów',
  });

  final bool enabled;

  /// How many days before pickup the first notification fires (0, 1, 2, 3, or 7).
  final int daysBefore;

  /// Time of day (hour & minute) for the first reminder.
  final int hour;
  final int minute;

  /// Repeat cadence after the initial reminder.
  final RepeatFrequency repeatFrequency;

  /// Maximum number of notifications per pickup (for hourly repeats, 1..4).
  final int maxRepeats;

  /// Extra final reminder on the morning of pickup (before 7:00 AM).
  final bool morningOfReminder;
  final int morningHour;
  final int morningMinute;

  /// Avoid firing repeated reminders late at night (22:00–06:00).
  final bool quietHoursEnabled;
  final int quietStartHour;
  final int quietEndHour;

  final Set<WasteFraction> enabledFractions;

  /// Optional custom monthly reminder on a chosen day of each month (1..28).
  final bool customMonthlyEnabled;
  final int customMonthlyDay;
  final int customMonthlyHour;
  final int customMonthlyMinute;
  final String customMonthlyLabel;

  NotificationConfig copyWith({
    bool? enabled,
    int? daysBefore,
    int? hour,
    int? minute,
    RepeatFrequency? repeatFrequency,
    int? maxRepeats,
    bool? morningOfReminder,
    int? morningHour,
    int? morningMinute,
    bool? quietHoursEnabled,
    int? quietStartHour,
    int? quietEndHour,
    Set<WasteFraction>? enabledFractions,
    bool? customMonthlyEnabled,
    int? customMonthlyDay,
    int? customMonthlyHour,
    int? customMonthlyMinute,
    String? customMonthlyLabel,
  }) {
    return NotificationConfig(
      enabled: enabled ?? this.enabled,
      daysBefore: daysBefore ?? this.daysBefore,
      hour: hour ?? this.hour,
      minute: minute ?? this.minute,
      repeatFrequency: repeatFrequency ?? this.repeatFrequency,
      maxRepeats: maxRepeats ?? this.maxRepeats,
      morningOfReminder: morningOfReminder ?? this.morningOfReminder,
      morningHour: morningHour ?? this.morningHour,
      morningMinute: morningMinute ?? this.morningMinute,
      quietHoursEnabled: quietHoursEnabled ?? this.quietHoursEnabled,
      quietStartHour: quietStartHour ?? this.quietStartHour,
      quietEndHour: quietEndHour ?? this.quietEndHour,
      enabledFractions: enabledFractions ?? this.enabledFractions,
      customMonthlyEnabled: customMonthlyEnabled ?? this.customMonthlyEnabled,
      customMonthlyDay: customMonthlyDay ?? this.customMonthlyDay,
      customMonthlyHour: customMonthlyHour ?? this.customMonthlyHour,
      customMonthlyMinute: customMonthlyMinute ?? this.customMonthlyMinute,
      customMonthlyLabel: customMonthlyLabel ?? this.customMonthlyLabel,
    );
  }

  String get formattedTime =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  String get formattedMorningTime =>
      '${morningHour.toString().padLeft(2, '0')}:${morningMinute.toString().padLeft(2, '0')}';

  String get formattedCustomMonthlyTime =>
      '${customMonthlyHour.toString().padLeft(2, '0')}:${customMonthlyMinute.toString().padLeft(2, '0')}';

  String get leadLabel {
    switch (daysBefore) {
      case 0:
        return 'W dniu odbioru';
      case 1:
        return '1 dzień wcześniej';
      case 2:
        return '2 dni wcześniej';
      case 3:
        return '3 dni wcześniej';
      case 7:
        return 'Tydzień wcześniej';
      default:
        return '$daysBefore dni wcześniej';
    }
  }

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'daysBefore': daysBefore,
        'hour': hour,
        'minute': minute,
        'repeatFrequency': repeatFrequency.name,
        'maxRepeats': maxRepeats,
        'morningOfReminder': morningOfReminder,
        'morningHour': morningHour,
        'morningMinute': morningMinute,
        'quietHoursEnabled': quietHoursEnabled,
        'quietStartHour': quietStartHour,
        'quietEndHour': quietEndHour,
        'enabledFractions': enabledFractions.map((e) => e.id).toList(),
        'customMonthlyEnabled': customMonthlyEnabled,
        'customMonthlyDay': customMonthlyDay,
        'customMonthlyHour': customMonthlyHour,
        'customMonthlyMinute': customMonthlyMinute,
        'customMonthlyLabel': customMonthlyLabel,
      };

  factory NotificationConfig.fromJson(Map<String, dynamic> json) {
    final rawFractions = (json['enabledFractions'] as List<dynamic>?)
            ?.map((e) => WasteFraction.fromId(e.toString()))
            .whereType<WasteFraction>()
            .toSet() ??
        WasteFraction.values.toSet();
    return NotificationConfig(
      enabled: json['enabled'] as bool? ?? true,
      daysBefore: json['daysBefore'] as int? ?? 1,
      hour: json['hour'] as int? ?? 19,
      minute: json['minute'] as int? ?? 0,
      repeatFrequency: RepeatFrequency.fromName(json['repeatFrequency'] as String?),
      maxRepeats: (json['maxRepeats'] as int? ?? 2).clamp(1, 5),
      morningOfReminder: json['morningOfReminder'] as bool? ?? true,
      morningHour: json['morningHour'] as int? ?? 6,
      morningMinute: json['morningMinute'] as int? ?? 15,
      quietHoursEnabled: json['quietHoursEnabled'] as bool? ?? true,
      quietStartHour: json['quietStartHour'] as int? ?? 22,
      quietEndHour: json['quietEndHour'] as int? ?? 6,
      enabledFractions: rawFractions.isEmpty ? WasteFraction.values.toSet() : rawFractions,
      customMonthlyEnabled: json['customMonthlyEnabled'] as bool? ?? false,
      customMonthlyDay: (json['customMonthlyDay'] as int? ?? 15).clamp(1, 28),
      customMonthlyHour: (json['customMonthlyHour'] as int? ?? 10).clamp(0, 23),
      customMonthlyMinute: (json['customMonthlyMinute'] as int? ?? 0).clamp(0, 59),
      customMonthlyLabel: (json['customMonthlyLabel'] as String?)?.trim().isNotEmpty == true
          ? (json['customMonthlyLabel'] as String).trim()
          : 'Opłata za odbiór odpadów',
    );
  }

  String encode() => jsonEncode(toJson());

  static NotificationConfig decode(String? raw) {
    if (raw == null || raw.isEmpty) return const NotificationConfig();
    try {
      return NotificationConfig.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const NotificationConfig();
    }
  }
}

class ScheduledReminderPreview {
  const ScheduledReminderPreview({
    required this.id,
    required this.fireAt,
    required this.pickupDate,
    required this.title,
    required this.body,
    required this.fractions,
    required this.isMorningFinal,
  });

  final int id;
  final DateTime fireAt;
  final DateTime pickupDate;
  final String title;
  final String body;
  final List<WasteFraction> fractions;
  final bool isMorningFinal;
}

class HomeWidgetConfig {
  const HomeWidgetConfig({
    this.showThreePickups = true,
    this.showCountdown = true,
    this.compactSize = false,
  });

  final bool showThreePickups;
  final bool showCountdown;
  final bool compactSize;

  HomeWidgetConfig copyWith({
    bool? showThreePickups,
    bool? showCountdown,
    bool? compactSize,
  }) {
    return HomeWidgetConfig(
      showThreePickups: showThreePickups ?? this.showThreePickups,
      showCountdown: showCountdown ?? this.showCountdown,
      compactSize: compactSize ?? this.compactSize,
    );
  }

  Map<String, dynamic> toJson() => {
        'showThreePickups': showThreePickups,
        'showCountdown': showCountdown,
        'compactSize': compactSize,
      };

  factory HomeWidgetConfig.fromJson(Map<String, dynamic> json) {
    return HomeWidgetConfig(
      showThreePickups: json['showThreePickups'] as bool? ?? true,
      showCountdown: json['showCountdown'] as bool? ?? true,
      compactSize: json['compactSize'] as bool? ?? false,
    );
  }

  String encode() => jsonEncode(toJson());

  static HomeWidgetConfig decode(String? raw) {
    if (raw == null || raw.isEmpty) return const HomeWidgetConfig();
    try {
      return HomeWidgetConfig.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const HomeWidgetConfig();
    }
  }
}
