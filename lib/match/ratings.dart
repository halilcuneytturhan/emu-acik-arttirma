import '../core/models.dart';
import '../l10n/lang.dart';

/// Sporcu reytingleri: genel puan (0-99) ve üç özellik.
///
/// Aktif sporcular [ratingSeason] sezonundaki güncel hâline göre, bırakmış
/// olanlar en iyi dönemine (zirve) göre puanlanır. Puanlar EMU'nun kendi
/// değerlendirmesidir; hiçbir oyunun ya da sitenin veritabanından alınmadı.
/// Yeni sezonda [_football], [_basketball] ve [_volleyball] satırları
/// güncellenir. Hakemin/jürinin 1-10 ölçüt puanlarını etkilemez.
///
/// Diğer dallarda (dövüş, atletizm, yüzme…) üç özellik katalogdaki 1-10
/// puanlarından hesaplanır.
const ratingSeason = '2026-27';

class Rating {
  const Rating(this.overall, this.labels, this.values, {this.peak = false, this.season = false});
  final int overall;
  final List<String> labels;
  final List<int> values;

  /// Bırakmış sporcu: zirve dönemi.
  final bool peak;

  /// Elle değerlendirildi (sezona ya da zirve dönemine bağlı); değilse
  /// katalog puanından hesaplandı.
  final bool season;

  String get seasonLabel => peak ? L('Zirve dönemi') : ratingSeason;

  /// 'HIZ 88 · ŞUT 90 · GÜÇ 89'
  String get line => [for (var i = 0; i < values.length; i++) '${L(labels[i])} ${values[i]}'].join(' · ');

  int value(String label, [int or = 70]) {
    final i = labels.indexOf(label);
    return i < 0 ? or : values[i];
  }

  static final _cache = <String, Rating?>{};

  /// Spor kartının reytingi; spor kartı değilse null.
  static Rating? of(Item? it) => it == null ? null : _cache.putIfAbsent(it.id, () => _make(it));

  static Rating? _make(Item it) {
    final cat = it.categoryId;
    if (_footballCats.contains(cat)) {
      final gk = isKeeper(it);
      final labels = gk ? const ['REFLEKS', 'AYAK', 'GÜÇ'] : const ['HIZ', 'ŞUT', 'GÜÇ'];
      final row = _find(_football, it, peakFirst: cat.contains('legends') || cat == 'top_scorers' || cat == 'goalkeepers');
      if (row != null) return Rating(row.$1[0], labels, row.$1.sublist(1), peak: row.$2, season: true);
      final s = it.scores;
      final q = s['quality'] ?? s['potential'] ?? s['goals'] ?? s['saves'] ?? 7;
      final ovr = (41.5 + 4.2 * q + 0.8 * (s['form'] ?? q)).round();
      final atk = s['attack'] ?? q, def = s['defense'] ?? 4;
      return Rating(ovr, labels, gk ? [ovr + 1, ovr - 12, ovr - 2] : [ovr, to99(atk) - 4, to99((def + 14) ~/ 3)]);
    }
    if (cat == 'basketball_stars' || cat == 'volleyball_stars') {
      final volley = cat == 'volleyball_stars';
      final row = _find(volley ? _volleyball : _basketball, it, peakFirst: false);
      if (row != null) return Rating(row.$1[0], volley ? const ['HIZ', 'SMAÇ', 'GÜÇ'] : const ['HIZ', 'ŞUT', 'GÜÇ'], row.$1.sublist(1), peak: row.$2, season: true);
    }
    if (!_scoreCats.contains(cat)) return null;
    final v = [for (final x in it.scores.values) to99(x)];
    if (v.isEmpty) return null;
    final mean = v.reduce((a, b) => a + b) / v.length, top = v.reduce((a, b) => a > b ? a : b);
    return Rating((mean * 0.6 + top * 0.4).round(), [for (final k in it.scores.keys) _keyLabels[k] ?? k.toUpperCase()], v);
  }

  static bool isKeeper(Item it) => it.role == 'GK' || it.categoryId == 'goalkeepers';

