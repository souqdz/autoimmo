import 'package:flutter/widgets.dart';

import '../l10n/app_strings.dart';

String timeAgo(BuildContext context, DateTime date) {
  final diff = DateTime.now().difference(date);
  if (diff.inMinutes < 60) {
    final n = diff.inMinutes < 1 ? 1 : diff.inMinutes;
    return S.t(context, 'min_ago').replaceFirst('{n}', '$n');
  }
  if (diff.inHours < 24) {
    return S.t(context, 'hours_ago').replaceFirst('{n}', '${diff.inHours}');
  }
  return S.t(context, 'days_ago').replaceFirst('{n}', '${diff.inDays}');
}
