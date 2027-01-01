#!/usr/bin/env python3
"""GTT dávka gtt-npc-cities (docs/art-requests.md kap. 8): šest NPC v podobě Prahy, Tokia, Moskvy, Istanbulu, Ria a Hongkongu
(Istanbul: dávka istanbul-npc, seedy 1401–1406; Rio: dávka rio-npc, seedy 1501–1506;
Hongkong: dávka hongkong-npc, seedy 1701–1706;
Havana, Paříž, Londýn, Berlín, Řím: dávka cities8-npc, seedy 2161–2166, 2261–…, 2561–2566).
Styl a ořez jako várka 1 (make_batch1.py): styl A, manga, šedé pozadí (alfa pak BiRefNet, run_rmbg.py).
Stejný popis + seed na postavu a město, mění se jen výraz. Dospělí, fiktivní, současné oblečení, bez textu,
značek a politických symbolů. Vypíše JSONL pro run_board.py.
  python3 make_npc_cities.py style|all [město ...]"""
import json, sys

A = ("flat vector illustration, cel shading with two or three flat tones per surface, thin dark outline, "
     "clean geometric shapes, no gradients, crisp edges")
NOTXT = "no text, no letters, no words, no signs, no logos, no brand names, no badges, no insignia, no symbols"
NEG = ("text, letters, words, caption, name, watermark, signature, logo, brand name, license plate, badge, insignia, "
       "emblem, flag, political symbol, photo, photorealistic, blurry, low quality, deformed, extra limbs, extra fingers, "
       "child, teenager, nsfw, nudity, cleavage, caricature, stereotype, traditional costume, kimono, folk costume, "
       "ushanka, uniform patch")
NEG_CITY = {"rio": ", football jersey, team colors, club crest, sports shirt, bikini, swimwear", "havana": ", baseball jersey, team colors, club crest, guayabera with embroidery, cigar, beret with star, military cap, revolutionary imagery, crop top, bare midriff", "paris": ", beret, striped breton shirt, marinière, baguette, neckerchief, football jersey, club crest", "london": ", football shirt, club crest, team colors, union flag, union jack, flag print, crown, bowler hat, flat cap, bearskin hat, guard uniform, police uniform", "berlin": ", football jersey, team colors, club crest, military jacket, uniform, badge, pin, patch, flag", "rome": ", football jersey, team colors, club crest, football scarf, sports shirt", "tehran": ", chador, black chador, niqab, burqa, face veil, tight hijab covering the whole face, turban, cleric robe, military uniform, flag, flag pin, badge with a portrait, football jersey, team colors, club crest", "jakarta": ", football jersey, team colors, club crest, batik uniform shirt, military uniform, peci cap with badge, ride hailing jacket, app logo, flag, red and white pin, badge, emblem", "buenosaires": ", football jersey, team colors, club crest, football scarf, sports shirt, gaucho hat, poncho, beret, tango costume, fedora, mate cup, flag, sun emblem"}
EXPR = {"happy": "big warm genuine smile", "neutral": "calm neutral expression, slight smile",
        "annoyed": "annoyed expression, raised eyebrow, slight frown, unimpressed"}
STYLE = f"anime manga character art, attractive, clearly adult, fully clothed, dignified. Style: {A}, harmonious palette"

