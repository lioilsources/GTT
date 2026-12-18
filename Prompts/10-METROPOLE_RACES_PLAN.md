# METROPOLE_RACES_PLAN.md

**Stav:** nový milník **M28 – Závody** a vypínač provozu. Doplňuje plány 00–09; kde se liší, platí tento.
**Datum:** 2026-12-18
**Pro:** kódovací model (Opus, střední effort). **OVĚŘ** = ověř v kódu nebo měřením, než na tom postavíš kód. Kapitola 15: odpovědi Ol1na a zbylé otevřené otázky (u nich platí default, dokud Ol1n nerozhodne). Uzavřená rozhodnutí starších plánů neotvírej (hlavně C4, C5 mimo závod se srážkami (Z2), C7 a tabulku „Co do hry nejde“ z plánu 07, R7, R9, R10, R11).

---

## 1. Zadání Ol1na (2026-12-18)

- Přidat **závody** a v Nastavení možnost **vypnout provoz**.
- Závod je vždy celý **okruh nebo osmička** městem nebo kolem města. Zajímavé tratě, klidně **tři na město**, kolem význačných památek.
- Kdo výzvu přijme, dostane **navigaci na start** a má **30 s** se tam dostat. Na startu **zastaví a počká na semafor**.
- Při jízdě je vidět **pořadí jezdců** a **čára na silnici ukazuje trať**.
- Jede se na **jedno kolo nebo víc**.
- Plán má navrhnout: s počítačem nebo jen lidé, kolik aut na startu, hodnocení, trofeje, jak často se závod vypisuje, kudy vede a co dalšího k závodu patří. Pro **všechna města**.
- **Srážky (Ol1n 2026-12-18):** auta se srážejí jako v demoličním derby, ale volitelně: srážky jsou volba závodu.
- **Odpovědi Ol1na (2026-12-18):** soupeři lidé i počítač; závod se zatím **vypisuje tlačítkem** (pro testy) a **nejvýš jeden závod najednou**; kdo je daleko, má střih na nájezd; vlastní auto i s tuningem; vypínač provozu vypne **i tramvaje a policii**; jede se **jen po trati**, bez zkracování.

## 2. Rozhodnutí

| # | Rozhodnutí | Proč |
|---|---|---|
| Z1 | **Lidé i počítač.** Na startu je vždy **8 aut**: všichni lidé, kteří přijali, a zbytek doplní jezdci počítače. Jezdec počítače je vždy označený (`raceAiTag`), nikdy se nevydává za člověka. | Online bývá 0–10 lidí na všechna města (plán 07 kap. 1). Závod jen pro lidi by se většinou nejel. Plán 07: „boti vydávaní za lidi ne“. |
| Z2 | **Srážky jsou volba závodu** (`raceCollisions`, výchozí vypnuto). Vypnuto: závodníci jsou duchové jako dosud. Zapnuto: **derby**, auta se srážejí, sbírají poškození a zničené auto ze závodu vypadne (kap. 6a). | Rozhodnutí Ol1na. Mění C5 a plán 07 („srážky mezi lidmi ne“) **jen uvnitř závodu se srážkami**; mimo něj jsou cizí auta dál duchové. Zpoždění sítě je přiznaná mez (kap. 6a). |
| Z3 | **Jezdec počítače jede „po kolejích“:** jeho poloha je čistá funkce času (P0), stejná ve W, F i v Go. Nic se neposílá po síti, žádný hostitel simulace. | Fyzika W a F se shoduje jen v toleranci (plán 07). Funkce času dá všem stejný závod zadarmo a nezávisí na mostech, kde skriptovaný řidič selhává. |
| Z4 | **Závod funguje i bez sítě.** Bez Spolu, bez serveru i s `?solo` vypíše tlačítko závod proti počítači. | C1: hra je bez sítě stejná. |
| Z5 | **Při závodě je trať uzavřená:** závodník nemá provoz, tramvaje ani policii, bez ohledu na Nastavení. Chodci zůstávají na chodnících (R7). | Provoz si každý klient simuluje sám, takže by měl každý jiné překážky. Příběhem je „závod má povolení“. |
| Z6 | **Server nic nerozhoduje o jízdě** (C7): dává společný start, skládá startovní pole, přepojuje průběh a z časů klientů sestaví pořadí. Hlídá jen meze (pořadí kontrol, nejkratší možný čas, shoda s časem serveru). | Drží zavedený model Spolu. |
| Z7 | **Tratě jsou obsah města** (`content/cities/<město>/races.yaml`), do balíčku je peče `citypack`. Tři na město: krátký okruh, osmička, velký okruh. | Trať potřebuje graf silnic, ten má jen `citypack`. Stejný vzor jako spoty. |
| Z8 | **Jede se vlastním autem** i s vylepšeními z garáže, jako Sprint. | Lepší auto má být k něčemu. Počítač se řídí licencí hráče (kap. 8), ne autem. |
| Z9 | **Žádný žebříček světa.** Jen rekord dne a rekord trati se jménem (jako rekord spotu) a osobní rekordy. | Plán 07: bez rozhodčího na serveru se žebříček neuhlídá. |
| Z10 | **Žádný text od hráče** (C4): nové zprávy mají jen čísla a id pevné délky. | Test `server/coop/internal/schema`. |
| Z11 | Všechna čísla v `content/tuning.yaml` → `race`, texty v `i18n/` (`race*`), barvy v `design/tokens.json` → `color.race`. Kód až po specifikaci (`specs/race.md`). | Invarianty repa. |
| Z12 | Vypínač provozu je samostatná malá věc (fáze R0) a jde ven první. Vypne auta provozu, tramvaje i policii (kap. 11). | Nezávisí na závodech. Rozhodnutí Ol1na. |
| Z13 | **Závod se vypisuje tlačítkem** `raceAnnounce` („Vypsat závod“). Pevný rozpis (čtvrthodiny) se teď nedělá (kap. 9, 14). | Rozhodnutí Ol1na: na tlačítko, pro testy. |
| Z14 | **Nejvýš jeden závod najednou** v místnosti města, tj. ve městě. Žádné rozjížďky: v poli je nejvýš 8 lidí, další dostane „plno“. Kdo tlačítko zmáčkne, když závod už je, vidí ho a může se přihlásit, je-li ještě otevřený. | Rozhodnutí Ol1na. |
| Z15 | **Jede se jen po trati.** Kontrola je na každé odbočce trati a mezi nimi hustě; kdo z trati sjede, vrátí se na poslední kontrolu (kap. 6). | Rozhodnutí Ol1na: zkracovat se nesmí. |

## 3. Průběh závodu

`T0` = zhasnutí semaforu (start). Časy jsou čas serveru (`Welcome`/`Pong`), bez sítě místní hodiny.

