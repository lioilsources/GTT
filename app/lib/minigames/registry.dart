import 'package:mg_api/mg_api.dart';
import 'package:mg_balik/mg_balik.dart';
import 'package:mg_bowling/mg_bowling.dart';
import 'package:mg_cara/mg_cara.dart';
import 'package:mg_carrom/mg_carrom.dart';
import 'package:mg_cihly/mg_cihly.dart';
import 'package:mg_congklak/mg_congklak.dart';
import 'package:mg_loteria/mg_loteria.dart';
import 'package:mg_ctyri/mg_ctyri.dart';
import 'package:mg_dama/mg_dama.dart';
import 'package:mg_desetitisic/mg_desetitisic.dart';
import 'package:mg_dondurma/mg_dondurma.dart';
import 'package:mg_futevolei/mg_futevolei.dart';
import 'package:mg_domino/mg_domino.dart';
import 'package:mg_doubledutch/mg_doubledutch.dart';
import 'package:mg_durak/mg_durak.dart';
import 'package:mg_okey/mg_okey.dart';
import 'package:mg_daruma/mg_daruma.dart';
import 'package:mg_dragonboat/mg_dragonboat.dart';
import 'package:mg_kendama/mg_kendama.dart';
import 'package:mg_shogi/mg_shogi.dart';
import 'package:mg_botao/mg_botao.dart';
import 'package:mg_mahjong/mg_mahjong.dart';
import 'package:mg_xiangqi/mg_xiangqi.dart';
import 'package:mg_makruk/mg_makruk.dart';
import 'package:mg_yutnori/mg_yutnori.dart';
import 'package:mg_tawla/mg_tawla.dart';
import 'package:mg_kriket/mg_kriket.dart';
import 'package:mg_gorodki/mg_gorodki.dart';
import 'package:mg_sachy/mg_sachy.dart';
import 'package:mg_had/mg_had.dart';
import 'package:mg_hokej/mg_hokej.dart';
import 'package:mg_kostky/mg_kostky.dart';
import 'package:mg_koulena/mg_koulena.dart';
import 'package:mg_krtek/mg_krtek.dart';
import 'package:mg_kulecnik/mg_kulecnik.dart';
import 'package:mg_kulicky/mg_kulicky.dart';
import 'package:mg_kviz/mg_kviz.dart';
import 'package:mg_lode/mg_lode.dart';
import 'package:mg_minigolf/mg_minigolf.dart';
import 'package:mg_mlyn/mg_mlyn.dart';
import 'package:mg_nard/mg_nard.dart';
import 'package:mg_nohejbal/mg_nohejbal.dart';
import 'package:mg_oko/mg_oko.dart';
import 'package:mg_petanque/mg_petanque.dart';
import 'package:mg_pipa/mg_pipa.dart';
import 'package:mg_piskvorky/mg_piskvorky.dart';
import 'package:mg_posuvne/mg_posuvne.dart';
import 'package:mg_prase/mg_prase.dart';
import 'package:mg_prsi/mg_prsi.dart';
import 'package:mg_reversi/mg_reversi.dart';
import 'package:mg_scopa/mg_scopa.dart';
import 'package:mg_sipky/mg_sipky.dart';
import 'package:mg_sirky/mg_sirky.dart';
import 'package:mg_skat/mg_skat.dart';
import 'package:mg_snooker/mg_snooker.dart';
import 'package:mg_srdce/mg_srdce.dart';
import 'package:mg_stickball/mg_stickball.dart';
import 'package:mg_strelnice/mg_strelnice.dart';
import 'package:mg_truco/mg_truco.dart';
import 'package:shared_gen/shared_gen.dart';

import '../taxi/taxi_hud.dart' show TaxiGame;
import 'world_hud.dart' show WorldCardGame;

