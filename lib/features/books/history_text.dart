import 'package:flutter/material.dart';

import '../../core/prefs.dart';
import '../../domain/book_history.dart';
import 'loan_sheet.dart' show loanDays;

/// Um acontecimento do livro em palavras.
({IconData icon, String text, String? detail}) historyText(HistoryEntry e) => switch (e) {
      ReadStarted(:final number) => (icon: Icons.play_arrow, text: number == 1 ? 'Começou a ler' : 'Começou a ${nthRead(number)}', detail: null),
      ReadEnded(:final read, :final days, :final number) => (
          icon: read.status == 'done' ? Icons.check : Icons.flag_outlined,
          text: read.status == 'done'
              ? (number == null ? 'Terminou o livro' : 'Terminou a $numberª leitura')
              : e.percent != null
              ? 'Desistiu em ${e.percent}%'
              : 'Desistiu na página ${read.currentPage}',
          detail: switch (days) {
            0 => null,
            1 => 'Em um dia',
            _ => '${read.status == 'done' ? 'Em' : 'Depois de'} $days dias',
          },
        ),
      SessionDone(:final session) => () {
          final n = session.endPage - session.startPage;
          final time = Fmt.duration(session.seconds);
          if (session.percent case final p?) return (icon: Icons.timer_outlined, text: 'Leu até $p%', detail: time);
          if (n <= 0) return (icon: Icons.timer_outlined, text: 'Leu por $time', detail: null);
          final v = session.seconds >= 60 ? (n * 3600 / session.seconds).round() : null;
          return (
            icon: Icons.timer_outlined,
            text: session.startPage <= 0 ? 'Leu até a página ${session.endPage}' : 'Leu da página ${session.startPage} à ${session.endPage}',
            detail: v == null ? time : '$time, $v pág/h',
          );
        }(),
      PageMarked(:final mark) => () {
          final n = mark.toPage - mark.fromPage;
          if (mark.readId == null) {
            return (
              icon: Icons.chat_bubble_outline,
              text: mark.percent != null ? 'Em ${mark.percent}%' : 'Na página ${mark.toPage}',
              detail: 'De uma leitura apagada',
            );
          }
          if (mark.percent case final p?) return (icon: Icons.bookmark_outline, text: 'Chegou a $p%', detail: mark.undated ? 'Lido aos poucos' : null);
          if (n == 0) return (icon: Icons.chat_bubble_outline, text: 'Na página ${mark.toPage}', detail: null);
          return (
            icon: Icons.bookmark_outline,
            text: n < 0 ? 'Voltou à página ${mark.toPage}' : 'Chegou à página ${mark.toPage}',
            detail: n < 0 ? 'Voltou ${-n} páginas' : '$n ${n == 1 ? 'página' : 'páginas'}${mark.undated ? ' lidas aos poucos' : ''}',
          );
        }(),
      LentOut(:final loan) => (icon: Icons.north_east, text: 'Emprestado para ${loan.person}', detail: null),
      LoanBack(:final loan) => (icon: Icons.south_west, text: '${loan.person} devolveu', detail: 'Ficou ${loanDays(loan, loan.returnedAt!)}'),
    };
