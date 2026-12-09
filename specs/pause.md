# Pauza hry pod překryvy

**version: 2** · P2 (kdy se hra zastaví, oba klienti) · dogfooding Ol1na 2026-11-22 · parita F-034 ·
v2: ovladač (`specs/gamepad.md`)

## Účel

Když hráč čte nebo kliká v čemkoli, co zakrývá silnici nebo čeká na klepnutí, auto ani svět se
nesmí hýbat dál „naslepo“. Hra se zastaví úplně a po zavření pokračuje přesně tam, kde byla.

## Co hru zastaví

Hra je pozastavená, dokud je otevřený aspoň jeden z těchto překryvů:

| Překryv | Odkud |
|---|---|
| telefon (všechny aplikace) | `specs/phone.md` v3 |
| garáž | `specs/cars.md` |
| Pas a obrazovka O mapách | `specs/passport.md` |
| pohlednice objevené památky | `specs/passport.md` (dokud se nezavře nebo nevyprší `passport.postcard_s`) |
| dialog s NPC | `specs/dialogue.md` |
| karta příjezdu na spot, minihra, výsledková obrazovka | `specs/loop.md` |
| Galerie miniher | `specs/minigames/README.md` |
| nabídka zvonící budky | `specs/booths.md` |
| karta linky metra / taxi | `specs/travel.md` |
| Foťák (rámování snímku) | `specs/photo.md` |
| karta obchodu a baru | `specs/shops.md` |
| ladicí panel | `docs/m0.md` |
| výsledek benchmarku | `specs/bench.md` |

Krátká upozornění, která nečekají na klepnutí (hotovost, pokuta, hledanost, navigační pokyn),
hru nezastaví.

## Co pauza znamená

- Pevný krok simulace se neprovádí: jízda (`specs/drive.md`), provoz a semafory
  (`specs/traffic.md`), tramvaje (`specs/trams.md`), chodci, policie a její časovače, taxi
  (čas směny), zaparkovaná auta, streaming chunků smí doběhnout.
- Hodiny hry (čas semaforů, časovače feedu, hledanosti) stojí; po zavření pokračují ze stejné
  hodnoty, nedohánějí uplynulý čas.
- Vstup řízení se zahazuje; po zavření překryvu začíná řízení z nulového vstupu (puštěný plyn,
  žádná brzda), aby auto neodjelo s „přilepeným“ prstem.
- Kreslení běží dál (svět stojí, překryv se animuje). Rádio se zastaví nebo ztiší podle
  `specs/radio.md` „Kdy hraje“ (aplikace Rádio v telefonu hraje dál).
- Telefon už jízdu jen nezpomaluje (`phone.time_scale` se nepoužívá), zastaví ji.

## Ovladač (v2)

- Registr překryvů dává modulu `gamepad` režim: otevřený překryv = `overlay`, minihra mimo auto =
  `minigame`, jinak `drive`. Vstup jízdy z ovladače je mimo `drive` nulový, shodně s pravidlem výše.
- **Pojistka:** tlačítko ovladače držené ve chvíli změny režimu se nepočítá, dokud ho hráč nepustí
  (`specs/gamepad.md` „Pravidla step“ 2), takže A, které zavřelo kartu, nezapne boost.
- **Odpojení ovladače za jízdy** (po `gamepad.disconnect_grace_s`): otevře se telefon (pauza, auto
  nesmí jet bez řidiče), F na telefonu se otočí na výšku, HUD je vidět.
- Při otevření překryvu se pohled páčkou srovná (`specs/camera.md` v4).

## Implementace

Čistá funkce `paused(overlays) → bool` nad množinou otevřených překryvů (každý klient má jeden
registr, do kterého se překryv při otevření přihlásí a při zavření odhlásí). Herní smyčka v kroku
`dt` použije `paused ? 0 : dt`.

## Testy

Oba klienti: otevření telefonu / garáže / pohlednice zastaví auto i provoz (poloha po N krocích
stejná), po zavření se pokračuje; krátká upozornění pauzu nespustí.
