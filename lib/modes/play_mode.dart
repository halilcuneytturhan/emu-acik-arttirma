import '../l10n/lang.dart';
import 'package:flutter/material.dart';

import '../app/config.dart';

/// Ana ekrandaki "Mod" seçimi. Normal ve gizemli açık artırmadır; diğer
/// ikisi tek kişilik modlardır ve aynı kategorilerle oynanır.
enum PlayMode {
  normal('KADRO', 'Kadro kur · uyum ve maç sayılır', Icons.groups_rounded),
  mystery('GİZEMLİ KADRO', 'Kadro kur · yalnızca ipucu görünür', Icons.help_outline_rounded),
  list('LİSTE', 'Liste görünümü · seçenekler açık', Icons.edit_rounded),
  listMystery('GİZEMLİ LİSTE', 'Liste görünümü · yalnızca ipucu görünür', Icons.help_outline_rounded),
  table('NORMAL', 'Açık artırma · uyum aranmaz, seçenekler açık', Icons.visibility_rounded),
  tableMystery('GİZEMLİ', 'Açık artırma · uyum aranmaz, yalnızca ipucu', Icons.help_outline_rounded),
  rank('1\'DEN 10\'A', 'Tek kişilik · 10 seçeneği sırala', Icons.format_list_numbered_rounded),
  versus('O MU BU MU', 'Tek kişilik · eleme turnuvası', Icons.compare_arrows_rounded);

  const PlayMode(this._label, this._desc, this.icon);
  final String _label, _desc;
  String get label => L(_label);
  String get desc => L(_desc);
  final IconData icon;

  bool get solo => this == rank || this == versus;
  bool get isMystery => this == mystery || this == listMystery || this == tableMystery;
  bool get isTable => this == table || this == tableMystery;
  bool get isList => this == list || this == listMystery || isTable;
}

/// Seçili tek kişilik mod (null = açık artırma; normal/gizemli ayrımı
/// oyun kurulumundaki `mystery` ayarında durur).
class SoloModeSetting {
  static const _key = 'solo_mode';
  static PlayMode? get value => switch (AppSettings.instance.prefs.getString(_key)) {
    'rank' => PlayMode.rank,
    'versus' => PlayMode.versus,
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
