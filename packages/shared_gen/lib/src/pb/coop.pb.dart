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
  }) {
    final result = ClientMsg._();
    if (hello != null) result.hello = hello;
    if (join != null) result.join = join;
    if (pose != null) result.pose = pose;
    if (look != null) result.look = look;
    if (signal != null) result.signal = signal;
    if (ping != null) result.ping = ping;
    if (block != null) result.block = block;
    if (partyNew != null) result.partyNew = partyNew;
    if (rename != null) result.rename = rename;
    if (contact != null) result.contact = contact;
    if (contactsGet != null) result.contactsGet = contactsGet;
    if (partyLeave != null) result.partyLeave = partyLeave;
    if (where != null) result.where = where;
    return result;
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
    0: ClientMsg_Body.notSet
  };
  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ClientMsg',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: ClientMsg.$_createMessage)
    ..oo(0, [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13])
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
  }) {
    final result = Signal._();
    if (kind != null) result.kind = kind;
    if (to != null) result.to = to;
    if (thing != null) result.thing = thing;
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
    0: ServerMsg_Body.notSet
  };
  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ServerMsg',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'coop'),
      createEmptyInstance: ServerMsg.$_createMessage)
    ..oo(0, [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13])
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

const $core.bool _omitFieldNames =
    $core.bool.fromEnvironment('protobuf.omit_field_names');
const $core.bool _omitMessageNames =
    $core.bool.fromEnvironment('protobuf.omit_message_names');
