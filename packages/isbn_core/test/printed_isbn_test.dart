import 'package:isbn_core/isbn_core.dart';
import 'package:test/test.dart';

List<String> find(String t) => [for (final i in findPrintedIsbns(t)) i.value];

void main() {
  test('página de créditos: ISBN-10 antigo, com hífens, vira 13', () {
    expect(find('''
© 1999 by Fulano
Direitos reservados
ISBN 85-359-1484-6
1. Romance brasileiro I. Título'''), ['9788535914849']);
  });

  test('ISBN-13 com travessão tipográfico, rótulo colado e na linha de baixo', () {
    expect(find('ISBN 978–85–359–1484–9'), ['9788535914849']);
    expect(find('ISBN: 9788535914849'), ['9788535914849']);
    expect(find('ISBN-13: 978 85 359 1484 9'), ['9788535914849']);
    expect(find('ISBN\n978-85-359-1484-9'), ['9788535914849']);
  });

  test('letras que a câmera troca por números, só depois do rótulo', () {
    expect(find('ISBN 97B-85-359-I484-9'), ['9788535914849']);
    expect(find('1SBN 978-85-359-1484-9'), ['9788535914849']);
    expect(find('código 97B-85-359-I484-9'), isEmpty);
  });

  test('sem rótulo: 978/979 inteiro ou ISBN-10 em quatro blocos', () {
    expect(find('9 788535 914849\n978-2-07-036002-4'), ['9782070360024']);
    expect(find('impresso no Brasil 85-359-1484-6 tiragem'), ['9788535914849']);
    expect(find('tel. 11-3707-3500 cep 04532-002'), isEmpty);
  });

  test('dígito verificador errado não vira livro', () {
    expect(find('ISBN 978-85-359-1484-8'), isEmpty);
    expect(find('ISBN 85-359-1484-5'), isEmpty);
  });

  test('X no fim e vários volumes, na ordem, sem repetir', () {
    expect(find('ISBN 0-8044-2957-X'), ['9780804429573']);
    expect(find('ISBN 978-3-518-18827-9 (Bd. 1)\nISBN 978-2-07-036002-4 (e-book)\n9783518188279'),
        ['9783518188279', '9782070360024']);
  });

  test('ISSN, partitura e texto comum ficam de fora', () {
    expect(find('ISSN 0102-3306'), isEmpty);
    expect(find('ISBN em catalogação'), isEmpty);
    expect(find('isbndb'), isEmpty);
  });
}
