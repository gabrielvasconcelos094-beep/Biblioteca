/// Contas de calendário. Tudo aqui é por DIA do calendário, nunca por blocos de
/// 24 h: em dia de mudança de horário de verão (23 ou 25 h) `difference().inDays`
/// e `add(Duration(days: n))` erram por um dia — e quebravam a sequência de
/// leitura e a contagem do plano.
library;

DateTime dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

/// Dias de calendário de [a] até [b] (negativo se [b] vier antes).
int daysBetween(DateTime a, DateTime b) =>
    DateTime.utc(b.year, b.month, b.day).difference(DateTime.utc(a.year, a.month, a.day)).inDays;

/// Meia-noite de [n] dias depois (ou antes) do dia de [d].
DateTime addDays(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);

/// Segunda-feira da semana de [d].
DateTime mondayOf(DateTime d) => addDays(d, 1 - d.weekday);
