"""Ortak Oyuncu modunun verisini üretir: assets/data/common_players.json

Futbol ve basketbolda "kim hangi takımda oynadı" bilgisi Wikidata'dan (CC0)
çekilir; tenis tool/common_tennis.py içindedir. Kadrolar değişince yeniden
çalıştırılır: python3 tool/build_common_players.py [önbellek klasörü]
Yalnız kulüp renkleri ve kısaltma kullanılır, gerçek arma yoktur.
"""
import json
import sys
import time
import urllib.parse
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import common_tennis

ROOT = Path(__file__).resolve().parent.parent
W, R, Y, N, K, B, L, D, G, E, O, P = ('F4F1E8', 'C8102E', 'F2C200', '1B2A5C', '151515', '2F6FD6',
                                      '7EC8F0', '7A1F3D', 'C9A227', '1E7A45', 'E8702A', '5B2A86')
# Wikidata no, ad, kısaltma, renk 1, renk 2, desen (0 düz, 1 yarım, 2 çubuklu, 3 kuşak)
FOOTBALL = [
    ('Q495299', 'Galatasaray', 'GS', Y, R, 1), ('Q6601875', 'Fenerbahçe', 'FB', Y, N, 2),
    ('Q172567', 'Beşiktaş', 'BJK', K, W, 1), ('Q192641', 'Trabzonspor', 'TS', D, L, 2),
    ('Q857938', 'Başakşehir', 'İBFK', O, N, 1), ('Q203573', 'Bursaspor', 'BUR', E, W, 2),
    ('Q8682', 'Real Madrid', 'RMA', W, G, 3), ('Q7156', 'Barcelona', 'BAR', N, D, 2),
    ('Q8701', 'Atlético Madrid', 'ATM', R, W, 2), ('Q10329', 'Sevilla', 'SEV', W, R, 3),
    ('Q10333', 'Valencia', 'VAL', W, K, 3), ('Q12297', 'Villarreal', 'VIL', Y, Y, 0),
    ('Q18656', 'Manchester United', 'MUN', R, K, 3), ('Q50602', 'Manchester City', 'MCI', L, W, 1),
    ('Q1130849', 'Liverpool', 'LIV', R, R, 0), ('Q9617', 'Arsenal', 'ARS', R, W, 1),
    ('Q9616', 'Chelsea', 'CHE', B, B, 0), ('Q18741', 'Tottenham', 'TOT', W, N, 1),
    ('Q5794', 'Everton', 'EVE', B, W, 3), ('Q18716', 'Newcastle', 'NEW', K, W, 2),
    ('Q18711', 'Aston Villa', 'AVL', D, L, 1), ('Q18747', 'West Ham', 'WHU', D, L, 3),
    ('Q1422', 'Juventus', 'JUV', K, W, 2), ('Q1543', 'Milan', 'MIL', R, K, 2),
    ('Q631', 'Inter', 'INT', K, B, 2), ('Q2641', 'Napoli', 'NAP', L, L, 0),
    ('Q2739', 'Roma', 'ROM', D, Y, 1), ('Q2609', 'Lazio', 'LAZ', L, W, 3),
    ('Q2052', 'Fiorentina', 'FIO', P, P, 0), ('Q15789', 'Bayern Münih', 'FCB', R, B, 1),
    ('Q41420', 'Borussia Dortmund', 'BVB', Y, K, 3), ('Q104761', 'Bayer Leverkusen', 'B04', R, K, 1),
    ('Q32494', 'Schalke 04', 'S04', B, W, 1), ('Q483020', 'Paris Saint-Germain', 'PSG', N, R, 3),
    ('Q132885', 'Marsilya', 'OM', W, L, 1), ('Q704', 'Lyon', 'OL', W, B, 3),
    ('Q180305', 'Monaco', 'ASM', R, W, 1), ('Q19516', 'Lille', 'LIL', R, N, 1),
    ('Q131499', 'Benfica', 'SLB', R, W, 3), ('Q128446', 'Porto', 'FCP', B, W, 2),
    ('Q75729', 'Sporting', 'SCP', E, W, 3), ('Q81888', 'Ajax', 'AJA', W, R, 3),
    ('Q11938', 'PSV', 'PSV', R, W, 2), ('Q134241', 'Feyenoord', 'FEY', R, W, 1),
    ('Q19593', 'Celtic', 'CEL', E, W, 3), ('Q80955', 'Santos', 'SAN', W, K, 2),
    ('Q170703', 'Boca Juniors', 'BOC', N, Y, 3), ('Q204357', 'LA Galaxy', 'LAG', N, G, 1),
    ('Q73965', 'Al Hilal', 'HIL', B, W, 1),
]
BASKETBALL = [
    ('Q121783', 'Los Angeles Lakers', 'LAL', P, Y, 1), ('Q131371', 'Boston Celtics', 'BOS', E, W, 3),
    ('Q157376', 'Golden State Warriors', 'GSW', B, Y, 1), ('Q128109', 'Chicago Bulls', 'CHI', R, K, 1),
    ('Q169138', 'Miami Heat', 'MIA', K, R, 3), ('Q131364', 'New York Knicks', 'NYK', B, O, 1),
    ('Q159729', 'San Antonio Spurs', 'SAS', K, 'B8BCC4', 1), ('Q132893', 'Dallas Mavericks', 'DAL', B, N, 1),
    ('Q161345', 'Houston Rockets', 'HOU', R, W, 3), ('Q132880', 'Toronto Raptors', 'TOR', R, K, 2),
    ('Q138089', 'Philadelphia 76ers', 'PHI', B, R, 1), ('Q572134', 'Brooklyn Nets', 'BKN', K, W, 1),
    ('Q169637', 'Milwaukee Bucks', 'MIL', E, W, 1), ('Q162954', 'Denver Nuggets', 'DEN', N, Y, 3),
    ('Q164177', 'Phoenix Suns', 'PHX', P, O, 3), ('Q162990', 'Cleveland Cavaliers', 'CLE', D, Y, 1),
    ('Q976396', 'Los Angeles Clippers', 'LAC', R, B, 1), ('Q180950', 'Oklahoma City Thunder', 'OKC', L, O, 1),
    ('Q161337', 'Orlando Magic', 'ORL', B, K, 2), ('Q159893', 'Atlanta Hawks', 'ATL', R, Y, 1),
    ('Q169661', 'Detroit Pistons', 'DET', B, R, 3), ('Q170329', 'Indiana Pacers', 'IND', N, Y, 1),
    ('Q167253', 'Portland Trail Blazers', 'POR', K, R, 2), ('Q170649', 'Utah Jazz', 'UTA', N, Y, 2),
    ('Q170558', 'Minnesota Timberwolves', 'MIN', N, E, 1), ('Q166105', 'Sacramento Kings', 'SAC', P, K, 1),
    ('Q169165', 'Washington Wizards', 'WAS', N, R, 3), ('Q163480', 'Charlotte Hornets', 'CHA', L, P, 1),
    ('Q172339', 'New Orleans Pelicans', 'NOP', N, G, 1), ('Q165529', 'Memphis Grizzlies', 'MEM', N, L, 1),
    ('Q239447', 'Fenerbahçe', 'FB', Y, N, 2), ('Q483738', 'Anadolu Efes', 'EFES', N, W, 3),
    ('Q1420393', 'Galatasaray', 'GS', Y, R, 1), ('Q854669', 'Beşiktaş', 'BJK', K, W, 1),
    ('Q54922', 'Real Madrid', 'RMB', W, G, 3), ('Q54893', 'Barcelona', 'BAR', N, D, 2),
    ('Q739287', 'Panathinaikos', 'PAO', E, W, 1), ('Q847701', 'Olympiakos', 'OLY', R, W, 2),
    ('Q457376', 'CSKA Moskova', 'CSKA', R, B, 3), ('Q819694', 'Maccabi Tel Aviv', 'MTA', Y, B, 1),
]
# p:/ps: bütün kariyer kayıtlarını verir; wdt: yalnız "tercih edilen" (güncel) kulübü verirdi.
# Kaynakta bozuk yazılmış adlar.
NAMES = {'Marc Hagit Cucurella': 'Marc Cucurella'}
# Latin harfine benzeyen Yunan/Kiril harfleri (yazılan cevapla eşleşmez).
LOOKALIKE = str.maketrans('ΑΒΕΖΗΙΚΜΝΟΡΤΥΧοАВЕКМНОРСТХаеорсухі', 'ABEZHIKMNOPTYXoABEKMHOPCTXaeopcyxi')
QUERY = '''SELECT DISTINCT ?p ?n ?s WHERE {
  ?p p:P54 ?st. ?st ps:P54 wd:%s. MINUS { ?st wikibase:rank wikibase:DeprecatedRank }
  ?p wdt:P31 wd:Q5; wdt:P21 wd:Q6581097; wikibase:sitelinks ?s. FILTER(?s >= %d)
  OPTIONAL { ?p rdfs:label ?en FILTER(LANG(?en) = "en") } OPTIONAL { ?p rdfs:label ?mul FILTER(LANG(?mul) = "mul") }
  OPTIONAL { ?p rdfs:label ?tr FILTER(LANG(?tr) = "tr") }
  BIND(COALESCE(?en, ?mul, ?tr) AS ?n) FILTER(BOUND(?n)) }'''


