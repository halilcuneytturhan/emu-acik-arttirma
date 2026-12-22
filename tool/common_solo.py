"""Ortak Oyuncu modu: takım kadrosu olmayan sporlar (elle hazırlanan listeler).

Her satır "Ad HARFLER"dir; harfler o sporun seçeneklerinin kodudur. Sıra
bilinirliğe göredir. Yalnız tartışmasız bilinen sonuçlar yazılır (2026 dahil).
"""
W, R, Y, N, K, B, L, D, G, E, O, P, S = ('F4F1E8', 'C8102E', 'F2C200', '1B2A5C', '151515', '2F6FD6', '7EC8F0',
                                         '7A1F3D', 'C9A227', '1E7A45', 'E8702A', '5B2A86', 'B8BCC4')

# Yarış kazanmış/katılmış pilotlar; T: Toro Rosso, AlphaTauri, Racing Bulls. S: Sauber, BMW Sauber, Audi.
F1 = ([
    ('Ferrari', 'FER', R, Y, 3, 'F'), ('McLaren', 'MCL', O, K, 1, 'M'), ('Williams', 'WIL', N, L, 1, 'W'),
    ('Red Bull', 'RBR', N, R, 3, 'R'), ('Mercedes', 'MER', S, K, 3, 'E'), ('Renault', 'REN', Y, K, 1, 'N'),
    ('Benetton', 'BEN', E, L, 2, 'B'), ('Jordan', 'JOR', Y, Y, 0, 'J'), ('Sauber', 'SAU', B, W, 1, 'S'),
    ('Toro Rosso / Racing Bulls', 'RB', N, W, 2, 'T'), ('Lotus', 'LOT', K, G, 3, 'L'), ('Force India', 'FI', O, E, 3, 'I'),
    ('Aston Martin', 'AMR', E, E, 0, 'A'), ('Alpine', 'ALP', B, 'E77FB3', 1, 'P'), ('Haas', 'HAA', W, R, 1, 'H'),
    ('Alfa Romeo', 'ALF', D, W, 3, 'X'), ('Toyota', 'TOY', W, R, 2, 'O'), ('Brabham', 'BRA', W, N, 3, 'V'),
    ('Tyrrell', 'TYR', N, N, 0, 'Z'),
], """
Lewis Hamilton MEF
Michael Schumacher JBFE
Max Verstappen TR
Ayrton Senna LMW
Fernando Alonso NMFPA
Sebastian Vettel STRFA
Kimi Räikkönen SMFLX
Niki Lauda FVM
Alain Prost MNFW
Charles Leclerc SF
Nico Rosberg WE
Jenson Button WBNM
Lando Norris M
Juan Manuel Fangio XEF
Nigel Mansell LWFM
Nelson Piquet VWLBM
Mika Häkkinen LM
Daniel Ricciardo TRNM
Carlos Sainz TNMFW
Sergio Pérez SMIR
Valtteri Bottas WEXS
George Russell WE
Oscar Piastri M
Felipe Massa SFW
Rubens Barrichello JFW
Mark Webber WR
Robert Kubica SNWX
Damon Hill VWJ
Jacques Villeneuve WNS
David Coulthard WMR
Juan Pablo Montoya WM
Ralf Schumacher JWO
Gerhard Berger BFM
Jean Alesi ZFBSJ
Eddie Irvine JF
Giancarlo Fisichella JBSNIF
Jarno Trulli JNOL
Nico Hülkenberg WISNAH
Pierre Gasly TRP
Alexander Albon TRW
Esteban Ocon INPH
Lance Stroll WA
Yuki Tsunoda TR
Andrea Kimi Antonelli E
Romain Grosjean NLH
Kevin Magnussen MNH
Mick Schumacher H
Heikki Kovalainen NML
Daniil Kvyat TR
Isack Hadjar TR
Liam Lawson TR
Oliver Bearman FH
Franco Colapinto WP
Mario Andretti LFWX
Emerson Fittipaldi LM
Jim Clark L
Jackie Stewart Z
James Hunt M
Gilles Villeneuve MF
Keke Rosberg WM
Alan Jones W
Jody Scheckter MZF
Jochen Rindt VL
Ronnie Peterson LZ
Riccardo Patrese VXWB
Carlos Reutemann VFLW
Clay Regazzoni FW
René Arnoux NF
Patrick Tambay MFN
Didier Pironi ZF
Michele Alboreto ZF
Elio de Angelis LV
Graham Hill LV
Jack Brabham VL
Denny Hulme VM
John Surtees FLM
Alberto Ascari F
François Cevert Z
Heinz-Harald Frentzen SWJ
Johnny Herbert BLSZ
Martin Brundle ZVBMJW
Thierry Boutsen BWJ
Nick Heidfeld SJWN
Bruno Senna NW
Pastor Maldonado WL
Guanyu Zhou XS
Antonio Giovinazzi SX
Marcus Ericsson S
Gabriel Bortoleto S
Kamui Kobayashi OS
Pedro de la Rosa MS
Alexander Wurz BMW
Timo Glock JO
Paul di Resta IW
Adrian Sutil IS
Esteban Gutiérrez SH
Vitaly Petrov N
Mika Salo ZLFSO
Olivier Panis O
Jos Verstappen BZ
JJ Lehto SB
Vitantonio Liuzzi RTI
Nyck de Vries WT
Satoru Nakajima LZ
Kazuki Nakajima W
Jan Magnussen M
Andrea de Cesaris XMVJZS
Nicholas Latifi W
Jack Doohan P
Arvid Lindblad T
Sébastien Buemi T
Jean-Éric Vergne T
Sébastien Bourdais T
""")

