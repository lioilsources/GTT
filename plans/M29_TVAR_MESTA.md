# M29 – Tvář města (pod-plán)

Plán: `Prompts/11-METROPOLE_CITYLOOK_PLAN.md` (T1–T15, odpovědi Ol1na v kap. 13). Spec:
`specs/citylook.md`. Postup v každé fázi: `shared/…` → `web/…` a `flutter/…` → parita.

| Fáze | Obsah | Stav |
|---|---|---|
| K0 | specifikace, technika fasád na Havaně, vzorek obrázků | hotovo, vzorek schválený 24. 12. |
| K1 | ovzduší a světlo, 22 měst (F-238) | hotovo (W i F), čeká na Ol1nův pohled na telefonu; tabule `web/scripts/lookBoard.ts` |
| K2, K3 | střechy a fasády (F-241, F-243), pilot Sydney, Bombaj, Jakarta, Miami, Havana | hotovo, čeká na style check |
| K4, K5 | noc a podnebí, 22 měst (F-239, F-240) | hotovo (W i F), čeká na Ol1nův pohled |
| K6 | zeleň po městech (F-242) hotová; ptáci, plátky, pára, sprška a třpyt zbývají | rozpracováno |
| K7 | střechy a fasády zbylých 17 měst | hotovo, čeká na Ol1nův pohled na telefonu |
| K8, K9 | detaily ulice, akceptace | |

## Odchylky od plánu
- K1: **nádech** (kap. 4.4) se kreslí jako rovnoměrné přimíchání barvy oparu ve stejném průchodu
  jako závoj, ne jako násobení. Násobení světlou barvou při síle do 0,10 mění obraz nejvýš o 2–3 %,
  nebylo by vidět.
- K1: `look.haze_max` se nezavádí. Blízký svět končí dřív, než opar dosáhne 0,85, a strop jen na něm
  by udělal šev proti vzdálenému prstenci.
- K1: barvu slunce neberou modely památek (materiály mají vlastní barvy).

- K5: podnebí je ve `specs/citylook.md`, ne ve `specs/weather.md` v2: vyšší verze modulu P0 by chtěla nové
  vektory, i když se pravidla nemění. Kaluže u lijavce chybí, vozovka jen víc ztmavne.

## Vzorek K0 (Havana, 24. 12.)
- Generuje se na **L40S** (rozhodnutí Ol1na), okno přes `qctl`; Qwen-Image fp8, 24 kroků, 22 s na obrázek.
- Fasáda `arcade`: režim `tint: wall` funguje, dělení podle sytosti dá čisté masky a jeden obrázek slouží
  všem barvám zdí. Krémové šambrány drží práh sytosti 0,055–0,105, tmavé otvory práh jasu 0,3.
- Model nedrží počet pater ani dělení na okraj: dlaždice se řeže po zpracování podle periody polí
  (autokorelace) a na linii římsy. `body` proto stačí 4 pole × 1 patro.
- Střecha shora: zadání s „flat roof terrace“ kreslí perspektivu; nové zadání popisuje dlažbu, ne střechu.

## Atlas města (K2, K3)
- Místo vrstev `base` / `accent` a pole textur se vše předem složí a obarví do **jednoho vysokého obrázku**
  (512 px na šířku): vodorovně se opakuje, pruhy leží nad sebou. Žádný další tah ani průchod; 3D shader F
  jen nově respektuje průhlednost (vybavení střech).
- Nový archetyp: zadání v `tools/art/make_facades.py`, obrázky z L40S, výběr a řezy v `content/looks.yaml`, pak
  `tools/art/facade_atlas.py <město>`, `metro bundles publish`.
- Každý obrázek prohlédnout: z 108 fasádních obrázků vypadly kusy s vlaječkami, nápisy (i hex kódy barev
  z promptu) a koruny v perspektivě. Do dalších promptů barvy slovy, ne hex kódy, a koruny jako „flat strip“.
- CPU snímku aplikace na Macu (Havana, shora): 0,93 ms s fasádami i střechami, 0,74 ms bez; telefon neměřen.
