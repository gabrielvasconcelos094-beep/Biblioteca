import 'package:intl/intl.dart';

import '../domain/days.dart';

/// "hoje", "ontem", "12 de dezembro" ou, em outro ano, "12 de dezembro de 2025".
String dayName(DateTime d, {DateTime? now}) {
  final n = now ?? DateTime.now();
  return switch (daysBetween(d, n)) {
    0 => 'hoje',
    1 => 'ontem',
    _ => DateFormat(d.year == n.year ? "d 'de' MMMM" : "d 'de' MMMM 'de' y", 'pt_BR').format(d),
  };
}

/// "hoje, às 14h32".
String momentName(DateTime d, {DateTime? now}) => '${dayName(d, now: now)}, às ${d.hour}h${d.minute.toString().padLeft(2, '0')}';