MOTOGP = ([
    ('Honda', 'HON', R, W, 1, 'H'), ('Yamaha', 'YAM', B, K, 1, 'Y'), ('Ducati', 'DUC', R, R, 0, 'D'),
    ('Suzuki', 'SUZ', B, S, 3, 'S'), ('Aprilia', 'APR', K, R, 1, 'A'), ('KTM', 'KTM', O, N, 1, 'K'),
    ('Kawasaki', 'KAW', E, K, 3, 'W'),
], """
Valentino Rossi HYD
Marc Márquez HD
Jorge Lorenzo YDH
Francesco Bagnaia D
Fabio Quartararo Y
Casey Stoner HD
Dani Pedrosa HK
Joan Mir SH
Jorge Martín DA
Andrea Dovizioso HYD
Maverick Viñales SYAK
Marco Simoncelli H
Nicky Hayden HD
Mick Doohan H
Max Biaggi HY
Àlex Rins SHY
Johann Zarco YKDH
Jack Miller HDKY
Enea Bastianini DK
Marco Bezzecchi DA
Franco Morbidelli HYD
Pol Espargaró YKH
Aleix Espargaró DYSAH
Brad Binder K
Pedro Acosta K
Miguel Oliveira KAY
Álex Márquez HD
Luca Marini DH
Raúl Fernández KA
Andrea Iannone DSA
Cal Crutchlow YDH
Danilo Petrucci DKS
Loris Capirossi YHDS
Sete Gibernau YSHD
Alex Barros HYSD
Carlos Checa HYD
Marco Melandri YHDWA
Álvaro Bautista SHAD
Scott Redding HDA
Colin Edwards HYA
Troy Bayliss DH
Wayne Rainey Y
Kevin Schwantz S
Eddie Lawson YH
Wayne Gardner H
Freddie Spencer HY
Kenny Roberts Y
Kenny Roberts Jr. SY
Barry Sheene SY
Giacomo Agostini Y
Àlex Crivillé H
Ben Spies SYD
Toni Elías YHD
John Hopkins YSW
Chris Vermeulen HS
Norifumi Abe HY
Shinya Nakano YHW
Randy de Puniet WHDS
Olivier Jacque YW
Alex Hofmann WD
Noriyuki Haga YA
Sylvain Guintoli YDS
James Toseland Y
Takaaki Nakagami H
Fabio Di Giannantonio D
Fermín Aldeguer D
Ai Ogura A
""")

