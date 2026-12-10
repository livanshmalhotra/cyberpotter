import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/content.dart';
import '../models/enums.dart';

/// What we know about the person viewing content. Guests have no user type
/// or age band, so they only see content marked "All users".
class Viewer {
  const Viewer({this.userType, this.ageBand});
  const Viewer.guest()
      : userType = null,
        ageBand = null;

  final UserType? userType;
  final AgeBand? ageBand;
}

/// One source of content for the app and the admin panel. The local
/// implementation below is seeded in memory; a production implementation
/// would load from the content API and listen for live updates.
abstract class ContentRepository extends ChangeNotifier {
  List<ContentItem> get allItems;

  ContentItem? byId(String id);

  /// Adds a new item, or replaces the item with the same id.
  void upsert(ContentItem item);

  void setStatus(String id, PublishStatus status);

  bool isVisibleTo(ContentItem item, Viewer viewer, [DateTime? now]) =>
      item.isLive(now ?? DateTime.now()) && item.audience.matches(viewer.userType, viewer.ageBand);

  List<ContentItem> visible(Viewer viewer, {ContentType? type, String? categoryId, DateTime? now}) {
    final t = now ?? DateTime.now();
    final list = allItems
        .where((i) =>
            (type == null || i.type == type) &&
            (categoryId == null || i.categoryId == categoryId) &&
            isVisibleTo(i, viewer, t))
        .toList();
    if (type == ContentType.alert) {
      list.sort((a, b) {
        final bySeverity = b.severity.index.compareTo(a.severity.index);
        return bySeverity != 0 ? bySeverity : b.updatedAt.compareTo(a.updatedAt);
      });
    }
    return list;
  }

  /// Content targeted at this viewer specifically (not "All users").
  List<ContentItem> forYou(Viewer viewer, {DateTime? now}) =>
      visible(viewer, now: now).where((i) => !i.audience.allUsers).toList();
}

class LocalContentRepository extends ContentRepository {
  LocalContentRepository(List<ContentItem> seed, {Duration scheduleCheck = const Duration(seconds: 15)})
      : _items = [...seed] {
    _liveCount = _countLive();
    _timer = Timer.periodic(scheduleCheck, (_) => _checkSchedule());
  }

  final List<ContentItem> _items;
  late final Timer _timer;
  int _liveCount = 0;

  @override
  List<ContentItem> get allItems => List.unmodifiable(_items);

  @override
  ContentItem? byId(String id) {
    for (final i in _items) {
      if (i.id == id) return i;
    }
    return null;
  }

  @override
  void upsert(ContentItem item) {
    final index = _items.indexWhere((i) => i.id == item.id);
    if (index >= 0) {
      _items[index] = item;
    } else {
      _items.insert(0, item); // Newest first.
    }
    _changed();
  }

  @override
  void setStatus(String id, PublishStatus status) {
    final index = _items.indexWhere((i) => i.id == id);
    if (index < 0) return;
    _items[index] = _items[index].copyWith(status: status, updatedAt: DateTime.now());
    _changed();
  }

  void _changed() {
    _liveCount = _countLive();
    notifyListeners();
  }

  int _countLive() {
    final now = DateTime.now();
    return _items.where((i) => i.isLive(now)).length;
  }

  /// Scheduled items go live on their own: tell listeners when one does.
  void _checkSchedule() {
    final count = _countLive();
    if (count != _liveCount) {
      _liveCount = count;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }
}
