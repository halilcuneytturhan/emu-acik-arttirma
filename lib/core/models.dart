/// Kategori ve seçenek veri modelleri. Tüm kategoriler veri dosyasından
/// (`assets/data/catalog.json`) okunur; yeni kategori için ekran kodu gerekmez.
library;

import '../l10n/catalog_en.dart';
import '../l10n/lang.dart';
import 'photo_block.dart';

/// Katalog içeriklerinin İngilizcesi: seçenek id → [ad, açıklama, ipucu];
/// 'kategori!ölçüt' → [ad, açıklama]. Açılışta assets/data/catalog_en.json'dan.
Map<String, List<String>> itemEn = const {};

class Criterion {
  const Criterion({
    required this.key,
    required String label,
    required this.weight,
    required String description,
    this.computed = false,
    this.categoryId = '',
  }) : _label = label,
       _description = description;

  final String categoryId;
  final String _description;

  /// Seçili dildeki ölçüt açıklaması.
  String get description => isEnglish ? (itemEn['$categoryId!$key']?[1] ?? _description) : _description;

  /// Ölçüt anahtarı (ör. `attack`).
  final String key;
  final String _label;

  /// Seçili dildeki ölçüt adı.
  String get label => isEnglish ? (itemEn['$categoryId!$key']?[0] ?? L(_label)) : _label;

  /// Ağırlık (kategori içi toplamı 1.0).
  final double weight;

  /// true ise seçeneğe ait puan yoktur; takımın bütününden hesaplanır
  /// (ör. kadro dengesi, çeşitlilik).
  final bool computed;

  factory Criterion.fromJson(Map<String, dynamic> j, [String categoryId = '']) => Criterion(
    categoryId: categoryId,
    key: j['key'] as String,
    label: j['label'] as String,
    weight: (j['weight'] as num).toDouble(),
    description: j['desc'] as String,
    computed: j['computed'] as bool? ?? false,
  );
}

class ImageCredit {
  const ImageCredit({
    required this.asset,
    required this.source,
    required this.author,
    required this.license,
    required this.attribution,
  });

  final String asset;
  final String source;
  final String author;
  final String license;
  final String attribution;

  factory ImageCredit.fromJson(Map<String, dynamic> j) => ImageCredit(
    asset: j['asset'] as String,
    source: j['source'] as String,
    // Eksik alan kataloğun tamamını düşürmesin (açılışta çökme olur).
    author: j['author'] as String? ?? '',
    license: j['license'] as String? ?? '',
    attribution: j['attribution'] as String? ?? '',
  );
}

class Item {
  const Item({
    required this.id,
    required this.categoryId,
    required String name,
    required String description,
    required String hint,
    required this.scores,
    this.role,
    this.tags = const [],
    ImageCredit? image,
    this.nation,
    this.hidden = false,
  }) : _name = name,
       _description = description,
       _hint = hint,
       _image = image;

  /// Oyuna artık gelmeyen seçenek; eski odalar ve geçmiş tanısın diye durur.
  final bool hidden;

  /// Futbolcunun milli takım ülkesi (Wikidata; doğrulanmadıysa null).
  final String? nation;

  final String id;
  final String categoryId;
  final String _name, _description, _hint;

  List<String>? get _en => isEnglish ? itemEn[id] : null;

  /// Seçili dildeki ad, açıklama ve ipucu (İngilizce yoksa Türkçe).
  String get name => _en?[0] ?? _name;
  String get description => _en?[1] ?? _description;

  /// Gizemli mod ipucu: doğru, ismi söylemeyen kısa cümle.
  String get hint => _en?[2] ?? _hint;

  /// Türkçe ad (sunucu ve kayıtlar için sabit).
  String get trName => _name;

  /// Ölçüt anahtarı → 1..10 arası yapılandırılmış değer.
  final Map<String, int> scores;
  final String? role;
  final List<String> tags;
  final ImageCredit? _image;

  /// Ürün fotoğrafı; yoksa ya da uzaktan kapatıldıysa null (yedek kart çıkar).
  ImageCredit? get image => PhotoBlock.blocks(id) ? null : _image;

  factory Item.fromJson(String categoryId, Map<String, dynamic> j) => Item(
    id: j['id'] as String,
    categoryId: categoryId,
    name: j['name'] as String,
    description: j['desc'] as String,
    hint: j['hint'] as String,
    role: j['role'] as String?,
    nation: j['nation'] as String?,
    hidden: j['hidden'] as bool? ?? false,
    tags: (j['tags'] as List?)?.cast<String>() ?? const [],
    scores: (j['s'] as Map<String, dynamic>).map((k, v) => MapEntry(k, (v as num).toInt())),
    image: j['image'] == null ? null : ImageCredit.fromJson(j['image'] as Map<String, dynamic>),
  );
}