NPC = {
 "prague": {
  "maya": "Maya, a 24-year-old adult Czech woman, lifestyle influencer, light brown straight hair in a loose high ponytail, "
          "green-grey eyes, light freckles, oversized beige hoodie under a light olive utility jacket, small silver earrings",
  "theo": "Theo, a 27-year-old adult Czech man, hipster barista, tousled dark blond hair, neat short beard, thin round metal "
          "glasses, chunky oatmeal knitted sweater under a canvas apron",
  "ray":  "Ray, a 58-year-old Czech man, veteran Prague taxi driver, short grey hair, thick grey moustache, weathered kind "
          "face with crow's feet, dark blue zip-up jacket over a checked flannel shirt",
  "iris": "Iris, a 29-year-old adult Czech woman, bookworm, long straight light brown hair with a fringe, rectangular "
          "glasses, chunky cream cable-knit sweater, the strap of a plain canvas tote bag on her shoulder",
  "jules": "Jules, a 31-year-old adult Czech man, street musician, shaggy light brown hair, light stubble, guitar strap "
           "across the chest, worn brown corduroy jacket, grey wool scarf",
  "dana": "Dana, a 38-year-old adult Czech woman, busy corporate manager, short ash-blonde bob, charcoal tailored blazer "
          "over a white blouse, holding a smartphone",
 },
 "tokyo": {
  "maya": "Maya, a 24-year-old adult Japanese woman, fashion influencer, black hair with soft pastel pink ends in a half-up "
          "style, layered contemporary streetwear: oversized cream shirt over a black turtleneck and a lavender cardigan, "
          "small silver ear cuffs",
  "theo": "Theo, a 27-year-old adult Japanese man, barista, neat short black hair with a side part, clean-shaven, plain "
          "white t-shirt under a dark brown canvas apron, minimalist look",
  "ray":  "Ray, a 58-year-old Japanese man, veteran Tokyo taxi driver, short neat grey hair, kind calm face, plain navy "
          "driver's uniform jacket with white shirt and dark tie, white cotton gloves, plain navy driver's cap",
  "iris": "Iris, a 29-year-old adult Japanese woman, bookworm, neat chin-length black bob, thin round glasses, soft beige "
          "cardigan over a white collared blouse",
  "jules": "Jules, a 31-year-old adult Japanese man, street musician, medium-length dark brown wavy hair, light stubble, "
           "black denim jacket over a grey hoodie, guitar strap across the chest",
  "dana": "Dana, a 38-year-old adult Japanese woman, busy corporate manager, sleek shoulder-length black hair, dark navy "
          "tailored suit jacket over a white blouse, small pearl earrings, holding a smartphone",
 },
 "moscow": {
  "maya": "Maya, a 24-year-old adult Russian woman, lifestyle influencer, long straight platinum blonde hair, blue-grey "
          "eyes, polished makeup, camel wool coat, chunky gold chain necklace, sunglasses pushed up on her head",
  "theo": "Theo, a 27-year-old adult Russian man, barista, light brown hair under a dark grey beanie, trimmed beard, black "
          "t-shirt under a dark apron, abstract geometric line tattoos on his forearms",
  "ray":  "Ray, a 58-year-old Russian man, veteran Moscow taxi driver, short grey hair under a flat cap, grey stubble, "
          "broad kind face, black leather jacket",
  "iris": "Iris, a 29-year-old adult Russian woman, bookworm, dark blonde hair in a long braid over the shoulder, thin "
          "glasses, long charcoal wool coat, thick burgundy knitted scarf",
  "jules": "Jules, a 31-year-old adult Russian man, street musician, curly chestnut hair, short beard, dark green parka, "
           "guitar strap across the chest",
  "dana": "Dana, a 38-year-old adult Russian woman, busy corporate manager, dark brown hair in a sleek low bun, elegant "
          "black wool coat over a grey suit, small gold earrings, holding a smartphone",
 },
 "istanbul": {
  "maya": "Maya, a 24-year-old adult Turkish woman, lifestyle influencer, long wavy dark brown hair with caramel "
          "highlights, warm brown eyes, cream trench coat over a terracotta knit top, small gold hoop earrings",
  "theo": "Theo, a 27-year-old adult Turkish man, barista in a coffee house, short dark curly hair, neatly trimmed dark "
          "beard, light blue linen shirt with rolled-up sleeves under a dark brown leather apron",
  "ray":  "Ray, a 58-year-old Turkish man, veteran Istanbul taxi driver, short salt-and-pepper hair, thick grey "
          "moustache, warm kind face with crow's feet, grey knitted vest over a checked shirt",
  "iris": "Iris, a 29-year-old adult Turkish woman, bookworm, shoulder-length dark brown hair with a fringe, round "
          "tortoiseshell glasses, mustard yellow cardigan over a white blouse, the strap of a plain canvas tote bag "
          "on her shoulder",
  "jules": "Jules, a 31-year-old adult Turkish man, street musician, medium-length black wavy hair tied back, light "
           "stubble, navy denim shirt, the strap of a long-necked lute across the chest",
  "dana": "Dana, a 38-year-old adult Turkish woman, busy corporate manager, sleek straight shoulder-length dark brown "
          "hair, teal tailored blazer over a cream blouse, small gold earrings, holding a smartphone",
 },
 "rio": {
  "maya": "Maya, a 24-year-old adult Brazilian woman from Rio de Janeiro, lifestyle influencer, long curly dark brown "
          "hair with sun-kissed ends, warm light brown skin, white linen shirt over a coral tank top, small gold hoop "
          "earrings, sunglasses pushed up on her head",
  "theo": "Theo, a 27-year-old adult Brazilian man, barista in a small cafe, short black twisted curls, neat short beard, "
          "dark brown skin, olive green t-shirt under a sand-coloured canvas apron",
  "ray":  "Ray, a 58-year-old Brazilian man, veteran Rio taxi driver, short grey hair, grey moustache, tanned weathered "
          "kind face with crow's feet, short-sleeved light blue button-up shirt, a small plain wooden bead bracelet",
  "iris": "Iris, a 29-year-old adult Brazilian woman, bookworm, shoulder-length wavy black hair, olive skin, round "
          "tortoiseshell glasses, loose sage green linen blouse, the strap of a plain canvas tote bag on her shoulder",
  "jules": "Jules, a 31-year-old adult Brazilian man, street musician, medium-length loose dark curly hair, light "
           "stubble, tan skin, open white linen shirt over a plain dark t-shirt, the strap of an acoustic guitar "
           "across the chest",
  "dana": "Dana, a 38-year-old adult Brazilian woman, busy corporate manager, sleek long dark brown hair, medium brown "
          "skin, light turquoise tailored blazer over a cream blouse, small gold earrings, holding a smartphone",
 },
 "hongkong": {
  "maya": "Maya, a 24-year-old adult Hong Kong Chinese woman, lifestyle influencer, long straight black hair with a "
          "few soft brown highlights, oversized pastel lilac blazer over a plain white t-shirt, "
          "small gold huggie earrings, holding a smartphone",
  "theo": "Theo, a 27-year-old adult Hong Kong Chinese man, specialty coffee barista, short black textured hair with "
          "a slight fringe, clean-shaven, round wire glasses, plain olive green t-shirt under a black canvas apron",
  "ray":  "Ray, a 58-year-old Hong Kong Chinese man, veteran Hong Kong taxi driver, short grey hair combed back, "
          "warm weathered face with laugh lines, light blue short-sleeved collared shirt, a plain wristwatch",
  "iris": "Iris, a 29-year-old adult Hong Kong Chinese woman, bookworm, black hair in a neat low ponytail with a "
          "few loose strands, large round clear-framed glasses, soft sage green cardigan over a white blouse, the "
          "strap of a plain canvas tote bag on her shoulder",
  "jules": "Jules, a 31-year-old adult Hong Kong Chinese man, street musician, medium-length black hair tucked "
           "behind the ears, light stubble, loose white linen shirt under an open dark denim jacket, the strap of "
           "an acoustic guitar across the chest",
  "dana": "Dana, a 38-year-old adult Hong Kong Chinese woman, busy corporate manager, sleek chin-length black bob, "
          "tailored charcoal blazer over a silk ivory blouse, small pearl stud earrings, holding a smartphone",
 },
 "havana": {
  "maya": "Maya, a 24-year-old adult Cuban woman from Havana, lifestyle influencer, long dark brown curly hair "
          "worn loose, warm light brown skin, pastel turquoise linen shirt tucked into high-waisted white "
          "trousers, small gold hoop earrings, sunglasses pushed up on her head, holding a smartphone",
  "theo": "Theo, a 27-year-old adult Cuban man, barista in a small cafe, short black curly hair with a neat fade, "
          "neat short beard, medium brown skin, plain mint green t-shirt under a sand-coloured canvas apron",
  "ray":  "Ray, a 58-year-old Cuban man, veteran Havana taxi driver of an old classic car, short grey hair, grey "
          "moustache, tanned weathered kind face with crow's feet, short-sleeved cream button-up shirt, a plain "
          "wristwatch",
  "iris": "Iris, a 29-year-old adult Cuban woman, bookworm, shoulder-length dark wavy hair tied half up, olive "
          "skin, round thin gold-framed glasses, loose pale yellow linen blouse, the strap of a plain canvas tote "
          "bag on her shoulder",
  "jules": "Jules, a 31-year-old adult Cuban man, street musician, short dark curly hair, light stubble, dark "
           "brown skin, loose short-sleeved white linen shirt over plain light trousers, the strap of an acoustic "
           "guitar across the chest",
  "dana": "Dana, a 38-year-old adult Cuban woman, busy corporate manager, sleek dark hair in a low bun, medium "
          "brown skin, tailored pale pink linen blazer over a cream blouse, small gold stud earrings, holding a "
          "smartphone",
 },
 "paris": {
  "maya": "Maya, a 24-year-old adult French woman, lifestyle influencer, long wavy chestnut brown hair with a "
          "middle part, hazel eyes, light natural makeup, oversized camel trench coat over a cream ribbed knit "
          "top, small gold hoop earrings, holding a smartphone",
  "theo": "Theo, a 27-year-old adult French man, specialty coffee barista, messy dark brown curly hair, short "
          "trimmed beard, thin black rectangular glasses, plain rust orange t-shirt under a grey canvas apron",
  "ray":  "Ray, a 58-year-old French man, veteran Paris taxi driver, short grey hair receding at the temples, "
          "grey stubble, warm weathered face with laugh lines, navy quilted vest over a light blue collared "
          "shirt, a plain wristwatch",
  "iris": "Iris, a 29-year-old adult French woman, bookworm, dark auburn hair in a loose low bun with a few "
          "loose strands, thin gold round glasses, soft forest green cardigan over a white collared blouse, the "
          "strap of a plain canvas tote bag on her shoulder",
  "jules": "Jules, a 31-year-old adult French man of North African descent, street musician, short black curly "
           "hair, light stubble, open dark olive overshirt over a plain white t-shirt, the strap of an acoustic "
           "guitar across the chest",
  "dana": "Dana, a 38-year-old adult French woman, busy corporate manager, sleek straight shoulder-length dark "
          "blonde hair, tailored navy blazer over a silk ivory blouse, small pearl stud earrings, holding a "
          "smartphone",
 },
 "london": {
  "maya": "Maya, a 24-year-old adult Black British woman from London, lifestyle influencer, shoulder-length dark "
          "brown braids gathered in a loose half-up bun, warm brown eyes, oversized camel trench coat open over a "
          "cream ribbed jumper, small gold hoop earrings, holding a smartphone",
  "theo": "Theo, a 27-year-old adult white English man from London, specialty coffee barista, tousled light brown "
          "hair, neat short ginger-brown beard, thin round tortoiseshell glasses, rust brown cord overshirt over a "
          "plain grey t-shirt, a dark canvas apron",
  "ray":  "Ray, a 58-year-old white English man from London, veteran London cab driver, short receding grey hair, "
          "clean-shaven, warm weathered face with crow's feet, navy V-neck jumper over a pale blue collared shirt, "
          "a plain wristwatch",
  "iris": "Iris, a 29-year-old adult British Indian woman from London, bookworm, long dark wavy hair in a loose "
          "low plait over one shoulder, large round tortoiseshell glasses, mustard knitted cardigan over a white "
          "collared blouse, the strap of a plain canvas tote bag on her shoulder",
  "jules": "Jules, a 31-year-old adult British man of mixed Caribbean and English heritage from London, street "
           "musician, short curly dark hair, light stubble, faded olive green field jacket over a plain white "
           "t-shirt, the strap of an acoustic guitar across the chest",
  "dana": "Dana, a 38-year-old adult white English woman from London, busy corporate manager, sleek shoulder-length "
          "auburn hair, tailored navy blazer over a crisp white shirt, small silver stud earrings, holding a "
          "smartphone",
 },
 "berlin": {
  "maya": "Maya, a 24-year-old adult German woman from Berlin, lifestyle influencer, shoulder-length wavy dark blonde "
          "hair with a centre parting, light freckles, oversized cobalt blue denim shirt over a plain white t-shirt, "
          "small silver hoop earrings, holding a smartphone",
  "theo": "Theo, a 27-year-old adult German man from Berlin, specialty coffee barista, short dark brown curly hair, "
          "neat short beard, thin black round glasses, plain charcoal t-shirt under a rust brown canvas apron, a "
          "small plain tattoo of a geometric line on the forearm",
  "ray":  "Ray, a 58-year-old German man from Berlin, veteran Berlin taxi driver, short grey hair thinning on top, "
          "trimmed grey stubble, warm weathered face with laugh lines, navy blue fleece jacket over a light grey "
          "collared shirt, a plain wristwatch",
  "iris": "Iris, a 29-year-old adult German woman of Turkish descent from Berlin, bookworm, long dark brown wavy "
          "hair loosely tied back, thick-rimmed tortoiseshell glasses, mustard yellow cardigan over a black "
          "turtleneck, the strap of a plain canvas tote bag on her shoulder",
  "jules": "Jules, a 31-year-old adult German man from Berlin, street musician, chin-length light brown hair, light "
           "stubble, faded black denim jacket over a plain grey hoodie, knitted dark green beanie, the strap of an "
           "acoustic guitar across the chest",
  "dana": "Dana, a 38-year-old adult German woman from Berlin, busy corporate manager, short sleek platinum blonde "
          "pixie cut, minimal black tailored blazer over a plain white shirt, small geometric silver earrings, "
          "holding a smartphone",
 },
 "rome": {
  "maya": "Maya, a 24-year-old adult Italian woman from Rome, lifestyle influencer, long wavy dark brown hair worn "
          "loose over one shoulder, warm olive skin, brown eyes, oversized cream linen shirt over a terracotta "
          "ribbed top, small gold hoop earrings, holding a smartphone",
  "theo": "Theo, a 27-year-old adult Italian man from Rome, specialty coffee barista, short dark curly hair, "
          "neatly trimmed dark beard, thin tortoiseshell glasses, rolled-up sleeves of a plain navy t-shirt under "
          "a tan canvas apron",
  "ray":  "Ray, a 58-year-old Italian man from Rome, veteran Rome taxi driver, short salt-and-pepper hair, a neat "
          "grey moustache, tanned kind weathered face with laugh lines, light blue short-sleeved linen shirt, "
          "aviator-style sunglasses tucked into the shirt pocket",
  "iris": "Iris, a 29-year-old adult Italian woman from Rome, bookworm, dark chestnut hair in a loose low bun with "
          "a pencil tucked in it, large round tortoiseshell glasses, soft mustard yellow cardigan over a white "
          "blouse, the strap of a plain canvas tote bag on her shoulder",
  "jules": "Jules, a 31-year-old adult Italian man from Rome, street musician, shoulder-length wavy dark hair, "
           "light stubble, faded olive green shirt with rolled sleeves under an open brown suede jacket, the strap "
           "of an acoustic guitar across the chest",
  "dana": "Dana, a 38-year-old adult Italian woman from Rome, busy corporate manager, sleek shoulder-length dark "
          "brown hair, tailored camel blazer over a silk ivory blouse, small gold stud earrings, holding a "
          "smartphone",
 },
 "tehran": {
  "maya": "Maya, a 24-year-old adult Iranian woman from Tehran, lifestyle influencer, long dark brown hair with soft "
          "caramel highlights showing at the front under a loose pastel lilac silk headscarf draped casually "
          "over the back of her head, warm light olive skin, dark eyes, oversized open cream trench coat over a "
          "plain white t-shirt, small gold hoop earrings, holding a smartphone",
  "theo": "Theo, a 27-year-old adult Iranian man from Tehran, specialty coffee barista, short dark wavy hair, neatly "
          "trimmed short dark beard, thin black-rimmed glasses, plain sand-coloured t-shirt under a dark brown "
          "canvas apron",
  "ray":  "Ray, a 58-year-old Iranian man from Tehran, veteran Tehran taxi driver, short grey hair, a neat grey "
          "moustache, kind weathered face with laugh lines, light blue short-sleeved collared shirt, a plain "
          "wristwatch, a grey knitted vest open over the shirt",
  "iris": "Iris, a 29-year-old adult Iranian woman from Tehran, bookworm, dark hair in a low ponytail partly "
          "showing under a loose soft sage green cotton headscarf, large round tortoiseshell glasses, a long "
          "light beige linen coat over a white blouse, the strap of a plain canvas tote bag on her shoulder",
  "jules": "Jules, a 31-year-old adult Iranian man from Tehran, street musician, shoulder-length dark wavy hair, "
           "light stubble, loose white linen shirt under an open faded olive green jacket, the strap of an "
           "acoustic guitar across the chest",
  "dana": "Dana, a 38-year-old adult Iranian woman from Tehran, busy corporate manager, sleek dark hair partly "
          "showing under a loose plain navy silk headscarf, tailored long charcoal blazer coat over a silk ivory "
          "blouse, small pearl stud earrings, holding a smartphone",
 },
 "jakarta": {
  "maya": "Maya, a 24-year-old adult Indonesian woman from Jakarta, lifestyle influencer, long straight black hair "
          "worn loose with soft waves at the ends, warm light brown skin, oversized pastel peach linen shirt over a "
          "plain white t-shirt, small gold hoop earrings, holding a smartphone",
  "theo": "Theo, a 27-year-old adult Indonesian man, specialty coffee barista, short black textured hair with a "
          "neat undercut, clean-shaven, medium brown skin, plain dark green t-shirt under a brown canvas apron",
  "ray":  "Ray, a 58-year-old Indonesian man, veteran Jakarta taxi driver, short grey hair neatly combed, thin grey "
          "moustache, warm weathered brown face with laugh lines, light blue short-sleeved collared shirt, a plain "
          "wristwatch",
  "iris": "Iris, a 29-year-old adult Indonesian woman, bookworm, wearing a soft dusty rose hijab neatly wrapped, "
          "warm light brown skin, large round clear-framed glasses, loose cream long-sleeved blouse, the strap of a "
          "plain canvas tote bag on her shoulder",
  "jules": "Jules, a 31-year-old adult Indonesian man, street musician, shoulder-length wavy black hair tucked "
           "behind the ears, light stubble, medium brown skin, loose white linen shirt with rolled sleeves, the "
           "strap of an acoustic guitar across the chest",
  "dana": "Dana, a 38-year-old adult Indonesian woman, busy corporate manager, wearing a sleek plain navy hijab, "
          "warm brown skin, tailored charcoal blazer over a silk ivory blouse, small pearl stud earrings, holding a "
          "smartphone",
 },
 "buenosaires": {
  "maya": "Maya, a 24-year-old adult Argentine woman from Buenos Aires, lifestyle influencer, long wavy dark brown "
          "hair with honey highlights and a middle part, warm brown eyes, light natural makeup, oversized soft "
          "lilac linen shirt open over a plain white tank top, small gold hoop earrings, holding a smartphone",
  "theo": "Theo, a 27-year-old adult Argentine man from Buenos Aires, specialty coffee barista, messy dark brown "
          "wavy hair pushed back, short trimmed dark beard, thin round black metal glasses, plain mustard yellow "
          "t-shirt under a brown canvas apron",
  "ray":  "Ray, a 58-year-old Argentine man from Buenos Aires, veteran Buenos Aires taxi driver, thick grey hair "
          "combed back, neat grey moustache, warm weathered face with laugh lines, light blue short-sleeved "
          "collared shirt, a plain wristwatch",
  "iris": "Iris, a 29-year-old adult Argentine woman from Buenos Aires, bookworm, dark brown hair in a loose low "
          "bun with a few loose strands, thin tortoiseshell round glasses, soft terracotta cardigan over a white "
          "collared blouse, the strap of a plain canvas tote bag on her shoulder",
  "jules": "Jules, a 31-year-old adult Argentine man from Buenos Aires, street musician, shoulder-length dark "
           "brown wavy hair tucked behind the ears, light stubble, open faded denim shirt over a plain charcoal "
           "t-shirt, the strap of an acoustic guitar across the chest",
  "dana": "Dana, a 38-year-old adult Argentine woman from Buenos Aires, busy corporate manager, sleek straight "
          "shoulder-length black hair, tailored charcoal grey blazer over a silk cream blouse, small gold stud "
          "earrings, holding a smartphone",
 },
}
SEED0 = {"prague": 1101, "tokyo": 1201, "moscow": 1301, "istanbul": 1401, "rio": 1501, "hongkong": 1701, "havana": 2161, "paris": 2261, "london": 2361, "berlin": 2461, "rome": 2561, "tehran": 2661, "jakarta": 2761, "buenosaires": 2861}
# --- M30 art batch 1: Seoul, Bangkok, Sydney, Mumbai (seeds 4161-4466; 8 steps with the Lightning LoRA, see FAST) ---
NPC.update({
 "seoul": {
  "maya": "Maya, a 24-year-old adult Korean woman from Seoul, lifestyle influencer, long straight dark brown hair with airy "
          "see-through bangs, oversized cream knitted cardigan over a pale blue shirt, small silver earrings",
  "theo": "Theo, a 27-year-old adult Korean man, specialty coffee barista, soft black two-block haircut, clean-shaven, thin "
          "silver glasses, plain grey crew-neck sweatshirt under a dark olive canvas apron",
  "ray":  "Ray, a 58-year-old Korean man, veteran Seoul taxi driver, short neatly combed grey hair, kind face with laugh "
          "lines, light grey zip-up windbreaker over a pale yellow collared shirt",
  "iris": "Iris, a 29-year-old adult Korean woman, bookworm, shoulder-length wavy black hair, round tortoiseshell glasses, "
          "moss green knitted vest over a white blouse, the strap of a plain canvas tote bag on her shoulder",
  "jules": "Jules, a 31-year-old adult Korean man, street musician, medium-length tousled dark hair, light stubble, rust "
           "brown corduroy jacket over a black t-shirt, the strap of an acoustic guitar across the chest",
  "dana": "Dana, a 38-year-old adult Korean woman, busy corporate manager, sleek black chin-length bob, sand-coloured "
          "tailored blazer over a black top, small pearl earrings, holding a smartphone",
 },
 "bangkok": {
  "maya": "Maya, a 24-year-old adult Thai woman from Bangkok, lifestyle influencer, long wavy dark brown hair with a side part, "
          "light tan skin, loose mango yellow linen shirt over a plain white t-shirt, small gold hoop earrings",
  "theo": "Theo, a 27-year-old adult Thai man, specialty coffee barista, short black textured hair, thin moustache, tan skin, "
          "plain white t-shirt under a denim apron",
  "ray":  "Ray, a 58-year-old Thai man, veteran Bangkok taxi driver, short grey hair, clean-shaven warm tan face with laugh "
          "lines, plain sky blue short-sleeved collared shirt, a plain wristwatch",
  "iris": "Iris, a 29-year-old adult Thai woman, bookworm, long straight black hair in a low ponytail, tan skin, large round "
          "thin-framed glasses, sage green cotton blouse, the strap of a plain canvas tote bag on her shoulder",
  "jules": "Jules, a 31-year-old adult Thai man, street musician, black hair in a small bun, light goatee, tan skin, loose "
           "indigo cotton shirt with rolled sleeves, the strap of an acoustic guitar across the chest",
  "dana": "Dana, a 38-year-old adult Thai woman, busy corporate manager, shoulder-length straight dark brown hair, light tan "
          "skin, tailored emerald green blazer over a cream blouse, small gold stud earrings, holding a smartphone",
 },
 "sydney": {
  "maya": "Maya, a 24-year-old adult Australian woman from Sydney, lifestyle influencer, long sun-bleached blonde wavy hair, "
          "light freckles, oversized white linen shirt over a pale blue t-shirt, sunglasses pushed up on her head",
  "theo": "Theo, a 27-year-old adult Australian man of Greek descent, specialty coffee barista, curly dark brown hair, short "
          "trimmed beard, olive skin, plain charcoal t-shirt under a tan canvas apron",
  "ray":  "Ray, a 58-year-old Australian man, veteran Sydney taxi driver, short white hair, short white beard, sun-weathered "
          "friendly face, navy blue polo shirt without any print, a plain wristwatch",
  "iris": "Iris, a 29-year-old adult Australian woman of Vietnamese descent, bookworm, straight black hair with a fringe in a "
          "loose bun, round gold-framed glasses, mustard knitted jumper, the strap of a plain canvas tote bag on her shoulder",
  "jules": "Jules, a 31-year-old adult Australian man of Samoan descent, street musician, curly black hair tied back, short "
           "beard, brown skin, open green flannel shirt over a white t-shirt, the strap of an acoustic guitar across the chest",
  "dana": "Dana, a 38-year-old adult Australian woman, busy corporate manager, auburn shoulder-length hair, fair skin, "
          "tailored navy blazer over a white blouse, small silver earrings, holding a smartphone",
 },
 "mumbai": {
  "maya": "Maya, a 24-year-old adult Indian woman from Mumbai, lifestyle influencer, long wavy black hair, warm brown skin, "
          "short denim jacket over a plain coral kurta-style top, small silver jhumka earrings",
  "theo": "Theo, a 27-year-old adult Indian man, specialty coffee barista, wavy black hair, neat short beard, brown skin, "
          "plain off-white t-shirt under a dark teal canvas apron",
  "ray":  "Ray, a 58-year-old Indian man, veteran Mumbai taxi driver, short grey hair, thick grey moustache, warm brown face "
          "with laugh lines, plain khaki short-sleeved collared shirt, reading glasses in the chest pocket",
  "iris": "Iris, a 29-year-old adult Indian woman, bookworm, long black hair in a loose side braid, brown skin, round "
          "black-framed glasses, indigo block-print cotton kurta, the strap of a plain canvas tote bag on her shoulder",
  "jules": "Jules, a 31-year-old adult Indian man, street musician, shoulder-length curly black hair, light stubble, brown "
           "skin, loose olive cotton shirt over a white t-shirt, the strap of an acoustic guitar across the chest",
  "dana": "Dana, a 38-year-old adult Indian woman, busy corporate manager, sleek straight black hair in a low bun, brown "
          "skin, tailored maroon blazer over an ivory silk blouse, small gold stud earrings, holding a smartphone",
 },
})
SEED0.update({"seoul": 4161, "bangkok": 4261, "sydney": 4361, "mumbai": 4461})
NEG_CITY.update({
 "seoul": ", hanbok, conical hat, school uniform, military uniform, idol stage costume, badge, pin, flag, taxi sign, roof sign, "
          "car, frame, border, card",
 "bangkok": ", conical hat, farmer hat, monk robe, dancer costume, military uniform, royal emblem, amulet, yellow royal shirt, "
            "football jersey, badge, pin, flag, taxi sign, roof sign, car, frame, border, card",
 "sydney": ", cork hat, akubra hat, slouch hat, rugby jersey, cricket cap, aboriginal body paint, dot painting, tribal tattoo, "
           "surfer bare chest, badge, pin, flag, taxi sign, roof sign, car, frame, border, card",
 "mumbai": ", turban, bindi, tilak, sadhu, sari dancer costume, bollywood costume, cricket jersey, saffron scarf, party scarf, "
           "badge, pin, flag, taxi sign, roof sign, car, frame, border, card, crop top, bare midriff"})
