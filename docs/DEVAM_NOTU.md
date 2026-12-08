# Devam notu: oyun, AI hakem, görseller (2026-12-08)

Yeni hesapta/oturumda buradan devam et. Bu not oyun ve sunucu tarafını anlatır. Abonelik (EMU Pro, App Store) için: `docs/DEVIR_NOTU.md`. Uzun vadeli liste: `docs/YAPILACAKLAR.md`.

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
- Aynı klasörde birden çok oturum çalışabiliyor. Yerel `main` ile `origin/main` ayrışırsa başka oturumun commit'lerine dokunma: geçici bir worktree'de `origin/main` üstünde çalışıp push et.

## Sunucu durumu (hepsi çalıştırıldı)
- Migration'lar: `20261208` (varlık/rövanş/diziliş), `20261209` (hızlı eşleşme), `20261210` (görünümler), `20261211` (online diziliş), `20261212` (milliyet), `20261213-14` (abonelik).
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

## Bu oturumda yapılanlar
- **Oyun içi:**
  - Sıradaki oyuncuda fosfor vurgu.
  - Ayrılanlara "AYRILDI" etiketi.
  - Rövanş: 5 sn geri sayım, online'da oy sayısı.
  - 3-2-1 başlangıç sayacı.
  - Altın paralar, havuzda oyuncu dilimleri, "HARCANAN" kutusu.
  - Sahada sürükle-bırak diziliş. Mevki uyumu puanı etkiler.
  - Gizemli ürün yazısı artık 5,2 sn.
- **Sonuç ekranı:**
  - "Hakeme sorduk…" metni.
  - Düzenli performans kartı.
  - Anasayfa düğmesi.
- **Ana ekran:**
  - Hemen Oyna'nın altında yan yana **Rakip bul** ve **Adını yaz**.
  - Ad yoksa avatarda altın nokta.
  - Altta **Kategori seç** ve **Nasıl oynanır?** düğmeleri.
- **Ad:**
  - Tek ad, `lib/widgets/name_sheet.dart`. Botlarda, aynı telefonda ve online'da kullanılır.
  - Profilde kalemle de değiştirilir.
- **Rakip bul:**
  - Hata göstermez, eşleşene kadar arar ve yeniden dener.
  - 15 sn sonra "Daha geniş kapsamlı rakipler aranıyor" notu çıkar.
  - Jeton yalnızca eşleşince harcanır. Ad yoksa önce ad penceresi açılır.
- **Kategoriler sayfası:** Geri butonu var, üstteki kırmızı başlık sabit.
- **Diğer:**
  - 3. oyuncu rengi siyah yerine mavi (`0xFF2F72D6`).
  - Oda kodu hep büyük harf.
  - Devam kartında beyaz bayrakla "Tamamen ayrıl".
  - "Nasıl oynanır" bölümlü kartlarla yenilendi.
- **Görseller (Wikimedia Commons, lisans doğrulamalı):**
  - Hayvan, yemek, yer, icat, bayrak, mitolojik yaratık, araç, eşya, ev ve tatil kategorileri.
  - Başka bir oturum Openverse ve Wikidata ile sporcu ve diğer fotoğrafları ekledi.
  - Kaynaklar uygulamadaki Hakkında ekranında listelenir.
  - Araçlar: `tool/find_item_photos.py` → `tool/fetch_item_photos.py` → `tool/build_catalog.py`.
  - Marka logosu ve kulüp arması kullanılmaz. Kulüpler için özgün piksel armalar var.
  - Mackolik gibi sitelerden fotoğraf alınmaz: telif ajansa ait.

## Yapılacaklar (sıradaki)
1. **Yeni build al ve telefonda dene:**
   - AI hakem sonuçları ve sonuç ekranında süre: 2-7 sn bekleme göze batıyor mu?
   - Rakip bul (iki cihazla), ad düğmesi, kategoriler başlığı.
2. **Görseli olmayan seçenekler:**
   - Soyut konular (süper güçler, büyüler, meslekler, krallık, hayalindeki ev vb.) için kendi çizimlerimiz. Nim görsel aracı bağlı ama `/mcp` ile yetkilendirilmesi gerekiyor.
   - Kişi, marka ve karakterler için şık yedek kart: baş harfler ve kategori rengi.
3. **Ücretsiz katman kararı:** Notlarda "günde 3 maç + 2 maçta bir reklam" yazıyor, kodda günde 5 jeton var ve reklam yok. Karar verilip uygulanacak. Ayrıntı `docs/YAPILACAKLAR.md` "Ücretsiz / Premium" bölümünde.
4. **Abonelik sandbox testi ve App Store gönderimi:** `docs/DEVIR_NOTU.md`.
5. **Yayın öncesi:**
   - Ekran görüntüleri ve inceleme notu.
   - 5.2.2 riski: futbolcu fotoğrafları. Kullanıcı ilgililerle konuştuğunu söyledi; yalnız lisanslı Commons/Openverse fotoğrafları kullanılıyor.
6. **Oynanış fikirleri** (`docs/YAPILACAKLAR.md`): turnuva modu, kendi kategorini yaz, bot kişilikleri, günün kategorisi, rozetler.

## Kurallar (kullanıcının istekleri)
- Gizli anahtarlar (service_role, sb_secret, API anahtarları) sohbete yazılmaz ve koda girmez. Sırları kullanıcı kendisi ekler.
- Mağazada canlı olmayan ücretli özellik için "premium" yazısı gösterilmez.
- Uygulamada AI sağlayıcısının adı (Gemini vb.) geçmez.
- Başkasının dallarını kullanıcının sözü olmadan birleştirme. `claude/yayinci-modu` bilerek dışarıda.
- Kullanıcı Türkçe ve samimi konuşur; cevaplar kısa, sade Türkçe.
