# Licence assetů

Všechny assety v `assets/` jsou vlastní generování (bez cizích obrázků jako vstupu), pokud níže
není uvedeno jinak. Reprodukce: `tools/art/` (prompty, seedy, parametry workflow ComfyUI).

| Cesta | Model / nástroj | Licence modelu | Licence výstupu | Poznámka |
|---|---|---|---|---|
| `npc/*.png` | Qwen-Image (fp8), text encoder Qwen2.5-VL 7B, ComfyUI | Apache 2.0 | vlastní dílo projektu GTT | várka 1, 22. 11. 2026, seedy 101–106 (jeden na postavu) |
| `npc/*.png` (alfa) | BiRefNet-general přes ComfyUI-RMBG | MIT | vlastní dílo projektu GTT | odstranění pozadí, refine_foreground |
| `npc/{prague,tokyo,moscow}/*.png` | Qwen-Image (fp8), ComfyUI | Apache 2.0 | vlastní dílo projektu GTT | dávka gtt-npc-cities, 24. 11. 2026, seedy 1101–1106 (Praha), 1201–1206 (Tokio), 1301–1306 (Moskva), jeden na postavu a město (`tools/art/make_npc_cities.py`), 256 barev |
| `npc/{prague,tokyo,moscow}/*.png` (alfa) | BiRefNet-general přes ComfyUI-RMBG | MIT | vlastní dílo projektu GTT | odstranění pozadí, refine_foreground; `<id>.png` = kopie `_neutral` |
| `npc/istanbul/*.png` | Qwen-Image (fp8), ComfyUI + BiRefNet-general | Apache 2.0 / MIT | vlastní dílo projektu GTT | dávka istanbul-npc, 4. 12. 2026, seedy 1401–1406, jeden na postavu (`tools/art/make_npc_cities.py all istanbul`), alfa přes BiRefNet (`tools/art/run_rmbg.py`), 256 barev; `<id>.png` = kopie `_neutral` |
| `npc/rio/*.png` | Qwen-Image (fp8), ComfyUI + BiRefNet-general | Apache 2.0 / MIT | vlastní dílo projektu GTT | dávka rio-npc, 7. 12. 2026, seedy 1501–1506, jeden na postavu (`tools/art/make_npc_cities.py all rio`), oprava se stejnými seedy pro `maya_bust` (odhalené břicho) a `ray_happy` (cedule taxi s nápisem, `fix-rio`), alfa přes BiRefNet (`tools/art/run_rmbg.py`), 256 barev (`tools/art/post_rio.py`); `<id>.png` = kopie `_neutral` |
| `npc/hongkong/*.png` | Qwen-Image (fp8), ComfyUI + BiRefNet-general | Apache 2.0 / MIT | vlastní dílo projektu GTT | dávka hongkong-npc, 7. 12. 2026, seedy 1701–1706, jeden na postavu (`tools/art/make_npc_cities.py all hongkong`), alfa přes BiRefNet (`tools/art/run_rmbg.py`), 256 barev; `<id>.png` = kopie `_neutral` |
| `npc/havana/*.png` | Qwen-Image (fp8), ComfyUI + BiRefNet-general | Apache 2.0 / MIT | vlastní dílo projektu GTT | dávka cities8 (L40S), 11. 12. 2026, seedy 2161–2166, jeden na postavu (`tools/art/make_npc_cities.py all havana`, oprava `fix-cities8`), alfa přes BiRefNet (`tools/art/run_rmbg.py`), ploché přebarvení jmenovky na taxíku, 256 barev; `<id>.png` = kopie `_neutral` |
| `npc/paris/*.png` | Qwen-Image (fp8), ComfyUI + BiRefNet-general | Apache 2.0 / MIT | vlastní dílo projektu GTT | dávka cities8 (L40S), 11. 12. 2026, seedy 2261–2266, jeden na postavu (`tools/art/make_npc_cities.py all paris`), alfa přes BiRefNet, 256 barev; `<id>.png` = kopie `_neutral` |
| `npc/london/*.png` | Qwen-Image (fp8), ComfyUI + BiRefNet-general | Apache 2.0 / MIT | vlastní dílo projektu GTT | dávka cities8 (L40S), 11. 12. 2026, seedy 2361–2366, jeden na postavu (`tools/art/make_npc_cities.py all london`, oprava `fix-cities8` (cedule taxíku u Raye)), alfa přes BiRefNet, 256 barev; `<id>.png` = kopie `_neutral` |
| `npc/berlin/*.png` | Qwen-Image (fp8), ComfyUI + BiRefNet-general | Apache 2.0 / MIT | vlastní dílo projektu GTT | dávka cities8 (L40S), 11. 12. 2026, seedy 2461–2466, jeden na postavu (`tools/art/make_npc_cities.py all berlin`), alfa přes BiRefNet, 256 barev; `<id>.png` = kopie `_neutral` |
| `npc/rome/*.png` | Qwen-Image (fp8), ComfyUI + BiRefNet-general | Apache 2.0 / MIT | vlastní dílo projektu GTT | dávka cities8 (L40S), 11. 12. 2026, seedy 2561–2566, jeden na postavu (`tools/art/make_npc_cities.py all rome`, oprava `fix-cities8` (rámeček u Julese)), alfa přes BiRefNet, 256 barev; `<id>.png` = kopie `_neutral` |
| `npc/buenosaires/*.png` | Qwen-Image (fp8), ComfyUI + BiRefNet-general | Apache 2.0 / MIT | vlastní dílo projektu GTT | dávka cities8 (L40S), 11. 12. 2026, seedy 2861–2866 (`tools/art/make_npc_cities.py all buenosaires`, oprava `fix-cities8b`), alfa přes BiRefNet; bust Mayi oříznutý nad pasem (`_crop`), 256 barev; `<id>.png` = kopie `_neutral` |
| `npc/jakarta/*.png` | Qwen-Image (fp8), ComfyUI + BiRefNet-general | Apache 2.0 / MIT | vlastní dílo projektu GTT | dávka cities8 (L40S), 11. 12. 2026, seedy 2761–2766 (`tools/art/make_npc_cities.py all jakarta`), alfa přes BiRefNet, 256 barev; `<id>.png` = kopie `_neutral` |
| `npc/tehran/*.png` | Qwen-Image (fp8), ComfyUI + BiRefNet-general | Apache 2.0 / MIT | vlastní dílo projektu GTT | dávka cities8 (L40S), 11. 12. 2026, seedy 2661–2666 (`tools/art/make_npc_cities.py all tehran`), současné oblečení, ženy s volným šátkem, alfa přes BiRefNet, 256 barev; `<id>.png` = kopie `_neutral` |
| `npc/seoul/*.png` | Qwen-Image (fp8) + Qwen-Image-Lightning 8 kroků (LoRA), ComfyUI + BiRefNet-general | Apache 2.0 / MIT | vlastní dílo projektu GTT | dávka gtt-art7 (L40S), 1. 1. 2027, seedy 4161–4166 (`tools/art/make_npc_cities.py all seoul`), alfa přes BiRefNet, 256 barev; `<id>.png` = kopie `_neutral` |
| `npc/bangkok/*.png` | Qwen-Image (fp8) + Qwen-Image-Lightning 8 kroků (LoRA), ComfyUI + BiRefNet-general | Apache 2.0 / MIT | vlastní dílo projektu GTT | dávka gtt-art7 (L40S), 1. 1. 2027, seedy 4261–4266 (`tools/art/make_npc_cities.py all bangkok`), alfa přes BiRefNet, 256 barev; `<id>.png` = kopie `_neutral` |
| `npc/sydney/*.png` | Qwen-Image (fp8) + Qwen-Image-Lightning 8 kroků (LoRA), ComfyUI + BiRefNet-general | Apache 2.0 / MIT | vlastní dílo projektu GTT | dávka gtt-art7 (L40S), 1. 1. 2027, seedy 4361–4366, Rayův bust 4376 (`fix-m30`) (`tools/art/make_npc_cities.py all sydney`), alfa přes BiRefNet, 256 barev; `<id>.png` = kopie `_neutral` |
| `npc/mumbai/*.png` | Qwen-Image (fp8) + Qwen-Image-Lightning 8 kroků (LoRA), ComfyUI + BiRefNet-general | Apache 2.0 / MIT | vlastní dílo projektu GTT | dávka gtt-art7 (L40S), 1. 1. 2027, seedy 4461–4466 (`tools/art/make_npc_cities.py all mumbai`), alfa přes BiRefNet, 256 barev; `<id>.png` = kopie `_neutral` |
| `postcards/nyc/*.png` | Qwen-Image (fp8), ComfyUI | Apache 2.0 | vlastní dílo projektu GTT | várka 1, seed 201 (carnegie_hall 203, federal_hall a met_museum 202), styl A, ořez 1080×1350, 256 barev |
| `postcards/prague/*.png` | Qwen-Image (fp8), ComfyUI | Apache 2.0 | vlastní dílo projektu GTT | várka 1, seed 201, styl C, ořez 1080×1350, 256 barev |
| `postcards/nyc/{guggenheim,msg}.png` | Qwen-Image (fp8), ComfyUI | Apache 2.0 | vlastní dílo projektu GTT | oprava 2, seed 214 (guggenheim) a 211 (msg), styl A, `tools/art/make_fix2.py` |
| `postcards/prague/old_new_synagogue.png` | Qwen-Image (fp8), ComfyUI | Apache 2.0 | vlastní dílo projektu GTT | oprava 2, seed 214, styl C, nápis v okraji papíru přebarven (`tools/art/post_fix2.py`) |
| `postcards/nyc/amnh.png` | Qwen-Image (fp8), ComfyUI | Apache 2.0 | vlastní dílo projektu GTT | oprava 3, seed 221 (`tools/art/make_fix3.py`), styl A, štít bez nápisu, podpis v rohu přebarven (`tools/art/post_fix3.py`) |
| `cars/lidovka/*.png` | vlastní skript (`tools/art/cars_proc.py`, PIL) | – | vlastní dílo projektu GTT | dávka cars2, procedurální vektor kolmo shora (nahrazuje body.png z opravy 1, Qwen-Image), 57×148 |
| `cars/{m0_coupe,taxi_metro,hatch_pip,sedan_harbor,sedan_crown,van_courier,mini_pebble,pickup_hauler,muscle_brute,traffic_sedan,police_patrol}/*.png` | vlastní skript (`tools/art/cars_proc.py`, PIL) | – | vlastní dílo projektu GTT | dávka cars1, procedurální vektor kolmo shora, bez modelu; siluety podle `specs/cars.md`, fiktivní tvary bez značek |
| `cars/<id>/*.png` (dávka 2: zbylých 33 aut z `docs/art-requests.md` kap. 3) | vlastní skript (`tools/art/cars_proc.py`, PIL) | – | vlastní dílo projektu GTT | dávka cars2, procedurální vektor kolmo shora, bez modelu; jezdci mikro a rikši stylizovaní dospělí bez rysů |
| `ui/*.png` (15 ikon HUD a telefonu) | vlastní skript (`tools/art/ui_icons.py`, PIL) | – | vlastní dílo projektu GTT | dávka ui1, procedurální plochý vektor, bílý glyf na alfě 256², tónovatelný, bez textu a značek |
| `garage/{decals,wheels}/*.png` (8 polepů, 6 kol) | vlastní skript (`tools/art/garage_cosmetics.py`, PIL) | – | vlastní dílo projektu GTT | dávka garage1, procedurální vektor; polepy bílý motiv na alfě 512×1024, kola 128² se světlým diskem, tónovatelné |
| `cars/{sedan_sokol,taxi_sokol,bus_iskra}/*.png` | vlastní skript (`tools/art/cars_proc.py`, PIL) | – | vlastní dílo projektu GTT | dávka moscow-cars, procedurální vektor kolmo shora, fiktivní siluety; trolejbus se sběrači uvnitř obrysu |
| `cars/{sedan_ceylan,taxi_ceylan,van_dolmus}/*.png` | vlastní skript (`tools/art/cars_proc.py`, PIL) | – | vlastní dílo projektu GTT | dávka istanbul-cars, procedurální vektor kolmo shora, fiktivní siluety; hranatý sedan 70. let, taxi s cedulí bez nápisu, dolmuš s posuvnými dveřmi na pravém boku |
| `cars/{taxi_hk_red,van_hk_minibus}/*.png` | vlastní skript (`tools/art/cars_proc.py`, PIL) | – | vlastní dílo projektu GTT | dávka hongkong-cars, procedurální vektor kolmo shora, fiktivní siluety; taxi se stříbrnou střechou a cedulí bez nápisu, minibus s krémovou střechou a dveřmi na levém boku |
| `cars/{mini_tatu,van_jangada,spec_mototaxi}/*.png` | vlastní skript (`tools/art/cars_proc.py`, PIL) | – | vlastní dílo projektu GTT | dávka rio-cars, procedurální vektor kolmo shora, fiktivní siluety bez znaků značek; zaoblený „brouk“ s mřížkou motoru vzadu, kombi lotação se světlou střechou a posuvnými dveřmi na pravém boku, moto-taxi s jezdcem a spolujezdcem v helmách |
| `cars/{coupe_salitre,spec_coco,taxi_almendra,micro_moineau,mini_canette,bus_marchmont,taxi_wexcombe,bus_mueggel,mini_fips,taxi_panke,hatch_briciola,micro_ronzio,taxi_tevere,kombi_chenar,sedan_alborz,taxi_alborz,spec_tokek,taxi_nusa,van_melati,sedan_ombu,taxi_ceibo,van_jacaranda}/*.png` | vlastní skript (`tools/art/cars_proc.py`, PIL) | – | vlastní dílo projektu GTT | dávka cities8-cars (Havana, Paříž, Londýn, Berlín, Řím, Teherán, Jakarta, Buenos Aires), procedurální vektor kolmo shora, fiktivní siluety bez znaků značek, cedulí, čísel a nápisů; ornament na autobusu Buenos Aires je vlastní kresba |
| `cars/{mini_momiji,taxi_kumo,van_kotori,micro_suzume}/*.png` | vlastní skript (`tools/art/cars_proc.py`, PIL) | – | vlastní dílo projektu GTT | dávka tokyo-cars, procedurální vektor kolmo shora, fiktivní siluety; vysoké kei auto, taxi se zrcátky na blatnících a cedulí bez nápisu, kei dodávka, skútr s rozvážkovým boxem a jezdcem |
| `ui/app_icon/*.png` (ikona aplikace, 5 barevných módů + popředí/pozadí Androidu) | vlastní skript (`tools/art/app_icon.py`, PIL; auto z `tools/art/cars_proc.py`) | – | vlastní dílo projektu GTT | dávka gtt-icon, procedurální, 1024² neprůhledné, fiktivní panorama, bez textu a značek |
| `peds/ped_<n>{,_mask}.png` (8 chodců) | vlastní skript (`tools/art/peds_proc.py`, PIL) | – | vlastní dílo projektu GTT | procedurální, shora 32 px/m, pás 3 snímků 24×24 (chůze A, B, uskočení), maska trička pro tónování |
| `shops/*.png` (6 štítů podniků) | vlastní skript (`tools/art/props_proc.py`, PIL) | – | vlastní dílo projektu GTT | procedurální, kruhové emblémy 256² v barvách `color.shops`, bez textu a značek |
| `props/{booth,booth_ring,metro_entrance,metro_line_*}.png` | vlastní skript (`tools/art/props_proc.py`, PIL) | – | vlastní dílo projektu GTT | procedurální shora 32 px/m; kolečka linek fiktivní (bez písmen a čísel, ne logo MTA) |
| `weather/{rain_drops,puddles,wet_sheen,fog}.png` | vlastní skript (`tools/art/weather_tex.py`, numpy) | – | vlastní dílo projektu GTT | procedurální, seedy 541–543; světlé na alfě (tónuje `color.weather`), dlaždice 512² bezešvé, mlha 1024² radiální |
| `minigames/*.png` (10 ploch a rub karty) | vlastní skript (`tools/art/minigame_skins.py`, PIL + numpy) | – | vlastní dílo projektu GTT | procedurální plochý vektor 1080×1920 shora, 256 barev, bez textu a značek |
| `minigames/loteria/*.png` (54 karet lotería) | Qwen-Image (fp8), ComfyUI | Apache 2.0 | vlastní dílo projektu GTT | dávka loteria, 18. 12. 2026, seed 2201 (`tools/art/make_loteria.py`), vlastní náměty a jména (ne kopie vydané sady), bez textu, čísel a rámečků; ořez okraje, 224×288, 128 barev (`tools/art/post_loteria.py`) |
| `photos/nyc/*.png` (20 fotomíst) | Qwen-Image (fp8), ComfyUI | Apache 2.0 | vlastní dílo projektu GTT | várka photos1 v2, seedy 611–613 (`tools/art/make_photos_nyc.py`, výběr v `tools/art/photos_nyc_pick.json`), styl A, automatické odstranění značek na taxících (`tools/art/post_photos_nyc.py`), ořez 1080×1350, 256 barev |
| `photos/{tokyo,moscow}/*.png` (10 + 8 fotomíst) | Qwen-Image (fp8), ComfyUI | Apache 2.0 | vlastní dílo projektu GTT | várka cities2: Tokio styl D (v3, seedy 627–629), Moskva styl E (seedy 631–633), `tools/art/make_cities2.py`, výběr a ploché přebarvení vlajek, lampionů se znaky a falešných popisků (`tools/art/post_cities2.py`, `tools/art/cities2_pick.json`), ořez 1080×1350, 256 barev |
| `souvenirs/souvenir_{nakamise,akihabara,tsukiji,arbat,varvarka,kuznetsky}.png` | Qwen-Image (fp8), ComfyUI + BiRefNet-general | Apache 2.0 / MIT | vlastní dílo projektu GTT | várka cities2, seedy 641–643, styl A, ořez 512², alfa |
| `souvenirs/*.png` | Qwen-Image (fp8), ComfyUI + BiRefNet-general | Apache 2.0 / MIT | vlastní dílo projektu GTT | suvenýry 1, seedy 601–604 (`tools/art/make_souv1.py`), výběr a ořez 512² (`tools/art/post_souv.py`) |