GOLF = ([
    ('Masters', 'MAS', E, Y, 1, 'M'), ('Amerika Açık', 'USO', N, R, 1, 'U'), ('Britanya Açık', 'OPEN', Y, N, 3, 'O'),
    ('PGA Şampiyonası', 'PGA', N, G, 2, 'P'), ('Olimpiyat Altını', 'OLY', G, W, 2, 'G'),
], """
Tiger Woods MUOP
Rory McIlroy MUOP
Jack Nicklaus MUOP
Scottie Scheffler MPOG
Arnold Palmer MUO
Phil Mickelson MOP
Jordan Spieth MUO
Gary Player MUOP
Seve Ballesteros MO
Brooks Koepka UP
Jon Rahm MU
Dustin Johnson MU
Xander Schauffele POG
Justin Rose UG
Bryson DeChambeau U
Collin Morikawa OP
Ben Hogan MUOP
Gene Sarazen MUOP
Tom Watson MUO
Lee Trevino UOP
Nick Faldo MO
Ernie Els UO
Vijay Singh MP
John Daly PO
Nick Price OP
Pádraig Harrington OP
Martin Kaymer UP
Payne Stewart UP
Raymond Floyd MUP
Sam Snead MOP
Byron Nelson MUP
Billy Casper MU
Bernhard Langer M
Greg Norman O
Sergio García M
Hideki Matsuyama M
Justin Thomas P
Cameron Smith O
Shane Lowry O
Henrik Stenson O
Adam Scott M
Jason Day P
Bubba Watson M
Patrick Reed M
Zach Johnson MO
Ángel Cabrera MU
Bobby Jones UO
Walter Hagen UOP
Jim Barnes UOP
Tommy Armour UOP
Fuzzy Zoeller MU
Sandy Lyle MO
Tony Jacklin UO
Julius Boros UP
David Graham UP
Larry Nelson UP
Cary Middlecoff MU
Jack Burke Jr. MP
Doug Ford MP
Craig Wood MU
Ralph Guldahl MU
Henry Picard MP
Wyndham Clark U
Aaron Rai P
Ryan Fox O
Fred Couples M
Ben Crenshaw M
José María Olazábal M
Francesco Molinari O
Louis Oosthuizen O
Darren Clarke O
Jim Furyk U
Retief Goosen U
J. J. Spaun U
Brian Harman O
Hale Irwin U
Davis Love III P
Peter Thomson O
""")

BOXING = ([
    ('Ağır Sıklet', 'AĞIR', R, G, 3, 'H'), ('Kruvazer', '90 KG', N, G, 3, 'C'), ('Yarı Ağır', '79 KG', E, G, 3, 'L'),
    ('Süper Orta', '76 KG', P, G, 3, 'S'), ('Orta Sıklet', '72 KG', B, G, 3, 'M'), ('Süper Yarı Orta', '69 KG', O, G, 3, 'J'),
    ('Yarı Orta', '66 KG', K, G, 3, 'W'), ('Süper Hafif', '63 KG', D, G, 3, 'T'), ('Hafif Sıklet', '61 KG', L, G, 3, 'G'),
    ('Süper Tüy', '59 KG', 'E77FB3', G, 3, 'F'), ('Tüy Sıklet', '57 KG', S, G, 3, 'E'),
], """
Muhammad Ali H
Mike Tyson H
Floyd Mayweather Jr. FGTWJ
Manny Pacquiao EFGTWJ
Canelo Álvarez JMSL
Oleksandr Usyk HC
Evander Holyfield HC
Tyson Fury H
Anthony Joshua H
Wladimir Klitschko H
Vitali Klitschko H
Sugar Ray Leonard WJMSL
Roy Jones Jr. MSLH
Oscar De La Hoya FGTWJM
Roberto Durán GWJM
Terence Crawford GTWJS
Gennady Golovkin M
Sugar Ray Robinson WM
George Foreman H
Joe Frazier H
Lennox Lewis H
Deontay Wilder H
Rocky Marciano H
Joe Louis H
Bernard Hopkins ML
Marvin Hagler M
Thomas Hearns WJMSL
Julio César Chávez FGT
Vasiliy Lomachenko EFG
David Haye HC
Dmitry Bivol L
Artur Beterbiev L
David Benavidez SLC
Shakur Stevenson EFGT
Gervonta Davis FGT
Devin Haney GT
Teófimo López GT
Naseem Hamed E
Joe Calzaghe SL
Andre Ward SL
Carl Froch S
Chris Eubank MS
Nigel Benn MS
Steve Collins MS
Miguel Cotto TWJM
Shane Mosley GWJ
Félix Trinidad WJM
Pernell Whitaker GTWJ
James Toney MSC
Michael Spinks LH
Michael Moorer LH
Juan Manuel Márquez EFGT
Marco Antonio Barrera EF
Erik Morales EFT
Mikey Garcia EFGT
Danny García TW
Adrien Broner FGTW
Ricky Hatton TW
Timothy Bradley TW
Zab Judah TW
Errol Spence Jr. W
Keith Thurman W
Amir Khan T
Kostya Tszyu T
Josh Taylor T
Alexis Argüello EFG
Henry Armstrong EGW
Wilfred Benítez TWJ
Héctor Camacho FGT
Jake LaMotta M
Sergio Martínez JM
Erislandy Lara JM
Jermall Charlo JM
Jermell Charlo J
Billy Joe Saunders MS
Arthur Abraham MS
Felix Sturm MS
Dariusz Michalczewski LC
Gilberto Ramírez SC
Leo Santa Cruz EF
Sergey Kovalev L
Antonio Tarver L
Tony Bellew C
Murat Gassiev C
Mairis Briedis C
Jai Opetaia C
Nonito Donaire E
""")

