// Fontes reais para as capturas (VISUAL=1). Sem isso o flutter_test desenha
// tudo com a fonte de blocos (Ahem).
import 'dart:io';

import 'package:biblioteca/core/theme.dart';
import 'package:flutter/services.dart';

/// O executável dos testes mora em `<cache>/artifacts/engine/<plataforma>/`.
final _material = '${File(Platform.resolvedExecutable).parent.parent.parent.path}/material_fonts';

Future<void> _font(String family, List<String> files) async {
  final l = FontLoader(family);
  for (final f in files) {
    l.addFont(File(f).readAsBytes().then((b) => ByteData.view(b.buffer)));
  }
  await l.load();
}

Future<void> loadVisualFonts() async {
  await _font('Roboto', ['$_material/Roboto-Regular.ttf', '$_material/Roboto-Medium.ttf', '$_material/Roboto-Bold.ttf']);
  await _font('MaterialIcons', ['$_material/MaterialIcons-Regular.otf']);
  await _font(kSerifFamily, [
    'assets/fonts/Literata-Regular.ttf',
    'assets/fonts/Literata-SemiBold.ttf',
    'assets/fonts/Literata-Bold.ttf',
    'assets/fonts/Literata-Italic.ttf',
  ]);
  await _font('emoji', ['/usr/share/fonts/truetype/noto/NotoColorEmoji.ttf']);
  // No Android, 'monospace' é a fonte mono do sistema; aqui, a DejaVu.
  await _font('monospace', [
    '/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf',
    '/usr/share/fonts/truetype/dejavu/DejaVuSansMono-Bold.ttf',
  ]);
}
