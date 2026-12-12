"""Online oyun sunucu işlevlerinin uçtan uca testi (yerel PostgreSQL).

Her çağrı AYRI bir psql bağlantısıyla, `authenticated` rolü ve farklı bir
kullanıcı kimliğiyle yapılır: yani her oyuncu bağımsız bir istemcidir ve
yalnızca sunucunun döndürdüğü herkese açık durumu görür.

Kullanım:
  PGHOST=/var/tmp/emupg PGPORT=54329 PGDATABASE=emu python3 supabase/tests/online_flow_test.py
"""
import json
import os
import random
import subprocess
import sys
import uuid

PSQL = ["psql", "-X", "-q", "-t", "-A", "-v", "ON_ERROR_STOP=1", "-U", "postgres"]
FAILS = []


def run_sql(sql, user=None):
    pre = ""
    if user:
        pre = f"select set_config('request.jwt.claim.sub', '{user}', false); set role authenticated;\n"
    p = subprocess.run(PSQL + ["-c", pre + sql], capture_output=True, text=True, env=os.environ)
    if p.returncode != 0:
        errs = [l for l in p.stderr.splitlines() if l.startswith("ERROR:")]
        raise RuntimeError(errs[0][6:].strip() if errs else (p.stderr.strip() or "hata"))
    out = [l for l in p.stdout.strip().splitlines() if l.strip() and l.strip() != "SET"]
    return out[-1] if out else ""


def rpc(user, fn, *args):
    def lit(a):
        if a is None:
            return "null"
        if isinstance(a, bool):
            return "true" if a else "false"
        if isinstance(a, int):
            return str(a)
        return "'" + str(a).replace("'", "''") + "'"
    return json.loads(run_sql(f"select emu_aa.{fn}({', '.join(lit(a) for a in args)})::text", user))


def expect_error(label, fn):
    try:
        fn()
    except RuntimeError as e:
        return str(e)
    FAILS.append(f"{label}: hata bekleniyordu")
    return None


def check(cond, label):
    if not cond:
        FAILS.append(label)
        print("  BAŞARISIZ:", label)


def max_bid(budget, picks):
    rem = 5 - picks
    return 0 if rem <= 0 else budget - (rem - 1)


