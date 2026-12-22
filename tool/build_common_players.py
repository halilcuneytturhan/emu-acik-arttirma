"""Ortak Oyuncu modunun verisini üretir: assets/data/common_players.json

Takım sporlarında "kim hangi takımda oynadı" bilgisi Wikidata'dan (CC0)
çekilir; tenis tool/common_tennis.py, diğerleri tool/common_solo.py içindedir. Kadrolar değişince yeniden
çalıştırılır: python3 tool/build_common_players.py [önbellek klasörü]
Yalnız kulüp renkleri ve kısaltma kullanılır, gerçek arma yoktur.
"""
import json
import sys
import time
import unicodedata
import urllib.parse
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import common_extra
import common_solo
import common_tennis

ROOT = Path(__file__).resolve().parent.parent
W, R, Y, N, K, B, L, D, G, E, O, P, S = ('F4F1E8', 'C8102E', 'F2C200', '1B2A5C', '151515', '2F6FD6',
                                         '7EC8F0', '7A1F3D', 'C9A227', '1E7A45', 'E8702A', '5B2A86', 'B8BCC4')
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
VOLLEYBALL = [
    ('Q2035558', 'VakıfBank', 'VAK', Y, K, 1), ('Q2610799', 'Eczacıbaşı', 'ECZ', O, W, 1),
    ('Q1404659', 'Fenerbahçe', 'FB', Y, N, 2), ('Q1756013', 'Galatasaray', 'GS', Y, R, 1),
    ('Q888229', 'Beşiktaş', 'BJK', K, W, 1), ('Q2448679', 'Nilüfer', 'NİL', B, W, 3),
    ('Q2699208', 'Arkas Spor', 'ARK', N, W, 3), ('Q3149147', 'Conegliano', 'CON', Y, B, 1),
    ('Q3600939', 'Novara', 'NOV', B, W, 1), ('Q379259', 'Busto Arsizio', 'BUS', R, W, 1),
    ('Q17638230', 'Scandicci', 'SCA', B, R, 1), ('Q1436525', 'Bergamo', 'BER', R, B, 1),
    ('Q3552890', 'Casalmaggiore', 'CAS', 'E77FB3', K, 1), ('Q570633', 'Azerrail Bakü', 'AZE', B, E, 1),
    ('Q2121616', 'Rabita Bakü', 'RAB', R, W, 3), ('Q373790', 'Cannes', 'CAN', R, W, 2),
    ('Q1191760', 'Chemik Police', 'CHP', B, W, 2), ('Q665458', 'Dinamo Moskova', 'DMO', B, W, 0),
    ('Q1527941', 'Dinamo Kazan', 'DKA', N, W, 1), ('Q93995', 'Volero Zürih', 'VOL', K, R, 1),
    ('Q2617479', 'Osasco', 'OSA', N, O, 1), ('Q2710657', 'Rio de Janeiro', 'RIO', L, W, 1),
    ('Q2048041', 'Modena', 'MOD', Y, B, 3), ('Q1632686', 'Trentino', 'TRE', Y, B, 1),
    ('Q1872851', 'Lube', 'LUB', R, W, 3), ('Q3961987', 'Perugia', 'PER', W, K, 2),
    ('Q1264571', 'Zenit Kazan', 'ZEN', L, N, 1), ('Q16494169', 'Monza', 'MON', R, W, 1),
    ('Q913954', 'Piacenza', 'PIA', W, R, 3), ('Q1475263', 'Skra Belchatow', 'SKR', Y, K, 2),
    ('Q2359492', 'Resovia', 'RES', R, W, 2), ('Q632217', 'Sisley Treviso', 'TRV', O, E, 1),
]
HANDBALL = [
    ('Q165127', 'THW Kiel', 'KIE', K, W, 3), ('Q695678', 'Flensburg', 'FLE', B, R, 1),
    ('Q378906', 'Barcelona', 'BAR', N, D, 2), ('Q10865306', 'Magdeburg', 'MAG', E, R, 1),
    ('Q901613', 'Montpellier', 'MON', N, O, 1), ('Q679685', 'Gummersbach', 'GUM', B, W, 1),
    ('Q570556', 'Zagreb', 'ZAG', B, W, 3), ('Q1719043', 'Kielce', 'KCE', Y, B, 1),
    ('Q926354', 'Paris Saint-Germain', 'PSG', N, R, 3), ('Q643692', 'Veszprém', 'VES', R, W, 2),
    ('Q707826', 'Rhein-Neckar Löwen', 'RNL', Y, N, 3), ('Q1480459', 'Füchse Berlin', 'FÜC', E, W, 1),
    ('Q787436', 'Ciudad Real', 'CRE', W, N, 1), ('Q1074299', 'Szeged', 'SZE', B, W, 2),
    ('Q707839', 'Lemgo', 'LEM', B, W, 0), ('Q286001', 'Celje', 'CEL', Y, N, 1), ('Q914795', 'Vardar', 'VAR', R, K, 1),
    ('Q3100740', 'Metz', 'MET', Y, N, 2), ('Q3780227', 'Györ', 'GYÖ', E, W, 3), ('Q2117302', 'Krim', 'KRM', B, W, 3),
    ('Q2385055', 'Rostov-Don', 'ROS', Y, B, 3), ('Q1187764', 'Budućnost', 'BUD', B, W, 1),
    ('Q938762', 'Vâlcea', 'VAL', B, W, 2), ('Q5014175', 'CSM Bükreş', 'CSM', R, B, 3),
    ('Q1838805', 'Esbjerg', 'ESB', N, W, 3), ('Q1092908', 'Larvik', 'LAR', R, W, 1), ('Q851893', 'Ferencváros', 'FTC', E, W, 2),
]
# '+' ile yazılanlar aynı kulübün eski ve yeni şehirleridir.
NFL = [
    ('Q213837', 'Green Bay Packers', 'GB', E, Y, 1), ('Q204862', 'Dallas Cowboys', 'DAL', N, S, 1),
    ('Q193390', 'New England Patriots', 'NE', N, R, 1), ('Q223522', 'Kansas City Chiefs', 'KC', R, Y, 1),
    ('Q337758', 'San Francisco 49ers', 'SF', R, G, 1), ('Q191477', 'Pittsburgh Steelers', 'PIT', K, Y, 1),
    ('Q190618', 'New York Giants', 'NYG', B, R, 1), ('Q219602', 'New York Jets', 'NYJ', E, W, 1),
    ('Q219714', 'Philadelphia Eagles', 'PHI', E, S, 1), ('Q205033', 'Chicago Bears', 'CHI', N, O, 1),
    ('Q212654', 'Washington Commanders', 'WAS', D, Y, 1), ('Q271880', 'Detroit Lions', 'DET', L, S, 1),
    ('Q223527', 'Cleveland Browns', 'CLE', O, K, 3), ('Q223243', 'Miami Dolphins', 'MIA', L, O, 1),
    ('Q221150', 'Minnesota Vikings', 'MIN', P, Y, 1), ('Q221626', 'Buffalo Bills', 'BUF', B, R, 3),
    ('Q223507', 'Denver Broncos', 'DEN', O, N, 1), ('Q172435', 'New Orleans Saints', 'NO', K, G, 1),
    ('Q193753', 'Indianapolis Colts', 'IND', B, W, 1), ('Q320476', 'Tampa Bay Buccaneers', 'TB', R, K, 1),
    ('Q272059', 'Atlanta Falcons', 'ATL', K, R, 1), ('Q221878', 'Seattle Seahawks', 'SEA', N, E, 1),
    ('Q324523+Q5870124+Q3417643', 'Las Vegas Raiders', 'LV', K, S, 1), ('Q223511', 'Cincinnati Bengals', 'CIN', O, K, 2),
    ('Q337377+Q5870467', 'Los Angeles Rams', 'LAR', B, Y, 1), ('Q272223', 'Jacksonville Jaguars', 'JAX', E, G, 1),
    ('Q224164', 'Arizona Cardinals', 'ARI', R, W, 3), ('Q330120', 'Carolina Panthers', 'CAR', L, K, 1),
    ('Q276539', 'Baltimore Ravens', 'BAL', P, K, 1), ('Q320484+Q1439096', 'Tennessee Titans', 'TEN', N, L, 1),
    ('Q223514', 'Houston Texans', 'HOU', N, R, 3), ('Q272220+Q17015216', 'Los Angeles Chargers', 'LAC', L, Y, 1),
]
NHL = [
    ('Q188984', 'New York Rangers', 'NYR', B, R, 3), ('Q194121', 'Boston Bruins', 'BOS', K, Y, 1),
    ('Q194116', 'Detroit Red Wings', 'DET', R, W, 1), ('Q209636', 'Chicago Blackhawks', 'CHI', R, K, 1),
    ('Q203384', 'Toronto Maple Leafs', 'TOR', B, W, 1), ('Q188143', 'Montreal Canadiens', 'MTL', R, B, 3),
    ('Q193643', 'Pittsburgh Penguins', 'PIT', K, Y, 3), ('Q203008', 'Los Angeles Kings', 'LAK', K, S, 1),
    ('Q192083', 'Philadelphia Flyers', 'PHI', O, K, 1), ('Q207735', 'St. Louis Blues', 'STL', B, Y, 1),
    ('Q192890', 'Vancouver Canucks', 'VAN', B, E, 1), ('Q205973', 'Edmonton Oilers', 'EDM', O, N, 1),
    ('Q204627', 'Washington Capitals', 'WSH', R, N, 1), ('Q131206', 'Buffalo Sabres', 'BUF', N, Y, 1),
    ('Q194126', 'Calgary Flames', 'CGY', R, Y, 1), ('Q194369', 'New York Islanders', 'NYI', B, O, 1),
    ('Q201864', 'Tampa Bay Lightning', 'TBL', B, W, 3), ('Q192081', 'New Jersey Devils', 'NJD', R, K, 3),
    ('Q192751', 'Anaheim Ducks', 'ANA', K, G, 1), ('Q204623', 'Florida Panthers', 'FLA', N, R, 1),
    ('Q206312', 'Arizona Coyotes', 'ARI', D, W, 1), ('Q206381', 'San Jose Sharks', 'SJS', E, K, 1),
    ('Q208652+Q902512', 'Dallas Stars', 'DAL', E, S, 1), ('Q207980', 'Nashville Predators', 'NSH', Y, N, 1),
    ('Q206297+Q530764', 'Colorado Avalanche', 'COL', D, B, 1), ('Q207507', 'Columbus Blue Jackets', 'CBJ', N, W, 1),
    ('Q206357', 'Minnesota Wild', 'MIN', E, R, 1), ('Q201857+Q830968', 'Carolina Hurricanes', 'CAR', R, S, 1),
    ('Q203013', 'Ottawa Senators', 'OTT', K, R, 1), ('Q24725640', 'Vegas Golden Knights', 'VGK', G, K, 1),
]
MLB = [
    ('Q213417', 'New York Yankees', 'NYY', N, W, 2), ('Q334634', 'Los Angeles Dodgers', 'LAD', B, W, 1),
    ('Q213959', 'Boston Red Sox', 'BOS', R, N, 1), ('Q246782', 'Chicago Cubs', 'CHC', B, R, 1),
    ('Q308966', 'San Francisco Giants', 'SFG', O, K, 1), ('Q504309', 'St. Louis Cardinals', 'STL', R, W, 1),
    ('Q692417', 'New York Mets', 'NYM', B, O, 1), ('Q461595', 'Atlanta Braves', 'ATL', N, R, 1),
    ('Q650840', 'Philadelphia Phillies', 'PHI', R, W, 2), ('Q653772', 'Pittsburgh Pirates', 'PIT', K, Y, 1),
    ('Q826751', 'Cincinnati Reds', 'CIN', R, W, 3), ('Q335169', 'Chicago White Sox', 'CWS', K, S, 1),
    ('Q650855', 'Detroit Tigers', 'DET', N, O, 1), ('Q642553', 'Cleveland Guardians', 'CLE', N, R, 3),
    ('Q650816', 'Baltimore Orioles', 'BAL', O, K, 3), ('Q721134', 'San Diego Padres', 'SDP', '5A4632', Y, 1),
    ('Q329816', 'Texas Rangers', 'TEX', B, R, 3), ('Q504339+Q131926583', 'Athletics', 'ATH', E, Y, 1),
    ('Q848103', 'Milwaukee Brewers', 'MIL', N, Y, 1), ('Q848117', 'Houston Astros', 'HOU', O, N, 1),
    ('Q604879', 'Minnesota Twins', 'MIN', N, R, 2), ('Q466586', 'Seattle Mariners', 'SEA', N, L, 1),
    ('Q650829', 'Toronto Blue Jays', 'TOR', B, W, 3), ('Q388858', 'Colorado Rockies', 'COL', P, K, 1),
    ('Q670376', 'Arizona Diamondbacks', 'ARI', D, K, 1), ('Q825838+Q1148233', 'Washington Nationals', 'WSH', R, N, 3),
    ('Q650865', 'Tampa Bay Rays', 'TBR', N, L, 3), ('Q743309', 'Los Angeles Angels', 'LAA', R, S, 1),
    ('Q744530', 'Kansas City Royals', 'KCR', B, G, 1), ('Q652879+Q15073684', 'Miami Marlins', 'MIA', K, L, 1),
]
# p:/ps: bütün kariyer kayıtlarını verir; wdt: yalnız "tercih edilen" (güncel) kulübü verirdi.
# Kaynakta bozuk yazılmış adlar.
NAMES = {'Marc Hagit Cucurella': 'Marc Cucurella'}
# Latin harfine benzeyen Yunan/Kiril harfleri (yazılan cevapla eşleşmez).
LOOKALIKE = str.maketrans('ΑΒΕΖΗΙΚΜΝΟΡΤΥΧοАВЕКМНОРСТХаеорсухі', 'ABEZHIKMNOPTYXoABEKMHOPCTXaeopcyxi')
QUERY = '''SELECT DISTINCT ?p ?n ?s WHERE {
  VALUES ?c { %s } ?p p:P54 ?st. ?st ps:P54 ?c. MINUS { ?st wikibase:rank wikibase:DeprecatedRank }
  ?p wdt:P31 wd:Q5; wdt:P21 %s; wikibase:sitelinks ?s. FILTER(?s >= %d)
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


def fetch(cache, qid, low, men):
    f = cache / f'{qid}_{low}.json' if cache else None
    if f and f.exists():
        return json.loads(f.read_text())
    rows = [(r['p'].rsplit('/', 1)[1], r['n'], int(r['s'])) for r in ask(QUERY % (' '.join('wd:' + q for q in qid.split('+')), 'wd:Q6581097' if men else '?g', low))]
    if len(rows) < 12:
        raise SystemExit(f'{qid}: yalnız {len(rows)} oyuncu geldi, veri eksik')
    if f:
        f.write_text(json.dumps(rows))
    return rows


def sport(cache, teams, low, solo, floor, men=True):
    """low: en az Vikipedi dili; solo: tek takımlı oyuncunun listeye girme eşiği."""
    with ThreadPoolExecutor(4) as ex:
        lists = list(ex.map(lambda t: fetch(cache, t[0], low, men), teams))
    people = {}
    for i, rows in enumerate(lists):
        for q, n, s in rows:
            people.setdefault(q, [NAMES.get(n, n).translate(LOOKALIKE), set(), s])[1].add(i)
    keep = [p for p in people.values() if len(p[1]) > 1 or p[2] >= solo]
    keep.sort(key=lambda p: (-p[2], p[0]))
    return {'floor': floor, 'teams': [list(t[1:]) for t in teams], 'players': [[n, sorted(t), s] for n, t, s in keep]}


def fold(name):
    return ''.join(c for c in unicodedata.normalize('NFD', name.lower()) if c.isalnum())


def main():
    cache = Path(sys.argv[1]) if len(sys.argv) > 1 else None
    if cache:
        cache.mkdir(parents=True, exist_ok=True)
    out = {'source': 'Wikidata (CC0)', 'date': time.strftime('%Y-%m-%d'), 'sports': {
        'football': sport(cache, FOOTBALL, 5, 30, 30),
        'basketball': sport(cache, BASKETBALL, 3, 18, 18),
        'tennis': common_tennis.build(),
        'volleyball': sport(cache, VOLLEYBALL, 2, 8, 6, men=False),
        'f1': common_solo.build(common_solo.F1),
        'motogp': common_solo.build(common_solo.MOTOGP),
        'handball': sport(cache, HANDBALL, 2, 10, 8, men=False),
        'boxing': common_solo.build(common_solo.BOXING),
        'athletics': common_solo.build(common_solo.ATHLETICS),
        'swimming': common_solo.build(common_solo.SWIMMING),
        'cycling': common_solo.build(common_solo.CYCLING),
        'nfl': sport(cache, NFL, 5, 16, 12),
        'hockey': sport(cache, NHL, 6, 18, 14),
        'baseball': sport(cache, MLB, 6, 18, 12),
        'golf': common_solo.build(common_solo.GOLF),
    }}
    for k in common_extra.EXTRA:
        common_extra.apply(k, out['sports'][k], fold)
    f = ROOT / 'assets/data/common_players.json'
    f.write_text(json.dumps(out, ensure_ascii=False, separators=(',', ':')))
    for k, s in out['sports'].items():
        print(k, len(s['teams']), 'takım', len(s['players']), 'sporcu')
    print(f.stat().st_size // 1024, 'KB')


main()
