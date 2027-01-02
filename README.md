# Emu Açık Artırma

Android/iOS için Flutter ile yazılmış Türkçe açık artırma oyunu. Her oyuncunun 20 jetonu var ve her oyuncu tam 5 öğe alır. Satın alınan öğeler kategoriye özgü arenaya yerleşir. Oyun sonunda kadroları sunucudaki yapay zekâ hakemi, önceden ilan edilen ölçütlere göre puanlar.

## Modlar
- **Botlara karşı:** 1–3 bot, Kolay/Normal/Zor. Botlar yalnızca herkese açık bilgiyi görür.
- **Aynı telefon:** 2–4 oyuncu. Sıra değişiminde telefonu devretme ekranı çıkar. İnternet gerekmez, uygulama arka plana alınınca maç kaldığı yerden devam eder.
- **Online:** 2–4 oyuncu, oda koduyla. Anonim oturum ve takma ad kullanılır. Hamle süresi sunucuda 20 saniyedir ve bağlantı koparsa yeniden bağlanılabilir.
- **Normal / Gizemli:** Gizemli modda yalnızca ipucu ve "?" görünür. Gerçek kimlik online maçta sunucudaki gizli tabloda (`match_secrets`) tutulur.

## Kurallar (motor, arayüz ve sunucuda aynı)
- **Lot sayısı:** oyuncu sayısı × 5 (2 oyuncu → 10, 3 → 15, 4 → 20). Öğeler kategoriden tekrarsız seçilir.
- **Açılış:** ilk açan oyuncu rastgele seçilir, sonra sıra döner; kimin kazandığı sırayı etkilemez. 5 öğesi dolan oyuncu atlanır. Otomatik açılış teklifi yoktur: açan oyuncu 1 EMU ile açar ya da pas geçer.
- **Teklif:** sonraki teklif mevcut en yüksek tekliften büyük olmalıdır. Yalnızca kazanan öder; diğerlerinin teklifi bütçelerine döner.
- **Pas:** yalnızca o lot için geçerlidir; pas geçen oyuncunun o lotta sırası tekrar gelmez.
- **Satılmadı:** kimse teklif vermezse öğe satılmadan geçilir ve kuyruğun sonuna bir kez geri konur.
- **Azami teklif:** kalan jeton − (kalan boş yer − 1).

## Oyun ekranı (tek sayfa)
- Yerleşim: üstte EMU AÇIK ARTIRMA ve tur; solda geri sayım ve kum saati, ortada ürün fotoğrafı ve adı, sağda aktif oyuncunun kalan parası; oyuncuların renkli bölgeleri (2: iki dikey, 3: üstte iki altta geniş, 4: 2x2) ve birleşim noktasında ortak açık artırma havuzu; altta PAS GEÇ, büyük artı ve +1 EMU.
- Renkler: kırmızı `#A83240`, sarı `#E5C345`, siyah `#242628`, yeşil `#28764A`, zemin `#101310`, altın `#D8B65C`. Para birimi EMU.
- Her ürün önce ortada büyük tanıtılır, sonra üstteki yerine küçülür; bu sırada ve kazanma animasyonunda sayaçlar ve botlar bekler.
- Teklif: ilk dokunuş en yüksek teklifi 1 EMU artırır (açılış 1 EMU), her dokunuş +1 EMU ve 3 sn sayacı baştan başlatır; dokunulmazsa teklif kesinleşir. Sıra gelince 5 sn içinde hiç dokunulmazsa pas sayılır.
- Kazanan ürün üstteki karttan kazananın ilk boş yuvasına uçar, altında fiyatı yazar; yalnızca kazanan öder.
- Etkileşim katmanı `lib/game/bid_table.dart`, ekran `lib/screens/auction_screen.dart`, bileşenler `lib/widgets/auction_board.dart`, para animasyonları `lib/widgets/coin_layer.dart`, kum saati `lib/widgets/bid_hourglass.dart`.
- Ses efektleri gerçek kayıtlardır (sentez yok): `tool/ses/arttirma.py` keser ve `assets/sfx/` altına yazar. Kaynak ve lisanslar: `tool/ses/KAYNAK.md`.

## Proje yapısı
- `lib/game/`: deterministik motor (`engine.dart`), bot, yerel değerlendirme ve oturumlar.
- `lib/online/`: Supabase istemcisi ve online oturum.
- `lib/screens`, `lib/widgets`: arayüz. Renkler yalnızca `lib/app/theme.dart` içinde tanımlıdır.
- `tool/catalog_src/*.txt`: 60 kategori ve 1341 öğenin kaynak verisi. `python3 tool/build_catalog.py` bu kaynağı doğrular ve şu dosyaları üretir:
  - `assets/data/catalog.json`
  - `supabase/seed/catalog.sql`
- `tool/fetch_covers.py`: Wikimedia Commons'tan yalnızca CC0/PD/CC BY/CC BY-SA lisanslı kapakları indirir ve `assets/covers/credits.json` dosyasına kaynak, yazar ve lisans bilgisini yazar.
- `supabase/migrations`: şema `emu_aa`, RLS politikaları ve atomik RPC'ler.
- `supabase/functions/judge`: yapay zekâ hakemi (Edge Function).

