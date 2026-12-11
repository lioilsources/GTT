# Mluvené slovo rádia (specs/radiotalk.md)

`jokes.<city>.yaml` – jeden soubor na město (v2): lidové anonymní vtipy převyprávěné vlastními
slovy (bez urážek skupin, politiky, náboženství, fotbalových klubů, sprostot a značek) a úvodní
věty moderátora. Jsou to obsah jako dialogy NPC, ne texty UI, proto nejsou v `i18n/`. Komentář
`# cs:` u každé položky je český překlad pro revizi.

Řeč se namlouvá offline (`tools/radio/voice.py`, SPARK) do `assets/radio/<city>/<id>.mp3`
(klipy z v1 v `assets/radio/<lang>/`, v YAML `dir`) a `assets/radio/talk.json`; `voiced: false`
= město zatím bez nahrávek. Za běhu se nic nesyntetizuje (R9).
