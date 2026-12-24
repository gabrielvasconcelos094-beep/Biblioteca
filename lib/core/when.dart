import 'package:intl/intl.dart';

import '../domain/days.dart';

/// "1º de março", "12 de dezembro".
String dayMonth(DateTime d) => '${d.day == 1 ? '1º' : d.day} de ${DateFormat.MMMM('pt_BR').format(d)}';

/// "24 de março de 2027".
String fullDate(DateTime d) => '${dayMonth(d)} de ${d.year}';

/// "hoje", "ontem", "12 de dezembro" ou, em outro ano, "12 de dezembro de 2025".
String dayName(DateTime d, {DateTime? now}) {
  final n = now ?? DateTime.now();
  return switch (daysBetween(d, n)) {
    0 => 'hoje',
    1 => 'ontem',
    -1 => 'amanhã',
    _ => d.year == n.year ? dayMonth(d) : '${dayMonth(d)} de ${d.year}',
  };
}

/// "hoje", "amanhã" ou "em 12 de dezembro".
String onDay(DateTime d, {DateTime? now}) => switch (dayName(d, now: now)) {
  final x when x == 'hoje' || x == 'ontem' || x == 'amanhã' => x,
  final x => 'em $x',
};

/// "em 3 de março", "de 3 a 20 de março", "de 28 de março a 9 de abril".
String spanOfDays(DateTime a, DateTime b) {
  if (daysBetween(a, b) <= 0) return 'em ${dayMonth(a)}';
  return a.month == b.month ? 'de ${a.day == 1 ? '1º' : a.day} a ${dayMonth(b)}' : 'de ${dayMonth(a)} a ${dayMonth(b)}';
}

const weekdayNames = ['segunda-feira', 'terça-feira', 'quarta-feira', 'quinta-feira', 'sexta-feira', 'sábado', 'domingo'];

/// "hoje, às 14h32".
String momentName(DateTime d, {DateTime? now}) => '${dayName(d, now: now)}, às ${d.hour}h${d.minute.toString().padLeft(2, '0')}';
