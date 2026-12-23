import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../services/lock.dart';
import 'widgets.dart';

export 'package:image_picker/image_picker.dart' show ImageSource, XFile;

/// Foto da câmera ou da galeria; `null` se a pessoa desistiu ou se o Android não
/// deixou (nesse caso já explica o motivo). A trava do app não fecha na volta.
Future<XFile?> pickPhoto(BuildContext context, ImageSource src, {double maxSide = 2400}) async {
  try {
    return await LockGate.whileExternal(
        () => ImagePicker().pickImage(source: src, maxWidth: maxSide, maxHeight: maxSide, imageQuality: 92));
  } on PlatformException catch (e) {
    if (context.mounted) {
      toast(
          context,
          e.code == 'camera_access_denied'
              ? 'Sem permissão para a câmera. Libere nas configurações do Android.'
              : 'Não foi possível abrir ${src == ImageSource.camera ? 'a câmera' : 'a galeria'}.');
    }
    return null;
  }
}
