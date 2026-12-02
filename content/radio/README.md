# Mluvené slovo rádia (specs/radiotalk.md)

`jokes.<lang>.yaml` – lidové anonymní vtipy převyprávěné vlastními slovy (bez urážek skupin,
politiky a sprostot) a úvodní věty moderátora. Jsou to obsah jako dialogy NPC, ne texty UI, proto
nejsou v `i18n/`. Komentář `# cs:` u každé položky je český překlad pro revizi.

Řeč se namlouvá offline (`tools/radio/voice.py`, SPARK) do `assets/radio/<lang>/<id>.mp3`
a `assets/radio/talk.json`; za běhu se nic nesyntetizuje (R9).
