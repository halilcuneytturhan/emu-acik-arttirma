# Devam notu: oyun, sunucu, reklam, App Store (son güncelleme 2026-12-28 gece)

Yeni hesapta/oturumda buradan devam et. Önce `git pull`, sonra bu bölümü oku. Kullanıcı ("kral") gayriresmî Türkçe yazar; kısa, sade, samimi Türkçe cevap ver. Ortağı Emrullah. Abonelik ayrıntıları: `docs/DEVIR_NOTU.md`. Uzun vadeli liste: `docs/YAPILACAKLAR.md`.

## BURADAN DEVAM ET (2026-12-28 gecesi)
**Durum:** 1.0.3 App Store'da yayında. 1.0.4 build'i (main, `3f9892ef`) Codemagic'te bütün adımlardan geçti ve App Store Connect'e yüklendi; Apple işliyordu. Build numarasının **1.0.4 (101)** olması bekleniyor (sayaç 1 + 100); TestFlight'ta göründüğü doğrulanmadı. 1.0.4 incelemeye GÖNDERİLMEDİ.

**Sıradaki adımlar:**
1. TestFlight'ta 1.0.4 (101) göründü mü bak.
2. Kullanıcı iki gerçek telefonla deneyecek: çevrimiçi dövüş (hayvan, kahraman, karakter), araba yarışı, basketbol. Hiçbiri gerçek telefonda denenmedi.
3. Sorun yoksa kullanıcı "gönder" deyince 1.0.4 App Store incelemesine gider. Yenilik metni: `docs/magaza/APPSTORE_METIN.md`, "Bu sürümdeki yenilikler (1.0.4)". Yeni görsellerin (`docs/magaza/yukle_6_9`, `yukle_6_5`, `yukle_6_3`) yüklenip yüklenmediğine bak; yükleyecek olan kullanıcı. Metni sayfaya tek seferde yazmak sayfayı donduruyor, kısa parçalarla yaz.
4. 1.0.4 mağazada GÖRÜNÜNCE (önce değil) kullanıcı SQL Editor'da `supabase/bekleyen_1.0.4_YAYIN_GUNU.sql` dosyasını çalıştırır. Bekleyen tek SQL budur.
5. Yayından sonra sürüm numarasını artır; 1.0.4 ile yeni build yüklenmez.

**Codemagic:** build artık `gptcavus2` hesabından alınıyor. Oyun 2026-12-28'de oraya eklendi; `EmuFit ASC` bağlantısı ve `emuacikartirma_appstore` imza profili hazır. Build: Start new build, `main`, "iOS App Store (TestFlight)" (yaklaşık 19 dk). Hesap aynı anda tek build çalıştırır; öbür Emu uygulamalarının build'i varsa sırada bekler. Ayar sayfası "Checking for codemagic.yaml" yazısında takılırsa yeni sekmede aç. **Kullanıcıya sormadan hiçbir hesaptan çıkış yapma** (bir kez yapıldı, kullanıcı kızdı).

**Test:** birleşmiş main'de 464 testin hepsi geçti; Codemagic'teki testler de geçti.