| Kdy | Co se děje |
|---|---|
| `T0 − 90 s` | **Vypsání a výzva.** Někdo zmáčkne `raceAnnounce` a vybere trať (cesty níže); je tím přihlášený. Ostatním v místnosti přijde karta `raceOffer` (jméno trati, počet kol, délka, „start za 1:30“) s `raceGo` a `raceNotNow`. Karta počká, dokud hráč hraje minihru nebo je v zápase; po `T0 − 30 s` už se neukáže. **Je-li vypisující v místnosti sám nebo bez sítě, výzva odpadá** a hned běží sběr: `T0 = teď + race.gather_s`. |
| přijetí | **Navigace na start** (tichá, jako u srazu). Je-li start po silnici dál než `race.stage_far_m`, hra hráče střihem přesune na **nájezd**: `race.stage_m` před startovní čáru, čelem ke startu (střih jako `specs/travel.md`, zdarma). |
| `T0 − 30 s` | **Sběr.** Přihlášky končí, pole je dané (lidé + počítač do 8). Všem běží odpočet `raceToGrid` „Na start: 0:30“. |
| příjezd na rošt | Auto v zóně roštu pod `race.grid_stop_mps` se usadí na **další volné místo** a stojí (ruční brzda, vstup jízdy zamčený; kamera, rádio a klakson fungují). **Kdo přijede dřív, stojí vpředu.** Jezdci počítače stojí za lidmi. |
| `T0 − 5 s` | **Semafor.** Kdo ještě není na roštu, je postaven na své místo (vzadu). Pět červených světel se rozsvítí po `race.lights_step_ms`, každé s pípnutím. |
| `T0` | Světla zhasnou, vstup se odemkne, běží čas. Předčasný start nejde. |
| jízda | Kontroly popořadě, kola, pořadí, čára trati, se srážkami poškození (kap. 6, 6a a 7). |
| cíl vítěze | Ostatní mají `race.finish_window_s` na dojetí. Pak se nedojetí seřadí podle postupu. |
| konec | **Výsledky:** pódium (první tři auta), tabulka, nejrychlejší kolo, odměna, body licence, poháry. Tlačítka `raceRematch` (stejná trať znovu, hned) a `raceDone`. |

Cesty do závodu. Všechny vypisují ten jediný závod ve městě (Z14) a končí stejným průběhem:

1. **Tlačítko `raceAnnounce`** v aplikaci Závody, u startu trati (značka ve světě, kontextová akce) a v ladicím panelu. V aplikaci hráč vybere jednu ze tří tratí města, u startu je to ta trať. Funguje i bez sítě (proti počítači).
2. **Pozvánka `INVITE_RACE`** v kole signálů (R5) udělá totéž co tlačítko; nese trať (nová věc `THING_RACE`). **OVĚŘ**, co dnes `INVITE_RACE` s památkou dělá v klientech (text `coopSig_inviteRace` „Závod? Cíl: {landmark}“), a nahraď to: klient protokolu 6 posílá trať, starší klient pozvánku na trať nedostane.
3. **Odveta** `raceRematch` po výsledcích vypíše stejnou trať znovu.

Je-li ve městě závod už vypsaný nebo jede, tlačítko ho ukáže místo výběru trati: v době přihlášek jako přihlášku, potom `raceBusy` („Ve městě jede závod, další až po něm“) s odpočtem do konce. Bez sítě a v místnosti, kde je hráč sám, platí totéž pro jeho vlastní závod.

## 4. Tratě

### 4.1 Tvary

- **Okruh:** uzavřená smyčka, žádná hrana se nejede dvakrát.
- **Osmička:** dvě smyčky se společným křížením. Křížení je uzel, nebo krátký společný úsek jetý v opačných směrech (most, hráz). Tentýž směr téže hrany se v jednom kole nejede dvakrát.
- Start a cíl jsou na stejné čáře. Jede se jedním směrem (`dir` v definici), protisměr se neuznává.

### 4.2 Tři tratě na město

| Druh | Délka | Kola | Kudy |
|---|---|---|---|
| `short` krátký okruh | 2–3,5 km | 3 | jedna čtvrť, kolem 3–5 památek |
| `eight` osmička | 3,5–6 km | 2 | dvě čtvrti nebo dva břehy, křížení u památky nebo na mostě |
| `grand` velký okruh | 7–12 km | 1 | kolem města: nábřeží, bulváry, mosty, co nejvíc památek |

Počet kol dopočítá `citypack`: `laps = clamp(round(race.target_m / délka), 1, race.laps_max)`, definice ho smí přepsat. Cíl je závod na 3–5 minut.

### 4.3 Definice a stavba

`content/cities/<město>/races.yaml` (nové schéma `schema/races.schema.json`), pořadí v souboru je součást protokolu (jen přidávat na konec):

```yaml
races:
  - id: prague_castle_eight        # i18n race_<id>_title
    kind: eight                    # short | eight | grand
    start: {a: "Klárov", b: "Pod Bruskou"}   # crossing of two named streets, as in content/bench
    via: [prague_castle, st_nicholas, rudolfinum]   # landmark ids or {a, b} crossings, in driving order
    laps: 2                        # optional override
```

- `citypack` spojí body po sobě a poslední zpět se startem nejkratší cestou podle `specs/route.md` (jen ponechané hrany, jednosměrky platí). Bod-památka = nejbližší ponechaná hrana do `race.via_search_m` od kotvy památky.
- Do balíčku zapíše `races.pb`: pro každou trať hrany v pořadí jízdy, lomenou čáru (dm), délku, počet kol, kontroly (na každém uzlu, kde trať odbočí o víc než `race.cp_turn_rad`, a jinak nejvýš po `race.cp_every_m`; kontrola 0 = startovní čára), místa roštu, nájezd a **otisk** `fp = fnv1a32` nad pořadím hran. **OVĚŘ**, jak se do balíčku dostávají spoty (`spots.pb`), a použij stejný postup včetně `packs.lock` a `metro bundles publish`.
- `metro gen` dá serveru jen seznam tratí města v pořadí souboru (`server/coop/internal/shared`); balíčky server dál nepotřebuje.

### 4.4 Validace (`citypack validate`, chyba = balíček se nevydá)

- Trať je uzavřená a délkou padne do pásma svého druhu (`race.len_m.<kind>`).
- Žádná hrana dvakrát ve stejném směru. `short` a `grand` se nekříží, `eight` má právě jedno křížení.
- Jen ponechané hrany, žádné uličky, pěší zóny, koleje bez silnice ani trajekty. Přechody vrstev (mosty, tunely) jen po sousedních hranách.
- Před startovní čárou je rovný úsek aspoň `race.grid_len_m` (změna směru pod `race.grid_turn_rad`) na silnici se dvěma pruhy v jednom směru nebo šířkou aspoň `race.grid_width_m`. Rošt: 2 sloupce × 4 řady po `race.grid_row_m`.
- Žádná zatáčka ostřejší než `race.turn_max_rad` na jediném uzlu (otočka na místě).
- **Průjezd:** autopilot měření (`specs/bench.md`, `oneway: true`) trať v simulaci bez vykreslování objede s 0 `respawns` a 0 pády do vody. Známé hrany, kde skriptovaný řidič selhává (mosty v Mexico City, Káhiře, Soulu a nadjezd v Bombaji z milníků M21–M27), trať buď mine, nebo se nejdřív opraví.
- `citypack preview` vykreslí trať do obrázku (čára, start, kontroly, jména památek) pro schválení Ol1nem.