FAST = {"seoul", "bangkok", "sydney", "mumbai"}  # 8 steps, cfg 2.5 with Qwen-Image-Lightning (run_board.py keys)
# --- end of M30 art batch 1 ---

# --- M30 art 2: cairo, mexicocity, miami (L40S, batch art7) ---
# Rendered with steps 8, cfg 2.5 and lora Qwen-Image-Lightning-8steps-V2.0-bf16.safetensors added to each job.
NPC["cairo"] = {
 "maya": "Maya, a 24-year-old adult Egyptian woman from Cairo, lifestyle influencer, long curly dark brown hair worn "
         "loose, warm light brown skin, dark eyes, oversized sand-coloured linen shirt over a plain white t-shirt, "
         "small gold hoop earrings, holding a smartphone",
 "theo": "Theo, a 27-year-old adult Egyptian man, specialty coffee barista, short black curly hair, neatly trimmed short "
         "beard, light brown skin, thin round metal glasses, plain teal green t-shirt under a brown canvas apron",
 "ray": "Ray, a 58-year-old Egyptian man, veteran Cairo taxi driver, short grey hair, neat grey moustache, warm weathered "
        "brown face with laugh lines, short-sleeved checked shirt in beige and blue, a plain wristwatch",
 "iris": "Iris, a 29-year-old adult Egyptian woman, bookworm, wearing a soft olive green hijab neatly wrapped, warm light "
         "brown skin, large round tortoiseshell glasses, loose cream long-sleeved blouse, the strap of a plain canvas "
         "tote bag on her shoulder",
 "jules": "Jules, a 31-year-old adult Egyptian man, street musician, medium-length wavy black hair, light stubble, brown "
          "skin, open dark ochre overshirt over a plain white t-shirt, the strap of an oud lute across the chest",
 "dana": "Dana, a 38-year-old adult Egyptian woman, busy corporate manager, sleek shoulder-length straight black hair, "
         "olive skin, tailored deep blue-green blazer over an ivory blouse, small gold stud earrings, holding a "
         "smartphone",
}
NPC["mexicocity"] = {
 "maya": "Maya, a 24-year-old adult Mexican woman from Mexico City, lifestyle influencer, long straight dark brown hair "
         "with a middle part, warm brown skin, oversized vivid pink linen shirt over a plain white t-shirt, small silver "
         "hoop earrings, holding a smartphone",
 "theo": "Theo, a 27-year-old adult Mexican man, specialty coffee barista, thick wavy black hair pushed back, short neat "
         "beard, light brown skin, thin black round glasses, plain mustard t-shirt under a dark grey canvas apron",
 "ray": "Ray, a 58-year-old Mexican man, veteran Mexico City taxi driver, short grey hair combed back, grey moustache, "
        "warm weathered brown face with laugh lines, light blue collared shirt under a maroon knitted vest, a plain "
        "wristwatch",
 "iris": "Iris, a 29-year-old adult Mexican woman, bookworm, shoulder-length wavy black hair with a fringe, medium brown "
         "skin, large clear-framed glasses, soft marigold cardigan over a white blouse, the strap of a plain canvas tote "
         "bag on her shoulder",
 "jules": "Jules, a 31-year-old adult Mexican man, street musician, chin-length dark hair tucked behind the ears, light "
          "stubble, light brown skin, faded denim jacket over a plain dark green t-shirt, the strap of an acoustic guitar "
          "across the chest",
 "dana": "Dana, a 38-year-old adult Mexican woman, busy corporate manager, dark brown hair in a sleek low bun, olive skin, "
         "tailored burgundy blazer over a cream blouse, small pearl stud earrings, holding a smartphone",
}
NPC["miami"] = {
 "maya": "Maya, a 24-year-old adult Cuban American woman from Miami, lifestyle influencer, long honey brown wavy hair, "
         "tanned skin, oversized pastel aquamarine linen shirt buttoned over a plain white t-shirt, small gold hoop "
         "earrings, sunglasses pushed up on her head, holding a smartphone",
 "theo": "Theo, a 27-year-old adult Haitian American man from Miami, specialty coffee barista, short black twisted curls, "
         "neat short beard, dark brown skin, plain coral t-shirt under a sand-coloured canvas apron",
 "ray": "Ray, a 58-year-old adult American man from Miami, veteran taxi driver, short white hair, clean-shaven, tanned "
        "weathered kind face with crow's feet, short-sleeved pale yellow button-up shirt with a simple palm leaf pattern, "
        "a plain wristwatch",
 "iris": "Iris, a 29-year-old adult Black American woman from Miami, bookworm, natural curly black hair in a high puff, "
         "brown skin, round gold-framed glasses, loose mint green blouse, the strap of a plain canvas tote bag on her "
         "shoulder",
 "jules": "Jules, a 31-year-old adult Colombian American man from Miami, street musician, medium-length dark curly hair, "
          "light stubble, tan skin, loose white linen shirt over a plain light grey t-shirt, the strap of an acoustic "
          "guitar across the chest",
 "dana": "Dana, a 38-year-old adult American woman of Latin descent from Miami, busy corporate manager, sleek straight "
         "blonde-brown shoulder-length hair, tailored white blazer over a flamingo pink blouse, small gold stud earrings, "
         "holding a smartphone",
}
SEED0.update({"cairo": 3061, "mexicocity": 3161, "miami": 3261})
NEG_CITY.update({
 "cairo": ", niqab, burqa, face veil, turban, fez, pharaoh costume, headdress, galabeya, prayer beads, military uniform, flag, "
          "badge, football jersey, club crest, taxi sign, roof sign, car",
 "mexicocity": ", sombrero, poncho, serape, mariachi suit, wrestling mask, skull makeup, flower crown, football jersey, club "
               "crest, flag, badge, taxi sign, roof sign, car",
 "miami": ", bikini, swimwear, bare midriff, crop top, cigar, baseball jersey, basketball jersey, cap with logo, flag, badge, "
          "taxi sign, roof sign, car",
})
# --- end of cairo, mexicocity, miami ---

