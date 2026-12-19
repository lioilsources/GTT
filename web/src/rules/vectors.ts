import { replay } from '../minigames/rules';
import { SirkyRules } from '../minigames/sirky/rules';
import { OkoRules } from '../minigames/oko/rules';
import { DamaRules } from '../minigames/dama/rules';
import { DesetitisicRules } from '../minigames/desetitisic/rules';
import { SipkyRules } from '../minigames/sipky/rules';
import { KoulenaRules } from '../minigames/koulena/rules';
import { StrelniceRules } from '../minigames/strelnice/rules';
import { TaxiRules } from '../minigames/taxi/rules';
import { KulickyRules } from '../minigames/kulicky/rules';
import { CaraRules } from '../minigames/cara/rules';
import { NohejbalRules } from '../minigames/nohejbal/rules';
import { PiskvorkyRules } from '../minigames/piskvorky/rules';
import { CtyriRules } from '../minigames/ctyri/rules';
import { MlynRules } from '../minigames/mlyn/rules';
import { ReversiRules } from '../minigames/reversi/rules';
import { LodeRules } from '../minigames/lode/rules';
import { PosuvneRules } from '../minigames/posuvne/rules';
import { KvizRules } from '../minigames/kviz/rules';
import { PrsiRules } from '../minigames/prsi/rules';
import { SrdceRules } from '../minigames/srdce/rules';
import { KostkyRules } from '../minigames/kostky/rules';
import { PraseRules } from '../minigames/prase/rules';
import { KulecnikRules } from '../minigames/kulecnik/rules';
import { BowlingRules } from '../minigames/bowling/rules';
import { MinigolfRules } from '../minigames/minigolf/rules';
import { HadRules } from '../minigames/had/rules';
import { CihlyRules } from '../minigames/cihly/rules';
import { KrtekRules } from '../minigames/krtek/rules';
import { HokejRules } from '../minigames/hokej/rules';
import { DriftRules } from '../minigames/drift/rules';
import { SprintRules } from '../minigames/sprint/rules';
import { StickballRules } from '../minigames/stickball/rules';
import { DoubledutchRules } from '../minigames/doubledutch/rules';
import { SachyRules } from '../minigames/sachy/rules';
import { GorodkiRules } from '../minigames/gorodki/rules';
import { BalikRules } from '../minigames/balik/rules';
import { DondurmaRules } from '../minigames/dondurma/rules';
import { FutevoleiRules } from '../minigames/futevolei/rules';
import { PipaRules } from '../minigames/pipa/rules';
import { DurakRules } from '../minigames/durak/rules';
import { OkeyRules } from '../minigames/okey/rules';
import { DarumaRules } from '../minigames/daruma/rules';
import { KendamaRules } from '../minigames/kendama/rules';
import { DragonboatRules } from '../minigames/dragonboat/rules';
import { ShogiRules } from '../minigames/shogi/rules';
import { BotaoRules } from '../minigames/botao/rules';
import { MahjongRules } from '../minigames/mahjong/rules';
import { XiangqiRules } from '../minigames/xiangqi/rules';
import { MakrukRules } from '../minigames/makruk/rules';
import { DominoRules } from '../minigames/domino/rules';
import { SkatRules } from '../minigames/skat/rules';
import { TrucoRules } from '../minigames/truco/rules';
import { PetanqueRules } from '../minigames/petanque/rules';
import { SnookerRules } from '../minigames/snooker/rules';
import { ScopaRules } from '../minigames/scopa/rules';
import { NardRules } from '../minigames/nard/rules';
import { TawlaRules } from '../minigames/tawla/rules';
import { CongklakRules } from '../minigames/congklak/rules';
import { LoteriaRules } from '../minigames/loteria/rules';
import { YutnoriRules } from '../minigames/yutnori/rules';
import { CarromRules } from '../minigames/carrom/rules';
import { KriketRules } from '../minigames/kriket/rules';
import { RouteRules } from '../drive/gps';
import { drawStyle, ramSeed } from '../drive/ramState';
import { FeedRules } from '../phone/feed';
import { PassportRules } from '../passport/rules';
import { DialogueRules } from '../dialogue/rules';
import { CarsRules } from '../cars/rules';
import { PoliceRules } from '../police/rules';
import { BoothsRules } from '../booths/rules';
import { EconomyRules } from '../loop/economy';
import { SaveRules } from '../loop/save';
import { TravelRules } from '../travel/rules';
import { PhotoRules } from '../photo/rules';
import { ShopsRules } from '../shops/rules';
import { WeatherRules } from '../weather/rules';
import { GarageRules } from '../garage/rules';
import { UturnRules } from '../drive/uturn';
import { RadioRules } from '../radio/rules';
import { RadioTalkRules } from '../radio/talk';
import { AudioRules } from '../audio/rules';
import { GamepadRules } from '../gamepad/rules';
import { Prng } from './prng';
import { coopReplayer } from '../coop/rules';
import { raceReplay } from '../race/rules';
import { racecupsReplay } from '../race/trophies';