ATHLETICS = ([
    ('100 Metre', '100', R, W, 1, 'a'), ('200 Metre', '200', B, W, 1, 'b'), ('400 Metre', '400', E, W, 1, 'c'),
    ('4x100 Bayrak', '4x100', O, W, 2, 'd'), ('4x400 Bayrak', '4x400', P, W, 2, 'e'), ('Uzun Atlama', 'UZUN', G, K, 3, 'f'),
    ('Engelli Koşu', 'ENGEL', N, Y, 2, 'g'), ('800 Metre', '800', L, N, 1, 'i'), ('1500 Metre', '1500', D, W, 1, 'j'),
    ('5000 Metre', '5000', K, G, 1, 'k'), ('10.000 Metre', '10K', S, N, 1, 'l'), ('Maraton', '42K', W, R, 3, 'm'),
], """
Usain Bolt abd
Carl Lewis abdf
Jesse Owens abdf
Florence Griffith Joyner abd
Michael Johnson bce
Shelly-Ann Fraser-Pryce ad
Elaine Thompson-Herah abd
Eliud Kipchoge m
Mo Farah kl
Paavo Nurmi jkl
Emil Zátopek klm
Haile Gebrselassie l
Kenenisa Bekele kl
Sifan Hassan klm
Fanny Blankers-Koen abdg
Wilma Rudolph abd
Allyson Felix bde
Marie-José Pérec bc
Cathy Freeman c
Sebastian Coe j
Hicham El Guerrouj jk
David Rudisha i
Noah Lyles a
Sydney McLaughlin-Levrone eg
Karsten Warholm g
Wayde van Niekerk c
Edwin Moses g
Bob Beamon f
Abebe Bikila m
Tirunesh Dibaba kl
Faith Kipyegon j
Jakob Ingebrigtsen jk
Joshua Cheptegei kl
Beatrice Chebet kl
Alberto Juantorena ci
Kelly Holmes ij
Peter Snell ij
Tatyana Kazankina ij
Lasse Virén kl
Hannes Kolehmainen klm
Vladimir Kuts kl
Miruts Yifter kl
Meseret Defar k
Derartu Tulu l
Almaz Ayana l
Justin Gatlin a
Maurice Greene ad
Donovan Bailey ad
Marcell Jacobs ad
Andre De Grasse bd
Letsile Tebogo b
Gabrielle Thomas bde
Julien Alfred a
Yohan Blake d
Veronica Campbell Brown bd
Irena Szewińska bcd
Betty Cuthbert abcd
Renate Stecher abd
Bärbel Wöckel bd
Marlies Göhr d
Marita Koch c
Evelyn Ashford ad
Gail Devers ad
Wyomia Tyus ad
Valerie Brisco-Hooks bce
Sanya Richards-Ross ce
Shaunae Miller-Uibo c
Marileidy Paulino c
Jeremy Wariner ce
LaShawn Merritt ce
Quincy Watts ce
Lee Evans ce
Vincent Matthews ce
Otis Davis ce
Charles Jenkins ce
George Rhoden ce
Arthur Wint ce
Mal Whitfield ei
Athing Mu ei
Quincy Hall c
Eric Liddell c
Rai Benjamin eg
Dalilah Muhammad eg
Angelo Taylor eg
Kerron Clement eg
Glenn Davis eg
Harrison Dillard adg
Shirley Strickland dg
Alvin Kraenzlein fg
Tianna Bartoletta df
Valeriy Borzov ab
Bobby Morrow abd
Bob Hayes ad
Jim Hines ad
Eddie Tolan ab
Percy Williams ab
Archie Hahn ab
Ralph Craig ab
Charley Paddock ad
Helen Stephens ad
Betty Robinson ad
Marjorie Jackson ab
Tommie Smith b
Konstantinos Kenteris b
Shawn Crawford b
Liu Xiang g
Allen Johnson g
Aries Merritt g
Grant Holloway g
Sally Pearson g
Joanna Hayes g
Sally Gunnell g
Jasmine Camacho-Quinn g
Miltiádis Tentóglou f
Greg Rutherford f
Dwight Phillips f
Jackie Joyner-Kersee f
Heike Drechsler f
Brittney Reese f
Malaika Mihambo f
Steve Ovett i
Caster Semenya i
Maria Mutola i
Keely Hodgkinson i
Emmanuel Wanyonyi i
Noureddine Morceli j
Wang Junxia k
Gabriela Szabo k
Tamirat Tola m
""")

