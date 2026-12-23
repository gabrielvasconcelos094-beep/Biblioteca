import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/domain/review.dart';
import 'package:biblioteca/domain/snapshot.dart';
import 'package:flutter_test/flutter_test.dart';

final now = DateTime(2026, 5, 10, 21, 30);

NoteRow note(int id, {String body = 'x', int level = 0, DateTime? seen, DateTime? next, bool liked = false, DateTime? at, String kind = 'quote'}) =>
    NoteRow(id: id, bookId: 1, kind: kind, body: body, liked: liked, createdAt: at ?? DateTime(2026, 1, id), reviewLevel: level, reviewedAt: seen, nextReviewAt: next);

void main() {
  test('vencidas primeiro, pela mais atrasada; novas no limite do dia, favoritas antes', () {
    final s = Snapshot(books: const [], reads: const [], notes: [
      note(1, level: 2, seen: DateTime(2026, 5, 1), next: DateTime(2026, 5, 10)),
      note(2, level: 1, seen: DateTime(2026, 5, 1), next: DateTime(2026, 5, 4)),
      note(3, level: 3, seen: DateTime(2026, 5, 9), next: DateTime(2026, 5, 16)),
      for (var i = 4; i <= 10; i++) note(i, liked: i == 5),
      note(11, level: kNeverReview),
    ]);
    final p = reviewPlan(s, now, newPerDay: 3);
    expect([for (final n in p.due) n.id], [2, 1]);
    expect([for (final n in p.fresh) n.id], [5, 10, 9]);
    expect((p.waiting, p.next, p.nextCount), (4, DateTime(2026, 5, 11), 3));
    expect([for (final n in p.today) n.id], [2, 1, 5, 10, 9]);
    final liked = reviewPlan(s, now, likedOnly: true);
    expect([for (final n in liked.today) n.id], [5]);
  });

  test('as novas de hoje contam no limite; sem mais nada, diz quando volta', () {
    final s = Snapshot(books: const [], reads: const [], notes: [
      note(1, level: 1, seen: DateTime(2026, 5, 10, 8), next: DateTime(2026, 5, 11)),
      note(2, level: 1, seen: DateTime(2026, 5, 10, 8), next: DateTime(2026, 5, 11)),
      note(3),
    ]);
    final p = reviewPlan(s, now, newPerDay: 2);
    expect(p.count, 0);
    expect((p.waiting, p.next, p.nextCount), (1, DateTime(2026, 5, 11), 3));
    expect(reviewPlan(s, now, newPerDay: 0).nextCount, 2);
  });

  test('lembrar alarga o intervalo; esquecer volta amanhã, sem perder tudo', () {
    var n = note(1);
    final days = <int>[];
    for (var i = 0; i < 9; i++) {
      expect(daysIfRemembered(n), grade(n, remembered: true, now: now).next.difference(DateTime(2026, 5, 10)).inDays);
      final g = grade(n, remembered: true, now: now);
      days.add(g.next.difference(DateTime(2026, 5, 10)).inDays);
      n = note(1, level: g.level);
    }
    expect(days, [1, 3, 7, 16, 35, 80, 180, 180, 180]);
    final g = grade(note(1, level: 6), remembered: false, now: now);
    expect((g.level, g.next), (3, DateTime(2026, 5, 11)));
    expect(grade(note(1), remembered: false, now: now).level, 1);
  });

  test('pergunta e resposta cabem numa nota só', () {
    expect(joinQuestion(' Quem? ', ' Ela. '), 'Quem?\n\nEla.');
    expect(splitQuestion('Quem?\n\nEla.\n\nE ele.'), (question: 'Quem?', answer: 'Ela.\n\nE ele.'));
    expect(splitQuestion('Só a pergunta'), (question: 'Só a pergunta', answer: ''));
    expect(splitQuestion(joinQuestion('A\n\nB', 'C')), (question: 'A\nB', answer: 'C'));
  });

  test('lacunas crescem com o degrau, só em palavras de peso, sem perder texto', () {
    const t = 'A vida é a arte do encontro, embora haja tanto desencontro pela vida — e também paciência.';
    String full(List<ClozeBit> c) => c.map((b) => b.text).join();
    Set<String> gone(int level) => {for (final b in cloze(t, level: level, seed: 3)) if (b.hidden) b.text};
    for (var l = 0; l <= 9; l++) {
      expect(full(cloze(t, level: l, seed: 3)), t);
      if (l > 0) expect(gone(l), containsAll(gone(l - 1)));
    }
    expect(gone(0), isEmpty);
    expect(gone(1), hasLength(1));
    expect(gone(6), {'vida', 'arte', 'encontro', 'embora', 'haja', 'tanto', 'desencontro', 'paciência'});
    expect(cloze('é o', level: 6, seed: 1).any((b) => b.hidden), isFalse);
  });

  test('a nota do dia não muda até a meia-noite', () {
    final s = Snapshot(books: const [], reads: const [], notes: [
      for (var i = 1; i <= 12; i++) note(i, body: 'Um trecho de tamanho razoável, número $i.'),
      note(13, body: 'curto'),
      note(14, body: 'Uma ideia de tamanho razoável, mas não é trecho.', kind: 'thought'),
    ]);
    expect(noteOfTheDay(s, DateTime(2026, 5, 10, 0, 1))!.id, noteOfTheDay(s, now)!.id);
    expect({for (var d = 1; d < 30; d++) noteOfTheDay(s, DateTime(2026, 5, d))!.id}.length, greaterThan(5));
    expect(noteOfTheDay(Snapshot(books: const [], reads: const []), now), isNull);
  });
}