/** One step of a P0 vector: an action and the state after it (DUALSTACK 5.4). */
export interface VectorStep {
  action: Record<string, unknown>;
  state: Record<string, unknown>;
}

export interface VectorCase {
  name: string;
  config: Record<string, unknown>;
  seed: number;
  steps: VectorStep[];
  result: unknown;
}

export interface VectorFile {
  module: string;
  specVersion: number;
  cases: VectorCase[];
}

/** Replays a case and returns the states this client produces, one per step. */
export type Replayer = (c: VectorCase) => Array<Record<string, unknown>>;

type AnyRules = Parameters<typeof replay>[0];

/** Minigame rules modules by vector module id (specs/minigames/README.md "Vektory"). */
export const rulesModules: Record<string, () => AnyRules> = {
  route: () => new RouteRules() as unknown as AnyRules,
  feed: () => new FeedRules() as unknown as AnyRules,
  sirky: () => new SirkyRules() as unknown as AnyRules,
  oko: () => new OkoRules() as unknown as AnyRules,
  dama: () => new DamaRules() as unknown as AnyRules,
  desetitisic: () => new DesetitisicRules() as unknown as AnyRules,
  sipky: () => new SipkyRules() as unknown as AnyRules,
  koulena: () => new KoulenaRules() as unknown as AnyRules,
  strelnice: () => new StrelniceRules() as unknown as AnyRules,
  taxi: () => new TaxiRules() as unknown as AnyRules,
  kulicky: () => new KulickyRules() as unknown as AnyRules,
  cara: () => new CaraRules() as unknown as AnyRules,
  nohejbal: () => new NohejbalRules() as unknown as AnyRules,
  piskvorky: () => new PiskvorkyRules() as unknown as AnyRules,
  ctyri: () => new CtyriRules() as unknown as AnyRules,
  mlyn: () => new MlynRules() as unknown as AnyRules,
  reversi: () => new ReversiRules() as unknown as AnyRules,
  lode: () => new LodeRules() as unknown as AnyRules,
  posuvne: () => new PosuvneRules() as unknown as AnyRules,
  kviz: () => new KvizRules() as unknown as AnyRules,
  prsi: () => new PrsiRules() as unknown as AnyRules,
  srdce: () => new SrdceRules() as unknown as AnyRules,
  kostky: () => new KostkyRules() as unknown as AnyRules,
  prase: () => new PraseRules() as unknown as AnyRules,
  kulecnik: () => new KulecnikRules() as unknown as AnyRules,
  bowling: () => new BowlingRules() as unknown as AnyRules,
  minigolf: () => new MinigolfRules() as unknown as AnyRules,
  had: () => new HadRules() as unknown as AnyRules,
  cihly: () => new CihlyRules() as unknown as AnyRules,
  krtek: () => new KrtekRules() as unknown as AnyRules,
  hokej: () => new HokejRules() as unknown as AnyRules,
  drift: () => new DriftRules() as unknown as AnyRules,
  sprint: () => new SprintRules() as unknown as AnyRules,
  stickball: () => new StickballRules() as unknown as AnyRules,
  doubledutch: () => new DoubledutchRules() as unknown as AnyRules,
  sachy: () => new SachyRules() as unknown as AnyRules,
  gorodki: () => new GorodkiRules() as unknown as AnyRules,
  durak: () => new DurakRules() as unknown as AnyRules,
  balik: () => new BalikRules() as unknown as AnyRules,
  dondurma: () => new DondurmaRules() as unknown as AnyRules,
  futevolei: () => new FutevoleiRules() as unknown as AnyRules,
  pipa: () => new PipaRules() as unknown as AnyRules,
  okey: () => new OkeyRules() as unknown as AnyRules,
  daruma: () => new DarumaRules() as unknown as AnyRules,
  kendama: () => new KendamaRules() as unknown as AnyRules,
  dragonboat: () => new DragonboatRules() as unknown as AnyRules,
  shogi: () => new ShogiRules() as unknown as AnyRules,
  botao: () => new BotaoRules() as unknown as AnyRules,
  mahjong: () => new MahjongRules() as unknown as AnyRules,
  xiangqi: () => new XiangqiRules() as unknown as AnyRules,
  domino: () => new DominoRules() as unknown as AnyRules,
  skat: () => new SkatRules() as unknown as AnyRules,
  truco: () => new TrucoRules() as unknown as AnyRules,
  petanque: () => new PetanqueRules() as unknown as AnyRules,
  snooker: () => new SnookerRules() as unknown as AnyRules,
  scopa: () => new ScopaRules() as unknown as AnyRules,
  nard: () => new NardRules() as unknown as AnyRules,
  congklak: () => new CongklakRules() as unknown as AnyRules,
  loteria: () => new LoteriaRules() as unknown as AnyRules,
  yutnori: () => new YutnoriRules() as unknown as AnyRules,
  makruk: () => new MakrukRules() as unknown as AnyRules,
  tawla: () => new TawlaRules() as unknown as AnyRules,
  carrom: () => new CarromRules() as unknown as AnyRules,
  kriket: () => new KriketRules() as unknown as AnyRules,
  passport: () => new PassportRules() as unknown as AnyRules,
  dialogue: () => new DialogueRules() as unknown as AnyRules,
  cars: () => new CarsRules() as unknown as AnyRules,
  police: () => new PoliceRules() as unknown as AnyRules,
  booths: () => new BoothsRules() as unknown as AnyRules,
  economy: () => new EconomyRules() as unknown as AnyRules,
  save: () => new SaveRules() as unknown as AnyRules,
  travel: () => new TravelRules() as unknown as AnyRules,
  photo: () => new PhotoRules() as unknown as AnyRules,
  shops: () => new ShopsRules() as unknown as AnyRules,
  weather: () => new WeatherRules() as unknown as AnyRules,
  garage: () => new GarageRules() as unknown as AnyRules,
  drive: () => new UturnRules() as unknown as AnyRules,
  radio: () => new RadioRules() as unknown as AnyRules,
  radiotalk: () => new RadioTalkRules() as unknown as AnyRules,
  audio: () => new AudioRules() as unknown as AnyRules,
  gamepad: () => new GamepadRules() as unknown as AnyRules,
};

