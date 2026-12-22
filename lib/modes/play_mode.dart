import '../l10n/lang.dart';
import 'package:flutter/material.dart';

import '../app/config.dart';

/// Ana ekrandaki "Mod" seçimi. Normal ve gizemli açık artırmadır; diğer
/// ikisi tek kişilik modlardır ve aynı kategorilerle oynanır.
enum PlayMode {
  normal('KUR VE OYNA', 'Kur ve oyna · uyum ve karşılaşma sayılır', Icons.groups_rounded),
  mystery('GİZEMLİ KUR VE OYNA', 'Kur ve oyna · yalnızca ipucu görünür', Icons.help_outline_rounded),
  table('NORMAL', 'Açık artırma · uyum aranmaz, seçenekler açık', Icons.visibility_rounded),
  tableMystery('GİZEMLİ', 'Açık artırma · uyum aranmaz, yalnızca ipucu', Icons.help_outline_rounded),
  rank('1\'DEN 10\'A', 'Tek kişilik · 10 seçeneği sırala', Icons.format_list_numbered_rounded),
  versus('O MU BU MU', 'Tek kişilik · eleme turnuvası', Icons.compare_arrows_rounded),
  common('ORTAK OYUNCU', 'Online, bot ya da aynı telefon · iki takımda da oynayanı ilk bul', Icons.sports_soccer_rounded);

  const PlayMode(this._label, this._desc, this.icon);
  final String _label, _desc;
  String get label => L(_label);
  String get desc => L(_desc);
  final IconData icon;

  /// Açık artırma olmayan modlar (ORTAK OYUNCU iki kişiyle de oynanır).
  bool get solo => this == rank || this == versus || this == common;
  bool get isMystery => this == mystery || this == tableMystery;
  bool get isTable => this == table || this == tableMystery;
  /// Uyum ve maç yok, sonuç doğrudan yapay zekâdan (NORMAL / GİZEMLİ).
  /// Tablo ya da liste görünümü yalnız görünüştür, maç içinde değiştirilir.
  bool get isList => isTable;
}

/// Seçili tek kişilik mod (null = açık artırma; normal/gizemli ayrımı
/// oyun kurulumundaki `mystery` ayarında durur).
class SoloModeSetting {
  static const _key = 'solo_mode';
  static PlayMode? get value => switch (AppSettings.instance.prefs.getString(_key)) {
    'rank' => PlayMode.rank,
    'versus' => PlayMode.versus,
    'common' => PlayMode.common,
    _ => null,
  };
  static set value(PlayMode? m) {
    final p = AppSettings.instance.prefs;
    if (m == null || !m.solo) {
      p.remove(_key);
    } else {
      p.setString(_key, m.name);
    }
  }
}