### 4.5 Náměty tratí pro všechna města

Body jsou id z `landmarks.yaml`. Je to zadání směru, ne hotová geometrie: **OVĚŘ** každou trať v grafu (jednosměrky umí otočit směr, pěší zóny vynutí vedlejší ulici). Bod smíš vyměnit za sousední památku, téma trati zůstává. Hotové náhledy schvaluje Ol1n (K10).

| Město | Krátký okruh (`short`) | Osmička (`eight`) | Velký okruh (`grand`) |
|---|---|---|---|
| `nyc` | **Midtown:** `times_square`, `grand_central`, `chrysler`, `st_patricks`, `rockefeller` | **Broadway:** `flatiron`, `empire_state`, `times_square`, `msg`; křížení na Herald Square | **Kolem Manhattanu:** `one_wtc`, Hudson (`hudson_yards_30`), `carnegie_hall`, `un_hq`, East River, `brooklyn_bridge`, `city_hall` |
| `prague` | **Staré a Nové Město:** `national_theatre`, `rudolfinum`, `municipal_house`, `main_station`, `national_museum`, `dancing_house` | **Hradní:** Klárov (křížení), Chotkova, `prague_castle`, `st_nicholas`, Mánesův most, `rudolfinum`, Čechův most | **Velký pražský:** `vysehrad`, nábřeží, `petrin_tower` (Újezd), Letná, `vitkov`, `zizkov_tower`, `national_museum` |
| `tokyo` | **Ginza:** `ginza_clock`, `kabukiza`, `tsukiji_outer`, `hamarikyu` | **Palác a věž:** okruh kolem paláce (`nijubashi`, `budokan`, `national_diet`) a jižní smyčka (`zojoji`, `tokyo_tower`, `roppongi_hills`) | **Sumida:** `tokyo_station`, `nihonbashi`, `akihabara`, `tokyo_national_museum`, `kaminarimon`, `skytree`, `kokugikan`, `kachidoki_bridge` |
| `moscow` | **Kolem Kremlu:** `borovitskaya_tower`, `manege`, `historical_museum`, `st_basils`, `zaryadye`, nábřeží | **Přes řeku:** Kreml a Zamoskvorečí (`tretyakov`, `house_on_embankment`), křížení u `bolshoy_kamenny` | **Sadový okruh:** `foreign_ministry`, `kudrinskaya`, `red_gates`, `kotelnicheskaya`, `gorky_park` |
| `istanbul` | **Sultanahmet:** `hippodrome`, `blue_mosque`, `hagia_sophia`, `topkapi_palace`, `sirkeci_station`, pobřežní silnice | **Zlatý roh:** dva mosty, `spice_bazaar`, `suleymaniye`, `galata_bridge`, `galata_tower` | **Bospor:** `taksim_square`, `dolmabahce_palace`, `ortakoy_mosque`, zpět horem. OVĚŘ druhý přejezd Bosporu v grafu: je-li, veď okruh přes oba kontinenty (`bosphorus_bridge`, `beylerbeyi_palace`, `maidens_tower`) |
| `rio` | **Copacabana:** `copacabana_beach`, `copacabana_fort`, zpět vnitřní třídou | **Lagoa a Ipanema:** okruh kolem `lagoa`, smyčka `ipanema_beach`, `arpoador` | **Centro a zátoka:** `sambadrome`, `lapa_arches`, `municipal_theatre`, `museum_of_tomorrow`, `flamengo_park`, `botafogo_cove`, zpět tunelem |
| `hongkong` | **Central:** `old_supreme_court`, `st_johns_cathedral`, `hong_kong_park`, `tai_kwun`, `man_mo_temple`, `central_ferry_pier` | **Kowloon:** `clock_tower`, `cultural_centre`, `kowloon_park`, `temple_street`, `ladies_market`; osa Nathan Road | **Přístav:** `convention_centre`, `noonday_gun`, `victoria_park`, tunelem do Kowloonu a druhým zpět. OVĚŘ oba tunely; jinak okruh po ostrově přes `victoria_peak` |
| `havana` | **Stará Havana a Prado:** `capitolio`, `paseo_del_prado`, `la_punta`, `parque_central` | **Vedado:** `hotel_nacional`, `coppelia`, `escalinata`, `callejon_de_hamel` | **Malecón:** `la_punta`, `malecon`, `torreon_chorrera`, `plaza_de_la_revolucion`, `capitolio` |
| `paris` | **Louvre a Opera:** `louvre`, `palais_royal`, `opera_garnier`, `madeleine`, `place_concorde`, `tuileries` | **Seina:** levý břeh (`tour_eiffel`, `trocadero`, `invalides`) a pravý (`place_concorde`, `louvre`, `pont_neuf`, `musee_orsay`); křížení u `pont_alexandre_iii` | **Tour de Paris:** `arc_de_triomphe`, `place_concorde`, `hotel_de_ville`, `colonne_juillet`, `pantheon_paris`, `invalides`, `tour_eiffel`, `trocadero` |
| `london` | **Westminster:** `big_ben`, `westminster_abbey`, `st_jamess_park`, `buckingham_palace`, `trafalgar_square` | **Dva mosty:** `tower_of_london`, `tower_bridge`, `the_shard`, `borough_market`, `the_monument` | **Od Hyde Parku k Toweru:** `marble_arch`, `piccadilly_circus`, `st_pauls_cathedral`, `tower_bridge`, `tate_modern`, `london_eye`, `big_ben`, `hyde_park` |
| `berlin` | **Tiergarten:** `siegessaeule`, `brandenburger_tor`, `reichstag`, `haus_der_kulturen` | **Unter den Linden:** sever (`neue_synagoge`, `hackesche_hoefe`, `berliner_dom`) a jih (`checkpoint_charlie`, `potsdamer_platz`, `brandenburger_tor`); křížení s Friedrichstraße | **Podél Zdi:** `potsdamer_platz`, `checkpoint_charlie`, `oberbaumbruecke`, `east_side_gallery`, `alexanderplatz`, `mauer_gedenkstaette`, `reichstag` |
| `rome` | **Koloseum:** `colosseo`, `arco_di_costantino`, `circo_massimo`, `bocca_della_verita`, `teatro_di_marcello`, `vittoriano` | **Tibera:** Vatikán (`castel_sant_angelo`, `piazza_san_pietro`) a centrum (`piazza_navona`, `campo_de_fiori`); křížení na mostě | **Sedm pahorků:** `piazza_del_popolo`, `villa_borghese`, `santa_maria_maggiore`, `colosseo`, `terme_di_caracalla`, `piramide_cestia`, `isola_tiberina`, `castel_sant_angelo` |
| `tehran` | **Park Laleh:** `laleh_park`, `carpet_museum`, `contemporary_art_museum`, `university_tehran_gate` | **Valiasr:** `valiasr_street`, `daneshjoo_park`, `city_theater_tehran`, `ferdowsi_square`, `hasan_abad_square` | **Od Azadi k bazaru:** `azadi_tower`, `ferdowsi_square`, `toopkhaneh_square`, `golestan_palace`, `grand_bazaar_tehran` |
| `jakarta` | **Monas:** okruh kolem `monas`, `gambir_station`, `istiqlal`, `jakarta_cathedral`, `national_museum_jakarta` | **Kota Tua:** `fatahillah_square`, `jakarta_kota_station`, `toko_merah`, `kota_intan_bridge`, `museum_bahari` | **Thamrin a Sudirman:** `monas`, `selamat_datang`, `gelora_bung_karno`, `taman_suropati`, `lapangan_banteng` |
| `buenosaires` | **9 de Julio:** `obelisco_ba`, `teatro_colon`, `plaza_del_congreso`, `palacio_barolo` | **Puerto Madero:** `plaza_de_mayo`, `diques_puerto_madero`, `puente_de_la_mujer`; křížení na mostě přes dok | **Recoleta až La Boca:** `cementerio_recoleta`, `floralis_generica`, `torre_monumental`, `plaza_dorrego`, `caminito`, `la_bombonera` |
| `mexicocity` | **Ovál Amsterdam:** `parque_mexico` (ulice na místě bývalého dostihového oválu), 4 kola | **Reforma:** `angel_independencia`, `diana_cazadora`, `monumento_cuauhtemoc`, `glorieta_insurgentes`, `monumento_revolucion` | **Chapultepec až Zócalo:** `castillo_chapultepec`, `museo_antropologia`, `alameda_central`, `bellas_artes_mx`, `zocalo_mx`, `fuente_cibeles` |
| `bangkok` | **Rattanakosin:** `giant_swing`, `loha_prasat`, `golden_mount`, `phra_sumen_fort` (ne kolem paláce, rozhodnutí M27) | **Yaowarat:** `yaowarat_road`, `wat_traimit`, `hua_lamphong`, `wat_mangkon`, `khlong_ong_ang` | **Řeka a Lumphini:** `lumphini_park`, `hua_lamphong`, `pak_khlong_talat`, `wat_pho`, mostem na druhý břeh (`wat_arun`, `santa_cruz_church`), `mahanakhon` |
| `mumbai` | **Fort:** `flora_fountain`, `csmt_mumbai`, `rajabai_clock_tower`, `churchgate_station`, `wellington_fountain` | **Marine Drive:** `marine_drive_mumbai`, `girgaum_chowpatty`, `wankhede_stadium`, zpět vnitřní třídou | **Od Brány po Haji Ali:** `gateway_of_india`, `sassoon_docks`, `marine_drive_mumbai`, `hanging_gardens_mumbai`, `haji_ali_dargah`, `mumba_devi_temple`, `csmt_mumbai` |
| `sydney` | **Domain:** `art_gallery_nsw`, `mrs_macquaries_chair`, `finger_wharf`, `st_marys_cathedral` | **Pyrmont:** `sydney_fish_market`, `maritime_museum`, `darling_harbour`, `chinese_garden_of_friendship`, `anzac_bridge` | **Přístavní most:** `central_station`, `sydney_town_hall`, `the_rocks`, `sydney_harbour_bridge`, smyčka na severním břehu, zpět (OVĚŘ tunel; jinak most oběma směry), `state_library_nsw` |
| `miami` | **Ocean Drive:** `ocean_drive_deco`, `lummus_lifeguard_towers`, `espanola_way`, `flamingo_park` | **Downtown a Brickell:** `freedom_tower`, `bayfront_park`, `miami_tower`, dva mosty přes `miami_river`, `brickell_key` | **Dvě hráze:** `arsht_center`, `macarthur_causeway`, `south_pointe_pier`, `lincoln_road`, `venetian_causeway` |
| `cairo` | **Gezira:** `talaat_harb_square`, `egyptian_museum`, `qasr_al_nil_bridge`, `cairo_opera_house`, `cairo_tower`, druhým mostem zpět | **Citadela:** `sultan_hasan_mosque`, `al_rifai_mosque`, `ibn_tulun_mosque`, `muhammad_ali_mosque` | **Okruh pyramid** v Gíze: `great_pyramid`, `great_sphinx`. OVĚŘ ponechané silnice kolem plošiny; jinak nilské nábřeží (`manial_palace`, `nilometer`, `coptic_museum`) |
| `seoul` | **Gwanghwamun:** `gwanghwamun_gate`, `gwanghwamun_square`, `deoksugung`, `bosingak`, `folk_museum_seoul` | **Jongno:** `jongmyo`, `gwangjang_market`, `heunginjimun`, `ddp`, `cheonggyecheon_source` | **Hradby a Namsan:** `sungnyemun`, `old_seoul_station`, `namsan_tower`, `ddp`, `naksan_wall`, `changdeokgung`, `gyeongbokgung` |

