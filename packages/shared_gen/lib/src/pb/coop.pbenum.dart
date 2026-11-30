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

import 'package:protobuf/protobuf.dart' as $pb;

class PoseFlag extends $pb.ProtobufEnum {
  static const PoseFlag POSE_FLAG_NONE =
      PoseFlag._(0, _omitEnumNames ? '' : 'POSE_FLAG_NONE');
  static const PoseFlag POSE_FLAG_JUMP =
      PoseFlag._(1, _omitEnumNames ? '' : 'POSE_FLAG_JUMP');
  static const PoseFlag POSE_FLAG_HORN =
      PoseFlag._(2, _omitEnumNames ? '' : 'POSE_FLAG_HORN');
  static const PoseFlag POSE_FLAG_LIGHTS =
      PoseFlag._(4, _omitEnumNames ? '' : 'POSE_FLAG_LIGHTS');
  static const PoseFlag POSE_FLAG_BRAKE =
      PoseFlag._(8, _omitEnumNames ? '' : 'POSE_FLAG_BRAKE');

  static const $core.List<PoseFlag> values = <PoseFlag>[
    POSE_FLAG_NONE,
    POSE_FLAG_JUMP,
    POSE_FLAG_HORN,
    POSE_FLAG_LIGHTS,
    POSE_FLAG_BRAKE,
  ];

  static final $core.Map<$core.int, PoseFlag> _byValue =
      $pb.ProtobufEnum.initByValue(values);
  static PoseFlag? valueOf($core.int value) => _byValue[value];

  const PoseFlag._(super.value, super.name);
}

class Status extends $pb.ProtobufEnum {
  static const Status STATUS_DRIVING =
      Status._(0, _omitEnumNames ? '' : 'STATUS_DRIVING');
  static const Status STATUS_STOPPED =
      Status._(1, _omitEnumNames ? '' : 'STATUS_STOPPED');
  static const Status STATUS_PHONE =
      Status._(2, _omitEnumNames ? '' : 'STATUS_PHONE');
  static const Status STATUS_MINIGAME =
      Status._(3, _omitEnumNames ? '' : 'STATUS_MINIGAME');

  static const $core.List<Status> values = <Status>[
    STATUS_DRIVING,
    STATUS_STOPPED,
    STATUS_PHONE,
    STATUS_MINIGAME,
  ];

  static final $core.List<Status?> _byValue =
      $pb.ProtobufEnum.$_initByValueList(values, 3);
  static Status? valueOf($core.int value) =>
      value < 0 || value >= _byValue.length ? null : _byValue[value];

  const Status._(super.value, super.name);
}

class ThingKind extends $pb.ProtobufEnum {
  static const ThingKind THING_NONE =
      ThingKind._(0, _omitEnumNames ? '' : 'THING_NONE');
  static const ThingKind THING_SPOT =
      ThingKind._(1, _omitEnumNames ? '' : 'THING_SPOT');
  static const ThingKind THING_LANDMARK =
      ThingKind._(2, _omitEnumNames ? '' : 'THING_LANDMARK');
  static const ThingKind THING_DISTRICT =
      ThingKind._(3, _omitEnumNames ? '' : 'THING_DISTRICT');

  static const $core.List<ThingKind> values = <ThingKind>[
    THING_NONE,
    THING_SPOT,
    THING_LANDMARK,
    THING_DISTRICT,
  ];

  static final $core.List<ThingKind?> _byValue =
      $pb.ProtobufEnum.$_initByValueList(values, 3);
  static ThingKind? valueOf($core.int value) =>
      value < 0 || value >= _byValue.length ? null : _byValue[value];

  const ThingKind._(super.value, super.name);
}

class SignalKind extends $pb.ProtobufEnum {
  static const SignalKind SIGNAL_NONE =
      SignalKind._(0, _omitEnumNames ? '' : 'SIGNAL_NONE');

