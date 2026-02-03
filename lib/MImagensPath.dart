import 'dart:io';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

Future<String> saveAssetImageToStorage(String assetPath, String fileName) async {
  final byteData = await rootBundle.load(assetPath);
  final buffer = byteData.buffer;
  
  final directory = await getApplicationDocumentsDirectory(); // Pega a pasta do app
  final filePath = '${directory.path}/$fileName';
  final file = File(filePath);

  await file.writeAsBytes(
    buffer.asUint8List(byteData.offsetInBytes, byteData.lengthInBytes),
    flush: true,
  );

  return filePath;
}