## Müzayede salonu görselleri (Blender)
İkonlar, kadife perde, ceviz masa, vurma takozu, yaldızlı çerçeve, harfler ve satış anındaki tokmak Blender'da modellenir; uygulama `assets/salon/*.webp` dosyalarını `lib/widgets/salon.dart` ile çizer. Perde seçili paletin rengini alır. Yeniden üretmek için (Python 3.13):
```bash
pip install bpy numpy scipy scikit-image pillow
flutter test tool/blender/katman_aktar_test.dart   # ikon biçimlerini dışa aktarır
python tool/blender/ikon_render.py                 # ikonlar
python tool/blender/salon_render.py perde masa takoz cerceve tokmak
python tool/blender/harf_render.py                 # geri sayım harfleri
python tool/blender/paketle.py                     # assets/salon ve lib/widgets/salon_ikonlar.dart
python tool/blender/mac_render.py kafa top seyirci zemin tus   # maç modları
python tool/blender/paketle_mac.py
python tool/blender/vitrin_render.py               # malzeme küreleri ve vitrin kaidesi
python tool/blender/karakter_model.py              # karakter ve giysi modelleri (karakter.bin)
python tool/blender/logo_render.py                 # giriş ekranı ve uygulama içi logo
python tool/blender/emu_foto.py kapak hepsi        # EMU Karakterleri kapağı ve kartları (uzun sürer)
python tool/make_emu_cards.py tool/blender/out/emu
```
Karakterler gerçek 3B modeldir; `lib/widgets/kukla.dart` onları canlı döndürür. Yeni giysi stili: `karakter_model.py` içine modelini ekle. Önizleme: `sh tool/shots/vitrin.sh karakterler giyim mağaza dolap`.

Yeni ikon: `lib/widgets/sprites.dart` içine biçimini, `tool/blender/ikonlar.txt` sonuna adını ekle. Önizleme: `flutter test tool/shots/salon_test.dart --update-goldens`.

Maç modlarının kafaları, topları, seyircisi, çimi, parkesi, tuşları ve joystick'i de buradan gelir; `lib/match/mac_cizim.dart` çizer. Kafa katmanları gri çizilip oyuncunun ten ve saç rengine boyanır. Görsel yüklenemezse maçlar eski piksel çizimle oynanır. Önizleme: `flutter test tool/shots/view3d_test.dart --plain-name futbol`.

## Ekran akışı
Açılış → **Oyun kurulumu** (oynama şekli, kişi sayısı, Normal/Gizemli) → **Kategoriler** (konu gruplarına ayrılmış 2×2 kapaklar) → gerekirse online bekleme odası → açık artırma → sonuç.
Kategori grupları, sıraları, ana sayfada gösterilen dört kategori ve kısa kapak başlıkları `tool/catalog_src/groups.json` dosyasında tutulur; `python3 tool/build_catalog.py` bunları kataloğa yazar.

## Çalıştırma
```bash
flutter pub get
flutter run                                   # online kapalı; bot ve aynı telefon modları çalışır
flutter run --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...
```

## Supabase kurulumu (online oyun ve yapay zekâ hakemi için)
1. Ayrı bir Supabase projesi açın.
2. Authentication → **Anonymous sign-ins** seçeneğini etkinleştirin.
3. SQL'leri sırayla uygulayın: `supabase/migrations/20261205000000_emu_aa_init.sql`, `supabase/migrations/20261205010000_room_size.sql`, `supabase/migrations/20261205020000_tap_bidding.sql`, ardından `supabase/seed/catalog.sql`.
4. Settings → API → **Exposed schemas** listesine `emu_aa` ekleyin.
5. Hakem fonksiyonunu kurun:
   ```bash
   supabase functions deploy judge
   supabase secrets set ANTHROPIC_API_KEY=...
   ```
   İsterseniz `ANTHROPIC_MODEL` değişkenini de ayarlayın. Değişkenlerin listesi `supabase/.env.example` dosyasındadır.
6. Uygulamayı `SUPABASE_URL` ve `SUPABASE_ANON_KEY` dart-define değerleriyle derleyin (örnek: `.env.example`).

API anahtarı yalnızca sunucuda bulunur. Hakem kullanılamazsa sahte sonuç gösterilmez. Yerel maçlarda oyuncuya "Yerel kural değerlendirmesi" seçeneği sunulur; bu seçenek açıkça yapay zekâ olmadığı belirtilerek gösterilir.

## Testler
```bash
flutter test                                              # motor, bot, katalog ve küçük ekran testleri
node --experimental-strip-types supabase/functions/judge/judge_core.test.ts
python3 supabase/tests/online_flow_test.py                # yerel PostgreSQL ile online akış testi
```

## Bilinen sınırlamalar
- Yerel modlar çevrimdışı çalışabilsin diye ipucu ile isim eşleşmesi uygulama paketindeki katalogda bulunur. Uygulamayı açıp inceleyen kararlı bir kullanıcı bu eşleşmeyi görebilir. Online maçta ağ yanıtları gizli kimliği taşımaz.
- Futbol verileri 2024-25 sezonuna aittir (veri tarihi 2025-06). Güncel kadrolar için yeniden doğrulanmalıdır.
- Kapak fotoğrafları henüz indirilmedi, bu yüzden kapaklar metin tabanlı gösteriliyor. Fotoğrafları eklemek için Wikimedia erişimi olan bir ortamda şunları çalıştırın:
  ```bash
  python3 tool/fetch_covers.py && python3 tool/build_catalog.py
  ```

## Telefonda test (APK)
`main`'e her push'ta GitHub Actions APK derler ve **Releases → Son test sürümü** sayfasına koyar:
https://github.com/halilcuneytturhan/emu-acik-arttirma/releases/download/test-surumu/emu-acik-artirma.apk
Online mod için repo **Settings → Secrets and variables → Actions** altına `SUPABASE_URL` ve `SUPABASE_ANON_KEY` (publishable anahtar) eklenir; yoksa APK bot ve aynı telefon modlarıyla çalışır.