  /// always available
  static const SignalKind SIGNAL_HELLO =
      SignalKind._(1, _omitEnumNames ? '' : 'SIGNAL_HELLO');
  static const SignalKind SIGNAL_THANKS =
      SignalKind._(2, _omitEnumNames ? '' : 'SIGNAL_THANKS');
  static const SignalKind SIGNAL_SORRY =
      SignalKind._(3, _omitEnumNames ? '' : 'SIGNAL_SORRY');
  static const SignalKind SIGNAL_NICE =
      SignalKind._(4, _omitEnumNames ? '' : 'SIGNAL_NICE');
  static const SignalKind SIGNAL_FOLLOW_ME =
      SignalKind._(5, _omitEnumNames ? '' : 'SIGNAL_FOLLOW_ME');
  static const SignalKind SIGNAL_WAIT =
      SignalKind._(6, _omitEnumNames ? '' : 'SIGNAL_WAIT');
  static const SignalKind SIGNAL_COMING =
      SignalKind._(7, _omitEnumNames ? '' : 'SIGNAL_COMING');
  static const SignalKind SIGNAL_MUST_GO =
      SignalKind._(8, _omitEnumNames ? '' : 'SIGNAL_MUST_GO');

  /// invitations (Jedu / Teď ne), thing required
  static const SignalKind SIGNAL_INVITE_GAME =
      SignalKind._(20, _omitEnumNames ? '' : 'SIGNAL_INVITE_GAME');
  static const SignalKind SIGNAL_INVITE_RACE =
      SignalKind._(21, _omitEnumNames ? '' : 'SIGNAL_INVITE_RACE');
  static const SignalKind SIGNAL_INVITE_MEET =
      SignalKind._(22, _omitEnumNames ? '' : 'SIGNAL_INVITE_MEET');
  static const SignalKind SIGNAL_INVITE_PHOTO =
      SignalKind._(23, _omitEnumNames ? '' : 'SIGNAL_INVITE_PHOTO');
  static const SignalKind SIGNAL_INVITE_CONVOY =
      SignalKind._(24, _omitEnumNames ? '' : 'SIGNAL_INVITE_CONVOY');
  static const SignalKind SIGNAL_ACCEPT =
      SignalKind._(30, _omitEnumNames ? '' : 'SIGNAL_ACCEPT');
  static const SignalKind SIGNAL_DECLINE =
      SignalKind._(31, _omitEnumNames ? '' : 'SIGNAL_DECLINE');

  /// after a game
  static const SignalKind SIGNAL_GOOD_GAME =
      SignalKind._(40, _omitEnumNames ? '' : 'SIGNAL_GOOD_GAME');
  static const SignalKind SIGNAL_REMATCH =
      SignalKind._(41, _omitEnumNames ? '' : 'SIGNAL_REMATCH');
  static const SignalKind SIGNAL_ONE_MORE =
      SignalKind._(42, _omitEnumNames ? '' : 'SIGNAL_ONE_MORE');

  static const $core.List<SignalKind> values = <SignalKind>[
    SIGNAL_NONE,
    SIGNAL_HELLO,
    SIGNAL_THANKS,
    SIGNAL_SORRY,
    SIGNAL_NICE,
    SIGNAL_FOLLOW_ME,
    SIGNAL_WAIT,
    SIGNAL_COMING,
    SIGNAL_MUST_GO,
    SIGNAL_INVITE_GAME,
    SIGNAL_INVITE_RACE,
    SIGNAL_INVITE_MEET,
    SIGNAL_INVITE_PHOTO,
    SIGNAL_INVITE_CONVOY,
    SIGNAL_ACCEPT,
    SIGNAL_DECLINE,
    SIGNAL_GOOD_GAME,
    SIGNAL_REMATCH,
    SIGNAL_ONE_MORE,
  ];

  static final $core.Map<$core.int, SignalKind> _byValue =
      $pb.ProtobufEnum.initByValue(values);
  static SignalKind? valueOf($core.int value) => _byValue[value];

  const SignalKind._(super.value, super.name);
}