def ask(query):
    data = urllib.parse.urlencode({'query': query, 'format': 'json'}).encode()
    for wait in (3, 8, 20, 0):
        try:
            req = urllib.request.Request('https://query.wikidata.org/sparql', data, {
                'User-Agent': 'CommonPlayerQuizBuilder/1.0 (generic client)', 'Accept': 'application/sparql-results+json'})
            with urllib.request.urlopen(req, timeout=60) as r:
                return [{k: v['value'] for k, v in b.items()} for b in json.load(r)['results']['bindings']]
        except (OSError, ValueError) as e:
            print('  yeniden deneniyor:', e, file=sys.stderr)
            if not wait:
                raise
            time.sleep(wait)


def fetch(cache, qid, low):
    f = cache / f'{qid}_{low}.json' if cache else None
    if f and f.exists():
        return json.loads(f.read_text())
    rows = [(r['p'].rsplit('/', 1)[1], r['n'], int(r['s'])) for r in ask(QUERY % (qid, low))]
    if len(rows) < 20:
        raise SystemExit(f'{qid}: yalnız {len(rows)} oyuncu geldi, veri eksik')
    if f:
        f.write_text(json.dumps(rows))
    return rows


def sport(cache, teams, low, solo, floor):
    """low: en az Vikipedi dili; solo: tek takımlı oyuncunun listeye girme eşiği."""
    with ThreadPoolExecutor(4) as ex:
        lists = list(ex.map(lambda t: fetch(cache, t[0], low), teams))
    people = {}
    for i, rows in enumerate(lists):
        for q, n, s in rows:
            people.setdefault(q, [NAMES.get(n, n).translate(LOOKALIKE), set(), s])[1].add(i)
    keep = [p for p in people.values() if len(p[1]) > 1 or p[2] >= solo]
    keep.sort(key=lambda p: (-p[2], p[0]))
    return {'floor': floor, 'teams': [list(t[1:]) for t in teams], 'players': [[n, sorted(t), s] for n, t, s in keep]}


def main():
    cache = Path(sys.argv[1]) if len(sys.argv) > 1 else None
    if cache:
        cache.mkdir(parents=True, exist_ok=True)
    out = {'source': 'Wikidata (CC0)', 'date': time.strftime('%Y-%m-%d'), 'sports': {
        'football': sport(cache, FOOTBALL, 5, 30, 30),
        'basketball': sport(cache, BASKETBALL, 3, 18, 18),
        'tennis': common_tennis.build(),
    }}
    f = ROOT / 'assets/data/common_players.json'
    f.write_text(json.dumps(out, ensure_ascii=False, separators=(',', ':')))
    for k, s in out['sports'].items():
        print(k, len(s['teams']), 'takım', len(s['players']), 'sporcu')
    print(f.stat().st_size // 1024, 'KB')


main()