## 5. Jezdci počítače (P0)

Modul `race`, operace `aiPos` ve vektorech. Vstup: lomená čára trati z `races.pb`, `level` 1–5, `seed`, index jezdce `k`, čas od startu v ms. Výstup: kolo, dráha `s` (dm), z ní poloha, natočení a vrstva. Jen celá čísla; odmocnina jako ve `specs/route.md` (`floor(sqrt())`).

- **Profil rychlosti trati** (jednou při startu): trať se převzorkuje po `race.ai.sample_m`. Limit v bodě = menší z `top_dms[level]` a rychlosti, kterou dovolí poloměr zatáčky a `lat_dms2[level]`. Průchod dopředu omezí zrychlení (`acc_dms2[level]`), průchod dozadu brzdění (`brake_dms2[level]`). Z toho tabulka času k dráze v ms.
- **Jezdec:** tempo `pace_pm` (promile) z `Prng(seed XOR k)` v rozpětí `race.ai.pace_spread_pm`, reakce na start `react_ms`, v každém kole `race.ai.slips` zaváhání na vylosovaných místech (krátké zpomalení). Tím se pole roztáhne a pořadí se během závodu mění.
- **Stopa:** každý jezdec jede čáru posunutou o `(k mod 3 − 1) · race.ai.lane_m`, aby se duchové nepřekrývali.
- Jména jezdců počítače: stejné seznamy jako jména lidí (indexy z `seed`), vždy se štítkem `raceAiTag` a barvou `color.race.ai`.
- **Úroveň** `level` = třída licence hráče (kap. 8). Ve více lidech medián tříd lidí v poli (určí server ve `RaceField`).
- Kreslí se jako cizí auto Spolu (duch, bez kroužku člověka), výška z terénu, v tunelu jen v tunelu.

## 6. Pravidla závodu (P0, `specs/race.md`, `vectors/race.json`)