class NoteKind extends $pb.ProtobufEnum {
  static const NoteKind NOTE_NONE =
      NoteKind._(0, _omitEnumNames ? '' : 'NOTE_NONE');

  /// no thing
  static const NoteKind NOTE_VIEW =
      NoteKind._(1, _omitEnumNames ? '' : 'NOTE_VIEW');
  static const NoteKind NOTE_BUMPY =
      NoteKind._(2, _omitEnumNames ? '' : 'NOTE_BUMPY');
  static const NoteKind NOTE_TRAM =
      NoteKind._(3, _omitEnumNames ? '' : 'NOTE_TRAM');
  static const NoteKind NOTE_MEET =
      NoteKind._(4, _omitEnumNames ? '' : 'NOTE_MEET');
  static const NoteKind NOTE_SLOW =
      NoteKind._(5, _omitEnumNames ? '' : 'NOTE_SLOW');
  static const NoteKind NOTE_SHORTCUT =
      NoteKind._(6, _omitEnumNames ? '' : 'NOTE_SHORTCUT');

  /// with a thing
  static const NoteKind NOTE_GAME =
      NoteKind._(20, _omitEnumNames ? '' : 'NOTE_GAME');
  static const NoteKind NOTE_LANDMARK =
      NoteKind._(21, _omitEnumNames ? '' : 'NOTE_LANDMARK');
  static const NoteKind NOTE_PHOTO =
      NoteKind._(22, _omitEnumNames ? '' : 'NOTE_PHOTO');

  static const $core.List<NoteKind> values = <NoteKind>[
    NOTE_NONE,
    NOTE_VIEW,
    NOTE_BUMPY,
    NOTE_TRAM,
    NOTE_MEET,
    NOTE_SLOW,
    NOTE_SHORTCUT,
    NOTE_GAME,
    NOTE_LANDMARK,
    NOTE_PHOTO,
  ];

  static final $core.Map<$core.int, NoteKind> _byValue =
      $pb.ProtobufEnum.initByValue(values);
  static NoteKind? valueOf($core.int value) => _byValue[value];

  const NoteKind._(super.value, super.name);
}

class RefuseReason extends $pb.ProtobufEnum {
  static const RefuseReason REFUSE_NONE =
      RefuseReason._(0, _omitEnumNames ? '' : 'REFUSE_NONE');
  static const RefuseReason REFUSE_UPDATE =
      RefuseReason._(1, _omitEnumNames ? '' : 'REFUSE_UPDATE');
  static const RefuseReason REFUSE_BAD_KEY =
      RefuseReason._(2, _omitEnumNames ? '' : 'REFUSE_BAD_KEY');
  static const RefuseReason REFUSE_BAD_HELLO =
      RefuseReason._(3, _omitEnumNames ? '' : 'REFUSE_BAD_HELLO');
  static const RefuseReason REFUSE_FULL =
      RefuseReason._(4, _omitEnumNames ? '' : 'REFUSE_FULL');
  static const RefuseReason REFUSE_RATE =
      RefuseReason._(5, _omitEnumNames ? '' : 'REFUSE_RATE');
  static const RefuseReason REFUSE_RENAME =
      RefuseReason._(6, _omitEnumNames ? '' : 'REFUSE_RENAME');

  static const $core.List<RefuseReason> values = <RefuseReason>[
    REFUSE_NONE,
    REFUSE_UPDATE,
    REFUSE_BAD_KEY,
    REFUSE_BAD_HELLO,
    REFUSE_FULL,
    REFUSE_RATE,
    REFUSE_RENAME,
  ];

  static final $core.List<RefuseReason?> _byValue =
      $pb.ProtobufEnum.$_initByValueList(values, 6);
  static RefuseReason? valueOf($core.int value) =>
      value < 0 || value >= _byValue.length ? null : _byValue[value];

  const RefuseReason._(super.value, super.name);
}

const $core.bool _omitEnumNames =
    $core.bool.fromEnvironment('protobuf.omit_enum_names');
