# Devam notu: oyun, AI hakem, App Store başvurusu (2026-12-16)

Yeni hesapta/oturumda buradan devam et. Önce `git pull`, sonra aşağıdaki "Kaldığımız yer" bölümünü oku. **Şu an App Store başvurusu yapılıyor** (aşağıda "App Store başvurusu"). Bu not oyun ve sunucu tarafını anlatır. Abonelik (EMU Pro, App Store) için: `docs/DEVIR_NOTU.md`. Uzun vadeli liste: `docs/YAPILACAKLAR.md`.

## Kaldığımız yer (2026-12-16)
- Her şey `main`'de ve push edildi (son kod commit'i `375cd7c`). Kullanıcı bu sürümle yeni Codemagic build'i alacak; TestFlight'ta deneyip geri bildirim verecek.
- Bekleyen kararlar: "KADRO" mod adı (geçici), ödüllü reklam +1 mi +2 jeton mu, online'da KADRO da olsun mu (şu an yok).
- Sıradaki büyük iş: fotoğraflar (aşağıda "Sonra yapılacaklar" 0. madde) ve App Store başvurusu.
- **Push'tan önce mutlaka `flutter test` (tüm testler) çalıştır.** Codemagic build'i testlerde düşerse TestFlight'a hiçbir şey gitmez (bir kez oldu: varsayılan mod değişince 9 test düştü).
- Aynı klasörde ikinci bir Claude oturumu çalışabiliyor; `git status`'ta senin yapmadığın değişiklik görürsen dokunma, kullanıcıya sor.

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
- Katalog: `supabase/seed/catalog.sql`. 67 kategori, 1486 seçenek.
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
- Prompt değişirse `judge_core.ts` içindeki `PROMPT_VERSION` artırılır, şu an 3. Yoksa önbellekteki eski yanıtlar döner. Liste modu önbelleği ayrıca `index.ts`'te `:list2` anahtarıyla yenilendi (dövüş/futbol cümleleri için).
- Uygulamada açık: `codemagic.yaml` ve `android-apk.yml` içinde `--dart-define=AI_JUDGE=true`.
- Hata ayıklama: geçici olarak 502 yanıtına `debug: String(e)` ekleyip gerçek sağlayıcı hatasına bak, sonra kaldır.

## Son oturumda yapılanlar (2026-12-15/16, hepsi main'de)
- **Modlar (güncel hâl):** Mod ekranında yalnız **NORMAL, GİZEMLİ** (uyum yok, sonuç doğrudan AI; varsayılan) ve **KADRO, GİZEMLİ KADRO** (uyum, diziliş, maç) + tek kişilik 1'DEN 10'A, O MU BU MU. **LİSTE modu kaldırıldı:** enum'dan `list`/`listMystery` silindi; `isList` = `isTable` (doğrudan sonuç). Ayar anahtarları: `list_style` = NORMAL mi (true) KADRO mu (false); `table_style` = NORMAL'in görünümü (true tablo, false liste).
- **Oyun ekranı:** `_list` artık oturumdan gelir (`s.listMode`). NORMAL'de sağ üstteki düğme yalnız tablo ↔ liste görünümünü değiştirir (`table_style`); KADRO'da düğme yok.
- **Online maçlar NORMAL kuralıyla:** `OnlineSession.listMode => true`, `Backend.judgeMatch` `mode: 'list'` gönderir (sunucu zaten destekliyordu, deploy gerekmedi). KADRO yalnız botlu / aynı telefonda.
- **Yüzdeli sonuç:** NORMAL sonucunda renkli çubuk, toplam tam %100 (`winShares` in `evaluator.dart`, AI toplam puanlarından softmax, k=0.12; test `test/win_shares_test.dart`).
- **Hemen oyna penceresi yenilendi** (`setup_screen.dart` `_quickPlay`): mod kartları tarzı `_TypeTile` (BOTLAR / AYNI TELEFON / ONLINE), `_TileChoice` seçenek kutuları, `_SheetButton` büyük düğmeler. ONLINE sekmesinde RAKİP BUL, ODA KUR, KODLA KATIL.
- **Sezon kartı (battle pass) ana sayfada:** "Hemen oyna"nın üstünde `_SeasonBanner` (seviye, ilerleme, kalan gün; dokununca sezon ekranı).
- **Fotoğraflar (başka oturum, `a244247`):** 14 yapay zekâ portresi kaldırıldı; Hamilton, Ferguson, Valverde, Agostini, Gabi, Mustang, Porsche Commons fotoğrafıyla; lisans/yazar kayıtları dolduruldu. Pernell Whitaker'a lakabı yüzünden çiçek çizimi bağlanmıştı, katalogdan çıkarıldı (dosya `assets/items/pernell_whitaker.jpg` duruyor, kullanılmıyor; `can_uzun.jpg`, `lennart_karl.jpg`, `tanju_colak.jpg` de yanlış ve kullanılmıyor, silinebilir).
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
  - `appstore_1..8.png` (1290x2796): ana sayfa, açık artırma, gizemli, tablo, kategoriler, modlar, futbol maçı (hayali oyuncu adları), düello (Kaplan–Gergedan).
  - Üretim: `flutter test tool/shots/store_test.dart --update-goldens` → `python3 tool/make_store_shots.py`.
  - `APPSTORE_METIN.md`: ad, alt başlık, tanıtım, anahtar kelimeler, açıklama, yaş anketi, App Privacy, İngilizce inceleme notu, **13 satın alma ürününün kimlik/tür/fiyat tablosu**.
  - `docs/support.html`: destek sayfası.