def play_match(n, mode, seed):
    rng = random.Random(seed)
    users = [str(uuid.uuid4()) for _ in range(n)]
    room = rpc(users[0], "create_room", "Oyuncu1", "island_bag", mode, n)
    check(room.get("maxPlayers") == n, "oda boyutu kurulumdaki kişi sayısı")
    for i, u in enumerate(users[1:], 2):
        room = rpc(u, "join_room", room["code"].lower(), f"Oyuncu{i}")
    check(len(room["players"]) == n, f"{n} oyuncu odada")
    err = expect_error("hazır olmadan başlatma", lambda: rpc(users[0], "start_match", room["id"]))
    check(err and "hazır" in err, "herkes hazır olmadan başlamaz")
    for u in users[1:]:
        rpc(u, "set_ready", room["id"], True)
    err = expect_error("oda sahibi olmayan başlatma", lambda: rpc(users[1], "start_match", room["id"]))
    check(err is not None, "yalnızca oda sahibi başlatır")
    st = rpc(users[0], "start_match", room["id"])
    mid = st["id"]

    # Gizli tablolar istemciye kapalı.
    for t in ("match_secrets", "catalog_items", "match_actions", "judge_cache"):
        e = expect_error(t, lambda t=t: run_sql(f"select count(*) from emu_aa.{t}", users[1]))
        check(e is not None, f"{t} istemciden okunamaz")

    seen_secret_leak = False
    steps = 0
    tested_dupe = tested_wrong = tested_stale = tested_timeout = tested_reconnect = False
    while st["status"] == "playing":
        steps += 1
        if steps > 2000:
            FAILS.append("maç kilitlendi")
            break
        if mode == "mystery" and st["currentItem"] is not None:
            seen_secret_leak = True
        turn = st["turn"]
        u = users[turn]
        # Sırası olmayan oyuncu
        if not tested_wrong:
            other = users[(turn + 1) % n]
            e = expect_error("sırasız", lambda: rpc(other, "pass_bid", mid, str(uuid.uuid4()), st["lotId"], st["version"]))
            check(e and "Sıra" in e, "sırası olmayan oyuncu işlem yapamaz")
            tested_wrong = True
        # Süre dolumu (sunucu saatiyle)
        if not tested_timeout and steps == 3:
            run_sql(f"update emu_aa.matches set deadline = now() - interval '5 seconds' where id = '{mid}'")
            e = expect_error("süre", lambda: rpc(u, "pass_bid", mid, str(uuid.uuid4()), st["lotId"], st["version"]))
            check(e and "Süre" in e, "süre dolunca işlem reddedilir")
            before = st["version"]
            st = rpc(users[(turn + 1) % n], "tick", mid)
            check(st["version"] == before + 1, "tick süre dolan oyuncuyu pas geçirir")
            tested_timeout = True
            continue
        me = st["players"][turn]
        mx = max_bid(me["budget"], len(me["picks"]))
        action = str(uuid.uuid4())
        if mx > st["price"] and rng.random() < 0.55:
            amount = st["price"] + 1 + rng.randrange(min(3, mx - st["price"]))
            # Rezervi aşan teklif
            if mx + 1 <= 20 and rng.random() < 0.05:
                e = expect_error("rezerv", lambda: rpc(u, "place_bid", mid, str(uuid.uuid4()), st["lotId"], st["version"], mx + 1))
                check(e and "en fazla" in e, "rezervi aşan teklif sunucuda reddedilir")
            new = rpc(u, "place_bid", mid, action, st["lotId"], st["version"], amount)
        else:
            new = rpc(u, "pass_bid", mid, action, st["lotId"], st["version"])
            if st["highBidder"] < 0 and mx >= 1:
                opened = (new["lotIndex"] == st["lotIndex"] and new["highBidder"] == turn and new["price"] == 1) or \
                         (len(new["sales"]) > len(st["sales"]) and new["sales"][len(st["sales"])]["winner"] == turn
                          and new["sales"][len(st["sales"])]["price"] == 1)
                check(opened, "açan oyuncu pas geçemez: pası 1 ile açmak sayılır")
        if not tested_dupe:
            again = rpc(u, "pass_bid", mid, action, st["lotId"], st["version"])
            check(again["version"] == new["version"], "aynı işlem kimliği iki kez uygulanmaz")
            tested_dupe = True
        elif not tested_stale and new["turn"] is not None:
            nu = users[new["turn"]]
            e = expect_error("eski sürüm", lambda: rpc(nu, "pass_bid", mid, str(uuid.uuid4()), new["lotId"], st["version"]))
            check(e and "güncel" in e, "eski durum sürümüyle işlem reddedilir")
            tested_stale = True
        st = new
        if not tested_reconnect and len(st["sales"]) >= 2:
            snap = rpc(users[-1], "get_match", mid)
            check(snap["version"] == st["version"] and snap["sales"] == st["sales"],
                  "yeniden bağlanan istemci güncel durumu alır")
            tested_reconnect = True
        for p in st["players"]:
            check(p["budget"] >= 5 - len(p["picks"]), "bütçe rezervi korunur")

    check(not seen_secret_leak, "gizemli modda satılmamış kimlik gönderilmez")
    check(len(st["sales"]) == n * 5, f"{n} oyuncu: {n*5} satış")
    check(all(len(p["picks"]) == 5 for p in st["players"]), "herkes 5 seçim")
    items = [s["item"] for s in st["sales"]]
    check(len(set(items)) == len(items), "bir seçenek iki kez satılmaz")
    spent = sum(20 - p["budget"] for p in st["players"])
    check(spent == sum(s["price"] for s in st["sales"]), "para yalnızca satışta bir kez düşer")
    e = expect_error("bitmiş maç", lambda: rpc(users[0], "pass_bid", mid, str(uuid.uuid4()), None, st["version"]))
    check(e is not None, "bitmiş maçta işlem yapılamaz")
    outsider = str(uuid.uuid4())
    e = expect_error("yabancı", lambda: rpc(outsider, "get_match", mid))
    check(e is not None, "odaya üye olmayan maçı göremez")
    print(f"  {n} oyuncu / {mode}: {len(st['sales'])} satış, {steps} adım")


def room_size_limit():
    users = [str(uuid.uuid4()) for _ in range(3)]
    room = rpc(users[0], "create_room", "Sahip", "island_bag", "normal", 2)
    room = rpc(users[1], "join_room", room["code"], "İkinci")
    check(room["maxPlayers"] == 2 and room["mode"] == "normal" and room["categoryId"] == "island_bag",
          "katılan kişi oda ayarlarını sunucudan alır")
    e = expect_error("2 kişilik odaya 3. oyuncu", lambda: rpc(users[2], "join_room", room["code"], "Üçüncü"))
    check(e is not None and "dolu" in e, "2 kişilik oda dolunca katılım reddedilir")
    e = expect_error("geçersiz oda boyutu", lambda: rpc(users[0], "create_room", "X", "island_bag", "normal", 5))
    check(e is not None, "oda boyutu 2-4 dışında reddedilir")
    print("  oda boyutu sınırı: tamam")


def main():
    room_size_limit()
    for i, (n, mode) in enumerate([(2, "normal"), (3, "mystery"), (4, "normal"), (4, "mystery"), (2, "mystery")]):
        play_match(n, mode, i)
    if FAILS:
        print("\nBAŞARISIZ:", *sorted(set(FAILS)), sep="\n - ")
        sys.exit(1)
    print("\nTüm online akış testleri geçti.")


if __name__ == "__main__":
    main()