/// Ana sayfa grubu: sıra, açıklama, tema anahtarı ve öne çıkan dört kategori.
class CategoryGroup {
  const CategoryGroup({required this.name, required this.desc, required this.palette, required this.featured});
  final String name;
  final String desc;
  final String palette;
  final List<String> featured;

  factory CategoryGroup.fromJson(Map<String, dynamic> j) => CategoryGroup(
    name: j['name'] as String,
    desc: j['desc'] as String? ?? '',
    palette: j['palette'] as String? ?? 'bordo',
    featured: (j['featured'] as List).cast<String>(),
  );
}

class Category {
  const Category({
    required this.id,
    required String title,
    required this.group,
    required this.arena,
    required String goal,
    required this.criteria,
    required this.primary,
    required this.assumptions,
    required this.ruleVersion,
    required this.dataVersion,
    required this.items,
    this.season,
    this.dataUpdated,
    this.cover,
    this.retired = const [],
    String? short,
  }) : _title = title,
       _goal = goal,
       _short = short;

  final String id;
  final String _title, _goal;
  final String? _short;

  /// Seçili dildeki başlık.
  String get title => isEnglish ? (catalogEn[id]?.$1 ?? _title) : _title;

  /// Kapakta gösterilen kısa başlık (yoksa [title]).
  String? get short => isEnglish ? (catalogEn[id] != null ? null : _short) : _short;
  String get coverTitle => short ?? title;
  final String group;

  /// Satın alınanların yerleştiği alan türü (bkz. `arena.dart`).
  final String arena;

  /// Kısa amaç: "Rakiplerini yenecek beş kişilik kadroyu kur."
  String get goal => isEnglish ? (catalogEn[id]?.$2 ?? _goal) : _goal;
  final List<Criterion> criteria;

  /// Eşitlik bozmada kullanılan, önceden ilan edilmiş ana ölçüt.
  final String primary;

  /// Değerlendirme varsayımları (dönem/sürüm/senaryo).
  final String assumptions;
  final int ruleVersion;
  final String dataVersion;
  final String? season;
  final String? dataUpdated;
  final ImageCredit? cover;
  final List<Item> items;

  /// Kaldırılmış seçenekler ([Item.hidden]): dağıtılmaz, yalnız kimlikle bulunur.
  final List<Item> retired;

  Criterion criterion(String key) => criteria.firstWhere((c) => c.key == key);

  factory Category.fromJson(Map<String, dynamic> j) {
    final id = j['id'] as String;
    final all = (j['items'] as List).map((e) => Item.fromJson(id, e as Map<String, dynamic>)).toList();
    return Category(
      id: id,
      title: j['title'] as String,
      short: j['short'] as String?,
      group: j['group'] as String,
      arena: j['arena'] as String,
      goal: j['goal'] as String,
      criteria: (j['criteria'] as List).map((e) => Criterion.fromJson(e as Map<String, dynamic>, j['id'] as String)).toList(),
      primary: j['primary'] as String,
      assumptions: j['assumptions'] as String,
      ruleVersion: (j['ruleVersion'] as num).toInt(),
      dataVersion: j['dataVersion'] as String,
      season: j['season'] as String?,
      dataUpdated: j['dataUpdated'] as String?,
      cover: j['cover'] == null ? null : ImageCredit.fromJson(j['cover'] as Map<String, dynamic>),
      items: [for (final i in all) if (!i.hidden) i],
      retired: [for (final i in all) if (i.hidden) i],
    );
  }
}

/// Türkçe büyük/küçük harf duyarsız arama için normalleştirme.
String normalizeTr(String s) {
  const map = {'İ': 'i', 'I': 'ı', 'Ş': 'ş', 'Ğ': 'ğ', 'Ü': 'ü', 'Ö': 'ö', 'Ç': 'ç'};
  final b = StringBuffer();
  for (final r in s.runes) {
    final ch = String.fromCharCode(r);
    b.write(map[ch] ?? ch.toLowerCase());
  }
  return b.toString().replaceAll('â', 'a').replaceAll('î', 'i').replaceAll('û', 'u');
}

/// Katalogdaki kısa rol kodlarının ekranda gösterilen Türkçe karşılığı.
String roleLabel(String role) => L(
    const {
      'FW': 'Forvet',
      'AM': 'Ofansif orta saha',
      'CM': 'Orta saha',
      'DM': 'Ön libero',
      'W': 'Kanat',
      'CB': 'Stoper',
      'FB': 'Bek',
      'GK': 'Kaleci',
      'EU': 'Avrupa',
      'NA': 'Kuzey Amerika',
      'SA': 'Güney Amerika',
      'AF': 'Afrika',
      'AS': 'Asya',
      'ENG': 'İngiltere',
      'ITA': 'İtalya',
      'TUR': 'Türkiye',
      'ESP': 'İspanya',
      'GER': 'Almanya',
      'POR': 'Portekiz',
      'FRA': 'Fransa',
      'NED': 'Hollanda',
    }[role] ??
    role);
