# ROADMAP — GTT

Mobilní hra na výšku: volné ježdění po skutečných metropolích + minihry; klienti Flutter (F) a TypeScript/Babylon.js (W) nad sdílenou vrstvou, server Spolu v Go.

Rozdíl mezi plánem a skutečným stavem k **31. 12. 2026**, ověřeno proti hlavní větvi repa. Co z repa ověřit nejde, je označené „neověřeno“.

## Stav

- Stav: aktivní
- Poslední commit 2026-12-31
- Sdílené balíčky: telemetrie; chybí Ol1n Pass, žádost o hodnocení

## Zbývá

- [ ] Ověření Olinem na telefonech: 235 položek „čeká na Ol1na“ (60 fps Pixel 8a / iPhone 12 mini, M0–M3 dogfooding, brána G1 a R3 — rozhodnutí Flutter vs. záložní žebřík) (`plans/PROGRESS.md`).
- [ ] M29 Tvář města (K0–K9: ovzduší, střechy, fasády, noc, podnebí, zeleň po městech, 22 měst) — rozpracováno K6/K7, 8 položek todo (`Prompts/11-METROPOLE_CITYLOOK_PLAN.md`, `progress.yaml`).
- [ ] M30 Tepny města (okruhy a dálnice, Praha a Tokio): hotové V0–V4, V7 a V8 (okruhy a dálnice ve 21 městech, Sydney čeká na opravu tunelu), zbývá V5 závody a V6 srazy (`plans/M30_TEPNY.md`, `Prompts/12-METROPOLE_ARTERIES_PLAN.md`).
- [ ] Města M13–M27 (Havana … Bangkok): u většiny je hotová 1 z 12 položek (zbytek čeká na Ol1na nebo todo, 11–16 bodů); wip: grafika, vozidla, skity, rádio Teherán/Jakarta/Buenos Aires, Miami a Káhira v klientech (`plans/M*.md`).
- [ ] Spolu (coop): nasazení serveru za Cloudflare tunel (poddoména rozhodne Ol1n), nesloučený PR se zásadami soukromí, `VITE_COOP_SERVER`, brána K1 na dvou telefonech (`docs/coop.md`, `plans/verify.yaml` M8-S1).
- [ ] M11-S7 rádio Hongkong: namluvené vtipy na SPARKu (wip, `progress.yaml`).
- [ ] Závodní/gamepad/landmarks3D plány 06–10 a M28 Závody: M28 hotovo 24/26 bodů; zbývají 2 položky na Ol1novi (`PROGRESS.md`).

## Údržba

Po milníku odškrtni hotové, doplň nové a oprav datum. Podrobnosti patří do plánů, tady je jen výtah.