Stav a akce ve tvaru pravidel miniher (`specs/minigames/README.md`), jen celá čísla. Kde je auto, rozhoduje svět (P1), pravidla počítají.

- **Fáze závodu:** `none → open → gather → lights → run → done → none`. Nový závod jde vypsat jen ve fázi `none` (Z14); `open` přeskočí, kdo vypisuje sám nebo bez sítě. Server i klient bez sítě používají stejnou funkci.
- **Rošt:** místo podle pořadí příjezdu, pak jezdci počítače.
- **Kontroly:** `cp` s indexem a časem, jen popořadě; kontrola 0 je startovní čára a uzavírá kolo. Projetí = do `race.cp_radius_m` + polovina šířky silnice (jako Sprint). Kontrola je na každé odbočce trati, takže každá zkratka nějakou mine (Z15).
- **Kolo a cíl:** po `laps` kolech `finish`. Čas kola = rozdíl časů na čáře.
- **Pořadí za jízdy:** dokončená kola, pak projeté kontroly, pak dřívější čas na poslední kontrole. Mezi dvěma kontrolami se pro kreslení pořadí bere dráha po trati (průmět nakreslené polohy na čáru; u počítače `aiPos`).
- **Výsledné pořadí:** dojetí podle času; nedojetí podle postupu; vzdání a odpojení poslední. Shoda času = dřívější místo na roštu.
- **Strop:** `race.time_cap_s`; po cíli vítěze `race.finish_window_s`.
- **Body licence, odměna a pohár** z pořadí (kap. 8).

P1 (scénáře `scenarios/race/`):
- **Držení na roštu** a odemčení vstupu v `T0`.
- **Návrat na trať:** vyproštění (`specs/flow.md`), voda nebo tlačítko `raceToTrack` postaví auto na poslední projetou kontrolu ve směru trati, rychlost 0. Čas běží dál.
- **Vynechaná kontrola:** šipka a čára k ní, text `raceMissedCp`.
- **Mimo trať** (Z15): auto je dál než `race.off_track_m` od čáry trati, nebo v jiné vrstvě než trať v nejbližším bodě. Hned šipka zpět a text `raceOffTrack`; trvá-li to déle než `race.off_track_s`, střih na poslední projetou kontrolu ve směru trati, rychlost 0. Čas běží dál.
- **Protisměr:** natočení proti směru trati déle než `race.wrong_way_s` → `raceWrongWay`.
- **Během závodu nejde:** minihra, Foťák, garáž, taxi, metro, zkušební jízda. Hledanost se nepočítá a po závodě je stejná jako před ním. Skok a boost fungují.
- **Pauza:** v závodě s lidmi čas běží dál (jako u stolu). Sám proti počítači pauza závod zastaví.
- **Vzdání:** `raceGiveUp` v pauze. Odpojení delší než `race.away_s` = nedojel.

## 6a. Srážky: derby (volitelné, fáze R7)

Kdo závod vypisuje, zvolí na kartě `raceAnnounce` přepínač `raceCollisions` („Srážky“, výchozí vypnuto). Karta výzvy, pilulka a aplikace Závody ukazují ikonu srážek, takže kdo se přihlásí, ví, do čeho jde. Odveta volbu převezme. Je to volba závodu, ne Nastavení hráče: v jednom závodě se buď srážejí všichni, nebo nikdo.

**Poškození (P0, modul `race`, op `damage`):**
- Každé auto má poškození 0–`race.derby.hp` (celé číslo). Náraz přidá `max(0, dv − race.derby.dv_min) · race.derby.dmg_per_dms` podle změny rychlosti v dm/s; boční a zadní náraz od soupeře se násobí `race.derby.side_pm`, náraz do zdi a budovy `race.derby.wall_pm` (promile).
- Při poškození `hp` je auto **zničené**: zakouří, zastaví, vypadne. V pořadí je za všemi, kdo jedou, mezi zničenými podle postupu v okamžiku zničení. Žádný oheň ani výbuch (R7), jen kouř, otlučená karoserie a kulhavý zvuk motoru.
- Poškození od `race.derby.slow_from` zpomaluje: nejvyšší rychlost klesá lineárně až na `race.derby.slow_pm` při `hp`.
- Návrat na trať (vyproštění, mimo trať) poškození nemaže.
- **Sestřel:** zničí-li soupeře náraz, ve kterém auto hráče bylo útočníkem (vyšší rychlost do směru nárazu), počítá se hráči sestřel. Odměna `economy.race_takedown` za kus, do denního stropu závodů.

**Fyzika (P1, scénáře `scenarios/race/derby_*`):**
- **Lidé mezi sebou:** každý klient řeší srážky jen pro své auto, s pevnou hmotností jako dvě rovná auta (ne tank ze `specs/ram.md`; ten v závodě se srážkami neplatí). Soupeř je těleso v poloze z poslední zprávy, posunuté dopředu o jeho rychlost (nejvýš `race.derby.extrap_ms`). Když je zpráva starší než `race.derby.stale_ms`, je soupeř zase duch, aby nevznikaly nárazy od teleportu. Každý si sám spočítá a pošle své poškození; náraz tak oba vidí skoro stejně, ne přesně (přiznaná mez, jako u Sprintu ve dvou).
- **Lidé a počítač:** jezdec počítače zůstává na kolejích (Z3), aby byl závod u všech stejný. Pro hráče je to pevné těleso jako tramvaj; náraz do něj hráče odrazí. Náraz se jezdci počítače promítne jako **zaváhání** (P0: `aiPos` dostane seznam nárazů `{k, ms, dv}` a každý přidá zpomalení a poškození). Seznam nárazů rozesílá server (`RaceHit`), takže ho mají všichni stejný; bez sítě je místní. Zničený jezdec počítače zastaví u kraje a zmizí.
- Mezi sebou se jezdci počítače nesrážejí (posun stopy z kap. 5 je drží od sebe).
- Na roštu a do `T0 + race.derby.grace_s` se nikdo nesráží (žádné vytlačení ze startu).

**Co hráč vidí:** ukazatel poškození u pilulky (pruh v `color.race.damage`), ve věži pořadí přeškrtnutí zničení, toast `raceWrecked` a `raceTakedown`. Ve výsledcích sloupec sestřelů.

**Server (protokol 6):** `RaceJoin` nese volbu srážek ze `RaceNew`; nové zprávy `RaceDmg{hp}` (K → S, vlastní poškození, jen roste, nejvýš o `hp` za `race.derby.dmg_rate_s`) a `RaceHit{k, ms, dv}` (K → S náraz do jezdce počítače, S → K všem, nejvýš `race.derby.ai_hits_max` za závod a jezdce). Mimo meze = zpráva se zahodí. Server dál nic nesimuluje (C7).

**Trofeje navíc:** „Demolice“ (počítadlo sestřelů) a „Bez škrábnutí“ (výhra v závodě se srážkami s poškozením pod `race.derby.clean_max`).