Nepoužívat pro herní assety: modely s nekomerční licencí (např. FLUX.1-dev, RMBG-2.0) a modely
s omezující licencí (Illustrious-XL).

## Textury měst

| Cesta | Model / nástroj | Licence modelu | Licence výstupu | Poznámka |
|---|---|---|---|---|
| `cities/{nyc,prague,tokyo,moscow,istanbul,rio,hongkong,paris,london,berlin,rome,tehran,buenosaires,mexicocity,bangkok,cairo,seoul}/facade/*.webp` | Qwen-Image (fp8), ComfyUI + `tools/art/facade_atlas.py` (řez, barvení, noc, vybavení střech kreslené kódem) | Apache 2.0 | vlastní dílo projektu GTT | dávky gtt-cities-batch a gtt-cities-fix (L40S), 24. 12. 2026, seedy 2511–2512, 2521–2522, 2531–2532, 2541–2542; prompty `tools/art/make_facades.py`, vybrané kusy a řezy `content/looks.yaml` |
| `cities/{havana,sydney,mumbai,jakarta,miami}/facade/*.webp` | Qwen-Image (fp8), ComfyUI + `tools/art/facade_atlas.py` (řez, barvení, noc, vybavení střech kreslené kódem) | Apache 2.0 | vlastní dílo projektu GTT | dávka gtt-roof-batch2 (L40S), 24. 12. 2026, seedy 2401–2403, 2411–2412, 2421–2422; prompty `tools/art/make_facades.py`, vybrané kusy a řezy `content/looks.yaml` |
| `cities/prague/{cobblestone,mosaic_sidewalk,roof_tiles}.png` | Qwen-Image (fp8), ComfyUI | Apache 2.0 | vlastní dílo projektu GTT | dávka tex1, seedy 403, 401, 402 (`tools/art/make_tex1.py`), 512², bezešvé (roll + prolnutí) |
| `cities/nyc/asphalt.png` | Qwen-Image (fp8), ComfyUI | Apache 2.0 | vlastní dílo projektu GTT | oprava 2, seed 413 (`tools/art/make_fix2.py`), 512², bezešvé (`tools/art/post_fix2.py`) |
| `cities/nyc/{sidewalk_concrete,roof_tar}.png` | vlastní skript (`tools/art/proc_tex.py`, numpy) | – | vlastní dílo projektu GTT | procedurální, bez modelu, seedy 511 a 512, 512² bezešvé |
| `cities/tokyo/{asphalt,sidewalk_tile,roof}.png` | vlastní skript (`tools/art/proc_tex_tokyo.py`, numpy) | – | vlastní dílo projektu GTT | procedurální, bez modelu, seedy 521–523, 512² bezešvé |
| `cities/moscow/{asphalt,sidewalk,roof}.png` | vlastní skript (`tools/art/proc_tex_moscow.py`, numpy) | – | vlastní dílo projektu GTT | procedurální, bez modelu, seedy 531–533, 512² bezešvé, styl E (ploché tóny, paleta `color.city.moscow`) |
| `cities/istanbul/{asphalt,sidewalk,roof}.png` | vlastní skript (`tools/art/proc_tex_istanbul.py`, numpy) | – | vlastní dílo projektu GTT | procedurální, bez modelu, seedy 941–943, 512² bezešvé, styl F (ploché výplně, paleta `color.city.istanbul`): asfalt, šestiúhelníková dlažba, terakotové prejzy |
| `cities/rio/{asphalt,sidewalk,roof}.png` | vlastní skript (`tools/art/proc_tex_rio.py`, numpy) | – | vlastní dílo projektu GTT | procedurální, bez modelu, seedy 1051–1053, 512² bezešvé, styl G (tropický plakát, ploché výplně): teplý asfalt, mozaika z bílého vápence s vlastním vlnitým vzorem (ne kopie skutečné promenády), oranžové koloniální prejzy; `surface/` z nich `tools/art/surface_detail.py` |
| `cities/hongkong/{asphalt,sidewalk,roof}.png` | vlastní skript (`tools/art/proc_tex_hongkong.py`, numpy) | – | vlastní dílo projektu GTT | procedurální, bez modelu, seedy 1551–1553, 512² bezešvé, styl H (neonová noc nad přístavem, ploché výplně, paleta `color.city.hongkong`): tmavý modrošedý asfalt, čtvercová betonová dlažba, šedozelené ploché betonové střechy se švy a větracími šachtami; `surface/` z nich `tools/art/surface_detail.py` |
| `cities/havana/{asphalt,sidewalk,roof}.png` | vlastní skript (`tools/art/proc_tex_havana.py`, numpy) | – | vlastní dílo projektu GTT | procedurální, bez modelu, seedy 2151–2153, 512² bezešvé, styl I, koloniální pastel (paleta `color.city.havana`); `surface/` z nich `tools/art/surface_detail.py` |
| `cities/paris/{asphalt,sidewalk,roof}.png` | vlastní skript (`tools/art/proc_tex_paris.py`, numpy) | – | vlastní dílo projektu GTT | procedurální, bez modelu, seedy 2251–2253, 512² bezešvé, styl J, pařížský akvarel / Haussmann (paleta `color.city.paris`); `surface/` z nich `tools/art/surface_detail.py` |
| `cities/london/{asphalt,sidewalk,roof}.png` | vlastní skript (`tools/art/proc_tex_london.py`, numpy) | – | vlastní dílo projektu GTT | procedurální, bez modelu, seedy 2351–2353, 512² bezešvé, styl K, londýnská cihla (paleta `color.city.london`); `surface/` z nich `tools/art/surface_detail.py` |
| `cities/berlin/{asphalt,sidewalk,roof}.png` | vlastní skript (`tools/art/proc_tex_berlin.py`, numpy) | – | vlastní dílo projektu GTT | procedurální, bez modelu, seedy 2451–2453, 512² bezešvé, styl L, Bauhaus a beton (paleta `color.city.berlin`); `surface/` z nich `tools/art/surface_detail.py` |
| `cities/rome/{asphalt,sidewalk,roof}.png` | vlastní skript (`tools/art/proc_tex_rome.py`, numpy) | – | vlastní dílo projektu GTT | procedurální, bez modelu, seedy 2551–2553, 512² bezešvé, styl M, římská terakota a travertin (paleta `color.city.rome`); `surface/` z nich `tools/art/surface_detail.py` |
| `cities/tehran/{asphalt,sidewalk,roof}.png` | vlastní skript (`tools/art/proc_tex_tehran.py`, numpy) | – | vlastní dílo projektu GTT | procedurální, bez modelu, seedy 2651–2653, 512² bezešvé, styl N, perská dlaždice a tyrkys (paleta `color.city.tehran`); `surface/` z nich `tools/art/surface_detail.py` |
| `cities/jakarta/{asphalt,sidewalk,roof}.png` | vlastní skript (`tools/art/proc_tex_jakarta.py`, numpy) | – | vlastní dílo projektu GTT | procedurální, bez modelu, seedy 2751–2753, 512² bezešvé, styl O, batik a tropická zeleň (paleta `color.city.jakarta`); `surface/` z nich `tools/art/surface_detail.py` |
| `cities/buenosaires/{asphalt,sidewalk,roof}.png` | vlastní skript (`tools/art/proc_tex_buenosaires.py`, numpy) | – | vlastní dílo projektu GTT | procedurální, bez modelu, seedy 2851–2853, 512² bezešvé, styl P, tango a filete porteño (paleta `color.city.buenosaires`); `surface/` z nich `tools/art/surface_detail.py` |
| `cities/seoul/{asphalt,sidewalk,roof}.png` | vlastní skript (`tools/art/proc_tex_cities4.py`, numpy) | – | vlastní dílo projektu GTT | procedurální, bez modelu, seedy 4151–4153, 512² bezešvé, styl U, dančchong a sklo (paleta `color.city.seoul`); `surface/` z nich `tools/art/surface_detail.py` |
| `cities/bangkok/{asphalt,sidewalk,roof}.png` | vlastní skript (`tools/art/proc_tex_cities4.py`, numpy) | – | vlastní dílo projektu GTT | procedurální, bez modelu, seedy 4251–4253, 512² bezešvé, styl W, zlato a khlong (paleta `color.city.bangkok`); `surface/` z nich `tools/art/surface_detail.py` |
| `cities/sydney/{asphalt,sidewalk,roof}.png` | vlastní skript (`tools/art/proc_tex_cities4.py`, numpy) | – | vlastní dílo projektu GTT | procedurální, bez modelu, seedy 4351–4353, 512² bezešvé, styl T, pískovec a přístav (paleta `color.city.sydney`); `surface/` z nich `tools/art/surface_detail.py` |
| `cities/mumbai/{asphalt,sidewalk,roof}.png` | vlastní skript (`tools/art/proc_tex_cities4.py`, numpy) | – | vlastní dílo projektu GTT | procedurální, bez modelu, seedy 4451–4453, 512² bezešvé, styl Q, gotika a monzun (paleta `color.city.mumbai`); `surface/` z nich `tools/art/surface_detail.py` |

