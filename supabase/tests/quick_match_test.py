"""Hızlı eşleşme, bot doldurma, sunucu botları, tepkiler ve kaçma cezası testi.

Kullanım (online_flow_test.py ile aynı yerel veritabanı):
  PGHOST=/var/tmp/emupg PGPORT=54329 PGDATABASE=emu python3 supabase/tests/quick_match_test.py
"""
import os
import sys
import uuid

sys.path.insert(0, os.path.dirname(__file__))
from online_flow_test import FAILS, check, expect_error, max_bid, rpc, run_sql  # noqa: E402


def admin(sql):
    return run_sql(sql)


def main():
    a, b, c = (str(uuid.uuid4()) for _ in range(3))

    # 1) İlk oyuncu yeni eşleşme odası açar, ikinci oyuncu aynı odaya düşer.
    ra = rpc(a, "quick_match", "Ayşe", "normal")
    check(ra["isPublic"] is True and ra["fillAt"] is not None, "eşleşme odası herkese açık ve bekleme süreli")
    rb = rpc(b, "quick_match", "Bora", "normal")
    check(rb["id"] == ra["id"], "ikinci oyuncu bekleyen odaya katılır")
    check(len(rb["players"]) == 2, "odada 2 oyuncu")
    # Aynı oyuncu tekrar basarsa aynı odaya döner.
    again = rpc(a, "quick_match", "Ayşe", "normal")
    check(again["id"] == ra["id"], "tekrar basınca aynı bekleme odası")
    # Farklı modu arayan ayrı odaya gider.
    rc = rpc(c, "quick_match", "Cem", "mystery")
    check(rc["id"] != ra["id"], "farklı mod ayrı odada eşleşir")

    # 2) Süre dolmadan başlamaz; dolunca boş koltuklar botlarla doldurulur.
    p = rpc(a, "poll_quick", ra["id"])
    check(p["status"] == "lobby", "süre dolmadan maç başlamaz")
    admin(f"update emu_aa.rooms set fill_at = now() - interval '1 second' where id = '{ra['id']}'")
    p = rpc(b, "poll_quick", ra["id"])
    check(p["status"] == "playing" and p["matchId"], "süre dolunca maç başlar")
    mid = p["matchId"]
    st = rpc(a, "get_match", mid)
    bots = [pl for pl in st["players"] if pl.get("bot")]
    check(len(st["players"]) == 4 and len(bots) == 2, "4 koltuk: 2 oyuncu + 2 bot")
    check(st["left"] == [], "botlar 'ayrıldı' sayılmaz")
    check(st["isPublic"] is True, "maç herkese açık odadan")

    # 3) Tepkiler: listedeki emoji kabul, başkası reddedilir, sürüm değişmez.
    v0 = st["version"]
    st = rpc(a, "react", mid, "👏")
    check(len(st["reactions"]) == 1 and st["reactions"][0]["emoji"] == "👏", "tepki gönderildi")
    check(st["version"] == v0, "tepki maç sürümünü değiştirmez")
    st = rpc(a, "react", mid, "😂")
    check(len(st["reactions"]) == 1, "1,5 sn içinde ikinci tepki yok sayılır")
    e = expect_error("serbest metin", lambda: rpc(a, "react", mid, "merhaba"))
    check(e and "Geçersiz" in e, "serbest metin tepki olarak gönderilemez")

    # 4) Maçı oyna: insanlar küçük teklif verir/pas geçer, botlar sunucuda oynar.
    users = {0: a, 1: b}
    steps = 0
    bot_moves = 0
    while st["status"] == "playing":
        steps += 1
        if steps > 3000:
            FAILS.append("maç kilitlendi")
            break
        turn = st["turn"]
        if turn is None:
            st = rpc(a, "get_match", mid)
            continue
        if st["players"][turn].get("bot"):
            # Bot düşünme süresini beklemeden geç: sırası 3 sn önce başlamış gibi.
            admin(f"update emu_aa.matches set deadline = now() + make_interval(secs => turn_seconds - 3) where id = '{mid}'")
            before = st["version"]
            st = rpc(a, "tick", mid)
            check(st["version"] > before, "bot sırası gelince oynar")
            bot_moves += 1
            continue
        u = users[turn]
        pl = st["players"][turn]
        mx = max_bid(pl["budget"], len(pl["picks"]))
        if st["price"] + 1 <= mx and st["price"] < 3:
            st = rpc(u, "place_bid", mid, str(uuid.uuid4()), st["lotId"], st["version"], st["price"] + 1)
        else:
            st = rpc(u, "pass_bid", mid, str(uuid.uuid4()), st["lotId"], st["version"])
    check(st["status"] == "finished", "botlu maç biter")
    check(bot_moves > 0, "botlar hamle yaptı")
    check(all(len(pl["picks"]) == 5 for pl in st["players"]), "herkes (botlar dahil) 5 seçim yaptı")
    for pl in st["players"]:
        check(pl["budget"] >= 0, "bütçe eksiye düşmez")

    # 5) Kaçma cezası: herkese açık maçtan 3 kez kaçan 5 dk eşleşemez.
    d = str(uuid.uuid4())
    for k in range(3):
        r = rpc(d, "quick_match", "Deniz", "normal")
        admin(f"update emu_aa.rooms set fill_at = now() - interval '1 second' where id = '{r['id']}'")
        r = rpc(d, "poll_quick", r["id"])
        check(r["status"] == "playing", f"kaçış maçı {k + 1} başladı")
        run_sql(f"select emu_aa.leave_match('{r['id']}')", d)
    e = expect_error("ceza", lambda: rpc(d, "quick_match", "Deniz", "normal"))
    check(e and "dakika" in e, "3 kaçıştan sonra eşleşme yasağı")

    # 6) Kendi odasını herkese açık yapan oda sahibi: hızlı eşleşen ona da katılır.
    h, j = str(uuid.uuid4()), str(uuid.uuid4())
    room = rpc(h, "create_room", "Hakan", "island_bag", "normal", 3)
    e = expect_error("yetkisiz", lambda: rpc(j, "set_room_public", room["id"], True))
    check(e is not None, "yalnızca oda sahibi herkese açar")
    rpc(h, "set_room_public", room["id"], True)
    # Önceki testlerdeki bekleyen normal odalar dolsun/kapansın diye onları kapat.
    admin("update emu_aa.rooms set status = 'finished' where fill_at is not null and status = 'lobby'")
    rj = rpc(j, "quick_match", "Jale", "normal")
    check(rj["id"] == room["id"], "hızlı eşleşme oyuncunun herkese açık odasına katılır")

    if FAILS:
        print("BAŞARISIZ:")
        for f in FAILS:
            print(" -", f)
        sys.exit(1)
    print("Hızlı eşleşme testleri geçti.")


if __name__ == "__main__":
    main()
