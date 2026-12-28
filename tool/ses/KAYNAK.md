# Ses kaynakları

`assets/sfx` altındaki efektler gerçek kayıttır, kod ses üretmez. Hangi dosyanın
hangi kayıttan kesildiği `arttirma.py` içinde yazılıdır (`e:` ile başlayanlar
earshot, diğerleri `klasör/ad`).

- **earshot** (npm `@storytype/sounds-earshot`): Leon Lin, MIT, https://github.com/Leonxlnx/earshot. Lisans metni: `assets/sfx/earshot.LICENSE.txt`. Kaynak kayıtları CC0.
- **game-sound-effects** 0.2 (npm): OpenGameArt, Freesound (FSD50K) ve Kenney kayıtları, CC0 1.0.
- **win**: notaları burada yazılı, trompet, korno ve timpani MuseScore General ses bankasından (MIT).
- **count_3/2/1, go, intro ve tribün (crowd_*, applause)**: `muzik.py`. Notalar orada yazılı, çalgılar earshot; tribün tek kayıttan (OpenGameArt). `arttirma.py`den sonra çalıştırılır.
- **acilis.m4a**: `tool/make_splash_sound.py`, aynı ses bankası.
