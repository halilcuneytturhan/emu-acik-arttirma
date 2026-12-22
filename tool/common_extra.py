"""Wikidata'da eksik kalan, kesin bilinen kadro kayıtları (takım kısaltmalarıyla).

Kaynaktaki kayıtlara eklenir, hiçbirini silmez.
"""
EXTRA = {
    'nfl': """
Saquon Barkley: NYG PHI
Davante Adams: GB LV NYJ LAR
Cooper Kupp: LAR SEA
DK Metcalf: SEA PIT
Derrick Henry: TEN BAL
Stefon Diggs: MIN BUF HOU NE
Christian McCaffrey: CAR SF
Kirk Cousins: WAS MIN ATL
Baker Mayfield: CLE CAR LAR TB
Jalen Ramsey: JAX LAR MIA PIT
Von Miller: DEN LAR BUF WAS
Khalil Mack: LV CHI LAC
DeAndre Hopkins: HOU ARI TEN KC BAL
Odell Beckham Jr.: NYG CLE LAR BAL MIA
Matthew Stafford: DET LAR
Jared Goff: LAR DET
Justin Fields: CHI PIT NYJ
Sam Darnold: NYJ CAR SF MIN SEA
Amari Cooper: LV DAL CLE BUF
Micah Parsons: DAL GB
""",
    'hockey': """
Phil Kessel: BOS TOR PIT ARI VGK
Zdeno Chára: NYI OTT BOS WSH
Erik Karlsson: OTT SJS PIT
Mitchell Marner: TOR VGK
Mikko Rantanen: COL CAR DAL
Brad Marchand: BOS FLA
Patrick Kane: CHI NYR DET
Johnny Gaudreau: CGY CBJ
Pierre-Luc Dubois: CBJ LAK WSH
Steven Stamkos: TBL NSH
Sergei Bobrovsky: PHI CBJ FLA
John Tavares: NYI TOR
""",
    'baseball': """
Johnny Damon: KCR ATH BOS NYY DET TBR CLE
Pedro Martínez: LAD WSH BOS NYM PHI
Bo Jackson: KCR CWS LAA
Eric Hosmer: KCR SDP
Mike Moustakas: KCR MIL CIN
Freddie Freeman: ATL LAD
Manny Machado: BAL LAD SDP
Bryce Harper: WSH PHI
Max Scherzer: ARI DET WSH LAD NYM TEX TOR
Justin Verlander: DET HOU NYM SFG
Gerrit Cole: PIT HOU NYY
Trea Turner: WSH LAD PHI
Corey Seager: LAD TEX
Francisco Lindor: CLE NYM
Nolan Arenado: COL STL
Paul Goldschmidt: ARI STL NYY
Rafael Devers: BOS SFG
Alex Bregman: HOU BOS
Blake Snell: TBR SDP SFG LAD
""",
    'handball': """
Cristina Neagu: VAL BUD CSM
Domagoj Duvnjak: ZAG KIE
""",
}


def apply(sport_id, sport, fold):
    """Var olan sporcuya takım ekler; yoksa sorulabilir bilinirlikle yeni kayıt açar."""
    short = [t[1] for t in sport['teams']]
    seen = {}
    for p in sport['players']:
        seen.setdefault(fold(p[0]), p)  # aynı adda en bilineni
    for line in EXTRA.get(sport_id, '').strip().splitlines():
        name, teams = line.split(': ')
        ids = {short.index(t) for t in teams.split()}
        p = seen.get(fold(name))
        # Adaş korkusu: kayıtlı takımların hiçbiri tutmuyorsa başka biridir.
        if p and ids & set(p[1]):
            p[1] = sorted(ids | set(p[1]))
        else:
            sport['players'].append([name, sorted(ids), sport['floor']])
            print(f'  yeni: {sport_id} {name}')
    sport['players'].sort(key=lambda p: (-p[2], p[0]))
    return sport