  static (List<int>, bool)? _find(Map<String, List<int>> t, Item it, {required bool peakFirst}) {
    final s = it.categoryId == 'club_squad' ? _slug(it.trName) : it.id.split('.').last;
    for (final k in peakFirst ? ['$s*', s] : [s, '$s*']) {
      final r = t[k];
      if (r != null) return (r, k.endsWith('*'));
    }
    return null;
  }

  static String _slug(String n) {
    const from = 'áàâäãåçćčéèêëğíìîïıñńóòôöõøśşšúùûüýžž', to = 'aaaaaaccceeeegiiiiinnoooooosssuuuuyzz';
    final b = StringBuffer();
    for (final ch in normalizeTr(n).split('')) {
      final i = from.indexOf(ch);
      b.write(i >= 0 ? to[i] : (RegExp(r'[a-z0-9]').hasMatch(ch) ? ch : '_'));
    }
    return b.toString().replaceAll(RegExp('_+'), '_').replaceAll(RegExp(r'^_|_$'), '');
  }

  static const _scale = [40, 40, 46, 52, 58, 64, 70, 77, 84, 90, 96];

  /// 1-10 ölçüt puanı → 99'luk reyting.
  static int to99(int s) => _scale[s.clamp(1, 10)];

  /// 99'luk reyting → maç motorlarının 1-10 ölçeği (ara değerli).
  static double to10(num r) {
    if (r <= _scale[1]) return 1;
    for (var i = 2; i <= 10; i++) {
      if (r <= _scale[i]) return i - 1 + (r - _scale[i - 1]) / (_scale[i] - _scale[i - 1]);
    }
    return 10;
  }
}

/// Tabloda kendi satırı var mı (testler için).
bool hasOwnRating(Item it) => Rating._find(
  it.categoryId == 'basketball_stars' ? _basketball : (it.categoryId == 'volleyball_stars' ? _volleyball : _football),
  it,
  peakFirst: false,
) != null;

const _footballCats = {'superlig_best', 'superlig_legends', 'world_best', 'football_legends', 'future_stars', 'top_scorers', 'goalkeepers', 'club_squad'};

const _scoreCats = {
  'basketball_stars', 'volleyball_stars', 'tennis_stars', 'motorsport_stars', 'combat_stars', 'boxing_stars', 'mma_stars', 'wrestling_stars', //
  'judo_stars', 'taekwondo_stars', 'athletics_stars', 'swimming_stars', 'fencing_stars', 'weightlifting_stars', 'gymnastics_stars', 'hockey_stars',
  'handball_stars', 'waterpolo_stars', 'ski_stars', 'skating_stars', 'archery_stars', 'cycling_stars', 'rowing_stars', 'curling_stars',
  // Sporcu olmayan spor kartları: tanımayan da gücüne bakıp alabilsin.
  'football_clubs', 'national_teams', 'coaches', 'olympic_sports',
};

const _keyLabels = {
  'guc': 'GÜÇ', 'teknik': 'TEKNİK', 'dayaniklilik': 'KONDİSYON', 'hiz': 'HIZ', 'ceviklik': 'ÇEVİKLİK', 'vurus': 'VURUŞ', //
  'hareket': 'HIZ', 'mental': 'MENTAL', 'zeka': 'ZEKÂ', 'sampiyonluk': 'TECRÜBE', 'hucum': 'ŞUT', 'atletizm': 'HIZ', 'savunma': 'SAVUNMA',
  'strength': 'GÜÇ', 'history': 'TARİH', 'fans': 'TARAFTAR', 'depth': 'KADRO', 'tactics': 'TAKTİK', 'trophies': 'KUPA', 'man': 'YÖNETİM', //
  'thrill': 'HEYECAN', 'skill': 'USTALIK', 'fame': 'POPÜLERLİK',
};