IDS = ["maya", "theo", "ray", "iris", "jules", "dana"]
out = []


def job(name, w, h, seed, prompt, neg=NEG):
    out.append({"name": name, "w": w, "h": h, "seed": seed, "model": "qwen", "prompt": prompt, "neg": neg})


def person(city, nid):
    desc, seed = NPC[city][nid], SEED0[city] + IDS.index(nid)
    for ex, ed in EXPR.items():
        job(f"npc/{city}/{nid}_{ex}", 1024, 1024, seed,
            f"head and shoulders portrait of {desc}, {ed}, facing the viewer, centered, "
            f"plain flat light grey background. {STYLE}. {NOTXT}.", NEG + NEG_CITY.get(city, ""))
    job(f"npc/{city}/{nid}_bust", 768, 1280, seed,
        f"waist-up character card of {desc}, {EXPR['happy']}, confident pose, centered, "
        f"plain flat light grey background. {STYLE}. {NOTXT}.", NEG + NEG_CITY.get(city, ""))


mode = sys.argv[1]
if mode == "fix-m30":  # Ray's bust in Sydney had a taxi roof sign with letters: no profession in the prompt, a new seed
    d = NPC["sydney"]["ray"].replace("veteran Sydney taxi driver, ", "") + ", both hands in his pockets"
    for s in (4376, 4386):
        job(f"npc/sydney_fix/ray_bust_s{s}", 768, 1280, s,
            f"waist-up character card of {d}, {EXPR['happy']}, confident pose, centered, nothing else in the picture, "
            f"plain flat light grey background edge to edge. {STYLE}. {NOTXT}.",
            NEG + NEG_CITY["sydney"] + ", taxi, yellow sign, steering wheel")
    for j in out:
        j.update(steps=8, cfg=2.5, lora="Qwen-Image-Lightning-8steps-V2.0-bf16.safetensors")
        print(json.dumps(j))
    sys.exit()