/// Minigames this client implements; the Gallery greys out the rest.
const Map<MinigameId, Minigame> minigames = {
  MinigameId.sirky: SirkyGame(),
  MinigameId.oko: OkoGame(),
  MinigameId.dama: DamaGame(),
  MinigameId.desetitisic: DesetitisicGame(),
  MinigameId.sipky: SipkyGame(),
  MinigameId.strelnice: StrelniceGame(),
  MinigameId.koulena: KoulenaGame(),
  MinigameId.kulicky: KulickyGame(),
  MinigameId.cara: CaraGame(),
  MinigameId.nohejbal: NohejbalGame(),
  // M2-S9 batch A (board, puzzle).
  MinigameId.piskvorky: PiskvorkyGame(),
  MinigameId.ctyri: CtyriGame(),
  MinigameId.mlyn: MlynGame(),
  MinigameId.reversi: ReversiGame(),
  MinigameId.lode: LodeGame(),
  MinigameId.posuvne: PosuvneGame(),
  MinigameId.kviz: KvizGame(),
  // M2-S9 batch B (cards, dice).
  MinigameId.prsi: PrsiGame(),
  MinigameId.srdce: SrdceGame(),
  MinigameId.kostky: KostkyGame(),
  MinigameId.prase: PraseGame(),
  // M2-S9 batch C (physics, arcade).
  MinigameId.kulecnik: KulecnikGame(),
  MinigameId.bowling: BowlingGame(),
  MinigameId.minigolf: MinigolfGame(),
  MinigameId.had: HadGame(),
  MinigameId.cihly: CihlyGame(),
  MinigameId.krtek: KrtekGame(),
  MinigameId.hokej: HokejGame(),
  // World minigame: the Gallery card starts the shift in the city (specs/minigames/taxi.md).
  MinigameId.taxi: TaxiGame(),
  // M2-S9 batch D: world minigames in the player's own car (specs/minigames/drift.md, sprint.md).
  MinigameId.drift: WorldCardGame(MinigameId.drift, MessageKey.driftGallery, MessageKey.driftGalleryGo),
  MinigameId.sprint: WorldCardGame(MinigameId.sprint, MessageKey.sprintGallery, MessageKey.sprintGalleryGo),
  // NYC local games (specs/minigames/stickball.md, doubledutch.md).
  MinigameId.stickball: StickballGame(),
  MinigameId.doubledutch: DoubledutchGame(),
  // Moscow local games (specs/minigames/sachy.md, gorodki.md, durak.md).
  MinigameId.sachy: SachyGame(),
  MinigameId.gorodki: GorodkiGame(),
  MinigameId.durak: DurakGame(),
  // Istanbul local games (specs/minigames/balik.md, dondurma.md, okey.md).
  MinigameId.balik: BalikGame(),
  MinigameId.dondurma: DondurmaGame(),
  MinigameId.okey: OkeyGame(),
  // Tokyo local games (specs/minigames/daruma.md, kendama.md, shogi.md).
  MinigameId.daruma: DarumaGame(),
  MinigameId.kendama: KendamaGame(),
  MinigameId.shogi: ShogiGame(),
  // Rio local game (specs/minigames/botao.md).
  MinigameId.botao: BotaoGame(),
  // Hong Kong local games (specs/minigames/dragonboat.md, mahjong.md, xiangqi.md).
  MinigameId.dragonboat: DragonboatGame(),
  MinigameId.mahjong: MahjongGame(),
  MinigameId.xiangqi: XiangqiGame(),
  // Rio local games (specs/minigames/futevolei.md, pipa.md).
  MinigameId.futevolei: FutevoleiGame(),
  MinigameId.pipa: PipaGame(),
  // Havana, Berlin and Buenos Aires local games (specs/minigames/domino.md, skat.md, truco.md).
  MinigameId.domino: DominoGame(),
  MinigameId.skat: SkatGame(),
  MinigameId.truco: TrucoGame(),
  // Paris and London local games (specs/minigames/petanque.md, snooker.md).
  MinigameId.petanque: PetanqueGame(),
  MinigameId.snooker: SnookerGame(),
  // Rome, Tehran and Jakarta local games (specs/minigames/scopa.md, nard.md, congklak.md).
  MinigameId.scopa: ScopaGame(),
  MinigameId.nard: NardGame(),
  MinigameId.congklak: CongklakGame(),
  // Mexico City local game (specs/minigames/loteria.md).
  MinigameId.loteria: LoteriaGame(),
  // Seoul local game (specs/minigames/yutnori.md).
  MinigameId.yutnori: YutnoriGame(),
  // Bangkok local game (specs/minigames/makruk.md).
  MinigameId.makruk: MakrukGame(),
  // Cairo local game (specs/minigames/tawla.md).
  MinigameId.tawla: TawlaGame(),
  // Mumbai local game (specs/minigames/carrom.md).
  MinigameId.carrom: CarromGame(),
  // Sydney local game (specs/minigames/kriket.md).
  MinigameId.kriket: KriketGame(),
};
