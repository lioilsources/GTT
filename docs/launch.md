# Vystřelení (milník L) – co zbývá

Zadání: `Prompts/05-METROPOLE_LAUNCH_PLAN.md`, pod-plán `plans/L_LAUNCH.md`. Cíl: post se dvěma
odkazy, „Forkni to“ = <https://github.com/lioilsources/GTT> a „Zahraj si“ =
<https://lioilsources.github.io/GTT/>, otevřený z telefonu.

## Zbývá jen Ol1novi (v tomto pořadí)

1. **Tři pražské trasy na telefonu.** Projeď je podle [prague-hills.md](prague-hills.md)
   (ztráta rychlosti do kopce, skok, stínování, HUD sklon a výška):
   - [ ] Hradčany: <https://lioilsources.github.io/GTT/?city=prague&route=hradcany>
   - [ ] Petřín: <https://lioilsources.github.io/GTT/?city=prague&route=petrin>
   - [ ] Letná: <https://lioilsources.github.io/GTT/?city=prague&route=letna>
2. **M5-A5:** potvrď kopce Prahy (položka v `plans/progress.yaml`, stav „čeká na Ol1na“). Po potvrzení
   ji označ `ověřeno`.
3. **Licence (L1):** kód a herní data MIT, `assets/` a `content/npc/` CC BY-NC 4.0, balíčky měst
   ODbL, držitel „Ol1n“. Text je v [LICENSE](../LICENSE) a [NOTICE](../NOTICE). Potvrď, nebo řekni,
   co změnit.
4. **Schválení demo záběru:** podívej se na `run/media/demo_roadster.webm` (na výšku 1080 × 1920,
   24 s) a na náhled odkazu [web/public/og.png](../web/public/og.png). Živě:
   <https://lioilsources.github.io/GTT/?demo=roadster>. Nové nahrání: `cd web && npm run build && npm run demo`
   (`specs/bench.md` v3 „Demo záběr“).
5. **Post** se dvěma odkazy výše. Náhled odkazu (`og:` a `twitter:` v `web/index.html`) ukazuje
   `og.png`; zkontroluj ho třeba vložením odkazu do zprávy sobě.

## Hotovo automaticky

| Co | Kde | Ověření |
|---|---|---|
| README podle skutečnosti, blok stavu | `README.md` mezi `<!-- metro:status -->` | `metro progress` přegeneruje blok na `main` po každém merge (`.github/workflows/progress.yml`), pak `metro progress --check` |
| Licence a zdroje dat | `LICENSE`, `NOTICE`, pole `license` ve `web/package.json` a `pubspec.yaml` | audit R10: `i18n/`, `content/`, názvy assetů a `docs/release.md` bez reálných značek |
| Kouřový test mobilního webu | `web/scripts/smoke.ts`, job `smoke` ve `.github/workflows/web.yml` | Pixel 8a a iPhone 12 mini: načtení, jízda dotykem, feed nahoru a dolů, NYC → Praha → Tokio, konzole bez chyb |
| Náhled odkazu | `web/index.html`, texty `ogTitle` a `ogDescription` v `i18n/` | `curl -s https://lioilsources.github.io/GTT/ \| grep og:` |
| Demo záběr | `?demo=roadster`, `web/scripts/demo.ts`, `web/test/demo.test.ts` | dvě nahrání dají stejnou polohu auta v 10. sekundě |
| Nasazení | job `deploy` ve `.github/workflows/web.yml` | GitHub Pages po každém merge do `main` |

## Po vystřelení

F-070–F-073 ve F, pak F-065–F-068 ve F, DMR 5G pro Prahu (M5-S4), M4 Tokio (plán 05, „Po vystřelení“).