/// Oyuncu: [genel, hız, şut, güç] · Kaleci: [genel, refleks, ayak, güç].
/// Sonunda * olan satır zirve dönemidir.
const _football = <String, List<int>>{
  // Süper Lig
  'victor_osimhen': [90, 92, 90, 90],
  'rafael_leao': [85, 92, 81, 80],
  'leroy_sane': [82, 88, 81, 69],
  'ilkay_gundogan': [80, 60, 79, 70],
  'lucas_torreira': [82, 76, 70, 80],
  'mario_lemina': [77, 71, 67, 83],
  'baris_alper_yilmaz': [81, 91, 76, 85],
  'ugurcan_cakir': [84, 86, 68, 82],
  'romelu_lukaku': [80, 70, 84, 91],
  'n_golo_kante': [82, 76, 66, 77],
  'marco_asensio': [82, 76, 85, 66],
  'ederson': [85, 84, 94, 83],
  'nathan_ake': [80, 73, 45, 80],
  'mason_greenwood': [85, 86, 88, 73],
  'matteo_guendouzi': [80, 74, 70, 81],
  'milan_skriniar': [83, 74, 50, 87],
  'kerem_akturkoglu': [82, 87, 82, 70],
  'nelson_semedo': [77, 82, 62, 73],
  'dusan_vlahovic': [87, 78, 90, 86],
  'leandro_trossard': [82, 79, 83, 68],
  'orkun_kokcu': [84, 75, 83, 74],
  'wilfred_ndidi': [79, 71, 63, 85],
  'alexander_nubel': [79, 81, 74, 80],
  'abbosbek_fayzullaev': [77, 85, 72, 64],
  'davinson_sanchez': [81, 82, 42, 87],
  'wilfried_singo': [80, 87, 60, 86],
  'ismail_jakobs': [77, 88, 62, 75],
  'eren_elmali': [75, 84, 58, 74],
  'gabriel_sara': [83, 73, 81, 74],
  'yunus_akgun': [78, 82, 77, 66],
  'mauro_icardi': [80, 64, 87, 76],
  'mert_gunok': [80, 82, 66, 75],
  'jayden_oosterwolde': [78, 87, 52, 83],
  'caglar_soyuncu': [76, 73, 43, 80],
  'mert_muldur': [75, 81, 60, 72],
  'archie_brown': [76, 86, 62, 75],
  'ismail_yuksek': [78, 77, 64, 80],
  'dorgeles_nene': [77, 91, 74, 66],
  'emmanuel_agbadou': [78, 78, 42, 86],
  'tiago_djalo': [75, 78, 41, 80],
  'amir_murillo': [76, 81, 64, 77],
  'ridvan_yilmaz': [74, 81, 60, 68],
  'salih_ozcan': [76, 72, 64, 81],
  'vaclav_cerny': [77, 80, 77, 67],
  'ernest_poku': [77, 90, 73, 66],
  'oh_hyeon_gyu': [78, 81, 79, 83],
  // Süper Lig efsaneleri
  'mario_jardel*': [88, 72, 92, 82],
  'metin_oktay*': [91, 84, 94, 83],
  'lefter_kucukandonyadis*': [90, 88, 90, 72],
  'gheorghe_hagi*': [91, 81, 93, 72],
  'alex_de_souza*': [89, 71, 90, 68],
  'tanju_colak*': [88, 82, 91, 76],
  'rustu_recber*': [89, 92, 64, 85],
  'volkan_demirel*': [84, 86, 63, 86],
  'bulent_korkmaz*': [86, 74, 50, 90],
  'alpay_ozalan*': [83, 75, 48, 88],
  'ogun_temizkanoglu*': [83, 74, 72, 82],
  'tugay_kerimoglu*': [85, 72, 80, 78],
  'emre_belozoglu*': [85, 80, 80, 77],
  'sergen_yalcin*': [87, 76, 87, 71],
  'arif_erdem*': [82, 88, 81, 70],
  'feyyaz_ucar*': [83, 81, 86, 74],
  'senol_gunes*': [83, 85, 58, 80],
  'ridvan_dilmen*': [86, 93, 82, 65],
  'pierre_van_hooijdonk*': [85, 70, 90, 86],
  'gheorghe_popescu*': [87, 73, 73, 84],
  'hami_mandirali*': [85, 81, 92, 79],
  'oguz_cetin*': [83, 71, 80, 74],
  'hakan_sukur*': [90, 82, 91, 87],
  'claudio_taffarel*': [88, 90, 66, 81],
  'harald_schumacher*': [86, 88, 60, 87],
  'fernando_muslera*': [87, 89, 72, 83],
  'engin_ipekoglu*': [79, 81, 56, 78],
  'fatih_akyel*': [81, 84, 64, 78],
  'hakan_unsal*': [82, 83, 74, 77],
  'servet_cetin*': [80, 68, 52, 91],
  'riza_calimbay*': [82, 81, 66, 84],
  'okan_buruk*': [82, 82, 76, 72],
  'selcuk_inan*': [84, 71, 84, 73],
  'wesley_sneijder*': [90, 78, 92, 72],
  'umit_karan*': [79, 78, 82, 78],
  'recep_cetin*': [78, 76, 50, 83],
  // Dünya
  'kylian_mbappe': [92, 97, 92, 78],
  'erling_haaland': [92, 88, 94, 91],
  'mohamed_salah': [85, 86, 87, 74],
  'vinicius_junior': [87, 94, 83, 70],
  'jude_bellingham': [90, 81, 86, 85],
  'rodri': [88, 66, 80, 86],
  'lamine_yamal': [93, 91, 88, 62],
  'harry_kane': [93, 70, 96, 84],
  'kevin_de_bruyne': [84, 66, 88, 74],
  'virgil_van_dijk': [87, 75, 60, 91],
  'william_saliba': [88, 82, 45, 86],
  'achraf_hakimi': [90, 92, 77, 80],
  'thibaut_courtois': [90, 92, 76, 87],
  'alisson_becker': [88, 89, 88, 86],
  'gianluigi_donnarumma': [90, 93, 68, 90],
  'florian_wirtz': [87, 80, 83, 69],
  'jamal_musiala': [87, 85, 82, 66],
  'pedri': [91, 78, 76, 71],
  'bukayo_saka': [87, 86, 84, 73],
  'lautaro_martinez': [88, 83, 89, 85],
  'federico_valverde': [88, 89, 84, 85],
  'ruben_dias': [87, 67, 42, 88],
  'declan_rice': [89, 77, 79, 86],
  'ousmane_dembele': [91, 93, 88, 65],
  'jan_oblak': [87, 89, 67, 85],
  'mike_maignan': [88, 90, 85, 87],
  'emiliano_martinez': [86, 88, 72, 87],
  'marquinhos': [86, 77, 48, 80],
  'antonio_rudiger': [84, 80, 52, 89],
  'alessandro_bastoni': [87, 76, 48, 84],
  'trent_alexander_arnold': [85, 77, 81, 71],
  'theo_hernandez': [82, 90, 74, 82],
  'alphonso_davies': [83, 94, 66, 77],
  'joshua_kimmich': [87, 70, 76, 76],
  'martin_degaard': [86, 75, 81, 66],
  'bruno_fernandes': [88, 71, 87, 76],
  'robert_lewandowski': [84, 64, 89, 79],
  'khvicha_kvaratskhelia': [89, 88, 85, 77],
  // Efsaneler
  'pele*': [97, 94, 96, 82],
  'diego_maradona*': [97, 92, 92, 78],
  'lionel_messi': [86, 68, 88, 63],
  'lionel_messi*': [98, 90, 95, 70],
  'cristiano_ronaldo': [81, 66, 87, 76],
  'cristiano_ronaldo*': [97, 94, 96, 86],
  'johan_cruyff*': [95, 91, 91, 72],
  'franz_beckenbauer*': [94, 77, 74, 83],
  'zinedine_zidane*': [95, 80, 88, 85],
  'ronaldo_nazario*': [96, 96, 95, 83],
  'paolo_maldini*': [94, 85, 55, 87],
  'lev_yashin*': [94, 95, 66, 91],
  'gianluigi_buffon*': [93, 94, 67, 89],
  'ronaldinho*': [94, 90, 88, 80],
  'andres_iniesta*': [92, 81, 78, 65],
  'xavi_hernandez*': [92, 72, 76, 68],
  'thierry_henry*': [94, 95, 92, 80],
  'marco_van_basten*': [94, 85, 95, 83],
  'roberto_carlos*': [91, 92, 88, 87],
  'cafu*': [91, 90, 68, 84],
  'franco_baresi*': [93, 78, 50, 83],
  'gerd_muller*': [94, 81, 97, 84],
  'alfredo_di_stefano*': [95, 87, 93, 83],
  'ferenc_puskas*': [95, 84, 97, 77],
  'lothar_matthaus*': [93, 86, 90, 86],
  'kaka*': [92, 92, 88, 77],
  'iker_casillas*': [92, 95, 65, 80],
  'manuel_neuer': [81, 82, 88, 78],
  'manuel_neuer*': [94, 94, 94, 90],
  'dino_zoff*': [92, 93, 58, 84],
  'peter_schmeichel*': [93, 94, 64, 93],
  'bobby_moore*': [91, 72, 52, 85],
  'fabio_cannavaro*': [91, 84, 48, 85],
  'sergio_ramos*': [91, 81, 72, 88],
  'philipp_lahm*': [90, 83, 64, 71],
  'carles_puyol*': [90, 78, 45, 90],
  'javier_zanetti*': [90, 85, 66, 87],
  'andrea_pirlo*': [90, 63, 85, 69],
  'patrick_vieira*': [91, 82, 75, 92],
  'steven_gerrard*': [91, 82, 92, 85],
  'eusebio*': [94, 93, 95, 83],
  'garrincha*': [93, 94, 85, 68],
  'george_best*': [93, 93, 88, 72],
  'bobby_charlton*': [92, 84, 94, 78],
  'romario*': [94, 91, 95, 74],
  // Gençler
  'arda_guler': [85, 77, 86, 62],
  'kenan_yildiz': [86, 84, 85, 75],
  'endrick': [80, 86, 83, 78],
  'pau_cubarsi': [87, 76, 42, 80],
  'warren_zaire_emery': [83, 81, 74, 79],
  'alejandro_garnacho': [79, 88, 77, 66],
  'kobbie_mainoo': [81, 76, 73, 75],
  'desire_doue': [86, 86, 83, 74],
  'estevao': [85, 89, 83, 62],
  'leny_yoro': [81, 80, 40, 80],
  'mathys_tel': [78, 87, 79, 72],
  'can_uzun': [80, 77, 82, 74],
  'semih_kilicsoy': [75, 84, 77, 73],
  'franco_mastantuono': [80, 80, 80, 71],
  'lennart_karl': [80, 83, 79, 62],
  'jorrel_hato': [80, 82, 50, 77],
  'xavi_simons': [82, 86, 81, 67],
  'josko_gvardiol': [86, 81, 66, 86],
  'michael_olise': [90, 85, 87, 68],
  'archie_gray': [78, 79, 67, 74],
  'rayan_cherki': [85, 79, 83, 69],
  'bart_verbruggen': [81, 83, 82, 79],
  'guillaume_restes': [78, 82, 72, 74],
  'lucas_chevalier': [80, 83, 80, 77],
  'nuno_mendes': [88, 94, 72, 79],
  'milos_kerkez': [79, 87, 60, 76],
  'joao_neves': [88, 80, 77, 72],
  'aleksandar_pavlovic': [83, 71, 74, 80],
  'carlos_baleba': [81, 81, 73, 87],
  'benjamin_sesko': [82, 88, 84, 84],
  'rasmus_h_jlund': [80, 86, 80, 82],
  'castello_lukeba': [79, 82, 41, 77],
  // Golcüler
  'miroslav_klose*': [90, 82, 91, 82],
  'luis_suarez*': [93, 86, 94, 85],
  'zlatan_ibrahimovic*': [91, 80, 92, 91],
  'karim_benzema*': [92, 83, 91, 80],
  'alan_shearer*': [91, 81, 95, 90],
  'gabriel_batistuta*': [92, 85, 96, 87],
  'raul_gonzalez*': [90, 82, 91, 71],
  'andriy_shevchenko*': [92, 91, 92, 81],
  'ruud_van_nistelrooy*': [91, 80, 95, 82],
  'samuel_eto_o*': [91, 94, 91, 82],
  'didier_drogba*': [90, 86, 90, 94],
  'edin_dzeko*': [87, 75, 89, 87],
  'burak_yilmaz*': [84, 83, 88, 84],
  'alessandro_del_piero*': [91, 82, 92, 69],
  // Kaleciler
  'oliver_kahn*': [92, 94, 60, 94],
  'gordon_banks*': [92, 94, 57, 84],
  'marc_andre_ter_stegen': [82, 84, 90, 78],
  'yassine_bounou': [85, 88, 74, 83],
  'petr_cech*': [91, 93, 62, 88],
  'sepp_maier*': [91, 94, 58, 79],
  'edwin_van_der_sar*': [90, 89, 88, 82],
  'david_de_gea*': [90, 95, 68, 79],
  'keylor_navas*': [89, 94, 68, 78],
  'hugo_lloris*': [88, 91, 66, 79],
  'jose_luis_chilavert*': [88, 88, 90, 88],
  'omer_catkic*': [77, 80, 60, 76],
  // Kulüp ve millî takım kadroları
  'raphinha': [91, 89, 87, 76],
  'joan_garcia': [86, 89, 79, 79],
  'phil_foden': [86, 82, 85, 63],
  'jeremy_doku': [86, 94, 76, 72],
  'hugo_ekitike': [84, 86, 84, 76],
  'alisson': [88, 89, 88, 86],
  'viktor_gyokeres': [85, 86, 88, 90],
  'martin_odegaard': [86, 75, 81, 66],
  'david_raya': [87, 88, 85, 80],
  'luis_diaz': [87, 90, 84, 78],
  'dayot_upamecano': [86, 83, 42, 88],
  'marcus_thuram': [84, 88, 83, 87],
  'nicolo_barella': [86, 79, 78, 80],
  'yann_sommer': [81, 84, 78, 70],
  'santiago_gimenez': [77, 79, 80, 80],
  'luka_modric': [82, 64, 77, 66],
  'fikayo_tomori': [80, 84, 42, 80],
  'francisco_conceicao': [81, 89, 76, 63],
  'gleison_bremer': [85, 80, 45, 89],
  'michele_di_gregorio': [81, 84, 74, 79],
  'serhou_guirassy': [85, 78, 88, 84],
  'karim_adeyemi': [81, 95, 79, 67],
  'julian_brandt': [80, 74, 79, 68],
  'nico_schlotterbeck': [86, 80, 55, 83],
  'gregor_kobel': [86, 89, 74, 84],
  'julian_alvarez': [88, 84, 89, 77],
  'antoine_griezmann': [81, 68, 84, 70],
  'giuliano_simeone': [82, 84, 76, 77],
  'jose_maria_gimenez': [80, 70, 50, 86],
  'youssef_en_nesyri': [79, 79, 82, 84],
  'tammy_abraham': [78, 80, 79, 80],
  'cengiz_under': [75, 79, 78, 65],
  'emirhan_topcu': [75, 73, 42, 82],
  'ersin_destanoglu': [75, 79, 62, 77],
  'paul_onuachu': [80, 66, 82, 92],
  'oleksandr_zubkov': [77, 80, 77, 73],
  'ernest_muci': [79, 78, 81, 68],
  'stefan_savic': [76, 58, 40, 85],
  'andre_onana': [80, 82, 87, 81],
  'vangelis_pavlidis': [84, 80, 87, 78],
  'andreas_schjelderup': [79, 85, 77, 62],
  'fredrik_aursnes': [80, 77, 70, 80],
  'antonio_silva': [80, 77, 42, 80],
  'anatoliy_trubin': [82, 85, 72, 84],
  'samu_aghehowa': [82, 84, 84, 88],
  'pepe': [79, 84, 74, 72],
  'rodrigo_mora': [80, 78, 80, 60],
  'jan_bednarek': [79, 70, 42, 85],
  'diogo_costa': [86, 88, 86, 81],
  'wout_weghorst': [76, 63, 79, 88],
  'mika_godts': [79, 85, 78, 64],
  'kenneth_taylor': [78, 76, 76, 74],
  'josip_sutalo': [76, 74, 40, 80],
  'remko_pasveer': [72, 74, 74, 70],
  'joao_pedro': [84, 82, 86, 78],
  'cole_palmer': [87, 78, 88, 68],
  'pedro_neto': [82, 90, 77, 68],
  'levi_colwill': [81, 78, 45, 82],
  'robert_sanchez': [80, 83, 72, 81],
  'bryan_mbeumo': [84, 86, 85, 76],
  'matthijs_de_ligt': [82, 72, 50, 88],
  'senne_lammens': [82, 85, 78, 82],
  'scott_mctominay': [86, 76, 86, 87],
  'amir_rrahmani': [82, 74, 42, 84],
  'alex_meret': [80, 83, 66, 74],
  'patrik_schick': [82, 76, 87, 78],
  'malik_tillman': [80, 78, 81, 75],
  'alejandro_grimaldo': [83, 82, 82, 68],
  'edmond_tapsoba': [82, 77, 43, 83],
  'mark_flekken': [77, 79, 84, 76],
  'cristian_romero': [85, 78, 52, 87],
  'mikel_oyarzabal': [84, 76, 86, 75],
  'dean_huijsen': [83, 76, 58, 80],
  'unai_simon': [85, 87, 80, 82],
  'marc_guehi': [85, 78, 44, 83],
  'jordan_pickford': [84, 87, 85, 75],
  'rodrygo': [83, 87, 82, 66],
  'kai_havertz': [82, 79, 81, 78],
  'memphis_depay': [78, 74, 83, 76],
  'cody_gakpo': [83, 84, 85, 79],
  'frenkie_de_jong': [87, 79, 70, 77],
  'mateo_retegui': [82, 78, 86, 82],
  'sandro_tonali': [85, 84, 74, 82],
  'arthur_theate': [78, 77, 48, 80],
  'andrej_kramaric': [78, 70, 82, 70],
  'mateo_kovacic': [80, 73, 71, 75],
  'dominik_livakovic': [79, 84, 60, 77],
  'darwin_nunez': [80, 90, 80, 86],
  'rodrigo_bentancur': [80, 73, 69, 79],
  'ronald_araujo': [80, 82, 45, 90],
  'sergio_rochet': [76, 79, 65, 76],
  'hakan_calhanoglu': [85, 69, 87, 75],
  'merih_demiral': [79, 77, 45, 88],
  'brahim_diaz': [82, 83, 82, 65],
  'nayef_aguerd': [79, 73, 42, 81],
  'ayase_ueda': [81, 80, 85, 80],
  'kaoru_mitoma': [81, 87, 77, 67],
  'takefusa_kubo': [81, 84, 78, 63],
  'ko_itakura': [78, 73, 42, 79],
  'zion_suzuki': [80, 84, 76, 83],
  'jhon_duran': [77, 82, 83, 82],
  'james_rodriguez': [76, 60, 82, 66],
  'camilo_vargas': [76, 80, 68, 74],
  'nicolas_jackson': [79, 86, 78, 79],
  'sadio_mane': [79, 80, 81, 74],
  'ismaila_sarr': [82, 89, 81, 74],
  'kalidou_koulibaly': [79, 69, 40, 88],
  'edouard_mendy': [79, 82, 63, 82],
  'folarin_balogun': [81, 84, 82, 78],
  'christian_pulisic': [84, 85, 84, 67],
  'weston_mckennie': [81, 78, 75, 82],
  'chris_richards': [81, 78, 41, 82],
  'matt_turner': [73, 77, 60, 76],
  'raul_jimenez': [77, 70, 80, 80],
  'hirving_lozano': [76, 84, 76, 66],
  'edson_alvarez': [77, 69, 62, 84],
  'cesar_montes': [77, 70, 40, 84],
  'luis_malagon': [77, 81, 66, 74],
  'son_heung_min': [82, 80, 87, 68],
  'lee_kang_in': [83, 77, 80, 68],
  'hwang_hee_chan': [75, 80, 76, 74],
  'kim_min_jae': [83, 83, 42, 88],
  'jo_hyeon_woo': [76, 82, 58, 73],
  'breel_embolo': [77, 81, 77, 84],
  'granit_xhaka': [82, 58, 80, 80],
  'dan_ndoye': [80, 88, 76, 79],
  'manuel_akanji': [82, 80, 48, 82],
  'rasmus_hojlund': [80, 86, 80, 82],
  'christian_eriksen': [76, 58, 79, 60],
  'mikkel_damsgaard': [79, 76, 74, 66],
  'andreas_christensen': [77, 72, 40, 77],
  'kasper_schmeichel': [74, 77, 66, 75],
};

