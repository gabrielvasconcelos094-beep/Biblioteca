/// Como um livro está posto na prateleira. O comum é em pé; deitar é um ajuste que se
/// faz à mão, depois de a prateleira estar em ordem.
enum Pose {
  /// Em pé, lombada para fora.
  v('V', 'Em pé'),

  /// Deitado, numa pilha ao lado dos que estão em pé.
  h('H', 'Deitado ao lado'),

  /// Deitado em cima dos que estão em pé.
  hv('HV', 'Deitado em cima');

  final String sign, label;
  const Pose(this.sign, this.label);

  static Pose of(String? stored) => switch (stored) { 'h' => h, 'hv' => hv, _ => v };

  /// O que se grava: em pé é nada.
  String? get stored => this == v ? null : name;
}

/// Um trecho da prateleira: livros em pé, uma pilha de deitados, ou em pé com uma pilha
/// em cima. Os números são os lugares na ordem da prateleira; a pilha vem de baixo para cima.
class ShelfBlock {
  final List<int> standing, pile;
  const ShelfBlock(this.standing, this.pile);

  /// Só deitados, direto na tábua.
  bool get lying => standing.isEmpty;
}

/// Divide a prateleira em trechos. Em cima só se deita havendo sobre o quê: sem ninguém
/// em pé antes, a pilha fica na tábua.
List<ShelfBlock> shelfBlocks(List<Pose> poses) {
  final out = <ShelfBlock>[];
  for (final (i, x) in poses.indexed) {
    final last = out.lastOrNull;
    switch (x) {
      case Pose.v when last != null && last.pile.isEmpty:
        last.standing.add(i);
      case Pose.v:
        out.add(ShelfBlock([i], []));
      case Pose.h when last != null && last.lying:
        last.pile.add(i);
      case Pose.hv when last != null:
        last.pile.add(i);
      case Pose.h || Pose.hv:
        out.add(ShelfBlock([], [i]));
    }
  }
  return out;
}

/// O nome de cada lugar. Enquanto todos estão em pé, só o número: 07. Havendo algum
/// deitado, cada jeito conta à parte: V07, H02, HV01.
List<String> spotNames(List<Pose> poses) {
  String two(int n) => n.toString().padLeft(2, '0');
  if (poses.every((x) => x == Pose.v)) return [for (var i = 1; i <= poses.length; i++) two(i)];
  final n = <Pose, int>{};
  return [for (final x in poses) '${x.sign}${two(n.update(x, (c) => c + 1, ifAbsent: () => 1))}'];
}
