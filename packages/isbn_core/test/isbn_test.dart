import 'package:isbn_core/isbn_core.dart';
import 'package:test/test.dart';

void main() {
  group('validateScannedEan13', () {
    test('aceita ISBN-13 reais 978 e 979', () {
      // Vetores públicos conhecidos: "Dom Casmurro"-like não importa; só a aritmética.
      for (final v in [
        '9780140328721', // Fantastic Mr Fox (Penguin)
        '9780306406157', // exemplo clássico (verificador 7)
        '9788535914849', // 978-85 (Brasil)
        '9791032305690', // 979-10 (França)
        '9798600000000'.replaceRange(12, 13, _check('979860000000')),
      ]) {
        final r = validateScannedEan13(v);
        expect(r, isA<IsbnAccepted>(), reason: v);
        expect((r as IsbnAccepted).isbn.value, v);
      }
    });

    test('rejeita dígito verificador errado', () {
      final r = validateScannedEan13('9780140328722');
      expect(r, isA<IsbnRejected>());
      expect((r as IsbnRejected).reason, RejectReason.badChecksum);
    });

    test('rejeita EAN-13 de produto comum (sem Bookland)', () {
      // 7891000100103 (prefixo 789 = Brasil, produto) com verificador correto.
      final ean = '789100010010${_check('789100010010')}';
      final r = validateScannedEan13(ean) as IsbnRejected;
      expect(r.reason, RejectReason.notBookland);
    });

    test('rejeita ISSN (977) e ISMN (979-0) com motivo próprio', () {
      final issn = '977123456789'; // 977 + 9 dígitos
      expect((validateScannedEan13('$issn${_check(issn)}') as IsbnRejected).reason,
          RejectReason.issn);
      final ismn = '979000000000';
      expect((validateScannedEan13('$ismn${_check(ismn)}') as IsbnRejected).reason,
          RejectReason.ismn);
    });

    test('rejeita tamanho/caracteres inválidos e vazio', () {
      expect((validateScannedEan13('') as IsbnRejected).reason, RejectReason.empty);
      expect((validateScannedEan13('978014032872') as IsbnRejected).reason,
          RejectReason.notEan13);
      expect((validateScannedEan13('97801403287AB') as IsbnRejected).reason,
          RejectReason.notEan13);
      expect((validateScannedEan13('0123456789') as IsbnRejected).reason,
          RejectReason.notEan13);
    });
  });

  group('parseManual', () {
    test('ISBN-10 com hífens vira ISBN-13 canônico', () {
      final r = parseManual('0-14-032872-6');
      // 0140328726 é o ISBN-10 de 9780140328721 (verificador mod-11 = 6)
      expect(r, isA<IsbnAccepted>());
      expect((r as IsbnAccepted).isbn.value, '9780140328721');
    });

    test('ISBN-10 terminado em X', () {
      // 080442957X é ISBN-10 válido (verificador X).
      final r = parseManual('0-8044-2957-X') as IsbnAccepted;
      expect(r.isbn.value, '9780804429573');
      expect(r.isbn.isbn10, '080442957X');
    });

    test('rótulos e separadores variados', () {
      for (final s in [
        'ISBN 978-0-14-032872-1',
        'ISBN-13: 978 0 14 032872 1',
        'isbn:9780140328721',
        '  9780140328721  ',
      ]) {
        final r = parseManual(s);
        expect(r, isA<IsbnAccepted>(), reason: s);
        expect((r as IsbnAccepted).isbn.value, '9780140328721');
      }
    });

    test('rejeita comprimento errado e verificador errado', () {
      expect((parseManual('12345') as IsbnRejected).reason, RejectReason.wrongLength);
      expect((parseManual('0140328722') as IsbnRejected).reason, RejectReason.badChecksum);
      expect((parseManual('') as IsbnRejected).reason, RejectReason.empty);
    });

    test('ISBN-13 → ISBN-10 só existe para 978', () {
      final a = (parseManual('9780140328721') as IsbnAccepted).isbn;
      expect(a.isbn10, '0140328726');
      final b = (parseManual('9791032305690') as IsbnAccepted).isbn;
      expect(b.isbn10, isNull);
    });

    test('igualdade por valor (chave canônica)', () {
      final a = (parseManual('0140328726') as IsbnAccepted).isbn;
      final b = (validateScannedEan13('9780140328721') as IsbnAccepted).isbn;
      expect(a, b);
      expect({a, b}.length, 1);
    });
  });

  group('languageHintFromIsbn', () {
    String? hint(String ean12) {
      final r = parseManual('$ean12${_check(ean12)}') as IsbnAccepted;
      return languageHintFromIsbn(r.isbn);
    }

    test('grupos principais', () {
      expect(hint('978850000000'), 'pt'); // 978-85 Brasil
      expect(hint('978650000000'), 'pt'); // 978-65 Brasil
      expect(hint('978989000000'), 'pt'); // 978-989 Portugal
      expect(hint('978200000000'), 'fr');
      expect(hint('978300000000'), 'de');
      expect(hint('978840000000'), 'es');
      expect(hint('978000000000'), 'en');
      expect(hint('978100000000'), 'en');
      expect(hint('979100000000'), 'fr');
      expect(hint('979800000000'), 'en');
    });

    test('grupo desconhecido não inventa idioma', () {
      expect(hint('978900000000'), isNull);
    });
  });
}

/// Dígito verificador EAN-13 como string, para montar vetores nos testes.
String _check(String first12) => ean13CheckDigit(first12).toString();