/// [genel, hız, şut, güç]
const _basketball = <String, List<int>>{
  'michael_jordan*': [98, 95, 95, 86],
  'lebron_james': [83, 74, 81, 86],
  'kareem_abdul_jabbar*': [97, 78, 93, 90],
  'magic_johnson*': [96, 87, 84, 86],
  'larry_bird*': [95, 73, 97, 83],
  'kobe_bryant*': [95, 90, 94, 81],
  'shaquille_o_neal*': [97, 80, 68, 99],
  'tim_duncan*': [95, 73, 84, 91],
  'stephen_curry': [87, 79, 97, 64],
  'kevin_durant': [87, 76, 94, 74],
  'giannis_antetokounmpo': [94, 91, 78, 95],
  'nikola_jokic': [94, 60, 92, 90],
  'hakeem_olajuwon*': [96, 84, 85, 92],
  'wilt_chamberlain*': [97, 90, 76, 98],
  'bill_russell*': [95, 88, 62, 90],
  'dirk_nowitzki*': [93, 66, 96, 81],
  'luka_doncic': [95, 73, 94, 85],
  'victor_wembanyama': [97, 86, 90, 84],
  'kevin_garnett*': [94, 85, 82, 88],
  'hidayet_turkoglu*': [81, 74, 82, 76],
  'alperen_sengun': [91, 71, 82, 88],
  'mehmet_okur*': [81, 60, 85, 83],
  'allen_iverson*': [93, 98, 86, 62],
  'charles_barkley*': [92, 82, 82, 95],
  'scottie_pippen*': [92, 89, 80, 82],
  'dwyane_wade*': [93, 94, 82, 83],
  'kawhi_leonard': [87, 80, 90, 86],
  'jayson_tatum': [93, 83, 90, 85],
  'shai_gilgeous_alexander': [93, 89, 92, 77],
  'cedi_osman': [75, 77, 77, 73],
  'ibrahim_kutluay*': [80, 76, 90, 68],
};