## 7. Co hráč vidí

- **Čára trati na silnici:** pás `race.line_width_m` v barvě `color.race.line` se šipkami po `race.chevron_m` ve směru jízdy, ve správné vrstvě (most, tunel) jako čára navigace. Plně je vidět jen dalších `race.line_ahead_m`, zbytek trati slabě (`race.line_far_alpha`), aby křížení osmičky nemátlo. Další kontrola je příčný pruh přes silnici.
- **Start a cíl:** šachovnicový pruh na silnici, vyznačená místa roštu, nad silnicí brána se semaforem (jednoduchý model kreslený kódem, bez textu a značek, R10).
- **Pořadí jezdců** (věž u levého okraje): pozice, barva kroužku, jméno, odstup na poslední společné kontrole. Na výšku první tři a hráč se sousedy (nejvýš 5 řádků), na šířku všech 8. Vlastní řádek zvýrazněný, jezdci počítače se štítkem.
- **Pilulka závodu:** velká pozice „3/8“, kolo „2/3“, čas. Na kontrole mezičas proti vedoucímu, nebo proti vlastnímu rekordu, když hráč vede. Nejrychlejší kolo závodu se ohlásí toastem.
- **Šipky na okraji obrazovky** k nejbližšímu soupeři před hráčem a za ním (jako šipky k lidem ve Spolu).
- **Zvuk:** pípnutí světel a vyšší tón startu, syntéza podle `specs/audio.md` (vyšší verze), bez nahrávek. Rádio hraje dál.
- **Výsledky:** krátká scéna pódia (první tři auta na stupních u cíle, kamera objede, konfety v barvách `color.race`), pak tabulka. Vše kreslí kód, žádná nová grafika ze SPARKu.
- **Mapa v telefonu:** obrysy tří tratí a jejich starty. Klepnutí na trať = navigace na start.
- **Aplikace Závody** v telefonu: tři tratě města (délka, kola, osobní rekord, pohár, rekord dne a trati), tlačítko `raceAnnounce`, nebo závod, který ve městě právě je (přihláška nebo `raceBusy`), licence.
- **Ovladač:** vše projde podle plánu 08 a 09 (fokus v kartě výzvy, výsledcích a aplikaci Závody). HUD závodu se musí vejít na výšku i na šířku na velikostech z plánu 09 (G1), s bezpečnými okraji.

## 8. Hodnocení, odměny a trofeje

**Body závodu** podle pořadí v poli osmi: `race.points` = 10, 8, 6, 5, 4, 3, 2, 1. Nedojel = 0.

**Licence** (místní, v uložené hře): body se sčítají a neubývají. Třídy `race.license`: D od 0, C od 40, B od 120, A od 300, S od 700 bodů. Třída určuje úroveň počítače (D = 1 … S = 5), takže s licencí roste obtížnost. Nová třída = karta `raceLicenseUp`.

**Hvězdy pro smyčku** (kompatibilita s minihrami): 1. místo 3★, 2.–3. místo 2★, dojetí 1★.

**Hotovost** přes `specs/economy.md` (vyšší verze, nové vektory): `op: race` = `economy.race_base` × `economy.race_place_pct[pořadí]`, proti samotnému počítači × `economy.race_solo_pct`. Denní strop `economy.race_day_cap` (R11: žádné sázky, žádné vklady). První výhra dne má bonus `economy.race_first_win`.

**Rekordy:** osobní nejlepší čas závodu a kola na každé trati. Se Spolu navíc rekord dne a rekord trati se jménem, stejný vzor jako rekord spotu (`records`, `Board`). Překonání ohlásí `raceRecordDay` / `raceRecordAll`.

**Trofeje** (Polička v garáži a stránka Pasu `raceCupsTitle`; **OVĚŘ**, že Polička ze `specs/shops.md` unese předměty, které nejsou z obchodu, jinak jen stránka Pasu; pravidla Pasu `specs/passport.md` se nemění):

| Trofej | Za co |
|---|---|
| Pohár trati: bronz, stříbro, zlato | nejlepší umístění na trati (3., 2., 1. místo); 66 tratí |
| Mistr města | zlato na všech třech tratích města |
| Grand Tour | dojetý závod v každém městě, které hráč má |
| Nejrychlejší kolo | počítadlo závodů s nejrychlejším kolem |
| Držitel rekordu | počítadlo dnů, kdy hráč držel rekord dne (jen Spolu) |

Poháry kreslí kód (silueta a barvy `color.race.gold|silver|bronze`), jméno trati z `i18n`.

**Stránka Pasu Závody:** starty, výhry, pódia, licence, poháry po městech.

## 9. Vypisování

- **Tlačítkem** `raceAnnounce` (Z13, cesty v kap. 3). Pevný rozpis se teď nedělá; přijde nejdřív po testech na pokyn Ol1na (kap. 14).
- **Jeden závod najednou** (Z14): ve městě (místnosti Spolu) je nejvýš jeden závod ve fázi `open` až `done`. Bez sítě a v místnosti, kde je hráč sám, je to jeho vlastní závod.
- **Pole:** nejvýš 8 lidí podle pořadí přihlášek, zbytek do 8 doplní počítač. Devátý člověk dostane `raceFull` („Závod je plný“). Rozjížďky nejsou.
- **Ukazatel:** když je ve městě závod otevřený pro přihlášky, HUD ukáže pilulku `racePill` (trať, „start za 1:12“); klepnutí = přihláška. Aplikace Závody ukazuje stav závodu vždy.
- **Vypnutí nabídek:** Nastavení → `raceSettingOffers` (výchozí zapnuto). Vypnuté = žádné karty ani pilulka od cizích závodů; vlastní tlačítko a pozvánky od lidí fungují dál.
- Ladění: `?race=<id>` (jen s `?debug`) vypíše závod na trati a přeskočí přesun na nájezd.

## 10. Spolu: protokol 6 (`specs/coop.md` v8)

Nové zprávy jsou nepovinné, `coop.protocol_min` zůstává 2. Starší klient závody nevidí a pro závodníky je obyčejný kolemjedoucí. Návrh zpráv (přesný tvar určí specifikace):

| Zpráva | Směr | Obsah |
|---|---|---|
| `RaceNew{track}` | K → S | vypsání (tlačítko, pozvánka, odveta). Server založí závod s `T0 = teď + offer_s + gather_s`, je-li hráč v místnosti sám, `T0 = teď + gather_s`. Když ve městě závod už je, odmítne `RACE_REFUSE_BUSY` a pošle jeho `RaceOpen`. |
| `RaceOpen{race, track, start_ms, from}` | S → K | všem v místnosti, i tomu, kdo do ní přijde během přihlášek |
| `RaceJoin{race, track, fp, tier}` | K → S | přihláška; `fp` = otisk trati z balíčku, `tier` = třída licence |
| `RaceField{race, racers, ai, level, seed, laps, start_ms}` | S → K | pole v `T0 − gather_s` |
| `RaceReady` | K → S | auto stojí v zóně roštu; pořadí příchodu = pořadí na roštu |
| `RaceGrid{order}` | S → K | místa na roštu v `T0 − lights` |
| `RaceCp{lap, cp, ms}` | K → S | projetá kontrola |
| `RaceState{entries}` | S → K | postup všech v závodě, nejvýš `race.state_hz`× za sekundu |
| `RaceDone{ms, best_lap_ms}` / `RaceLeave` | K → S | cíl / vzdání |
| `RaceEnd{order}` | S → K | výsledné pořadí lidí; jezdce počítače si klient zařadí sám z `aiPos` |

