# Diagnostika chyb v release buildu

**version: 1** · P2 (ladicí nástroj, klient F) · iOS „jízda stojí po 1 s“ 2026-12-05

## Účel

Release build z TestFlightu nemá konzoli. Když hra spadne do výjimky, Ol1n musí chybu i se
stack trace jednoduše zkopírovat z appky, bez Xcode a bez kabelu. Nic se nikam neposílá.

## Co se zachytává

| Zdroj | Kde |
|---|---|
| `flutter` | `FlutterError.onError` (build, layout, paint, callbacky frameworku) |
| `platform` | `PlatformDispatcher.instance.onError` (nezachycené asynchronní chyby) |
| `update` | výjimka z kroku herní smyčky (`update`) |
| `render` | výjimka z kreslení herní smyčky (`render`) |

Původní handlery běží dál (výpis do logu zařízení).

## Herní smyčka

- Výjimka z `update` ani `render` nesmí uniknout ze smyčky. Ticker Flutteru po výjimce
  v callbacku už další snímek nenaplánuje a jízda by stála natrvalo, i když zbytek appky
  (HUD, telefon, rádio) žije dál. Smyčka chybu zapíše a pokračuje dalším snímkem.
- Po výjimce v `render` se plátno vrátí na počet uložení (`save`) z doby před kreslením.
- Dokud poslední snímek `update` nebo `render` skončil výjimkou, nad hrou je nenápadný banner
  (`loopErrorBanner`). Zmizí po prvním snímku bez chyby.

## Uložení

- Poslední chyba: zdroj, čas (ISO 8601), zpráva, stack trace. Soubor `last_error.txt`
  v adresáři app support, formát:

  ```
  [<zdroj>] <čas>
  <zpráva>

  <stack trace>
  ```

- Stejná chyba opakovaná každý snímek (stejný zdroj, zpráva a začátek stacku) se zapíše jednou.
- Po startu appky se načte chyba z minulého běhu, dokud nepřijde nová.

## Ladicí panel

Sekce „Poslední chyba“ (`lastError`): první řádek zprávy, zdroj a čas, prvních pár řádků
stacku; tlačítko Kopírovat (`lastErrorCopy`) dá do schránky celý text souboru, Smazat
(`lastErrorClear`) chybu zapomene i se souborem. Bez chyby text `lastErrorNone`.

Pod tím `pausedBy` se seznamem překryvů (`specs/pause.md`), které držely pauzu hry ve chvíli
otevření panelu (bez panelu samotného); prázdný seznam se nezobrazuje. Odhalí „jízda stojí“
kvůli překryvu, který se nezavřel.

## Hraniční případy

- Bez adresáře app support (testy) zůstane chyba jen v paměti.
- Klient W tuto specifikaci zatím nemá (konzole prohlížeče stačí).
