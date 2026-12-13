# Devam notu: oyun, AI hakem, App Store başvurusu (2026-12-13)

Yeni hesapta/oturumda buradan devam et. **Şu an App Store başvurusu yapılıyor** (aşağıda "App Store başvurusu"). Bu not oyun ve sunucu tarafını anlatır. Abonelik (EMU Pro, App Store) için: `docs/DEVIR_NOTU.md`. Uzun vadeli liste: `docs/YAPILACAKLAR.md`.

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
- Yerel test:
  - `pubspec.yaml` içindeki `sdk: ^3.14.2` satırını geçici olarak `^3.13.0` yap; `flutter test`, `flutter analyze` ve `flutter build web` bununla çalışır.
  - Sonra `git checkout pubspec.yaml pubspec.lock`. Bu değişiklik asla commit edilmez.
  - Web önizleme: `build/web`, `.claude/launch.json` içinde "web" adıyla 8765 portunda.
- Bulut oturumunda: Flutter SDK'yı indirip `flutter test` çalıştır (151 test geçiyor). `dart format`'ı tüm dosyaya çalıştırma, her şeyi yeniden biçimlendiriyor.
- Aynı klasörde birden çok oturum çalışabiliyor. Yerel `main` ile `origin/main` ayrışırsa başka oturumun commit'lerine dokunma: geçici bir worktree'de `origin/main` üstünde çalışıp push et.

## Sunucu durumu (hepsi çalıştırıldı)
- Migration'lar: `20261208` (varlık/rövanş/diziliş), `20261209` (hızlı eşleşme), `20261210` (görünümler), `20261211` (online diziliş), `20261212` (milliyet), `20261213-14` (abonelik), `20261231000000_opener_must_bid` (açan oyuncu pas geçemez; kullanıcı çalıştırdı). Doğrulama:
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
- Prompt değişirse `judge_core.ts` içindeki `PROMPT_VERSION` artırılır, şu an 3. Yoksa önbellekteki eski yanıtlar döner.
- Uygulamada açık: `codemagic.yaml` ve `android-apk.yml` içinde `--dart-define=AI_JUDGE=true`.
- Hata ayıklama: geçici olarak 502 yanıtına `debug: String(e)` ekleyip gerçek sağlayıcı hatasına bak, sonra kaldır.

## Son oturumda yapılanlar (2026-12-13, hepsi main'de)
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

## Sonra yapılacaklar
1. Görseli olmayan seçenekler: soyut konulara kendi çizimlerimiz; kişi ve markalar için baş harfli yedek kart.
2. Ücretsiz katman (karar verildi): günlük 10 jeton, reklam 2 maçta bir, ödüllü reklam 1 jeton.
3. Oynanış fikirleri (`docs/YAPILACAKLAR.md`): turnuva, kendi kategorini yaz, bot kişilikleri, günün kategorisi, rozetler.

## Kurallar (kullanıcının istekleri)
- Gizli anahtarlar (service_role, sb_secret, API anahtarları) sohbete yazılmaz ve koda girmez. Sırları kullanıcı kendisi ekler.
- Mağazada canlı olmayan ücretli özellik için "premium" yazısı gösterilmez.
- Uygulamada AI sağlayıcısının adı (Gemini vb.) geçmez.
- Başkasının dallarını kullanıcının sözü olmadan birleştirme. `claude/yayinci-modu` bilerek dışarıda.
- Kullanıcı Türkçe ve samimi konuşur; cevaplar kısa, sade Türkçe.