Server:
- **Jeden závod na místnost** (Z14): fáze podle kap. 6. Místo se uvolní po `RaceEnd`, když všichni lidé ze závodu odejdou, nebo nejpozději `race.time_cap_s + race.finish_window_s` po `T0`.
- **Plno:** devátá přihláška dostane `RACE_REFUSE_FULL`. Stejné odmítnutí dostane přihláška, kterou by se potkali blokovaní (plán 07), aby blokování nebylo vidět.
- **Otisk trati:** kdo má jiný `fp` než první přihlášený, dostane odmítnutí `RACE_REFUSE_PACK` (jiná verze balíčku) a klient ukáže `raceUpdateCity`.
- **Meze:** kontroly popořadě; čas klienta se od času serveru (příchod zprávy minus `start_ms`) smí lišit nejvýš o `race.clock_tol_ms`; čas kola nesmí být kratší než délka trati / `coop.max_speed_mps`. Mimo meze = nedojel.
- **Polohy:** lidé v jednom závodě si posílají polohy plnou četností bez ohledu na `aoi_m` a `aoi_full`. **OVĚŘ** rozpočet dat (8 MB za hodinu) s `coopbots` v režimu závodu: 8 lidí, 5 minut.
- Závod žije jen v paměti (restart serveru ho ukončí, klient dojede proti počítači a výsledek je místní). Do SQLite jdou jen rekordy tratí (rozšíření `records`).
- Žádné pole `string` (Z10).
- `coopvectors` nahraje P0 operace závodu; W a F je přehrají.
- Nasazení serveru před klienty podle `docs/coop.md`.

## 11. Vypínač provozu (fáze R0)

- Nastavení v telefonu → oddíl Hra: `settingTraffic` („Provoz ve městě“), výchozí zapnuto. W `localStorage` `metropole:trafficOn` (≠ `0`), F soubor nastavení jako ostatní vypínače.
- **Vypnuto** (K6, rozhodnutí Ol1na) vypne tři věci. Platí hned, bez přenačtení města:
  - **Auta provozu:** cílový počet 0 (`specs/traffic.md` vyšší verze: uživatelský násobek hustoty 0), auta v dohledu dojedou a zmizí mimo záběr, nová nevznikají.
  - **Tramvaje** (`specs/trams.md` vyšší verze): nové nevyjedou, jedoucí zmizí mimo záběr. Koleje a zastávky zůstanou jako kulisa. **OVĚŘ**, jak dnes funguje `trams.enabled`; dnes se možná čte jen při načtení města.
  - **Policie** (`specs/police.md` a `specs/roadblock.md` vyšší verze): hlídky nevznikají, přestupky hledanost nezvedají. Rozjetá honička skončí jako útěk bez pokuty a zátaras zmizí.
- **Zůstává:** zaparkovaná auta, chodci, semafory jako kulisa a cizí lidé ze Spolu.
- **OVĚŘ a popiš ve specifikaci** každou funkci, která provoz, tramvaje nebo policii čte: přestupky policie (`traffic.onHit`, červená), spropitné v Taxi, tresty ve Sprintu, Drift (`specs/minigames/drift.md`), tank (`specs/ram.md`), demo a měření (`?bench`, `?demo` vypínač ignorují), profil kvality (`quality.*.traffic` se násobí s vypínačem), ladicí `?perf_off=traffic` (zůstává).
- Vypnutý provoz nemění odměny ani rekordy (provoz dnes nic neplatí; **OVĚŘ**). Bez policie nejsou pokuty; to je v pořádku, hra o hledanost se s vypnutou policií nehraje.
- Při závodě je provoz vypnutý vždy (Z5) a po závodě se vrátí podle vypínače.
- Akceptace: test v obou klientech (vypnuto → po `despawn` čase 0 aut provozu, 0 tramvají, 0 hlídek a hledanost 0; zapnuto → cílový počet aut podle hustoty, tramvaje a hlídky jako dřív), snímek Nastavení.

## 12. Čísla (výchozí, k doladění)

```yaml
race:
  field: 8                     # cars on the grid, people + computer; also the most people in a race
  offer_s: 60                  # entries open T0 − 90 s … T0 − 30 s; skipped when alone or offline
  gather_s: 30                 # time to reach the grid once entries close
  lights_s: 5
  lights_step_ms: 1000
  stage_far_m: 500.0           # farther by road than this: cut to the staging point
  stage_m: 250.0               # staging point this far before the start line
  target_m: 7000.0             # laps = clamp(round(target_m / length), 1, laps_max)
  laps_max: 5
  len_m: {short: [2000, 3500], eight: [3500, 6000], grand: [7000, 12000]}
  via_search_m: 150.0
  cp_every_m: 150.0            # most distance between checkpoints
  cp_turn_rad: 0.5             # a node where the track turns more than this gets a checkpoint
  cp_radius_m: 15.0
  off_track_m: 25.0            # farther from the track line than this = off track
  off_track_s: 3.0             # off track this long = cut back to the last checkpoint
  grid_len_m: 45.0
  grid_row_m: 8.0
  grid_width_m: 6.0
  grid_turn_rad: 0.15
  grid_stop_mps: 2.0
  turn_max_rad: 2.4
  finish_window_s: 45
  time_cap_s: 600
  wrong_way_s: 2.0
  away_s: 20
  clock_tol_ms: 2000
  state_hz: 2
  line_width_m: 2.0
  chevron_m: 20.0
  line_ahead_m: 600.0
  line_far_alpha: 0.25
  points: [10, 8, 6, 5, 4, 3, 2, 1]
  derby:                        # collisions on (chapter 6a)
    hp: 1000
    dv_min: 30                  # dm/s; softer touches do no damage
    dmg_per_dms: 4
    side_pm: 1300
    wall_pm: 700
    slow_from: 500
    slow_pm: 700                # top speed at hp, per mille
    extrap_ms: 250
    stale_ms: 400
    grace_s: 3
    dmg_rate_s: 1
    ai_hits_max: 40
    clean_max: 100
  license: [0, 40, 120, 300, 700]        # D, C, B, A, S
  ai:
    sample_m: 5.0
    lane_m: 2.5
    top_dms: [260, 300, 340, 380, 420]   # dm/s by level 1–5
    lat_dms2: [50, 60, 70, 85, 100]
    acc_dms2: [30, 35, 40, 50, 60]
    brake_dms2: [60, 70, 80, 95, 110]
    pace_spread_pm: 60
    react_ms: [150, 600]
    slips: 2
economy:
  race_base: 300
  race_place_pct: [100, 70, 50, 35, 25, 20, 15, 10]
  race_solo_pct: 50
  race_first_win: 200
  race_takedown: 100
  race_day_cap: 3000
```