SWIMMING = ([
    ('Serbest', 'SER', B, W, 1, 'S'), ('Sırtüstü', 'SIRT', L, N, 1, 'B'), ('Kurbağalama', 'KURB', E, W, 1, 'R'),
    ('Kelebek', 'KEL', P, W, 1, 'K'), ('Karışık', 'KAR', O, W, 2, 'M'), ('Bayrak Yarışı', 'BAYRAK', R, W, 2, 'T'),
], """
Michael Phelps SKMT
Katie Ledecky ST
Mark Spitz SKT
Ian Thorpe ST
Caeleb Dressel SKT
Léon Marchand RKM
Ryan Lochte BMT
Katinka Hosszú BM
Adam Peaty RT
Summer McIntosh KM
Sarah Sjöström SK
Alexander Popov S
Pieter van den Hoogenband S
Kristin Otto SBKT
Krisztina Egerszegi BM
Janet Evans SM
Kosuke Kitajima R
Missy Franklin BT
Emma McKeon ST
Ariarne Titmus ST
Kaylee McKeown BT
Aaron Peirsol BT
Ryan Murphy BT
Lenny Krayzelburg BT
Natalie Coughlin BT
Johnny Weissmuller ST
Kornelia Ender SKT
Shane Gould SM
Dawn Fraser ST
Don Schollander ST
Roland Matthes B
John Naber BT
Matt Biondi ST
Michael Gross SK
Tamás Darnyi M
Tracy Caulkins MT
Inge de Bruijn SK
Susie O'Neill SK
Michelle Smith SM
Amy Van Dyken SKT
Jenny Thompson T
Grant Hackett ST
Sun Yang S
Pan Zhanle ST
David Popovici S
Kyle Chalmers S
Nathan Adrian ST
Tom Dean ST
Duncan Scott T
Zhang Yufei KT
Dana Vollmer KT
Torri Huske KT
Lisbeth Trickett KT
Kristóf Milák K
Joseph Schooling K
Chad le Clos K
Lilly King RT
Rebecca Soni RT
Leisel Jones RT
Rūta Meilutytė R
Dániel Gyurta R
John Hencken RT
Mike Barrowman R
Stephanie Rice MT
Kirsty Coventry B
Thomas Ceccon B
Nicolò Martinenghi R
Zac Stubblety-Cook R
Florent Manaudou S
Laure Manaudou S
Federica Pellegrini S
Gregorio Paltrinieri S
Rebecca Adlington S
Bobby Finke S
Kōsuke Hagino M
Yui Ohashi M
Wang Shun M
Ye Shiwen M
Chase Kalisz M
Tom Dolan M
Alex Baumann M
Regan Smith T
Gretchen Walsh T
""")

