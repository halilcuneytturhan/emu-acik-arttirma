import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_screen_recording/flutter_screen_recording.dart';

import '../app/config.dart';

/// Kayıt sırasında işaretlenen heyecanlı an.
class Highlight {
  const Highlight(this.at, this.label);
  final Duration at;
  final String label;
}

/// Yayıncı modu: yayına uygun ekran, kamera baloncuğu, oyun içi kayıt.
///
/// Ayarlar cihazda saklanır. Kayıt ReplayKit (iOS) / MediaProjection
/// (Android) ile alınır; kamera baloncuğu uygulamanın içinde çizildiği için
/// kayda kendiliğinden girer.
class Streamer extends ChangeNotifier {
  Streamer._();
  static final instance = Streamer._();

  static const _kOn = 'streamer_on', _kCam = 'streamer_cam', _kQr = 'streamer_qr';
  static const _kCx = 'streamer_cx', _kCy = 'streamer_cy';

  get _p => AppSettings.instance.prefs;

  bool get enabled => _p.getBool(_kOn) ?? false;
  set enabled(bool v) {
    _p.setBool(_kOn, v);
    notifyListeners();
  }

  /// Ön kamera baloncuğu açık mı (kapalıysa yalnızca "KAMERA" yeri ayrılır,
  /// yayıncı kendi yüz kamerasını OBS vb. ile oraya koyar).
  bool get camera => _p.getBool(_kCam) ?? false;
  set camera(bool v) {
    _p.setBool(_kCam, v);
    notifyListeners();
  }

  /// Köşede logo ve QR.
  bool get showQr => _p.getBool(_kQr) ?? true;
  set showQr(bool v) {
    _p.setBool(_kQr, v);
    notifyListeners();
  }

  /// Kamera baloncuğunun yeri (ekrana göre 0..1).
  Offset get cameraPos => Offset(_p.getDouble(_kCx) ?? 0.78, _p.getDouble(_kCy) ?? 0.2);
  set cameraPos(Offset o) {
    _p.setDouble(_kCx, o.dx.clamp(0.0, 1.0));
    _p.setDouble(_kCy, o.dy.clamp(0.0, 1.0));
    notifyListeners();
  }

  /// Oda kodları ve kişisel bilgiler gizlensin mi?
  bool get hideCodes => enabled;

  // ---- kayıt ----
  DateTime? _recStart;
  final highlights = <Highlight>[];
  bool get recording => _recStart != null;
  Duration get recordElapsed => _recStart == null ? Duration.zero : DateTime.now().difference(_recStart!);

  /// Kapanış kartı (kayıt bitmeden önce "Sen de oyna" ekranı) görünür mü?
  final outro = ValueNotifier(false);

  Future<String?> startRecording() async {
    if (recording) return null;
    highlights.clear();
    try {
      final ok = await FlutterScreenRecording.startRecordScreenAndAudio(
        'emu_${DateTime.now().millisecondsSinceEpoch}',
        titleNotification: 'EMU Açık Artırma',
        messageNotification: 'Yayıncı modu kaydı sürüyor',
      );
      if (!ok) return 'Kayıt başlatılamadı. Ekran kaydı iznini kontrol et.';
    } catch (e) {
      return 'Bu cihazda ekran kaydı desteklenmiyor.';
    }
    _recStart = DateTime.now();
    notifyListeners();
    return null;
  }

  /// Kaydı bitirir; önce 2.5 sn kapanış kartı gösterilir (videoya girer).
  Future<String?> stopRecording() async {
    if (!recording) return null;
    outro.value = true;
    await Future<void>.delayed(const Duration(milliseconds: 2500));
    outro.value = false;
    String path = '';
    try {
      path = await FlutterScreenRecording.stopRecordScreen;
    } catch (_) {}
    _recStart = null;
    notifyListeners();
    return path.isNotEmpty && File(path).existsSync() ? path : null;
  }

  /// Heyecanlı anı işaretler (kayıt sürüyorsa).
  void mark(String label) {
    if (!recording) return;
    highlights.add(Highlight(recordElapsed, label));
    notifyListeners();
  }

  @visibleForTesting
  void debugReset() {
    _recStart = null;
    highlights.clear();
  }
}

String fmtDuration(Duration d) =>
    '${d.inMinutes.toString().padLeft(2, '0')}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';
