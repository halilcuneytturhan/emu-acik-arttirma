"""Dizi, film, oyun ve kahraman kartlarının sembol motifleri (özgün çizim).

Karakterin kendisi ya da logosu değil, onu hatırlatan genel bir nesne çizilir
(telif). Harfler pixel_motifs.py ile aynı. Kontur (K) kendiliğinden eklenir.
_half: sol yarı yazılır, sağa aynalanır. _full: tamamı yazılır.
"""

N = {}


def _outline(rows):
    w = max(len(r) for r in rows)
    g = [["."] * (w + 2)] + [["."] + list(r.ljust(w, ".")) + ["."] for r in rows] + [["."] * (w + 2)]
    out = [r[:] for r in g]
    for y, r in enumerate(g):
        for x, ch in enumerate(r):
            if ch == "." and any(0 <= y + b < len(g) and 0 <= x + a < len(r) and g[y + b][x + a] not in ".K"
                                 for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                out[y][x] = "K"
    return ["".join(r) for r in out]


def _center(rows):
    w = max(len(r) for r in rows)
    pad = (16 - w) // 2
    return "\n".join(("." * pad + r).ljust(16, ".") for r in rows)


def _half(name, s):
    rows = [r.ljust(7, ".") for r in s.split()]
    N[name] = _center(_outline([r + r[::-1] for r in rows]))


def _full(name, s):
    N[name] = _center(_outline(s.split()))


_half("bat", ".....A. A....AA AA...AA AAA.AAA AAAAAAA AAAAAYA AAAAAAA AA.AAAA A..A.AA .....BB ......B")
_half("spider", "A...... A..A... .A.A.AA ..AAAAA A..AAWA .AAAAWA ..AAAAA .AAABBB A.AABBB ..A.ABB .A..A.. .A.....")
_half("knight", "......A .....AA ....AAA ...SSSS ..SSwww ..SwwwS ..SKKKK ..SKKSS ..SwwwS ..SwwwS ..SSwwS ...SSwS ....SSS")
_half("viking", "W...... WW..... WW.SSSS wWSSwww .WSwwww ..SwwwS ..YYYYY ..SKKSS ..STTTS ..NNNNN ..NnNNN ...NNnN ....NNN")
_half("robot", "......Y ......S .SSSSSS .SwwwSw .SwKKww .SwAKww .SwwwSw .SwKKKK .SSSSSS ..BBBBB A.AAAAA A.AALLL ..AAAAA ..SS...")
_half("alien", "...AAAA ..AALLA .AALAAA .AAAAAA AAKKAAA AAKKKAA AAAKKKA .AAAAAA .AAAAAA ..AAAAA ..AAAKK ...AAAA .....AA")
_half("hero", ".....TT ....TTT ....KTT ....TTT RR..AAA RRAAAAA RTAALLY RTAALYY RR.AALY RR.BBBB RR.AAAA RR.AA.A R..RR.. ...RR..")
_half("hero_mask", ".....TT ....AAA ....WAA ....TTT BB.AAAA BBAAAAA BAAAAYY BTAAAAY BB.AAAA BB.YYYY BB.BBBB BB.BB.. B..DD.. ...DD..")
_half("cowboy_hat", "....... ...AA.. ..AAAAA ..AAAAB ..AAAAA ..RRRRR A.AAAAA AAAAAAA .AAAAAA ...BBBB")
_half("fedora", "...AAA. ..AAAAA ..ALAAA ..AAAAA ..KKKKK AAAAAAA BAAAAAA ..BBBBB")
_half("top_hat", "..AAAAA ..ALAAA ..ALAAA ..ALAAA ..ALAAA ..RRRRR ..AAAAA AAAAAAA BBBBBBB")
_half("wizard_hat", "......A .....AA .....AA ....AAY ....AAA ...AYAA ...AAAA ..AAAAA ..YYYYY BAAAAAA BBAAAAA .BBBBBB")
_half("pirate_hat", "......D ....DDD ...DDWW ..DDWKW .DDDWWW DDDDDWK DDDWDDW DDYYYYY .YYDDDD")
_half("fez", "......D ...AAAD ...AAAA ..AALAA ..AALAA ..AALAA ..AAAAA .AAAAAA .BBBBBB")
_half("ninja", "...DDDD ..DDDDD .DDDDDD .DAAAAA .DDDDDD .DTTTTT .DTWKTT .DTTTTT .DDDDDD .DDDDDD ..DDDDD ...DDDD")
_half("suit", "...WWWW .DDWWWA DDDDWAA DDDDDWA DDDDDWA DDDDDDA DDDDDDA DDDWDDW DDDDDDY DDDDDDD DDDDDDY DDDDDDD")
_full("crosshair", "......A...... ....AAAAA.... ...A..A..A... ..A...A...A.. .A.........A. .A....R....A. AAAA.RRR.AAAA .A....R....A. .A.........A. ..A...A...A.. ...A..A..A... ....AAAAA.... ......A......")
_half("football", "....WWW ..WWWWK .WWWWKK .KWWWKK WKKWWWK WKWWWWW WWWWKKW WWWKKWW .WWKWWW .KWWWWK ..WWWWK ....WWW")
_half("basketball", "....OOO ..OKOOO .OOOKOO .OOOKOO OOOOOKO KKKKKKK OOOOOKO OOOOOKO .OOOKOO .OOOKOO ..OKOOO ....OOO")
_half("rabbit", "..AA... ..APA.. ..APA.. ..APA.. ..AAAAA .AAAAAA .AAKAAA .AAKAAA AAAAAAP .WWAAWK .WWWWWW ..WWWWW ...WWWW")
_half("mouse", ".AAA... AAPPA.. APPPAA. APPAAAA .AAAAAA ..AAKAA ..AAKAA ..TTTTT ..TTTKK ...TTTK ....TTT")
_half("dog", "...AAAA .BAAAAA BBAAAAA BBAKAAW BBAKAWW BBAAAWW .BAAWWK ...AWWK ...AWWW ....WWR .....WR")
_half("lion", "...NNNN .NNNNNN NNAAAAA NNAAAAA NAAKAAA NAAKAAT NNAATTK NNAATTK NNAATTT .NNATTT ..NNNNN ...NNNN")
_half("panda", ".KK.... KKKKWWW KKWWWWW .WWWWWW .WWKKWW .WKKWKW .WKKKWW .WWWWWK .WWWWWW ..WWWWK ...WWWW")
_half("gorilla", "...AAAA ..AAAAA .AABBBB TAABTTT TABTKTT .ABTTTT .ABTTTK .ATTTTT .ATTKKK .AATTTT ..AAAAA AAAAAAA")
_half("frog", "..AA... .AWWA.. .AWKA.. .AAAAAA AAAAAAA AAAAAAA AAKKKKK AAAAAAA .TTTTTT ..TTTTT")
_full("dino", ".......AAAAA .......AKAAA .......AAAAA .......AAWWW A.....AAA... AA...AAAAAA. AAAAAAAAA.A. .AAAAAAAL... ..AAAAAL.... ...AA.AA.... ...A...A.... ...AA..AA...")
_full("dragon", "BB.......... BBB...AAA.A. BBBB.AAKAAA. .BBBBAAAAAAA ..BBBAA.AWAW ...BBAA..... A..BAAAA.... AA.AAAALL... .AAAAALLL... ..AAAALLL... ...AA..AA... ..YYY..YYY..")
_full("bird", "......RR.... ....RAAAA... ...AAAAAAA.. ..AAAAWWAA.. AAAAAAWKAYY. AABAAAAAAYYY .BBBAAAAAY.. .ABBBAATT... ..AAAATTT... ...AATTT.... ....Y..Y....")
_half("pumpkin", "......g ......g ...OOOO .OOOKOO OOKOOOO OKKKOOO OOOOOOK OOOOOOO OKOKOKO OKKKKKK .OKOKOK ..OOOOO")
_half("coffin", "...NNNN ..NnnnN ..NnnYN .NnnnYN .NnnYYY .NnnnYN ..NnnYN ..NnnYN ..NnnnN ..NnnnN ...NnnN ...NNNN")
_half("ghost_lady", "....DDD ...DDDD ..DDDTT ..DDKTT ..DDTTT ..DDTTK ..DDLLL .DDLLLL .DLLLLL .TLLLLL ..LLLLL ..LLLLL .LLLLLL .L.LL.L")
_half("doll", "...OOOO ..OOOOO .OOTTTT .OTTKTT .OTTTTT .OPTTTR ...TTTT ..UUUUU .TRUUYU .TRRUUU ...UUUU ...UU.U ...DD..")
_half("zombie", "...DDDD ..DDDDD ..GGGGG ..GWWGG ..GWKGG ..GGGGg ..GRRWR ...GGGG .NNNNNN GNNNnNN G.NNNNN ..UUUUU ..UU..U")
_half("mummy", "...WWWW ..wwwww ..WWWWW ..WKKKK ..WKYKK ..wwwww ..WWWWW ...wwww .WWWWWW .WwwwWW ..WWWWW ..wwwww ..WW.WW")
_half("horned", "R...... RR..... .RR.AAA .RAAAAA ..AAAAA ..AYKAA ..AAYAA ..AAAAA ..AWKWK ...AAAA ...BBBB ....BBB .....BB")
_half("wolf", ".AA.... .AAA... .ABAAAA .AAAAAA AAAYAAA AAAAKAA AAAAAWW .AAAWWK .AAWWWW ..AWKWK ...WWWW ....WWW")
_half("moth", "......S A....SS AA..SSS AAA.SRS AAAASSS ALAASSS AAAASSS AAAADSS .AAADSS ..AADSS ...ADSS .....SS")
_half("hockey_mask", "...wwww ..wWWWW .wWWWWW .WWKWWK .WWWWWW .WKKKWW .WKKKWW .WWWWWW .WKWWKW .wWWWWW ..WKWWK ..wWWWW ...wwww")
_half("mushroom", "....AAA ..AAAWW .AAAAWW .WWAAAA AWWAAAA AAAAAAA .AATTTT ...TKTT ...TKTT ...TTTT ....TTT")
_half("cube", "......G ....GGG ..GGGGG GGGGGGG NgGGGGG NNNgGGG NNNNNgG NnNNNNg NNNNnNN NNnNNNN ..NNNNN ....NNN ......N")
_full("tetromino", "UUU......... ULU......... UUUUUU...RRR ..ULUU...RLR ..UUUU...RRR ......RRRRRR ......RLRRLR YYYYYYRRRRRR YLYYLYRRRGGG YYYYYYRLRGLG YYYYYYRRRGGG YLYYLYGGGGGG YYYYYYGGGGGG")
_full("candy", "............ RR........RR RWR.PPPP.RWR RRRPPWWPPRRR .RRPWPPPPRR. ..PPWPPWPP.. ..PPPPPWPP.. .RRPPPPWPRR. RRRPPWWPPRRR RWR.PPPP.RWR RR........RR")
_full("melon", "..........GG ........RRgG ......RRRRgG .....RKRRRgG ...RRRRRKRgG ..RRKRRRRRgG .RRRRRRRRWgG RRRRRKRRWgG. gWWRRRWWgG.. GggWWWggG... .GGgggGG....")
_half("dice", "......W ....WWW ..WWWKW WWKWWWW wWWWKWW wwwWWWS wKwwwSS wwwwwSS wwKwwSK wwwwwSS wwwwKSS ..wwwSS ....wSS ......S")
_half("train", "...SSSS ..AAAAA .AAYYYY .AAAAAA .ACCCCA .ACCCCA .ACCCCA .AAAAAA .AYYAAA .AYYAAA .AAAAAA .BBBBBB ..D.... .D.DDDD")
_full("truck", "AAAAAAA..... AAAAAAA..... AAAAAAA.UUU. AAAAAAA.UCCU AAAAAAA.UCCU ALLLLLA.UUUU AAAAAAAUUUUU AAAAAAAUUUUY DDDDDDDDDDDD .DD.DD...DD. .DD.DD...DD.")
_full("axe", "..SSS....... .SwwwS.N.... SwwwwwNN.... SwwwwNN..... SwwwNN...... .SSNNww..... ..NNSwww.... .NN.SwwwS... NN...SwwS... N.....SS....")
_half("trident", "Y.....Y YY...YY YY...YY .Y....Y .Y....Y .YY...Y ..YYYYY ....YYY ......Y ......Y ......Y ......Y ......Y")
_full("claws", "W...W...W... WW..WW..WW.. .WW..WW..WW. .WW..WW..WW. ..WW..WW..WW ..WW..WW..WW ..wW..wW..wW .TTTTTTTTTT. .TNTTTNTTTN. .TTTTTTTTTT. ..TTTTTTTT..")
_half("ring", "......G .....GG ....GLG .....GG ...YYYY ..YY... .YY.... .YY.... .YY.... .YY.... ..YY... ...YYYY")
_half("lantern", ".....SS ....S.. ....S.. ..AAAAA ...KKKK ...YYYY ...YWWW ...YWWW ...YWWW ...YYYY ...KKKK ..AAAAA .AAAAAA")
_half("parachute", "...AAWW .AAAWWW AAAWWWA AAAWWWA AAWWWAA A..W..A .D..D.. ..D..D. ...D..D .....NN .....NY .....NN")
_full("pickaxe", "..SSSSSS.... .....SSSS... .......SSS.. .......NSSS. ......NN.SS. .....NN...S. ....NN....S. ...NN.....S. ..NN........ .NN......... NN..........")
_full("sponge", "............ .YYYYYYYYYY. YYYOYYYYYOYY YOYYYYOYYYYY YYYYOYYYYYOY YYOYYYYYOYYY YYYYYYOYYYYY OYYYOYYYYOYY YYOYYYYYYYYY YYYYYYOYYOYY .OOOOOOOOOO.")
_full("banana", "..........N. .........NN. .........YY. ........YYY. ........YYY. .......YYYY. ......YYYO.. ....YYYYYO.. N.YYYYYYO... NYYYYYOO.... .YOOOO......")
_half("barrel", "...NNNN ..SSSSS .NNnNNn .NNnNNn NNNnNNn SSSSSSS NNnNNNn NNnNNNn SSSSSSS .NNnNNn .NNnNNn ..SSSSS ...NNNN")
_full("crowbar", "...RRR...... ..RR.RR..... ..R...RR.... ......RR.... .....RR..... .....RR..... ....RR...... ....RR...... ...RR....... ...RR....... ..RR........ ..RRR.......")
_full("tractor", "......RRRR.. ......RCCR.. ..S...RCCR.. ..S...RCCR.. RRRRRRRRRR.. RYRRRRRDDDD. RRRRRRDDSSDD RRRRRDDSwwSD .DDD.DDSwwSD DSSD.DDSSSSD DSSD..DDDDD. .DD....DDD..")
_full("tank", "............ .....GGGG... ....GGGGGG.. ....GGRGGGGG ....GGGGGG.. .GGGGGGGGGG. GGGGGGGGGGGG gggggggggggg DSDSDSDSDSDS SDSDSDSDSDSD .DDDDDDDDDD.")
_half("trophy", "..YYYYY YYYLYYY Y.YLYYY Y.YLYYY Y.YYYYY .YYYYYY ...YYYY ....YYY .....OY ......Y .....YY ...NNNN ...NNNN")
_full("map", "TTT.....TTT. TTTTT.TTTTTT TGTTTTTTUUTT TGGTTTTUUUTT TTGTRTTTUTTT TTTRTRTTTTTT TTTTTTRTRTRT TTGTTTTRTRTT TGGGTTTTTRTT TTGTTTTTRTRT TTTTT.TTTTTT .TT.....TTT.")
_full("magnifier", "...SSSS..... ..SCCCCS.... .SCWWCCCS... .SCWCCCCS... .SCCCCCCS... .SCCCCCCS... ..SCCCCS.... ...SSSSNN... .......NNN.. ........NNN. .........NN.")
_full("web", "W.....W.....W .W....W....W. ..WWWWWWWWW.. ..WW..W..WW.. ..W.W.W.W.W.. ..W..WWW..W.. WWWWWWWWWWWWW ..W..WWW..W.. ..W.W.W.W.W.. ..WW..W..WW.. ..WWWWWWWWW.. .W....W....W. W.....W.....W")
_half("clown", ".GG.... GGGWWWW GGWWWWW GGWUWWW .WWKWWR .WWWWRR .WWWWWR .WRRWWW .WWRRRR ..WWRRR ...WWWW")
_full("surfboard", ".........www ........wWWw .......wWWWw ......wWAWw. .....wWAWw.. ....wWAWw... ...wWAWw.... ..wWAWw..... .wWWWw...... .wWWw....... .www........")
_full("racecar", "............ ....AA...... ...AKKA..... D..AAAAA...D DAAAAAAAAADD DDWWAAAAADDD DDD.AAAAADDD DSD.....DDSD DDD......DDD")
_full("spinner", "..AA....BB.. .AAAA..BBBB. .AALA..BLBB. ..AAAKKBBB.. ....KWWK.... ....KWWK.... ....DKKC.... ..DDD..CCC.. .DDSD..CWCC. .DDDD..CCCC. ..DD....CC..")
_half("saucer", ".....CC ....CWC ....CCC ...CCCC .SSSSSS SwwwwwS SYSSYSS .SSSSSS ...YY.Y ..Y...Y")
_half("bee_shield", "AAAAAAA ALLLLLA ALWWWWA ALWAAAW ALWAWWW AAWAWYY AAWAAAW .AAWWWW .AAAAAA ..AAAAA ...AAAA .....AA")
_half("cards_tile", "....... .TTTTTT .TTTTTT .TRRRRR .TTTTTR .TTTRRR .TTTTTR .TRRRRR .TTTTTT .TTTTTT .NNNNNN")
_full("billiard", "....DDDD.... ..DDDDDDDD.. .DDDWWWWDDD. .DDWWKKWWDD. DDDWKWWKWDDD DDDWWKKWWDDD DDDWKWWKWDDD .DDWWKKWWDD. .DDDWWWWDDD. ..DDDDDDDD.. ....DDDD....")
_half("spaceman", "...WWWW ..WWWWW .WWUUUU .WUUCCU .WUUUUU .WUUUUU .WWWWWW ..wwwww .WWWWWW WWWWRUY WW.WWWW ..WWWWW ..WW..W ..DD...")
_full("skateboard", "............ ............ A..........A AAAAAAAAAAAA .AAAAAAAAAA. .BBBBBBBBBB. ..SS....SS.. .DWWD..DWWD. .DWWD..DWWD. ..DD....DD..")
_half("throne", "Y....Y. YY..YYY .AAAAAA .ALLLLL .ALAAAA .ALAAAA .ALAAAA YYAAAAA YYBBBBB .YAAAAA .YYYYYY .YY.... .YY....")
_full("handcuffs", "..SSS....... .SS.SS...... SS...SS..... SS...SS..... .SS.SSw..... ..SSSwwSSS.. .....wSS.SS. .....SS...SS .....SS...SS ......SS.SS. .......SSS..")
_half("candle", "......O .....OY .....OY ......Y ......K ....WWW ....WwW ....WWW ....WWW ....WWW ....WWW ..YYYYY ...YYYY")
_half("mirror", "....YYY ...YYYY ..YYCCC ..YCWCC .YYCWCC .YYCCCC .YYCCCC ..YCCCC ..YYCCC ...YYYY ....YYY .....YY ......Y .....YY")
_half("bottle", ".....UU .....UU .....CC ....CCC ...CCWC ...CWCC ...CWCC ...UUUU ...UUUU ...CWCC ...CWCC ...CCCC ...CCCC ....CCC")
_half("ship_wheel", "......N .N....N ..NNNNN ..NN..N .NN.N.N .N...NN NNNNNNY NNNNNNY .N...NN .NN.N.N ..NN..N ..NNNNN .N....N ......N")
_half("tent", "......R .....GG .....Gg ....GGg ....GGg ...GGgg ...GGgn ..GGgnn ..GGgnn .GGggnn .GGgnnn GGGgnnn")
_full("pegasus", ".......AA... ..WW...AWW.. .WWWW.AWWKW. WWWWWAAWWWWW .wWWWWAWWWWT ..wWWWWAWW.. NwwwWWWWW... NNWWWWWWW... N.WWWWWWW... ..WW..WWW... ..WW...WW... ..WW...WW... ..DD...DD...")
_half("server", "SSSSSSS SDDDDDD SDGDDSS SDDDDDD SSSSSSS SDDDDDD SDGDDSS SDDDDDD SSSSSSS SDDDDDD SDYDDSS SDDDDDD SSSSSSS")
_half("phoenix", "Y.....O YO...OO RYO..OY RRYO.OK .RRYOYY .RRRYOO ..RRROO ...RRRO ....RRO ....YRR ...YORR ..YO.RO ..O.YRY ....O.Y")
_full("glove", "...AAAAA.... ..AAAAAAAA.. ..ALLAAAAAA. .AALAAAAAAA. .AAAAAAAAAA. .AABAAAAAAA. .AAABAAAAAA. .AAAABBBBBA. ..AAAAAAAAA. ..BBBBBBBBB. ..WWWWWWWW.. ..WRRRRRRW.. ..WWWWWWWW..")
_half("gi", ".WWWWWK WWWWWKW WWWWKWW WWwWWKW WWwWWWK WWwWWWW WWwWWWW TTAAAAA ..AAAAA ..WWWAA ..WWWAW ..WWWAW ..WWwWW")
_half("singlet", "..A.... ..AA... ..AAA.. ..AAAAA ..AAAAA ...AAAA ...AWWW ...AWAA ...AAAA ..AAAAA ..AAAAA ..AAAAA ..BBB..")
_half("goggles", "....... AA..... .AA.... ..AAAAA .ACCCCA .ACWCCA .ACWCCK .ACCCCA ..ACCCA ...AAA.")
_half("volley", "....WWW ..WWWUW .WWWWUW .YWWWUW WYYWWUU WWYYWWU WWWYYWW UUWWYYW WUUWWYY .WUUUWW .WWWUUU ..WWWWW ....WWW")
_half("waterball", "....YYY ..YYYYY .YYKYYY .YKYYYK KKYYYKY YYYYYKY YYYYYKY KKYYYKY .YKYYYK CYYKYYY UCCYYCC UUUCCUU .UUUUUU")
_half("handball", "....AAA ..AAAAA .AAAAAW .AAAWWA AAWWAAA AWAAAAA AWAAAAW AAWAAWA AAAWWAA .AAAWAA .AAAAWW ..BBBBB ....BBB")
_full("curl_stone", ".....RRRRR.. ....RR...... ....RR...... ..RRRRRRRR.. .SSSSSSSSSS. SSwwSSSSSSSS SwwSSSSSSSSD SSSSSSSSSSSD DDDDDDDDDDDD SSSSSSSSSSDD .SSSSSSSSDD.")
_full("foil", "W..........W wW........Ww .wW......Ww. ..wW....Ww.. ...wW..Ww... ....wWWw.... ....wWWw.... ...wW..Ww... .AAW....WAA. ..AA....AA.. .NNAA..AANN. NN........NN")
_full("bike", "...AA....SS. ....A.....S. ...AAAAAAAS. ...AA....AA. ..A.A...AA.. .SSS.A.A.SSS S..AS.AA.S.S S.AAAAA.S..S S...S...S..S .SSS.....SS.")
_full("kayak", "YY.......... YYN......... .YN......... ...N.TT..... ....NTT..... ...RRNRR.... AAAARRNAAAAA .AAAAAAANAA. ..BBBBBBBN.. UUUUUUUUUNYY CUUCUUCUUUYY")
_half("medal", "RR..... RRR.... .RRR... .WRRR.. ..WRRR. ...WRRR ....YYY ...YYLY ..YYYYO ..YYOYO ..YYYYO ..YYYYO ...YYYY ....YYY")