/** Final result of a rules case (compared with case.result). */
export function replayResult(module: string, c: VectorCase): unknown {
  const make = rulesModules[module];
  return make ? replay(make(), c).result : undefined;
}

const rulesReplayer = (make: () => AnyRules): Replayer => (c) =>
  replay(make(), c).states as unknown as Array<Record<string, unknown>>;

export const replayers: Record<string, Replayer> = {
  ...Object.fromEntries(Object.entries(rulesModules).map(([k, make]) => [k, rulesReplayer(make)])),
  // Spolu (specs/coop.md): queries, not a rules module.
  coop: (c) => coopReplayer(c),
  // Races (specs/race.md): actions answer with the state, queries with their answer.
  race: (c) => raceReplay(c),
  // Race trophies (specs/racecups.md): the summary query, one answer per step.
  racecups: (c) => racecupsReplay(c),
  // Tank style draw (specs/ram.md): one draw per action {id, tick}.
  ram: (c) => {
    const w = (c.config as { weights: [number, number, number] }).weights;
    return c.steps.map(({ action }) => ({ ...drawStyle(ramSeed(action['id'] as number, action['tick'] as number), w) }));
  },
  prng: (c) => {
    const r = new Prng(c.seed);
    return c.steps.map(({ action }) => {
      switch (action['op']) {
        case 'nextU32':
          return { value: r.nextU32(), x: r.state };
        case 'nextInt':
          return { value: r.nextInt(action['n'] as number), x: r.state };
        case 'shuffle':
          return { value: r.shuffle([...(action['items'] as number[])]), x: r.state };
        default:
          throw new Error(`prng: unknown op ${String(action['op'])}`);
      }
    });
  },
};

/** Canonical JSON (sorted keys) so state comparison never depends on key order. */
export function canonical(v: unknown): string {
  if (Array.isArray(v)) return `[${v.map(canonical).join(',')}]`;
  if (v !== null && typeof v === 'object') {
    const o = v as Record<string, unknown>;
    return `{${Object.keys(o)
      .sort()
      .map((k) => `${JSON.stringify(k)}:${canonical(o[k])}`)
      .join(',')}}`;
  }
  return JSON.stringify(v);
}
