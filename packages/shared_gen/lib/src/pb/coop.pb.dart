// This is a generated file - do not edit.
//
// Generated from coop.proto.

// @dart = 3.3

// ignore_for_file: annotate_overrides, camel_case_types, comment_references
// ignore_for_file: constant_identifier_names
// ignore_for_file: curly_braces_in_flow_control_structures
// ignore_for_file: deprecated_member_use_from_same_package, library_prefixes
// ignore_for_file: non_constant_identifier_names, prefer_relative_imports

import 'dart:core' as $core;

import 'package:fixnum/fixnum.dart' as $fixnum;
import 'package:protobuf/protobuf.dart' as $pb;

import 'coop.pbenum.dart';

export 'package:protobuf/protobuf.dart' show GeneratedMessageGenericExtensions;

export 'coop.pbenum.dart';

enum ClientMsg_Body {
  hello,
  join,
  pose,
  look,
  signal,
  ping,
  block,
  partyNew,
  rename,
  contact,
  contactsGet,
  partyLeave,
  where,
  result,
  boardGet,
  notePut,
  notesGet,
  noteThank,
  noteDel,
  tracePart,
  tracesGet,
  traceClear,
  matchNew,
  matchReady,
  matchProgress,
  matchDone,
  matchLeave,
  move,
  moveAck,
  meetShot,
  raceNew,
  raceJoin,
  raceReady,
  raceCp,
  raceLeave,
  raceDmg,
  raceHit,
  notSet
}

class ClientMsg extends $pb.GeneratedMessage {
  factory ClientMsg({
    Hello? hello,
    Join? join,
    Pose? pose,
    Look? look,
    Signal? signal,
    Ping? ping,
    Block? block,
    PartyNew? partyNew,
    Rename? rename,
    Contact? contact,
    ContactsGet? contactsGet,
    PartyLeave? partyLeave,
    Where? where,
    Result? result,
    BoardGet? boardGet,
    NotePut? notePut,
    NotesGet? notesGet,
    NoteThank? noteThank,
    NoteDel? noteDel,
    TracePart? tracePart,
    TracesGet? tracesGet,
    TraceClear? traceClear,
    MatchNew? matchNew,
    MatchReady? matchReady,
    MatchProgress? matchProgress,
    MatchDone? matchDone,
    MatchLeave? matchLeave,
    Move? move,
    MoveAck? moveAck,
    MeetShot? meetShot,
    RaceNew? raceNew,
    RaceJoin? raceJoin,
    RaceReady? raceReady,
    RaceCp? raceCp,
    RaceLeave? raceLeave,
    RaceDmg? raceDmg,
    RaceHit? raceHit,
  }) {
    final result$ = ClientMsg._();
    if (hello != null) result$.hello = hello;
    if (join != null) result$.join = join;
    if (pose != null) result$.pose = pose;
    if (look != null) result$.look = look;
    if (signal != null) result$.signal = signal;
    if (ping != null) result$.ping = ping;
    if (block != null) result$.block = block;
    if (partyNew != null) result$.partyNew = partyNew;
    if (rename != null) result$.rename = rename;
    if (contact != null) result$.contact = contact;
    if (contactsGet != null) result$.contactsGet = contactsGet;
    if (partyLeave != null) result$.partyLeave = partyLeave;
    if (where != null) result$.where = where;
    if (result != null) result$.result = result;
    if (boardGet != null) result$.boardGet = boardGet;
    if (notePut != null) result$.notePut = notePut;
    if (notesGet != null) result$.notesGet = notesGet;
    if (noteThank != null) result$.noteThank = noteThank;
    if (noteDel != null) result$.noteDel = noteDel;
    if (tracePart != null) result$.tracePart = tracePart;
    if (tracesGet != null) result$.tracesGet = tracesGet;
    if (traceClear != null) result$.traceClear = traceClear;
    if (matchNew != null) result$.matchNew = matchNew;
    if (matchReady != null) result$.matchReady = matchReady;
    if (matchProgress != null) result$.matchProgress = matchProgress;
    if (matchDone != null) result$.matchDone = matchDone;
    if (matchLeave != null) result$.matchLeave = matchLeave;
    if (move != null) result$.move = move;
    if (moveAck != null) result$.moveAck = moveAck;
    if (meetShot != null) result$.meetShot = meetShot;
    if (raceNew != null) result$.raceNew = raceNew;
    if (raceJoin != null) result$.raceJoin = raceJoin;
    if (raceReady != null) result$.raceReady = raceReady;
    if (raceCp != null) result$.raceCp = raceCp;
    if (raceLeave != null) result$.raceLeave = raceLeave;
    if (raceDmg != null) result$.raceDmg = raceDmg;
    if (raceHit != null) result$.raceHit = raceHit;
    return result$;
  }

  ClientMsg._();

  factory ClientMsg.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      ClientMsg()..mergeFromBuffer(data, registry);
  factory ClientMsg.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      ClientMsg()..mergeFromJson(json, registry);

  static const $core.Map<$core.int, ClientMsg_Body> _ClientMsg_BodyByTag = {
    1: ClientMsg_Body.hello,
    2: ClientMsg_Body.join,
    3: ClientMsg_Body.pose,
    4: ClientMsg_Body.look,
    5: ClientMsg_Body.signal,
    6: ClientMsg_Body.ping,
    7: ClientMsg_Body.block,
    8: ClientMsg_Body.partyNew,
    9: ClientMsg_Body.rename,
    10: ClientMsg_Body.contact,
    11: ClientMsg_Body.contactsGet,
    12: ClientMsg_Body.partyLeave,
    13: ClientMsg_Body.where,
    14: ClientMsg_Body.result,
    15: ClientMsg_Body.boardGet,
    16: ClientMsg_Body.notePut,
    17: ClientMsg_Body.notesGet,
    18: ClientMsg_Body.noteThank,
    19: ClientMsg_Body.noteDel,
    20: ClientMsg_Body.tracePart,
    21: ClientMsg_Body.tracesGet,
    22: ClientMsg_Body.traceClear,
    23: ClientMsg_Body.matchNew,
    24: ClientMsg_Body.matchReady,
    25: ClientMsg_Body.matchProgress,
    26: ClientMsg_Body.matchDone,
    27: ClientMsg_Body.matchLeave,
    28: ClientMsg_Body.move,
    29: ClientMsg_Body.moveAck,
    30: ClientMsg_Body.meetShot,
    31: ClientMsg_Body.raceNew,
    32: ClientMsg_Body.raceJoin,
    33: ClientMsg_Body.raceReady,
    34: ClientMsg_Body.raceCp,
    35: ClientMsg_Body.raceLeave,
    36: ClientMsg_Body.raceDmg,
    37: ClientMsg_Body.raceHit,
    0: ClientMsg_Body.notSet
  };
  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ClientMsg',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: ClientMsg.$_createMessage)
    ..oo(0, [
      1,
      2,
      3,
      4,
      5,
      6,
      7,
      8,
      9,
      10,
      11,
      12,
      13,
      14,
      15,
      16,
      17,
      18,
      19,
      20,
      21,
      22,
      23,
      24,
      25,
      26,
      27,
      28,
      29,
      30,
      31,
      32,
      33,
      34,
      35,
      36,
      37
    ])
    ..aOM<Hello>(1, _omitFieldNames ? '' : 'hello',
        subBuilder: Hello.$_createMessage)
    ..aOM<Join>(2, _omitFieldNames ? '' : 'join',
        subBuilder: Join.$_createMessage)
    ..aOM<Pose>(3, _omitFieldNames ? '' : 'pose',
        subBuilder: Pose.$_createMessage)
    ..aOM<Look>(4, _omitFieldNames ? '' : 'look',
        subBuilder: Look.$_createMessage)
    ..aOM<Signal>(5, _omitFieldNames ? '' : 'signal',
        subBuilder: Signal.$_createMessage)
    ..aOM<Ping>(6, _omitFieldNames ? '' : 'ping',
        subBuilder: Ping.$_createMessage)
    ..aOM<Block>(7, _omitFieldNames ? '' : 'block',
        subBuilder: Block.$_createMessage)
    ..aOM<PartyNew>(8, _omitFieldNames ? '' : 'partyNew',
        subBuilder: PartyNew.$_createMessage)
    ..aOM<Rename>(9, _omitFieldNames ? '' : 'rename',
        subBuilder: Rename.$_createMessage)
    ..aOM<Contact>(10, _omitFieldNames ? '' : 'contact',
        subBuilder: Contact.$_createMessage)
    ..aOM<ContactsGet>(11, _omitFieldNames ? '' : 'contactsGet',
        subBuilder: ContactsGet.$_createMessage)
    ..aOM<PartyLeave>(12, _omitFieldNames ? '' : 'partyLeave',
        subBuilder: PartyLeave.$_createMessage)
    ..aOM<Where>(13, _omitFieldNames ? '' : 'where',
        subBuilder: Where.$_createMessage)
    ..aOM<Result>(14, _omitFieldNames ? '' : 'result',
        subBuilder: Result.$_createMessage)
    ..aOM<BoardGet>(15, _omitFieldNames ? '' : 'boardGet',
        subBuilder: BoardGet.$_createMessage)
    ..aOM<NotePut>(16, _omitFieldNames ? '' : 'notePut',
        subBuilder: NotePut.$_createMessage)
    ..aOM<NotesGet>(17, _omitFieldNames ? '' : 'notesGet',
        subBuilder: NotesGet.$_createMessage)
    ..aOM<NoteThank>(18, _omitFieldNames ? '' : 'noteThank',
        subBuilder: NoteThank.$_createMessage)
    ..aOM<NoteDel>(19, _omitFieldNames ? '' : 'noteDel',
        subBuilder: NoteDel.$_createMessage)
    ..aOM<TracePart>(20, _omitFieldNames ? '' : 'tracePart',
        subBuilder: TracePart.$_createMessage)
    ..aOM<TracesGet>(21, _omitFieldNames ? '' : 'tracesGet',
        subBuilder: TracesGet.$_createMessage)
    ..aOM<TraceClear>(22, _omitFieldNames ? '' : 'traceClear',
        subBuilder: TraceClear.$_createMessage)
    ..aOM<MatchNew>(23, _omitFieldNames ? '' : 'matchNew',
        subBuilder: MatchNew.$_createMessage)
    ..aOM<MatchReady>(24, _omitFieldNames ? '' : 'matchReady',
        subBuilder: MatchReady.$_createMessage)
    ..aOM<MatchProgress>(25, _omitFieldNames ? '' : 'matchProgress',
        subBuilder: MatchProgress.$_createMessage)
    ..aOM<MatchDone>(26, _omitFieldNames ? '' : 'matchDone',
        subBuilder: MatchDone.$_createMessage)
    ..aOM<MatchLeave>(27, _omitFieldNames ? '' : 'matchLeave',
        subBuilder: MatchLeave.$_createMessage)
    ..aOM<Move>(28, _omitFieldNames ? '' : 'move',
        subBuilder: Move.$_createMessage)
    ..aOM<MoveAck>(29, _omitFieldNames ? '' : 'moveAck',
        subBuilder: MoveAck.$_createMessage)
    ..aOM<MeetShot>(30, _omitFieldNames ? '' : 'meetShot',
        subBuilder: MeetShot.$_createMessage)
    ..aOM<RaceNew>(31, _omitFieldNames ? '' : 'raceNew',
        subBuilder: RaceNew.$_createMessage)
    ..aOM<RaceJoin>(32, _omitFieldNames ? '' : 'raceJoin',
        subBuilder: RaceJoin.$_createMessage)
    ..aOM<RaceReady>(33, _omitFieldNames ? '' : 'raceReady',
        subBuilder: RaceReady.$_createMessage)
    ..aOM<RaceCp>(34, _omitFieldNames ? '' : 'raceCp',
        subBuilder: RaceCp.$_createMessage)
    ..aOM<RaceLeave>(35, _omitFieldNames ? '' : 'raceLeave',
        subBuilder: RaceLeave.$_createMessage)
    ..aOM<RaceDmg>(36, _omitFieldNames ? '' : 'raceDmg',
        subBuilder: RaceDmg.$_createMessage)
    ..aOM<RaceHit>(37, _omitFieldNames ? '' : 'raceHit',
        subBuilder: RaceHit.$_createMessage)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ClientMsg clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ClientMsg copyWith(void Function(ClientMsg) updates) =>
      super.copyWith((message) => updates(message as ClientMsg)) as ClientMsg;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use ClientMsg() / ClientMsg.new instead')
  static ClientMsg create() => ClientMsg._();
  static $pb.GeneratedMessage $_createMessage() => ClientMsg._();
  @$core.override
  ClientMsg createEmptyInstance() => ClientMsg._();
  @$core.pragma('dart2js:noInline')
  static ClientMsg getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ClientMsg>(ClientMsg.$_createMessage);
  static ClientMsg? _defaultInstance;

  @$pb.TagNumber(1)
  @$pb.TagNumber(2)
  @$pb.TagNumber(3)
  @$pb.TagNumber(4)
  @$pb.TagNumber(5)
  @$pb.TagNumber(6)
  @$pb.TagNumber(7)
  @$pb.TagNumber(8)
  @$pb.TagNumber(9)
  @$pb.TagNumber(10)
  @$pb.TagNumber(11)
  @$pb.TagNumber(12)
  @$pb.TagNumber(13)
  @$pb.TagNumber(14)
  @$pb.TagNumber(15)
  @$pb.TagNumber(16)
  @$pb.TagNumber(17)
  @$pb.TagNumber(18)
  @$pb.TagNumber(19)
  @$pb.TagNumber(20)
  @$pb.TagNumber(21)
  @$pb.TagNumber(22)
  @$pb.TagNumber(23)
  @$pb.TagNumber(24)
  @$pb.TagNumber(25)
  @$pb.TagNumber(26)
  @$pb.TagNumber(27)
  @$pb.TagNumber(28)
  @$pb.TagNumber(29)
  @$pb.TagNumber(30)
  @$pb.TagNumber(31)
  @$pb.TagNumber(32)
  @$pb.TagNumber(33)
  @$pb.TagNumber(34)
  @$pb.TagNumber(35)
  @$pb.TagNumber(36)
  @$pb.TagNumber(37)
  ClientMsg_Body whichBody() => _ClientMsg_BodyByTag[$_whichOneof(0)]!;
  @$pb.TagNumber(1)
  @$pb.TagNumber(2)
  @$pb.TagNumber(3)
  @$pb.TagNumber(4)
  @$pb.TagNumber(5)
  @$pb.TagNumber(6)
  @$pb.TagNumber(7)
  @$pb.TagNumber(8)
  @$pb.TagNumber(9)
  @$pb.TagNumber(10)
  @$pb.TagNumber(11)
  @$pb.TagNumber(12)
  @$pb.TagNumber(13)
  @$pb.TagNumber(14)
  @$pb.TagNumber(15)
  @$pb.TagNumber(16)
  @$pb.TagNumber(17)
  @$pb.TagNumber(18)
  @$pb.TagNumber(19)
  @$pb.TagNumber(20)
  @$pb.TagNumber(21)
  @$pb.TagNumber(22)
  @$pb.TagNumber(23)
  @$pb.TagNumber(24)
  @$pb.TagNumber(25)
  @$pb.TagNumber(26)
  @$pb.TagNumber(27)
  @$pb.TagNumber(28)
  @$pb.TagNumber(29)
  @$pb.TagNumber(30)
  @$pb.TagNumber(31)
  @$pb.TagNumber(32)
  @$pb.TagNumber(33)
  @$pb.TagNumber(34)
  @$pb.TagNumber(35)
  @$pb.TagNumber(36)
  @$pb.TagNumber(37)
  void clearBody() => $_clearField($_whichOneof(0));