CYCLING = ([
    ('Fransa Turu', 'TOUR', Y, K, 1, 'T'), ('İtalya Turu', 'GIRO', 'E77FB3', W, 1, 'G'), ('İspanya Turu', 'VUELTA', R, Y, 1, 'V'),
    ('Dünya Şampiyonluğu', 'DÜNYA', W, B, 3, 'D'), ('Milano-San Remo', 'MSR', L, W, 1, 'S'), ('Flandre Turu', 'FLANDRE', Y, K, 3, 'F'),
    ('Paris-Roubaix', 'ROUBAIX', S, N, 2, 'R'), ('Liège-Bastogne-Liège', 'LIEGE', D, W, 1, 'L'), ('Lombardiya Turu', 'LOMB', E, W, 3, 'O'),
], """
Tadej Pogačar TGDSFLO
Eddy Merckx TGVDSFRLO
Bernard Hinault TGVDRLO
Jonas Vingegaard TGV
Chris Froome TGV
Alberto Contador TGV
Vincenzo Nibali TGVSO
Primož Roglič GVL
Remco Evenepoel VDL
Mathieu van der Poel DSFR
Wout van Aert SR
Fausto Coppi TGDSRO
Jacques Anquetil TGVL
Miguel Indurain TG
Marco Pantani TG
Peter Sagan DFR
Alejandro Valverde VDL
Fabian Cancellara SFR
Tom Boonen DFR
Philippe Gilbert DFRLO
Mark Cavendish DS
Greg LeMond TD
Laurent Fignon TGS
Stephen Roche TGD
Sean Kelly VSRLO
Felice Gimondi TGVDSRO
Gino Bartali TGSO
Jan Ullrich TV
Cadel Evans TD
Egan Bernal TG
Geraint Thomas T
Bradley Wiggins T
Nairo Quintana GV
Simon Yates GV
Andy Schleck TL
Francesco Moser GDSRO
Giuseppe Saronni GDSO
Roger De Vlaeminck SFRLO
Rik Van Looy DSFRLO
Louison Bobet TDSFRO
Paolo Bettini DSLO
Mario Cipollini DS
Óscar Freire DS
Julian Alaphilippe DS
Michał Kwiatkowski DS
Alexander Kristoff SF
John Degenkolb SR
Johan Museeuw DFR
Gianni Bugno GDSF
Moreno Argentin DFLO
Maurizio Fondriest DS
Tony Rominger GVO
Joop Zoetemelk TVD
Luis Ocaña TV
Pedro Delgado TV
Jan Janssen TVDR
Ferdinand Kübler TDL
Hugo Koblet TG
Gastone Nencini TG
Roger Pingeon TV
Denis Menchov GV
Damiano Cunego GO
Danilo Di Luca GL
Alexander Vinokourov VL
Laurent Jalabert VSO
Raymond Poulidor VS
Tom Simpson DFSO
Hennie Kuiper DFRSO
Jan Raas DSFR
Freddy Maertens VD
Michele Bartoli FLO
Andrea Tafi FRO
Peter Van Petegem FR
Eric Vanderaerden FR
Eddy Planckaert FR
Niki Terpstra FR
Claude Criquielion DF
Alessandro Ballan DF
Walter Godefroot FRL
Rik Van Steenbergen DSFR
Briek Schotte DF
Alfredo Binda GDSO
Costante Girardengo GSO
Fiorenzo Magni GF
Ercole Baldini GDO
Vittorio Adorni GD
Gianni Motta GO
Dan Martin LO
Jakob Fuglsang LO
Enric Mas V
Paul Seixas O
Brandon McNulty D
Tom Dumoulin G
Richard Carapaz G
Jai Hindley G
Tao Geoghegan Hart G
Ivan Basso G
Sepp Kuss V
Fabio Aru V
Roberto Heras V
Carlos Sastre T
Bernard Thévenet T
Lucien Van Impe T
Federico Bahamontes T
Bjarne Riis T
Charly Gaul TG
Lance Armstrong D
Rui Costa D
Thor Hushovd D
Mads Pedersen D
Jasper Philipsen S
Matej Mohorič S
Jasper Stuyven S
Arnaud Démare S
Erik Zabel S
Alessandro Petacchi S
Kasper Asgreen F
Greg Van Avermaet R
Dylan van Baarle R
Sonny Colbrelli R
Joaquim Rodríguez O
Bauke Mollema O
""")


def build(spec):
    teams, text = spec
    rows = [l.rsplit(' ', 1) for l in text.strip().splitlines()]
    codes = [t[5] for t in teams]
    n = len(rows)
    names = [r[0] for r in rows]
    assert len(set(names)) == n, [x for x in names if names.count(x) > 1]
    return {
        'floor': 1,
        'teams': [list(t[:5]) for t in teams],
        'players': [[name, [codes.index(c) for c in won], n - i] for i, (name, won) in enumerate(rows)],
    }
