import 'package:isbn_core/isbn_core.dart';
import 'package:test/test.dart';

const _a = '9780140328721';
const _b = '9788535914849';

final _t0 = DateTime(2026, 1, 1, 12);
DateTime _at(int ms) => _t0.add(Duration(milliseconds: ms));

void main() {
  test('uma leitura isolada só gera progresso', () {
    final s = ScanSession(now: _t0);
    final e = s.onFrame(_at(0), [const RawDetection(_a)]);
    expect(e, isA<ScanProgress>());
    expect((e as ScanProgress).count, 1);
  });

  test('duas leituras iguais na janela aceitam', () {
    final s = ScanSession(now: _t0);
    s.onFrame(_at(0), [const RawDetection(_a)]);
    final e = s.onFrame(_at(250), [const RawDetection(_a)]);
    expect(e, isA<ScanAccepted>());
    expect((e as ScanAccepted).isbn.value, _a);
  });

  test('duas leituras fora da janela de 1 s não aceitam', () {
    final s = ScanSession(now: _t0);
    s.onFrame(_at(0), [const RawDetection(_a)]);
    final e = s.onFrame(_at(1500), [const RawDetection(_a)]);
    expect(e, isA<ScanProgress>());
    expect((e as ScanProgress).count, 1);
  });

  test('valores diferentes alternados não aceitam nenhum antes do consenso', () {
    final s = ScanSession(now: _t0);
    expect(s.onFrame(_at(0), [const RawDetection(_a)]), isA<ScanProgress>());
    expect(s.onFrame(_at(250), [const RawDetection(_b)]), isA<ScanProgress>());
    // a segunda leitura de A dentro da janela ainda conta (contador por valor)
    expect(s.onFrame(_at(500), [const RawDetection(_a)]), isA<ScanAccepted>());
  });

  test('dois ISBNs com consenso na mesma captura → ambíguo', () {
    final s = ScanSession(now: _t0);
    s.onFrame(_at(0), [const RawDetection(_a), const RawDetection(_b)]);
    final e = s.onFrame(_at(250), [const RawDetection(_a), const RawDetection(_b)]);
    expect(e, isA<ScanAmbiguous>());
    expect((e as ScanAmbiguous).isbns.length, 2);
  });

  test('código que não é ISBN gera feedback limitado a 1/s', () {
    final s = ScanSession(now: _t0);
    const upc = RawDetection('7891000100103');
    expect(s.onFrame(_at(0), [upc]), isA<ScanRejected>());
    expect(s.onFrame(_at(250), [upc]), isNull);
    expect(s.onFrame(_at(700), [upc]), isNull);
    expect(s.onFrame(_at(1100), [upc]), isA<ScanRejected>());
  });

  test('cancelar impõe cooldown de 3 s só para o mesmo ISBN', () {
    final s = ScanSession(now: _t0);
    s.onFrame(_at(0), [const RawDetection(_a)]);
    final acc = s.onFrame(_at(250), [const RawDetection(_a)]) as ScanAccepted;
    s.cancelAccepted(acc.isbn, _at(300));
    // dentro do cooldown: ignorado
    expect(s.onFrame(_at(1000), [const RawDetection(_a)]), isNull);
    expect(s.onFrame(_at(1250), [const RawDetection(_a)]), isNull);
    // outro livro continua funcionando
    s.onFrame(_at(1300), [const RawDetection(_b)]);
    expect(s.onFrame(_at(1500), [const RawDetection(_b)]), isA<ScanAccepted>());
    // após o cooldown, volta a aceitar
    s.onFrame(_at(3400), [const RawDetection(_a)]);
    expect(s.onFrame(_at(3600), [const RawDetection(_a)]), isA<ScanAccepted>());
  });

  test('dica por tempo: ~8 s sem aceitar', () {
    final s = ScanSession(now: _t0);
    expect(s.shouldShowHint(_at(7999)), isFalse);
    expect(s.shouldShowHint(_at(8000)), isTrue);
    s.onFrame(_at(8100), [const RawDetection(_a)]);
    s.onFrame(_at(8300), [const RawDetection(_a)]); // aceita → zera a base
    expect(s.shouldShowHint(_at(9000)), isFalse);
    expect(s.shouldShowHint(_at(16400)), isTrue);
  });
}