/// [genel, hız, smaç, güç]
const _volleyball = <String, List<int>>{
  'karch_kiraly*': [97, 92, 92, 85],
  'giba*': [95, 93, 94, 86],
  'zhu_ting': [88, 82, 90, 86],
  'eda_erdem_dundar': [85, 78, 84, 82],
  'melissa_vargas': [96, 85, 98, 93],
  'ebrar_karakurt': [87, 80, 90, 87],
  'zehra_gunes': [90, 82, 87, 89],
  'naz_aydemir_akyol*': [87, 85, 66, 72],
  'paola_egonu': [93, 85, 96, 90],
  'wilfredo_leon': [92, 86, 95, 92],
  'earvin_n_gapeth': [87, 86, 88, 82],
  'ivan_zaytsev': [82, 76, 88, 88],
  'sergio_santos*': [95, 97, 45, 72],
  'kim_yeon_koung*': [96, 86, 95, 85],
  'gabi_guimaraes': [93, 93, 89, 80],
  'tijana_boskovic': [93, 83, 95, 90],
  'misty_may_treanor*': [96, 96, 82, 78],
  'kerri_walsh_jennings*': [96, 88, 93, 88],
  'yuji_nishida': [88, 90, 91, 80],
  'matt_anderson': [83, 78, 86, 84],
  'hande_baladin': [84, 82, 85, 80],
  'meliha_ismailoglu': [81, 82, 81, 78],
  'cansu_ozbay': [87, 86, 62, 74],
  'gizem_orge': [87, 92, 42, 70],
  'neriman_ozsoy*': [86, 84, 88, 82],
  'bartosz_kurek': [84, 74, 91, 90],
  'simone_giannelli': [93, 88, 74, 84],
  'lorenzo_bernardi*': [95, 88, 95, 86],
  'regla_torres*': [95, 88, 95, 91],
  'logan_tom*': [91, 86, 90, 82],
  'neslihan_demir_darnel*': [91, 82, 94, 85],
  'isabelle_haak': [94, 85, 96, 88],
  'sergio_dutra_serginho*': [95, 97, 45, 72],
  'yuki_ishikawa': [91, 90, 91, 80],
};