**Sesler (2026-12-29, 1.0.4 (101) build'inde YOK, çıkması için yeni build gerekir):** tribün tek ve hafif uğultu oldu, aynı anda tek tribün tepkisi çalar (`MatchAudio.takeCrowd`). 3-2-1, BAŞLA ve fotoğraf gelişi için yeni müzik: `tool/ses/muzik.py` (`arttirma.py`den sonra çalıştırılır). Kullanıcı örnekleri dinleyip onayladı (2026-12-29); oyunun içinde, telefonda henüz denenmedi.

**Görünüm (2027-01-02'de main'de, 1.0.4 (101) build'inde YOK):** müzayede salonu, maç modları ve mağaza vitrini Blender görünümünde (README, "Müzayede salonu görselleri"). EMU Karakterleri kapağı ve 30 kart, gerçek tüylü oyuncak fotoğrafı gibi. EMU dövüşü de mağazadaki 3B modellerle çizilir: `_EmuBody` yalnız duruşu hesaplar, `Kukla.cizPoz` modeli o iskelete giydirir (eski çizim model yüklenemezse yedektir). Logo `tool/blender/logo_render.py` çıktısı. Gerçek telefonda akıcılık denenmedi.

**Açık kalanlar:**
- Çin'de satış için Apple 31 Ocak 2027'ye kadar ek belge istiyor (gönderimi engellemedi).
- `supabase/seed/_parcalar/` git'e eklenmedi, yalnız bu bilgisayarda; kime ait olduğu belli değil, dokunma.
- `claude/yayinci-modu` dalı bilerek main dışında; `claude/unlu-fotografsiz-yedek` silinmez.



## 2026-12-27: karakter, mağaza ve dövüş paketi (2026-12-28'de main'e alındı, 1.0.4 ile çıkar)
- **SQL sırası (2026-12-28):** `supabase/bekleyen_2026-12-28_SIMDI.sql` (20270110 + 20270111) çalıştırıldı (kullanıcı, 2026-12-28, "Success"); `player_card`, `set_char_xp`, `report_leave` sunucudan doğrulandı, EMU kategorisinin satırları dışarıdan görülemediği için doğrulanmadı. `supabase/bekleyen_1.0.4_YAYIN_GUNU.sql` (20270112 + `latest_level = 6`) yalnız 1.0.4 mağazada görününce; önce çalışırsa 1.0.3'te "Rakip bul" botsuz kalır, tek kişi süresiz bekler.
- **Test (Windows):** `online_duel_test.dart` düşüyordu; hata oyunda değil test düzenindeydi (haber her karede bir adım ilerliyor). Gerçek saatle 299/299 paket geldi, gecikme en çok 7 ms. `ink_sparkle.frag ... Found stages: Vulkan` hatası çıkarsa `build/unit_test_assets` klasörünü kaldır.
- **Masadaki paralar:** Teklif çemberinde herkesin yığını kendi renkli diliminde durur (`_poolSlot`, `poolSectorAngles`); ortada yalnız tutar ve isim. Kullanıcı tek sıra dizilişi istemedi. Test: `coin_pile_test.dart`.
- **SQL çalıştırıldı (2026-12-28):** `supabase/migrations/20270110000000_player_card.sql` (oyuncu kartı, haftalık sıralamada maçtan çıkma cezası).
- Arkadaş/rakibe dokununca oyuncu kartı (`lib/widgets/player_card_sheet.dart`). Maçtan çıkarken onay (`leave_sheet.dart`), çıkana -3 rütbe puanı; kayıtlı bot müzayedesi ve tek telefonda iki kişi hariç.
- Mağaza: üstte vitrin (`shop_showcase.dart`), kutularda dönen ürün (`SmallTurntables`: 3B model ilk dokunuşta kurulur), satırlarda altın elmas etiketi. Karakter yapıcıda parçalar elmasla (`lib/core/creator_parts.dart`).
- Hayvan dövüşü gerçek zamanlı (`beast_match/beast_sim/beast3d`): seyirci YOK, hayvan ölmez, "pes eder". Boylar `Beast.small` ile hep birlikte küçülür. Süper kahraman/kötü kategorileri aynı motorda, uydurma ad ve kostümle (`hero_fight.dart`); kart adları değişmedi.
- Dövüş sporları: `combat_kilo.dart` yaklaşık kilolar; siklet farkı vuruş, atış ve kilidi etkiler. Eskrimde etkisi yok.
- **Karakter, hayvan ve kahraman dövüşleri çevrimiçi karşılıklı:** `lib/online/duel_net.dart` (`DuelNet` ekran yarısı, `DuelSim` arayüzü, `DuelCues` ses/yazı geçmişi). Dövüşü ev sahibi yürütür (`snapshot`), misafir tuş sayaçlarını yollar ve aynı dövüşü yarım tur dönük görür (`apply`, `glide`). Rakip koparsa maç iki telefonda da durur (aşağıya bak). Haber anahtarları `r` ve `n` MatchLink'e aittir, kullanma. Test: `online_duel_test.dart`. Gerçek telefonda denenmedi.
- **Çevrimiçinde hiçbir yerde bot yok (kullanıcı kuralı):** 3-4 kişilik turnuva (`CupNet`, `tournament_screen.dart`) da gerçek oyuncularla. Turnuvada her maçın kendi kanalı (`MatchLink.lane` = `:t0`…) ve `settle_game` sırası (`base` = 100, 200…) vardır; kura ve penaltılar oda kimliğinden tohumlanır, sonuçlar `RoomWire` (`fb:<maç>:oda`) ile yayılır. İkisi de gitmiş eşleşme 45 sn sonra hükmen çözülür. Bağlantı kopunca `PausableMatch` maçı iki telefonda durdurur, 30 sn'de dönmezse maç biter; isteyerek çıkan 0-3 yenilir (`bye`). Futboldaki "takımını bilgisayar oynuyor" kaldırıldı. Takım arkadaşları (futbolda öbür 10 kişi, yarışta takımın öbür araçları) hâlâ bilgisayardadır.
- **Hazır kutusu:** `lib/widgets/ready_call.dart`; lobide, maç sonunda (maça giriş, tekrar oyna) ve turnuvada rakip hazır verince öbür telefonda çıkar.
  - **Bekleyen SQL (1.0.4 mağazada görününce, `bekleyen_1.0.4_YAYIN_GUNU.sql` içinde):** `supabase/migrations/20270112000000_no_online_bots.sql` ("Rakip bul" boş koltuğa bot koymaz; en az 2 gerçek kişiyle başlar). Çalışana kadar sunucu eskisi gibi bot koyar. 20270111'den SONRA çalıştırılmalı. Testler: `online_cup_test.dart`, `online_duel_test.dart`.
- **Güç, element, büyü, efsanevi eşya ve masal kategorileri** artık piksel kart düellosu değil, kahraman dövüşü (`lib/match/power_fight.dart`): kart savaşçı olur; renk, özel hareket ve tuş adı `_powerRules` anahtar kelimelerinden, eldeki eşya `_powerProps`'tan, başlık `_taleHeads`'ten gelir. Yeni kart eklenince kural bulunmazsa kimliğinden üretilir. Eski kart düellosu (`lib/arena`) ve ona bağlı mini oyunlar (`lib/sports/*_game`) silindi; bu altı güç kategorisi artık Bilgi Merdiveni'ne de gitmez. Kural: `test/category_game_test.dart`.
- **Hayvan, kahraman ve güç dövüşlerinde tek dövüşçü (kullanıcı isteği):** beşi sırayla dövüşmez; maçtan önce `pickOrPlay` ile biri seçilir (`BeastPortrait`), 3 rauntta 2 alan kazanır. Yedek sırası ve maç içi değiştirme kaldırıldı.
- **Seçim çevrimiçinde de var:** tenis, voleybol, yüzme, atletizm, yarış, nişan ve olimpik dallarda `pickOrPlay(link: …)`; önceden çevrimiçinde en güçlü sporcu kendiliğinden çıkıyordu. Kural (kullanıcı): takımdakiler sırayla tek tek oynamaz, biri seçilir.
- **MatchLink ayrılmış alanlar:** oyunlar `sendInput`/`sendState` içinde `n` ve `r` anahtarlarını kullanamaz (assert var). Araba yarışında nitro `n` ezildiği için çevrimiçi yarış ev sahibinde duruyordu, basketbolda misafir koşamıyordu; `nt` ve `sp` oldu. Araç çizimleri `lib/match/vehicle_look.dart`.
- **EMU Karakterleri kategorisi** (`emu_characters`, kaynak `tool/catalog_src/15_emu.txt`): 30 karakter açık artırmaya çıkar; maçtan önce takımından bir karakter seçilir (`pickOrPlay`, üç boyutlu `EmuPortrait`), bulut adasında bire bir üç raunt dövüşülür. Motor `lib/match/emu_sim.dart` (yumruk zinciri, tekme, yere alma/kurtulma, kalkan, yorgunluk, 30 ayrı güç), gövde `emu_body.dart` (mağazadaki `CharacterAvatar` çiziminin üç boyutlusu: yumurta gövde, aynı yüz ve kulaklar; karakterin görünüşü değiştirilmez), sahne ve efektler `emu_paint.dart`, ışıklı ağ çizici `soft3d.dart`. Çevrimiçinde rakibin karakterini hâlâ bilgisayar oynatır. Oyuncunun kendi karakteri kıyafeti ve sevinciyle çıkar, güç almaz; değilse maç sonunda önerilir (`MatchCheer.star`). Denge: puan eşitken her güç %36-64 kazanır, paralı bedavadan güçlü yapılmaz (`test/emu_fight_test.dart`).
- **Futbol Takımları / Millî Takımlar çevrimiçi:** iki telefon takımını kendi seçer (`lib/online/pick_sync.dart`, ayrı `…:pick` kanalı), sonra aynı maçı oynar. Hokey, hentbol ve su topu da artık `MatchLink` ile. Önceden hepsinde rakibi bilgisayar oynatıyordu. Test: `test/online_ball_test.dart` (sahte Realtime sunucusu, iki ekran).
  - Yeni karakter eklenince: `wallet.dart`, `15_emu.txt` (TR ve EN), `_emuKits`, `EmuCheer._all`; 3B modeli `tool/blender/karakter_model.py` (`oz_<id>`), kart resmi `tool/blender/emu_foto.py <id>` + `tool/make_emu_cards.py tool/blender/out/emu`, sonra `tool/build_catalog.py`.
  - **SQL çalıştırıldı (2026-12-28):** `supabase/migrations/20270111000000_emu_characters.sql`. `AppConfig.level` 6 oldu; 1.0.4 yayına girince `latest_level = 6`.
- **Karakterler maçın içinde** (`lib/widgets/character_duel.dart`, `cheer_avatar.dart`, `lib/core/emu_moves.dart`): sonuç ekranından maça girince VS sahnesi, sayı olunca kenardan sevinç (`MatchCheer.score`), maç bitince kazananın sevinci ve rakibin karakterini alma/deneme önerisi. Her karakterin sevinci ayrı; yeni karakter eklenince `EmuCheer._all`'a da ekle. Karakter maçta güç vermez. Turnuvada VS yok.
- Seti tamamlayana satılmayan profil çerçevesi (`ProfileFrame.pack`, `ProfileStyle.rewardOf`).
- Yüzme, atletizm ve triatlonda sporcu puanı hıza daha çok yansıyor.
- Futbol: serbest vuruşta baraj ve 9 m kuralı, plase/sert/aşırtma nişanı (`football_freekick.dart`). Oyuncular karta göre daha hızlı.

## Sürüm 1.0.1 hazırlığı (2026-12-19)
- **1.0 App Store'da yayında** (18 Aralık, id 6843750015: https://apps.apple.com/app/id6843750015).
- Sürüm `pubspec.yaml` ve `AppConfig.version`'da 1.0.4 (`test/release_test.dart` eşitliği denetler). Yayına giren sürümün numarasıyla yeni build yüklenmez; her yayından sonra artır.
- **SQL çalıştırıldı:** `20270106000000_client_level_and_errors.sql` (kullanıcı, 2026-12-19).
- **1.0.1 App Store'da yayında** (2026-12-22 gecesi, mağaza kaydından doğrulandı). Yeni build artık 1.0.1 ile yüklenmez (Codemagic 90062/90186 hatası verdi), 1.0.2 gerekir. SQL çalıştırıldı (kullanıcı, 2026-12-22): `update emu_aa.app_release set latest_level = 2;`
- **1.0.2 (build 102) onaylandı** (2026-12-22 akşamı App Store Connect: "Ready for Distribution"). Aşağıdaki iki SQL (`latest_level = 3`, `olympic_sports min_level = 3`) çalıştırıldı (kullanıcı, 2026-12-22, "Success").
- **Karar (kullanıcı, 2026-12-22): build 102'den sonraki yenilikler 1.0.3 ile çıkacak.** Kod artık 1.0.3 (level 4); ilk 1.0.3 build'i 2026-12-22 akşamı `c5083692` için Codemagic'te başlatıldı, kullanıcı TestFlight'ta deneyecek. Denemeden sonra 1.0.3 incelemeye gider.
- **AdMob onayladı** (2026-12-21): iOS uygulaması "Hazır, reklam sunma etkin", 2 reklam birimi etkin. app-ads.txt ve Marketing URL aynen kalsın.
- **Android derlemesi düzeldi** (16 Aralık'tan beri düşüyordu): `compileSdk` en az 37, GitHub'da Java 21.
- **Futbol maçı testi** ara sıra düşüyordu: berabere maç uzatma ve penaltıya gidince sabit süreye sığmıyordu. Artık bitiş ekranını bekliyor.
- **Uygulama boyutu:** hedef en çok 70 MB (APK 140 MB'tı).
  - Test APK'sı yalnız arm64 (32 bit eski telefonlara ve x86 emülatöre kurulmaz); `--split-debug-info`, semboller Actions çıktısında ("symbols"). Play Store'a APK değil AAB yüklenir.
  - Fotoğraflar en çok 384 px, WebP kalite 40; kapaklar kalite 50. Yeni fotoğrafta `tool/compress_items.py` aynı ayarı uygular. Sıkıştırılmış dosyaları yeniden sıkıştırma, kalite düşer.
  - Katalogda kullanılmayan 53 görsel dosyası silindi (git geçmişinde var).
- **Sürüm seviyesi (`AppConfig.level`, şu an 6 = 1.0.4; 1.0.3 = 4; 1.0.2 = 3; 1.0.1 = 2):** istemci `x-emu-level` başlığı gönderir; 1.0 göndermez, 0 sayılır.
  - Yeni kategori eklerken: level'i 1 artır, `catalog_categories.min_level`'i o kategoride yeni level yap. Eski sürüm odaya girince çökmez, "güncelle" mesajı görür.
  - Yeni sürüm YAYINA GİRDİKTEN sonra: `update emu_aa.app_release set latest_level = <level>;` (açılışta güncelleme uyarısı çıkar).
- **Hata kayıtları:** `select * from emu_aa.client_errors order by id desc;` Yalnız Dart hataları ve yalnız release derlemede. Kod adları gizlidir; okumak için Codemagic `build/symbols` + `flutter symbolize`. Yerel iOS çökmeleri App Store Connect / Xcode'da.
- Gizlilik metni 1.5 (hata kayıtları bölümü), onay sürümü 1.6: kullanıcılar yeniden onay verir.
- Davet sayfası ve tanıtım sayfasında App Store düğmesi var (site deposu).

## Sürüm 1.0.4 hazırlığı ve eksik SQL'ler (2026-12-27)
- **1.0.3 App Store'da yayında** (2026-12-25, mağaza kaydından doğrulandı). Kod 1.0.4, `AppConfig.level` 6. Yayına girince (önce değil): `update emu_aa.app_release set latest_level = 6;`
- **SQL çalıştırıldı:** `supabase/bekleyen_2026-12-27.sql` (2026-12-27, sunucudan doğrulandı). İçinde: `20261230000000_friend_request_user`, `20270104000000_player_character`, `20270109000000_photo_blocks` (üçü de sunucuda eksikti), `update_room`, katalog düzeltmeleri, `latest_level = 4`.
- **Jeton hatası düzeldi:** `showRewardBurst` 2,2 sn sonra en üstteki ekranı kapatıyordu; jeton alınca açılan maç kapanıyordu. Süreyle kapanan pencerede `nav.pop()` yerine `closeRoute` kullan. Test: `token_burst_test.dart`.
- **Ortak Oyuncu:** rakibin seçimi ve önündeki takımlar iki taraf seçene kadar gizli (`HiddenCrest`); geri sayım ve buton piksel. Ekran çekimi: `flutter test tool/shots/ortak_test.dart --update-goldens`.
- **Yenilikler metni:** `docs/magaza/APPSTORE_METIN.md`. App Store görselleri yenilendi (10 görsel, Apple sınırı; futbol ve boks başta, `docs/magaza/yukle_6_9`, `yukle_6_5`, `yukle_6_3`); App Store Connect'e kullanıcı yükleyecek. `6_5_inc` eski settir, yüklenmez.
- **Penaltı yazısı:** rakip atarken "KALECİ SENSİN" kalecinin üstüne biniyordu; dikeyde yukarı alındı.
- **Ortak Oyuncu "HEPSİ":** ikinci seçen de ilk seçenle aynı tam listeyi görür (`CommonMatch.listed`); uymayan takıma basınca "Bu eşleşme olmuyor, başkasını seç" yazar. Eksik takımlardan rakibin seçimi anlaşılmasın diye.

## Sürüm 1.0.3 ve uzaktan fotoğraf kapatma (2026-12-22)
- **Ortak Oyuncu daveti (2026-12-27, 1.0.3'te YOK, 1.0.4 ile çıkar):** odası veritabanında değil, yalnız yayın kanalında; iki kişiliktir. Kodun son harfi ilk dördünden hesaplanır (`isDuelCode`): davet bağlantısı ve normal "Odaya katıl" kutusu bu kodu tanıyıp bekleme salonunu açar. `MatchLink` bir kez kopunca yeni kanalını 2 saniyede bir kapatıyordu, düzeldi (`test/match_link_reconnect_test.dart`, bütün çevrimiçi maçlar). Arkadaş listesinden çağırma yok: `friend_invite` yalnız `rooms` tablosundaki odayı kabul eder.
- Sürüm 1.0.3, `AppConfig.level` 4. Build 105 (`d8edaffd`) 2026-12-24 20:15 incelemeye gönderildi, onaylanınca otomatik yayınlanır; o ana dek 1.0.2 yayında. Yayına girince: `update emu_aa.app_release set latest_level = 4;`
- **Düzeltme (2026-12-27):** `20270109000000_photo_blocks.sql` çalıştırıldı sanılıyordu, sunucuda yoktu; 2026-12-27'de çalıştırıldı.
- **İhlal bildirimi gelince:** `insert into emu_aa.photo_blocks(key, note) values ('lionel_messi', 'kim, ne zaman');` Anahtar: `kişi` (bütün kategoriler), `kategori.kişi` ya da `kategori.*`. Geri açmak: satırı sil. Telefonlar açılışta ve uygulamaya dönünce (en çok 30 dakikada bir) listeyi alır; fotoğrafın yerine baş harfli yedek kart çıkar. 1.0.2 ve öncesinde çalışmaz. Dosya paketin içinde kalır: sonraki sürümde fotoğrafı kalıcı sil.
- **Futbolda oyuncu değiştirme (2026-12-23):** top rakipteyken PAS tuşu DEĞİŞTİR olur (`_Sim.switchPlayer`), oyuncuya dokunmak da çalışır; seçim ~2,7 sn otomatik değişmez. Önceden savunmadaki seçim hemen siliniyordu. KAP'a çift basma kaldırıldı. Çevrimiçide işaretli oyuncu iki telefonda aynı (`k0`/`k1`). Test: `football_modes_test.dart`.
- **Çevrimiçi dövüşte seçim (2026-12-23):** iki telefon bağlanınca herkes dövüşçüsünü seçer (25 sn, sonra en güçlüsü). Seçim mesajlarda `pk` ile gider; `pk` yollamayan eski sürümle (1.0.2) iki taraf en güçlüsüyle çıkar. Tenis, motor, okçuluk, atletizm, yüzme ve diğer tek sporculu dallarda çevrimiçi seçim HENÜZ yok. Test: `online_pick_test.dart`.
- Bu iki değişiklik build 105'te var, 104'te yok. Gönderim anında TestFlight'ta 105 kurulumu görünmüyordu; iki gerçek telefonla denendiği doğrulanmadı.
- Kod: `lib/core/photo_block.dart`, `Item.image`, `AppUpdate.refreshPhotos`; test: `test/photo_block_test.dart`.
- Görsel kaynakları ekranının başında hak ihlali için iletişim adresi yazar.

## Kişi fotoğrafları kararı, sahalara ayrıntı eklendi (2026-12-22)
- **Kişi fotoğrafları (kullanıcının kararı):** dünyaca ünlü yabancıların fotoğrafı durur. Türk ünlüler (Arda Güler, Kenan Yıldız, Fatih Terim, Okan Buruk hariç) ve küçük spor dalları (birkaç dünya yıldızı hariç) baş harfli kart; listeler `tool/pixel_map2.py` içinde `TURKISH`, `SMALL_SPORTS`, `FAMOUS`. Bunlara yeni fotoğraf ekleme. Uygulama 20-30 bin kullanıcıya ulaşınca yabancılar da kaldırılacak: `tool/pixel_map2.py` `PEOPLE_PHOTOS = False`, sonra `make_pixel_icons.py` ve `build_catalog.py`, artık kullanılmayan fotoğraf dosyaları silinir, yeni sürüm çıkar. Fotoğrafsız hâlin tamamı `claude/unlu-fotografsiz-yedek` dalında (commit 5364f7b); o dalı silme. Sebep: kişinin görüntü hakkı, fotoğrafın lisansı bunu kapsamaz.
- Lisansı onaylanmamış 11 kişi (`UNCLEAR`) kart olarak kalır. Hakkı şüpheli ya da yanlış model 5 araba ve Miranda çizimle değişti.
- Kalan fotoğraflar Commons/Flickr açık lisanslı; Flickr kaynaklıların lisansı bu ortamdan doğrulanamadı. `assets/music` dosyalarının kaynağı kayıtlı değil.
- **Saha kenarı:** `lib/match/sideline3d.dart`. Dal başına `SideScene` (yedekler, hakem masası, kameraman, çadır, kulübe, tekne…). Yalnız görüntü; `JoySettings.effects` kapalıysa çizilmez. Yeni dal eklerken buraya sahnesini ekle.
- **Okçuluk:** `_arrow` (karbon gövde, çelik uç, üç tüy), `_stuck` (saplanmış ok), `_range3d` (alan). Yay başın yanında tutulur, yüzü kapatmaz. Çekim: `OK=350 flutter test tool/shots/view3d_test.dart --name '^atis_archery dikey'`.

## Yarış direksiyonu ve hassas kontroller (2026-12-22)
- **Yarış (3B):** joystick artık direksiyon: yana itiş dönüş hızını verir (`_MSim.step(steer:)`), bırakınca araç geri savrulmaz. Ortadayken yolu hafifçe tutar (`_roadDir`), dar virajdan önce biraz yavaşlar (`_cornerSpeed`). Eskiden hedef yön geriden gelen kameraya göre hesaplanıyordu, sağa sola savrulmanın sebebi buydu; kamera yönünü kontrole bir daha bağlama. 2B'de yön sahaya göre, yumuşatılmış.
- Çevrimiçi: misafir direksiyonu `s` alanıyla yollar; `s` yoksa (eski sürüm ya da 2B) host eski gibi `j` yönünü kullanır.
- `JoySettings.fine` / `fine2`: ortadaki küçük titremeyi saymayan, az itince az tepki veren ince ayar. Yarış, snowboard, kayakla atlama ve okçuluk nişanında kullanılır; yelken dümeni de yumuşak döner.
- Ölçüm: `flutter test --dart-define=LOG=true test/view3d_test.dart --name "Takip"` (saniyedeki savrulma: titrek elle eskiden ~4, şimdi ~0,4).

## Bütün oyunların kontrolleri (2026-12-22)
- `JoySettings.ease`: elle koşturulan oyuncunun hızı ~0,1 sn'de oturur, parmak titreyince oyuncu titremez (futbol, basketbol, tenis/voleybol/masa tenisi, düello, sörf). Yeni oyunda da joystick'i doğrudan hıza yazma, bunu kullan.
- Futbol `_go`: yüz açıyla döner; eskiden tam geriye dönüşte takılıyordu.
- Çevrimiçi misafir: basketbol, tenis, dövüş ve yarışta `glide(dt)` iki durum arasını doldurur (0,25 sn haber gelmezse durur). Basketbolda misafirin savunmacı seçimi de host gibi yapışkan (`switchT2`).
- Koşu, yüzme, triatlon, pentatlon: aynı tuşa 0,09 sn içinde gelen ikinci dokunuş parmak sekmesidir, ceza yok.
- Testler: `test/controls_test.dart`.

## Reytingler ve detaylı futbol (2026-12-22)
- **Reyting:** `lib/match/ratings.dart`. Futbolcu, basketbolcu ve voleybolcular elle puanlandı (genel + HIZ/ŞUT/GÜÇ; kaleci REFLEKS/AYAK/GÜÇ; voleybol HIZ/SMAÇ/GÜÇ). `ratingSeason = '2026-27'`; yeni sezonda tablo ve bu sabit güncellenir. `*` ile biten satır zirve dönemi (bırakanlar). Puanlar EMU'nun değerlendirmesi, başka oyundan alınmadı. Diğer dallar katalogdaki 1-10 puandan hesaplanır. Yalnız uygulamada; hakem/jüri puanını ve sunucuyu etkilemez.
- **Futbol:** saha 40×60 → 52×78 (`kW`, `kH`), stadyum `grow` ile büyür; maç 90 sn. Topa bir kişi çıkar, diğerleri adam/alan tutar; hücumda koşu, ara pası, kanattan orta ve kafa, şut bloğu, ÇALIM (top sendeyken KAP tuşu), faul ve serbest vuruş, oyuncu başına enerji. Aynı motor hentbol, hokey ve su topunda da var.
- Çevrimiçi mesajlar bilerek eski ölçüde (40×60, 60 sn) gider: 1.0.1 ile de uyumlu, değiştirme.
- Denge ölçümü: `flutter test tool/shots/football_stats_test.dart` (gol, şut, yığılma, mesafeye göre gol oranı).
- **Katalog:** kaldırılan çift kayıtlar kaynakta `~` ile başlar (dağıtılmaz ama eski odalar tanır); ad düzeltmelerinde kimlik `KEEP_ID` ile korunur. Sunucudaki katalogda eski adlar ve çift kayıtlar duruyor (seed çalıştırılmadı).

## Kendi oyunu olan olimpik dallar (2026-12-21)
- **Dokuz yeni oyun:** sörf, kaykay, binicilik, yelken, modern pentatlon, spor tırmanış, triatlon, snowboard, kayakla atlama. Artık düelloya ya da başka dalın oyununa gitmezler.
  - `lib/match/action_sim.dart`: kurallar, botlar, çevrimiçi durum (`ActSport`, `ActSim`). Bot oyuncuyla aynı tuşlara basar (`ai`).
  - `lib/match/action_paint.dart`: 3B çizim (`_Rig` + `_body`: eklemli sporcu). 2 boyut ayarında aynı çizim, daha tepeden kamera.
  - `lib/match/action_match.dart`: ekran, kontroller, göstergeler. `ActionMatchScreen.debugAuto` yalnız görüntü almak için.
- **Masa tenisi:** `tennis_match.dart` içinde `table: true`. Vole yok, servis önce kendi yarıda seker, servis iki sayıda bir değişir.
- Yönlendirme `result_screen.dart` → `olympicGame` (yeni anahtarlar: surf, skate, horse, sail, pentathlon, climb, triathlon, snowboard, skijump, pingpong).
- Puan: 8 sporcuda 10-8-6-5-4-3-2-1; 4 sporcuda (sörf, kaykay, binicilik, kayakla atlama) 10-7-4-2.
- Denge ölçümü: `flutter test --dart-define=LOG=true test/action_match_test.dart`. Görüntü: `flutter test tool/shots/view3d_test.dart --name "dal_|masa"`.
- Gerçek telefonda ve iki telefonla çevrimiçi henüz denenmedi (çevrimiçi yalnız simülasyonla sınandı).

## Motor yarışında çarpışma (2026-12-21)
- Araçlar artık daire değil, yönüyle dönen dikdörtgen (`_MSim._overlap`, `_collide`, `_bump`). Ölçü çizimden: `vehicleFootprint` (`vehicles3d.dart`). Araç çizimi değişirse orası da değişmeli; test çizimle karşılaştırır. Pervane, kanat ve balon sayılmaz (diğer araçların üstünden geçer).
- Izgara kimse değmeyecek şekilde kurulur (`sim.grid`). Botlar yanında boşluk varsa sollar, yoksa takip eder; duran aracın yanından süzülür.
- Botların hızı ve viraj ayarı eski tempoya göre yeniden ayarlandı. EGE SAHİL'in imkânsız dar virajı genişletildi. Yarış süre sınırı 75 → 90 sn.
- Testler: `test/motor_match_test.dart` (4 kadro, 4 parkur; iç içe geçme, takılma, titreme). Ayrıntılı sayılar: `--dart-define=LOG=true`.

## Gerçeğe benzeyen araçlar, kategoriye uygun hakem, yeni paletler (2026-12-21)
- **Araçlar:** 60 otomobil gerçek ölçülerinden kuruluyor (`lib/match/car_specs.dart` + `vehicles3d.dart`), 27 arazi/su/hava aracı `crafts3d.dart`. Marka, logo ve sponsor yazısı bilerek YOK (marka hakkı); plakada EMU yazar. 2B üstten görünüm aynı modelden, bir kez çizilip saklanır.
- **Hayvan, yüz, olimpiyat:** yanlış çizilen hayvanlar düzeltildi, spor kategorilerindeki bütün sporcuların yüzü elle tanımlı, "Kano ve kayak" kürek oyununu açar. `test/catalog_looks_test.dart` yeni kart eklenince eksik görünümü yakalar.
- **Hakem:** her kategorinin konusu, üslubu ve iki senaryosu var: `lib/game/judge_voice.dart` (cihaz) ve `supabase/functions/judge/voice.ts` (sunucu); ikisi aynı olmalı (`test/judge_voice_test.dart`). Yeni kategori eklenince ikisine de yazılır. Sunucu, konu dışına kayan ya da seçim adı anmayan yorumu bir kez yeniden ister. `PROMPT_VERSION = 6`.
- **Yeni hakem sunucuya yüklendi** (kullanıcı, 2026-12-22). Hakem kodu değişince proje klasöründe yeniden: `npx --yes supabase functions deploy judge --project-ref nhbaodkiztfgclwmetsu --use-api`
- 10 yeni palet eklendi (toplam 25).
  2026-12-22: bu 10 palet elle yeniden yazıldı (kimlikler aynı). Kural: iki büyük düğme ayrı renk ailesinden,
  HEMEN OYNA zemine karşıt; `test/palette_test.dart` benzer palet eklenirse kırılır.
- Dolapta satın alma mesajı AL düğmesinin yerinde durur, kartların üstüne binmez (`test/wardrobe_test.dart`).
- 40 yeni giyim (`OutfitItem.isNew`; mağazada "Yeni gelenler", dolapta YENİ etiketi), 6 top, 5 gol efekti, 5 forma,
  4 çerçeve, 5 unvan. Yeni parça eklerken İngilizce adı `en_strings.dart`'a yaz (`test/outfit_test.dart` denetler).
- Dövüş 3B: hakem hep arkada durur; art arda dizilen dövüşçüler yalnız çizimde iki yana açılır (`_CSim.spread`).
- Penaltı yakınlaştırma düğmeleri dikeyde skor tabelasının altında.
- Futbol santrasında oyuncular ve top iç içe görünmez (`kickoff()`, `_Sim.ballView`).

## 3 boyutlu Kur ve Oyna maçları (2026-12-21)
- Kullanıcı istedi: bütün Kur ve Oyna sporları perspektif 3 boyutlu. Oyun mantığı (sim) değişmedi, yalnız çizim. Tam 3B motor (Unity vb.) bilerek kullanılmadı: boyut, ısınma ve piksel tarz.
- Ortak katman: `lib/match/view3d.dart` (kamera, `CamRig`, `Mesh3D`, derinlik sırası), `venue3d.dart` (stadyum/salon, seyirci, dönen EMU panoları), `models3d.dart` (araçlar, ağaç, hacimli hayvan). Her sporun çizicisinde `_paint3d`; düz zemin çizimi iki görünümde ortaktır.
- Ayar: joystick ayarlarında "3 boyutlu maç" (varsayılan açık). Kapalıyken eski 2B görünüm. Aynı telefonda iki kişilik futbol hep 2B.
- Yatayda 3B tuval dönmez, kamera kenardan bakar (kendi kalen solda). Okçuluk ailesinde kamera her iki yönde atıcının arkasındadır.
- Motorda kamera aracın arkasında: joystick yukarı = ileri, yana = dönüş, aşağı = fren (`chaseSteer`). Küçük harita eklendi. Kontrol hassasiyeti `chaseSteer` içindeki 0.6 çarpanı.
- Düzeltilen eski hata: maç yazısı ("BAŞLA!" vb.) kaybolurken basılı joystick kopuyordu (`ValueKey('controls')`, silme).
- Görüntü almak: `flutter test tool/shots/view3d_test.dart` (`SHOT_2D=1` ile 2B).
- **Bekleyen:** gerçek telefonda akıcılık/ısınma ve motor hassasiyeti denenmedi.

## 1.0.2 yapılacakları (2026-12-21, kullanıcı onayladı)
1. **2. ipucu: YAPILDI (2026-12-22).** Reklam yerine 5 elmas (`Wallet.hintGemPrice`, fiyatı kullanıcı seçti), Pro'da ücretsiz, elması yetmeyene düğme görünmez, maçta bir kez. Kullanıcı 1.0.2'yi telefonda denedi, sorun yok dedi. Kullanıcı 1.0.2'ye çok şey eklediğini söyledi: yeni özellik önermeden önce sor.
2. **Eksik fotoğraflar (yalnız dünyaca ünlü yabancılar için aranır):** ~110 kişi baş harfli branş kartıyla duruyor (Türk rapçiler 18, güreş 13, tekvando 13, halter 11 …), uygun lisanslı fotoğraf bulunursa değiştir. Araç ve kurallar "Sonra yapılacaklar"da.
3. **Android AdMob:** kimlikler hâlâ test kimliği, kazanç yok. Kullanıcı AdMob'da Android uygulamasını ve reklam birimlerini açacak; kimlikler `lib/core/ads.dart` ve `AndroidManifest.xml`'e yazılacak.
4. **Sürüm 1.0.2 yapıldı** (2026-12-22, `pubspec.yaml` ve `AppConfig.version`), `AppConfig.level` 3 oldu. **1.0.2 YAYINA GİRİNCE (önce değil)** kullanıcıya şu iki SQL verilecek: `update emu_aa.app_release set latest_level = 3;` ve `update emu_aa.catalog_categories set min_level = 3 where id = 'olympic_sports';` İkincisi şart: aynı dal 1.0.1'de düello/kayak/bisiklet, 1.0.2'de yeni oyun açar; iki sürüm çevrimiçi eşleşirse maç bozulur ya da rakip hiç gelmez

## Reklam geliri ve davet ödülü (2026-12-20)
- Günlük bedava jeton 10 → **5**, reklamla jeton günde 3 → **5**. Mağazada **günlük sandık** (reklamla, günde 3: 5/8/12 elmas). Maç sonu reklamı en az 5 elmas verir. Ana ekrandaki çark simgesinde reklamlı hak varken altın oynat işareti.
- **SQL çalıştırıldı** (2026-12-21'de sunucuda doğrulandı): `20270107000000_room_build_style.sql` ve `20270108000000_invite_rewards.sql` (davet kodu, iki tarafa 25 elmas, davet eden en çok 10 kişi). Bilinen bekleyen SQL yok.
- İngilizce mağaza metni ve video senaryoları: `docs/magaza/TANITIM.md`.
- **Beş ödüllü reklam yeri** (`AdSlot`, `Ads.watchFor`, ortak pencere `lib/widgets/ad_offer.dart`), parantezde günlük sınır: görev ödülü 2 katı (3), karakteri 1 maç deneme (2), elmas yetmeyince +10 (3), kupada kaybedilen maçı tekrar oynama (kupada 1), görev değiştirme (1).
  - Pro'da reklam yok; deneme, kupa ve görev değiştirme Pro'ya reklamsız verilir. Elmas veren yerler Pro'da çıkmaz.
  - Görev değiştirme yalnız cihazdadır (`mis_swap`), sunucunun listesinin üstüne uygulanır; SQL gerekmez.

## Yeni uygulama ikonu (2026-12-22)
- Kullanıcı seçti: üstte perdeli sahne (taçlı civciv, ayı, siyah kedi, tokmak, "50" levhası, köşelerde birer jeton), altta siyah şeritte kalpli EMU logosu ve "Açık Artırma". Kaynak: `assets/branding/app_icon.png` (1024 px); iOS, Android ve web boyları bundan küçültüldü.
- Karakterler `CharacterAvatar` çiziminden, yazı Amiri Bold (OFL). Kullanıcı kalabalık istemedi: kupa ve elmas bilerek kaldırıldı.
- Açılış ekranı ve uygulama içi logo eski piksel logo, değişmedi.
- **Bekleyen:** gerçek telefonda denenmedi, sonraki build ile görünür. Android'de uyarlanabilir (adaptive) ikon yok; bazı telefonlar ikonu küçültüp çerçeveler.

## Kaldığımız yer (2026-12-18)
- **Onaylandı ve 18 Aralık'ta yayına girdi** (aşağısı gönderim geçmişi). 2026-12-17 18:04'te gönderildi: iOS 1.0 (build 106) + 9 satın alma + 3 abonelik + EMU Pro grubu.
  - Kullanıcı Apple'ın cevabını yazacak. **Reddedilirse:** mesajı oku, sebebi düzelt, yeni build + yeniden gönderim. App Store Connect arayüzü İngilizce; kullanıcıya çok ayrıntılı, adım adım, düğme adlarıyla anlat (bunu açıkça istedi).
  - Apple sadece build 106'yı inceliyor; main'e push incelemeyi etkilemez.
  - App Store hesabı Emrullah adına (bireysel). Paid Apps sözleşmesi, W-8BEN ve banka da onun adına olmalı.
- **Yayın sonrası:** AdMob'da mağaza bilgisi eklendi ve onaylandı. `app-ads.txt` zaten https://halilcuneytturhan.github.io/app-ads.txt adresinde, doğru yayıncı numarasıyla; App Store'da Marketing URL = https://halilcuneytturhan.github.io/ . Gerçek telefonda mağazadan indirip satın alma ve reklamı dene.
- **Başka bir oturum aynı anda çalışıyor:** 2026-12-17/18'de main'e karakter yapma/dolap, giyim parçaları, yazı tipi değişikliği (Pixelify Sans → **Baloo 2**) ve "premium" ana menü geldi. Bunlar build 106'da YOK; bir sonraki build'e girer. Kendi yapmadığın değişikliklere dokunma, `git status`'ta beklenmedik bir şey görürsen kullanıcıya sor.
- **Push'tan önce mutlaka `flutter test` (tüm testler) çalıştır.** Codemagic testlerde düşerse TestFlight'a bir şey gitmez. `flutter analyze` öncesi `flutter pub get` gerekebilir (yoksa `just_audio` bulunamadı hatası).
- Sunucu tarafında bekleyen iş YOK. `supabase/migrations/20270105000000_new_categories.sql` (rapçiler, konsol ve mobil oyunlar) 2026-12-19'da kullanıcı tarafından çalıştırıldı.
  - **`supabase/seed/catalog.sql`'i tam hâliyle ŞİMDİ ÇALIŞTIRMA:** build 106 yeni kategorileri tanımıyor, hızlı eşleşmede denk gelirse maç ekranı çöker. Herkes yeni sürüme geçince çalıştırılabilir.
- `supabase/seed/_parcalar/` git'e eklenmemiş geçici klasör (katalog SQL'inin 5 parçası); silinebilir.

## Bu oturumda yapılanlar (2026-12-16/18, hepsi main'de)
- **Sunucu:** Kullanıcı şunları SQL Editor'de çalıştırdı: `20261230000000_clan_invites`, `20270101000000_random_lot_pool`, `20270102000000_bot_real_names`, `20270103000000_quick_match_size`, `supabase/seed/catalog.sql`. `judge` b5f6d09 sonrası yeniden deploy edildi.
  - `catalog.sql` ~1,1 MB, SQL Editor "Query is too large" diyor. Satır başına bir ifade olduğu için ~230 KB parçalara bölünüp (begin/commit ile) sırayla çalıştırıldı; ilk parça `delete from emu_aa.catalog_items` içerir. Yine gerekirse aynı yöntem.
- **Ödüllü reklam ve elmas (kod):**
  - Maç sonu elmas ödülü: katılım 1, galibiyet 3, herkese açık online galibiyet 5; maçlardan günde en çok 30 (`Wallet.grantMatchGems`, `matchGemsPerDay`). Sonuç ekranının alt çubuğunda "+N elmas kazandın" ve **2 KATINA ÇIKAR** (ödüllü reklam, günde 5, `Ads.watchForDouble`, `AdConfig.doublePerDay`).
  - Jeton bitince `showTokenSheet(context, empty: true)`: "JETONUN BİTTİ" + büyük **REKLAM İZLE, HEMEN OYNA**; jeton gelince pencere kapanır ve maç başlar (günlük 3 jeton reklamı hakkını kullanır).
  - Çark: ücretsiz hak bitince **REKLAMLA TEKRAR ÇEVİR**, günde 1 (`Wallet.canAdSpin/grantAdSpin`, `Ads.watchForSpin`).
  - Tüm reklam yerleri: maç sonu geçiş reklamı (2 maçta 1, en az 3 dk arayla), 2 katı (günde 5), jeton (mağaza/profil/jeton bitti, günde 3), sezon (günde 10), çark (günde 1). Pro'da reklam yok.
  - iOS `Info.plist`: Google'ın önerdiği 50 SKAdNetwork kimliği eklendi.
- **App Store metinleri** (`docs/magaza/APPSTORE_METIN.md`) güncel modlara göre yeniden yazıldı (Kur ve Oyna, 2-4 kişilik oda, 100+ kategori, reklam bölümü, bot doldurma ve BOT etiketi, AI hakem izni, kamera izni istenmiyor).
- **Mağaza görselleri** yeniden üretildi: `flutter test tool/shots/store_test.dart --update-goldens` → `python tool/make_store_shots.py` → `docs/magaza/appstore_1..8.png` (1290x2796). Yükleme setleri (JPG): `docs/magaza/yukle_6_9` (1290x2796), `yukle_6_5` (1284x2778), `yukle_6_3` (1179x2556). Apple her ekran alanı için farklı boyut ister; kullanıcı ilk önce yanlışlıkla 6.1"/6.3" alanına yükledi. `store_test.dart` artık Baloo 2 yazı tipini yükler (yüklenmezse yazılar kutu çıkar).
- **Satın almalar:** App Store Connect'te 15 ürün var; **9'u gönderildi** (Başlangıç, Elmas 50/150/400, Hediye 150/400, Orman, Uzay, Sezon Kartı) + Pro haftalık/aylık/yıllık. **"Sınırlı …" 6 ürün (`emu_limited_*`) bilerek gönderilmedi**: oyunda yalnızca elmasla alınıyor, Apple bulamazsa reddeder. Yeni arayüzde satın almalar ürün sayfasındaki "Add for Review" ile taslak gönderime eklenir; abonelik grubunun (EMU Pro) da gönderime girmesi gerekti.
- **Dikkat (karar bekliyor):** Yapay zekâ izin penceresinde "Google Gemini ve Groq" adları açıkça yazıyor (`result_screen.dart`). Eski kural "AI sağlayıcısının adı uygulamada geçmez" idi; App Store 5.1.2 açıklaması için bilerek eklenmiş olabilir. Kullanıcıya söylendi, dokunulmadı.

## AdMob ve ödeme (2026-12-17)
- AdMob hesabı (yayıncı `pub-6421157294075465`) ödemeleri **Emrullah adına** (bireysel). Ödeme profili adı Emrullah Memduhoğlu; telefon girildi.
- **Avrupa (GDPR) mesajı yayında. W-8BEN onaylandı** (Hizmetler/AdMob stopajı %0, 2029 sonuna kadar geçerli). **Türkiye vergi bilgisi kabul edildi** (bireysel, KDV no yok).
- Ödeme eşiği 200 **TL** (düşük). IBAN ekleme yeri kazanç ~10 $ olana kadar görünmez; o zaman adrese posta ile PIN gelir (Ödemeler > Doğrulama).
- **İlk ödemeden önce:** mali müşavirle GVK 20/B (mobil uygulama geliştirici istisnası) konuşulup o hesap IBAN olarak girilmeli. Kullanıcı bunu ödemeler başlayınca yapacak.
- Android: AdMob uygulama kimliği ve reklam birimleri hâlâ test kimliği (`lib/core/ads.dart`, `AndroidManifest.xml`).
- Vergi soruları kişisel/yasal: genel bilgi ver, mali müşavire yönlendir; TC kimlik, IBAN gibi bilgileri sohbete ya da dosyalara yazma.

## Proje bilgileri
- Depo: `halilcuneytturhan/emu-acik-arttirma`, dal `main`. Her değişiklikten sonra push edilir.
- Flutter uygulaması.
  - iOS: Codemagic, `main`'den build alınır, TestFlight'a kendiliğinden düşer.
  - Android: GitHub Actions (`.github/workflows/android-apk.yml`), çıktısı APK.
- Supabase projesi `nhbaodkiztfgclwmetsu`, şema `emu_aa`, anonim giriş.
  - SQL'ler Dashboard > SQL Editor'de elle çalıştırılır; CLI'nin DB yetkisi yok.
  - Edge Function deploy:
    ```
    npx --yes supabase functions deploy judge --project-ref nhbaodkiztfgclwmetsu --use-api
    ```
  - CLI girişi sık sık başka hesaba (emuastro / emukim) geçiyor. Deploy 403 ya da "Access token not provided" verirse önce `npx supabase login` çalıştır. "You are now logged in" yazısını görmeden devam etme.
- Yerel test: Bu bilgisayardaki Flutter 2026-12-13'te 3.50.3'e güncellendi (`C:\src\flutter`); `flutter test`, `flutter analyze` doğrudan çalışır, pubspec'e dokunmaya gerek yok.
  - Yeni özelliklerin ekran görüntüleri: `flutter test tool/shots/yeni_test.dart --update-goldens` → `tool/shots/out/yeni_*.png`.
  - Web önizleme: `build/web`, `.claude/launch.json` içinde "web" adıyla 8765 portunda.
- Bulut oturumunda: Flutter SDK'yı indirip `flutter test` çalıştır (151 test geçiyor). `dart format`'ı tüm dosyaya çalıştırma, her şeyi yeniden biçimlendiriyor.
- Aynı klasörde birden çok oturum çalışabiliyor. Yerel `main` ile `origin/main` ayrışırsa başka oturumun commit'lerine dokunma: geçici bir worktree'de `origin/main` üstünde çalışıp push et.

## Sunucu durumu (hepsi çalıştırıldı)
- Migration'lar: `20261208` (varlık/rövanş/diziliş), `20261209` (hızlı eşleşme), `20261210` (görünümler), `20261211` (online diziliş), `20261212` (milliyet), `20261213-14` (abonelik), `20261231000000_opener_must_bid` (açan oyuncu pas geçemez; kullanıcı çalıştırdı), `20261229000000_room_category_after_match` (maç sonu kategori değiştirme; kullanıcı çalıştırdı). Doğrulama:
  `select prosrc like '%Açan oyuncu pas geçemez%' from pg_proc where proname = '_advance';`
- Katalog: `supabase/seed/catalog.sql`. 101 kategori, ~3100 seçenek (2026-12-16).
  - Katalog değişirse `python tool/build_catalog.py` ile yeniden üretilir, sonra SQL Editor'de çalıştırılır.
  - Kategorileri silmez, günceller, çünkü odalar kategoriye bağlı.
- Hızlı eşleşme (`quick_match`) test edildi, çalışıyor.

## AI hakem (canlı)
- `supabase/functions/judge`. Gemini ana hakem, Groq yedek. İkisi de olmazsa uygulama yerel kurallarla puanlar; sahte AI sonucu üretilmez.
- Sırlar Supabase > Edge Functions > Secrets'ta girili: `GEMINI_API_KEY`, `GROQ_API_KEY`. İsteğe bağlı: `GEMINI_MODEL`, `GROQ_MODEL`.
- Model adı sabit yazılmaz. Fonksiyon sağlayıcının model listesinden seçer, çünkü `gemini-2.5-flash` ve `llama-3.3-70b` kaldırılmıştı.
  - Gemini'de önce flash-lite (hızlı), sonra flash denenir. Model başına süre sınırı 12 sn.
  - Groq'ta `gpt-oss-120b` seçiliyor.
- Ölçülen yanıt süresi 2-7 sn. Yorumlar Türkçe, takımlar yıldız seçenekleriyle anılır ("Lev Yashin'li kadro").
- Prompt değişirse `judge_core.ts` içindeki `PROMPT_VERSION` artırılır, şu an 6. Yoksa önbellekteki eski yanıtlar döner. Liste modu önbelleği ayrıca `index.ts`'te `:list2` anahtarıyla yenilendi (dövüş/futbol cümleleri için).
- Uygulamada açık: `codemagic.yaml` ve `android-apk.yml` içinde `--dart-define=AI_JUDGE=true`.
- Hata ayıklama: geçici olarak 502 yanıtına `debug: String(e)` ekleyip gerçek sağlayıcı hatasına bak, sonra kaldır.

## Önceki oturumda yapılanlar (2026-12-15/16, hepsi main'de)
- **Modlar (güncel hâl):** Mod ekranında yalnız **NORMAL, GİZEMLİ** (uyum yok, sonuç doğrudan AI; varsayılan) ve **KADRO, GİZEMLİ KADRO** (uyum, diziliş, maç) + tek kişilik 1'DEN 10'A, O MU BU MU. **LİSTE modu kaldırıldı:** enum'dan `list`/`listMystery` silindi; `isList` = `isTable` (doğrudan sonuç). Ayar anahtarları: `list_style` = NORMAL mi (true) KADRO mu (false); `table_style` = NORMAL'in görünümü (true tablo, false liste).
- **Oyun ekranı:** `_list` artık oturumdan gelir (`s.listMode`). NORMAL'de sağ üstteki düğme yalnız tablo ↔ liste görünümünü değiştirir (`table_style`); KADRO'da düğme yok.
- **Online maçlar NORMAL kuralıyla:** `OnlineSession.listMode => true`, `Backend.judgeMatch` `mode: 'list'` gönderir (sunucu zaten destekliyordu, deploy gerekmedi). KADRO yalnız botlu / aynı telefonda.
- **Yüzdeli sonuç:** NORMAL sonucunda renkli çubuk, toplam tam %100 (`winShares` in `evaluator.dart`, AI toplam puanlarından softmax, k=0.12; test `test/win_shares_test.dart`).
- **Hemen oyna penceresi yenilendi** (`setup_screen.dart` `_quickPlay`): mod kartları tarzı `_TypeTile` (BOTLAR / AYNI TELEFON / ONLINE), `_TileChoice` seçenek kutuları, `_SheetButton` büyük düğmeler. ONLINE sekmesinde RAKİP BUL, ODA KUR, KODLA KATIL.
- **Sezon kartı (battle pass) ana sayfada:** "Hemen oyna"nın üstünde `_SeasonBanner` (seviye, ilerleme, kalan gün; dokununca sezon ekranı).
- **Fotoğraflar (başka oturum, `a244247`):** 14 yapay zekâ portresi kaldırıldı; Hamilton, Ferguson, Valverde, Agostini, Gabi, Mustang, Porsche Commons fotoğrafıyla; lisans/yazar kayıtları dolduruldu. Pernell Whitaker'a lakabı yüzünden çiçek çizimi bağlanmıştı, katalogdan çıkarıldı (yanlış fotoğraf dosyaları 2026-12-19'da silindi).
- **İnceleme notu** (`docs/magaza/APPSTORE_METIN.md`): kişi/kulüp/markalarla bağlantı olmadığı cümlesi ve güncel mod adları. Koşullar'da bu açıklama zaten vardı.
- **Test:** `test/bid_table_test.dart` masa görünümünü açıkça seçer. Önizleme görüntüleri: `flutter test tool/shots/yeni_test.dart --update-goldens` → `tool/shots/out/yeni_*.png`.

## Önceki oturumda yapılanlar (2026-12-13 akşam, hepsi main'de)
- **Modlar yer değiştirdi** (`lib/modes/play_mode.dart`, `setup_screen.dart`): eski TABLO artık **NORMAL / GİZEMLİ** (uyum aranmaz, AI doğrudan sonuç, varsayılan, yeşil kart). Ortada LİSTE. Eski NORMAL artık **KADRO / GİZEMLİ KADRO** (uyum, diziliş, maç; lacivert kart). Enum adları (`table`, `normal`…) aynı kaldı, yalnız etiket/sıra/renk değişti. "KADRO" adı geçici, kullanıcı ve Emrullah başka ad seçebilir.
- **Liste modu sonucu:** AI (ve yerel yedek, `evaluator.dart` `_versusLines`) canlı seçenekli kategorilerde sonun sonuna "Dövüşseler: …" ve "Futbol oynasalar: …" cümlelerini ekler; uyum değil yalnız güç. Edge Function deploy edildi.
- **Oyun ekranı** (`auction_screen.dart`): iki kişilik listede resmin altında ad + kim olduğu (`DraftLot.showWho`); sağ üstte duraklat (yalnız yerel maç) ve masa ↔ liste görünüm düğmesi (maç ortasında da). Oyuncu adının altındaki çizgi incedi.
- **Arkadaş odası:** maç bitince oda sahibi sonuç ekranından odadan çıkmadan kategori/mod değiştirir; tekrar oyna oyları sıfırlanır (`OnlineSession.changeRoomCategory`, migration `20261229000000`).
- **Günlük ücretsiz jeton 3 → 10** (`Wallet.dailyTokens`).
- **Katalog:** 69 yeni öğe fotoğrafı eklendi. Bunlardan 61'inin kaydında yazar/lisans eksikti ve uygulama açılışta çöküyordu; `ImageCredit.fromJson` artık eksik alanı boş kabul ediyor.

## Önceki oturumda yapılanlar (2026-12-13, hepsi main'de)
- **Kural:** Pas geçme serbest ama ürünü açan oyuncu pas geçemez, en az 1 EMU verir (kötü ürün de olsa). Süre biterse de 1 ile açılır.
  - Yerel: `lib/game/engine.dart` `_advance`. Online: migration `20261231000000_opener_must_bid.sql`. `BidTable.mustOpen`.
  - Teklif yokken ortada "EN AZ 1" yazar. Kurallar ekranı güncellendi.
- **Gizemli mod:** İpucu artık kartta yazılı (`LotArt`, `ProductStage`).
- **Liste modu:** Sütunlar büyüdü, boşluğu dolduruyor.
- **Yeni TABLO ve GİZEMLİ TABLO modu:** Yayın tabelası görünümü: üstte isim + bütçe kutusu, altta lacivert 5 kutu (`TableColumn` in `lib/widgets/draft_board.dart`). İsimler kelime ortasından bölünmez (`_SlotName`).
- **Ana sayfa:** Oyun modu büyük kartta (`_ModeCard`, DEĞİŞTİR).
- **Mod seçim ekranı:** Bölümlü renkli kartlar (AÇIK ARTIRMA / TEK KİŞİLİK).
- **Kategori ekranı:** Arama çubuğu, grup çipleri (dokununca o bölüme kayar), simgeli bölüm başlıkları, "Tümünü gör".
- **Koşullar 1.5:** EMU'nun parası yok; elmas/karakter/set/sezon kartı tek seferlik satın alım maddesi. `lib/legal/legal_texts.dart` → `python3 tool/build_legal_html.py` → `docs/terms.html`. Sürüm arttığı için kullanıcılar yeniden onay verir.
- **Mağaza malzemeleri (`docs/magaza/`):**
  - `appstore_1..8.png` (1290x2796): ana sayfa, açık artırma (Kur ve Oyna), gizemli, normal, kategoriler, modlar, futbol maçı (hayali oyuncu adları), düello (Kaplan–Gergedan). 2026-12-17'de yeniden üretildi; App Store'a yüklenen bunlar.
  - Üretim: `flutter test tool/shots/store_test.dart --update-goldens` → `python3 tool/make_store_shots.py`.
  - `APPSTORE_METIN.md`: ad, alt başlık, tanıtım, anahtar kelimeler, açıklama, yaş anketi, App Privacy, İngilizce inceleme notu, **13 satın alma ürününün kimlik/tür/fiyat tablosu**.
  - `docs/support.html`: destek sayfası.

## App Store başvurusu
**Aşağıdaki liste yapıldı ve 2026-12-17'de gönderildi; ayrıntı en üstte "Kaldığımız yer"de.**
**GÖNDERİLDİ (2026-12-17 18:04):** iOS 1.0 (build 106) + 9 satın alma + 3 abonelik + EMU Pro grubu, durum "Waiting for Review". Otomatik yayın açık. Reddedilirse Apple'ın mesajına göre düzelt. Onaylanınca: AdMob'da uygulamayı App Store'a bağla (app-ads.txt zaten halilcuneytturhan.github.io/app-ads.txt'de, Marketing URL kökü gösteriyor). "Sınırlı …" (emu_limited_*) 6 ürün bilerek gönderilmedi (yalnızca elmasla). Mağaza görselleri: docs/magaza/yukle_6_9 (6.9"), yukle_6_5, yukle_6_3.

Kullanıcıya adım adım şu liste verildi; hangisinde kaldığını ona sor:
1. Codemagic build'i TestFlight'a düşsün, telefonda dene (açan pas geçemez, Tablo modu, maç).
2. Business: Paid Apps Agreement, banka ve vergi bilgileri.
3. Satın alma ürünleri: "Emu Pro" abonelik grubu (haftalık/aylık/yıllık), tüketilebilir (3 elmas, 2 hediye, sezon kartı), tüketilmeyen (başlangıç, orman, uzay). Tablo `APPSTORE_METIN.md`'de. `emu_char_*` / `emu_limited_*` gerekmez (yalnız elmasla alınıyor).
4. App Information: alt başlık, kategori, gizlilik URL'si, yaş anketi.
5. App Privacy tablosu.
6. 1.0 sürüm sayfası: 8 görsel, metinler, destek URL'si, build seçimi, satın alma ürünlerini sürüme bağlama.
7. İnceleme notu (İngilizce, dosyada).
8. Add for Review → Submit.
- **Dikkat:**
  - `terms.html`, `privacy.html` ve `support.html` GitHub Pages sitesinde (halilcuneytturhan.github.io/emuacikartirma/) güncel ve açık olmalı. Ayrı depodan yayınlanıyorsa oraya da kopyalanmalı.
  - Red riskleri: 4.3 (benzer uygulama) ve 5.2.2 (gerçek kişi/marka). Mağaza görsellerinde gerçek kişi ve marka yok.
- Abonelik ayrıntıları: `docs/DEVIR_NOTU.md`, `docs/ABONELIK_KURULUM.md`.

### AdMob yapılacaklar listesi
Karar (2026-12-17): AdMob ödemeleri ve App Store hesabı Emrullah adına (bireysel). Ödeme profili, W-8BEN, banka ve 20/B hesabı hepsi onun adına olmalı.
- [x] Avrupa (GDPR) mesajı yayında.
- [x] Ödeme profilindeki ad Emrullah olarak düzeltildi. Banka hesabı da onun adına olmalı.
- [x] W-8BEN onaylandı (17 Aralık 2026, 2029 sonuna kadar geçerli): Hizmetler (AdMob) stopajı %0.
- [x] Türkiye vergi bilgileri kabul edildi (bireysel, KDV no yok).
- [x] Ödeme profili adı Emrullah Memduhoğlu.
- [x] Telefon numarası (ödeme profili).
- [ ] Kazanç ~10 $'ı geçince: profildeki adrese posta ile PIN gelir → AdMob > Ödemeler > Doğrulama. Aynı dönemde "Ödeme yöntemleri" açılır → IBAN (Emrullah adına; 20/B hesabı açıldıysa o) → küçük test parasıyla doğrula. Kazanç 0 iken bu bölüm görünmez.
- [ ] **İLK ÖDEME GELMEDEN ÖNCE:** Mali müşavirle konuş; GVK 20/B (mobil uygulama geliştirici istisnası) için ayrı banka hesabı aç ve AdMob'daki IBAN'ı o hesap yap. Ödeme doğrudan IBAN'a yattığı için sonradan düzeltmek zor. Ödeme eşiği şu an 200 TL (düşük; ilk ödeme erken gelebilir).
- [x] `app-ads.txt` sitede hazır (https://halilcuneytturhan.github.io/app-ads.txt), App Store Marketing URL kökü gösteriyor.
- [x] Oyun yayına çıkınca: AdMob'da uygulamayı App Store'a bağla.
- [ ] Apple tarafı (arkadaş kendi adına): Paid Apps sözleşmesi, W-8BEN, banka.
- [ ] Android: AdMob'da Android uygulaması açılınca kimlikler `lib/core/ads.dart` ve `AndroidManifest.xml`'e yazılacak.
- Reklam yerleri (kodda): maç sonu geçiş (2 maçta 1), maç sonu elmas 2 katı (günde 5), jeton (mağaza/profil/jeton bitti penceresi, günde 3), sezon (günde 10), çarkta tekrar çevir (günde 1). iOS Info.plist'te Google'ın 50 SKAdNetwork kimliği var.

## Sonra yapılacaklar
0. **Fotoğraflar (sıradaki iş):**
   - Yapay zekâ portreleri ve eksik lisanslar: BİTTİ (`a244247`, `375cd7c`). Katalogda `ai_generated` yok, lisanssız kayıt yok.
   - Tanju Çolak, Can Uzun, Lennart Karl, Pernell Whitaker, Sinan Şamil Sam, Tom Aspinall: Wikidata'da da Commons'ta da uygun fotoğraf bulunamadı, fotoğrafsız (yedek kart).
   - Başka oturum 2026-12-17'de 207 yeni öğe fotoğrafı ekledi (`3fdc884`, `tool/add_generated_photos.py`, lisanslar `credits.json`'da); kalan eksikler için önce `tool/find_missing_photos.py` çalıştır.
   - **Sayım (2026-12-22):** 3245 seçeneğin hepsinde resim var.
   - Dizi/film/oyun/kahraman kartları (340) ve fotoğrafı konuyu anlatmayan soyut öğeler: `tool/pixel_map2.py` (öğe → motif), motifler `tool/pixel_motifs2.py`. Karakterin kendisi ya da logosu çizilmez.
   - Serbest lisanslı fotoğrafı bulunmayan kişiler (~110): branş simgesi + baş harfler (`PEOPLE`, `render_person`). Kişiye fotoğraf eklenip `credits.json`'a yazılınca çizim devreden çıkar. Üretim: `python tool/make_pixel_icons.py` → `python tool/build_catalog.py`. Kayıpsız WebP, tanesi ~0,5 KB.
   - Kişi fotoğrafında mezar, heykel, imza, duvar resmi, uzaktan ya da kalabalık kare KULLANILMAZ (kullanıcı özellikle istedi); uygun fotoğraf yoksa branş kartı kalsın.
   - Commons araması yoğunken boş sonuç gibi görünen hata döner (`cirrussearch-too-busy-error`); hata alanını kontrol et. Wikidata `wbgetentities` (50 başlık, P18) toplu ve hızlı.
   - Kart görünümü denemesi: `flutter test tool/shots/card_test.dart --update-goldens --dart-define=IDS=...`
   - Kullanıcının isteği: fotoğraflar güncel ve düzgün seçilsin (eski kulüp forması, kötü kırpma). Her bulunanı gözle kontrol et.
   - Dizi/film/oyun karakterlerine fotoğraf konmaz (telif).
- Reklam: ayrıntı yukarıda "AdMob ve ödeme" ve "Bu oturumda yapılanlar"da. Android kimlikleri eksik.
1. Görseli olmayan seçenekler: soyut konulara kendi çizimlerimiz; kişi ve markalar için baş harfli yedek kart.
2. Ücretsiz katman (karar verildi, uygulandı): günlük 10 jeton, reklam 2 maçta bir, ödüllü reklam 1 jeton.
3. Oynanış fikirleri (`docs/YAPILACAKLAR.md`): turnuva, kendi kategorini yaz, bot kişilikleri, günün kategorisi, rozetler.

## Kurallar (kullanıcının istekleri)
- Gizli anahtarlar (service_role, sb_secret, API anahtarları) sohbete yazılmaz ve koda girmez. Sırları kullanıcı kendisi ekler.
- Mağazada canlı olmayan ücretli özellik için "premium" yazısı gösterilmez.
- Uygulamada AI sağlayıcısının adı (Gemini vb.) geçmez.
- Başkasının dallarını kullanıcının sözü olmadan birleştirme. `claude/yayinci-modu` bilerek dışarıda.
- Kullanıcı Türkçe ve samimi konuşur; cevaplar kısa, sade Türkçe.
- Uygulamada AI sağlayıcısının adı (Gemini vb.) geçmez — istisna: yapay zekâ izin penceresinde adlar yazıyor (App Store 5.1.2), karar kullanıcıda.
- Her değişiklikten sonra main'e push; push'tan önce tüm testler.
- `docs/appstore_ekran/` ve `p5.json`'a dokunma (kullanıcı istemedi).
- Kullanıcıya bir şeyi yaptırırken (App Store Connect, AdMob, Supabase) adım adım, ekrandaki düğme adlarıyla ve ayrıntılı anlat; ekran görüntüsü atmasını iste. Kişisel numaraları (TC, IBAN) sohbette/dosyada tekrar etme.

### Detay ve küçük ekran turu (22 Aralık 2026)
- `tool/shots/gezi_test.dart` bütün ana ekranları büyük ve küçük telefonda çeker, taşma olursa düşer (`DIL=en` ile İngilizce). `KUCUK=1` ile `view3d_test` ve `yeni_test` de küçük telefonda çalışır.
- Dar telefonda (375 ve altı) basketbol, tenis, voleybol ve yarışta sağdaki tuş ekrandan taşıyordu: `sideRow` (landscape.dart) artık çubuk ve tuşları birlikte küçültür.
- Dolap: rastgele giydir, hepsini çıkar, 3 kombin (uzun basınca üstüne yazar). Günün fırsatı: `DailyDeal` (her gün bir parça %40 indirimli; fiyat hep `Wardrobe.priceOf`).
- Sonuç: kazananın karakteri, seçili gol efektiyle kutlama (`ConfettiRain`), seri, "Maçın en pahalısı / kelepiri". Botlar satışlara emoji atar (yalnız yerel, `LocalSession._botReact`).
- Yılbaşı karı: `Snowfall`, 15 Aralık - 10 Ocak arası ana ekranda.
- Kafalar: `paintHead` (player_look.dart) sporcunun baktığı yöne göre önden, yandan ya da arkadan çizer; binicilik (kasklı), tırmanma, yüzme, bisiklet ve eskrim kullanır. Alt barda dolgu dokunulan sekmeye kayar (`_BottomBar`), dönünce ana sayfaya gelir; dolgu barın içini doldurur ama taşmaz, rengi paletin oyna düğmesinin sakin hâli (neon/ışıltı istenmedi); ev ve bar hep büyük kalır (küçülen bar denendi, kullanıcı istemedi).
- Futbolun yayın havası: `lib/match/football_show.dart` (part of football_match). Çıkış töreni (`walkOut`), gol sevinci (`celebrate`), ağır çekim tekrar (`_Replay`: her telefon kendi kaydını oynatır, çevrimiçinde ek mesaj yok; host yalnız `pause` süresini uzatır), hava (yalnız görüntü), kulübe/fotoğrafçı/korner bayrağı, kayma izi, konfeti. Tekrar ve tanıtım çevrimiçinde geçilemez.
- Stat bütün sporlarda iki katlı ve çatılı (`venue3d.dart`); dev ekran futbolda skoru, diğerlerinde EMU reklamı gösterir. `JoySettings.effects` kapalıysa eski sade stat çizilir.
- Kullanıcı isteği: maç yazıları ekranı/oyuncuları KAPATMASIN. Tanıtım ince üst şeritte, kadro isimleri sahada, tekrar bilgisi siyah bantta durur.
- Açılış melodisi: `assets/sfx/acilis.m4a`, `tool/make_splash_sound.py` üretir (özgün beste, MuseScore General ses bankası, MIT). Notalar `intro_screen.dart` animasyonunun zamanlarına bağlıdır; animasyon süresi değişirse betikteki `T` de değişmeli. Ses kapalıysa çalmaz.
- Motor yarışı varsayılan olarak teke tektir (`_MSim.duel`, skor 1-0); `JoySettings.teamRace` açılırsa 10 araçlık takım yarışı. Çevrimiçinde misafir girdisindeki `d` alanı yoksa (eski sürüm) ev sahibi 10 araca döner; misafir araç sayısını `cs` uzunluğundan anlar.
- Motor sesi üç devir döngüsüdür (`engine_low/mid/high`), yalnız ses seviyeleri karışır. `setPlaybackRate` KULLANMA: iOS'ta patlama/çıtırtı yapar. Çarpma sesi en çok 0,8 sn'de bir çalar.
- Maçlarda çarpı, duraklat tuşuyla aynı hizada durur ve yatayda çentik payını (`pad.left`) hesaba katar.
- Yarışın görüntü katmanı `lib/match/motor_scene.dart` (part of motor_match): lastik karası, fren izi, toz/duman/kıvılcım, çakıl, lastik bariyer, 3-2-1 levhaları, hız göstergesi, hız hissi. Yarışın kurallarını etkilemez. Ekran dışı parçalar `onView` ile elenir; süs eklerken `test/motor_scene_test.dart`'ı `LOG=true` ile çalıştırıp süreye bak (yatayda ≈ 6 ms).

## Dövüş yenilemesi (22 Aralık 2026)
- `combat_moves.dart` hamleler ve ünlü dövüşçü stilleri, `combat_sim.dart` kurallar + bot + çevrimiçi durum, `combat_body.dart` eklemli gövde pozları, `combat_scene.dart` kamera, tekrar, köşe, yazılar.
- Aynı tuş joystick'e göre farklı vurur: ekranda yukarı kafa, aşağı gövde/bacak. BLOK + joystick = kaçış, ardından kontra.
- Çevrimiçi durumun ilk 19 alanı eski sürümle aynıdır; yeni alanlar yalnız sona eklenir. `_A` sırası da değişmez.
- Sertlik `Discipline.power`, bot hızı `Discipline.pace`. Ayar sonrası `test/combat_match_test.dart` denge çıktısına bak.
- Kan yok (yaş sınırı). Kendi dövüşçünün altında sarı halka yok.

## Üst üste binme denetçisi
- `CAKISMA=8 flutter test tool/shots/view3d_test.dart --name "^(basket|boks) "`: maçı 4 ekran boyutunda rastgele oynatır; çakışan yazı/tuşu, ekrandan ya da çentiğe taşanı "BULGU" diye yazar. `DIL=en` ile İngilizcesi. Yeni maç ekranı ekleyince çalıştır.
- Küçük telefon görüntüsü: `KUCUK=320` (320x568) ya da `KUCUK=1` (375x667).

## Bütün sporlarda dövüşün gövdesi (22 Aralık 2026)
- Kullanıcı dövüşün görüntüsünü çok beğendi, diğer oyunların da benzemesini istedi. Kurallar, botlar ve çevrimiçi mesajlar değişmedi; yalnız çizim değişti.
- `figure3d.dart`: ortak eklemli gövde motoru (dövüş de bunu kullanır; dövüş görüntüsü birebir aynı kaldı). `athlete3d.dart`: `Pose` (duruş), `AthleteMotion` (kareler arası yumuşatma, adım, yön), `AthleteLook` (forma), `AthletePainter` (çizim), `hitBurst`, `spotBeams`, `seated`, `officialLook`.
- Yeni hareket eklemek: `Pose` kur, `m.ease(q.build(), hız)` ile yumuşat, `AthletePainter(...)..ground()..paint(extra: [...])`. Birim metre; `athleteK` = 1 metrenin saha birimi. 2 boyutta aynı çizim `flatCam3d` ile çağrılır.
- Eski `footballer_figure.dart` silindi; kullanan kalmadı.
- Curlingde iki süpürgeci yalnız görüntüdür.
- Hareketlere bakmak: `FILM=105 ADIM=5 flutter test tool/shots/view3d_test.dart --name "^(basket|atis_weights) film"` art arda 16 kare çeker (`tool/shots/out/film_*`). `saha_*` buz hokeyi, hentbol, su topu gibi futbol kökenli dalları gösterir.
- **Top teması:** `athlete3d.dart` sonunda `clearBall` (topu gövdeden iter), `feetOff` (ayağı topun yüzeyinde durdurur), `palm`/`holdBoth` (avuç yüzeye değer). Top yalnız çizimde kayar; kurallar, `sim.ball` ve çevrimiçi mesaj aynı. Futbolda `_ballSetup` → oyuncular → `_ballSettle`; tenis grubunda `_touch`/`_face`/`_ballSpot`. Test: `test/ball_contact_test.dart`.
- Topa yakın çekim: `TOP=1 FILM=150 ADIM=3 flutter test tool/shots/view3d_test.dart --name '^basket film'` (yanındaki .txt topun yerini verir).
- Saha kenarındaki insanlar (`sideline3d.dart` `_body`) ve yelken mürettebatı da aynı gövdeyle; yüzleri `sideFace(i)`.

## Futbolda ek süre (31 Aralık 2026)
- Dört yarının da (45, 90, 105, 120) sonunda ek süre var: gol, faul ve duran toplara göre 1-6 dakika (`_Sim._playAdded`). Süre dolunca atak sürüyorsa (`_attackOn`) hakem bekler; en çok 12 dakika (≈ 12 sn) daha. Buz hokeyi, hentbol ve su topunda yok (`PitchRules.hasAdded`).
- Ek sürede `time` yarı bitişinin 0,01 sn önünde tutulur; çevrimiçi mesaja `ek` alanı ve gollere 4. değer eklendi, eski sürüm bunları yok sayar. Test: `test/added_time_test.dart`.
