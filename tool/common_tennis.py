"""Ortak Oyuncu modu, tenis: büyük turnuvaları teklerde kazananlar (açık dönem).

A Avustralya Açık, R Roland Garros, W Wimbledon, U Amerika Açık, O olimpiyat altını.
Sıra bilinirliğe göredir; en üstteki en ünlü.
"""
TENNIS = """
Serena Williams ARWUO
Roger Federer ARWU
Rafael Nadal ARWUO
Novak Djokovic ARWUO
Maria Sharapova ARWU
Steffi Graf ARWUO
Andre Agassi ARWUO
Carlos Alcaraz ARWU
Jannik Sinner AWU
Andy Murray WUO
Venus Williams WUO
Pete Sampras AWU
Martina Navratilova ARWU
Björn Borg RW
John McEnroe WU
Boris Becker AWU
Iga Świątek RWU
Alexander Zverev RUO
Aryna Sabalenka AU
Coco Gauff RU
Naomi Osaka AU
Monica Seles ARU
Martina Hingis AWU
Ivan Lendl ARU
Chris Evert ARWU
Billie Jean King ARWU
Rod Laver ARWU
Jimmy Connors AWU
Justine Henin ARUO
Kim Clijsters AU
Stan Wawrinka ARU
Stefan Edberg AWU
Mats Wilander ARU
Simona Halep RW
Angelique Kerber AWU
Ashleigh Barty ARW
Elena Rybakina AWU
Garbiñe Muguruza RW
Amélie Mauresmo AW
Lindsay Davenport AWUO
Li Na AR
Jennifer Capriati ARO
Margaret Court ARWU
Marat Safin AU
Lleyton Hewitt WU
Yevgeny Kafelnikov ARO
Jim Courier AR
Arthur Ashe AWU
Evonne Goolagong ARW
Guillermo Vilas ARU
Mary Pierce AR
Svetlana Kuznetsova RU
Arantxa Sánchez Vicario RU
Barbora Krejčíková RW
Ken Rosewall ARU
John Newcombe AWU
Ilie Năstase RU
Hana Mandlíková ARU
Virginia Wade AWU
Jan Kodeš RW
Stan Smith WU
Daniil Medvedev U
Mirra Andreeva R
Linda Nosková W
Victoria Azarenka A
Caroline Wozniacki A
Petra Kvitová W
Emma Raducanu U
Dominic Thiem U
Marin Čilić U
Juan Martín del Potro U
Andy Roddick U
Gustavo Kuerten R
Goran Ivanišević W
Ana Ivanovic R
Gabriela Sabatini U
Michael Chang R
Juan Carlos Ferrero R
Belinda Bencic O
Zheng Qinwen O
Elena Dementieva O
Madison Keys A
Jeļena Ostapenko R
Sofia Kenin A
Samantha Stosur U
Marion Bartoli W
Francesca Schiavone R
Bianca Andreescu U
Markéta Vondroušová W
Jana Novotná W
"""
TEAMS = [
    ('Avustralya Açık', 'AO', '1F7FD0', 'F4F1E8', 1, 'A'),
    ('Roland Garros', 'RG', 'C2571A', '1E6E40', 3, 'R'),
    ('Wimbledon', 'WIM', '1E6E40', '4B2A78', 1, 'W'),
    ('Amerika Açık', 'USO', '1B2A5C', 'F2C200', 3, 'U'),
    ('Olimpiyat Altını', 'OLY', 'C9A227', 'F4F1E8', 2, 'O'),
]


def build():
    rows = [l.rsplit(' ', 1) for l in TENNIS.strip().splitlines()]
    codes = [t[5] for t in TEAMS]
    n = len(rows)
    return {
        'floor': 20,
        'teams': [list(t[:5]) for t in TEAMS],
        'players': [[name, [codes.index(c) for c in won], n - i + 40] for i, (name, won) in enumerate(rows)],
    }
