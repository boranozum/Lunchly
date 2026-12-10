import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../group/group_repository.dart';
import '../menu/menu_repository.dart';
import 'poll_repository.dart';

/// Changes the user made to today's poll while offline (F-103), waiting to be
/// sent. Only the latest wish per target is kept: one Step 1 choice, and
/// approved or not per place. Everything else needs a connection.
class PendingChanges {
  PendingChanges({this.pollId, this.step1, Map<int, bool>? approvals})
    : approvals = approvals ?? {};

  /// The poll the changes are for.
  int? pollId;
  Step1Choice? step1;

  /// Place id → approved.
  final Map<int, bool> approvals;

  bool get isEmpty => step1 == null && approvals.isEmpty;
  bool get isNotEmpty => !isEmpty;

  /// How many changes are waiting.
  int get count => (step1 == null ? 0 : 1) + approvals.length;

  void clear() {
    pollId = null;
    step1 = null;
    approvals.clear();
  }

  Map<String, dynamic> toJson() => {
    'poll_id': pollId,
    'step1': step1?.name,
    'approvals': {for (final e in approvals.entries) '${e.key}': e.value},
  };

  factory PendingChanges.fromJson(Map<String, dynamic> json) => PendingChanges(
    pollId: json['poll_id'] as int?,
    step1: Step1Choice.values.asNameMap()[json['step1']],
    approvals: {
      for (final e
          in (json['approvals'] as Map<String, dynamic>? ?? const {}).entries)
        int.parse(e.key): e.value as bool,
    },
  );
}

/// The last snapshot fetched for a group, and when.
class CachedToday {
  const CachedToday(this.snapshot, this.syncedAt);

  final TodaySnapshot snapshot;
  final DateTime syncedAt;
}

/// Keeps the last known state of today's poll and the changes waiting to be
/// sent, per group, on the device (F-103). Failures to read or write are
/// ignored: the cache only helps when the network is gone.
class TodayCache {
  static String _snapshotKey(String groupId) => 'today.snapshot.$groupId';
  static String _pendingKey(String groupId) => 'today.pending.$groupId';

  /// Today's last known state, or null if none was saved today.
  Future<CachedToday?> read(String groupId, DateTime today) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_snapshotKey(groupId));
      if (raw == null) return null;
      final json = jsonDecode(raw) as Map<String, dynamic>;
      // Yesterday's poll isn't today's last known state.
      if (json['date'] != dateKey(today)) return null;
      return CachedToday(
        todaySnapshotFromJson(json['snapshot'] as Map<String, dynamic>),
        DateTime.parse(json['synced_at'] as String).toLocal(),
      );
    } catch (e) {
      debugPrint('TodayCache.read: $e');
      return null;
    }
  }

  Future<void> write(
    String groupId,
    DateTime today,
    TodaySnapshot snapshot,
    DateTime syncedAt,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _snapshotKey(groupId),
        jsonEncode({
          'date': dateKey(today),
          'synced_at': syncedAt.toUtc().toIso8601String(),
          'snapshot': todaySnapshotToJson(snapshot),
        }),
      );
    } catch (e) {
      debugPrint('TodayCache.write: $e');
    }
  }

  Future<PendingChanges> readPending(String groupId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_pendingKey(groupId));
      if (raw == null) return PendingChanges();
      return PendingChanges.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (e) {
      debugPrint('TodayCache.readPending: $e');
      return PendingChanges();
    }
  }

  Future<void> writePending(String groupId, PendingChanges pending) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (pending.isEmpty) {
        await prefs.remove(_pendingKey(groupId));
      } else {
        await prefs.setString(
          _pendingKey(groupId),
          jsonEncode(pending.toJson()),
        );
      }
    } catch (e) {
      debugPrint('TodayCache.writePending: $e');
    }
  }
}

Map<String, dynamic> todaySnapshotToJson(TodaySnapshot s) => {
  'poll': s.poll?.toJson(),
  'members': [for (final m in s.members) m.toJson()],
  'votes': {for (final e in s.votes.entries) e.key: e.value.name},
  'absent': s.absent.toList(),
  'watchers': s.watchers.toList(),
  'joined': s.joined.toList(),
  'skip_days': {
    for (final e in s.skipDays.entries)
      dateKey(e.key): {'name_tr': e.value.nameTr, 'name_en': e.value.nameEn},
  },
  'candidates': [for (final c in s.candidates) c.toJson()],
  'approvals': {for (final e in s.approvals.entries) '${e.key}': e.value},
  'last_visits': {
    for (final e in s.lastVisits.entries) '${e.key}': dateKey(e.value),
  },
  'ratings': {for (final e in s.ratings.entries) '${e.key}': e.value},
  'super_used': s.superUsedThisWeek,
  'veto_used': s.vetoUsedThisWeek,
  'menu': s.menu?.toJson(),
  'cars': s.cars.toJson(),
};

TodaySnapshot todaySnapshotFromJson(Map<String, dynamic> json) {
  Map<String, dynamic> map(String key) =>
      json[key] as Map<String, dynamic>? ?? const {};
  return TodaySnapshot(
    poll: switch (json['poll']) {
      final Map<String, dynamic> p => Poll.fromJson(p),
      _ => null,
    },
    members: [
      for (final m in json['members'] as List? ?? const [])
        Profile.fromJson(m as Map<String, dynamic>),
    ],
    votes: {
      for (final e in map('votes').entries)
        e.key: Step1Choice.values.byName(e.value as String),
    },
    absent: {for (final id in json['absent'] as List? ?? const []) '$id'},
    watchers: {for (final id in json['watchers'] as List? ?? const []) '$id'},
    joined: {for (final id in json['joined'] as List? ?? const []) '$id'},
    skipDays: {
      for (final e in map('skip_days').entries)
        DateTime.parse(e.key): SkipDay(
          nameTr: (e.value as Map<String, dynamic>)['name_tr'] as String?,
          nameEn: (e.value as Map<String, dynamic>)['name_en'] as String?,
        ),
    },
    candidates: [
      for (final c in json['candidates'] as List? ?? const [])
        Candidate.fromJson(c as Map<String, dynamic>),
    ],
    approvals: {
      for (final e in map('approvals').entries)
        int.parse(e.key): {
          for (final u in (e.value as Map<String, dynamic>).entries)
            u.key: u.value as bool,
        },
    },
    lastVisits: {
      for (final e in map('last_visits').entries)
        int.parse(e.key): DateTime.parse(e.value as String),
    },
    ratings: {
      for (final e in map('ratings').entries)
        int.parse(e.key): (e.value as num).toDouble(),
    },
    superUsedThisWeek: json['super_used'] as bool? ?? false,
    vetoUsedThisWeek: json['veto_used'] as bool? ?? false,
    menu: switch (json['menu']) {
      final Map<String, dynamic> m => Menu.fromJson(m),
      _ => null,
    },
    cars: switch (json['cars']) {
      final Map<String, dynamic> c => CarDay.fromJson(c),
      _ => const CarDay(),
    },
  );
}