if mode == "fix-rio":  # rio-npc oprava (stejné seedy): bust Mayi s odhaleným břichem, cedule taxi s nápisem u Raye
    d = NPC["rio"]["maya"].replace("coral tank top", "long coral tank top tucked into high-waisted light trousers")
    job("npc/rio/maya_bust", 768, 1280, SEED0["rio"],
        f"waist-up character card of {d}, {EXPR['happy']}, confident pose, centered, "
        f"plain flat light grey background. {STYLE}. {NOTXT}.", NEG + NEG_CITY["rio"] + ", crop top, bare midriff, navel")
    job("npc/rio/ray_happy", 1024, 1024, SEED0["rio"] + IDS.index("ray"),
        f"head and shoulders portrait of {NPC['rio']['ray']}, {EXPR['happy']}, facing the viewer, centered, nothing "
        f"else in the picture, plain flat light grey background. {STYLE}. {NOTXT}.",
        NEG + NEG_CITY["rio"] + ", taxi sign, roof sign, car")
    for j in out:
        print(json.dumps(j))
    sys.exit()
if mode == "fix-cities8b":  # cities8-npc review of b4: Maya's bust in Buenos Aires with a bare midriff, Ray's
    # bust with a taxi roof sign with letters. Same seeds.
    d = NPC["buenosaires"]["maya"] + ", top tucked into high-waisted trousers, midriff covered"
    job("npc/buenosaires/maya_bust", 768, 1280, SEED0["buenosaires"],
        f"waist-up character card of {d}, {EXPR['happy']}, confident pose, centered, "
        f"plain flat light grey background. {STYLE}. {NOTXT}.",
        NEG + NEG_CITY.get("buenosaires", "") + ", crop top, bare midriff, navel")
    job("npc/buenosaires/ray_bust", 768, 1280, SEED0["buenosaires"] + IDS.index("ray"),
        f"waist-up character card of {NPC['buenosaires']['ray']}, {EXPR['happy']}, confident pose, centered, nothing "
        f"else in the picture, plain flat light grey background edge to edge. {STYLE}. {NOTXT}.",
        NEG + NEG_CITY.get("buenosaires", "") + ", taxi sign, roof sign, car")
    for j in out:
        print(json.dumps(j))
    sys.exit()