  @$pb.TagNumber(1)
  Hello get hello => $_getN(0);
  @$pb.TagNumber(1)
  set hello(Hello value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasHello() => $_has(0);
  @$pb.TagNumber(1)
  void clearHello() => $_clearField(1);
  @$pb.TagNumber(1)
  Hello ensureHello() => $_ensure(0);

  @$pb.TagNumber(2)
  Join get join => $_getN(1);
  @$pb.TagNumber(2)
  set join(Join value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasJoin() => $_has(1);
  @$pb.TagNumber(2)
  void clearJoin() => $_clearField(2);
  @$pb.TagNumber(2)
  Join ensureJoin() => $_ensure(1);

  @$pb.TagNumber(3)
  Pose get pose => $_getN(2);
  @$pb.TagNumber(3)
  set pose(Pose value) => $_setField(3, value);
  @$pb.TagNumber(3)
  $core.bool hasPose() => $_has(2);
  @$pb.TagNumber(3)
  void clearPose() => $_clearField(3);
  @$pb.TagNumber(3)
  Pose ensurePose() => $_ensure(2);

  @$pb.TagNumber(4)
  Look get look => $_getN(3);
  @$pb.TagNumber(4)
  set look(Look value) => $_setField(4, value);
  @$pb.TagNumber(4)
  $core.bool hasLook() => $_has(3);
  @$pb.TagNumber(4)
  void clearLook() => $_clearField(4);
  @$pb.TagNumber(4)
  Look ensureLook() => $_ensure(3);

  @$pb.TagNumber(5)
  Signal get signal => $_getN(4);
  @$pb.TagNumber(5)
  set signal(Signal value) => $_setField(5, value);
  @$pb.TagNumber(5)
  $core.bool hasSignal() => $_has(4);
  @$pb.TagNumber(5)
  void clearSignal() => $_clearField(5);
  @$pb.TagNumber(5)
  Signal ensureSignal() => $_ensure(4);

  @$pb.TagNumber(6)
  Ping get ping => $_getN(5);
  @$pb.TagNumber(6)
  set ping(Ping value) => $_setField(6, value);
  @$pb.TagNumber(6)
  $core.bool hasPing() => $_has(5);
  @$pb.TagNumber(6)
  void clearPing() => $_clearField(6);
  @$pb.TagNumber(6)
  Ping ensurePing() => $_ensure(5);

  @$pb.TagNumber(7)
  Block get block => $_getN(6);
  @$pb.TagNumber(7)
  set block(Block value) => $_setField(7, value);
  @$pb.TagNumber(7)
  $core.bool hasBlock() => $_has(6);
  @$pb.TagNumber(7)
  void clearBlock() => $_clearField(7);
  @$pb.TagNumber(7)
  Block ensureBlock() => $_ensure(6);

  @$pb.TagNumber(8)
  PartyNew get partyNew => $_getN(7);
  @$pb.TagNumber(8)
  set partyNew(PartyNew value) => $_setField(8, value);
  @$pb.TagNumber(8)
  $core.bool hasPartyNew() => $_has(7);
  @$pb.TagNumber(8)
  void clearPartyNew() => $_clearField(8);
  @$pb.TagNumber(8)
  PartyNew ensurePartyNew() => $_ensure(7);

  @$pb.TagNumber(9)
  Rename get rename => $_getN(8);
  @$pb.TagNumber(9)
  set rename(Rename value) => $_setField(9, value);
  @$pb.TagNumber(9)
  $core.bool hasRename() => $_has(8);
  @$pb.TagNumber(9)
  void clearRename() => $_clearField(9);
  @$pb.TagNumber(9)
  Rename ensureRename() => $_ensure(8);

  @$pb.TagNumber(10)
  Contact get contact => $_getN(9);
  @$pb.TagNumber(10)
  set contact(Contact value) => $_setField(10, value);
  @$pb.TagNumber(10)
  $core.bool hasContact() => $_has(9);
  @$pb.TagNumber(10)
  void clearContact() => $_clearField(10);
  @$pb.TagNumber(10)
  Contact ensureContact() => $_ensure(9);

  @$pb.TagNumber(11)
  ContactsGet get contactsGet => $_getN(10);
  @$pb.TagNumber(11)
  set contactsGet(ContactsGet value) => $_setField(11, value);
  @$pb.TagNumber(11)
  $core.bool hasContactsGet() => $_has(10);
  @$pb.TagNumber(11)
  void clearContactsGet() => $_clearField(11);
  @$pb.TagNumber(11)
  ContactsGet ensureContactsGet() => $_ensure(10);

  @$pb.TagNumber(12)
  PartyLeave get partyLeave => $_getN(11);
  @$pb.TagNumber(12)
  set partyLeave(PartyLeave value) => $_setField(12, value);
  @$pb.TagNumber(12)
  $core.bool hasPartyLeave() => $_has(11);
  @$pb.TagNumber(12)
  void clearPartyLeave() => $_clearField(12);
  @$pb.TagNumber(12)
  PartyLeave ensurePartyLeave() => $_ensure(11);

  @$pb.TagNumber(13)
  Where get where => $_getN(12);
  @$pb.TagNumber(13)
  set where(Where value) => $_setField(13, value);
  @$pb.TagNumber(13)
  $core.bool hasWhere() => $_has(12);
  @$pb.TagNumber(13)
  void clearWhere() => $_clearField(13);
  @$pb.TagNumber(13)
  Where ensureWhere() => $_ensure(12);

  @$pb.TagNumber(14)
  Result get result => $_getN(13);
  @$pb.TagNumber(14)
  set result(Result value) => $_setField(14, value);
  @$pb.TagNumber(14)
  $core.bool hasResult() => $_has(13);
  @$pb.TagNumber(14)
  void clearResult() => $_clearField(14);
  @$pb.TagNumber(14)
  Result ensureResult() => $_ensure(13);

  @$pb.TagNumber(15)
  BoardGet get boardGet => $_getN(14);
  @$pb.TagNumber(15)
  set boardGet(BoardGet value) => $_setField(15, value);
  @$pb.TagNumber(15)
  $core.bool hasBoardGet() => $_has(14);
  @$pb.TagNumber(15)
  void clearBoardGet() => $_clearField(15);
  @$pb.TagNumber(15)
  BoardGet ensureBoardGet() => $_ensure(14);

  @$pb.TagNumber(16)
  NotePut get notePut => $_getN(15);
  @$pb.TagNumber(16)
  set notePut(NotePut value) => $_setField(16, value);
  @$pb.TagNumber(16)
  $core.bool hasNotePut() => $_has(15);
  @$pb.TagNumber(16)
  void clearNotePut() => $_clearField(16);
  @$pb.TagNumber(16)
  NotePut ensureNotePut() => $_ensure(15);

  @$pb.TagNumber(17)
  NotesGet get notesGet => $_getN(16);
  @$pb.TagNumber(17)
  set notesGet(NotesGet value) => $_setField(17, value);
  @$pb.TagNumber(17)
  $core.bool hasNotesGet() => $_has(16);
  @$pb.TagNumber(17)
  void clearNotesGet() => $_clearField(17);
  @$pb.TagNumber(17)
  NotesGet ensureNotesGet() => $_ensure(16);

  @$pb.TagNumber(18)
  NoteThank get noteThank => $_getN(17);
  @$pb.TagNumber(18)
  set noteThank(NoteThank value) => $_setField(18, value);
  @$pb.TagNumber(18)
  $core.bool hasNoteThank() => $_has(17);
  @$pb.TagNumber(18)
  void clearNoteThank() => $_clearField(18);
  @$pb.TagNumber(18)
  NoteThank ensureNoteThank() => $_ensure(17);

  @$pb.TagNumber(19)
  NoteDel get noteDel => $_getN(18);
  @$pb.TagNumber(19)
  set noteDel(NoteDel value) => $_setField(19, value);
  @$pb.TagNumber(19)
  $core.bool hasNoteDel() => $_has(18);
  @$pb.TagNumber(19)
  void clearNoteDel() => $_clearField(19);
  @$pb.TagNumber(19)
  NoteDel ensureNoteDel() => $_ensure(18);

  @$pb.TagNumber(20)
  TracePart get tracePart => $_getN(19);
  @$pb.TagNumber(20)
  set tracePart(TracePart value) => $_setField(20, value);
  @$pb.TagNumber(20)
  $core.bool hasTracePart() => $_has(19);
  @$pb.TagNumber(20)
  void clearTracePart() => $_clearField(20);
  @$pb.TagNumber(20)
  TracePart ensureTracePart() => $_ensure(19);

  @$pb.TagNumber(21)
  TracesGet get tracesGet => $_getN(20);
  @$pb.TagNumber(21)
  set tracesGet(TracesGet value) => $_setField(21, value);
  @$pb.TagNumber(21)
  $core.bool hasTracesGet() => $_has(20);
  @$pb.TagNumber(21)
  void clearTracesGet() => $_clearField(21);
  @$pb.TagNumber(21)
  TracesGet ensureTracesGet() => $_ensure(20);

  @$pb.TagNumber(22)
  TraceClear get traceClear => $_getN(21);
  @$pb.TagNumber(22)
  set traceClear(TraceClear value) => $_setField(22, value);
  @$pb.TagNumber(22)
  $core.bool hasTraceClear() => $_has(21);
  @$pb.TagNumber(22)
  void clearTraceClear() => $_clearField(22);
  @$pb.TagNumber(22)
  TraceClear ensureTraceClear() => $_ensure(21);

  @$pb.TagNumber(23)
  MatchNew get matchNew => $_getN(22);
  @$pb.TagNumber(23)
  set matchNew(MatchNew value) => $_setField(23, value);
  @$pb.TagNumber(23)
  $core.bool hasMatchNew() => $_has(22);
  @$pb.TagNumber(23)
  void clearMatchNew() => $_clearField(23);
  @$pb.TagNumber(23)
  MatchNew ensureMatchNew() => $_ensure(22);

  @$pb.TagNumber(24)
  MatchReady get matchReady => $_getN(23);
  @$pb.TagNumber(24)
  set matchReady(MatchReady value) => $_setField(24, value);
  @$pb.TagNumber(24)
  $core.bool hasMatchReady() => $_has(23);
  @$pb.TagNumber(24)
  void clearMatchReady() => $_clearField(24);
  @$pb.TagNumber(24)
  MatchReady ensureMatchReady() => $_ensure(23);

  @$pb.TagNumber(25)
  MatchProgress get matchProgress => $_getN(24);
  @$pb.TagNumber(25)
  set matchProgress(MatchProgress value) => $_setField(25, value);
  @$pb.TagNumber(25)
  $core.bool hasMatchProgress() => $_has(24);
  @$pb.TagNumber(25)
  void clearMatchProgress() => $_clearField(25);
  @$pb.TagNumber(25)
  MatchProgress ensureMatchProgress() => $_ensure(24);

  @$pb.TagNumber(26)
  MatchDone get matchDone => $_getN(25);
  @$pb.TagNumber(26)
  set matchDone(MatchDone value) => $_setField(26, value);
  @$pb.TagNumber(26)
  $core.bool hasMatchDone() => $_has(25);
  @$pb.TagNumber(26)
  void clearMatchDone() => $_clearField(26);
  @$pb.TagNumber(26)
  MatchDone ensureMatchDone() => $_ensure(25);

  @$pb.TagNumber(27)
  MatchLeave get matchLeave => $_getN(26);
  @$pb.TagNumber(27)
  set matchLeave(MatchLeave value) => $_setField(27, value);
  @$pb.TagNumber(27)
  $core.bool hasMatchLeave() => $_has(26);
  @$pb.TagNumber(27)
  void clearMatchLeave() => $_clearField(27);
  @$pb.TagNumber(27)
  MatchLeave ensureMatchLeave() => $_ensure(26);

  @$pb.TagNumber(28)
  Move get move => $_getN(27);
  @$pb.TagNumber(28)
  set move(Move value) => $_setField(28, value);
  @$pb.TagNumber(28)
  $core.bool hasMove() => $_has(27);
  @$pb.TagNumber(28)
  void clearMove() => $_clearField(28);
  @$pb.TagNumber(28)
  Move ensureMove() => $_ensure(27);

  @$pb.TagNumber(29)
  MoveAck get moveAck => $_getN(28);
  @$pb.TagNumber(29)
  set moveAck(MoveAck value) => $_setField(29, value);
  @$pb.TagNumber(29)
  $core.bool hasMoveAck() => $_has(28);
  @$pb.TagNumber(29)
  void clearMoveAck() => $_clearField(29);
  @$pb.TagNumber(29)
  MoveAck ensureMoveAck() => $_ensure(28);

  @$pb.TagNumber(30)
  MeetShot get meetShot => $_getN(29);
  @$pb.TagNumber(30)
  set meetShot(MeetShot value) => $_setField(30, value);
  @$pb.TagNumber(30)
  $core.bool hasMeetShot() => $_has(29);
  @$pb.TagNumber(30)
  void clearMeetShot() => $_clearField(30);
  @$pb.TagNumber(30)
  MeetShot ensureMeetShot() => $_ensure(29);

  @$pb.TagNumber(31)
  RaceNew get raceNew => $_getN(30);
  @$pb.TagNumber(31)
  set raceNew(RaceNew value) => $_setField(31, value);
  @$pb.TagNumber(31)
  $core.bool hasRaceNew() => $_has(30);
  @$pb.TagNumber(31)
  void clearRaceNew() => $_clearField(31);
  @$pb.TagNumber(31)
  RaceNew ensureRaceNew() => $_ensure(30);

  @$pb.TagNumber(32)
  RaceJoin get raceJoin => $_getN(31);
  @$pb.TagNumber(32)
  set raceJoin(RaceJoin value) => $_setField(32, value);
  @$pb.TagNumber(32)
  $core.bool hasRaceJoin() => $_has(31);
  @$pb.TagNumber(32)
  void clearRaceJoin() => $_clearField(32);
  @$pb.TagNumber(32)
  RaceJoin ensureRaceJoin() => $_ensure(31);

  @$pb.TagNumber(33)
  RaceReady get raceReady => $_getN(32);
  @$pb.TagNumber(33)
  set raceReady(RaceReady value) => $_setField(33, value);
  @$pb.TagNumber(33)
  $core.bool hasRaceReady() => $_has(32);
  @$pb.TagNumber(33)
  void clearRaceReady() => $_clearField(33);
  @$pb.TagNumber(33)
  RaceReady ensureRaceReady() => $_ensure(32);

  @$pb.TagNumber(34)
  RaceCp get raceCp => $_getN(33);
  @$pb.TagNumber(34)
  set raceCp(RaceCp value) => $_setField(34, value);
  @$pb.TagNumber(34)
  $core.bool hasRaceCp() => $_has(33);
  @$pb.TagNumber(34)
  void clearRaceCp() => $_clearField(34);
  @$pb.TagNumber(34)
  RaceCp ensureRaceCp() => $_ensure(33);

  @$pb.TagNumber(35)
  RaceLeave get raceLeave => $_getN(34);
  @$pb.TagNumber(35)
  set raceLeave(RaceLeave value) => $_setField(35, value);
  @$pb.TagNumber(35)
  $core.bool hasRaceLeave() => $_has(34);
  @$pb.TagNumber(35)
  void clearRaceLeave() => $_clearField(35);
  @$pb.TagNumber(35)
  RaceLeave ensureRaceLeave() => $_ensure(34);

  @$pb.TagNumber(36)
  RaceDmg get raceDmg => $_getN(35);
  @$pb.TagNumber(36)
  set raceDmg(RaceDmg value) => $_setField(36, value);
  @$pb.TagNumber(36)
  $core.bool hasRaceDmg() => $_has(35);
  @$pb.TagNumber(36)
  void clearRaceDmg() => $_clearField(36);
  @$pb.TagNumber(36)
  RaceDmg ensureRaceDmg() => $_ensure(35);

  @$pb.TagNumber(37)
  RaceHit get raceHit => $_getN(36);
  @$pb.TagNumber(37)
  set raceHit(RaceHit value) => $_setField(37, value);
  @$pb.TagNumber(37)
  $core.bool hasRaceHit() => $_has(36);
  @$pb.TagNumber(37)
  void clearRaceHit() => $_clearField(37);
  @$pb.TagNumber(37)
  RaceHit ensureRaceHit() => $_ensure(36);
}

/// First message after the socket opens. protocol = tuning coop.protocol.
class Hello extends $pb.GeneratedMessage {
  factory Hello({
    $core.int? protocol,
    $core.List<$core.int>? id,
    $core.List<$core.int>? key,
    Name? name,
    Look? look,
  }) {
    final result = Hello._();
    if (protocol != null) result.protocol = protocol;
    if (id != null) result.id = id;
    if (key != null) result.key = key;
    if (name != null) result.name = name;
    if (look != null) result.look = look;
    return result;
  }

  Hello._();

  factory Hello.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Hello()..mergeFromBuffer(data, registry);
  factory Hello.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Hello()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Hello',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: Hello.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'protocol', fieldType: $pb.PbFieldType.OU3)
    ..a<$core.List<$core.int>>(
        2, _omitFieldNames ? '' : 'id', $pb.PbFieldType.OY)
    ..a<$core.List<$core.int>>(
        3, _omitFieldNames ? '' : 'key', $pb.PbFieldType.OY)
    ..aOM<Name>(4, _omitFieldNames ? '' : 'name',
        subBuilder: Name.$_createMessage)
    ..aOM<Look>(5, _omitFieldNames ? '' : 'look',
        subBuilder: Look.$_createMessage)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Hello clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Hello copyWith(void Function(Hello) updates) =>
      super.copyWith((message) => updates(message as Hello)) as Hello;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use Hello() / Hello.new instead')
  static Hello create() => Hello._();
  static $pb.GeneratedMessage $_createMessage() => Hello._();
  @$core.override
  Hello createEmptyInstance() => Hello._();
  @$core.pragma('dart2js:noInline')
  static Hello getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<Hello>(Hello.$_createMessage);
  static Hello? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get protocol => $_getIZ(0);
  @$pb.TagNumber(1)
  set protocol($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasProtocol() => $_has(0);
  @$pb.TagNumber(1)
  void clearProtocol() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.List<$core.int> get id => $_getN(1);
  @$pb.TagNumber(2)
  set id($core.List<$core.int> value) => $_setBytes(1, value);
  @$pb.TagNumber(2)
  $core.bool hasId() => $_has(1);
  @$pb.TagNumber(2)
  void clearId() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.List<$core.int> get key => $_getN(2);
  @$pb.TagNumber(3)
  set key($core.List<$core.int> value) => $_setBytes(2, value);
  @$pb.TagNumber(3)
  $core.bool hasKey() => $_has(2);
  @$pb.TagNumber(3)
  void clearKey() => $_clearField(3);

  @$pb.TagNumber(4)
  Name get name => $_getN(3);
  @$pb.TagNumber(4)
  set name(Name value) => $_setField(4, value);
  @$pb.TagNumber(4)
  $core.bool hasName() => $_has(3);
  @$pb.TagNumber(4)
  void clearName() => $_clearField(4);
  @$pb.TagNumber(4)
  Name ensureName() => $_ensure(3);

  @$pb.TagNumber(5)
  Look get look => $_getN(4);
  @$pb.TagNumber(5)
  set look(Look value) => $_setField(5, value);
  @$pb.TagNumber(5)
  $core.bool hasLook() => $_has(4);
  @$pb.TagNumber(5)
  void clearLook() => $_clearField(5);
  @$pb.TagNumber(5)
  Look ensureLook() => $_ensure(4);
}

/// Enter a city room. party = 6-byte party code (empty = none): members share an instance.
class Join extends $pb.GeneratedMessage {
  factory Join({
    $core.int? city,
    $core.List<$core.int>? party,
  }) {
    final result = Join._();
    if (city != null) result.city = city;
    if (party != null) result.party = party;
    return result;
  }

  Join._();

  factory Join.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Join()..mergeFromBuffer(data, registry);
  factory Join.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Join()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Join',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: Join.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'city', fieldType: $pb.PbFieldType.OU3)
    ..a<$core.List<$core.int>>(
        2, _omitFieldNames ? '' : 'party', $pb.PbFieldType.OY)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Join clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Join copyWith(void Function(Join) updates) =>
      super.copyWith((message) => updates(message as Join)) as Join;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use Join() / Join.new instead')
  static Join create() => Join._();
  static $pb.GeneratedMessage $_createMessage() => Join._();
  @$core.override
  Join createEmptyInstance() => Join._();
  @$core.pragma('dart2js:noInline')
  static Join getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<Join>(Join.$_createMessage);
  static Join? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get city => $_getIZ(0);
  @$pb.TagNumber(1)
  set city($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasCity() => $_has(0);
  @$pb.TagNumber(1)
  void clearCity() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.List<$core.int> get party => $_getN(1);
  @$pb.TagNumber(2)
  set party($core.List<$core.int> value) => $_setBytes(1, value);
  @$pb.TagNumber(2)
  $core.bool hasParty() => $_has(1);
  @$pb.TagNumber(2)
  void clearParty() => $_clearField(2);
}

/// Own car, coop.send_hz times a second while driving (less when it does not move).
class Pose extends $pb.GeneratedMessage {
  factory Pose({
    $core.int? seq,
    $core.int? tMs,
    $core.int? xDm,
    $core.int? yDm,
    $core.int? heading,
    $core.int? speedCms,
    $core.int? layer,
    $core.int? flags,
    Status? status,
    $core.int? minigame,
  }) {
    final result = Pose._();
    if (seq != null) result.seq = seq;
    if (tMs != null) result.tMs = tMs;
    if (xDm != null) result.xDm = xDm;
    if (yDm != null) result.yDm = yDm;
    if (heading != null) result.heading = heading;
    if (speedCms != null) result.speedCms = speedCms;
    if (layer != null) result.layer = layer;
    if (flags != null) result.flags = flags;
    if (status != null) result.status = status;
    if (minigame != null) result.minigame = minigame;
    return result;
  }

  Pose._();

  factory Pose.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Pose()..mergeFromBuffer(data, registry);
  factory Pose.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Pose()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Pose',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: Pose.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'seq', fieldType: $pb.PbFieldType.OU3)
    ..aI(2, _omitFieldNames ? '' : 'tMs', fieldType: $pb.PbFieldType.OU3)
    ..aI(3, _omitFieldNames ? '' : 'xDm', fieldType: $pb.PbFieldType.OS3)
    ..aI(4, _omitFieldNames ? '' : 'yDm', fieldType: $pb.PbFieldType.OS3)
    ..aI(5, _omitFieldNames ? '' : 'heading', fieldType: $pb.PbFieldType.OU3)
    ..aI(6, _omitFieldNames ? '' : 'speedCms', fieldType: $pb.PbFieldType.OS3)
    ..aI(7, _omitFieldNames ? '' : 'layer', fieldType: $pb.PbFieldType.OS3)
    ..aI(8, _omitFieldNames ? '' : 'flags', fieldType: $pb.PbFieldType.OU3)
    ..aE<Status>(9, _omitFieldNames ? '' : 'status', enumValues: Status.values)
    ..aI(10, _omitFieldNames ? '' : 'minigame', fieldType: $pb.PbFieldType.OU3)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Pose clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Pose copyWith(void Function(Pose) updates) =>
      super.copyWith((message) => updates(message as Pose)) as Pose;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use Pose() / Pose.new instead')
  static Pose create() => Pose._();
  static $pb.GeneratedMessage $_createMessage() => Pose._();
  @$core.override
  Pose createEmptyInstance() => Pose._();
  @$core.pragma('dart2js:noInline')
  static Pose getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<Pose>(Pose.$_createMessage);
  static Pose? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get seq => $_getIZ(0);
  @$pb.TagNumber(1)
  set seq($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasSeq() => $_has(0);
  @$pb.TagNumber(1)
  void clearSeq() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.int get tMs => $_getIZ(1);
  @$pb.TagNumber(2)
  set tMs($core.int value) => $_setUnsignedInt32(1, value);
  @$pb.TagNumber(2)
  $core.bool hasTMs() => $_has(1);
  @$pb.TagNumber(2)
  void clearTMs() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.int get xDm => $_getIZ(2);
  @$pb.TagNumber(3)
  set xDm($core.int value) => $_setSignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasXDm() => $_has(2);
  @$pb.TagNumber(3)
  void clearXDm() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.int get yDm => $_getIZ(3);
  @$pb.TagNumber(4)
  set yDm($core.int value) => $_setSignedInt32(3, value);
  @$pb.TagNumber(4)
  $core.bool hasYDm() => $_has(3);
  @$pb.TagNumber(4)
  void clearYDm() => $_clearField(4);

  @$pb.TagNumber(5)
  $core.int get heading => $_getIZ(4);
  @$pb.TagNumber(5)
  set heading($core.int value) => $_setUnsignedInt32(4, value);
  @$pb.TagNumber(5)
  $core.bool hasHeading() => $_has(4);
  @$pb.TagNumber(5)
  void clearHeading() => $_clearField(5);

  @$pb.TagNumber(6)
  $core.int get speedCms => $_getIZ(5);
  @$pb.TagNumber(6)
  set speedCms($core.int value) => $_setSignedInt32(5, value);
  @$pb.TagNumber(6)
  $core.bool hasSpeedCms() => $_has(5);
  @$pb.TagNumber(6)
  void clearSpeedCms() => $_clearField(6);

  @$pb.TagNumber(7)
  $core.int get layer => $_getIZ(6);
  @$pb.TagNumber(7)
  set layer($core.int value) => $_setSignedInt32(6, value);
  @$pb.TagNumber(7)
  $core.bool hasLayer() => $_has(6);
  @$pb.TagNumber(7)
  void clearLayer() => $_clearField(7);

  @$pb.TagNumber(8)
  $core.int get flags => $_getIZ(7);
  @$pb.TagNumber(8)
  set flags($core.int value) => $_setUnsignedInt32(7, value);
  @$pb.TagNumber(8)
  $core.bool hasFlags() => $_has(7);
  @$pb.TagNumber(8)
  void clearFlags() => $_clearField(8);

  @$pb.TagNumber(9)
  Status get status => $_getN(8);
  @$pb.TagNumber(9)
  set status(Status value) => $_setField(9, value);
  @$pb.TagNumber(9)
  $core.bool hasStatus() => $_has(8);
  @$pb.TagNumber(9)
  void clearStatus() => $_clearField(9);

  @$pb.TagNumber(10)
  $core.int get minigame => $_getIZ(9);
  @$pb.TagNumber(10)
  set minigame($core.int value) => $_setUnsignedInt32(9, value);
  @$pb.TagNumber(10)
  $core.bool hasMinigame() => $_has(9);
  @$pb.TagNumber(10)
  void clearMinigame() => $_clearField(10);
}

/// Car looks; sent in Hello and again when they change. Indices into content lists.
class Look extends $pb.GeneratedMessage {
  factory Look({
    $core.int? car,
    $core.int? paint,
    $core.int? wheels,
    $core.int? decal,
  }) {
    final result = Look._();
    if (car != null) result.car = car;
    if (paint != null) result.paint = paint;
    if (wheels != null) result.wheels = wheels;
    if (decal != null) result.decal = decal;
    return result;
  }

  Look._();

  factory Look.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Look()..mergeFromBuffer(data, registry);
  factory Look.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Look()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Look',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: Look.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'car', fieldType: $pb.PbFieldType.OU3)
    ..aI(2, _omitFieldNames ? '' : 'paint', fieldType: $pb.PbFieldType.OU3)
    ..aI(3, _omitFieldNames ? '' : 'wheels', fieldType: $pb.PbFieldType.OU3)
    ..aI(4, _omitFieldNames ? '' : 'decal', fieldType: $pb.PbFieldType.OU3)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Look clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Look copyWith(void Function(Look) updates) =>
      super.copyWith((message) => updates(message as Look)) as Look;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use Look() / Look.new instead')
  static Look create() => Look._();
  static $pb.GeneratedMessage $_createMessage() => Look._();
  @$core.override
  Look createEmptyInstance() => Look._();
  @$core.pragma('dart2js:noInline')
  static Look getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<Look>(Look.$_createMessage);
  static Look? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get car => $_getIZ(0);
  @$pb.TagNumber(1)
  set car($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasCar() => $_has(0);
  @$pb.TagNumber(1)
  void clearCar() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.int get paint => $_getIZ(1);
  @$pb.TagNumber(2)
  set paint($core.int value) => $_setUnsignedInt32(1, value);
  @$pb.TagNumber(2)
  $core.bool hasPaint() => $_has(1);
  @$pb.TagNumber(2)
  void clearPaint() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.int get wheels => $_getIZ(2);
  @$pb.TagNumber(3)
  set wheels($core.int value) => $_setUnsignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasWheels() => $_has(2);
  @$pb.TagNumber(3)
  void clearWheels() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.int get decal => $_getIZ(3);
  @$pb.TagNumber(4)
  set decal($core.int value) => $_setUnsignedInt32(3, value);
  @$pb.TagNumber(4)
  $core.bool hasDecal() => $_has(3);
  @$pb.TagNumber(4)
  void clearDecal() => $_clearField(4);
}

/// A template signal (specs/coop.md 4.4). to = peer slot, 0 = everyone around.
class Signal extends $pb.GeneratedMessage {
  factory Signal({
    SignalKind? kind,
    $core.int? to,
    Thing? thing,
    MatchMode? mode,
  }) {
    final result = Signal._();
    if (kind != null) result.kind = kind;
    if (to != null) result.to = to;
    if (thing != null) result.thing = thing;
    if (mode != null) result.mode = mode;
    return result;
  }

  Signal._();

  factory Signal.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Signal()..mergeFromBuffer(data, registry);
  factory Signal.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Signal()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Signal',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: Signal.$_createMessage)
    ..aE<SignalKind>(1, _omitFieldNames ? '' : 'kind',
        enumValues: SignalKind.values)
    ..aI(2, _omitFieldNames ? '' : 'to', fieldType: $pb.PbFieldType.OU3)
    ..aOM<Thing>(3, _omitFieldNames ? '' : 'thing',
        subBuilder: Thing.$_createMessage)
    ..aE<MatchMode>(4, _omitFieldNames ? '' : 'mode',
        enumValues: MatchMode.values)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Signal clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Signal copyWith(void Function(Signal) updates) =>
      super.copyWith((message) => updates(message as Signal)) as Signal;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use Signal() / Signal.new instead')
  static Signal create() => Signal._();
  static $pb.GeneratedMessage $_createMessage() => Signal._();
  @$core.override
  Signal createEmptyInstance() => Signal._();
  @$core.pragma('dart2js:noInline')
  static Signal getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<Signal>(Signal.$_createMessage);
  static Signal? _defaultInstance;

  @$pb.TagNumber(1)
  SignalKind get kind => $_getN(0);
  @$pb.TagNumber(1)
  set kind(SignalKind value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasKind() => $_has(0);
  @$pb.TagNumber(1)
  void clearKind() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.int get to => $_getIZ(1);
  @$pb.TagNumber(2)
  set to($core.int value) => $_setUnsignedInt32(1, value);
  @$pb.TagNumber(2)
  $core.bool hasTo() => $_has(1);
  @$pb.TagNumber(2)
  void clearTo() => $_clearField(2);

  @$pb.TagNumber(3)
  Thing get thing => $_getN(2);
  @$pb.TagNumber(3)
  set thing(Thing value) => $_setField(3, value);
  @$pb.TagNumber(3)
  $core.bool hasThing() => $_has(2);
  @$pb.TagNumber(3)
  void clearThing() => $_clearField(3);
  @$pb.TagNumber(3)
  Thing ensureThing() => $_ensure(2);

  @$pb.TagNumber(4)
  MatchMode get mode => $_getN(3);
  @$pb.TagNumber(4)
  set mode(MatchMode value) => $_setField(4, value);
  @$pb.TagNumber(4)
  $core.bool hasMode() => $_has(3);
  @$pb.TagNumber(4)
  void clearMode() => $_clearField(4);
}

/// A thing of the game a signal points at. index is into the list of the kind in the current city.
class Thing extends $pb.GeneratedMessage {
  factory Thing({
    ThingKind? kind,
    $core.int? index,
  }) {
    final result = Thing._();
    if (kind != null) result.kind = kind;
    if (index != null) result.index = index;
    return result;
  }

  Thing._();

  factory Thing.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Thing()..mergeFromBuffer(data, registry);
  factory Thing.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Thing()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Thing',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: Thing.$_createMessage)
    ..aE<ThingKind>(1, _omitFieldNames ? '' : 'kind',
        enumValues: ThingKind.values)
    ..aI(2, _omitFieldNames ? '' : 'index', fieldType: $pb.PbFieldType.OU3)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Thing clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Thing copyWith(void Function(Thing) updates) =>
      super.copyWith((message) => updates(message as Thing)) as Thing;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use Thing() / Thing.new instead')
  static Thing create() => Thing._();
  static $pb.GeneratedMessage $_createMessage() => Thing._();
  @$core.override
  Thing createEmptyInstance() => Thing._();
  @$core.pragma('dart2js:noInline')
  static Thing getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<Thing>(Thing.$_createMessage);
  static Thing? _defaultInstance;

  @$pb.TagNumber(1)
  ThingKind get kind => $_getN(0);
  @$pb.TagNumber(1)
  set kind(ThingKind value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasKind() => $_has(0);
  @$pb.TagNumber(1)
  void clearKind() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.int get index => $_getIZ(1);
  @$pb.TagNumber(2)
  set index($core.int value) => $_setUnsignedInt32(1, value);
  @$pb.TagNumber(2)
  $core.bool hasIndex() => $_has(1);
  @$pb.TagNumber(2)
  void clearIndex() => $_clearField(2);
}

class Ping extends $pb.GeneratedMessage {
  factory Ping({
    $core.int? tMs,
  }) {
    final result = Ping._();
    if (tMs != null) result.tMs = tMs;
    return result;
  }

  Ping._();

  factory Ping.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Ping()..mergeFromBuffer(data, registry);
  factory Ping.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Ping()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Ping',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: Ping.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'tMs', fieldType: $pb.PbFieldType.OU3)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Ping clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Ping copyWith(void Function(Ping) updates) =>
      super.copyWith((message) => updates(message as Ping)) as Ping;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use Ping() / Ping.new instead')
  static Ping create() => Ping._();
  static $pb.GeneratedMessage $_createMessage() => Ping._();
  @$core.override
  Ping createEmptyInstance() => Ping._();
  @$core.pragma('dart2js:noInline')
  static Ping getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<Ping>(Ping.$_createMessage);
  static Ping? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get tMs => $_getIZ(0);
  @$pb.TagNumber(1)
  set tMs($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasTMs() => $_has(0);
  @$pb.TagNumber(1)
  void clearTMs() => $_clearField(1);
}

/// Hide a peer for this device: the server stops sending each to the other.
class Block extends $pb.GeneratedMessage {
  factory Block({
    $core.List<$core.int>? id,
    $core.bool? on,
  }) {
    final result = Block._();
    if (id != null) result.id = id;
    if (on != null) result.on = on;
    return result;
  }

  Block._();

  factory Block.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Block()..mergeFromBuffer(data, registry);
  factory Block.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Block()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Block',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: Block.$_createMessage)
    ..a<$core.List<$core.int>>(
        1, _omitFieldNames ? '' : 'id', $pb.PbFieldType.OY)
    ..aOB(2, _omitFieldNames ? '' : 'on')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Block clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Block copyWith(void Function(Block) updates) =>
      super.copyWith((message) => updates(message as Block)) as Block;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use Block() / Block.new instead')
  static Block create() => Block._();
  static $pb.GeneratedMessage $_createMessage() => Block._();
  @$core.override
  Block createEmptyInstance() => Block._();
  @$core.pragma('dart2js:noInline')
  static Block getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<Block>(Block.$_createMessage);
  static Block? _defaultInstance;

  @$pb.TagNumber(1)
  $core.List<$core.int> get id => $_getN(0);
  @$pb.TagNumber(1)
  set id($core.List<$core.int> value) => $_setBytes(0, value);
  @$pb.TagNumber(1)
  $core.bool hasId() => $_has(0);
  @$pb.TagNumber(1)
  void clearId() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.bool get on => $_getBF(1);
  @$pb.TagNumber(2)
  set on($core.bool value) => $_setBool(1, value);
  @$pb.TagNumber(2)
  $core.bool hasOn() => $_has(1);
  @$pb.TagNumber(2)
  void clearOn() => $_clearField(2);
}

/// Ask for a new party; the server answers PartyCode and joins the sender.
class PartyNew extends $pb.GeneratedMessage {
  factory PartyNew() => PartyNew._();

  PartyNew._();

  factory PartyNew.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      PartyNew()..mergeFromBuffer(data, registry);
  factory PartyNew.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      PartyNew()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'PartyNew',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: PartyNew.$_createMessage)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PartyNew clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PartyNew copyWith(void Function(PartyNew) updates) =>
      super.copyWith((message) => updates(message as PartyNew)) as PartyNew;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use PartyNew() / PartyNew.new instead')
  static PartyNew create() => PartyNew._();
  static $pb.GeneratedMessage $_createMessage() => PartyNew._();
  @$core.override
  PartyNew createEmptyInstance() => PartyNew._();
  @$core.pragma('dart2js:noInline')
  static PartyNew getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<PartyNew>(PartyNew.$_createMessage);
  static PartyNew? _defaultInstance;
}

/// Draw a new name (coop.rename_per_day per UTC day).
class Rename extends $pb.GeneratedMessage {
  factory Rename({
    Name? name,
  }) {
    final result = Rename._();
    if (name != null) result.name = name;
    return result;
  }

  Rename._();

  factory Rename.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Rename()..mergeFromBuffer(data, registry);
  factory Rename.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Rename()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Rename',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: Rename.$_createMessage)
    ..aOM<Name>(1, _omitFieldNames ? '' : 'name',
        subBuilder: Name.$_createMessage)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Rename clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Rename copyWith(void Function(Rename) updates) =>
      super.copyWith((message) => updates(message as Rename)) as Rename;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use Rename() / Rename.new instead')
  static Rename create() => Rename._();
  static $pb.GeneratedMessage $_createMessage() => Rename._();
  @$core.override
  Rename createEmptyInstance() => Rename._();
  @$core.pragma('dart2js:noInline')
  static Rename getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<Rename>(Rename.$_createMessage);
  static Rename? _defaultInstance;

  @$pb.TagNumber(1)
  Name get name => $_getN(0);
  @$pb.TagNumber(1)
  set name(Name value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasName() => $_has(0);
  @$pb.TagNumber(1)
  void clearName() => $_clearField(1);
  @$pb.TagNumber(1)
  Name ensureName() => $_ensure(0);
}

/// A name is three indices: adjective, noun (i18n coopAdj<i>, coopNoun<i>) and a number.
class Name extends $pb.GeneratedMessage {
  factory Name({
    $core.int? adj,
    $core.int? noun,
    $core.int? num,
  }) {
    final result = Name._();
    if (adj != null) result.adj = adj;
    if (noun != null) result.noun = noun;
    if (num != null) result.num = num;
    return result;
  }

  Name._();

  factory Name.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Name()..mergeFromBuffer(data, registry);
  factory Name.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Name()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Name',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: Name.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'adj', fieldType: $pb.PbFieldType.OU3)
    ..aI(2, _omitFieldNames ? '' : 'noun', fieldType: $pb.PbFieldType.OU3)
    ..aI(3, _omitFieldNames ? '' : 'num', fieldType: $pb.PbFieldType.OU3)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Name clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Name copyWith(void Function(Name) updates) =>
      super.copyWith((message) => updates(message as Name)) as Name;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use Name() / Name.new instead')
  static Name create() => Name._();
  static $pb.GeneratedMessage $_createMessage() => Name._();
  @$core.override
  Name createEmptyInstance() => Name._();
  @$core.pragma('dart2js:noInline')
  static Name getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<Name>(Name.$_createMessage);
  static Name? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get adj => $_getIZ(0);
  @$pb.TagNumber(1)
  set adj($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasAdj() => $_has(0);
  @$pb.TagNumber(1)
  void clearAdj() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.int get noun => $_getIZ(1);
  @$pb.TagNumber(2)
  set noun($core.int value) => $_setUnsignedInt32(1, value);
  @$pb.TagNumber(2)
  $core.bool hasNoun() => $_has(1);
  @$pb.TagNumber(2)
  void clearNoun() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.int get num => $_getIZ(2);
  @$pb.TagNumber(3)
  set num($core.int value) => $_setUnsignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasNum() => $_has(2);
  @$pb.TagNumber(3)
  void clearNum() => $_clearField(3);
}

/// Consent to be contacts with a player (on) or remove the contact (off). A contact exists once
/// both have sent on; the other one, when in the same room, gets ContactOffer.
class Contact extends $pb.GeneratedMessage {
  factory Contact({
    $core.List<$core.int>? id,
    $core.bool? on,
  }) {
    final result = Contact._();
    if (id != null) result.id = id;
    if (on != null) result.on = on;
    return result;
  }

  Contact._();

  factory Contact.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Contact()..mergeFromBuffer(data, registry);
  factory Contact.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Contact()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Contact',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: Contact.$_createMessage)
    ..a<$core.List<$core.int>>(
        1, _omitFieldNames ? '' : 'id', $pb.PbFieldType.OY)
    ..aOB(2, _omitFieldNames ? '' : 'on')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Contact clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Contact copyWith(void Function(Contact) updates) =>
      super.copyWith((message) => updates(message as Contact)) as Contact;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use Contact() / Contact.new instead')
  static Contact create() => Contact._();
  static $pb.GeneratedMessage $_createMessage() => Contact._();
  @$core.override
  Contact createEmptyInstance() => Contact._();
  @$core.pragma('dart2js:noInline')
  static Contact getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<Contact>(Contact.$_createMessage);
  static Contact? _defaultInstance;

  @$pb.TagNumber(1)
  $core.List<$core.int> get id => $_getN(0);
  @$pb.TagNumber(1)
  set id($core.List<$core.int> value) => $_setBytes(0, value);
  @$pb.TagNumber(1)
  $core.bool hasId() => $_has(0);
  @$pb.TagNumber(1)
  void clearId() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.bool get on => $_getBF(1);
  @$pb.TagNumber(2)
  set on($core.bool value) => $_setBool(1, value);
  @$pb.TagNumber(2)
  $core.bool hasOn() => $_has(1);
  @$pb.TagNumber(2)
  void clearOn() => $_clearField(2);
}

/// Ask for the own contact list (answer: Contacts).
class ContactsGet extends $pb.GeneratedMessage {
  factory ContactsGet() => ContactsGet._();

  ContactsGet._();

  factory ContactsGet.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      ContactsGet()..mergeFromBuffer(data, registry);
  factory ContactsGet.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      ContactsGet()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ContactsGet',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: ContactsGet.$_createMessage)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ContactsGet clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ContactsGet copyWith(void Function(ContactsGet) updates) =>
      super.copyWith((message) => updates(message as ContactsGet))
          as ContactsGet;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use ContactsGet() / ContactsGet.new instead')
  static ContactsGet create() => ContactsGet._();
  static $pb.GeneratedMessage $_createMessage() => ContactsGet._();
  @$core.override
  ContactsGet createEmptyInstance() => ContactsGet._();
  @$core.pragma('dart2js:noInline')
  static ContactsGet getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<ContactsGet>(
          ContactsGet.$_createMessage);
  static ContactsGet? _defaultInstance;
}

/// Leave the current party (the server forgets the membership; the code stays valid for others).
class PartyLeave extends $pb.GeneratedMessage {
  factory PartyLeave() => PartyLeave._();

  PartyLeave._();

  factory PartyLeave.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      PartyLeave()..mergeFromBuffer(data, registry);
  factory PartyLeave.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      PartyLeave()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'PartyLeave',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: PartyLeave.$_createMessage)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PartyLeave clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PartyLeave copyWith(void Function(PartyLeave) updates) =>
      super.copyWith((message) => updates(message as PartyLeave)) as PartyLeave;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use PartyLeave() / PartyLeave.new instead')
  static PartyLeave create() => PartyLeave._();
  static $pb.GeneratedMessage $_createMessage() => PartyLeave._();
  @$core.override
  PartyLeave createEmptyInstance() => PartyLeave._();
  @$core.pragma('dart2js:noInline')
  static PartyLeave getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<PartyLeave>(PartyLeave.$_createMessage);
  static PartyLeave? _defaultInstance;
}

/// The district the own car is in, sent when it changes: index into districts.yaml + 1, 0 = none.
/// Only contacts see it (Contacts), never other players.
class Where extends $pb.GeneratedMessage {
  factory Where({
    $core.int? district,
  }) {
    final result = Where._();
    if (district != null) result.district = district;
    return result;
  }

  Where._();

  factory Where.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Where()..mergeFromBuffer(data, registry);
  factory Where.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Where()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Where',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: Where.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'district', fieldType: $pb.PbFieldType.OU3)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Where clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Where copyWith(void Function(Where) updates) =>
      super.copyWith((message) => updates(message as Where)) as Where;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use Where() / Where.new instead')
  static Where create() => Where._();
  static $pb.GeneratedMessage $_createMessage() => Where._();
  @$core.override
  Where createEmptyInstance() => Where._();
  @$core.pragma('dart2js:noInline')
  static Where getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<Where>(Where.$_createMessage);
  static Where? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get district => $_getIZ(0);
  @$pb.TagNumber(1)
  set district($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasDistrict() => $_has(0);
  @$pb.TagNumber(1)
  void clearDistrict() => $_clearField(1);
}

/// A finished minigame at a spot of the current city (not aborted). No referee: the server only
/// checks the bounds (catalog, tuning) and keeps the best of the day, of all time and of the week.
class Result extends $pb.GeneratedMessage {
  factory Result({
    $core.int? spot,
    $core.int? stars,
    $core.int? score,
    $core.int? ms,
    $core.int? seed,
  }) {
    final result = Result._();
    if (spot != null) result.spot = spot;
    if (stars != null) result.stars = stars;
    if (score != null) result.score = score;
    if (ms != null) result.ms = ms;
    if (seed != null) result.seed = seed;
    return result;
  }

  Result._();

  factory Result.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Result()..mergeFromBuffer(data, registry);
  factory Result.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Result()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Result',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: Result.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'spot', fieldType: $pb.PbFieldType.OU3)
    ..aI(2, _omitFieldNames ? '' : 'stars', fieldType: $pb.PbFieldType.OU3)
    ..aI(3, _omitFieldNames ? '' : 'score', fieldType: $pb.PbFieldType.OS3)
    ..aI(4, _omitFieldNames ? '' : 'ms', fieldType: $pb.PbFieldType.OU3)
    ..aI(5, _omitFieldNames ? '' : 'seed', fieldType: $pb.PbFieldType.OU3)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Result clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Result copyWith(void Function(Result) updates) =>
      super.copyWith((message) => updates(message as Result)) as Result;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use Result() / Result.new instead')
  static Result create() => Result._();
  static $pb.GeneratedMessage $_createMessage() => Result._();
  @$core.override
  Result createEmptyInstance() => Result._();
  @$core.pragma('dart2js:noInline')
  static Result getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<Result>(Result.$_createMessage);
  static Result? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get spot => $_getIZ(0);
  @$pb.TagNumber(1)
  set spot($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasSpot() => $_has(0);
  @$pb.TagNumber(1)
  void clearSpot() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.int get stars => $_getIZ(1);
  @$pb.TagNumber(2)
  set stars($core.int value) => $_setUnsignedInt32(1, value);
  @$pb.TagNumber(2)
  $core.bool hasStars() => $_has(1);
  @$pb.TagNumber(2)
  void clearStars() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.int get score => $_getIZ(2);
  @$pb.TagNumber(3)
  set score($core.int value) => $_setSignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasScore() => $_has(2);
  @$pb.TagNumber(3)
  void clearScore() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.int get ms => $_getIZ(3);
  @$pb.TagNumber(4)
  set ms($core.int value) => $_setUnsignedInt32(3, value);
  @$pb.TagNumber(4)
  $core.bool hasMs() => $_has(3);
  @$pb.TagNumber(4)
  void clearMs() => $_clearField(4);

  @$pb.TagNumber(5)
  $core.int get seed => $_getIZ(4);
  @$pb.TagNumber(5)
  set seed($core.int value) => $_setUnsignedInt32(4, value);
  @$pb.TagNumber(5)
  $core.bool hasSeed() => $_has(4);
  @$pb.TagNumber(5)
  void clearSeed() => $_clearField(5);
}

/// Ask for the records and challenges of the current city (answer: Board).
class BoardGet extends $pb.GeneratedMessage {
  factory BoardGet() => BoardGet._();

  BoardGet._();

  factory BoardGet.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      BoardGet()..mergeFromBuffer(data, registry);
  factory BoardGet.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      BoardGet()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'BoardGet',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: BoardGet.$_createMessage)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  BoardGet clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  BoardGet copyWith(void Function(BoardGet) updates) =>
      super.copyWith((message) => updates(message as BoardGet)) as BoardGet;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use BoardGet() / BoardGet.new instead')
  static BoardGet create() => BoardGet._();
  static $pb.GeneratedMessage $_createMessage() => BoardGet._();
  @$core.override
  BoardGet createEmptyInstance() => BoardGet._();
  @$core.pragma('dart2js:noInline')
  static BoardGet getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<BoardGet>(BoardGet.$_createMessage);
  static BoardGet? _defaultInstance;
}

/// Leave a sign at a place of the current city: a template and maybe a thing of the game.
class NotePut extends $pb.GeneratedMessage {
  factory NotePut({
    NoteKind? kind,
    Thing? thing,
    $core.int? xDm,
    $core.int? yDm,
  }) {
    final result = NotePut._();
    if (kind != null) result.kind = kind;
    if (thing != null) result.thing = thing;
    if (xDm != null) result.xDm = xDm;
    if (yDm != null) result.yDm = yDm;
    return result;
  }

  NotePut._();

  factory NotePut.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      NotePut()..mergeFromBuffer(data, registry);
  factory NotePut.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      NotePut()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'NotePut',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: NotePut.$_createMessage)
    ..aE<NoteKind>(1, _omitFieldNames ? '' : 'kind',
        enumValues: NoteKind.values)
    ..aOM<Thing>(2, _omitFieldNames ? '' : 'thing',
        subBuilder: Thing.$_createMessage)
    ..aI(3, _omitFieldNames ? '' : 'xDm', fieldType: $pb.PbFieldType.OS3)
    ..aI(4, _omitFieldNames ? '' : 'yDm', fieldType: $pb.PbFieldType.OS3)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  NotePut clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  NotePut copyWith(void Function(NotePut) updates) =>
      super.copyWith((message) => updates(message as NotePut)) as NotePut;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use NotePut() / NotePut.new instead')
  static NotePut create() => NotePut._();
  static $pb.GeneratedMessage $_createMessage() => NotePut._();
  @$core.override
  NotePut createEmptyInstance() => NotePut._();
  @$core.pragma('dart2js:noInline')
  static NotePut getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<NotePut>(NotePut.$_createMessage);
  static NotePut? _defaultInstance;

  @$pb.TagNumber(1)
  NoteKind get kind => $_getN(0);
  @$pb.TagNumber(1)
  set kind(NoteKind value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasKind() => $_has(0);
  @$pb.TagNumber(1)
  void clearKind() => $_clearField(1);

  @$pb.TagNumber(2)
  Thing get thing => $_getN(1);
  @$pb.TagNumber(2)
  set thing(Thing value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasThing() => $_has(1);
  @$pb.TagNumber(2)
  void clearThing() => $_clearField(2);
  @$pb.TagNumber(2)
  Thing ensureThing() => $_ensure(1);

  @$pb.TagNumber(3)
  $core.int get xDm => $_getIZ(2);
  @$pb.TagNumber(3)
  set xDm($core.int value) => $_setSignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasXDm() => $_has(2);
  @$pb.TagNumber(3)
  void clearXDm() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.int get yDm => $_getIZ(3);
  @$pb.TagNumber(4)
  set yDm($core.int value) => $_setSignedInt32(3, value);
  @$pb.TagNumber(4)
  $core.bool hasYDm() => $_has(3);
  @$pb.TagNumber(4)
  void clearYDm() => $_clearField(4);
}

/// Ask for the signs around the own car (answer: Notes).
class NotesGet extends $pb.GeneratedMessage {
  factory NotesGet() => NotesGet._();

  NotesGet._();

  factory NotesGet.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      NotesGet()..mergeFromBuffer(data, registry);
  factory NotesGet.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      NotesGet()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'NotesGet',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: NotesGet.$_createMessage)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  NotesGet clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  NotesGet copyWith(void Function(NotesGet) updates) =>
      super.copyWith((message) => updates(message as NotesGet)) as NotesGet;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use NotesGet() / NotesGet.new instead')
  static NotesGet create() => NotesGet._();
  static $pb.GeneratedMessage $_createMessage() => NotesGet._();
  @$core.override
  NotesGet createEmptyInstance() => NotesGet._();
  @$core.pragma('dart2js:noInline')
  static NotesGet getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<NotesGet>(NotesGet.$_createMessage);
  static NotesGet? _defaultInstance;
}

/// Thank for a sign (a honk close to it); both get a little cash (specs/economy.md v3).
class NoteThank extends $pb.GeneratedMessage {
  factory NoteThank({
    $core.int? note,
  }) {
    final result = NoteThank._();
    if (note != null) result.note = note;
    return result;
  }

  NoteThank._();

  factory NoteThank.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      NoteThank()..mergeFromBuffer(data, registry);
  factory NoteThank.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      NoteThank()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'NoteThank',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: NoteThank.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'note', fieldType: $pb.PbFieldType.OU3)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  NoteThank clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  NoteThank copyWith(void Function(NoteThank) updates) =>
      super.copyWith((message) => updates(message as NoteThank)) as NoteThank;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use NoteThank() / NoteThank.new instead')
  static NoteThank create() => NoteThank._();
  static $pb.GeneratedMessage $_createMessage() => NoteThank._();
  @$core.override
  NoteThank createEmptyInstance() => NoteThank._();
  @$core.pragma('dart2js:noInline')
  static NoteThank getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<NoteThank>(NoteThank.$_createMessage);
  static NoteThank? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get note => $_getIZ(0);
  @$pb.TagNumber(1)
  set note($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasNote() => $_has(0);
  @$pb.TagNumber(1)
  void clearNote() => $_clearField(1);
}

/// Take down an own sign.
class NoteDel extends $pb.GeneratedMessage {
  factory NoteDel({
    $core.int? note,
  }) {
    final result = NoteDel._();
    if (note != null) result.note = note;
    return result;
  }

  NoteDel._();

  factory NoteDel.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      NoteDel()..mergeFromBuffer(data, registry);
  factory NoteDel.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      NoteDel()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'NoteDel',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: NoteDel.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'note', fieldType: $pb.PbFieldType.OU3)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  NoteDel clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  NoteDel copyWith(void Function(NoteDel) updates) =>
      super.copyWith((message) => updates(message as NoteDel)) as NoteDel;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use NoteDel() / NoteDel.new instead')
  static NoteDel create() => NoteDel._();
  static $pb.GeneratedMessage $_createMessage() => NoteDel._();
  @$core.override
  NoteDel createEmptyInstance() => NoteDel._();
  @$core.pragma('dart2js:noInline')
  static NoteDel getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<NoteDel>(NoteDel.$_createMessage);
  static NoteDel? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get note => $_getIZ(0);
  @$pb.TagNumber(1)
  set note($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasNote() => $_has(0);
  @$pb.TagNumber(1)
  void clearNote() => $_clearField(1);
}

/// A piece of the own drive for the traces (specs/coop.md v5 "Stopy"): the first sample in full,
/// then per sample five numbers in d: dt_ds (1..50), dx_dm, dy_dm, dheading (-512..511), layer.
class TracePart extends $pb.GeneratedMessage {
  factory TracePart({
    $core.int? gapDs,
    $core.int? xDm,
    $core.int? yDm,
    $core.int? heading,
    $core.int? layer,
    $core.Iterable<$core.int>? d,
  }) {
    final result = TracePart._();
    if (gapDs != null) result.gapDs = gapDs;
    if (xDm != null) result.xDm = xDm;
    if (yDm != null) result.yDm = yDm;
    if (heading != null) result.heading = heading;
    if (layer != null) result.layer = layer;
    if (d != null) result.d.addAll(d);
    return result;
  }

  TracePart._();

  factory TracePart.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      TracePart()..mergeFromBuffer(data, registry);
  factory TracePart.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      TracePart()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'TracePart',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: TracePart.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'gapDs', fieldType: $pb.PbFieldType.OU3)
    ..aI(2, _omitFieldNames ? '' : 'xDm', fieldType: $pb.PbFieldType.OS3)
    ..aI(3, _omitFieldNames ? '' : 'yDm', fieldType: $pb.PbFieldType.OS3)
    ..aI(4, _omitFieldNames ? '' : 'heading', fieldType: $pb.PbFieldType.OU3)
    ..aI(5, _omitFieldNames ? '' : 'layer', fieldType: $pb.PbFieldType.OS3)
    ..p<$core.int>(6, _omitFieldNames ? '' : 'd', $pb.PbFieldType.KS3)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  TracePart clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  TracePart copyWith(void Function(TracePart) updates) =>
      super.copyWith((message) => updates(message as TracePart)) as TracePart;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use TracePart() / TracePart.new instead')
  static TracePart create() => TracePart._();
  static $pb.GeneratedMessage $_createMessage() => TracePart._();
  @$core.override
  TracePart createEmptyInstance() => TracePart._();
  @$core.pragma('dart2js:noInline')
  static TracePart getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<TracePart>(TracePart.$_createMessage);
  static TracePart? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get gapDs => $_getIZ(0);
  @$pb.TagNumber(1)
  set gapDs($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasGapDs() => $_has(0);
  @$pb.TagNumber(1)
  void clearGapDs() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.int get xDm => $_getIZ(1);
  @$pb.TagNumber(2)
  set xDm($core.int value) => $_setSignedInt32(1, value);
  @$pb.TagNumber(2)
  $core.bool hasXDm() => $_has(1);
  @$pb.TagNumber(2)
  void clearXDm() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.int get yDm => $_getIZ(2);
  @$pb.TagNumber(3)
  set yDm($core.int value) => $_setSignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasYDm() => $_has(2);
  @$pb.TagNumber(3)
  void clearYDm() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.int get heading => $_getIZ(3);
  @$pb.TagNumber(4)
  set heading($core.int value) => $_setUnsignedInt32(3, value);
  @$pb.TagNumber(4)
  $core.bool hasHeading() => $_has(3);
  @$pb.TagNumber(4)
  void clearHeading() => $_clearField(4);

  @$pb.TagNumber(5)
  $core.int get layer => $_getIZ(4);
  @$pb.TagNumber(5)
  set layer($core.int value) => $_setSignedInt32(4, value);
  @$pb.TagNumber(5)
  $core.bool hasLayer() => $_has(4);
  @$pb.TagNumber(5)
  void clearLayer() => $_clearField(5);

  @$pb.TagNumber(6)
  $pb.PbList<$core.int> get d => $_getList(5);
}

/// Ask for traces of other people near the own car (answer: Traces).
class TracesGet extends $pb.GeneratedMessage {
  factory TracesGet() => TracesGet._();

  TracesGet._();

  factory TracesGet.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      TracesGet()..mergeFromBuffer(data, registry);
  factory TracesGet.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      TracesGet()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'TracesGet',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: TracesGet.$_createMessage)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  TracesGet clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  TracesGet copyWith(void Function(TracesGet) updates) =>
      super.copyWith((message) => updates(message as TracesGet)) as TracesGet;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use TracesGet() / TracesGet.new instead')
  static TracesGet create() => TracesGet._();
  static $pb.GeneratedMessage $_createMessage() => TracesGet._();
  @$core.override
  TracesGet createEmptyInstance() => TracesGet._();
  @$core.pragma('dart2js:noInline')
  static TracesGet getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<TracesGet>(TracesGet.$_createMessage);
  static TracesGet? _defaultInstance;
}

/// The traces switch went off: the server deletes the own traces and forgets the current one.
class TraceClear extends $pb.GeneratedMessage {
  factory TraceClear() => TraceClear._();

  TraceClear._();

  factory TraceClear.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      TraceClear()..mergeFromBuffer(data, registry);
  factory TraceClear.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      TraceClear()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'TraceClear',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: TraceClear.$_createMessage)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  TraceClear clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  TraceClear copyWith(void Function(TraceClear) updates) =>
      super.copyWith((message) => updates(message as TraceClear)) as TraceClear;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use TraceClear() / TraceClear.new instead')
  static TraceClear create() => TraceClear._();
  static $pb.GeneratedMessage $_createMessage() => TraceClear._();
  @$core.override
  TraceClear createEmptyInstance() => TraceClear._();
  @$core.pragma('dart2js:noInline')
  static TraceClear getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<TraceClear>(TraceClear.$_createMessage);
  static TraceClear? _defaultInstance;
}

/// After ACCEPT of INVITE_GAME the inviter opens a match with the one who accepted.
class MatchNew extends $pb.GeneratedMessage {
  factory MatchNew({
    $core.int? to,
    MatchMode? mode,
    $core.int? spot,
    $core.int? level,
  }) {
    final result = MatchNew._();
    if (to != null) result.to = to;
    if (mode != null) result.mode = mode;
    if (spot != null) result.spot = spot;
    if (level != null) result.level = level;
    return result;
  }

  MatchNew._();

  factory MatchNew.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      MatchNew()..mergeFromBuffer(data, registry);
  factory MatchNew.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      MatchNew()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'MatchNew',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: MatchNew.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'to', fieldType: $pb.PbFieldType.OU3)
    ..aE<MatchMode>(2, _omitFieldNames ? '' : 'mode',
        enumValues: MatchMode.values)
    ..aI(3, _omitFieldNames ? '' : 'spot', fieldType: $pb.PbFieldType.OU3)
    ..aI(4, _omitFieldNames ? '' : 'level', fieldType: $pb.PbFieldType.OU3)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  MatchNew clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  MatchNew copyWith(void Function(MatchNew) updates) =>
      super.copyWith((message) => updates(message as MatchNew)) as MatchNew;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use MatchNew() / MatchNew.new instead')
  static MatchNew create() => MatchNew._();
  static $pb.GeneratedMessage $_createMessage() => MatchNew._();
  @$core.override
  MatchNew createEmptyInstance() => MatchNew._();
  @$core.pragma('dart2js:noInline')
  static MatchNew getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<MatchNew>(MatchNew.$_createMessage);
  static MatchNew? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get to => $_getIZ(0);
  @$pb.TagNumber(1)
  set to($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasTo() => $_has(0);
  @$pb.TagNumber(1)
  void clearTo() => $_clearField(1);

  @$pb.TagNumber(2)
  MatchMode get mode => $_getN(1);
  @$pb.TagNumber(2)
  set mode(MatchMode value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasMode() => $_has(1);
  @$pb.TagNumber(2)
  void clearMode() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.int get spot => $_getIZ(2);
  @$pb.TagNumber(3)
  set spot($core.int value) => $_setUnsignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasSpot() => $_has(2);
  @$pb.TagNumber(3)
  void clearSpot() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.int get level => $_getIZ(3);
  @$pb.TagNumber(4)
  set level($core.int value) => $_setUnsignedInt32(3, value);
  @$pb.TagNumber(4)
  $core.bool hasLevel() => $_has(3);
  @$pb.TagNumber(4)
  void clearLevel() => $_clearField(4);
}

/// The own car is at the spot (or the game is set up): the other sees "waiting for you".
class MatchReady extends $pb.GeneratedMessage {
  factory MatchReady({
    $core.int? match,
    $core.int? fp,
  }) {
    final result = MatchReady._();
    if (match != null) result.match = match;
    if (fp != null) result.fp = fp;
    return result;
  }

  MatchReady._();

  factory MatchReady.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      MatchReady()..mergeFromBuffer(data, registry);
  factory MatchReady.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      MatchReady()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'MatchReady',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: MatchReady.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'match', fieldType: $pb.PbFieldType.OU3)
    ..aI(2, _omitFieldNames ? '' : 'fp', fieldType: $pb.PbFieldType.OU3)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  MatchReady clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  MatchReady copyWith(void Function(MatchReady) updates) =>
      super.copyWith((message) => updates(message as MatchReady)) as MatchReady;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use MatchReady() / MatchReady.new instead')
  static MatchReady create() => MatchReady._();
  static $pb.GeneratedMessage $_createMessage() => MatchReady._();
  @$core.override
  MatchReady createEmptyInstance() => MatchReady._();
  @$core.pragma('dart2js:noInline')
  static MatchReady getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<MatchReady>(MatchReady.$_createMessage);
  static MatchReady? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get match => $_getIZ(0);
  @$pb.TagNumber(1)
  set match($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasMatch() => $_has(0);
  @$pb.TagNumber(1)
  void clearMatch() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.int get fp => $_getIZ(1);
  @$pb.TagNumber(2)
  set fp($core.int value) => $_setUnsignedInt32(1, value);
  @$pb.TagNumber(2)
  $core.bool hasFp() => $_has(1);
  @$pb.TagNumber(2)
  void clearFp() => $_clearField(2);
}

/// Live progress of the own game (same task), at most every coop.match_progress_s.
class MatchProgress extends $pb.GeneratedMessage {
  factory MatchProgress({
    $core.int? match,
    $core.int? step,
    $core.int? score,
  }) {
    final result = MatchProgress._();
    if (match != null) result.match = match;
    if (step != null) result.step = step;
    if (score != null) result.score = score;
    return result;
  }

  MatchProgress._();

  factory MatchProgress.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      MatchProgress()..mergeFromBuffer(data, registry);
  factory MatchProgress.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      MatchProgress()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'MatchProgress',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: MatchProgress.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'match', fieldType: $pb.PbFieldType.OU3)
    ..aI(2, _omitFieldNames ? '' : 'step', fieldType: $pb.PbFieldType.OU3)
    ..aI(3, _omitFieldNames ? '' : 'score', fieldType: $pb.PbFieldType.OS3)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  MatchProgress clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  MatchProgress copyWith(void Function(MatchProgress) updates) =>
      super.copyWith((message) => updates(message as MatchProgress))
          as MatchProgress;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use MatchProgress() / MatchProgress.new instead')
  static MatchProgress create() => MatchProgress._();
  static $pb.GeneratedMessage $_createMessage() => MatchProgress._();
  @$core.override
  MatchProgress createEmptyInstance() => MatchProgress._();
  @$core.pragma('dart2js:noInline')
  static MatchProgress getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<MatchProgress>(
          MatchProgress.$_createMessage);
  static MatchProgress? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get match => $_getIZ(0);
  @$pb.TagNumber(1)
  set match($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasMatch() => $_has(0);
  @$pb.TagNumber(1)
  void clearMatch() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.int get step => $_getIZ(1);
  @$pb.TagNumber(2)
  set step($core.int value) => $_setUnsignedInt32(1, value);
  @$pb.TagNumber(2)
  $core.bool hasStep() => $_has(1);
  @$pb.TagNumber(2)
  void clearStep() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.int get score => $_getIZ(2);
  @$pb.TagNumber(3)
  set score($core.int value) => $_setSignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasScore() => $_has(2);
  @$pb.TagNumber(3)
  void clearScore() => $_clearField(3);
}

/// The own result of a same-task match (MinigameResult).
class MatchDone extends $pb.GeneratedMessage {
  factory MatchDone({
    $core.int? match,
    $core.int? stars,
    $core.int? score,
    $core.int? ms,
    $core.bool? aborted,
  }) {
    final result = MatchDone._();
    if (match != null) result.match = match;
    if (stars != null) result.stars = stars;
    if (score != null) result.score = score;
    if (ms != null) result.ms = ms;
    if (aborted != null) result.aborted = aborted;
    return result;
  }

  MatchDone._();

  factory MatchDone.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      MatchDone()..mergeFromBuffer(data, registry);
  factory MatchDone.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      MatchDone()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'MatchDone',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: MatchDone.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'match', fieldType: $pb.PbFieldType.OU3)
    ..aI(2, _omitFieldNames ? '' : 'stars', fieldType: $pb.PbFieldType.OU3)
    ..aI(3, _omitFieldNames ? '' : 'score', fieldType: $pb.PbFieldType.OS3)
    ..aI(4, _omitFieldNames ? '' : 'ms', fieldType: $pb.PbFieldType.OU3)
    ..aOB(5, _omitFieldNames ? '' : 'aborted')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  MatchDone clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  MatchDone copyWith(void Function(MatchDone) updates) =>
      super.copyWith((message) => updates(message as MatchDone)) as MatchDone;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use MatchDone() / MatchDone.new instead')
  static MatchDone create() => MatchDone._();
  static $pb.GeneratedMessage $_createMessage() => MatchDone._();
  @$core.override
  MatchDone createEmptyInstance() => MatchDone._();
  @$core.pragma('dart2js:noInline')
  static MatchDone getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<MatchDone>(MatchDone.$_createMessage);
  static MatchDone? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get match => $_getIZ(0);
  @$pb.TagNumber(1)
  set match($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasMatch() => $_has(0);
  @$pb.TagNumber(1)
  void clearMatch() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.int get stars => $_getIZ(1);
  @$pb.TagNumber(2)
  set stars($core.int value) => $_setUnsignedInt32(1, value);
  @$pb.TagNumber(2)
  $core.bool hasStars() => $_has(1);
  @$pb.TagNumber(2)
  void clearStars() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.int get score => $_getIZ(2);
  @$pb.TagNumber(3)
  set score($core.int value) => $_setSignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasScore() => $_has(2);
  @$pb.TagNumber(3)
  void clearScore() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.int get ms => $_getIZ(3);
  @$pb.TagNumber(4)
  set ms($core.int value) => $_setUnsignedInt32(3, value);
  @$pb.TagNumber(4)
  $core.bool hasMs() => $_has(3);
  @$pb.TagNumber(4)
  void clearMs() => $_clearField(4);

  @$pb.TagNumber(5)
  $core.bool get aborted => $_getBF(4);
  @$pb.TagNumber(5)
  set aborted($core.bool value) => $_setBool(4, value);
  @$pb.TagNumber(5)
  $core.bool hasAborted() => $_has(4);
  @$pb.TagNumber(5)
  void clearAborted() => $_clearField(5);
}

/// Leave a match (not started: cancel; at a table: give up and lose; same task: as aborted).
class MatchLeave extends $pb.GeneratedMessage {
  factory MatchLeave({
    $core.int? match,
  }) {
    final result = MatchLeave._();
    if (match != null) result.match = match;
    return result;
  }

  MatchLeave._();

  factory MatchLeave.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      MatchLeave()..mergeFromBuffer(data, registry);
  factory MatchLeave.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      MatchLeave()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'MatchLeave',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: MatchLeave.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'match', fieldType: $pb.PbFieldType.OU3)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  MatchLeave clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  MatchLeave copyWith(void Function(MatchLeave) updates) =>
      super.copyWith((message) => updates(message as MatchLeave)) as MatchLeave;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use MatchLeave() / MatchLeave.new instead')
  static MatchLeave create() => MatchLeave._();
  static $pb.GeneratedMessage $_createMessage() => MatchLeave._();
  @$core.override
  MatchLeave createEmptyInstance() => MatchLeave._();
  @$core.pragma('dart2js:noInline')
  static MatchLeave getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<MatchLeave>(MatchLeave.$_createMessage);
  static MatchLeave? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get match => $_getIZ(0);
  @$pb.TagNumber(1)
  set match($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasMatch() => $_has(0);
  @$pb.TagNumber(1)
  void clearMatch() => $_clearField(1);
}

/// One move at a table: the action as numbers (specs/coop.md v6 "Tah jako čísla") and the
/// fingerprint of the state after it. next = seat to move after it (1 host, 2 guest, 0 game over).
class Move extends $pb.GeneratedMessage {
  factory Move({
    $core.int? match,
    $core.int? ply,
    $core.Iterable<$core.int>? a,
    $core.int? fp,
    $core.int? next,
  }) {
    final result = Move._();
    if (match != null) result.match = match;
    if (ply != null) result.ply = ply;
    if (a != null) result.a.addAll(a);
    if (fp != null) result.fp = fp;
    if (next != null) result.next = next;
    return result;
  }

  Move._();

  factory Move.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Move()..mergeFromBuffer(data, registry);
  factory Move.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Move()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Move',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: Move.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'match', fieldType: $pb.PbFieldType.OU3)
    ..aI(2, _omitFieldNames ? '' : 'ply', fieldType: $pb.PbFieldType.OU3)
    ..p<$core.int>(3, _omitFieldNames ? '' : 'a', $pb.PbFieldType.KS3)
    ..aI(4, _omitFieldNames ? '' : 'fp', fieldType: $pb.PbFieldType.OU3)
    ..aI(5, _omitFieldNames ? '' : 'next', fieldType: $pb.PbFieldType.OU3)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Move clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Move copyWith(void Function(Move) updates) =>
      super.copyWith((message) => updates(message as Move)) as Move;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use Move() / Move.new instead')
  static Move create() => Move._();
  static $pb.GeneratedMessage $_createMessage() => Move._();
  @$core.override
  Move createEmptyInstance() => Move._();
  @$core.pragma('dart2js:noInline')
  static Move getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<Move>(Move.$_createMessage);
  static Move? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get match => $_getIZ(0);
  @$pb.TagNumber(1)
  set match($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasMatch() => $_has(0);
  @$pb.TagNumber(1)
  void clearMatch() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.int get ply => $_getIZ(1);
  @$pb.TagNumber(2)
  set ply($core.int value) => $_setUnsignedInt32(1, value);
  @$pb.TagNumber(2)
  $core.bool hasPly() => $_has(1);
  @$pb.TagNumber(2)
  void clearPly() => $_clearField(2);

  @$pb.TagNumber(3)
  $pb.PbList<$core.int> get a => $_getList(2);

  @$pb.TagNumber(4)
  $core.int get fp => $_getIZ(3);
  @$pb.TagNumber(4)
  set fp($core.int value) => $_setUnsignedInt32(3, value);
  @$pb.TagNumber(4)
  $core.bool hasFp() => $_has(3);
  @$pb.TagNumber(4)
  void clearFp() => $_clearField(4);

  @$pb.TagNumber(5)
  $core.int get next => $_getIZ(4);
  @$pb.TagNumber(5)
  set next($core.int value) => $_setUnsignedInt32(4, value);
  @$pb.TagNumber(5)
  $core.bool hasNext() => $_has(4);
  @$pb.TagNumber(5)
  void clearNext() => $_clearField(5);
}

/// The other seat applied the move: its fingerprint and next seat must equal the mover's.
class MoveAck extends $pb.GeneratedMessage {
  factory MoveAck({
    $core.int? match,
    $core.int? ply,
    $core.int? fp,
    $core.int? next,
  }) {
    final result = MoveAck._();
    if (match != null) result.match = match;
    if (ply != null) result.ply = ply;
    if (fp != null) result.fp = fp;
    if (next != null) result.next = next;
    return result;
  }

  MoveAck._();

  factory MoveAck.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      MoveAck()..mergeFromBuffer(data, registry);
  factory MoveAck.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      MoveAck()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'MoveAck',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: MoveAck.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'match', fieldType: $pb.PbFieldType.OU3)
    ..aI(2, _omitFieldNames ? '' : 'ply', fieldType: $pb.PbFieldType.OU3)
    ..aI(3, _omitFieldNames ? '' : 'fp', fieldType: $pb.PbFieldType.OU3)
    ..aI(4, _omitFieldNames ? '' : 'next', fieldType: $pb.PbFieldType.OU3)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  MoveAck clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  MoveAck copyWith(void Function(MoveAck) updates) =>
      super.copyWith((message) => updates(message as MoveAck)) as MoveAck;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use MoveAck() / MoveAck.new instead')
  static MoveAck create() => MoveAck._();
  static $pb.GeneratedMessage $_createMessage() => MoveAck._();
  @$core.override
  MoveAck createEmptyInstance() => MoveAck._();
  @$core.pragma('dart2js:noInline')
  static MoveAck getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<MoveAck>(MoveAck.$_createMessage);
  static MoveAck? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get match => $_getIZ(0);
  @$pb.TagNumber(1)
  set match($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasMatch() => $_has(0);
  @$pb.TagNumber(1)
  void clearMatch() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.int get ply => $_getIZ(1);
  @$pb.TagNumber(2)
  set ply($core.int value) => $_setUnsignedInt32(1, value);
  @$pb.TagNumber(2)
  $core.bool hasPly() => $_has(1);
  @$pb.TagNumber(2)
  void clearPly() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.int get fp => $_getIZ(2);
  @$pb.TagNumber(3)
  set fp($core.int value) => $_setUnsignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasFp() => $_has(2);
  @$pb.TagNumber(3)
  void clearFp() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.int get next => $_getIZ(3);
  @$pb.TagNumber(4)
  set next($core.int value) => $_setUnsignedInt32(3, value);
  @$pb.TagNumber(4)
  $core.bool hasNext() => $_has(3);
  @$pb.TagNumber(4)
  void clearNext() => $_clearField(4);
}

enum ServerMsg_Body {
  welcome,
  room,
  peerJoin,
  peerLeave,
  poses,
  dots,
  signal,
  pong,
  refused,
  partyCode,
  nameSet,
  contactOffer,
  contacts,
  board,
  notes,
  thanks,
  traces,
  match,
  matchPeer,
  matchGo,
  moveIn,
  matchEnd,
  meetShotGo,
  partyWeek,
  raceOpen,
  raceRefuse,
  raceField,
  raceState,
  raceHit,
  raceEnd,
  notSet
}

class ServerMsg extends $pb.GeneratedMessage {
  factory ServerMsg({
    Welcome? welcome,
    Room? room,
    PeerJoin? peerJoin,
    PeerLeave? peerLeave,
    Poses? poses,
    Dots? dots,
    SignalIn? signal,
    Pong? pong,
    Refused? refused,
    PartyCode? partyCode,
    NameSet? nameSet,
    ContactOffer? contactOffer,
    Contacts? contacts,
    Board? board,
    Notes? notes,
    Thanks? thanks,
    Traces? traces,
    Match? match,
    MatchPeer? matchPeer,
    MatchGo? matchGo,
    MoveIn? moveIn,
    MatchEnd? matchEnd,
    MeetShotGo? meetShotGo,
    PartyWeek? partyWeek,
    RaceOpen? raceOpen,
    RaceRefuse? raceRefuse,
    RaceField? raceField,
    RaceState? raceState,
    RaceHit? raceHit,
    RaceEnd? raceEnd,
  }) {
    final result = ServerMsg._();
    if (welcome != null) result.welcome = welcome;
    if (room != null) result.room = room;
    if (peerJoin != null) result.peerJoin = peerJoin;
    if (peerLeave != null) result.peerLeave = peerLeave;
    if (poses != null) result.poses = poses;
    if (dots != null) result.dots = dots;
    if (signal != null) result.signal = signal;
    if (pong != null) result.pong = pong;
    if (refused != null) result.refused = refused;
    if (partyCode != null) result.partyCode = partyCode;
    if (nameSet != null) result.nameSet = nameSet;
    if (contactOffer != null) result.contactOffer = contactOffer;
    if (contacts != null) result.contacts = contacts;
    if (board != null) result.board = board;
    if (notes != null) result.notes = notes;
    if (thanks != null) result.thanks = thanks;
    if (traces != null) result.traces = traces;
    if (match != null) result.match = match;
    if (matchPeer != null) result.matchPeer = matchPeer;
    if (matchGo != null) result.matchGo = matchGo;
    if (moveIn != null) result.moveIn = moveIn;
    if (matchEnd != null) result.matchEnd = matchEnd;
    if (meetShotGo != null) result.meetShotGo = meetShotGo;
    if (partyWeek != null) result.partyWeek = partyWeek;
    if (raceOpen != null) result.raceOpen = raceOpen;
    if (raceRefuse != null) result.raceRefuse = raceRefuse;
    if (raceField != null) result.raceField = raceField;
    if (raceState != null) result.raceState = raceState;
    if (raceHit != null) result.raceHit = raceHit;
    if (raceEnd != null) result.raceEnd = raceEnd;
    return result;
  }

  ServerMsg._();

  factory ServerMsg.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      ServerMsg()..mergeFromBuffer(data, registry);
  factory ServerMsg.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      ServerMsg()..mergeFromJson(json, registry);

  static const $core.Map<$core.int, ServerMsg_Body> _ServerMsg_BodyByTag = {
    1: ServerMsg_Body.welcome,
    2: ServerMsg_Body.room,
    3: ServerMsg_Body.peerJoin,
    4: ServerMsg_Body.peerLeave,
    5: ServerMsg_Body.poses,
    6: ServerMsg_Body.dots,
    7: ServerMsg_Body.signal,
    8: ServerMsg_Body.pong,
    9: ServerMsg_Body.refused,
    10: ServerMsg_Body.partyCode,
    11: ServerMsg_Body.nameSet,
    12: ServerMsg_Body.contactOffer,
    13: ServerMsg_Body.contacts,
    14: ServerMsg_Body.board,
    15: ServerMsg_Body.notes,
    16: ServerMsg_Body.thanks,
    17: ServerMsg_Body.traces,
    18: ServerMsg_Body.match,
    19: ServerMsg_Body.matchPeer,
    20: ServerMsg_Body.matchGo,
    21: ServerMsg_Body.moveIn,
    22: ServerMsg_Body.matchEnd,
    23: ServerMsg_Body.meetShotGo,
    24: ServerMsg_Body.partyWeek,
    25: ServerMsg_Body.raceOpen,
    26: ServerMsg_Body.raceRefuse,
    27: ServerMsg_Body.raceField,
    28: ServerMsg_Body.raceState,
    29: ServerMsg_Body.raceHit,
    30: ServerMsg_Body.raceEnd,
    0: ServerMsg_Body.notSet
  };
  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ServerMsg',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: ServerMsg.$_createMessage)
    ..oo(0, [
      1,
      2,
      3,
      4,
      5,
      6,
      7,
      8,
      9,
      10,
      11,
      12,
      13,
      14,
      15,
      16,
      17,
      18,
      19,
      20,
      21,
      22,
      23,
      24,
      25,
      26,
      27,
      28,
      29,
      30
    ])
    ..aOM<Welcome>(1, _omitFieldNames ? '' : 'welcome',
        subBuilder: Welcome.$_createMessage)
    ..aOM<Room>(2, _omitFieldNames ? '' : 'room',
        subBuilder: Room.$_createMessage)
    ..aOM<PeerJoin>(3, _omitFieldNames ? '' : 'peerJoin',
        subBuilder: PeerJoin.$_createMessage)
    ..aOM<PeerLeave>(4, _omitFieldNames ? '' : 'peerLeave',
        subBuilder: PeerLeave.$_createMessage)
    ..aOM<Poses>(5, _omitFieldNames ? '' : 'poses',
        subBuilder: Poses.$_createMessage)
    ..aOM<Dots>(6, _omitFieldNames ? '' : 'dots',
        subBuilder: Dots.$_createMessage)
    ..aOM<SignalIn>(7, _omitFieldNames ? '' : 'signal',
        subBuilder: SignalIn.$_createMessage)
    ..aOM<Pong>(8, _omitFieldNames ? '' : 'pong',
        subBuilder: Pong.$_createMessage)
    ..aOM<Refused>(9, _omitFieldNames ? '' : 'refused',
        subBuilder: Refused.$_createMessage)
    ..aOM<PartyCode>(10, _omitFieldNames ? '' : 'partyCode',
        subBuilder: PartyCode.$_createMessage)
    ..aOM<NameSet>(11, _omitFieldNames ? '' : 'nameSet',
        subBuilder: NameSet.$_createMessage)
    ..aOM<ContactOffer>(12, _omitFieldNames ? '' : 'contactOffer',
        subBuilder: ContactOffer.$_createMessage)
    ..aOM<Contacts>(13, _omitFieldNames ? '' : 'contacts',
        subBuilder: Contacts.$_createMessage)
    ..aOM<Board>(14, _omitFieldNames ? '' : 'board',
        subBuilder: Board.$_createMessage)
    ..aOM<Notes>(15, _omitFieldNames ? '' : 'notes',
        subBuilder: Notes.$_createMessage)
    ..aOM<Thanks>(16, _omitFieldNames ? '' : 'thanks',
        subBuilder: Thanks.$_createMessage)
    ..aOM<Traces>(17, _omitFieldNames ? '' : 'traces',
        subBuilder: Traces.$_createMessage)
    ..aOM<Match>(18, _omitFieldNames ? '' : 'match',
        subBuilder: Match.$_createMessage)
    ..aOM<MatchPeer>(19, _omitFieldNames ? '' : 'matchPeer',
        subBuilder: MatchPeer.$_createMessage)
    ..aOM<MatchGo>(20, _omitFieldNames ? '' : 'matchGo',
        subBuilder: MatchGo.$_createMessage)
    ..aOM<MoveIn>(21, _omitFieldNames ? '' : 'moveIn',
        subBuilder: MoveIn.$_createMessage)
    ..aOM<MatchEnd>(22, _omitFieldNames ? '' : 'matchEnd',
        subBuilder: MatchEnd.$_createMessage)
    ..aOM<MeetShotGo>(23, _omitFieldNames ? '' : 'meetShotGo',
        subBuilder: MeetShotGo.$_createMessage)
    ..aOM<PartyWeek>(24, _omitFieldNames ? '' : 'partyWeek',
        subBuilder: PartyWeek.$_createMessage)
    ..aOM<RaceOpen>(25, _omitFieldNames ? '' : 'raceOpen',
        subBuilder: RaceOpen.$_createMessage)
    ..aOM<RaceRefuse>(26, _omitFieldNames ? '' : 'raceRefuse',
        subBuilder: RaceRefuse.$_createMessage)
    ..aOM<RaceField>(27, _omitFieldNames ? '' : 'raceField',
        subBuilder: RaceField.$_createMessage)
    ..aOM<RaceState>(28, _omitFieldNames ? '' : 'raceState',
        subBuilder: RaceState.$_createMessage)
    ..aOM<RaceHit>(29, _omitFieldNames ? '' : 'raceHit',
        subBuilder: RaceHit.$_createMessage)
    ..aOM<RaceEnd>(30, _omitFieldNames ? '' : 'raceEnd',
        subBuilder: RaceEnd.$_createMessage)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ServerMsg clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ServerMsg copyWith(void Function(ServerMsg) updates) =>
      super.copyWith((message) => updates(message as ServerMsg)) as ServerMsg;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use ServerMsg() / ServerMsg.new instead')
  static ServerMsg create() => ServerMsg._();
  static $pb.GeneratedMessage $_createMessage() => ServerMsg._();
  @$core.override
  ServerMsg createEmptyInstance() => ServerMsg._();
  @$core.pragma('dart2js:noInline')
  static ServerMsg getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<ServerMsg>(ServerMsg.$_createMessage);
  static ServerMsg? _defaultInstance;

  @$pb.TagNumber(1)
  @$pb.TagNumber(2)
  @$pb.TagNumber(3)
  @$pb.TagNumber(4)
  @$pb.TagNumber(5)
  @$pb.TagNumber(6)
  @$pb.TagNumber(7)
  @$pb.TagNumber(8)
  @$pb.TagNumber(9)
  @$pb.TagNumber(10)
  @$pb.TagNumber(11)
  @$pb.TagNumber(12)
  @$pb.TagNumber(13)
  @$pb.TagNumber(14)
  @$pb.TagNumber(15)
  @$pb.TagNumber(16)
  @$pb.TagNumber(17)
  @$pb.TagNumber(18)
  @$pb.TagNumber(19)
  @$pb.TagNumber(20)
  @$pb.TagNumber(21)
  @$pb.TagNumber(22)
  @$pb.TagNumber(23)
  @$pb.TagNumber(24)
  @$pb.TagNumber(25)
  @$pb.TagNumber(26)
  @$pb.TagNumber(27)
  @$pb.TagNumber(28)
  @$pb.TagNumber(29)
  @$pb.TagNumber(30)
  ServerMsg_Body whichBody() => _ServerMsg_BodyByTag[$_whichOneof(0)]!;
  @$pb.TagNumber(1)
  @$pb.TagNumber(2)
  @$pb.TagNumber(3)
  @$pb.TagNumber(4)
  @$pb.TagNumber(5)
  @$pb.TagNumber(6)
  @$pb.TagNumber(7)
  @$pb.TagNumber(8)
  @$pb.TagNumber(9)
  @$pb.TagNumber(10)
  @$pb.TagNumber(11)
  @$pb.TagNumber(12)
  @$pb.TagNumber(13)
  @$pb.TagNumber(14)
  @$pb.TagNumber(15)
  @$pb.TagNumber(16)
  @$pb.TagNumber(17)
  @$pb.TagNumber(18)
  @$pb.TagNumber(19)
  @$pb.TagNumber(20)
  @$pb.TagNumber(21)
  @$pb.TagNumber(22)
  @$pb.TagNumber(23)
  @$pb.TagNumber(24)
  @$pb.TagNumber(25)
  @$pb.TagNumber(26)
  @$pb.TagNumber(27)
  @$pb.TagNumber(28)
  @$pb.TagNumber(29)
  @$pb.TagNumber(30)
  void clearBody() => $_clearField($_whichOneof(0));

  @$pb.TagNumber(1)
  Welcome get welcome => $_getN(0);
  @$pb.TagNumber(1)
  set welcome(Welcome value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasWelcome() => $_has(0);
  @$pb.TagNumber(1)
  void clearWelcome() => $_clearField(1);
  @$pb.TagNumber(1)
  Welcome ensureWelcome() => $_ensure(0);

  @$pb.TagNumber(2)
  Room get room => $_getN(1);
  @$pb.TagNumber(2)
  set room(Room value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasRoom() => $_has(1);
  @$pb.TagNumber(2)
  void clearRoom() => $_clearField(2);
  @$pb.TagNumber(2)
  Room ensureRoom() => $_ensure(1);

  @$pb.TagNumber(3)
  PeerJoin get peerJoin => $_getN(2);
  @$pb.TagNumber(3)
  set peerJoin(PeerJoin value) => $_setField(3, value);
  @$pb.TagNumber(3)
  $core.bool hasPeerJoin() => $_has(2);
  @$pb.TagNumber(3)
  void clearPeerJoin() => $_clearField(3);
  @$pb.TagNumber(3)
  PeerJoin ensurePeerJoin() => $_ensure(2);

  @$pb.TagNumber(4)
  PeerLeave get peerLeave => $_getN(3);
  @$pb.TagNumber(4)
  set peerLeave(PeerLeave value) => $_setField(4, value);
  @$pb.TagNumber(4)
  $core.bool hasPeerLeave() => $_has(3);
  @$pb.TagNumber(4)
  void clearPeerLeave() => $_clearField(4);
  @$pb.TagNumber(4)
  PeerLeave ensurePeerLeave() => $_ensure(3);

  @$pb.TagNumber(5)
  Poses get poses => $_getN(4);
  @$pb.TagNumber(5)
  set poses(Poses value) => $_setField(5, value);
  @$pb.TagNumber(5)
  $core.bool hasPoses() => $_has(4);
  @$pb.TagNumber(5)
  void clearPoses() => $_clearField(5);
  @$pb.TagNumber(5)
  Poses ensurePoses() => $_ensure(4);

  @$pb.TagNumber(6)
  Dots get dots => $_getN(5);
  @$pb.TagNumber(6)
  set dots(Dots value) => $_setField(6, value);
  @$pb.TagNumber(6)
  $core.bool hasDots() => $_has(5);
  @$pb.TagNumber(6)
  void clearDots() => $_clearField(6);
  @$pb.TagNumber(6)
  Dots ensureDots() => $_ensure(5);

  @$pb.TagNumber(7)
  SignalIn get signal => $_getN(6);
  @$pb.TagNumber(7)
  set signal(SignalIn value) => $_setField(7, value);
  @$pb.TagNumber(7)
  $core.bool hasSignal() => $_has(6);
  @$pb.TagNumber(7)
  void clearSignal() => $_clearField(7);
  @$pb.TagNumber(7)
  SignalIn ensureSignal() => $_ensure(6);

  @$pb.TagNumber(8)
  Pong get pong => $_getN(7);
  @$pb.TagNumber(8)
  set pong(Pong value) => $_setField(8, value);
  @$pb.TagNumber(8)
  $core.bool hasPong() => $_has(7);
  @$pb.TagNumber(8)
  void clearPong() => $_clearField(8);
  @$pb.TagNumber(8)
  Pong ensurePong() => $_ensure(7);

  @$pb.TagNumber(9)
  Refused get refused => $_getN(8);
  @$pb.TagNumber(9)
  set refused(Refused value) => $_setField(9, value);
  @$pb.TagNumber(9)
  $core.bool hasRefused() => $_has(8);
  @$pb.TagNumber(9)
  void clearRefused() => $_clearField(9);
  @$pb.TagNumber(9)
  Refused ensureRefused() => $_ensure(8);

  @$pb.TagNumber(10)
  PartyCode get partyCode => $_getN(9);
  @$pb.TagNumber(10)
  set partyCode(PartyCode value) => $_setField(10, value);
  @$pb.TagNumber(10)
  $core.bool hasPartyCode() => $_has(9);
  @$pb.TagNumber(10)
  void clearPartyCode() => $_clearField(10);
  @$pb.TagNumber(10)
  PartyCode ensurePartyCode() => $_ensure(9);

  @$pb.TagNumber(11)
  NameSet get nameSet => $_getN(10);
  @$pb.TagNumber(11)
  set nameSet(NameSet value) => $_setField(11, value);
  @$pb.TagNumber(11)
  $core.bool hasNameSet() => $_has(10);
  @$pb.TagNumber(11)
  void clearNameSet() => $_clearField(11);
  @$pb.TagNumber(11)
  NameSet ensureNameSet() => $_ensure(10);

  @$pb.TagNumber(12)
  ContactOffer get contactOffer => $_getN(11);
  @$pb.TagNumber(12)
  set contactOffer(ContactOffer value) => $_setField(12, value);
  @$pb.TagNumber(12)
  $core.bool hasContactOffer() => $_has(11);
  @$pb.TagNumber(12)
  void clearContactOffer() => $_clearField(12);
  @$pb.TagNumber(12)
  ContactOffer ensureContactOffer() => $_ensure(11);

  @$pb.TagNumber(13)
  Contacts get contacts => $_getN(12);
  @$pb.TagNumber(13)
  set contacts(Contacts value) => $_setField(13, value);
  @$pb.TagNumber(13)
  $core.bool hasContacts() => $_has(12);
  @$pb.TagNumber(13)
  void clearContacts() => $_clearField(13);
  @$pb.TagNumber(13)
  Contacts ensureContacts() => $_ensure(12);

  @$pb.TagNumber(14)
  Board get board => $_getN(13);
  @$pb.TagNumber(14)
  set board(Board value) => $_setField(14, value);
  @$pb.TagNumber(14)
  $core.bool hasBoard() => $_has(13);
  @$pb.TagNumber(14)
  void clearBoard() => $_clearField(14);
  @$pb.TagNumber(14)
  Board ensureBoard() => $_ensure(13);

  @$pb.TagNumber(15)
  Notes get notes => $_getN(14);
  @$pb.TagNumber(15)
  set notes(Notes value) => $_setField(15, value);
  @$pb.TagNumber(15)
  $core.bool hasNotes() => $_has(14);
  @$pb.TagNumber(15)
  void clearNotes() => $_clearField(15);
  @$pb.TagNumber(15)
  Notes ensureNotes() => $_ensure(14);

  @$pb.TagNumber(16)
  Thanks get thanks => $_getN(15);
  @$pb.TagNumber(16)
  set thanks(Thanks value) => $_setField(16, value);
  @$pb.TagNumber(16)
  $core.bool hasThanks() => $_has(15);
  @$pb.TagNumber(16)
  void clearThanks() => $_clearField(16);
  @$pb.TagNumber(16)
  Thanks ensureThanks() => $_ensure(15);

  @$pb.TagNumber(17)
  Traces get traces => $_getN(16);
  @$pb.TagNumber(17)
  set traces(Traces value) => $_setField(17, value);
  @$pb.TagNumber(17)
  $core.bool hasTraces() => $_has(16);
  @$pb.TagNumber(17)
  void clearTraces() => $_clearField(17);
  @$pb.TagNumber(17)
  Traces ensureTraces() => $_ensure(16);

  @$pb.TagNumber(18)
  Match get match => $_getN(17);
  @$pb.TagNumber(18)
  set match(Match value) => $_setField(18, value);
  @$pb.TagNumber(18)
  $core.bool hasMatch() => $_has(17);
  @$pb.TagNumber(18)
  void clearMatch() => $_clearField(18);
  @$pb.TagNumber(18)
  Match ensureMatch() => $_ensure(17);

  @$pb.TagNumber(19)
  MatchPeer get matchPeer => $_getN(18);
  @$pb.TagNumber(19)
  set matchPeer(MatchPeer value) => $_setField(19, value);
  @$pb.TagNumber(19)
  $core.bool hasMatchPeer() => $_has(18);
  @$pb.TagNumber(19)
  void clearMatchPeer() => $_clearField(19);
  @$pb.TagNumber(19)
  MatchPeer ensureMatchPeer() => $_ensure(18);

  @$pb.TagNumber(20)
  MatchGo get matchGo => $_getN(19);
  @$pb.TagNumber(20)
  set matchGo(MatchGo value) => $_setField(20, value);
  @$pb.TagNumber(20)
  $core.bool hasMatchGo() => $_has(19);
  @$pb.TagNumber(20)
  void clearMatchGo() => $_clearField(20);
  @$pb.TagNumber(20)
  MatchGo ensureMatchGo() => $_ensure(19);

  @$pb.TagNumber(21)
  MoveIn get moveIn => $_getN(20);
  @$pb.TagNumber(21)
  set moveIn(MoveIn value) => $_setField(21, value);
  @$pb.TagNumber(21)
  $core.bool hasMoveIn() => $_has(20);
  @$pb.TagNumber(21)
  void clearMoveIn() => $_clearField(21);
  @$pb.TagNumber(21)
  MoveIn ensureMoveIn() => $_ensure(20);

  @$pb.TagNumber(22)
  MatchEnd get matchEnd => $_getN(21);
  @$pb.TagNumber(22)
  set matchEnd(MatchEnd value) => $_setField(22, value);
  @$pb.TagNumber(22)
  $core.bool hasMatchEnd() => $_has(21);
  @$pb.TagNumber(22)
  void clearMatchEnd() => $_clearField(22);
  @$pb.TagNumber(22)
  MatchEnd ensureMatchEnd() => $_ensure(21);

  @$pb.TagNumber(23)
  MeetShotGo get meetShotGo => $_getN(22);
  @$pb.TagNumber(23)
  set meetShotGo(MeetShotGo value) => $_setField(23, value);
  @$pb.TagNumber(23)
  $core.bool hasMeetShotGo() => $_has(22);
  @$pb.TagNumber(23)
  void clearMeetShotGo() => $_clearField(23);
  @$pb.TagNumber(23)
  MeetShotGo ensureMeetShotGo() => $_ensure(22);

  @$pb.TagNumber(24)
  PartyWeek get partyWeek => $_getN(23);
  @$pb.TagNumber(24)
  set partyWeek(PartyWeek value) => $_setField(24, value);
  @$pb.TagNumber(24)
  $core.bool hasPartyWeek() => $_has(23);
  @$pb.TagNumber(24)
  void clearPartyWeek() => $_clearField(24);
  @$pb.TagNumber(24)
  PartyWeek ensurePartyWeek() => $_ensure(23);

  @$pb.TagNumber(25)
  RaceOpen get raceOpen => $_getN(24);
  @$pb.TagNumber(25)
  set raceOpen(RaceOpen value) => $_setField(25, value);
  @$pb.TagNumber(25)
  $core.bool hasRaceOpen() => $_has(24);
  @$pb.TagNumber(25)
  void clearRaceOpen() => $_clearField(25);
  @$pb.TagNumber(25)
  RaceOpen ensureRaceOpen() => $_ensure(24);

  @$pb.TagNumber(26)
  RaceRefuse get raceRefuse => $_getN(25);
  @$pb.TagNumber(26)
  set raceRefuse(RaceRefuse value) => $_setField(26, value);
  @$pb.TagNumber(26)
  $core.bool hasRaceRefuse() => $_has(25);
  @$pb.TagNumber(26)
  void clearRaceRefuse() => $_clearField(26);
  @$pb.TagNumber(26)
  RaceRefuse ensureRaceRefuse() => $_ensure(25);

  @$pb.TagNumber(27)
  RaceField get raceField => $_getN(26);
  @$pb.TagNumber(27)
  set raceField(RaceField value) => $_setField(27, value);
  @$pb.TagNumber(27)
  $core.bool hasRaceField() => $_has(26);
  @$pb.TagNumber(27)
  void clearRaceField() => $_clearField(27);
  @$pb.TagNumber(27)
  RaceField ensureRaceField() => $_ensure(26);

  @$pb.TagNumber(28)
  RaceState get raceState => $_getN(27);
  @$pb.TagNumber(28)
  set raceState(RaceState value) => $_setField(28, value);
  @$pb.TagNumber(28)
  $core.bool hasRaceState() => $_has(27);
  @$pb.TagNumber(28)
  void clearRaceState() => $_clearField(28);
  @$pb.TagNumber(28)
  RaceState ensureRaceState() => $_ensure(27);

  @$pb.TagNumber(29)
  RaceHit get raceHit => $_getN(28);
  @$pb.TagNumber(29)
  set raceHit(RaceHit value) => $_setField(29, value);
  @$pb.TagNumber(29)
  $core.bool hasRaceHit() => $_has(28);
  @$pb.TagNumber(29)
  void clearRaceHit() => $_clearField(29);
  @$pb.TagNumber(29)
  RaceHit ensureRaceHit() => $_ensure(28);

  @$pb.TagNumber(30)
  RaceEnd get raceEnd => $_getN(29);
  @$pb.TagNumber(30)
  set raceEnd(RaceEnd value) => $_setField(30, value);
  @$pb.TagNumber(30)
  $core.bool hasRaceEnd() => $_has(29);
  @$pb.TagNumber(30)
  void clearRaceEnd() => $_clearField(30);
  @$pb.TagNumber(30)
  RaceEnd ensureRaceEnd() => $_ensure(29);
}

class Welcome extends $pb.GeneratedMessage {
  factory Welcome({
    $core.int? protocol,
    $fixnum.Int64? serverMs,
    Name? name,
  }) {
    final result = Welcome._();
    if (protocol != null) result.protocol = protocol;
    if (serverMs != null) result.serverMs = serverMs;
    if (name != null) result.name = name;
    return result;
  }

  Welcome._();

  factory Welcome.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Welcome()..mergeFromBuffer(data, registry);
  factory Welcome.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Welcome()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Welcome',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: Welcome.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'protocol', fieldType: $pb.PbFieldType.OU3)
    ..a<$fixnum.Int64>(
        2, _omitFieldNames ? '' : 'serverMs', $pb.PbFieldType.OU6,
        defaultOrMaker: $fixnum.Int64.ZERO)
    ..aOM<Name>(3, _omitFieldNames ? '' : 'name',
        subBuilder: Name.$_createMessage)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Welcome clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Welcome copyWith(void Function(Welcome) updates) =>
      super.copyWith((message) => updates(message as Welcome)) as Welcome;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use Welcome() / Welcome.new instead')
  static Welcome create() => Welcome._();
  static $pb.GeneratedMessage $_createMessage() => Welcome._();
  @$core.override
  Welcome createEmptyInstance() => Welcome._();
  @$core.pragma('dart2js:noInline')
  static Welcome getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<Welcome>(Welcome.$_createMessage);
  static Welcome? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get protocol => $_getIZ(0);
  @$pb.TagNumber(1)
  set protocol($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasProtocol() => $_has(0);
  @$pb.TagNumber(1)
  void clearProtocol() => $_clearField(1);

  @$pb.TagNumber(2)
  $fixnum.Int64 get serverMs => $_getI64(1);
  @$pb.TagNumber(2)
  set serverMs($fixnum.Int64 value) => $_setInt64(1, value);
  @$pb.TagNumber(2)
  $core.bool hasServerMs() => $_has(1);
  @$pb.TagNumber(2)
  void clearServerMs() => $_clearField(2);

  @$pb.TagNumber(3)
  Name get name => $_getN(2);
  @$pb.TagNumber(3)
  set name(Name value) => $_setField(3, value);
  @$pb.TagNumber(3)
  $core.bool hasName() => $_has(2);
  @$pb.TagNumber(3)
  void clearName() => $_clearField(3);
  @$pb.TagNumber(3)
  Name ensureName() => $_ensure(2);
}

/// Sent after Join: which room instance and who is already there.
class Room extends $pb.GeneratedMessage {
  factory Room({
    $core.int? city,
    $core.int? instance,
    $core.int? slot,
    $core.Iterable<PeerJoin>? peers,
    $core.List<$core.int>? party,
  }) {
    final result = Room._();
    if (city != null) result.city = city;
    if (instance != null) result.instance = instance;
    if (slot != null) result.slot = slot;
    if (peers != null) result.peers.addAll(peers);
    if (party != null) result.party = party;
    return result;
  }

  Room._();

  factory Room.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Room()..mergeFromBuffer(data, registry);
  factory Room.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Room()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Room',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: Room.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'city', fieldType: $pb.PbFieldType.OU3)
    ..aI(2, _omitFieldNames ? '' : 'instance', fieldType: $pb.PbFieldType.OU3)
    ..aI(3, _omitFieldNames ? '' : 'slot', fieldType: $pb.PbFieldType.OU3)
    ..pPM<PeerJoin>(4, _omitFieldNames ? '' : 'peers',
        subBuilder: PeerJoin.$_createMessage)
    ..a<$core.List<$core.int>>(
        5, _omitFieldNames ? '' : 'party', $pb.PbFieldType.OY)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Room clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Room copyWith(void Function(Room) updates) =>
      super.copyWith((message) => updates(message as Room)) as Room;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use Room() / Room.new instead')
  static Room create() => Room._();
  static $pb.GeneratedMessage $_createMessage() => Room._();
  @$core.override
  Room createEmptyInstance() => Room._();
  @$core.pragma('dart2js:noInline')
  static Room getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<Room>(Room.$_createMessage);
  static Room? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get city => $_getIZ(0);
  @$pb.TagNumber(1)
  set city($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasCity() => $_has(0);
  @$pb.TagNumber(1)
  void clearCity() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.int get instance => $_getIZ(1);
  @$pb.TagNumber(2)
  set instance($core.int value) => $_setUnsignedInt32(1, value);
  @$pb.TagNumber(2)
  $core.bool hasInstance() => $_has(1);
  @$pb.TagNumber(2)
  void clearInstance() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.int get slot => $_getIZ(2);
  @$pb.TagNumber(3)
  set slot($core.int value) => $_setUnsignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasSlot() => $_has(2);
  @$pb.TagNumber(3)
  void clearSlot() => $_clearField(3);

  @$pb.TagNumber(4)
  $pb.PbList<PeerJoin> get peers => $_getList(3);

  @$pb.TagNumber(5)
  $core.List<$core.int> get party => $_getN(4);
  @$pb.TagNumber(5)
  set party($core.List<$core.int> value) => $_setBytes(4, value);
  @$pb.TagNumber(5)
  $core.bool hasParty() => $_has(4);
  @$pb.TagNumber(5)
  void clearParty() => $_clearField(5);
}

class PeerJoin extends $pb.GeneratedMessage {
  factory PeerJoin({
    $core.int? slot,
    $core.List<$core.int>? id,
    Name? name,
    Look? look,
    $core.int? color,
    $core.bool? party,
  }) {
    final result = PeerJoin._();
    if (slot != null) result.slot = slot;
    if (id != null) result.id = id;
    if (name != null) result.name = name;
    if (look != null) result.look = look;
    if (color != null) result.color = color;
    if (party != null) result.party = party;
    return result;
  }

  PeerJoin._();

  factory PeerJoin.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      PeerJoin()..mergeFromBuffer(data, registry);
  factory PeerJoin.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      PeerJoin()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'PeerJoin',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: PeerJoin.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'slot', fieldType: $pb.PbFieldType.OU3)
    ..a<$core.List<$core.int>>(
        2, _omitFieldNames ? '' : 'id', $pb.PbFieldType.OY)
    ..aOM<Name>(3, _omitFieldNames ? '' : 'name',
        subBuilder: Name.$_createMessage)
    ..aOM<Look>(4, _omitFieldNames ? '' : 'look',
        subBuilder: Look.$_createMessage)
    ..aI(5, _omitFieldNames ? '' : 'color', fieldType: $pb.PbFieldType.OU3)
    ..aOB(6, _omitFieldNames ? '' : 'party')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PeerJoin clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PeerJoin copyWith(void Function(PeerJoin) updates) =>
      super.copyWith((message) => updates(message as PeerJoin)) as PeerJoin;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use PeerJoin() / PeerJoin.new instead')
  static PeerJoin create() => PeerJoin._();
  static $pb.GeneratedMessage $_createMessage() => PeerJoin._();
  @$core.override
  PeerJoin createEmptyInstance() => PeerJoin._();
  @$core.pragma('dart2js:noInline')
  static PeerJoin getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<PeerJoin>(PeerJoin.$_createMessage);
  static PeerJoin? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get slot => $_getIZ(0);
  @$pb.TagNumber(1)
  set slot($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasSlot() => $_has(0);
  @$pb.TagNumber(1)
  void clearSlot() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.List<$core.int> get id => $_getN(1);
  @$pb.TagNumber(2)
  set id($core.List<$core.int> value) => $_setBytes(1, value);
  @$pb.TagNumber(2)
  $core.bool hasId() => $_has(1);
  @$pb.TagNumber(2)
  void clearId() => $_clearField(2);

  @$pb.TagNumber(3)
  Name get name => $_getN(2);
  @$pb.TagNumber(3)
  set name(Name value) => $_setField(3, value);
  @$pb.TagNumber(3)
  $core.bool hasName() => $_has(2);
  @$pb.TagNumber(3)
  void clearName() => $_clearField(3);
  @$pb.TagNumber(3)
  Name ensureName() => $_ensure(2);

  @$pb.TagNumber(4)
  Look get look => $_getN(3);
  @$pb.TagNumber(4)
  set look(Look value) => $_setField(4, value);
  @$pb.TagNumber(4)
  $core.bool hasLook() => $_has(3);
  @$pb.TagNumber(4)
  void clearLook() => $_clearField(4);
  @$pb.TagNumber(4)
  Look ensureLook() => $_ensure(3);

  @$pb.TagNumber(5)
  $core.int get color => $_getIZ(4);
  @$pb.TagNumber(5)
  set color($core.int value) => $_setUnsignedInt32(4, value);
  @$pb.TagNumber(5)
  $core.bool hasColor() => $_has(4);
  @$pb.TagNumber(5)
  void clearColor() => $_clearField(5);

  @$pb.TagNumber(6)
  $core.bool get party => $_getBF(5);
  @$pb.TagNumber(6)
  set party($core.bool value) => $_setBool(5, value);
  @$pb.TagNumber(6)
  $core.bool hasParty() => $_has(5);
  @$pb.TagNumber(6)
  void clearParty() => $_clearField(6);
}

class PeerLeave extends $pb.GeneratedMessage {
  factory PeerLeave({
    $core.int? slot,
  }) {
    final result = PeerLeave._();
    if (slot != null) result.slot = slot;
    return result;
  }

  PeerLeave._();

  factory PeerLeave.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      PeerLeave()..mergeFromBuffer(data, registry);
  factory PeerLeave.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      PeerLeave()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'PeerLeave',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: PeerLeave.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'slot', fieldType: $pb.PbFieldType.OU3)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PeerLeave clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PeerLeave copyWith(void Function(PeerLeave) updates) =>
      super.copyWith((message) => updates(message as PeerLeave)) as PeerLeave;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use PeerLeave() / PeerLeave.new instead')
  static PeerLeave create() => PeerLeave._();
  static $pb.GeneratedMessage $_createMessage() => PeerLeave._();
  @$core.override
  PeerLeave createEmptyInstance() => PeerLeave._();
  @$core.pragma('dart2js:noInline')
  static PeerLeave getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<PeerLeave>(PeerLeave.$_createMessage);
  static PeerLeave? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get slot => $_getIZ(0);
  @$pb.TagNumber(1)
  set slot($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasSlot() => $_has(0);
  @$pb.TagNumber(1)
  void clearSlot() => $_clearField(1);
}

/// Poses of peers within coop.aoi_m: the nearest coop.aoi_full at full rate, the rest at coop.far_hz.
class Poses extends $pb.GeneratedMessage {
  factory Poses({
    $fixnum.Int64? serverMs,
    $core.Iterable<PeerPose>? poses,
  }) {
    final result = Poses._();
    if (serverMs != null) result.serverMs = serverMs;
    if (poses != null) result.poses.addAll(poses);
    return result;
  }

  Poses._();

  factory Poses.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Poses()..mergeFromBuffer(data, registry);
  factory Poses.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Poses()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Poses',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: Poses.$_createMessage)
    ..a<$fixnum.Int64>(
        1, _omitFieldNames ? '' : 'serverMs', $pb.PbFieldType.OU6,
        defaultOrMaker: $fixnum.Int64.ZERO)
    ..pPM<PeerPose>(2, _omitFieldNames ? '' : 'poses',
        subBuilder: PeerPose.$_createMessage)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Poses clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Poses copyWith(void Function(Poses) updates) =>
      super.copyWith((message) => updates(message as Poses)) as Poses;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use Poses() / Poses.new instead')
  static Poses create() => Poses._();
  static $pb.GeneratedMessage $_createMessage() => Poses._();
  @$core.override
  Poses createEmptyInstance() => Poses._();
  @$core.pragma('dart2js:noInline')
  static Poses getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<Poses>(Poses.$_createMessage);
  static Poses? _defaultInstance;

  @$pb.TagNumber(1)
  $fixnum.Int64 get serverMs => $_getI64(0);
  @$pb.TagNumber(1)
  set serverMs($fixnum.Int64 value) => $_setInt64(0, value);
  @$pb.TagNumber(1)
  $core.bool hasServerMs() => $_has(0);
  @$pb.TagNumber(1)
  void clearServerMs() => $_clearField(1);

  @$pb.TagNumber(2)
  $pb.PbList<PeerPose> get poses => $_getList(1);
}

class PeerPose extends $pb.GeneratedMessage {
  factory PeerPose({
    $core.int? slot,
    Pose? pose,
  }) {
    final result = PeerPose._();
    if (slot != null) result.slot = slot;
    if (pose != null) result.pose = pose;
    return result;
  }

  PeerPose._();

  factory PeerPose.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      PeerPose()..mergeFromBuffer(data, registry);
  factory PeerPose.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      PeerPose()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'PeerPose',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: PeerPose.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'slot', fieldType: $pb.PbFieldType.OU3)
    ..aOM<Pose>(2, _omitFieldNames ? '' : 'pose',
        subBuilder: Pose.$_createMessage)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PeerPose clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PeerPose copyWith(void Function(PeerPose) updates) =>
      super.copyWith((message) => updates(message as PeerPose)) as PeerPose;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use PeerPose() / PeerPose.new instead')
  static PeerPose create() => PeerPose._();
  static $pb.GeneratedMessage $_createMessage() => PeerPose._();
  @$core.override
  PeerPose createEmptyInstance() => PeerPose._();
  @$core.pragma('dart2js:noInline')
  static PeerPose getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<PeerPose>(PeerPose.$_createMessage);
  static PeerPose? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get slot => $_getIZ(0);
  @$pb.TagNumber(1)
  set slot($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasSlot() => $_has(0);
  @$pb.TagNumber(1)
  void clearSlot() => $_clearField(1);

  @$pb.TagNumber(2)
  Pose get pose => $_getN(1);
  @$pb.TagNumber(2)
  set pose(Pose value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasPose() => $_has(1);
  @$pb.TagNumber(2)
  void clearPose() => $_clearField(2);
  @$pb.TagNumber(2)
  Pose ensurePose() => $_ensure(1);
}

/// Sparse positions of everyone in the city room for the phone map, every coop.map_every_s.
class Dots extends $pb.GeneratedMessage {
  factory Dots({
    $core.Iterable<Dot>? dots,
  }) {
    final result = Dots._();
    if (dots != null) result.dots.addAll(dots);
    return result;
  }

  Dots._();

  factory Dots.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Dots()..mergeFromBuffer(data, registry);
  factory Dots.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Dots()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Dots',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: Dots.$_createMessage)
    ..pPM<Dot>(1, _omitFieldNames ? '' : 'dots',
        subBuilder: Dot.$_createMessage)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Dots clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Dots copyWith(void Function(Dots) updates) =>
      super.copyWith((message) => updates(message as Dots)) as Dots;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use Dots() / Dots.new instead')
  static Dots create() => Dots._();
  static $pb.GeneratedMessage $_createMessage() => Dots._();
  @$core.override
  Dots createEmptyInstance() => Dots._();
  @$core.pragma('dart2js:noInline')
  static Dots getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<Dots>(Dots.$_createMessage);
  static Dots? _defaultInstance;

  @$pb.TagNumber(1)
  $pb.PbList<Dot> get dots => $_getList(0);
}

class Dot extends $pb.GeneratedMessage {
  factory Dot({
    $core.int? slot,
    $core.int? xDm,
    $core.int? yDm,
  }) {
    final result = Dot._();
    if (slot != null) result.slot = slot;
    if (xDm != null) result.xDm = xDm;
    if (yDm != null) result.yDm = yDm;
    return result;
  }

  Dot._();

  factory Dot.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Dot()..mergeFromBuffer(data, registry);
  factory Dot.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Dot()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Dot',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: Dot.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'slot', fieldType: $pb.PbFieldType.OU3)
    ..aI(2, _omitFieldNames ? '' : 'xDm', fieldType: $pb.PbFieldType.OS3)
    ..aI(3, _omitFieldNames ? '' : 'yDm', fieldType: $pb.PbFieldType.OS3)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Dot clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Dot copyWith(void Function(Dot) updates) =>
      super.copyWith((message) => updates(message as Dot)) as Dot;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use Dot() / Dot.new instead')
  static Dot create() => Dot._();
  static $pb.GeneratedMessage $_createMessage() => Dot._();
  @$core.override
  Dot createEmptyInstance() => Dot._();
  @$core.pragma('dart2js:noInline')
  static Dot getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<Dot>(Dot.$_createMessage);
  static Dot? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get slot => $_getIZ(0);
  @$pb.TagNumber(1)
  set slot($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasSlot() => $_has(0);
  @$pb.TagNumber(1)
  void clearSlot() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.int get xDm => $_getIZ(1);
  @$pb.TagNumber(2)
  set xDm($core.int value) => $_setSignedInt32(1, value);
  @$pb.TagNumber(2)
  $core.bool hasXDm() => $_has(1);
  @$pb.TagNumber(2)
  void clearXDm() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.int get yDm => $_getIZ(2);
  @$pb.TagNumber(3)
  set yDm($core.int value) => $_setSignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasYDm() => $_has(2);
  @$pb.TagNumber(3)
  void clearYDm() => $_clearField(3);
}

class SignalIn extends $pb.GeneratedMessage {
  factory SignalIn({
    $core.int? from,
    Signal? signal,
  }) {
    final result = SignalIn._();
    if (from != null) result.from = from;
    if (signal != null) result.signal = signal;
    return result;
  }

  SignalIn._();

  factory SignalIn.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      SignalIn()..mergeFromBuffer(data, registry);
  factory SignalIn.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      SignalIn()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'SignalIn',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: SignalIn.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'from', fieldType: $pb.PbFieldType.OU3)
    ..aOM<Signal>(2, _omitFieldNames ? '' : 'signal',
        subBuilder: Signal.$_createMessage)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SignalIn clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SignalIn copyWith(void Function(SignalIn) updates) =>
      super.copyWith((message) => updates(message as SignalIn)) as SignalIn;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use SignalIn() / SignalIn.new instead')
  static SignalIn create() => SignalIn._();
  static $pb.GeneratedMessage $_createMessage() => SignalIn._();
  @$core.override
  SignalIn createEmptyInstance() => SignalIn._();
  @$core.pragma('dart2js:noInline')
  static SignalIn getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<SignalIn>(SignalIn.$_createMessage);
  static SignalIn? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get from => $_getIZ(0);
  @$pb.TagNumber(1)
  set from($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasFrom() => $_has(0);
  @$pb.TagNumber(1)
  void clearFrom() => $_clearField(1);

  @$pb.TagNumber(2)
  Signal get signal => $_getN(1);
  @$pb.TagNumber(2)
  set signal(Signal value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasSignal() => $_has(1);
  @$pb.TagNumber(2)
  void clearSignal() => $_clearField(2);
  @$pb.TagNumber(2)
  Signal ensureSignal() => $_ensure(1);
}

class Pong extends $pb.GeneratedMessage {
  factory Pong({
    $core.int? tMs,
    $fixnum.Int64? serverMs,
  }) {
    final result = Pong._();
    if (tMs != null) result.tMs = tMs;
    if (serverMs != null) result.serverMs = serverMs;
    return result;
  }

  Pong._();

  factory Pong.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Pong()..mergeFromBuffer(data, registry);
  factory Pong.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Pong()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Pong',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: Pong.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'tMs', fieldType: $pb.PbFieldType.OU3)
    ..a<$fixnum.Int64>(
        2, _omitFieldNames ? '' : 'serverMs', $pb.PbFieldType.OU6,
        defaultOrMaker: $fixnum.Int64.ZERO)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Pong clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Pong copyWith(void Function(Pong) updates) =>
      super.copyWith((message) => updates(message as Pong)) as Pong;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use Pong() / Pong.new instead')
  static Pong create() => Pong._();
  static $pb.GeneratedMessage $_createMessage() => Pong._();
  @$core.override
  Pong createEmptyInstance() => Pong._();
  @$core.pragma('dart2js:noInline')
  static Pong getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<Pong>(Pong.$_createMessage);
  static Pong? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get tMs => $_getIZ(0);
  @$pb.TagNumber(1)
  set tMs($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasTMs() => $_has(0);
  @$pb.TagNumber(1)
  void clearTMs() => $_clearField(1);

  @$pb.TagNumber(2)
  $fixnum.Int64 get serverMs => $_getI64(1);
  @$pb.TagNumber(2)
  set serverMs($fixnum.Int64 value) => $_setInt64(1, value);
  @$pb.TagNumber(2)
  $core.bool hasServerMs() => $_has(1);
  @$pb.TagNumber(2)
  void clearServerMs() => $_clearField(2);
}

class Refused extends $pb.GeneratedMessage {
  factory Refused({
    RefuseReason? reason,
  }) {
    final result = Refused._();
    if (reason != null) result.reason = reason;
    return result;
  }

  Refused._();

  factory Refused.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Refused()..mergeFromBuffer(data, registry);
  factory Refused.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Refused()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Refused',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: Refused.$_createMessage)
    ..aE<RefuseReason>(1, _omitFieldNames ? '' : 'reason',
        enumValues: RefuseReason.values)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Refused clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Refused copyWith(void Function(Refused) updates) =>
      super.copyWith((message) => updates(message as Refused)) as Refused;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use Refused() / Refused.new instead')
  static Refused create() => Refused._();
  static $pb.GeneratedMessage $_createMessage() => Refused._();
  @$core.override
  Refused createEmptyInstance() => Refused._();
  @$core.pragma('dart2js:noInline')
  static Refused getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<Refused>(Refused.$_createMessage);
  static Refused? _defaultInstance;

  @$pb.TagNumber(1)
  RefuseReason get reason => $_getN(0);
  @$pb.TagNumber(1)
  set reason(RefuseReason value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasReason() => $_has(0);
  @$pb.TagNumber(1)
  void clearReason() => $_clearField(1);
}

class PartyCode extends $pb.GeneratedMessage {
  factory PartyCode({
    $core.List<$core.int>? code,
  }) {
    final result = PartyCode._();
    if (code != null) result.code = code;
    return result;
  }

  PartyCode._();

  factory PartyCode.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      PartyCode()..mergeFromBuffer(data, registry);
  factory PartyCode.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      PartyCode()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'PartyCode',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: PartyCode.$_createMessage)
    ..a<$core.List<$core.int>>(
        1, _omitFieldNames ? '' : 'code', $pb.PbFieldType.OY)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PartyCode clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PartyCode copyWith(void Function(PartyCode) updates) =>
      super.copyWith((message) => updates(message as PartyCode)) as PartyCode;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use PartyCode() / PartyCode.new instead')
  static PartyCode create() => PartyCode._();
  static $pb.GeneratedMessage $_createMessage() => PartyCode._();
  @$core.override
  PartyCode createEmptyInstance() => PartyCode._();
  @$core.pragma('dart2js:noInline')
  static PartyCode getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<PartyCode>(PartyCode.$_createMessage);
  static PartyCode? _defaultInstance;

  @$pb.TagNumber(1)
  $core.List<$core.int> get code => $_getN(0);
  @$pb.TagNumber(1)
  set code($core.List<$core.int> value) => $_setBytes(0, value);
  @$pb.TagNumber(1)
  $core.bool hasCode() => $_has(0);
  @$pb.TagNumber(1)
  void clearCode() => $_clearField(1);
}

class NameSet extends $pb.GeneratedMessage {
  factory NameSet({
    Name? name,
  }) {
    final result = NameSet._();
    if (name != null) result.name = name;
    return result;
  }

  NameSet._();

  factory NameSet.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      NameSet()..mergeFromBuffer(data, registry);
  factory NameSet.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      NameSet()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'NameSet',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: NameSet.$_createMessage)
    ..aOM<Name>(1, _omitFieldNames ? '' : 'name',
        subBuilder: Name.$_createMessage)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  NameSet clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  NameSet copyWith(void Function(NameSet) updates) =>
      super.copyWith((message) => updates(message as NameSet)) as NameSet;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use NameSet() / NameSet.new instead')
  static NameSet create() => NameSet._();
  static $pb.GeneratedMessage $_createMessage() => NameSet._();
  @$core.override
  NameSet createEmptyInstance() => NameSet._();
  @$core.pragma('dart2js:noInline')
  static NameSet getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<NameSet>(NameSet.$_createMessage);
  static NameSet? _defaultInstance;

  @$pb.TagNumber(1)
  Name get name => $_getN(0);
  @$pb.TagNumber(1)
  set name(Name value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasName() => $_has(0);
  @$pb.TagNumber(1)
  void clearName() => $_clearField(1);
  @$pb.TagNumber(1)
  Name ensureName() => $_ensure(0);
}

/// A player in the same room wants to be contacts (answer with Contact{id, on}).
class ContactOffer extends $pb.GeneratedMessage {
  factory ContactOffer({
    $core.int? from,
    $core.List<$core.int>? id,
  }) {
    final result = ContactOffer._();
    if (from != null) result.from = from;
    if (id != null) result.id = id;
    return result;
  }

  ContactOffer._();

  factory ContactOffer.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      ContactOffer()..mergeFromBuffer(data, registry);
  factory ContactOffer.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      ContactOffer()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ContactOffer',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: ContactOffer.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'from', fieldType: $pb.PbFieldType.OU3)
    ..a<$core.List<$core.int>>(
        2, _omitFieldNames ? '' : 'id', $pb.PbFieldType.OY)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ContactOffer clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ContactOffer copyWith(void Function(ContactOffer) updates) =>
      super.copyWith((message) => updates(message as ContactOffer))
          as ContactOffer;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use ContactOffer() / ContactOffer.new instead')
  static ContactOffer create() => ContactOffer._();
  static $pb.GeneratedMessage $_createMessage() => ContactOffer._();
  @$core.override
  ContactOffer createEmptyInstance() => ContactOffer._();
  @$core.pragma('dart2js:noInline')
  static ContactOffer getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<ContactOffer>(
          ContactOffer.$_createMessage);
  static ContactOffer? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get from => $_getIZ(0);
  @$pb.TagNumber(1)
  set from($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasFrom() => $_has(0);
  @$pb.TagNumber(1)
  void clearFrom() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.List<$core.int> get id => $_getN(1);
  @$pb.TagNumber(2)
  set id($core.List<$core.int> value) => $_setBytes(1, value);
  @$pb.TagNumber(2)
  $core.bool hasId() => $_has(1);
  @$pb.TagNumber(2)
  void clearId() => $_clearField(2);
}

/// The own contacts: mutual ones and those still waiting for the other's consent.
class Contacts extends $pb.GeneratedMessage {
  factory Contacts({
    $core.Iterable<ContactInfo>? list,
  }) {
    final result = Contacts._();
    if (list != null) result.list.addAll(list);
    return result;
  }

  Contacts._();

  factory Contacts.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Contacts()..mergeFromBuffer(data, registry);
  factory Contacts.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Contacts()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Contacts',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: Contacts.$_createMessage)
    ..pPM<ContactInfo>(1, _omitFieldNames ? '' : 'list',
        subBuilder: ContactInfo.$_createMessage)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Contacts clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Contacts copyWith(void Function(Contacts) updates) =>
      super.copyWith((message) => updates(message as Contacts)) as Contacts;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use Contacts() / Contacts.new instead')
  static Contacts create() => Contacts._();
  static $pb.GeneratedMessage $_createMessage() => Contacts._();
  @$core.override
  Contacts createEmptyInstance() => Contacts._();
  @$core.pragma('dart2js:noInline')
  static Contacts getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<Contacts>(Contacts.$_createMessage);
  static Contacts? _defaultInstance;

  @$pb.TagNumber(1)
  $pb.PbList<ContactInfo> get list => $_getList(0);
}

class ContactInfo extends $pb.GeneratedMessage {
  factory ContactInfo({
    $core.List<$core.int>? id,
    Name? name,
    $core.bool? online,
    $core.int? city,
    $core.int? district,
    $core.int? xDm,
    $core.int? yDm,
    $core.bool? pending,
  }) {
    final result = ContactInfo._();
    if (id != null) result.id = id;
    if (name != null) result.name = name;
    if (online != null) result.online = online;
    if (city != null) result.city = city;
    if (district != null) result.district = district;
    if (xDm != null) result.xDm = xDm;
    if (yDm != null) result.yDm = yDm;
    if (pending != null) result.pending = pending;
    return result;
  }

  ContactInfo._();

  factory ContactInfo.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      ContactInfo()..mergeFromBuffer(data, registry);
  factory ContactInfo.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      ContactInfo()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ContactInfo',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: ContactInfo.$_createMessage)
    ..a<$core.List<$core.int>>(
        1, _omitFieldNames ? '' : 'id', $pb.PbFieldType.OY)
    ..aOM<Name>(2, _omitFieldNames ? '' : 'name',
        subBuilder: Name.$_createMessage)
    ..aOB(3, _omitFieldNames ? '' : 'online')
    ..aI(4, _omitFieldNames ? '' : 'city', fieldType: $pb.PbFieldType.OU3)
    ..aI(5, _omitFieldNames ? '' : 'district', fieldType: $pb.PbFieldType.OU3)
    ..aI(6, _omitFieldNames ? '' : 'xDm', fieldType: $pb.PbFieldType.OS3)
    ..aI(7, _omitFieldNames ? '' : 'yDm', fieldType: $pb.PbFieldType.OS3)
    ..aOB(8, _omitFieldNames ? '' : 'pending')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ContactInfo clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ContactInfo copyWith(void Function(ContactInfo) updates) =>
      super.copyWith((message) => updates(message as ContactInfo))
          as ContactInfo;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use ContactInfo() / ContactInfo.new instead')
  static ContactInfo create() => ContactInfo._();
  static $pb.GeneratedMessage $_createMessage() => ContactInfo._();
  @$core.override
  ContactInfo createEmptyInstance() => ContactInfo._();
  @$core.pragma('dart2js:noInline')
  static ContactInfo getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<ContactInfo>(
          ContactInfo.$_createMessage);
  static ContactInfo? _defaultInstance;

  @$pb.TagNumber(1)
  $core.List<$core.int> get id => $_getN(0);
  @$pb.TagNumber(1)
  set id($core.List<$core.int> value) => $_setBytes(0, value);
  @$pb.TagNumber(1)
  $core.bool hasId() => $_has(0);
  @$pb.TagNumber(1)
  void clearId() => $_clearField(1);

  @$pb.TagNumber(2)
  Name get name => $_getN(1);
  @$pb.TagNumber(2)
  set name(Name value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasName() => $_has(1);
  @$pb.TagNumber(2)
  void clearName() => $_clearField(2);
  @$pb.TagNumber(2)
  Name ensureName() => $_ensure(1);

  @$pb.TagNumber(3)
  $core.bool get online => $_getBF(2);
  @$pb.TagNumber(3)
  set online($core.bool value) => $_setBool(2, value);
  @$pb.TagNumber(3)
  $core.bool hasOnline() => $_has(2);
  @$pb.TagNumber(3)
  void clearOnline() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.int get city => $_getIZ(3);
  @$pb.TagNumber(4)
  set city($core.int value) => $_setUnsignedInt32(3, value);
  @$pb.TagNumber(4)
  $core.bool hasCity() => $_has(3);
  @$pb.TagNumber(4)
  void clearCity() => $_clearField(4);

  @$pb.TagNumber(5)
  $core.int get district => $_getIZ(4);
  @$pb.TagNumber(5)
  set district($core.int value) => $_setUnsignedInt32(4, value);
  @$pb.TagNumber(5)
  $core.bool hasDistrict() => $_has(4);
  @$pb.TagNumber(5)
  void clearDistrict() => $_clearField(5);

  @$pb.TagNumber(6)
  $core.int get xDm => $_getIZ(5);
  @$pb.TagNumber(6)
  set xDm($core.int value) => $_setSignedInt32(5, value);
  @$pb.TagNumber(6)
  $core.bool hasXDm() => $_has(5);
  @$pb.TagNumber(6)
  void clearXDm() => $_clearField(6);

  @$pb.TagNumber(7)
  $core.int get yDm => $_getIZ(6);
  @$pb.TagNumber(7)
  set yDm($core.int value) => $_setSignedInt32(6, value);
  @$pb.TagNumber(7)
  $core.bool hasYDm() => $_has(6);
  @$pb.TagNumber(7)
  void clearYDm() => $_clearField(7);

  @$pb.TagNumber(8)
  $core.bool get pending => $_getBF(7);
  @$pb.TagNumber(8)
  set pending($core.bool value) => $_setBool(7, value);
  @$pb.TagNumber(8)
  $core.bool hasPending() => $_has(7);
  @$pb.TagNumber(8)
  void clearPending() => $_clearField(8);
}

/// One result with the player's name.
class Best extends $pb.GeneratedMessage {
  factory Best({
    $core.List<$core.int>? id,
    Name? name,
    $core.int? stars,
    $core.int? score,
    $core.int? ms,
  }) {
    final result = Best._();
    if (id != null) result.id = id;
    if (name != null) result.name = name;
    if (stars != null) result.stars = stars;
    if (score != null) result.score = score;
    if (ms != null) result.ms = ms;
    return result;
  }

  Best._();

  factory Best.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Best()..mergeFromBuffer(data, registry);
  factory Best.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Best()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Best',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: Best.$_createMessage)
    ..a<$core.List<$core.int>>(
        1, _omitFieldNames ? '' : 'id', $pb.PbFieldType.OY)
    ..aOM<Name>(2, _omitFieldNames ? '' : 'name',
        subBuilder: Name.$_createMessage)
    ..aI(3, _omitFieldNames ? '' : 'stars', fieldType: $pb.PbFieldType.OU3)
    ..aI(4, _omitFieldNames ? '' : 'score', fieldType: $pb.PbFieldType.OS3)
    ..aI(5, _omitFieldNames ? '' : 'ms', fieldType: $pb.PbFieldType.OU3)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Best clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Best copyWith(void Function(Best) updates) =>
      super.copyWith((message) => updates(message as Best)) as Best;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use Best() / Best.new instead')
  static Best create() => Best._();
  static $pb.GeneratedMessage $_createMessage() => Best._();
  @$core.override
  Best createEmptyInstance() => Best._();
  @$core.pragma('dart2js:noInline')
  static Best getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<Best>(Best.$_createMessage);
  static Best? _defaultInstance;

  @$pb.TagNumber(1)
  $core.List<$core.int> get id => $_getN(0);
  @$pb.TagNumber(1)
  set id($core.List<$core.int> value) => $_setBytes(0, value);
  @$pb.TagNumber(1)
  $core.bool hasId() => $_has(0);
  @$pb.TagNumber(1)
  void clearId() => $_clearField(1);

  @$pb.TagNumber(2)
  Name get name => $_getN(1);
  @$pb.TagNumber(2)
  set name(Name value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasName() => $_has(1);
  @$pb.TagNumber(2)
  void clearName() => $_clearField(2);
  @$pb.TagNumber(2)
  Name ensureName() => $_ensure(1);

  @$pb.TagNumber(3)
  $core.int get stars => $_getIZ(2);
  @$pb.TagNumber(3)
  set stars($core.int value) => $_setUnsignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasStars() => $_has(2);
  @$pb.TagNumber(3)
  void clearStars() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.int get score => $_getIZ(3);
  @$pb.TagNumber(4)
  set score($core.int value) => $_setSignedInt32(3, value);
  @$pb.TagNumber(4)
  $core.bool hasScore() => $_has(3);
  @$pb.TagNumber(4)
  void clearScore() => $_clearField(4);

  @$pb.TagNumber(5)
  $core.int get ms => $_getIZ(4);
  @$pb.TagNumber(5)
  set ms($core.int value) => $_setUnsignedInt32(4, value);
  @$pb.TagNumber(5)
  $core.bool hasMs() => $_has(4);
  @$pb.TagNumber(5)
  void clearMs() => $_clearField(5);
}

/// Records of one spot: the best of the UTC day and of all time.
class SpotRecord extends $pb.GeneratedMessage {
  factory SpotRecord({
    $core.int? spot,
    Best? day,
    Best? all,
  }) {
    final result = SpotRecord._();
    if (spot != null) result.spot = spot;
    if (day != null) result.day = day;
    if (all != null) result.all = all;
    return result;
  }

  SpotRecord._();

  factory SpotRecord.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      SpotRecord()..mergeFromBuffer(data, registry);
  factory SpotRecord.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      SpotRecord()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'SpotRecord',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: SpotRecord.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'spot', fieldType: $pb.PbFieldType.OU3)
    ..aOM<Best>(2, _omitFieldNames ? '' : 'day',
        subBuilder: Best.$_createMessage)
    ..aOM<Best>(3, _omitFieldNames ? '' : 'all',
        subBuilder: Best.$_createMessage)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SpotRecord clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SpotRecord copyWith(void Function(SpotRecord) updates) =>
      super.copyWith((message) => updates(message as SpotRecord)) as SpotRecord;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use SpotRecord() / SpotRecord.new instead')
  static SpotRecord create() => SpotRecord._();
  static $pb.GeneratedMessage $_createMessage() => SpotRecord._();
  @$core.override
  SpotRecord createEmptyInstance() => SpotRecord._();
  @$core.pragma('dart2js:noInline')
  static SpotRecord getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<SpotRecord>(SpotRecord.$_createMessage);
  static SpotRecord? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get spot => $_getIZ(0);
  @$pb.TagNumber(1)
  set spot($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasSpot() => $_has(0);
  @$pb.TagNumber(1)
  void clearSpot() => $_clearField(1);

  @$pb.TagNumber(2)
  Best get day => $_getN(1);
  @$pb.TagNumber(2)
  set day(Best value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasDay() => $_has(1);
  @$pb.TagNumber(2)
  void clearDay() => $_clearField(2);
  @$pb.TagNumber(2)
  Best ensureDay() => $_ensure(1);

  @$pb.TagNumber(3)
  Best get all => $_getN(2);
  @$pb.TagNumber(3)
  set all(Best value) => $_setField(3, value);
  @$pb.TagNumber(3)
  $core.bool hasAll() => $_has(2);
  @$pb.TagNumber(3)
  void clearAll() => $_clearField(3);
  @$pb.TagNumber(3)
  Best ensureAll() => $_ensure(2);
}

/// A result of the last week at a spot that others can try to beat (same seed).
class Challenge extends $pb.GeneratedMessage {
  factory Challenge({
    $core.int? spot,
    Best? best,
    $core.int? seed,
    $core.int? ageS,
  }) {
    final result = Challenge._();
    if (spot != null) result.spot = spot;
    if (best != null) result.best = best;
    if (seed != null) result.seed = seed;
    if (ageS != null) result.ageS = ageS;
    return result;
  }

  Challenge._();

  factory Challenge.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Challenge()..mergeFromBuffer(data, registry);
  factory Challenge.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Challenge()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Challenge',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: Challenge.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'spot', fieldType: $pb.PbFieldType.OU3)
    ..aOM<Best>(2, _omitFieldNames ? '' : 'best',
        subBuilder: Best.$_createMessage)
    ..aI(3, _omitFieldNames ? '' : 'seed', fieldType: $pb.PbFieldType.OU3)
    ..aI(4, _omitFieldNames ? '' : 'ageS', fieldType: $pb.PbFieldType.OU3)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Challenge clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Challenge copyWith(void Function(Challenge) updates) =>
      super.copyWith((message) => updates(message as Challenge)) as Challenge;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use Challenge() / Challenge.new instead')
  static Challenge create() => Challenge._();
  static $pb.GeneratedMessage $_createMessage() => Challenge._();
  @$core.override
  Challenge createEmptyInstance() => Challenge._();
  @$core.pragma('dart2js:noInline')
  static Challenge getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<Challenge>(Challenge.$_createMessage);
  static Challenge? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get spot => $_getIZ(0);
  @$pb.TagNumber(1)
  set spot($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasSpot() => $_has(0);
  @$pb.TagNumber(1)
  void clearSpot() => $_clearField(1);

  @$pb.TagNumber(2)
  Best get best => $_getN(1);
  @$pb.TagNumber(2)
  set best(Best value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasBest() => $_has(1);
  @$pb.TagNumber(2)
  void clearBest() => $_clearField(2);
  @$pb.TagNumber(2)
  Best ensureBest() => $_ensure(1);

  @$pb.TagNumber(3)
  $core.int get seed => $_getIZ(2);
  @$pb.TagNumber(3)
  set seed($core.int value) => $_setUnsignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasSeed() => $_has(2);
  @$pb.TagNumber(3)
  void clearSeed() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.int get ageS => $_getIZ(3);
  @$pb.TagNumber(4)
  set ageS($core.int value) => $_setUnsignedInt32(3, value);
  @$pb.TagNumber(4)
  $core.bool hasAgeS() => $_has(3);
  @$pb.TagNumber(4)
  void clearAgeS() => $_clearField(4);
}

class Board extends $pb.GeneratedMessage {
  factory Board({
    $core.int? city,
    $core.Iterable<SpotRecord>? records,
    $core.Iterable<Challenge>? challenges,
    $core.Iterable<RaceRecord>? races,
  }) {
    final result = Board._();
    if (city != null) result.city = city;
    if (records != null) result.records.addAll(records);
    if (challenges != null) result.challenges.addAll(challenges);
    if (races != null) result.races.addAll(races);
    return result;
  }

  Board._();

  factory Board.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Board()..mergeFromBuffer(data, registry);
  factory Board.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Board()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Board',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: Board.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'city', fieldType: $pb.PbFieldType.OU3)
    ..pPM<SpotRecord>(2, _omitFieldNames ? '' : 'records',
        subBuilder: SpotRecord.$_createMessage)
    ..pPM<Challenge>(3, _omitFieldNames ? '' : 'challenges',
        subBuilder: Challenge.$_createMessage)
    ..pPM<RaceRecord>(4, _omitFieldNames ? '' : 'races',
        subBuilder: RaceRecord.$_createMessage)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Board clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Board copyWith(void Function(Board) updates) =>
      super.copyWith((message) => updates(message as Board)) as Board;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use Board() / Board.new instead')
  static Board create() => Board._();
  static $pb.GeneratedMessage $_createMessage() => Board._();
  @$core.override
  Board createEmptyInstance() => Board._();
  @$core.pragma('dart2js:noInline')
  static Board getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<Board>(Board.$_createMessage);
  static Board? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get city => $_getIZ(0);
  @$pb.TagNumber(1)
  set city($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasCity() => $_has(0);
  @$pb.TagNumber(1)
  void clearCity() => $_clearField(1);

  @$pb.TagNumber(2)
  $pb.PbList<SpotRecord> get records => $_getList(1);

  @$pb.TagNumber(3)
  $pb.PbList<Challenge> get challenges => $_getList(2);

  @$pb.TagNumber(4)
  $pb.PbList<RaceRecord> get races => $_getList(3);
}

class Note extends $pb.GeneratedMessage {
  factory Note({
    $core.int? note,
    $core.List<$core.int>? id,
    Name? name,
    NoteKind? kind,
    Thing? thing,
    $core.int? xDm,
    $core.int? yDm,
    $core.int? ageS,
    $core.int? thanks,
    $core.bool? thanked,
  }) {
    final result = Note._();
    if (note != null) result.note = note;
    if (id != null) result.id = id;
    if (name != null) result.name = name;
    if (kind != null) result.kind = kind;
    if (thing != null) result.thing = thing;
    if (xDm != null) result.xDm = xDm;
    if (yDm != null) result.yDm = yDm;
    if (ageS != null) result.ageS = ageS;
    if (thanks != null) result.thanks = thanks;
    if (thanked != null) result.thanked = thanked;
    return result;
  }

  Note._();

  factory Note.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Note()..mergeFromBuffer(data, registry);
  factory Note.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Note()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Note',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: Note.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'note', fieldType: $pb.PbFieldType.OU3)
    ..a<$core.List<$core.int>>(
        2, _omitFieldNames ? '' : 'id', $pb.PbFieldType.OY)
    ..aOM<Name>(3, _omitFieldNames ? '' : 'name',
        subBuilder: Name.$_createMessage)
    ..aE<NoteKind>(4, _omitFieldNames ? '' : 'kind',
        enumValues: NoteKind.values)
    ..aOM<Thing>(5, _omitFieldNames ? '' : 'thing',
        subBuilder: Thing.$_createMessage)
    ..aI(6, _omitFieldNames ? '' : 'xDm', fieldType: $pb.PbFieldType.OS3)
    ..aI(7, _omitFieldNames ? '' : 'yDm', fieldType: $pb.PbFieldType.OS3)
    ..aI(8, _omitFieldNames ? '' : 'ageS', fieldType: $pb.PbFieldType.OU3)
    ..aI(9, _omitFieldNames ? '' : 'thanks', fieldType: $pb.PbFieldType.OU3)
    ..aOB(10, _omitFieldNames ? '' : 'thanked')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Note clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Note copyWith(void Function(Note) updates) =>
      super.copyWith((message) => updates(message as Note)) as Note;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use Note() / Note.new instead')
  static Note create() => Note._();
  static $pb.GeneratedMessage $_createMessage() => Note._();
  @$core.override
  Note createEmptyInstance() => Note._();
  @$core.pragma('dart2js:noInline')
  static Note getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<Note>(Note.$_createMessage);
  static Note? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get note => $_getIZ(0);
  @$pb.TagNumber(1)
  set note($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasNote() => $_has(0);
  @$pb.TagNumber(1)
  void clearNote() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.List<$core.int> get id => $_getN(1);
  @$pb.TagNumber(2)
  set id($core.List<$core.int> value) => $_setBytes(1, value);
  @$pb.TagNumber(2)
  $core.bool hasId() => $_has(1);
  @$pb.TagNumber(2)
  void clearId() => $_clearField(2);

  @$pb.TagNumber(3)
  Name get name => $_getN(2);
  @$pb.TagNumber(3)
  set name(Name value) => $_setField(3, value);
  @$pb.TagNumber(3)
  $core.bool hasName() => $_has(2);
  @$pb.TagNumber(3)
  void clearName() => $_clearField(3);
  @$pb.TagNumber(3)
  Name ensureName() => $_ensure(2);

  @$pb.TagNumber(4)
  NoteKind get kind => $_getN(3);
  @$pb.TagNumber(4)
  set kind(NoteKind value) => $_setField(4, value);
  @$pb.TagNumber(4)
  $core.bool hasKind() => $_has(3);
  @$pb.TagNumber(4)
  void clearKind() => $_clearField(4);

  @$pb.TagNumber(5)
  Thing get thing => $_getN(4);
  @$pb.TagNumber(5)
  set thing(Thing value) => $_setField(5, value);
  @$pb.TagNumber(5)
  $core.bool hasThing() => $_has(4);
  @$pb.TagNumber(5)
  void clearThing() => $_clearField(5);
  @$pb.TagNumber(5)
  Thing ensureThing() => $_ensure(4);

  @$pb.TagNumber(6)
  $core.int get xDm => $_getIZ(5);
  @$pb.TagNumber(6)
  set xDm($core.int value) => $_setSignedInt32(5, value);
  @$pb.TagNumber(6)
  $core.bool hasXDm() => $_has(5);
  @$pb.TagNumber(6)
  void clearXDm() => $_clearField(6);

  @$pb.TagNumber(7)
  $core.int get yDm => $_getIZ(6);
  @$pb.TagNumber(7)
  set yDm($core.int value) => $_setSignedInt32(6, value);
  @$pb.TagNumber(7)
  $core.bool hasYDm() => $_has(6);
  @$pb.TagNumber(7)
  void clearYDm() => $_clearField(7);

  @$pb.TagNumber(8)
  $core.int get ageS => $_getIZ(7);
  @$pb.TagNumber(8)
  set ageS($core.int value) => $_setUnsignedInt32(7, value);
  @$pb.TagNumber(8)
  $core.bool hasAgeS() => $_has(7);
  @$pb.TagNumber(8)
  void clearAgeS() => $_clearField(8);

  @$pb.TagNumber(9)
  $core.int get thanks => $_getIZ(8);
  @$pb.TagNumber(9)
  set thanks($core.int value) => $_setUnsignedInt32(8, value);
  @$pb.TagNumber(9)
  $core.bool hasThanks() => $_has(8);
  @$pb.TagNumber(9)
  void clearThanks() => $_clearField(9);

  @$pb.TagNumber(10)
  $core.bool get thanked => $_getBF(9);
  @$pb.TagNumber(10)
  set thanked($core.bool value) => $_setBool(9, value);
  @$pb.TagNumber(10)
  $core.bool hasThanked() => $_has(9);
  @$pb.TagNumber(10)
  void clearThanked() => $_clearField(10);
}

class Notes extends $pb.GeneratedMessage {
  factory Notes({
    $core.Iterable<Note>? list,
  }) {
    final result = Notes._();
    if (list != null) result.list.addAll(list);
    return result;
  }

  Notes._();

  factory Notes.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Notes()..mergeFromBuffer(data, registry);
  factory Notes.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Notes()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Notes',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: Notes.$_createMessage)
    ..pPM<Note>(1, _omitFieldNames ? '' : 'list',
        subBuilder: Note.$_createMessage)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Notes clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Notes copyWith(void Function(Notes) updates) =>
      super.copyWith((message) => updates(message as Notes)) as Notes;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use Notes() / Notes.new instead')
  static Notes create() => Notes._();
  static $pb.GeneratedMessage $_createMessage() => Notes._();
  @$core.override
  Notes createEmptyInstance() => Notes._();
  @$core.pragma('dart2js:noInline')
  static Notes getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<Notes>(Notes.$_createMessage);
  static Notes? _defaultInstance;

  @$pb.TagNumber(1)
  $pb.PbList<Note> get list => $_getList(0);
}

/// Thanks for a sign: given = this player thanked (the confirmation), else this player's sign got
/// thanked (also delivered later, after Join, when the author was away).
class Thank extends $pb.GeneratedMessage {
  factory Thank({
    $core.int? note,
    $core.List<$core.int>? id,
    Name? name,
    NoteKind? kind,
    $core.bool? given,
  }) {
    final result = Thank._();
    if (note != null) result.note = note;
    if (id != null) result.id = id;
    if (name != null) result.name = name;
    if (kind != null) result.kind = kind;
    if (given != null) result.given = given;
    return result;
  }

  Thank._();

  factory Thank.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Thank()..mergeFromBuffer(data, registry);
  factory Thank.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Thank()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Thank',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: Thank.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'note', fieldType: $pb.PbFieldType.OU3)
    ..a<$core.List<$core.int>>(
        2, _omitFieldNames ? '' : 'id', $pb.PbFieldType.OY)
    ..aOM<Name>(3, _omitFieldNames ? '' : 'name',
        subBuilder: Name.$_createMessage)
    ..aE<NoteKind>(4, _omitFieldNames ? '' : 'kind',
        enumValues: NoteKind.values)
    ..aOB(5, _omitFieldNames ? '' : 'given')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Thank clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Thank copyWith(void Function(Thank) updates) =>
      super.copyWith((message) => updates(message as Thank)) as Thank;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use Thank() / Thank.new instead')
  static Thank create() => Thank._();
  static $pb.GeneratedMessage $_createMessage() => Thank._();
  @$core.override
  Thank createEmptyInstance() => Thank._();
  @$core.pragma('dart2js:noInline')
  static Thank getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<Thank>(Thank.$_createMessage);
  static Thank? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get note => $_getIZ(0);
  @$pb.TagNumber(1)
  set note($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasNote() => $_has(0);
  @$pb.TagNumber(1)
  void clearNote() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.List<$core.int> get id => $_getN(1);
  @$pb.TagNumber(2)
  set id($core.List<$core.int> value) => $_setBytes(1, value);
  @$pb.TagNumber(2)
  $core.bool hasId() => $_has(1);
  @$pb.TagNumber(2)
  void clearId() => $_clearField(2);

  @$pb.TagNumber(3)
  Name get name => $_getN(2);
  @$pb.TagNumber(3)
  set name(Name value) => $_setField(3, value);
  @$pb.TagNumber(3)
  $core.bool hasName() => $_has(2);
  @$pb.TagNumber(3)
  void clearName() => $_clearField(3);
  @$pb.TagNumber(3)
  Name ensureName() => $_ensure(2);

  @$pb.TagNumber(4)
  NoteKind get kind => $_getN(3);
  @$pb.TagNumber(4)
  set kind(NoteKind value) => $_setField(4, value);
  @$pb.TagNumber(4)
  $core.bool hasKind() => $_has(3);
  @$pb.TagNumber(4)
  void clearKind() => $_clearField(4);

  @$pb.TagNumber(5)
  $core.bool get given => $_getBF(4);
  @$pb.TagNumber(5)
  set given($core.bool value) => $_setBool(4, value);
  @$pb.TagNumber(5)
  $core.bool hasGiven() => $_has(4);
  @$pb.TagNumber(5)
  void clearGiven() => $_clearField(5);
}

class Thanks extends $pb.GeneratedMessage {
  factory Thanks({
    $core.Iterable<Thank>? list,
  }) {
    final result = Thanks._();
    if (list != null) result.list.addAll(list);
    return result;
  }

  Thanks._();

  factory Thanks.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Thanks()..mergeFromBuffer(data, registry);
  factory Thanks.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Thanks()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Thanks',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: Thanks.$_createMessage)
    ..pPM<Thank>(1, _omitFieldNames ? '' : 'list',
        subBuilder: Thank.$_createMessage)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Thanks clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Thanks copyWith(void Function(Thanks) updates) =>
      super.copyWith((message) => updates(message as Thanks)) as Thanks;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use Thanks() / Thanks.new instead')
  static Thanks create() => Thanks._();
  static $pb.GeneratedMessage $_createMessage() => Thanks._();
  @$core.override
  Thanks createEmptyInstance() => Thanks._();
  @$core.pragma('dart2js:noInline')
  static Thanks getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<Thanks>(Thanks.$_createMessage);
  static Thanks? _defaultInstance;

  @$pb.TagNumber(1)
  $pb.PbList<Thank> get list => $_getList(0);
}

/// A stored trace of someone else, encoded like TracePart (gap_ds 0).
class Trace extends $pb.GeneratedMessage {
  factory Trace({
    $core.List<$core.int>? id,
    Name? name,
    Look? look,
    $core.int? ageS,
    $core.int? xDm,
    $core.int? yDm,
    $core.int? heading,
    $core.int? layer,
    $core.Iterable<$core.int>? d,
  }) {
    final result = Trace._();
    if (id != null) result.id = id;
    if (name != null) result.name = name;
    if (look != null) result.look = look;
    if (ageS != null) result.ageS = ageS;
    if (xDm != null) result.xDm = xDm;
    if (yDm != null) result.yDm = yDm;
    if (heading != null) result.heading = heading;
    if (layer != null) result.layer = layer;
    if (d != null) result.d.addAll(d);
    return result;
  }

  Trace._();

  factory Trace.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Trace()..mergeFromBuffer(data, registry);
  factory Trace.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Trace()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Trace',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: Trace.$_createMessage)
    ..a<$core.List<$core.int>>(
        1, _omitFieldNames ? '' : 'id', $pb.PbFieldType.OY)
    ..aOM<Name>(2, _omitFieldNames ? '' : 'name',
        subBuilder: Name.$_createMessage)
    ..aOM<Look>(3, _omitFieldNames ? '' : 'look',
        subBuilder: Look.$_createMessage)
    ..aI(4, _omitFieldNames ? '' : 'ageS', fieldType: $pb.PbFieldType.OU3)
    ..aI(5, _omitFieldNames ? '' : 'xDm', fieldType: $pb.PbFieldType.OS3)
    ..aI(6, _omitFieldNames ? '' : 'yDm', fieldType: $pb.PbFieldType.OS3)
    ..aI(7, _omitFieldNames ? '' : 'heading', fieldType: $pb.PbFieldType.OU3)
    ..aI(8, _omitFieldNames ? '' : 'layer', fieldType: $pb.PbFieldType.OS3)
    ..p<$core.int>(9, _omitFieldNames ? '' : 'd', $pb.PbFieldType.KS3)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Trace clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Trace copyWith(void Function(Trace) updates) =>
      super.copyWith((message) => updates(message as Trace)) as Trace;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use Trace() / Trace.new instead')
  static Trace create() => Trace._();
  static $pb.GeneratedMessage $_createMessage() => Trace._();
  @$core.override
  Trace createEmptyInstance() => Trace._();
  @$core.pragma('dart2js:noInline')
  static Trace getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<Trace>(Trace.$_createMessage);
  static Trace? _defaultInstance;

  @$pb.TagNumber(1)
  $core.List<$core.int> get id => $_getN(0);
  @$pb.TagNumber(1)
  set id($core.List<$core.int> value) => $_setBytes(0, value);
  @$pb.TagNumber(1)
  $core.bool hasId() => $_has(0);
  @$pb.TagNumber(1)
  void clearId() => $_clearField(1);

  @$pb.TagNumber(2)
  Name get name => $_getN(1);
  @$pb.TagNumber(2)
  set name(Name value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasName() => $_has(1);
  @$pb.TagNumber(2)
  void clearName() => $_clearField(2);
  @$pb.TagNumber(2)
  Name ensureName() => $_ensure(1);

  @$pb.TagNumber(3)
  Look get look => $_getN(2);
  @$pb.TagNumber(3)
  set look(Look value) => $_setField(3, value);
  @$pb.TagNumber(3)
  $core.bool hasLook() => $_has(2);
  @$pb.TagNumber(3)
  void clearLook() => $_clearField(3);
  @$pb.TagNumber(3)
  Look ensureLook() => $_ensure(2);

  @$pb.TagNumber(4)
  $core.int get ageS => $_getIZ(3);
  @$pb.TagNumber(4)
  set ageS($core.int value) => $_setUnsignedInt32(3, value);
  @$pb.TagNumber(4)
  $core.bool hasAgeS() => $_has(3);
  @$pb.TagNumber(4)
  void clearAgeS() => $_clearField(4);

  @$pb.TagNumber(5)
  $core.int get xDm => $_getIZ(4);
  @$pb.TagNumber(5)
  set xDm($core.int value) => $_setSignedInt32(4, value);
  @$pb.TagNumber(5)
  $core.bool hasXDm() => $_has(4);
  @$pb.TagNumber(5)
  void clearXDm() => $_clearField(5);

  @$pb.TagNumber(6)
  $core.int get yDm => $_getIZ(5);
  @$pb.TagNumber(6)
  set yDm($core.int value) => $_setSignedInt32(5, value);
  @$pb.TagNumber(6)
  $core.bool hasYDm() => $_has(5);
  @$pb.TagNumber(6)
  void clearYDm() => $_clearField(6);

  @$pb.TagNumber(7)
  $core.int get heading => $_getIZ(6);
  @$pb.TagNumber(7)
  set heading($core.int value) => $_setUnsignedInt32(6, value);
  @$pb.TagNumber(7)
  $core.bool hasHeading() => $_has(6);
  @$pb.TagNumber(7)
  void clearHeading() => $_clearField(7);

  @$pb.TagNumber(8)
  $core.int get layer => $_getIZ(7);
  @$pb.TagNumber(8)
  set layer($core.int value) => $_setSignedInt32(7, value);
  @$pb.TagNumber(8)
  $core.bool hasLayer() => $_has(7);
  @$pb.TagNumber(8)
  void clearLayer() => $_clearField(8);

  @$pb.TagNumber(9)
  $pb.PbList<$core.int> get d => $_getList(8);
}

class Traces extends $pb.GeneratedMessage {
  factory Traces({
    $core.Iterable<Trace>? list,
  }) {
    final result = Traces._();
    if (list != null) result.list.addAll(list);
    return result;
  }

  Traces._();

  factory Traces.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Traces()..mergeFromBuffer(data, registry);
  factory Traces.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Traces()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Traces',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: Traces.$_createMessage)
    ..pPM<Trace>(1, _omitFieldNames ? '' : 'list',
        subBuilder: Trace.$_createMessage)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Traces clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Traces copyWith(void Function(Traces) updates) =>
      super.copyWith((message) => updates(message as Traces)) as Traces;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use Traces() / Traces.new instead')
  static Traces create() => Traces._();
  static $pb.GeneratedMessage $_createMessage() => Traces._();
  @$core.override
  Traces createEmptyInstance() => Traces._();
  @$core.pragma('dart2js:noInline')
  static Traces getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<Traces>(Traces.$_createMessage);
  static Traces? _defaultInstance;

  @$pb.TagNumber(1)
  $pb.PbList<Trace> get list => $_getList(0);
}

/// A match opened, or sent again after a reconnect (start_ms and moves tell where it is).
class Match extends $pb.GeneratedMessage {
  factory Match({
    $core.int? match,
    MatchMode? mode,
    $core.int? spot,
    $core.int? game,
    $core.int? seed,
    $core.int? level,
    $core.int? seat,
    $core.List<$core.int>? peer,
    Name? peerName,
    $fixnum.Int64? startMs,
    $core.Iterable<$core.int>? moves,
    $core.bool? peerReady,
  }) {
    final result = Match._();
    if (match != null) result.match = match;
    if (mode != null) result.mode = mode;
    if (spot != null) result.spot = spot;
    if (game != null) result.game = game;
    if (seed != null) result.seed = seed;
    if (level != null) result.level = level;
    if (seat != null) result.seat = seat;
    if (peer != null) result.peer = peer;
    if (peerName != null) result.peerName = peerName;
    if (startMs != null) result.startMs = startMs;
    if (moves != null) result.moves.addAll(moves);
    if (peerReady != null) result.peerReady = peerReady;
    return result;
  }

  Match._();

  factory Match.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Match()..mergeFromBuffer(data, registry);
  factory Match.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Match()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Match',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: Match.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'match', fieldType: $pb.PbFieldType.OU3)
    ..aE<MatchMode>(2, _omitFieldNames ? '' : 'mode',
        enumValues: MatchMode.values)
    ..aI(3, _omitFieldNames ? '' : 'spot', fieldType: $pb.PbFieldType.OU3)
    ..aI(4, _omitFieldNames ? '' : 'game', fieldType: $pb.PbFieldType.OU3)
    ..aI(5, _omitFieldNames ? '' : 'seed', fieldType: $pb.PbFieldType.OU3)
    ..aI(6, _omitFieldNames ? '' : 'level', fieldType: $pb.PbFieldType.OU3)
    ..aI(7, _omitFieldNames ? '' : 'seat', fieldType: $pb.PbFieldType.OU3)
    ..a<$core.List<$core.int>>(
        8, _omitFieldNames ? '' : 'peer', $pb.PbFieldType.OY)
    ..aOM<Name>(9, _omitFieldNames ? '' : 'peerName',
        subBuilder: Name.$_createMessage)
    ..a<$fixnum.Int64>(
        10, _omitFieldNames ? '' : 'startMs', $pb.PbFieldType.OU6,
        defaultOrMaker: $fixnum.Int64.ZERO)
    ..p<$core.int>(11, _omitFieldNames ? '' : 'moves', $pb.PbFieldType.KS3)
    ..aOB(12, _omitFieldNames ? '' : 'peerReady')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Match clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Match copyWith(void Function(Match) updates) =>
      super.copyWith((message) => updates(message as Match)) as Match;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use Match() / Match.new instead')
  static Match create() => Match._();
  static $pb.GeneratedMessage $_createMessage() => Match._();
  @$core.override
  Match createEmptyInstance() => Match._();
  @$core.pragma('dart2js:noInline')
  static Match getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<Match>(Match.$_createMessage);
  static Match? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get match => $_getIZ(0);
  @$pb.TagNumber(1)
  set match($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasMatch() => $_has(0);
  @$pb.TagNumber(1)
  void clearMatch() => $_clearField(1);

  @$pb.TagNumber(2)
  MatchMode get mode => $_getN(1);
  @$pb.TagNumber(2)
  set mode(MatchMode value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasMode() => $_has(1);
  @$pb.TagNumber(2)
  void clearMode() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.int get spot => $_getIZ(2);
  @$pb.TagNumber(3)
  set spot($core.int value) => $_setUnsignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasSpot() => $_has(2);
  @$pb.TagNumber(3)
  void clearSpot() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.int get game => $_getIZ(3);
  @$pb.TagNumber(4)
  set game($core.int value) => $_setUnsignedInt32(3, value);
  @$pb.TagNumber(4)
  $core.bool hasGame() => $_has(3);
  @$pb.TagNumber(4)
  void clearGame() => $_clearField(4);

  @$pb.TagNumber(5)
  $core.int get seed => $_getIZ(4);
  @$pb.TagNumber(5)
  set seed($core.int value) => $_setUnsignedInt32(4, value);
  @$pb.TagNumber(5)
  $core.bool hasSeed() => $_has(4);
  @$pb.TagNumber(5)
  void clearSeed() => $_clearField(5);

  @$pb.TagNumber(6)
  $core.int get level => $_getIZ(5);
  @$pb.TagNumber(6)
  set level($core.int value) => $_setUnsignedInt32(5, value);
  @$pb.TagNumber(6)
  $core.bool hasLevel() => $_has(5);
  @$pb.TagNumber(6)
  void clearLevel() => $_clearField(6);

  @$pb.TagNumber(7)
  $core.int get seat => $_getIZ(6);
  @$pb.TagNumber(7)
  set seat($core.int value) => $_setUnsignedInt32(6, value);
  @$pb.TagNumber(7)
  $core.bool hasSeat() => $_has(6);
  @$pb.TagNumber(7)
  void clearSeat() => $_clearField(7);

  @$pb.TagNumber(8)
  $core.List<$core.int> get peer => $_getN(7);
  @$pb.TagNumber(8)
  set peer($core.List<$core.int> value) => $_setBytes(7, value);
  @$pb.TagNumber(8)
  $core.bool hasPeer() => $_has(7);
  @$pb.TagNumber(8)
  void clearPeer() => $_clearField(8);

  @$pb.TagNumber(9)
  Name get peerName => $_getN(8);
  @$pb.TagNumber(9)
  set peerName(Name value) => $_setField(9, value);
  @$pb.TagNumber(9)
  $core.bool hasPeerName() => $_has(8);
  @$pb.TagNumber(9)
  void clearPeerName() => $_clearField(9);
  @$pb.TagNumber(9)
  Name ensurePeerName() => $_ensure(8);

  @$pb.TagNumber(10)
  $fixnum.Int64 get startMs => $_getI64(9);
  @$pb.TagNumber(10)
  set startMs($fixnum.Int64 value) => $_setInt64(9, value);
  @$pb.TagNumber(10)
  $core.bool hasStartMs() => $_has(9);
  @$pb.TagNumber(10)
  void clearStartMs() => $_clearField(10);

  @$pb.TagNumber(11)
  $pb.PbList<$core.int> get moves => $_getList(10);

  @$pb.TagNumber(12)
  $core.bool get peerReady => $_getBF(11);
  @$pb.TagNumber(12)
  set peerReady($core.bool value) => $_setBool(11, value);
  @$pb.TagNumber(12)
  $core.bool hasPeerReady() => $_has(11);
  @$pb.TagNumber(12)
  void clearPeerReady() => $_clearField(12);
}

class MatchPeer extends $pb.GeneratedMessage {
  factory MatchPeer({
    $core.int? match,
    PeerState? state,
    $core.int? step,
    $core.int? score,
    $core.int? stars,
    $core.int? ms,
    $core.bool? aborted,
  }) {
    final result = MatchPeer._();
    if (match != null) result.match = match;
    if (state != null) result.state = state;
    if (step != null) result.step = step;
    if (score != null) result.score = score;
    if (stars != null) result.stars = stars;
    if (ms != null) result.ms = ms;
    if (aborted != null) result.aborted = aborted;
    return result;
  }

  MatchPeer._();

  factory MatchPeer.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      MatchPeer()..mergeFromBuffer(data, registry);
  factory MatchPeer.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      MatchPeer()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'MatchPeer',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: MatchPeer.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'match', fieldType: $pb.PbFieldType.OU3)
    ..aE<PeerState>(2, _omitFieldNames ? '' : 'state',
        enumValues: PeerState.values)
    ..aI(3, _omitFieldNames ? '' : 'step', fieldType: $pb.PbFieldType.OU3)
    ..aI(4, _omitFieldNames ? '' : 'score', fieldType: $pb.PbFieldType.OS3)
    ..aI(5, _omitFieldNames ? '' : 'stars', fieldType: $pb.PbFieldType.OU3)
    ..aI(6, _omitFieldNames ? '' : 'ms', fieldType: $pb.PbFieldType.OU3)
    ..aOB(7, _omitFieldNames ? '' : 'aborted')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  MatchPeer clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  MatchPeer copyWith(void Function(MatchPeer) updates) =>
      super.copyWith((message) => updates(message as MatchPeer)) as MatchPeer;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use MatchPeer() / MatchPeer.new instead')
  static MatchPeer create() => MatchPeer._();
  static $pb.GeneratedMessage $_createMessage() => MatchPeer._();
  @$core.override
  MatchPeer createEmptyInstance() => MatchPeer._();
  @$core.pragma('dart2js:noInline')
  static MatchPeer getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<MatchPeer>(MatchPeer.$_createMessage);
  static MatchPeer? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get match => $_getIZ(0);
  @$pb.TagNumber(1)
  set match($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasMatch() => $_has(0);
  @$pb.TagNumber(1)
  void clearMatch() => $_clearField(1);

  @$pb.TagNumber(2)
  PeerState get state => $_getN(1);
  @$pb.TagNumber(2)
  set state(PeerState value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasState() => $_has(1);
  @$pb.TagNumber(2)
  void clearState() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.int get step => $_getIZ(2);
  @$pb.TagNumber(3)
  set step($core.int value) => $_setUnsignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasStep() => $_has(2);
  @$pb.TagNumber(3)
  void clearStep() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.int get score => $_getIZ(3);
  @$pb.TagNumber(4)
  set score($core.int value) => $_setSignedInt32(3, value);
  @$pb.TagNumber(4)
  $core.bool hasScore() => $_has(3);
  @$pb.TagNumber(4)
  void clearScore() => $_clearField(4);

  @$pb.TagNumber(5)
  $core.int get stars => $_getIZ(4);
  @$pb.TagNumber(5)
  set stars($core.int value) => $_setUnsignedInt32(4, value);
  @$pb.TagNumber(5)
  $core.bool hasStars() => $_has(4);
  @$pb.TagNumber(5)
  void clearStars() => $_clearField(5);

  @$pb.TagNumber(6)
  $core.int get ms => $_getIZ(5);
  @$pb.TagNumber(6)
  set ms($core.int value) => $_setUnsignedInt32(5, value);
  @$pb.TagNumber(6)
  $core.bool hasMs() => $_has(5);
  @$pb.TagNumber(6)
  void clearMs() => $_clearField(6);

  @$pb.TagNumber(7)
  $core.bool get aborted => $_getBF(6);
  @$pb.TagNumber(7)
  set aborted($core.bool value) => $_setBool(6, value);
  @$pb.TagNumber(7)
  $core.bool hasAborted() => $_has(6);
  @$pb.TagNumber(7)
  void clearAborted() => $_clearField(7);
}

/// Both ready: start at start_ms (server time).
class MatchGo extends $pb.GeneratedMessage {
  factory MatchGo({
    $core.int? match,
    $fixnum.Int64? startMs,
  }) {
    final result = MatchGo._();
    if (match != null) result.match = match;
    if (startMs != null) result.startMs = startMs;
    return result;
  }

  MatchGo._();

  factory MatchGo.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      MatchGo()..mergeFromBuffer(data, registry);
  factory MatchGo.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      MatchGo()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'MatchGo',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: MatchGo.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'match', fieldType: $pb.PbFieldType.OU3)
    ..a<$fixnum.Int64>(2, _omitFieldNames ? '' : 'startMs', $pb.PbFieldType.OU6,
        defaultOrMaker: $fixnum.Int64.ZERO)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  MatchGo clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  MatchGo copyWith(void Function(MatchGo) updates) =>
      super.copyWith((message) => updates(message as MatchGo)) as MatchGo;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use MatchGo() / MatchGo.new instead')
  static MatchGo create() => MatchGo._();
  static $pb.GeneratedMessage $_createMessage() => MatchGo._();
  @$core.override
  MatchGo createEmptyInstance() => MatchGo._();
  @$core.pragma('dart2js:noInline')
  static MatchGo getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<MatchGo>(MatchGo.$_createMessage);
  static MatchGo? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get match => $_getIZ(0);
  @$pb.TagNumber(1)
  set match($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasMatch() => $_has(0);
  @$pb.TagNumber(1)
  void clearMatch() => $_clearField(1);

  @$pb.TagNumber(2)
  $fixnum.Int64 get startMs => $_getI64(1);
  @$pb.TagNumber(2)
  set startMs($fixnum.Int64 value) => $_setInt64(1, value);
  @$pb.TagNumber(2)
  $core.bool hasStartMs() => $_has(1);
  @$pb.TagNumber(2)
  void clearStartMs() => $_clearField(2);
}

/// The other seat's move (answer with MoveAck).
class MoveIn extends $pb.GeneratedMessage {
  factory MoveIn({
    $core.int? match,
    $core.int? ply,
    $core.Iterable<$core.int>? a,
  }) {
    final result = MoveIn._();
    if (match != null) result.match = match;
    if (ply != null) result.ply = ply;
    if (a != null) result.a.addAll(a);
    return result;
  }

  MoveIn._();

  factory MoveIn.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      MoveIn()..mergeFromBuffer(data, registry);
  factory MoveIn.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      MoveIn()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'MoveIn',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: MoveIn.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'match', fieldType: $pb.PbFieldType.OU3)
    ..aI(2, _omitFieldNames ? '' : 'ply', fieldType: $pb.PbFieldType.OU3)
    ..p<$core.int>(3, _omitFieldNames ? '' : 'a', $pb.PbFieldType.KS3)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  MoveIn clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  MoveIn copyWith(void Function(MoveIn) updates) =>
      super.copyWith((message) => updates(message as MoveIn)) as MoveIn;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use MoveIn() / MoveIn.new instead')
  static MoveIn create() => MoveIn._();
  static $pb.GeneratedMessage $_createMessage() => MoveIn._();
  @$core.override
  MoveIn createEmptyInstance() => MoveIn._();
  @$core.pragma('dart2js:noInline')
  static MoveIn getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<MoveIn>(MoveIn.$_createMessage);
  static MoveIn? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get match => $_getIZ(0);
  @$pb.TagNumber(1)
  set match($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasMatch() => $_has(0);
  @$pb.TagNumber(1)
  void clearMatch() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.int get ply => $_getIZ(1);
  @$pb.TagNumber(2)
  set ply($core.int value) => $_setUnsignedInt32(1, value);
  @$pb.TagNumber(2)
  $core.bool hasPly() => $_has(1);
  @$pb.TagNumber(2)
  void clearPly() => $_clearField(2);

  @$pb.TagNumber(3)
  $pb.PbList<$core.int> get a => $_getList(2);
}

class MatchEnd extends $pb.GeneratedMessage {
  factory MatchEnd({
    $core.int? match,
    EndReason? reason,
    $core.int? loser,
  }) {
    final result = MatchEnd._();
    if (match != null) result.match = match;
    if (reason != null) result.reason = reason;
    if (loser != null) result.loser = loser;
    return result;
  }

  MatchEnd._();

  factory MatchEnd.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      MatchEnd()..mergeFromBuffer(data, registry);
  factory MatchEnd.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      MatchEnd()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'MatchEnd',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: MatchEnd.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'match', fieldType: $pb.PbFieldType.OU3)
    ..aE<EndReason>(2, _omitFieldNames ? '' : 'reason',
        enumValues: EndReason.values)
    ..aI(3, _omitFieldNames ? '' : 'loser', fieldType: $pb.PbFieldType.OU3)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  MatchEnd clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  MatchEnd copyWith(void Function(MatchEnd) updates) =>
      super.copyWith((message) => updates(message as MatchEnd)) as MatchEnd;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use MatchEnd() / MatchEnd.new instead')
  static MatchEnd create() => MatchEnd._();
  static $pb.GeneratedMessage $_createMessage() => MatchEnd._();
  @$core.override
  MatchEnd createEmptyInstance() => MatchEnd._();
  @$core.pragma('dart2js:noInline')
  static MatchEnd getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<MatchEnd>(MatchEnd.$_createMessage);
  static MatchEnd? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get match => $_getIZ(0);
  @$pb.TagNumber(1)
  set match($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasMatch() => $_has(0);
  @$pb.TagNumber(1)
  void clearMatch() => $_clearField(1);

  @$pb.TagNumber(2)
  EndReason get reason => $_getN(1);
  @$pb.TagNumber(2)
  set reason(EndReason value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasReason() => $_has(1);
  @$pb.TagNumber(2)
  void clearReason() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.int get loser => $_getIZ(2);
  @$pb.TagNumber(3)
  set loser($core.int value) => $_setUnsignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasLoser() => $_has(2);
  @$pb.TagNumber(3)
  void clearLoser() => $_clearField(3);
}

/// A group photo at the meetup (specs/coop.md v7 "Srazy"): the sender is within coop.meet_photo_m of
/// the landmark, a meetup candidate (hero) of the room's city. The server sends MeetShotGo to everyone
/// of the instance around the landmark; nothing is stored, the photos stay on the devices.
class MeetShot extends $pb.GeneratedMessage {
  factory MeetShot({
    $core.int? landmark,
  }) {
    final result = MeetShot._();
    if (landmark != null) result.landmark = landmark;
    return result;
  }

  MeetShot._();

  factory MeetShot.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      MeetShot()..mergeFromBuffer(data, registry);
  factory MeetShot.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      MeetShot()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'MeetShot',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: MeetShot.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'landmark', fieldType: $pb.PbFieldType.OU3)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  MeetShot clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  MeetShot copyWith(void Function(MeetShot) updates) =>
      super.copyWith((message) => updates(message as MeetShot)) as MeetShot;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use MeetShot() / MeetShot.new instead')
  static MeetShot create() => MeetShot._();
  static $pb.GeneratedMessage $_createMessage() => MeetShot._();
  @$core.override
  MeetShot createEmptyInstance() => MeetShot._();
  @$core.pragma('dart2js:noInline')
  static MeetShot getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<MeetShot>(MeetShot.$_createMessage);
  static MeetShot? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get landmark => $_getIZ(0);
  @$pb.TagNumber(1)
  set landmark($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasLandmark() => $_has(0);
  @$pb.TagNumber(1)
  void clearLandmark() => $_clearField(1);
}

/// Everyone around the landmark takes the group photo at at_ms (server time).
class MeetShotGo extends $pb.GeneratedMessage {
  factory MeetShotGo({
    $core.int? from,
    $core.int? landmark,
    $fixnum.Int64? atMs,
  }) {
    final result = MeetShotGo._();
    if (from != null) result.from = from;
    if (landmark != null) result.landmark = landmark;
    if (atMs != null) result.atMs = atMs;
    return result;
  }

  MeetShotGo._();

  factory MeetShotGo.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      MeetShotGo()..mergeFromBuffer(data, registry);
  factory MeetShotGo.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      MeetShotGo()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'MeetShotGo',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: MeetShotGo.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'from', fieldType: $pb.PbFieldType.OU3)
    ..aI(2, _omitFieldNames ? '' : 'landmark', fieldType: $pb.PbFieldType.OU3)
    ..a<$fixnum.Int64>(3, _omitFieldNames ? '' : 'atMs', $pb.PbFieldType.OU6,
        defaultOrMaker: $fixnum.Int64.ZERO)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  MeetShotGo clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  MeetShotGo copyWith(void Function(MeetShotGo) updates) =>
      super.copyWith((message) => updates(message as MeetShotGo)) as MeetShotGo;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use MeetShotGo() / MeetShotGo.new instead')
  static MeetShotGo create() => MeetShotGo._();
  static $pb.GeneratedMessage $_createMessage() => MeetShotGo._();
  @$core.override
  MeetShotGo createEmptyInstance() => MeetShotGo._();
  @$core.pragma('dart2js:noInline')
  static MeetShotGo getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<MeetShotGo>(MeetShotGo.$_createMessage);
  static MeetShotGo? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get from => $_getIZ(0);
  @$pb.TagNumber(1)
  set from($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasFrom() => $_has(0);
  @$pb.TagNumber(1)
  void clearFrom() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.int get landmark => $_getIZ(1);
  @$pb.TagNumber(2)
  set landmark($core.int value) => $_setUnsignedInt32(1, value);
  @$pb.TagNumber(2)
  $core.bool hasLandmark() => $_has(1);
  @$pb.TagNumber(2)
  void clearLandmark() => $_clearField(2);

  @$pb.TagNumber(3)
  $fixnum.Int64 get atMs => $_getI64(2);
  @$pb.TagNumber(3)
  set atMs($fixnum.Int64 value) => $_setInt64(2, value);
  @$pb.TagNumber(3)
  $core.bool hasAtMs() => $_has(2);
  @$pb.TagNumber(3)
  void clearAtMs() => $_clearField(3);
}

/// Progress of the own crew in this UTC week (Monday 00:00 UTC on): metres driven in a convoy by its
/// members, each counting their own distance (specs/coop.md v7 "Cíl party na týden").
class PartyWeek extends $pb.GeneratedMessage {
  factory PartyWeek({
    $core.int? week,
    $fixnum.Int64? dm,
    $fixnum.Int64? goalDm,
  }) {
    final result = PartyWeek._();
    if (week != null) result.week = week;
    if (dm != null) result.dm = dm;
    if (goalDm != null) result.goalDm = goalDm;
    return result;
  }

  PartyWeek._();

  factory PartyWeek.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      PartyWeek()..mergeFromBuffer(data, registry);
  factory PartyWeek.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      PartyWeek()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'PartyWeek',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: PartyWeek.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'week', fieldType: $pb.PbFieldType.OU3)
    ..a<$fixnum.Int64>(2, _omitFieldNames ? '' : 'dm', $pb.PbFieldType.OU6,
        defaultOrMaker: $fixnum.Int64.ZERO)
    ..a<$fixnum.Int64>(3, _omitFieldNames ? '' : 'goalDm', $pb.PbFieldType.OU6,
        defaultOrMaker: $fixnum.Int64.ZERO)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PartyWeek clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PartyWeek copyWith(void Function(PartyWeek) updates) =>
      super.copyWith((message) => updates(message as PartyWeek)) as PartyWeek;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use PartyWeek() / PartyWeek.new instead')
  static PartyWeek create() => PartyWeek._();
  static $pb.GeneratedMessage $_createMessage() => PartyWeek._();
  @$core.override
  PartyWeek createEmptyInstance() => PartyWeek._();
  @$core.pragma('dart2js:noInline')
  static PartyWeek getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<PartyWeek>(PartyWeek.$_createMessage);
  static PartyWeek? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get week => $_getIZ(0);
  @$pb.TagNumber(1)
  set week($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasWeek() => $_has(0);
  @$pb.TagNumber(1)
  void clearWeek() => $_clearField(1);

  @$pb.TagNumber(2)
  $fixnum.Int64 get dm => $_getI64(1);
  @$pb.TagNumber(2)
  set dm($fixnum.Int64 value) => $_setInt64(1, value);
  @$pb.TagNumber(2)
  $core.bool hasDm() => $_has(1);
  @$pb.TagNumber(2)
  void clearDm() => $_clearField(2);

  @$pb.TagNumber(3)
  $fixnum.Int64 get goalDm => $_getI64(2);
  @$pb.TagNumber(3)
  set goalDm($fixnum.Int64 value) => $_setInt64(2, value);
  @$pb.TagNumber(3)
  $core.bool hasGoalDm() => $_has(2);
  @$pb.TagNumber(3)
  void clearGoalDm() => $_clearField(3);
}

/// Announce a race (button, invitation, rematch). The pack values let the server check the bounds
/// without city packs: ncp and len_dm of the track in the sender's pack (len_dm must lie in the
/// race.len_m band of the track kind), fp = the track fingerprint of races.pb.
class RaceNew extends $pb.GeneratedMessage {
  factory RaceNew({
    $core.int? track,
    $core.int? laps,
    $core.bool? collisions,
    $core.int? fp,
    $core.int? tier,
    $core.int? ncp,
    $core.int? lenDm,
  }) {
    final result = RaceNew._();
    if (track != null) result.track = track;
    if (laps != null) result.laps = laps;
    if (collisions != null) result.collisions = collisions;
    if (fp != null) result.fp = fp;
    if (tier != null) result.tier = tier;
    if (ncp != null) result.ncp = ncp;
    if (lenDm != null) result.lenDm = lenDm;
    return result;
  }

  RaceNew._();

  factory RaceNew.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      RaceNew()..mergeFromBuffer(data, registry);
  factory RaceNew.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      RaceNew()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'RaceNew',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: RaceNew.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'track', fieldType: $pb.PbFieldType.OU3)
    ..aI(2, _omitFieldNames ? '' : 'laps', fieldType: $pb.PbFieldType.OU3)
    ..aOB(3, _omitFieldNames ? '' : 'collisions')
    ..aI(4, _omitFieldNames ? '' : 'fp', fieldType: $pb.PbFieldType.OU3)
    ..aI(5, _omitFieldNames ? '' : 'tier', fieldType: $pb.PbFieldType.OU3)
    ..aI(6, _omitFieldNames ? '' : 'ncp', fieldType: $pb.PbFieldType.OU3)
    ..aI(7, _omitFieldNames ? '' : 'lenDm', fieldType: $pb.PbFieldType.OU3)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RaceNew clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RaceNew copyWith(void Function(RaceNew) updates) =>
      super.copyWith((message) => updates(message as RaceNew)) as RaceNew;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use RaceNew() / RaceNew.new instead')
  static RaceNew create() => RaceNew._();
  static $pb.GeneratedMessage $_createMessage() => RaceNew._();
  @$core.override
  RaceNew createEmptyInstance() => RaceNew._();
  @$core.pragma('dart2js:noInline')
  static RaceNew getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<RaceNew>(RaceNew.$_createMessage);
  static RaceNew? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get track => $_getIZ(0);
  @$pb.TagNumber(1)
  set track($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasTrack() => $_has(0);
  @$pb.TagNumber(1)
  void clearTrack() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.int get laps => $_getIZ(1);
  @$pb.TagNumber(2)
  set laps($core.int value) => $_setUnsignedInt32(1, value);
  @$pb.TagNumber(2)
  $core.bool hasLaps() => $_has(1);
  @$pb.TagNumber(2)
  void clearLaps() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.bool get collisions => $_getBF(2);
  @$pb.TagNumber(3)
  set collisions($core.bool value) => $_setBool(2, value);
  @$pb.TagNumber(3)
  $core.bool hasCollisions() => $_has(2);
  @$pb.TagNumber(3)
  void clearCollisions() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.int get fp => $_getIZ(3);
  @$pb.TagNumber(4)
  set fp($core.int value) => $_setUnsignedInt32(3, value);
  @$pb.TagNumber(4)
  $core.bool hasFp() => $_has(3);
  @$pb.TagNumber(4)
  void clearFp() => $_clearField(4);

  @$pb.TagNumber(5)
  $core.int get tier => $_getIZ(4);
  @$pb.TagNumber(5)
  set tier($core.int value) => $_setUnsignedInt32(4, value);
  @$pb.TagNumber(5)
  $core.bool hasTier() => $_has(4);
  @$pb.TagNumber(5)
  void clearTier() => $_clearField(5);

  @$pb.TagNumber(6)
  $core.int get ncp => $_getIZ(5);
  @$pb.TagNumber(6)
  set ncp($core.int value) => $_setUnsignedInt32(5, value);
  @$pb.TagNumber(6)
  $core.bool hasNcp() => $_has(5);
  @$pb.TagNumber(6)
  void clearNcp() => $_clearField(6);

  @$pb.TagNumber(7)
  $core.int get lenDm => $_getIZ(6);
  @$pb.TagNumber(7)
  set lenDm($core.int value) => $_setUnsignedInt32(6, value);
  @$pb.TagNumber(7)
  $core.bool hasLenDm() => $_has(6);
  @$pb.TagNumber(7)
  void clearLenDm() => $_clearField(7);
}

/// Enter the open race (only in phase open). fp must equal the announcer's.
class RaceJoin extends $pb.GeneratedMessage {
  factory RaceJoin({
    $core.int? race,
    $core.int? fp,
    $core.int? tier,
  }) {
    final result = RaceJoin._();
    if (race != null) result.race = race;
    if (fp != null) result.fp = fp;
    if (tier != null) result.tier = tier;
    return result;
  }

  RaceJoin._();

  factory RaceJoin.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      RaceJoin()..mergeFromBuffer(data, registry);
  factory RaceJoin.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      RaceJoin()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'RaceJoin',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: RaceJoin.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'race', fieldType: $pb.PbFieldType.OU3)
    ..aI(2, _omitFieldNames ? '' : 'fp', fieldType: $pb.PbFieldType.OU3)
    ..aI(3, _omitFieldNames ? '' : 'tier', fieldType: $pb.PbFieldType.OU3)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RaceJoin clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RaceJoin copyWith(void Function(RaceJoin) updates) =>
      super.copyWith((message) => updates(message as RaceJoin)) as RaceJoin;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use RaceJoin() / RaceJoin.new instead')
  static RaceJoin create() => RaceJoin._();
  static $pb.GeneratedMessage $_createMessage() => RaceJoin._();
  @$core.override
  RaceJoin createEmptyInstance() => RaceJoin._();
  @$core.pragma('dart2js:noInline')
  static RaceJoin getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<RaceJoin>(RaceJoin.$_createMessage);
  static RaceJoin? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get race => $_getIZ(0);
  @$pb.TagNumber(1)
  set race($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasRace() => $_has(0);
  @$pb.TagNumber(1)
  void clearRace() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.int get fp => $_getIZ(1);
  @$pb.TagNumber(2)
  set fp($core.int value) => $_setUnsignedInt32(1, value);
  @$pb.TagNumber(2)
  $core.bool hasFp() => $_has(1);
  @$pb.TagNumber(2)
  void clearFp() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.int get tier => $_getIZ(2);
  @$pb.TagNumber(3)
  set tier($core.int value) => $_setUnsignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasTier() => $_has(2);
  @$pb.TagNumber(3)
  void clearTier() => $_clearField(3);
}

/// The own car stands in the grid zone: the next free grid slot (who comes first stands in front).
class RaceReady extends $pb.GeneratedMessage {
  factory RaceReady({
    $core.int? race,
  }) {
    final result = RaceReady._();
    if (race != null) result.race = race;
    return result;
  }

  RaceReady._();

  factory RaceReady.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      RaceReady()..mergeFromBuffer(data, registry);
  factory RaceReady.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      RaceReady()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'RaceReady',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: RaceReady.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'race', fieldType: $pb.PbFieldType.OU3)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RaceReady clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RaceReady copyWith(void Function(RaceReady) updates) =>
      super.copyWith((message) => updates(message as RaceReady)) as RaceReady;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use RaceReady() / RaceReady.new instead')
  static RaceReady create() => RaceReady._();
  static $pb.GeneratedMessage $_createMessage() => RaceReady._();
  @$core.override
  RaceReady createEmptyInstance() => RaceReady._();
  @$core.pragma('dart2js:noInline')
  static RaceReady getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<RaceReady>(RaceReady.$_createMessage);
  static RaceReady? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get race => $_getIZ(0);
  @$pb.TagNumber(1)
  set race($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasRace() => $_has(0);
  @$pb.TagNumber(1)
  void clearRace() => $_clearField(1);
}

/// A checkpoint passed: lap, checkpoint index (0 = the line, closes a lap), race time in ms.
class RaceCp extends $pb.GeneratedMessage {
  factory RaceCp({
    $core.int? race,
    $core.int? lap,
    $core.int? cp,
    $core.int? ms,
  }) {
    final result = RaceCp._();
    if (race != null) result.race = race;
    if (lap != null) result.lap = lap;
    if (cp != null) result.cp = cp;
    if (ms != null) result.ms = ms;
    return result;
  }

  RaceCp._();

  factory RaceCp.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      RaceCp()..mergeFromBuffer(data, registry);
  factory RaceCp.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      RaceCp()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'RaceCp',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: RaceCp.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'race', fieldType: $pb.PbFieldType.OU3)
    ..aI(2, _omitFieldNames ? '' : 'lap', fieldType: $pb.PbFieldType.OU3)
    ..aI(3, _omitFieldNames ? '' : 'cp', fieldType: $pb.PbFieldType.OU3)
    ..aI(4, _omitFieldNames ? '' : 'ms', fieldType: $pb.PbFieldType.OU3)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RaceCp clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RaceCp copyWith(void Function(RaceCp) updates) =>
      super.copyWith((message) => updates(message as RaceCp)) as RaceCp;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use RaceCp() / RaceCp.new instead')
  static RaceCp create() => RaceCp._();
  static $pb.GeneratedMessage $_createMessage() => RaceCp._();
  @$core.override
  RaceCp createEmptyInstance() => RaceCp._();
  @$core.pragma('dart2js:noInline')
  static RaceCp getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<RaceCp>(RaceCp.$_createMessage);
  static RaceCp? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get race => $_getIZ(0);
  @$pb.TagNumber(1)
  set race($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasRace() => $_has(0);
  @$pb.TagNumber(1)
  void clearRace() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.int get lap => $_getIZ(1);
  @$pb.TagNumber(2)
  set lap($core.int value) => $_setUnsignedInt32(1, value);
  @$pb.TagNumber(2)
  $core.bool hasLap() => $_has(1);
  @$pb.TagNumber(2)
  void clearLap() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.int get cp => $_getIZ(2);
  @$pb.TagNumber(3)
  set cp($core.int value) => $_setUnsignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasCp() => $_has(2);
  @$pb.TagNumber(3)
  void clearCp() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.int get ms => $_getIZ(3);
  @$pb.TagNumber(4)
  set ms($core.int value) => $_setUnsignedInt32(3, value);
  @$pb.TagNumber(4)
  $core.bool hasMs() => $_has(3);
  @$pb.TagNumber(4)
  void clearMs() => $_clearField(4);
}

/// Give up (raceGiveUp). Before the lights it leaves the entries.
class RaceLeave extends $pb.GeneratedMessage {
  factory RaceLeave({
    $core.int? race,
  }) {
    final result = RaceLeave._();
    if (race != null) result.race = race;
    return result;
  }

  RaceLeave._();

  factory RaceLeave.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      RaceLeave()..mergeFromBuffer(data, registry);
  factory RaceLeave.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      RaceLeave()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'RaceLeave',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: RaceLeave.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'race', fieldType: $pb.PbFieldType.OU3)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RaceLeave clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RaceLeave copyWith(void Function(RaceLeave) updates) =>
      super.copyWith((message) => updates(message as RaceLeave)) as RaceLeave;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use RaceLeave() / RaceLeave.new instead')
  static RaceLeave create() => RaceLeave._();
  static $pb.GeneratedMessage $_createMessage() => RaceLeave._();
  @$core.override
  RaceLeave createEmptyInstance() => RaceLeave._();
  @$core.pragma('dart2js:noInline')
  static RaceLeave getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<RaceLeave>(RaceLeave.$_createMessage);
  static RaceLeave? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get race => $_getIZ(0);
  @$pb.TagNumber(1)
  set race($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasRace() => $_has(0);
  @$pb.TagNumber(1)
  void clearRace() => $_clearField(1);
}

/// Derby: the own damage, only grows, at most once per race.derby.dmg_rate_s.
class RaceDmg extends $pb.GeneratedMessage {
  factory RaceDmg({
    $core.int? race,
    $core.int? hp,
  }) {
    final result = RaceDmg._();
    if (race != null) result.race = race;
    if (hp != null) result.hp = hp;
    return result;
  }

  RaceDmg._();

  factory RaceDmg.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      RaceDmg()..mergeFromBuffer(data, registry);
  factory RaceDmg.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      RaceDmg()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'RaceDmg',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: RaceDmg.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'race', fieldType: $pb.PbFieldType.OU3)
    ..aI(2, _omitFieldNames ? '' : 'hp', fieldType: $pb.PbFieldType.OU3)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RaceDmg clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RaceDmg copyWith(void Function(RaceDmg) updates) =>
      super.copyWith((message) => updates(message as RaceDmg)) as RaceDmg;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use RaceDmg() / RaceDmg.new instead')
  static RaceDmg create() => RaceDmg._();
  static $pb.GeneratedMessage $_createMessage() => RaceDmg._();
  @$core.override
  RaceDmg createEmptyInstance() => RaceDmg._();
  @$core.pragma('dart2js:noInline')
  static RaceDmg getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<RaceDmg>(RaceDmg.$_createMessage);
  static RaceDmg? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get race => $_getIZ(0);
  @$pb.TagNumber(1)
  set race($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasRace() => $_has(0);
  @$pb.TagNumber(1)
  void clearRace() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.int get hp => $_getIZ(1);
  @$pb.TagNumber(2)
  set hp($core.int value) => $_setUnsignedInt32(1, value);
  @$pb.TagNumber(2)
  $core.bool hasHp() => $_has(1);
  @$pb.TagNumber(2)
  void clearHp() => $_clearField(2);
}

/// Derby: a hit on computer driver k at race time ms with closing speed dv (dm/s). Client → server
/// with by = 1 when the sender drove into the driver (attacker), else 0; server → every racer (the
/// sender too, in the server's order) with by = racer index + 1 of the attacker (0 = nobody).
class RaceHit extends $pb.GeneratedMessage {
  factory RaceHit({
    $core.int? race,
    $core.int? k,
    $core.int? ms,
    $core.int? dv,
    $core.int? by,
  }) {
    final result = RaceHit._();
    if (race != null) result.race = race;
    if (k != null) result.k = k;
    if (ms != null) result.ms = ms;
    if (dv != null) result.dv = dv;
    if (by != null) result.by = by;
    return result;
  }

  RaceHit._();

  factory RaceHit.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      RaceHit()..mergeFromBuffer(data, registry);
  factory RaceHit.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      RaceHit()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'RaceHit',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: RaceHit.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'race', fieldType: $pb.PbFieldType.OU3)
    ..aI(2, _omitFieldNames ? '' : 'k', fieldType: $pb.PbFieldType.OU3)
    ..aI(3, _omitFieldNames ? '' : 'ms', fieldType: $pb.PbFieldType.OU3)
    ..aI(4, _omitFieldNames ? '' : 'dv', fieldType: $pb.PbFieldType.OU3)
    ..aI(5, _omitFieldNames ? '' : 'by', fieldType: $pb.PbFieldType.OU3)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RaceHit clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RaceHit copyWith(void Function(RaceHit) updates) =>
      super.copyWith((message) => updates(message as RaceHit)) as RaceHit;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use RaceHit() / RaceHit.new instead')
  static RaceHit create() => RaceHit._();
  static $pb.GeneratedMessage $_createMessage() => RaceHit._();
  @$core.override
  RaceHit createEmptyInstance() => RaceHit._();
  @$core.pragma('dart2js:noInline')
  static RaceHit getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<RaceHit>(RaceHit.$_createMessage);
  static RaceHit? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get race => $_getIZ(0);
  @$pb.TagNumber(1)
  set race($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasRace() => $_has(0);
  @$pb.TagNumber(1)
  void clearRace() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.int get k => $_getIZ(1);
  @$pb.TagNumber(2)
  set k($core.int value) => $_setUnsignedInt32(1, value);
  @$pb.TagNumber(2)
  $core.bool hasK() => $_has(1);
  @$pb.TagNumber(2)
  void clearK() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.int get ms => $_getIZ(2);
  @$pb.TagNumber(3)
  set ms($core.int value) => $_setUnsignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasMs() => $_has(2);
  @$pb.TagNumber(3)
  void clearMs() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.int get dv => $_getIZ(3);
  @$pb.TagNumber(4)
  set dv($core.int value) => $_setUnsignedInt32(3, value);
  @$pb.TagNumber(4)
  $core.bool hasDv() => $_has(3);
  @$pb.TagNumber(4)
  void clearDv() => $_clearField(4);

  @$pb.TagNumber(5)
  $core.int get by => $_getIZ(4);
  @$pb.TagNumber(5)
  set by($core.int value) => $_setUnsignedInt32(4, value);
  @$pb.TagNumber(5)
  $core.bool hasBy() => $_has(4);
  @$pb.TagNumber(5)
  void clearBy() => $_clearField(5);
}

/// The race of the room: to everyone of protocol 6 in the room when it is announced, to whoever
/// enters the room while it lasts, and with RACE_REFUSE_BUSY to a second RaceNew.
class RaceOpen extends $pb.GeneratedMessage {
  factory RaceOpen({
    $core.int? race,
    $core.int? track,
    $fixnum.Int64? startMs,
    $core.int? from,
    $core.int? laps,
    $core.bool? collisions,
    $core.int? fp,
    RacePhase? phase,
    $core.int? people,
  }) {
    final result = RaceOpen._();
    if (race != null) result.race = race;
    if (track != null) result.track = track;
    if (startMs != null) result.startMs = startMs;
    if (from != null) result.from = from;
    if (laps != null) result.laps = laps;
    if (collisions != null) result.collisions = collisions;
    if (fp != null) result.fp = fp;
    if (phase != null) result.phase = phase;
    if (people != null) result.people = people;
    return result;
  }

  RaceOpen._();

  factory RaceOpen.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      RaceOpen()..mergeFromBuffer(data, registry);
  factory RaceOpen.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      RaceOpen()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'RaceOpen',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: RaceOpen.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'race', fieldType: $pb.PbFieldType.OU3)
    ..aI(2, _omitFieldNames ? '' : 'track', fieldType: $pb.PbFieldType.OU3)
    ..a<$fixnum.Int64>(3, _omitFieldNames ? '' : 'startMs', $pb.PbFieldType.OU6,
        defaultOrMaker: $fixnum.Int64.ZERO)
    ..aI(4, _omitFieldNames ? '' : 'from', fieldType: $pb.PbFieldType.OU3)
    ..aI(5, _omitFieldNames ? '' : 'laps', fieldType: $pb.PbFieldType.OU3)
    ..aOB(6, _omitFieldNames ? '' : 'collisions')
    ..aI(7, _omitFieldNames ? '' : 'fp', fieldType: $pb.PbFieldType.OU3)
    ..aE<RacePhase>(8, _omitFieldNames ? '' : 'phase',
        enumValues: RacePhase.values)
    ..aI(9, _omitFieldNames ? '' : 'people', fieldType: $pb.PbFieldType.OU3)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RaceOpen clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RaceOpen copyWith(void Function(RaceOpen) updates) =>
      super.copyWith((message) => updates(message as RaceOpen)) as RaceOpen;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use RaceOpen() / RaceOpen.new instead')
  static RaceOpen create() => RaceOpen._();
  static $pb.GeneratedMessage $_createMessage() => RaceOpen._();
  @$core.override
  RaceOpen createEmptyInstance() => RaceOpen._();
  @$core.pragma('dart2js:noInline')
  static RaceOpen getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<RaceOpen>(RaceOpen.$_createMessage);
  static RaceOpen? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get race => $_getIZ(0);
  @$pb.TagNumber(1)
  set race($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasRace() => $_has(0);
  @$pb.TagNumber(1)
  void clearRace() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.int get track => $_getIZ(1);
  @$pb.TagNumber(2)
  set track($core.int value) => $_setUnsignedInt32(1, value);
  @$pb.TagNumber(2)
  $core.bool hasTrack() => $_has(1);
  @$pb.TagNumber(2)
  void clearTrack() => $_clearField(2);

  @$pb.TagNumber(3)
  $fixnum.Int64 get startMs => $_getI64(2);
  @$pb.TagNumber(3)
  set startMs($fixnum.Int64 value) => $_setInt64(2, value);
  @$pb.TagNumber(3)
  $core.bool hasStartMs() => $_has(2);
  @$pb.TagNumber(3)
  void clearStartMs() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.int get from => $_getIZ(3);
  @$pb.TagNumber(4)
  set from($core.int value) => $_setUnsignedInt32(3, value);
  @$pb.TagNumber(4)
  $core.bool hasFrom() => $_has(3);
  @$pb.TagNumber(4)
  void clearFrom() => $_clearField(4);

  @$pb.TagNumber(5)
  $core.int get laps => $_getIZ(4);
  @$pb.TagNumber(5)
  set laps($core.int value) => $_setUnsignedInt32(4, value);
  @$pb.TagNumber(5)
  $core.bool hasLaps() => $_has(4);
  @$pb.TagNumber(5)
  void clearLaps() => $_clearField(5);

  @$pb.TagNumber(6)
  $core.bool get collisions => $_getBF(5);
  @$pb.TagNumber(6)
  set collisions($core.bool value) => $_setBool(5, value);
  @$pb.TagNumber(6)
  $core.bool hasCollisions() => $_has(5);
  @$pb.TagNumber(6)
  void clearCollisions() => $_clearField(6);

  @$pb.TagNumber(7)
  $core.int get fp => $_getIZ(6);
  @$pb.TagNumber(7)
  set fp($core.int value) => $_setUnsignedInt32(6, value);
  @$pb.TagNumber(7)
  $core.bool hasFp() => $_has(6);
  @$pb.TagNumber(7)
  void clearFp() => $_clearField(7);

  @$pb.TagNumber(8)
  RacePhase get phase => $_getN(7);
  @$pb.TagNumber(8)
  set phase(RacePhase value) => $_setField(8, value);
  @$pb.TagNumber(8)
  $core.bool hasPhase() => $_has(7);
  @$pb.TagNumber(8)
  void clearPhase() => $_clearField(8);

  @$pb.TagNumber(9)
  $core.int get people => $_getIZ(8);
  @$pb.TagNumber(9)
  set people($core.int value) => $_setUnsignedInt32(8, value);
  @$pb.TagNumber(9)
  $core.bool hasPeople() => $_has(8);
  @$pb.TagNumber(9)
  void clearPeople() => $_clearField(9);
}

class RaceRefuse extends $pb.GeneratedMessage {
  factory RaceRefuse({
    $core.int? race,
    RaceRefuseReason? reason,
  }) {
    final result = RaceRefuse._();
    if (race != null) result.race = race;
    if (reason != null) result.reason = reason;
    return result;
  }

  RaceRefuse._();

  factory RaceRefuse.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      RaceRefuse()..mergeFromBuffer(data, registry);
  factory RaceRefuse.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      RaceRefuse()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'RaceRefuse',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: RaceRefuse.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'race', fieldType: $pb.PbFieldType.OU3)
    ..aE<RaceRefuseReason>(2, _omitFieldNames ? '' : 'reason',
        enumValues: RaceRefuseReason.values)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RaceRefuse clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RaceRefuse copyWith(void Function(RaceRefuse) updates) =>
      super.copyWith((message) => updates(message as RaceRefuse)) as RaceRefuse;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use RaceRefuse() / RaceRefuse.new instead')
  static RaceRefuse create() => RaceRefuse._();
  static $pb.GeneratedMessage $_createMessage() => RaceRefuse._();
  @$core.override
  RaceRefuse createEmptyInstance() => RaceRefuse._();
  @$core.pragma('dart2js:noInline')
  static RaceRefuse getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<RaceRefuse>(RaceRefuse.$_createMessage);
  static RaceRefuse? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get race => $_getIZ(0);
  @$pb.TagNumber(1)
  set race($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasRace() => $_has(0);
  @$pb.TagNumber(1)
  void clearRace() => $_clearField(1);

  @$pb.TagNumber(2)
  RaceRefuseReason get reason => $_getN(1);
  @$pb.TagNumber(2)
  set reason(RaceRefuseReason value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasReason() => $_has(1);
  @$pb.TagNumber(2)
  void clearReason() => $_clearField(2);
}

/// One person in the race; the index in RaceField.racers is the racer index of RaceState and RaceEnd.
class RaceRacer extends $pb.GeneratedMessage {
  factory RaceRacer({
    $core.List<$core.int>? id,
    $core.int? slot,
    $core.int? tier,
    $core.int? grid,
    Name? name,
  }) {
    final result = RaceRacer._();
    if (id != null) result.id = id;
    if (slot != null) result.slot = slot;
    if (tier != null) result.tier = tier;
    if (grid != null) result.grid = grid;
    if (name != null) result.name = name;
    return result;
  }

  RaceRacer._();

  factory RaceRacer.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      RaceRacer()..mergeFromBuffer(data, registry);
  factory RaceRacer.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      RaceRacer()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'RaceRacer',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: RaceRacer.$_createMessage)
    ..a<$core.List<$core.int>>(
        1, _omitFieldNames ? '' : 'id', $pb.PbFieldType.OY)
    ..aI(2, _omitFieldNames ? '' : 'slot', fieldType: $pb.PbFieldType.OU3)
    ..aI(3, _omitFieldNames ? '' : 'tier', fieldType: $pb.PbFieldType.OU3)
    ..aI(4, _omitFieldNames ? '' : 'grid', fieldType: $pb.PbFieldType.OS3)
    ..aOM<Name>(5, _omitFieldNames ? '' : 'name',
        subBuilder: Name.$_createMessage)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RaceRacer clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RaceRacer copyWith(void Function(RaceRacer) updates) =>
      super.copyWith((message) => updates(message as RaceRacer)) as RaceRacer;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use RaceRacer() / RaceRacer.new instead')
  static RaceRacer create() => RaceRacer._();
  static $pb.GeneratedMessage $_createMessage() => RaceRacer._();
  @$core.override
  RaceRacer createEmptyInstance() => RaceRacer._();
  @$core.pragma('dart2js:noInline')
  static RaceRacer getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<RaceRacer>(RaceRacer.$_createMessage);
  static RaceRacer? _defaultInstance;

  @$pb.TagNumber(1)
  $core.List<$core.int> get id => $_getN(0);
  @$pb.TagNumber(1)
  set id($core.List<$core.int> value) => $_setBytes(0, value);
  @$pb.TagNumber(1)
  $core.bool hasId() => $_has(0);
  @$pb.TagNumber(1)
  void clearId() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.int get slot => $_getIZ(1);
  @$pb.TagNumber(2)
  set slot($core.int value) => $_setUnsignedInt32(1, value);
  @$pb.TagNumber(2)
  $core.bool hasSlot() => $_has(1);
  @$pb.TagNumber(2)
  void clearSlot() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.int get tier => $_getIZ(2);
  @$pb.TagNumber(3)
  set tier($core.int value) => $_setUnsignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasTier() => $_has(2);
  @$pb.TagNumber(3)
  void clearTier() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.int get grid => $_getIZ(3);
  @$pb.TagNumber(4)
  set grid($core.int value) => $_setSignedInt32(3, value);
  @$pb.TagNumber(4)
  $core.bool hasGrid() => $_has(3);
  @$pb.TagNumber(4)
  void clearGrid() => $_clearField(4);

  @$pb.TagNumber(5)
  Name get name => $_getN(4);
  @$pb.TagNumber(5)
  set name(Name value) => $_setField(5, value);
  @$pb.TagNumber(5)
  $core.bool hasName() => $_has(4);
  @$pb.TagNumber(5)
  void clearName() => $_clearField(5);
  @$pb.TagNumber(5)
  Name ensureName() => $_ensure(4);
}

/// The field: to every racer when the people or the grid change. From the gather on, ai computer
/// drivers k = 0.. fill the grid behind the people at level (1..5); seed drives them (specs/race.md).
class RaceField extends $pb.GeneratedMessage {
  factory RaceField({
    $core.int? race,
    $core.Iterable<RaceRacer>? racers,
    $core.int? ai,
    $core.int? level,
    $core.int? seed,
    $fixnum.Int64? startMs,
    $core.int? laps,
  }) {
    final result = RaceField._();
    if (race != null) result.race = race;
    if (racers != null) result.racers.addAll(racers);
    if (ai != null) result.ai = ai;
    if (level != null) result.level = level;
    if (seed != null) result.seed = seed;
    if (startMs != null) result.startMs = startMs;
    if (laps != null) result.laps = laps;
    return result;
  }

  RaceField._();

  factory RaceField.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      RaceField()..mergeFromBuffer(data, registry);
  factory RaceField.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      RaceField()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'RaceField',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: RaceField.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'race', fieldType: $pb.PbFieldType.OU3)
    ..pPM<RaceRacer>(2, _omitFieldNames ? '' : 'racers',
        subBuilder: RaceRacer.$_createMessage)
    ..aI(3, _omitFieldNames ? '' : 'ai', fieldType: $pb.PbFieldType.OU3)
    ..aI(4, _omitFieldNames ? '' : 'level', fieldType: $pb.PbFieldType.OU3)
    ..aI(5, _omitFieldNames ? '' : 'seed', fieldType: $pb.PbFieldType.OU3)
    ..a<$fixnum.Int64>(6, _omitFieldNames ? '' : 'startMs', $pb.PbFieldType.OU6,
        defaultOrMaker: $fixnum.Int64.ZERO)
    ..aI(7, _omitFieldNames ? '' : 'laps', fieldType: $pb.PbFieldType.OU3)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RaceField clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RaceField copyWith(void Function(RaceField) updates) =>
      super.copyWith((message) => updates(message as RaceField)) as RaceField;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use RaceField() / RaceField.new instead')
  static RaceField create() => RaceField._();
  static $pb.GeneratedMessage $_createMessage() => RaceField._();
  @$core.override
  RaceField createEmptyInstance() => RaceField._();
  @$core.pragma('dart2js:noInline')
  static RaceField getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<RaceField>(RaceField.$_createMessage);
  static RaceField? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get race => $_getIZ(0);
  @$pb.TagNumber(1)
  set race($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasRace() => $_has(0);
  @$pb.TagNumber(1)
  void clearRace() => $_clearField(1);

  @$pb.TagNumber(2)
  $pb.PbList<RaceRacer> get racers => $_getList(1);

  @$pb.TagNumber(3)
  $core.int get ai => $_getIZ(2);
  @$pb.TagNumber(3)
  set ai($core.int value) => $_setUnsignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasAi() => $_has(2);
  @$pb.TagNumber(3)
  void clearAi() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.int get level => $_getIZ(3);
  @$pb.TagNumber(4)
  set level($core.int value) => $_setUnsignedInt32(3, value);
  @$pb.TagNumber(4)
  $core.bool hasLevel() => $_has(3);
  @$pb.TagNumber(4)
  void clearLevel() => $_clearField(4);

  @$pb.TagNumber(5)
  $core.int get seed => $_getIZ(4);
  @$pb.TagNumber(5)
  set seed($core.int value) => $_setUnsignedInt32(4, value);
  @$pb.TagNumber(5)
  $core.bool hasSeed() => $_has(4);
  @$pb.TagNumber(5)
  void clearSeed() => $_clearField(5);

  @$pb.TagNumber(6)
  $fixnum.Int64 get startMs => $_getI64(5);
  @$pb.TagNumber(6)
  set startMs($fixnum.Int64 value) => $_setInt64(5, value);
  @$pb.TagNumber(6)
  $core.bool hasStartMs() => $_has(5);
  @$pb.TagNumber(6)
  void clearStartMs() => $_clearField(6);

  @$pb.TagNumber(7)
  $core.int get laps => $_getIZ(6);
  @$pb.TagNumber(7)
  set laps($core.int value) => $_setUnsignedInt32(6, value);
  @$pb.TagNumber(7)
  $core.bool hasLaps() => $_has(6);
  @$pb.TagNumber(7)
  void clearLaps() => $_clearField(7);
}

/// The progress of one person (P0 Entry); ms and best are -1 while none.
class RaceRow extends $pb.GeneratedMessage {
  factory RaceRow({
    $core.int? i,
    $core.int? lap,
    $core.int? cp,
    $core.int? cpMs,
    $core.int? ms,
    $core.int? best,
    RaceOut? out,
    $core.int? hp,
    $core.int? td,
    $core.int? wCps,
    $core.int? wMs,
  }) {
    final result = RaceRow._();
    if (i != null) result.i = i;
    if (lap != null) result.lap = lap;
    if (cp != null) result.cp = cp;
    if (cpMs != null) result.cpMs = cpMs;
    if (ms != null) result.ms = ms;
    if (best != null) result.best = best;
    if (out != null) result.out = out;
    if (hp != null) result.hp = hp;
    if (td != null) result.td = td;
    if (wCps != null) result.wCps = wCps;
    if (wMs != null) result.wMs = wMs;
    return result;
  }

  RaceRow._();

  factory RaceRow.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      RaceRow()..mergeFromBuffer(data, registry);
  factory RaceRow.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      RaceRow()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'RaceRow',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: RaceRow.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'i', fieldType: $pb.PbFieldType.OU3)
    ..aI(2, _omitFieldNames ? '' : 'lap', fieldType: $pb.PbFieldType.OU3)
    ..aI(3, _omitFieldNames ? '' : 'cp', fieldType: $pb.PbFieldType.OU3)
    ..aI(4, _omitFieldNames ? '' : 'cpMs', fieldType: $pb.PbFieldType.OU3)
    ..aI(5, _omitFieldNames ? '' : 'ms', fieldType: $pb.PbFieldType.OS3)
    ..aI(6, _omitFieldNames ? '' : 'best', fieldType: $pb.PbFieldType.OS3)
    ..aE<RaceOut>(7, _omitFieldNames ? '' : 'out', enumValues: RaceOut.values)
    ..aI(8, _omitFieldNames ? '' : 'hp', fieldType: $pb.PbFieldType.OU3)
    ..aI(9, _omitFieldNames ? '' : 'td', fieldType: $pb.PbFieldType.OU3)
    ..aI(10, _omitFieldNames ? '' : 'wCps', fieldType: $pb.PbFieldType.OU3)
    ..aI(11, _omitFieldNames ? '' : 'wMs', fieldType: $pb.PbFieldType.OS3)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RaceRow clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RaceRow copyWith(void Function(RaceRow) updates) =>
      super.copyWith((message) => updates(message as RaceRow)) as RaceRow;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use RaceRow() / RaceRow.new instead')
  static RaceRow create() => RaceRow._();
  static $pb.GeneratedMessage $_createMessage() => RaceRow._();
  @$core.override
  RaceRow createEmptyInstance() => RaceRow._();
  @$core.pragma('dart2js:noInline')
  static RaceRow getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<RaceRow>(RaceRow.$_createMessage);
  static RaceRow? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get i => $_getIZ(0);
  @$pb.TagNumber(1)
  set i($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasI() => $_has(0);
  @$pb.TagNumber(1)
  void clearI() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.int get lap => $_getIZ(1);
  @$pb.TagNumber(2)
  set lap($core.int value) => $_setUnsignedInt32(1, value);
  @$pb.TagNumber(2)
  $core.bool hasLap() => $_has(1);
  @$pb.TagNumber(2)
  void clearLap() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.int get cp => $_getIZ(2);
  @$pb.TagNumber(3)
  set cp($core.int value) => $_setUnsignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasCp() => $_has(2);
  @$pb.TagNumber(3)
  void clearCp() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.int get cpMs => $_getIZ(3);
  @$pb.TagNumber(4)
  set cpMs($core.int value) => $_setUnsignedInt32(3, value);
  @$pb.TagNumber(4)
  $core.bool hasCpMs() => $_has(3);
  @$pb.TagNumber(4)
  void clearCpMs() => $_clearField(4);

  @$pb.TagNumber(5)
  $core.int get ms => $_getIZ(4);
  @$pb.TagNumber(5)
  set ms($core.int value) => $_setSignedInt32(4, value);
  @$pb.TagNumber(5)
  $core.bool hasMs() => $_has(4);
  @$pb.TagNumber(5)
  void clearMs() => $_clearField(5);

  @$pb.TagNumber(6)
  $core.int get best => $_getIZ(5);
  @$pb.TagNumber(6)
  set best($core.int value) => $_setSignedInt32(5, value);
  @$pb.TagNumber(6)
  $core.bool hasBest() => $_has(5);
  @$pb.TagNumber(6)
  void clearBest() => $_clearField(6);

  @$pb.TagNumber(7)
  RaceOut get out => $_getN(6);
  @$pb.TagNumber(7)
  set out(RaceOut value) => $_setField(7, value);
  @$pb.TagNumber(7)
  $core.bool hasOut() => $_has(6);
  @$pb.TagNumber(7)
  void clearOut() => $_clearField(7);

  @$pb.TagNumber(8)
  $core.int get hp => $_getIZ(7);
  @$pb.TagNumber(8)
  set hp($core.int value) => $_setUnsignedInt32(7, value);
  @$pb.TagNumber(8)
  $core.bool hasHp() => $_has(7);
  @$pb.TagNumber(8)
  void clearHp() => $_clearField(8);

  @$pb.TagNumber(9)
  $core.int get td => $_getIZ(8);
  @$pb.TagNumber(9)
  set td($core.int value) => $_setUnsignedInt32(8, value);
  @$pb.TagNumber(9)
  $core.bool hasTd() => $_has(8);
  @$pb.TagNumber(9)
  void clearTd() => $_clearField(9);

  @$pb.TagNumber(10)
  $core.int get wCps => $_getIZ(9);
  @$pb.TagNumber(10)
  set wCps($core.int value) => $_setUnsignedInt32(9, value);
  @$pb.TagNumber(10)
  $core.bool hasWCps() => $_has(9);
  @$pb.TagNumber(10)
  void clearWCps() => $_clearField(10);

  @$pb.TagNumber(11)
  $core.int get wMs => $_getIZ(10);
  @$pb.TagNumber(11)
  set wMs($core.int value) => $_setSignedInt32(10, value);
  @$pb.TagNumber(11)
  $core.bool hasWMs() => $_has(10);
  @$pb.TagNumber(11)
  void clearWMs() => $_clearField(11);
}

/// The progress of every person, at most race.state_hz times a second while it changes.
class RaceState extends $pb.GeneratedMessage {
  factory RaceState({
    $core.int? race,
    $core.Iterable<RaceRow>? rows,
  }) {
    final result = RaceState._();
    if (race != null) result.race = race;
    if (rows != null) result.rows.addAll(rows);
    return result;
  }

  RaceState._();

  factory RaceState.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      RaceState()..mergeFromBuffer(data, registry);
  factory RaceState.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      RaceState()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'RaceState',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: RaceState.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'race', fieldType: $pb.PbFieldType.OU3)
    ..pPM<RaceRow>(2, _omitFieldNames ? '' : 'rows',
        subBuilder: RaceRow.$_createMessage)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RaceState clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RaceState copyWith(void Function(RaceState) updates) =>
      super.copyWith((message) => updates(message as RaceState)) as RaceState;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use RaceState() / RaceState.new instead')
  static RaceState create() => RaceState._();
  static $pb.GeneratedMessage $_createMessage() => RaceState._();
  @$core.override
  RaceState createEmptyInstance() => RaceState._();
  @$core.pragma('dart2js:noInline')
  static RaceState getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<RaceState>(RaceState.$_createMessage);
  static RaceState? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get race => $_getIZ(0);
  @$pb.TagNumber(1)
  set race($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasRace() => $_has(0);
  @$pb.TagNumber(1)
  void clearRace() => $_clearField(1);

  @$pb.TagNumber(2)
  $pb.PbList<RaceRow> get rows => $_getList(1);
}

/// A track record: the best race time of the UTC day and of all time with its best lap.
class RaceBest extends $pb.GeneratedMessage {
  factory RaceBest({
    $core.List<$core.int>? id,
    Name? name,
    $core.int? ms,
    $core.int? lapMs,
  }) {
    final result = RaceBest._();
    if (id != null) result.id = id;
    if (name != null) result.name = name;
    if (ms != null) result.ms = ms;
    if (lapMs != null) result.lapMs = lapMs;
    return result;
  }

  RaceBest._();

  factory RaceBest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      RaceBest()..mergeFromBuffer(data, registry);
  factory RaceBest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      RaceBest()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'RaceBest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: RaceBest.$_createMessage)
    ..a<$core.List<$core.int>>(
        1, _omitFieldNames ? '' : 'id', $pb.PbFieldType.OY)
    ..aOM<Name>(2, _omitFieldNames ? '' : 'name',
        subBuilder: Name.$_createMessage)
    ..aI(3, _omitFieldNames ? '' : 'ms', fieldType: $pb.PbFieldType.OU3)
    ..aI(4, _omitFieldNames ? '' : 'lapMs', fieldType: $pb.PbFieldType.OU3)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RaceBest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RaceBest copyWith(void Function(RaceBest) updates) =>
      super.copyWith((message) => updates(message as RaceBest)) as RaceBest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use RaceBest() / RaceBest.new instead')
  static RaceBest create() => RaceBest._();
  static $pb.GeneratedMessage $_createMessage() => RaceBest._();
  @$core.override
  RaceBest createEmptyInstance() => RaceBest._();
  @$core.pragma('dart2js:noInline')
  static RaceBest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<RaceBest>(RaceBest.$_createMessage);
  static RaceBest? _defaultInstance;

  @$pb.TagNumber(1)
  $core.List<$core.int> get id => $_getN(0);
  @$pb.TagNumber(1)
  set id($core.List<$core.int> value) => $_setBytes(0, value);
  @$pb.TagNumber(1)
  $core.bool hasId() => $_has(0);
  @$pb.TagNumber(1)
  void clearId() => $_clearField(1);

  @$pb.TagNumber(2)
  Name get name => $_getN(1);
  @$pb.TagNumber(2)
  set name(Name value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasName() => $_has(1);
  @$pb.TagNumber(2)
  void clearName() => $_clearField(2);
  @$pb.TagNumber(2)
  Name ensureName() => $_ensure(1);

  @$pb.TagNumber(3)
  $core.int get ms => $_getIZ(2);
  @$pb.TagNumber(3)
  set ms($core.int value) => $_setUnsignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasMs() => $_has(2);
  @$pb.TagNumber(3)
  void clearMs() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.int get lapMs => $_getIZ(3);
  @$pb.TagNumber(4)
  set lapMs($core.int value) => $_setUnsignedInt32(3, value);
  @$pb.TagNumber(4)
  $core.bool hasLapMs() => $_has(3);
  @$pb.TagNumber(4)
  void clearLapMs() => $_clearField(4);
}

class RaceRecord extends $pb.GeneratedMessage {
  factory RaceRecord({
    $core.int? track,
    RaceBest? day,
    RaceBest? all,
  }) {
    final result = RaceRecord._();
    if (track != null) result.track = track;
    if (day != null) result.day = day;
    if (all != null) result.all = all;
    return result;
  }

  RaceRecord._();

  factory RaceRecord.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      RaceRecord()..mergeFromBuffer(data, registry);
  factory RaceRecord.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      RaceRecord()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'RaceRecord',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: RaceRecord.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'track', fieldType: $pb.PbFieldType.OU3)
    ..aOM<RaceBest>(2, _omitFieldNames ? '' : 'day',
        subBuilder: RaceBest.$_createMessage)
    ..aOM<RaceBest>(3, _omitFieldNames ? '' : 'all',
        subBuilder: RaceBest.$_createMessage)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RaceRecord clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RaceRecord copyWith(void Function(RaceRecord) updates) =>
      super.copyWith((message) => updates(message as RaceRecord)) as RaceRecord;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use RaceRecord() / RaceRecord.new instead')
  static RaceRecord create() => RaceRecord._();
  static $pb.GeneratedMessage $_createMessage() => RaceRecord._();
  @$core.override
  RaceRecord createEmptyInstance() => RaceRecord._();
  @$core.pragma('dart2js:noInline')
  static RaceRecord getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<RaceRecord>(RaceRecord.$_createMessage);
  static RaceRecord? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get track => $_getIZ(0);
  @$pb.TagNumber(1)
  set track($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasTrack() => $_has(0);
  @$pb.TagNumber(1)
  void clearTrack() => $_clearField(1);

  @$pb.TagNumber(2)
  RaceBest get day => $_getN(1);
  @$pb.TagNumber(2)
  set day(RaceBest value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasDay() => $_has(1);
  @$pb.TagNumber(2)
  void clearDay() => $_clearField(2);
  @$pb.TagNumber(2)
  RaceBest ensureDay() => $_ensure(1);

  @$pb.TagNumber(3)
  RaceBest get all => $_getN(2);
  @$pb.TagNumber(3)
  set all(RaceBest value) => $_setField(3, value);
  @$pb.TagNumber(3)
  $core.bool hasAll() => $_has(2);
  @$pb.TagNumber(3)
  void clearAll() => $_clearField(3);
  @$pb.TagNumber(3)
  RaceBest ensureAll() => $_ensure(2);
}

/// The end (phase done): the final order of the people as racer indices; the computer drivers each
/// client places itself from aiPos. record = the track record after this race (Board.races shape).
class RaceEnd extends $pb.GeneratedMessage {
  factory RaceEnd({
    $core.int? race,
    $core.Iterable<$core.int>? order,
    RaceRecord? record,
    $fixnum.Int64? endMs,
  }) {
    final result = RaceEnd._();
    if (race != null) result.race = race;
    if (order != null) result.order.addAll(order);
    if (record != null) result.record = record;
    if (endMs != null) result.endMs = endMs;
    return result;
  }

  RaceEnd._();

  factory RaceEnd.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      RaceEnd()..mergeFromBuffer(data, registry);
  factory RaceEnd.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      RaceEnd()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'RaceEnd',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: RaceEnd.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'race', fieldType: $pb.PbFieldType.OU3)
    ..p<$core.int>(2, _omitFieldNames ? '' : 'order', $pb.PbFieldType.KU3)
    ..aOM<RaceRecord>(3, _omitFieldNames ? '' : 'record',
        subBuilder: RaceRecord.$_createMessage)
    ..a<$fixnum.Int64>(4, _omitFieldNames ? '' : 'endMs', $pb.PbFieldType.OU6,
        defaultOrMaker: $fixnum.Int64.ZERO)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RaceEnd clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RaceEnd copyWith(void Function(RaceEnd) updates) =>
      super.copyWith((message) => updates(message as RaceEnd)) as RaceEnd;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use RaceEnd() / RaceEnd.new instead')
  static RaceEnd create() => RaceEnd._();
  static $pb.GeneratedMessage $_createMessage() => RaceEnd._();
  @$core.override
  RaceEnd createEmptyInstance() => RaceEnd._();
  @$core.pragma('dart2js:noInline')
  static RaceEnd getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<RaceEnd>(RaceEnd.$_createMessage);
  static RaceEnd? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get race => $_getIZ(0);
  @$pb.TagNumber(1)
  set race($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasRace() => $_has(0);
  @$pb.TagNumber(1)
  void clearRace() => $_clearField(1);

  @$pb.TagNumber(2)
  $pb.PbList<$core.int> get order => $_getList(1);

  @$pb.TagNumber(3)
  RaceRecord get record => $_getN(2);
  @$pb.TagNumber(3)
  set record(RaceRecord value) => $_setField(3, value);
  @$pb.TagNumber(3)
  $core.bool hasRecord() => $_has(2);
  @$pb.TagNumber(3)
  void clearRecord() => $_clearField(3);
  @$pb.TagNumber(3)
  RaceRecord ensureRecord() => $_ensure(2);

  @$pb.TagNumber(4)
  $fixnum.Int64 get endMs => $_getI64(3);
  @$pb.TagNumber(4)
  set endMs($fixnum.Int64 value) => $_setInt64(3, value);
  @$pb.TagNumber(4)
  $core.bool hasEndMs() => $_has(3);
  @$pb.TagNumber(4)
  void clearEndMs() => $_clearField(4);
}

const $core.bool _omitFieldNames =
    $core.bool.fromEnvironment('protobuf.omit_field_names');
const $core.bool _omitMessageNames =
    $core.bool.fromEnvironment('protobuf.omit_message_names');
