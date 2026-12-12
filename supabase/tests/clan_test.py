"""Çevrimiçi klan işlevlerinin testi (yerel PostgreSQL).

Her çağrı ayrı bir psql bağlantısıyla, `authenticated` rolü ve farklı bir
kullanıcı kimliğiyle yapılır.

Kullanım:
  PGHOST=/var/tmp/emupg PGPORT=54329 PGDATABASE=emu python3 supabase/tests/clan_test.py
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


users = [str(uuid.uuid4()) for _ in range(4)]
for u in users:
    run_sql(f"insert into auth.users(id) values ('{u}');")
a, b, c, d = users

clan = rpc(a, "clan_create('Kartallar', 'krt', 2, 'crown', 'Ali')")
check("kurucu klanı kurar", clan["name"] == "Kartallar" and clan["tag"] == "KRT" and clan["founder"])
code = clan["code"]
check("kod 6 karakter", len(code) == 6)
check("iki klan kurulamaz", fails(a, "clan_create('Diger', 'dg', 0, 'shield', 'Ali')", "already_in_clan"))

j = rpc(b, f"clan_join('{code.lower()}', 'Ayşe')")
check("koda katılır (küçük harf de olur)", j["code"] == code and len(j["members"]) == 2 and not j["founder"])
check("yanlış kod reddedilir", fails(c, "clan_join('ZZZZZZ', 'Can')", "clan_not_found"))

rpc(b, "clan_update_me(120, array['roar'], 'Ayşe', 'skull')")
g = rpc(a, "clan_get()")
names = [m["nickname"] for m in g["members"]]
check("üyeler XP'ye göre sıralı", names == ["Ayşe", "Ali"])
check("kurucu olmayan rozeti değiştiremez", g["badge"] == "crown")
check("emot kaydedilir", g["members"][0]["emotes"] == ["roar"])
rpc(b, "clan_update_me(50, null, null, null)")
check("XP geri düşmez", rpc(b, "clan_get()")["members"][0]["xp"] == 120)

rpc(c, f"clan_join('{code}', 'Can')")
check("üye çıkaramaz", fails(b, f"clan_kick('{c}')", "not_owner"))
k = rpc(a, f"clan_kick('{c}')")
check("kurucu üye çıkarır", len(k["members"]) == 2)
check("çıkarılanın klanı yok", rpc(c, "clan_get()") is None)

run_sql("select emu_aa.clan_leave();", a)
g = rpc(b, "clan_get()")
check("kurucu ayrılınca en yüksek XP'li kurucu olur", g["founder"] and len(g["members"]) == 1)
run_sql("select emu_aa.clan_leave();", b)
check("son üye ayrılınca klan silinir", run_sql(f"select count(*) from emu_aa.clans where code = '{code}';") == "0")

try:
    run_sql("select * from emu_aa.clans;", d)
    check("tablolara doğrudan erişim yok", False)
except RuntimeError:
    check("tablolara doğrudan erişim yok", True)

print("\n" + ("HEPSİ GEÇTİ" if not FAILS else f"{len(FAILS)} HATA"))
sys.exit(1 if FAILS else 0)