Úrovně počítače dolaď v R6 tak, aby hráč se sériovým autem na úrovni 1 vyhrával a na úrovni 3 bojoval o pódium (`speed_mps.top_default` je 40 m/s).

## 13. Fáze

| Fáze | Obsah | Akceptace |
|---|---|---|
| **R0 – Vypínač provozu** | Kap. 11: `specs/traffic.md`, `specs/trams.md`, `specs/police.md` a `specs/roadblock.md` vyšší verze, oba klienti, Nastavení, texty. | Testy z kap. 11 ve W i F, snímek. |
| **R1 – Tratě** | Schéma `races.yaml`, stavba a validace v `citypack` (kap. 4.3, 4.4), `races.pb`, náhled trati, `specs/citypack.md` vyšší verze. Tratě **New Yorku a Prahy** (bezplatná města). | `citypack validate` projde, autopilot objede všech 6 tratí bez vyproštění, 6 náhledů pro Ol1na. |
| **R2 – Závod sám** (W vede, F hned po něm) | `specs/race.md` a `vectors/race.json` (kap. 5, 6, 9), tlačítko `raceAnnounce` bez sítě (sám proti počítači), mimo trať a návrat, rošt, semafor, čára trati, věž pořadí, kola, výsledky, licence, odměna (`specs/economy.md`), uložení (`specs/save.md` vyšší verze s migrací), aplikace Závody, mapa. Bez sítě. | Vektory v obou klientech, scénáře `scenarios/race/`, testy HUD na výšku i na šířku, celý závod na obou tratích projde v prohlížeči i ve widget testu, video pro Ol1na. |
| **R3 – Tratě zbylých 20 měst** | Kap. 4.5: definice, stavba, validace, náhledy, nové balíčky a `metro bundles publish`. Jde souběžně po městech; balíček stav z aktuálního main (výšky GHSL a spoty musí zůstat). | 60 tratí projde validací a autopilotem, 60 náhledů, `metro bundles check` čistý. |
| **R4 – Závody Spolu** | Kap. 10: `coop.proto` protokol 6, server, vypsání tlačítkem pro celé město, jeden závod najednou, přihláška, plno, nájezd, sběr 30 s, pořadí lidí, rekordy tratí. | `coopvectors`, testy serveru (druhé vypsání ve městě dostane `RACE_REFUSE_BUSY`, devátý člověk `RACE_REFUSE_FULL`), `coopbots` závod 8 lidí v rozpočtu dat, dva prohlížeče dojedou stejný závod se stejným pořadím, nasazený server. |
| **R5 – Výzvy a trofeje** | Pozvánka `INVITE_RACE` s tratí, odveta, poháry, stránka Pasu, Polička, vypínač nabídek, pódium, fotka z pódia (K9). | Testy pozvánky a pohárů, snímky. |
| **R7 – Srážky (derby)** | Kap. 6a: op `damage` a nárazy v `aiPos` (`specs/race.md` vyšší verze, vektory), fyzika srážek v obou klientech, nejdřív sám proti počítači, pak Spolu (`RaceDmg`, `RaceHit`), HUD poškození, sestřely, trofeje. | Vektory, scénáře `derby_*`, dva prohlížeče se srazí a oba vidí náraz, video pro Ol1na. |
| **R6 – Ladění** | Úrovně počítače, odměny, čitelnost čáry v každém stylu města a pohledu kamery, výkon (rozpočet snímku s 8 duchy a čárou), ovladač. | Měření ve `plans/M28_ZAVODY.md`, seznam pro dogfooding Ol1na. |

Pořadí: R0 hned a samostatně. R1 → R2. R3 může běžet vedle R4. Pak R5 a R7 (R7 sám proti počítači smí hned po R2). R6 nakonec, ladí i srážky. Build na TestFlight a vydání až na pokyn Ol1na. Větve podle `metro.yaml`, párové PR hned po sobě. Postup: milník `M28` a položky `M28-R0 … R7` v `plans/progress.yaml`, návody ve `plans/verify.yaml`, pod-plán `plans/M28_ZAVODY.md`, nová id parity od prvního volného (`parity.yaml`).

## 14. Mimo tento plán

- **Pevný rozpis závodů** (návrh z první verze plánu, PR #789: `:15`, `:30`, `:45`, trať z op `slot` přes `Prng`). Až po testech na pokyn Ol1na.
- Víc závodů najednou ve městě a rozjížďky.
- Srážky mimo závod se srážkami (cizí auta zůstávají duchové, C5).
- Jezdci počítače s plnou fyzikou (zůstávají na kolejích, Z3).
- Žebříček světa, sezóny, ligy, sázky a vklady (R11).
- Vlastní tratě od hráčů, editor tratí.
- Diváci, komentář, záznam závodu k přehrání.
- Vyrovnaná auta a třídy aut (K5).
- Počasí a denní doba na přání: jede se v tom, co zrovna je.
- Nová grafika ze SPARKu: vše v tomto plánu kreslí kód.

## 15. Odpovědi Ol1na a otevřené otázky

Rozhodnuto Ol1nem 2026-12-18:

| # | Otázka | Rozhodnutí |
|---|---|---|
| K1 | Soupeři | lidé a počítač doplní do 8 (Z1) |
| K3 | Jak často se vypisuje | tlačítkem, pro testy; nejvýš jeden závod najednou (Z13, Z14) |
| K4 | Kdo je od startu daleko | střih na nájezd 250 m před startem; 30 s je čas na rošt |
| K5 | Auta | vlastní auto i s tuningem (Z8) |
| K6 | Co vypínač provozu vypne | auta provozu, tramvaje i policii; zaparkovaná auta a chodci zůstanou (kap. 11) |
| K8 | Zkracování | nesmí se, jede se jen po trati (Z15) |
| K2 | Srážky mezi závodníky | volitelné: volba závodu, derby s poškozením a sestřely; výchozí vypnuto (Z2, kap. 6a) |

Otevřené (platí default, dokud Ol1n nerozhodne):

| # | Otázka | Default |
|---|---|---|
| K7 | Provoz při závodě | vždy vypnutý (Z5) |
| K9 | Fotka z pódia do Pasu (jako pohlednice srazu) | ano, v R5 |
| K10 | Tratě | náměty z kap. 4.5; hotové náhledy schvaluje Ol1n po R1 a R3 |
| K11 | Týdenní pohár města s tabulkou | ne (Z9) |
| K13 | Výchozí stav přepínače srážek | vypnuto |
| K12 | „Jeden závod najednou“ platí pro jedno město, ne pro celý server | ano, pro město (místnost Spolu) |
