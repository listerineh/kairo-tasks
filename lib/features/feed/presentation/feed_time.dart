import 'package:intl/intl.dart';

import '../../../generated/app_localizations.dart';
import '../domain/entities/feed_item.dart';

/// When a card happened: "hace 12 min", "hace 3 h", "ayer", then the day of
/// the week and the date. A [DayItem] only ever says its day.
String feedTime(AppLocalizations l10n, FeedItem item, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  if (item is! DayItem) {
    final ago = now.difference(item.at);
    if (ago.inMinutes < 1) return l10n.notifNow;
    if (ago.inMinutes < 60) return l10n.feedMinutesAgo(ago.inMinutes);
    if (!item.at.isBefore(today)) return l10n.feedHoursAgo(ago.inHours);
  }
  final date = item is DayItem ? item.day : item.at;
  final day = DateTime(date.year, date.month, date.day);
  // A friend some time zones ahead may already be in tomorrow.
  if (!day.isBefore(today)) return l10n.feedToday;
  if (day == DateTime(now.year, now.month, now.day - 1)) {
    return l10n.feedYesterday;
  }
  final locale = l10n.localeName;
  if (!day.isBefore(DateTime(now.year, now.month, now.day - 6))) {
    return DateFormat.EEEE(locale).format(day);
  }
  return DateFormat.MMMd(locale).format(day);
}