if mode == "fix-cities8":  # cities8-npc review: Ray's taxi roof sign with letters (Havana 3x, London annoyed),
    # Jules' bust in Rome drawn inside a card frame. Same seeds, nothing else in the picture.
    for city, nid, ex in (("havana", "ray", "happy"), ("havana", "ray", "neutral"), ("havana", "ray", "bust"),
                          ("london", "ray", "annoyed"), ("rome", "jules", "bust")):
        desc, seed = NPC[city][nid], SEED0[city] + IDS.index(nid)
        neg = NEG + NEG_CITY.get(city, "") + ", taxi sign, roof sign, car, steering wheel, frame, border, card"
        if ex == "bust":
            job(f"npc/{city}/{nid}_bust", 768, 1280, seed,
                f"waist-up character card of {desc}, {EXPR['happy']}, confident pose, centered, nothing else in the "
                f"picture, plain flat light grey background edge to edge. {STYLE}. {NOTXT}.", neg)
        else:
            job(f"npc/{city}/{nid}_{ex}", 1024, 1024, seed,
                f"head and shoulders portrait of {desc}, {EXPR[ex]}, facing the viewer, centered, nothing else in "
                f"the picture, plain flat light grey background. {STYLE}. {NOTXT}.", neg)
    for j in out:
        print(json.dumps(j))
    sys.exit()
for city in sys.argv[2:] or NPC:
    for nid in (["maya"] if mode == "style" else IDS):
        person(city, nid)
for j in out:
    if j["name"].split("/")[1] in FAST:
        j.update(steps=8, cfg=2.5, lora="Qwen-Image-Lightning-8steps-V2.0-bf16.safetensors")
    print(json.dumps(j))
