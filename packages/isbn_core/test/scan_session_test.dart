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

  test('aparelho lento: uma leitura a cada 1,5 s ainda confirma', () {
    // Regressão: com a janela de 1 s o contador zerava a cada quadro e a tela
    // ficava em "Segure firme…" para sempre.
    final s = ScanSession(now: _t0);
    expect(s.onFrame(_at(0), [const RawDetection(_a)]), isA<ScanProgress>());
    expect(s.onFrame(_at(1500), [const RawDetection(_a)]), isA<ScanAccepted>());
  });

  test('duas leituras fora da janela não se somam', () {
    final s = ScanSession(now: _t0);
    s.onFrame(_at(0), [const RawDetection(_a)]);
    final e = s.onFrame(_at(4100), [const RawDetection(_a)]);
    expect(e, isA<ScanProgress>());
    expect((e as ScanProgress).count, 1);
  });

  test('leitura única sem contradição conclui sozinha', () {
    final s = ScanSession(now: _t0);
    s.onFrame(_at(0), [const RawDetection(_a)]);
    expect(s.isReading(_at(500)), isTrue);
    expect(s.onTick(_at(1100)), isNull, reason: 'ainda espera um segundo quadro');
    final e = s.onTick(_at(1200));
    expect(e, isA<ScanAccepted>());
    expect((e as ScanAccepted).isbn.value, _a);
    expect(s.onTick(_at(1400)), isNull, reason: 'aceita uma vez só');
    expect(s.isReading(_at(1400)), isFalse);
  });

  test('leituras diferentes em conflito não concluem por tempo', () {
    final s = ScanSession(now: _t0);
    s.onFrame(_at(0), [const RawDetection(_a)]);
    s.onFrame(_at(300), [const RawDetection(_b)]);
    expect(s.onTick(_at(1500)), isNull);
    expect(s.onTick(_at(3000)), isNull);
    // o conflito expira com a janela: a tela volta a "procurando"
    expect(s.isReading(_at(4400)), isFalse);
    expect(s.onTick(_at(4400)), isNull);
  });

  test('o mesmo código duas vezes no mesmo quadro é uma leitura só', () {
    final s = ScanSession(now: _t0);
    final e = s.onFrame(_at(0), [const RawDetection(_a), const RawDetection(_a)]);
    expect(e, isA<ScanProgress>());
    expect((e as ScanProgress).count, 1);
  });

  test('em série: ignora o livro enquanto está no quadro e o aceita se voltar', () {
    final s = ScanSession(now: _t0);
    s.onFrame(_at(0), [const RawDetection(_a)]);
    final acc = s.onFrame(_at(200), [const RawDetection(_a)]) as ScanAccepted;
    s.hold(acc.isbn, _at(200));
    for (var t = 400; t <= 6000; t += 400) {
      expect(s.onFrame(_at(t), [const RawDetection(_a)]), isNull, reason: '$t ms');
      expect(s.onTick(_at(t + 50)), isNull);
    }
    // o próximo livro entra normalmente, mesmo com o anterior ainda visível
    s.onFrame(_at(6100), [const RawDetection(_a), const RawDetection(_b)]);
    final next = s.onFrame(_at(6300), [const RawDetection(_a), const RawDetection(_b)]);
    expect(next, isA<ScanAccepted>());
    expect((next as ScanAccepted).isbn.value, _b);
    // saiu do quadro por mais de 2,5 s → volta a contar
    s.onFrame(_at(9000), [const RawDetection(_a)]);
    expect(s.onFrame(_at(9200), [const RawDetection(_a)]), isA<ScanAccepted>());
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

  test('aparelho lento: o livro tratado não volta só porque a próxima leitura demorou', () {
    final s = ScanSession(now: _at(0));
    s.onFrame(_at(0), [const RawDetection(_b)]);
    final acc = s.onFrame(_at(3000), [const RawDetection(_b)]) as ScanAccepted; // uma leitura a cada 3 s
    s.hold(acc.isbn, _at(6000)); // a câmera reabriu agora
    expect(s.onFrame(_at(11000), [const RawDetection(_b)]), isNull, reason: 'a primeira leitura depois de reabrir demora mais');
    expect(s.onFrame(_at(14000), [const RawDetection(_b)]), isNull);
    // Dez segundos sem ele: saiu mesmo.
    s.onTick(_at(24500));
    expect(s.onFrame(_at(24600), [const RawDetection(_b)]), isA<ScanProgress>());
  });

  test('aparelho rápido: volta a valer 2,5 s depois de sair do quadro', () {
    final s = ScanSession(now: _at(0));
    s.onFrame(_at(0), [const RawDetection(_b)]);
    final acc = s.onFrame(_at(100), [const RawDetection(_b)]) as ScanAccepted;
    s.hold(acc.isbn, _at(200));
    for (var t = 300; t <= 1500; t += 100) {
      expect(s.onFrame(_at(t), [const RawDetection(_b)]), isNull);
    }
    expect(s.release, const Duration(milliseconds: 2500));
    expect(s.onFrame(_at(4100), [const RawDetection(_b)]), isA<ScanProgress>());
  });

  test('livro já tratado que fica na frente: não é relido, e dá para saber há quanto tempo', () {
    final s = ScanSession(now: _t0);
    s.onFrame(_at(0), [const RawDetection(_a)]);
    final acc = s.onFrame(_at(250), [const RawDetection(_a)]) as ScanAccepted;
    s.hold(acc.isbn, _at(300));
    for (var ms = 500; ms <= 9500; ms += 500) {
      expect(s.onFrame(_at(ms), [const RawDetection(_a)]), isNull, reason: '$ms ms');
      expect(s.onTick(_at(ms + 100)), isNull);
    }
    expect(s.stillThere(_at(9600)), const Duration(milliseconds: 9200));
    // outro livro, ao lado, continua valendo
    s.onFrame(_at(9700), [const RawDetection(_b)]);
    expect(s.onFrame(_at(9900), [const RawDetection(_b)]), isA<ScanAccepted>());
    // saiu do quadro e voltou
    expect(s.stillThere(_at(12100)), Duration.zero);
    s.onFrame(_at(12200), [const RawDetection(_a)]);
    expect(s.onFrame(_at(12400), [const RawDetection(_a)]), isA<ScanAccepted>());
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

  test('livro já lido parado na frente da câmera não é falha de leitura', () {
    final s = ScanSession(now: _t0);
    s.onFrame(_at(100), [const RawDetection(_a)]);
    final ev = s.onFrame(_at(300), [const RawDetection(_a)]);
    s.hold((ev! as ScanAccepted).isbn, _at(400));
    for (var ms = 600; ms <= 20000; ms += 400) {
      s.onFrame(_at(ms), [const RawDetection(_a)]);
      expect(s.shouldShowHint(_at(ms)), isFalse, reason: '$ms ms');
    }
    expect(s.shouldShowHint(_at(27000)), isFalse); // saiu do quadro há 7 s
    expect(s.shouldShowHint(_at(28100)), isTrue);
  });

  test('o relógio da dica recomeça quando a câmera abre', () {
    final s = ScanSession(now: _t0);
    s.restartHint(_at(20000)); // 20 s no pedido de permissão
    expect(s.shouldShowHint(_at(21000)), isFalse);
    expect(s.shouldShowHint(_at(28000)), isTrue);
  });
}
