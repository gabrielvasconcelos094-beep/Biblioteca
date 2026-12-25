import 'io.dart';

/// Pasta que fica guardada (IndexedDB).
Future<Directory> getApplicationDocumentsDirectory() async => Directory(Disk.root);

/// Pasta que some ao fechar (memória).
Future<Directory> getTemporaryDirectory() async => Directory(Disk.temporary);