## Tokio (styl D, anime cel)

| Cesta | Model / nástroj | Licence modelu | Licence výstupu | Poznámka |
|---|---|---|---|---|
| `styleboard/tokyo/*.png` | Qwen-Image (fp8), ComfyUI | Apache 2.0 | vlastní dílo projektu GTT | kontrola stylu, seedy 11, 12 (`tools/art/make_tokyo1.py style`) |
| `postcards/tokyo/*.png` | Qwen-Image (fp8), ComfyUI | Apache 2.0 | vlastní dílo projektu GTT | várky tokyo3 (seedy 221–223) a tokyo4 (seedy 231–233, `tools/art/make_tokyo1.py`), výběr a ploché přebarvení zbylých falešných nápisů na štítech, cedulkách a lampionech (`tools/art/post_tokyo.py`), ořez 1080×1350, 256 barev |

## Moskva (styl E, konstruktivistický plakát)

| Cesta | Model / nástroj | Licence modelu | Licence výstupu | Poznámka |
|---|---|---|---|---|
| `styleboard/moscow/*.png` | Qwen-Image (fp8), ComfyUI | Apache 2.0 | vlastní dílo projektu GTT | kontrola stylu E (konstruktivistický plakát), seedy 11, 12 (`tools/art/make_moscow1.py style`), 256 barev |
| `postcards/moscow/*.png` | Qwen-Image (fp8), ComfyUI | Apache 2.0 | vlastní dílo projektu GTT | várka moscow1 (seedy 301–303) a oprava fix1 (pushkin_square seed 312, `tools/art/make_moscow1.py`), styl E, výběr, vyčištění popisků v okraji papíru a ploché přebarvení vlajek, nápisu a státního znaku (`tools/art/post_moscow.py`), ořez 1080×1350, 256 barev |
| `radio/cs/*.mp3` | Piper, hlas `cs_CZ-kasandra-medium` (služba audio-tts na SPARKu), `tools/radio/voice.py` | model hlasu: dataset a nahrávky Ondřej Šimek, CC BY 4.0 (https://huggingface.co/ondrazarici/Cassandra-Kasandra-piper-cz) | vlastní dílo projektu GTT; **uvést autora hlasu** (aplikace Rádio, text `radioCredits`) | mluvené slovo rádia (specs/radiotalk.md), 2. 12. 2026, seed 7 |
| `radio/en/*.mp3` | Kokoro-82M, hlas `am_michael` (audio-tts, kokoro-onnx), `tools/radio/voice.py` | Apache 2.0 (váhy i hlasy, hexgrad/Kokoro-82M) | vlastní dílo projektu GTT | 2. 12. 2026, seed 7 |
| `radio/{ja,ru,tr,pt}/*.mp3` | Chatterbox Multilingual (Resemble AI), výchozí hlas `conds.pt` (audio-tts-chatterbox), `tools/radio/voice.py` | MIT | vlastní dílo projektu GTT; výstup nese neslyšitelný vodoznak Perth (Resemble AI) | 2. 12. 2026 (tr 4. 12., pt 7. 12. 2026), seed 7 (ru j06 seed 11), exaggeration 0,55, cfg 0,5; Kokoro japonsky nešlo (bez japonské výslovnosti v onnx čte kandži jako „Chinese letter“) |
| `radio/{london,buenosaires}/*.mp3` | Kokoro-82M, hlasy `bm_george` (Londýn, `en-gb`) a `em_alex` (Buenos Aires, `es`) (audio-tts, kokoro-onnx), `tools/radio/voice.py` | Apache 2.0 (váhy i hlasy, hexgrad/Kokoro-82M) | vlastní dílo projektu GTT | mluvené slovo rádia v2 (vtipy po městech), 11. 12. 2026, seed 7 |
| `radio/{havana,paris,berlin,rome,jakarta}/*.mp3` | Chatterbox Multilingual (Resemble AI), výchozí hlas `conds.pt` (audio-tts-chatterbox), `tools/radio/voice.py` | MIT | vlastní dílo projektu GTT; výstup nese neslyšitelný vodoznak Perth (Resemble AI) | 11. 12. 2026, seed 7, exaggeration 0,55, cfg 0,5; Jakarta: indonéský text malajským jazykem modelu (`ms`), indonéštinu model nemá |

## Istanbul (styl F, íznická dlaždice a miniatura)

| Cesta | Model / nástroj | Licence modelu | Licence výstupu | Poznámka |
|---|---|---|---|---|
| `styleboard/istanbul/*.png` | Qwen-Image (fp8), ComfyUI | Apache 2.0 | vlastní dílo projektu GTT | kontrola stylu F, seedy 11, 12 (`tools/art/make_istanbul1.py style`), 256 barev |
| `postcards/istanbul/*.png` | Qwen-Image (fp8), ComfyUI | Apache 2.0 | vlastní dílo projektu GTT | 4. 12. 2026, várka s901–902 a opravy s911–942 (`tools/art/make_istanbul1.py postcards`, `fix1`–`fix4`), výběr a ploché přebarvení zbylých vlajek, nápisů, kříže na hodinové věži a kočárku (`tools/art/post_istanbul.py`, `tools/art/istanbul_pick.json`), ořez 1080×1350, 256 barev |
| `photos/istanbul/*.png` (8 fotomíst) | Qwen-Image (fp8), ComfyUI | Apache 2.0 | vlastní dílo projektu GTT | seedy 931–932 (`tools/art/make_istanbul1.py photos`), výběr a ploché přebarvení malých aut a cedulky na trajektu, ořez 1080×1350, 256 barev |
| `souvenirs/souvenir_{bazaar_lamps,arasta,kadikoy}.png` | Qwen-Image (fp8), ComfyUI + BiRefNet-general | Apache 2.0 / MIT | vlastní dílo projektu GTT | seedy 941–942 (`tools/art/make_istanbul1.py souvenirs`), alfa přes BiRefNet, ořez 512² (`tools/art/post_istanbul.py`) |

## Rio (styl G, tropický plakát)

| Cesta | Model / nástroj | Licence modelu | Licence výstupu | Poznámka |
|---|---|---|---|---|
| `styleboard/rio/*.png` | Qwen-Image (fp8), ComfyUI | Apache 2.0 | vlastní dílo projektu GTT | kontrola stylu G, seedy 11, 12 (`tools/art/make_rio1.py style`), 256 barev |
| `postcards/rio/*.png` | Qwen-Image (fp8), ComfyUI | Apache 2.0 | vlastní dílo projektu GTT | 7. 12. 2026, várka s1001 a oprava s1011 (`tools/art/make_rio1.py postcards`, `fix1`: nápisy na průčelí, vlajky, znak, sambódromo jako hřiště), výběr a ploché přebarvení zbylých vlajek a stožárů, loga na tramvaji a znaku; socha na Corcovadu převedena na jednobarevnou siluetu bez detailů (X7) (`tools/art/post_rio.py`, `tools/art/rio_pick.json`), ořez 1080×1350, 256 barev |
| `photos/rio/*.png` (8 fotomíst) | Qwen-Image (fp8), ComfyUI | Apache 2.0 | vlastní dílo projektu GTT | seed 1031 (`tools/art/make_rio1.py photos`), ploché přebarvení malých aut, vlajky a čísla tramvaje, socha jako jednobarevná silueta, ořez 1080×1350, 256 barev |
| `souvenirs/souvenir_{santa_teresa,ipanema_fair,copacabana}.png` | Qwen-Image (fp8), ComfyUI + BiRefNet-general | Apache 2.0 / MIT | vlastní dílo projektu GTT | seedy 1041–1042 (`tools/art/make_rio1.py souvenirs`), alfa přes BiRefNet, ořez 512² (`tools/art/post_rio.py`) |

## Hongkong (styl H, neonová noc nad přístavem)

| Cesta | Model / nástroj | Licence modelu | Licence výstupu | Poznámka |
|---|---|---|---|---|
| `styleboard/hongkong/*.png` | Qwen-Image (fp8), ComfyUI | Apache 2.0 | vlastní dílo projektu GTT | kontrola stylu H, 7. 12. 2026, seedy 21, 22 (`tools/art/make_hongkong1.py style`), 256 barev |
| `postcards/hongkong/*.png` | Qwen-Image (fp8), ComfyUI | Apache 2.0 | vlastní dílo projektu GTT | 7. 12. 2026, várka s1501–1502 a oprava s1511–1512 (`tools/art/make_hongkong1.py postcards`, `fix1`), výběr a ploché přebarvení zbylých vlajek, znaku na komíně trajektu a cedulky (`tools/art/post_hongkong.py`, `tools/art/hongkong_pick.json`), ořez 1080×1350, 256 barev |
| `photos/hongkong/*.png` (8 fotomíst) | Qwen-Image (fp8), ComfyUI | Apache 2.0 | vlastní dílo projektu GTT | seedy 1531–1534 (`tools/art/make_hongkong1.py photos`, `photofix1`), výběr a ploché přebarvení vlajek a SPZ, ořez 1080×1350, 256 barev |
| `souvenirs/souvenir_{jade_market,tea_house,temple_street}.png` | Qwen-Image (fp8), ComfyUI + BiRefNet-general | Apache 2.0 / MIT | vlastní dílo projektu GTT | seedy 1541–1542 (`tools/art/make_hongkong1.py souvenirs`), alfa přes BiRefNet, ořez 512² (`tools/art/post_hongkong.py`) |

## Havana (styl I, koloniální pastel a art deco)

| Cesta | Model / nástroj | Licence modelu | Licence výstupu | Poznámka |
|---|---|---|---|---|
| `postcards/havana/*.png` | Qwen-Image (fp8), ComfyUI (L40S) | Apache 2.0 | vlastní dílo projektu GTT | 11. 12. 2026, dávka cities8: várka s2111–2112 a oprava s2121–2122 (`tools/art/make_havana1.py postcards`, `fix1`: bez aut, vlajek a nápisů), výběr a ploché přebarvení zbylých vlajek a cedulek (`tools/art/havana_pick.json`, `tools/art/post_cities8.py`), ořez rámečku u El Morro a Real Fuerza, 1080×1350, 256 barev |
| `photos/havana/*.png` (8 fotomíst) | Qwen-Image (fp8), ComfyUI (L40S) | Apache 2.0 | vlastní dílo projektu GTT | seedy 2131–2134 (`tools/art/make_havana1.py photos`, `fix1`), výběr a ploché přebarvení vlajek a cedulek, 1080×1350, 256 barev |
| `souvenirs/souvenir_{almacenes,cigar_box,hamel}.png` | Qwen-Image (fp8), ComfyUI + BiRefNet-general (L40S) | Apache 2.0 / MIT | vlastní dílo projektu GTT | seedy 2141–2142 (`tools/art/make_havana1.py souvenirs`): dřevěný model klasického auta bez SPZ, vějíř s ibišky, maracas; alfa přes BiRefNet, ořez 512² |

## Buenos Aires (styl P, tango a filete porteño)

| Cesta | Model / nástroj | Licence modelu | Licence výstupu | Poznámka |
|---|---|---|---|---|
| `postcards/buenosaires/*.png` | Qwen-Image (fp8), ComfyUI (L40S) | Apache 2.0 | vlastní dílo projektu GTT | 11. 12. 2026, dávka cities8: várka s2811–2812 s dovětkem `tools/art/clean_jobs.py` a oprava s2821–2822 (`make_buenosaires1.py fix1`), výběr, ploché přebarvení nápisů, erbu, vlajek a kočárků, ořez nakreslených rámečků (`tools/art/buenosaires_pick.json`, `post_cities8.py`), 1080×1350, 256 barev |
| `photos/buenosaires/*.png` (8 fotomíst) | Qwen-Image (fp8), ComfyUI (L40S) | Apache 2.0 | vlastní dílo projektu GTT | seedy 2831–2834, výběr a ploché přebarvení, 1080×1350, 256 barev |

## Jakarta (styl O, batik a tropická zeleň)

| Cesta | Model / nástroj | Licence modelu | Licence výstupu | Poznámka |
|---|---|---|---|---|
| `postcards/jakarta/*.png` | Qwen-Image (fp8), ComfyUI (L40S) | Apache 2.0 | vlastní dílo projektu GTT | 11. 12. 2026, dávka cities8: várka s2711–2712, opravy s2721–2722 a s2723–2724 (`make_jakarta1.py fix1`, `fix2`: zákazy jen v negativním promptu, jinak je Qwen-Image kreslí), výběr a ploché přebarvení nápisu na muzeu (`tools/art/jakarta_pick.json`, `post_cities8.py`), 1080×1350, 256 barev |
| `photos/jakarta/*.png` (8 fotomíst) | Qwen-Image (fp8), ComfyUI (L40S) | Apache 2.0 | vlastní dílo projektu GTT | seedy 2731–2736, výběr a ploché přebarvení praporu a cedulí, 1080×1350, 256 barev |

## Teherán (styl N, perská dlaždice a tyrkys)

| Cesta | Model / nástroj | Licence modelu | Licence výstupu | Poznámka |
|---|---|---|---|---|
| `postcards/tehran/*.png` | Qwen-Image (fp8), ComfyUI (L40S) | Apache 2.0 | vlastní dílo projektu GTT | 11. 12. 2026, dávka cities8: várka s2611–2612 (9 karet) a třetí oprava s2625–2626 (`make_tehran1.py fix3`: bez jména města a dlaždicových slov, zákazy jen v negativním promptu; `fix1` a `fix2` přinesly rámečky, perské písmo a vlajky), výběr, ořez rámečků, ploché přebarvení dvou nápisů (`tools/art/tehran_pick.json`, `post_cities8.py`), 1080×1350, 256 barev |
| `photos/tehran/*.png` (8 fotomíst) | Qwen-Image (fp8), ComfyUI (L40S) | Apache 2.0 | vlastní dílo projektu GTT | seedy 2631–2638, výběr, 1080×1350, 256 barev |
| `souvenirs/souvenir_{carpet_bazaar,miniature_ferdowsi,turquoise_manouchehri}.png` | Qwen-Image (fp8), ComfyUI + BiRefNet-general (L40S) | Apache 2.0 / MIT | vlastní dílo projektu GTT | seedy 2641–2642 (`tools/art/make_tehran1.py souvenirs`): koberec, miniatura s ptáčkem bez písma, tyrkysový talíř; alfa přes BiRefNet, ořez 512² |
| `souvenirs/souvenir_{batik_pasar_baru,kites_glodok,wayang_kota}.png` | Qwen-Image (fp8), ComfyUI + BiRefNet-general (L40S) | Apache 2.0 / MIT | vlastní dílo projektu GTT | Jakarta, seedy 2741–2742 (`tools/art/make_jakarta1.py souvenirs`): složená batika, drak, loutka wayang; alfa přes BiRefNet, ořez 512² |
| `souvenirs/souvenir_{antiguedades_defensa,filete_taller,mate_caminito}.png` | Qwen-Image (fp8), ComfyUI + BiRefNet-general (L40S) | Apache 2.0 / MIT | vlastní dílo projektu GTT | Buenos Aires, seedy 2841–2842 (`tools/art/make_buenosaires1.py souvenirs`): sifonová láhev, tabulka filete bez písma, maté; alfa přes BiRefNet, ořez 512² |

## Paříž (styl J, pařížský akvarel / Haussmann)

| Cesta | Model / nástroj | Licence modelu | Licence výstupu | Poznámka |
|---|---|---|---|---|
| `postcards/paris/*.png` | Qwen-Image (fp8), ComfyUI (L40S) | Apache 2.0 | vlastní dílo projektu GTT | 11. 12. 2026, dávka cities8 s2211–2212 (`tools/art/make_paris1.py postcards` + `clean_jobs.py` v2), výběr, automatický ořez nakresleného papírového okraje (`_autocrop`, `tools/art/post_cities8.py`), 1080×1350, 256 barev |
| `photos/paris/*.png` (8 fotomíst) | Qwen-Image (fp8), ComfyUI (L40S) | Apache 2.0 | vlastní dílo projektu GTT | seedy 2231–2232, výběr, 1080×1350, 256 barev |

## Londýn (styl K, londýnská cihla a dvoupatrák)

| Cesta | Model / nástroj | Licence modelu | Licence výstupu | Poznámka |
|---|---|---|---|---|
| `postcards/london/*.png` | Qwen-Image (fp8), ComfyUI (L40S) | Apache 2.0 | vlastní dílo projektu GTT | 11. 12. 2026, dávka cities8 s2311–2312 (`tools/art/make_london1.py postcards` + `clean_jobs.py` v2), výběr, ploché přebarvení log metra (kruh s pruhem), vlajek, korun a cedulí, ořez papírového okraje (`tools/art/london_pick.json`, `post_cities8.py`), 1080×1350, 256 barev |
| `photos/london/*.png` (8 fotomíst) | Qwen-Image (fp8), ComfyUI (L40S) | Apache 2.0 | vlastní dílo projektu GTT | seedy 2331–2332, výběr a ploché přebarvení log metra, vlajky a koruny, 1080×1350, 256 barev |

## Berlín (styl L, Bauhaus a beton)

| Cesta | Model / nástroj | Licence modelu | Licence výstupu | Poznámka |
|---|---|---|---|---|
| `postcards/berlin/*.png` | Qwen-Image (fp8), ComfyUI (L40S) | Apache 2.0 | vlastní dílo projektu GTT | 11. 12. 2026, dávka cities8 s2411–2412 (`tools/art/make_berlin1.py postcards` + `clean_jobs.py` v2), výběr, ploché přebarvení vlajek (i na Reichstagu), orlice u Památníku zdi, písmene „M“ ve fontáně u Rudé radnice a nápisu na muzeu, ořez rámečků (`tools/art/berlin_pick.json`, `post_cities8.py`), 1080×1350, 256 barev |
| `photos/berlin/*.png` (8 fotomíst) | Qwen-Image (fp8), ComfyUI (L40S) | Apache 2.0 | vlastní dílo projektu GTT | seedy 2431–2432, výběr a ploché přebarvení vlajek, 1080×1350, 256 barev |

## Řím (styl M, římská terakota a travertin)

| Cesta | Model / nástroj | Licence modelu | Licence výstupu | Poznámka |
|---|---|---|---|---|
| `postcards/rome/*.png` | Qwen-Image (fp8), ComfyUI (L40S) | Apache 2.0 | vlastní dílo projektu GTT | 11. 12. 2026, dávka cities8 s2511–2512 (`tools/art/make_rome1.py postcards` + `clean_jobs.py` v2), výběr, ploché přebarvení kulatých log podobných metru, cedulí, erbu a malých vlajek, ořez papírového okraje (`tools/art/rome_pick.json`, `post_cities8.py`), 1080×1350, 256 barev |
| `photos/rome/*.png` (8 fotomíst) | Qwen-Image (fp8), ComfyUI (L40S) | Apache 2.0 | vlastní dílo projektu GTT | seedy 2531–2532, výběr a ploché přebarvení log, cedulí a vlajek, 1080×1350, 256 barev |
| `souvenirs/souvenir_{bouquiniste,champ_de_mars,tertre_painter}.png` | Qwen-Image (fp8), ComfyUI + BiRefNet-general (L40S) | Apache 2.0 / MIT | vlastní dílo projektu GTT | paris, seedy 2241–2242 (`tools/art/make_paris1.py souvenirs`): kniha v kůži, zlatá miniatura věže, akvarel střech na stojánku; alfa přes BiRefNet, ořez 512² |
| `souvenirs/souvenir_{carnaby,charing_cross_books,tower_hill}.png` | Qwen-Image (fp8), ComfyUI + BiRefNet-general (L40S) | Apache 2.0 / MIT | vlastní dílo projektu GTT | london, seedy 2341–2342 (`tools/art/make_london1.py souvenirs`): model dvoupatráku, svázané knihy, telefonní budka (koruna přebarvená); alfa přes BiRefNet, ořez 512² |
| `souvenirs/souvenir_{checkpoint,hackescher,linden}.png` | Qwen-Image (fp8), ComfyUI + BiRefNet-general (L40S) | Apache 2.0 / MIT | vlastní dílo projektu GTT | berlin, seedy 2441–2442 (`tools/art/make_berlin1.py souvenirs`): úlomek pomalovaného betonu, model věže, plyšový medvěd; alfa přes BiRefNet, ořez 512² |
| `souvenirs/souvenir_{coronari,margutta,porta_portese}.png` | Qwen-Image (fp8), ComfyUI + BiRefNet-general (L40S) | Apache 2.0 / MIT | vlastní dílo projektu GTT | rome, seedy 2541–2542 (`tools/art/make_rome1.py souvenirs`): mosazný klíč, akvarel střech, moka konvička bez značky; alfa přes BiRefNet, ořez 512² |

## Soul (styl U, dančchong a sklo)

| Cesta | Model / nástroj | Licence modelu | Licence výstupu | Poznámka |
|---|---|---|---|---|
| `postcards/seoul/*.png` | Qwen-Image (fp8) + Qwen-Image-Lightning 8 kroků (LoRA), ComfyUI (L40S) | Apache 2.0 | vlastní dílo projektu GTT | 1. 1. 2027, dávka gtt-art7, seed 4111, opravy s4112–4113 (`tools/art/make_cities4.py postcards seoul`), výběr, ořez okraje a ploché přebarvení nápisů (`tools/art/seoul_pick.json`, `post_cities8.py`), 1080×1350, 256 barev |
| `photos/seoul/*.png` (7 z 8 fotomíst) | Qwen-Image (fp8) + Qwen-Image-Lightning 8 kroků (LoRA), ComfyUI (L40S) | Apache 2.0 | vlastní dílo projektu GTT | dávka gtt-art7, seedy 4131–4132 (`tools/art/make_cities4.py photos seoul`), 1080×1350, 256 barev |

## Bangkok (styl W, zlato a khlong)

| Cesta | Model / nástroj | Licence modelu | Licence výstupu | Poznámka |
|---|---|---|---|---|
| `postcards/bangkok/*.png` | Qwen-Image (fp8) + Qwen-Image-Lightning 8 kroků (LoRA), ComfyUI (L40S) | Apache 2.0 | vlastní dílo projektu GTT | 1. 1. 2027, dávka gtt-art7, seed 4211, opravy s4212+ (`tools/art/make_cities4.py postcards bangkok`), výběr, ořez okraje a ploché přebarvení nápisů (`tools/art/bangkok_pick.json`, `post_cities8.py`), 1080×1350, 256 barev |
| `photos/bangkok/*.png` (2 z 8 fotomíst) | Qwen-Image (fp8) + Qwen-Image-Lightning 8 kroků (LoRA), ComfyUI (L40S) | Apache 2.0 | vlastní dílo projektu GTT | dávka gtt-art7, seedy 4231 (`tools/art/make_cities4.py photos bangkok`), 1080×1350, 256 barev |

## Sydney (styl T, pískovec a přístav)

| Cesta | Model / nástroj | Licence modelu | Licence výstupu | Poznámka |
|---|---|---|---|---|
| `postcards/sydney/*.png` | Qwen-Image (fp8) + Qwen-Image-Lightning 8 kroků (LoRA), ComfyUI (L40S) | Apache 2.0 | vlastní dílo projektu GTT | 1. 1. 2027, dávka gtt-art7, seed 4311, opravy s4312+ (`tools/art/make_cities4.py postcards sydney`), výběr, ořez okraje a ploché přebarvení nápisů (`tools/art/sydney_pick.json`, `post_cities8.py`), 1080×1350, 256 barev |

## Bombaj (styl Q, gotika a monzun)

| Cesta | Model / nástroj | Licence modelu | Licence výstupu | Poznámka |
|---|---|---|---|---|
| `postcards/mumbai/*.png` | Qwen-Image (fp8) + Qwen-Image-Lightning 8 kroků (LoRA), ComfyUI (L40S) | Apache 2.0 | vlastní dílo projektu GTT | 1. 1. 2027, dávka gtt-art7, seed 4411, opravy s4412+ (`tools/art/make_cities4.py postcards mumbai`), výběr, ořez okraje a ploché přebarvení nápisů (`tools/art/mumbai_pick.json`, `post_cities8.py`), 1080×1350, 256 barev |
## Káhira (styl V), Mexico City (styl R), Miami (styl S) – M30, várka 2

| Cesta | Model / nástroj | Licence modelu | Licence výstupu | Poznámka |
|---|---|---|---|---|
| `cities/{cairo,mexicocity,miami}/{asphalt,sidewalk,roof}.png` | vlastní skript (`tools/art/proc_tex_cairo_mexico_miami.py`, numpy) | – | vlastní dílo projektu GTT | procedurální, bez modelu, seedy 3051–3053, 3151–3153, 3251–3253, 512² bezešvé, palety `color.city.<město>`; `surface/` z nich `tools/art/surface_detail.py` |
| `postcards/cairo/*.png` | Qwen-Image (fp8) + LoRA Qwen-Image-Lightning (8 kroků), ComfyUI (L40S) | Apache 2.0 | vlastní dílo projektu GTT | 1. 1. 2027, dávka art7: várka s3011 (3 karty bez LoRA), opravy s3012 (`tools/art/make_cairo_mexico_miami1.py postcards cairo`), výběr, ořez papírového okraje a ploché přebarvení falešných nápisů (`tools/art/cairo_pick.json`, `post_cities8.py`), 896×1120 zvětšeno na 1080×1350, 256 barev |
| `postcards/mexicocity/*.png` | Qwen-Image (fp8) + LoRA Qwen-Image-Lightning (8 kroků), ComfyUI (L40S) | Apache 2.0 | vlastní dílo projektu GTT | 1. 1. 2027, dávka art7: várka s3111, opravy s3112 (bez slova „volcanic“, model kreslil lávu), výběr (`tools/art/mexicocity_pick.json`, `post_cities8.py`), 896×1120 zvětšeno na 1080×1350, 256 barev |
| `postcards/miami/*.png` | Qwen-Image (fp8) + LoRA Qwen-Image-Lightning (8 kroků), ComfyUI (L40S) | Apache 2.0 | vlastní dílo projektu GTT | 1. 1. 2027, dávka art7: várka s3211, oprava Freedom Tower s3212, výběr a ploché přebarvení lístků na mostě (`tools/art/miami_pick.json`, `post_cities8.py`), 896×1120 zvětšeno na 1080×1350, 256 barev |
| `npc/cairo/*.png` | Qwen-Image (fp8) + LoRA Qwen-Image-Lightning (8 kroků), ComfyUI + BiRefNet-general (L40S) | Apache 2.0 / MIT | vlastní dílo projektu GTT | 1. 1. 2027, dávka art7, seedy 3061–3066 (`tools/art/make_npc_cities.py all cairo`), alfa přes BiRefNet, 256 barev; `<id>.png` = kopie `_neutral` |
| `npc/mexicocity/*.png` | Qwen-Image (fp8) + LoRA Qwen-Image-Lightning (8 kroků), ComfyUI + BiRefNet-general (L40S) | Apache 2.0 / MIT | vlastní dílo projektu GTT | 1. 1. 2027, dávka art7, seedy 3161–3166 (`tools/art/make_npc_cities.py all mexicocity`), alfa přes BiRefNet, 256 barev; `<id>.png` = kopie `_neutral` |
| `npc/miami/*.png` | Qwen-Image (fp8) + LoRA Qwen-Image-Lightning (8 kroků), ComfyUI + BiRefNet-general (L40S) | Apache 2.0 / MIT | vlastní dílo projektu GTT | 1. 1. 2027, dávka art7, seedy 3261–3266 (`tools/art/make_npc_cities.py all miami`), alfa přes BiRefNet, 256 barev; `<id>.png` = kopie `_neutral` |
| `photos/cairo/*.png` (8 fotomíst) | Qwen-Image (fp8) + LoRA Qwen-Image-Lightning (8 kroků), ComfyUI (L40S) | Apache 2.0 | vlastní dílo projektu GTT | seed 3031 (`tools/art/make_cairo_mexico_miami1.py photos cairo`), 896×1120 zvětšeno na 1080×1350, 256 barev |
