import 'dart:io' show Platform;

bool get inFlutterTest => Platform.environment.containsKey('FLUTTER_TEST');
