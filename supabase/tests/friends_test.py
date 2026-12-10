"""Çevrimiçi arkadaş işlevlerinin testi (yerel PostgreSQL).

Her çağrı ayrı bir psql bağlantısıyla, `authenticated` rolü ve farklı bir
kullanıcı kimliğiyle yapılır.

Kullanım:
  PGHOST=/var/tmp/emupg PGPORT=54329 PGDATABASE=emu python3 supabase/tests/friends_test.py
"""
import json
import os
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


def rpc(user, sql):
    out = run_sql(f"select coalesce(emu_aa.{sql}::text, 'null');", user)
    return json.loads(out) if out else None


def check(name, ok):
    print(("OK   " if ok else "FAIL ") + name)
    if not ok:
        FAILS.append(name)


def fails(user, sql, msg):
    try:
        rpc(user, sql)
        return False
    except RuntimeError as e:
        return msg in str(e)


users = [str(uuid.uuid4()) for _ in range(3)]
for u in users:
    run_sql(f"insert into auth.users(id) values ('{u}');")
a, b, c = users
sfx = users[0][:4]
na, nb, nc = f"Ali{sfx}", f"Ayse{sfx}", f"Can{sfx}"

p = rpc(a, f"presence_ping('{na}')")
check("ad kaydedilir", p["registered"] and not p["taken"])
rpc(b, f"presence_ping('{nb}')")
check("başkasının adı alınamaz", rpc(c, f"presence_ping('{na.upper()}')")["taken"])
check("kayıtsız istek atamaz", fails(c, f"friend_request('{na}')", "no_profile"))
rpc(c, f"presence_ping('{nc}')")

check("bilinmeyen ad bulunamaz", fails(a, "friend_request('Yokboyle_xx')", "not_found"))
check("kendine istek atılamaz", fails(a, f"friend_request('{na}')", "self"))
check("istek gönderilir", rpc(a, f"friend_request('{nb.lower()}')")["status"] == "sent")
check("tekrar istek: already", rpc(a, f"friend_request('{nb}')")["status"] == "already")
sb = rpc(b, "friends_state()")
check("karşı tarafta gelen istek", [x["nickname"] for x in sb["incoming"]] == [na])
check("ping bekleyen isteği sayar", rpc(b, f"presence_ping('{nb}')")["incoming"] == 1)
check("onaysız davet olmaz", fails(a, f"friend_invite('{b}', 'ABCDE')", "not_friends"))
run_sql(f"select emu_aa.friend_respond('{a}', true);", b)
sa = rpc(a, "friends_state()")
check("onaydan sonra arkadaş ve çevrimiçi", sa["friends"] == [{"user": b, "nickname": nb, "online": True}])

run_sql(f"update emu_aa.player_profiles set last_seen = now() - interval '5 minutes' where user_id = '{b}';")
check("sinyal yoksa çevrimdışı", rpc(a, "friends_state()")["friends"][0]["online"] is False)

cat = "zz_friends_test"
run_sql(f"insert into emu_aa.catalog_categories(id, rule_version, data_version, primary_criterion, criteria) values ('{cat}', 1, 'x', 'x', '[]') on conflict do nothing;")
room = "Q" + "".join(ch for ch in sfx.upper() if ch in "ABCDEFGHJKLMNPQRSTUVWXYZ23456789").ljust(4, "Z")[:4]
run_sql(f"insert into emu_aa.rooms(code, host, category_id) values ('{room}', '{a}', '{cat}') on conflict do nothing;")
check("olmayan odaya davet olmaz", fails(a, f"friend_invite('{b}', 'ZZZZZ')", "room_not_found"))
run_sql(f"select emu_aa.friend_invite('{b}', '{room}');", a)
inv = rpc(b, f"presence_ping('{nb}')")["invites"]
check("davet karşıya düşer", len(inv) == 1 and inv[0]["room"] == room and inv[0]["nickname"] == na)
run_sql(f"select emu_aa.invite_dismiss({inv[0]['id']});", b)
check("davet kaldırılır", rpc(b, "friends_state()")["invites"] == [])

rpc(c, f"friend_request('{na}')")
check("karşılıklı istek doğrudan arkadaş yapar", rpc(a, f"friend_request('{nc}')")["status"] == "accepted")
run_sql(f"select emu_aa.friend_respond('{c}', false);", a)
run_sql(f"select emu_aa.friend_remove('{c}');", a)
check("arkadaş silinir", [x["nickname"] for x in rpc(a, "friends_state()")["friends"]] == [nb])

run_sql(f"delete from auth.users where id = '{b}';")
check("hesap silinince bağlar da gider", rpc(a, "friends_state()")["friends"] == [])

print("\n" + ("HEPSİ GEÇTİ" if not FAILS else f"{len(FAILS)} BAŞARISIZ"))
sys.exit(1 if FAILS else 0)