## App Store başvurusu (sıradaki adımlar)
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

## AdMob ve vergi (kullanıcının yapacakları, 2026-12-17)
Karar (2026-12-17): AdMob ödemeleri ve App Store hesabı Emrullah adına (bireysel). Ödeme profili, W-8BEN, banka ve 20/B hesabı hepsi onun adına olmalı.
- [x] Avrupa (GDPR) mesajı yayında.
- [x] Ödeme profilindeki ad Emrullah olarak düzeltildi. Banka hesabı da onun adına olmalı.
- [x] W-8BEN onaylandı (17 Aralık 2026, 2029 sonuna kadar geçerli): Hizmetler (AdMob) stopajı %0.
- [x] Türkiye vergi bilgileri kabul edildi (bireysel, KDV no yok).
- [x] Ödeme profili adı Emrullah Memduhoğlu.
- [x] Telefon numarası (ödeme profili).
- [ ] Kazanç ~10 $'ı geçince: profildeki adrese posta ile PIN gelir → AdMob > Ödemeler > Doğrulama. Aynı dönemde "Ödeme yöntemleri" açılır → IBAN (Emrullah adına; 20/B hesabı açıldıysa o) → küçük test parasıyla doğrula. Kazanç 0 iken bu bölüm görünmez.
- [ ] **İLK ÖDEME GELMEDEN ÖNCE:** Mali müşavirle konuş; GVK 20/B (mobil uygulama geliştirici istisnası) için ayrı banka hesabı aç ve AdMob'daki IBAN'ı o hesap yap. Ödeme doğrudan IBAN'a yattığı için sonradan düzeltmek zor. Ödeme eşiği şu an 200 TL (düşük; ilk ödeme erken gelebilir).
- [ ] Oyun yayına çıkınca: AdMob'da uygulamayı App Store'a bağla; geliştirici sitesine `app-ads.txt` koy.
- [ ] Apple tarafı (arkadaş kendi adına): Paid Apps sözleşmesi, W-8BEN, banka.
- [ ] Android: AdMob'da Android uygulaması açılınca kimlikler `lib/core/ads.dart` ve `AndroidManifest.xml`'e yazılacak.
- Reklam yerleri (kodda): maç sonu geçiş (2 maçta 1), maç sonu elmas 2 katı (günde 5), jeton (mağaza/profil/jeton bitti penceresi, günde 3), sezon (günde 10), çarkta tekrar çevir (günde 1). iOS Info.plist'te Google'ın 50 SKAdNetwork kimliği var.

## Sonra yapılacaklar
0. **Fotoğraflar (sıradaki iş):**
   - Yapay zekâ portreleri ve eksik lisanslar: BİTTİ (`a244247`, `375cd7c`). Katalogda `ai_generated` yok, lisanssız kayıt yok.
   - Tanju Çolak, Can Uzun, Lennart Karl, Pernell Whitaker, Sinan Şamil Sam, Tom Aspinall: Wikidata'da da Commons'ta da uygun fotoğraf bulunamadı, fotoğrafsız (yedek kart).
   - Fotoğrafı olmayan 91 sporcu (güreş, halter, tekvando, sutopu, okçuluk…): `tool/find_athlete_photos.py`.
   - Kullanıcının isteği: fotoğraflar güncel ve düzgün seçilsin (eski kulüp forması, kötü kırpma). Her bulunanı gözle kontrol et.
   - Dizi/film/oyun karakterlerine fotoğraf konmaz (telif).
- Reklam: iOS AdMob kimlikleri girili; Android birimleri boş ve uygulama kimliği test kimliği. Günde 10 ücretsiz jetonla ödüllü reklam +1 jeton zayıf kalıyor, +2 önerildi (karar bekliyor).
1. Görseli olmayan seçenekler: soyut konulara kendi çizimlerimiz; kişi ve markalar için baş harfli yedek kart.
2. Ücretsiz katman (karar verildi, uygulandı): günlük 10 jeton, reklam 2 maçta bir, ödüllü reklam 1 jeton.
3. Oynanış fikirleri (`docs/YAPILACAKLAR.md`): turnuva, kendi kategorini yaz, bot kişilikleri, günün kategorisi, rozetler.

## Kurallar (kullanıcının istekleri)
- Gizli anahtarlar (service_role, sb_secret, API anahtarları) sohbete yazılmaz ve koda girmez. Sırları kullanıcı kendisi ekler.
- Mağazada canlı olmayan ücretli özellik için "premium" yazısı gösterilmez.
- Uygulamada AI sağlayıcısının adı (Gemini vb.) geçmez.
- Başkasının dallarını kullanıcının sözü olmadan birleştirme. `claude/yayinci-modu` bilerek dışarıda.
- Kullanıcı Türkçe ve samimi konuşur; cevaplar kısa, sade Türkçe.
