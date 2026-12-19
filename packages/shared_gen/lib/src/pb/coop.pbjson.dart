// This is a generated file - do not edit.
//
// Generated from coop.proto.

// @dart = 3.3

// ignore_for_file: annotate_overrides, camel_case_types, comment_references
// ignore_for_file: constant_identifier_names
// ignore_for_file: curly_braces_in_flow_control_structures
// ignore_for_file: deprecated_member_use_from_same_package, library_prefixes
// ignore_for_file: non_constant_identifier_names, prefer_relative_imports
// ignore_for_file: unused_import

import 'dart:convert' as $convert;
import 'dart:core' as $core;
import 'dart:typed_data' as $typed_data;

@$core.Deprecated('Use poseFlagDescriptor instead')
const PoseFlag$json = {
  '1': 'PoseFlag',
  '2': [
    {'1': 'POSE_FLAG_NONE', '2': 0},
    {'1': 'POSE_FLAG_JUMP', '2': 1},
    {'1': 'POSE_FLAG_HORN', '2': 2},
    {'1': 'POSE_FLAG_LIGHTS', '2': 4},
    {'1': 'POSE_FLAG_BRAKE', '2': 8},
  ],
};

/// Descriptor for `PoseFlag`. Decode as a `google.protobuf.EnumDescriptorProto`.
final $typed_data.Uint8List poseFlagDescriptor = $convert.base64Decode(
    'CghQb3NlRmxhZxISCg5QT1NFX0ZMQUdfTk9ORRAAEhIKDlBPU0VfRkxBR19KVU1QEAESEgoOUE'
    '9TRV9GTEFHX0hPUk4QAhIUChBQT1NFX0ZMQUdfTElHSFRTEAQSEwoPUE9TRV9GTEFHX0JSQUtF'
    'EAg=');

@$core.Deprecated('Use statusDescriptor instead')
const Status$json = {
  '1': 'Status',
  '2': [
    {'1': 'STATUS_DRIVING', '2': 0},
    {'1': 'STATUS_STOPPED', '2': 1},
    {'1': 'STATUS_PHONE', '2': 2},
    {'1': 'STATUS_MINIGAME', '2': 3},
  ],
};

/// Descriptor for `Status`. Decode as a `google.protobuf.EnumDescriptorProto`.
final $typed_data.Uint8List statusDescriptor = $convert.base64Decode(
    'CgZTdGF0dXMSEgoOU1RBVFVTX0RSSVZJTkcQABISCg5TVEFUVVNfU1RPUFBFRBABEhAKDFNUQV'
    'RVU19QSE9ORRACEhMKD1NUQVRVU19NSU5JR0FNRRAD');

@$core.Deprecated('Use thingKindDescriptor instead')
const ThingKind$json = {
  '1': 'ThingKind',
  '2': [
    {'1': 'THING_NONE', '2': 0},
    {'1': 'THING_SPOT', '2': 1},
    {'1': 'THING_LANDMARK', '2': 2},
    {'1': 'THING_DISTRICT', '2': 3},
    {'1': 'THING_RACE', '2': 4},
  ],
};

/// Descriptor for `ThingKind`. Decode as a `google.protobuf.EnumDescriptorProto`.
final $typed_data.Uint8List thingKindDescriptor = $convert.base64Decode(
    'CglUaGluZ0tpbmQSDgoKVEhJTkdfTk9ORRAAEg4KClRISU5HX1NQT1QQARISCg5USElOR19MQU'
    '5ETUFSSxACEhIKDlRISU5HX0RJU1RSSUNUEAMSDgoKVEhJTkdfUkFDRRAE');

@$core.Deprecated('Use signalKindDescriptor instead')
const SignalKind$json = {
  '1': 'SignalKind',
  '2': [
    {'1': 'SIGNAL_NONE', '2': 0},
    {'1': 'SIGNAL_HELLO', '2': 1},
    {'1': 'SIGNAL_THANKS', '2': 2},
    {'1': 'SIGNAL_SORRY', '2': 3},
    {'1': 'SIGNAL_NICE', '2': 4},
    {'1': 'SIGNAL_FOLLOW_ME', '2': 5},
    {'1': 'SIGNAL_WAIT', '2': 6},
    {'1': 'SIGNAL_COMING', '2': 7},
    {'1': 'SIGNAL_MUST_GO', '2': 8},
    {'1': 'SIGNAL_INVITE_GAME', '2': 20},
    {'1': 'SIGNAL_INVITE_RACE', '2': 21},
    {'1': 'SIGNAL_INVITE_MEET', '2': 22},
    {'1': 'SIGNAL_INVITE_PHOTO', '2': 23},
    {'1': 'SIGNAL_INVITE_CONVOY', '2': 24},
    {'1': 'SIGNAL_ACCEPT', '2': 30},
    {'1': 'SIGNAL_DECLINE', '2': 31},
    {'1': 'SIGNAL_GOOD_GAME', '2': 40},
    {'1': 'SIGNAL_REMATCH', '2': 41},
    {'1': 'SIGNAL_ONE_MORE', '2': 42},
  ],
};

/// Descriptor for `SignalKind`. Decode as a `google.protobuf.EnumDescriptorProto`.
final $typed_data.Uint8List signalKindDescriptor = $convert.base64Decode(
    'CgpTaWduYWxLaW5kEg8KC1NJR05BTF9OT05FEAASEAoMU0lHTkFMX0hFTExPEAESEQoNU0lHTk'
    'FMX1RIQU5LUxACEhAKDFNJR05BTF9TT1JSWRADEg8KC1NJR05BTF9OSUNFEAQSFAoQU0lHTkFM'
    'X0ZPTExPV19NRRAFEg8KC1NJR05BTF9XQUlUEAYSEQoNU0lHTkFMX0NPTUlORxAHEhIKDlNJR0'
    '5BTF9NVVNUX0dPEAgSFgoSU0lHTkFMX0lOVklURV9HQU1FEBQSFgoSU0lHTkFMX0lOVklURV9S'
    'QUNFEBUSFgoSU0lHTkFMX0lOVklURV9NRUVUEBYSFwoTU0lHTkFMX0lOVklURV9QSE9UTxAXEh'
    'gKFFNJR05BTF9JTlZJVEVfQ09OVk9ZEBgSEQoNU0lHTkFMX0FDQ0VQVBAeEhIKDlNJR05BTF9E'
    'RUNMSU5FEB8SFAoQU0lHTkFMX0dPT0RfR0FNRRAoEhIKDlNJR05BTF9SRU1BVENIECkSEwoPU0'
    'lHTkFMX09ORV9NT1JFECo=');

@$core.Deprecated('Use noteKindDescriptor instead')
const NoteKind$json = {
  '1': 'NoteKind',
  '2': [
    {'1': 'NOTE_NONE', '2': 0},
    {'1': 'NOTE_VIEW', '2': 1},
    {'1': 'NOTE_BUMPY', '2': 2},
    {'1': 'NOTE_TRAM', '2': 3},
    {'1': 'NOTE_MEET', '2': 4},
    {'1': 'NOTE_SLOW', '2': 5},
    {'1': 'NOTE_SHORTCUT', '2': 6},
    {'1': 'NOTE_GAME', '2': 20},
    {'1': 'NOTE_LANDMARK', '2': 21},
    {'1': 'NOTE_PHOTO', '2': 22},
  ],
};

/// Descriptor for `NoteKind`. Decode as a `google.protobuf.EnumDescriptorProto`.
final $typed_data.Uint8List noteKindDescriptor = $convert.base64Decode(
    'CghOb3RlS2luZBINCglOT1RFX05PTkUQABINCglOT1RFX1ZJRVcQARIOCgpOT1RFX0JVTVBZEA'
    'ISDQoJTk9URV9UUkFNEAMSDQoJTk9URV9NRUVUEAQSDQoJTk9URV9TTE9XEAUSEQoNTk9URV9T'
    'SE9SVENVVBAGEg0KCU5PVEVfR0FNRRAUEhEKDU5PVEVfTEFORE1BUksQFRIOCgpOT1RFX1BIT1'
    'RPEBY=');

@$core.Deprecated('Use matchModeDescriptor instead')
const MatchMode$json = {
  '1': 'MatchMode',
  '2': [
    {'1': 'MATCH_VERSUS', '2': 0},
    {'1': 'MATCH_TEAM', '2': 1},
    {'1': 'MATCH_TABLE', '2': 2},
  ],
};

/// Descriptor for `MatchMode`. Decode as a `google.protobuf.EnumDescriptorProto`.
final $typed_data.Uint8List matchModeDescriptor = $convert.base64Decode(
    'CglNYXRjaE1vZGUSEAoMTUFUQ0hfVkVSU1VTEAASDgoKTUFUQ0hfVEVBTRABEg8KC01BVENIX1'
    'RBQkxFEAI=');

@$core.Deprecated('Use refuseReasonDescriptor instead')
const RefuseReason$json = {
  '1': 'RefuseReason',
  '2': [
    {'1': 'REFUSE_NONE', '2': 0},
    {'1': 'REFUSE_UPDATE', '2': 1},
    {'1': 'REFUSE_BAD_KEY', '2': 2},
    {'1': 'REFUSE_BAD_HELLO', '2': 3},
    {'1': 'REFUSE_FULL', '2': 4},
    {'1': 'REFUSE_RATE', '2': 5},
    {'1': 'REFUSE_RENAME', '2': 6},
  ],
};

/// Descriptor for `RefuseReason`. Decode as a `google.protobuf.EnumDescriptorProto`.
final $typed_data.Uint8List refuseReasonDescriptor = $convert.base64Decode(
    'CgxSZWZ1c2VSZWFzb24SDwoLUkVGVVNFX05PTkUQABIRCg1SRUZVU0VfVVBEQVRFEAESEgoOUk'
    'VGVVNFX0JBRF9LRVkQAhIUChBSRUZVU0VfQkFEX0hFTExPEAMSDwoLUkVGVVNFX0ZVTEwQBBIP'
    'CgtSRUZVU0VfUkFURRAFEhEKDVJFRlVTRV9SRU5BTUUQBg==');

@$core.Deprecated('Use peerStateDescriptor instead')
const PeerState$json = {
  '1': 'PeerState',
  '2': [
    {'1': 'PEER_NONE', '2': 0},
    {'1': 'PEER_READY', '2': 1},
    {'1': 'PEER_PROGRESS', '2': 2},
    {'1': 'PEER_DONE', '2': 3},
    {'1': 'PEER_AWAY', '2': 4},
    {'1': 'PEER_BACK', '2': 5},
  ],
};

/// Descriptor for `PeerState`. Decode as a `google.protobuf.EnumDescriptorProto`.
final $typed_data.Uint8List peerStateDescriptor = $convert.base64Decode(
    'CglQZWVyU3RhdGUSDQoJUEVFUl9OT05FEAASDgoKUEVFUl9SRUFEWRABEhEKDVBFRVJfUFJPR1'
    'JFU1MQAhINCglQRUVSX0RPTkUQAxINCglQRUVSX0FXQVkQBBINCglQRUVSX0JBQ0sQBQ==');

@$core.Deprecated('Use endReasonDescriptor instead')
const EndReason$json = {
  '1': 'EndReason',
  '2': [
    {'1': 'END_NONE', '2': 0},
    {'1': 'END_DONE', '2': 1},
    {'1': 'END_LEFT', '2': 2},
    {'1': 'END_EXPIRED', '2': 3},
    {'1': 'END_MISMATCH', '2': 4},
    {'1': 'END_TIMEOUT', '2': 5},
    {'1': 'END_FORFEIT', '2': 6},
    {'1': 'END_REPLACED', '2': 7},
  ],
};

/// Descriptor for `EndReason`. Decode as a `google.protobuf.EnumDescriptorProto`.
final $typed_data.Uint8List endReasonDescriptor = $convert.base64Decode(
    'CglFbmRSZWFzb24SDAoIRU5EX05PTkUQABIMCghFTkRfRE9ORRABEgwKCEVORF9MRUZUEAISDw'
    'oLRU5EX0VYUElSRUQQAxIQCgxFTkRfTUlTTUFUQ0gQBBIPCgtFTkRfVElNRU9VVBAFEg8KC0VO'
    'RF9GT1JGRUlUEAYSEAoMRU5EX1JFUExBQ0VEEAc=');

@$core.Deprecated('Use racePhaseDescriptor instead')
const RacePhase$json = {
  '1': 'RacePhase',
  '2': [
    {'1': 'RACE_NONE', '2': 0},
    {'1': 'RACE_OPEN', '2': 1},
    {'1': 'RACE_GATHER', '2': 2},
    {'1': 'RACE_LIGHTS', '2': 3},
    {'1': 'RACE_RUN', '2': 4},
    {'1': 'RACE_DONE', '2': 5},
  ],
};

/// Descriptor for `RacePhase`. Decode as a `google.protobuf.EnumDescriptorProto`.
final $typed_data.Uint8List racePhaseDescriptor = $convert.base64Decode(
    'CglSYWNlUGhhc2USDQoJUkFDRV9OT05FEAASDQoJUkFDRV9PUEVOEAESDwoLUkFDRV9HQVRIRV'
    'IQAhIPCgtSQUNFX0xJR0hUUxADEgwKCFJBQ0VfUlVOEAQSDQoJUkFDRV9ET05FEAU=');

@$core.Deprecated('Use raceRefuseReasonDescriptor instead')
const RaceRefuseReason$json = {
  '1': 'RaceRefuseReason',
  '2': [
    {'1': 'RACE_REFUSE_NONE', '2': 0},
    {'1': 'RACE_REFUSE_BUSY', '2': 1},
    {'1': 'RACE_REFUSE_FULL', '2': 2},
    {'1': 'RACE_REFUSE_PACK', '2': 3},
    {'1': 'RACE_REFUSE_CLOSED', '2': 4},
  ],
};

/// Descriptor for `RaceRefuseReason`. Decode as a `google.protobuf.EnumDescriptorProto`.
final $typed_data.Uint8List raceRefuseReasonDescriptor = $convert.base64Decode(
    'ChBSYWNlUmVmdXNlUmVhc29uEhQKEFJBQ0VfUkVGVVNFX05PTkUQABIUChBSQUNFX1JFRlVTRV'
    '9CVVNZEAESFAoQUkFDRV9SRUZVU0VfRlVMTBACEhQKEFJBQ0VfUkVGVVNFX1BBQ0sQAxIWChJS'
    'QUNFX1JFRlVTRV9DTE9TRUQQBA==');

@$core.Deprecated('Use raceOutDescriptor instead')
const RaceOut$json = {
  '1': 'RaceOut',
  '2': [
    {'1': 'RACE_OUT_NONE', '2': 0},
    {'1': 'RACE_OUT_GAVEUP', '2': 1},
    {'1': 'RACE_OUT_AWAY', '2': 2},
    {'1': 'RACE_OUT_DNF', '2': 3},
    {'1': 'RACE_OUT_WRECKED', '2': 4},
  ],
};

/// Descriptor for `RaceOut`. Decode as a `google.protobuf.EnumDescriptorProto`.
final $typed_data.Uint8List raceOutDescriptor = $convert.base64Decode(
    'CgdSYWNlT3V0EhEKDVJBQ0VfT1VUX05PTkUQABITCg9SQUNFX09VVF9HQVZFVVAQARIRCg1SQU'
    'NFX09VVF9BV0FZEAISEAoMUkFDRV9PVVRfRE5GEAMSFAoQUkFDRV9PVVRfV1JFQ0tFRBAE');

@$core.Deprecated('Use clientMsgDescriptor instead')
const ClientMsg$json = {
  '1': 'ClientMsg',
  '2': [
    {
      '1': 'hello',
      '3': 1,
      '4': 1,
      '5': 11,
      '6': '.coop.Hello',
      '9': 0,
      '10': 'hello'
    },
    {
      '1': 'join',
      '3': 2,
      '4': 1,
      '5': 11,
      '6': '.coop.Join',
      '9': 0,
      '10': 'join'
    },
    {
      '1': 'pose',
      '3': 3,
      '4': 1,
      '5': 11,
      '6': '.coop.Pose',
      '9': 0,
      '10': 'pose'
    },
    {
      '1': 'look',
      '3': 4,
      '4': 1,
      '5': 11,
      '6': '.coop.Look',
      '9': 0,
      '10': 'look'
    },
    {
      '1': 'signal',
      '3': 5,
      '4': 1,
      '5': 11,
      '6': '.coop.Signal',
      '9': 0,
      '10': 'signal'
    },
    {
      '1': 'ping',
      '3': 6,
      '4': 1,
      '5': 11,
      '6': '.coop.Ping',
      '9': 0,
      '10': 'ping'
    },
    {
      '1': 'block',
      '3': 7,
      '4': 1,
      '5': 11,
      '6': '.coop.Block',
      '9': 0,
      '10': 'block'
    },
    {
      '1': 'party_new',
      '3': 8,
      '4': 1,
      '5': 11,
      '6': '.coop.PartyNew',
      '9': 0,
      '10': 'partyNew'
    },
    {
      '1': 'rename',
      '3': 9,
      '4': 1,
      '5': 11,
      '6': '.coop.Rename',
      '9': 0,
      '10': 'rename'
    },
    {
      '1': 'contact',
      '3': 10,
      '4': 1,
      '5': 11,
      '6': '.coop.Contact',
      '9': 0,
      '10': 'contact'
    },
    {
      '1': 'contacts_get',
      '3': 11,
      '4': 1,
      '5': 11,
      '6': '.coop.ContactsGet',
      '9': 0,
      '10': 'contactsGet'
    },
    {
      '1': 'party_leave',
      '3': 12,
      '4': 1,
      '5': 11,
      '6': '.coop.PartyLeave',
      '9': 0,
      '10': 'partyLeave'
    },
    {
      '1': 'where',
      '3': 13,
      '4': 1,
      '5': 11,
      '6': '.coop.Where',
      '9': 0,
      '10': 'where'
    },
    {
      '1': 'result',
      '3': 14,
      '4': 1,
      '5': 11,
      '6': '.coop.Result',
      '9': 0,
      '10': 'result'
    },
    {
      '1': 'board_get',
      '3': 15,
      '4': 1,
      '5': 11,
      '6': '.coop.BoardGet',
      '9': 0,
      '10': 'boardGet'
    },
    {
      '1': 'note_put',
      '3': 16,
      '4': 1,
      '5': 11,
      '6': '.coop.NotePut',
      '9': 0,
      '10': 'notePut'
    },
    {
      '1': 'notes_get',
      '3': 17,
      '4': 1,
      '5': 11,
      '6': '.coop.NotesGet',
      '9': 0,
      '10': 'notesGet'
    },
    {
      '1': 'note_thank',
      '3': 18,
      '4': 1,
      '5': 11,
      '6': '.coop.NoteThank',
      '9': 0,
      '10': 'noteThank'
    },
    {
      '1': 'note_del',
      '3': 19,
      '4': 1,
      '5': 11,
      '6': '.coop.NoteDel',
      '9': 0,
      '10': 'noteDel'
    },
    {
      '1': 'trace_part',
      '3': 20,
      '4': 1,
      '5': 11,
      '6': '.coop.TracePart',
      '9': 0,
      '10': 'tracePart'
    },
    {
      '1': 'traces_get',
      '3': 21,
      '4': 1,
      '5': 11,
      '6': '.coop.TracesGet',
      '9': 0,
      '10': 'tracesGet'
    },
    {
      '1': 'trace_clear',
      '3': 22,
      '4': 1,
      '5': 11,
      '6': '.coop.TraceClear',
      '9': 0,
      '10': 'traceClear'
    },
    {
      '1': 'match_new',
      '3': 23,
      '4': 1,
      '5': 11,
      '6': '.coop.MatchNew',
      '9': 0,
      '10': 'matchNew'
    },
    {
      '1': 'match_ready',
      '3': 24,
      '4': 1,
      '5': 11,
      '6': '.coop.MatchReady',
      '9': 0,
      '10': 'matchReady'
    },
    {
      '1': 'match_progress',
      '3': 25,
      '4': 1,
      '5': 11,
      '6': '.coop.MatchProgress',
      '9': 0,
      '10': 'matchProgress'
    },
    {
      '1': 'match_done',
      '3': 26,
      '4': 1,
      '5': 11,
      '6': '.coop.MatchDone',
      '9': 0,
      '10': 'matchDone'
    },
    {
      '1': 'match_leave',
      '3': 27,
      '4': 1,
      '5': 11,
      '6': '.coop.MatchLeave',
      '9': 0,
      '10': 'matchLeave'
    },
    {
      '1': 'move',
      '3': 28,
      '4': 1,
      '5': 11,
      '6': '.coop.Move',
      '9': 0,
      '10': 'move'
    },
    {
      '1': 'move_ack',
      '3': 29,
      '4': 1,
      '5': 11,
      '6': '.coop.MoveAck',
      '9': 0,
      '10': 'moveAck'
    },
    {
      '1': 'meet_shot',
      '3': 30,
      '4': 1,
      '5': 11,
      '6': '.coop.MeetShot',
      '9': 0,
      '10': 'meetShot'
    },
    {
      '1': 'race_new',
      '3': 31,
      '4': 1,
      '5': 11,
      '6': '.coop.RaceNew',
      '9': 0,
      '10': 'raceNew'
    },
    {
      '1': 'race_join',
      '3': 32,
      '4': 1,
      '5': 11,
      '6': '.coop.RaceJoin',
      '9': 0,
      '10': 'raceJoin'
    },
    {
      '1': 'race_ready',
      '3': 33,
      '4': 1,
      '5': 11,
      '6': '.coop.RaceReady',
      '9': 0,
      '10': 'raceReady'
    },
    {
      '1': 'race_cp',
      '3': 34,
      '4': 1,
      '5': 11,
      '6': '.coop.RaceCp',
      '9': 0,
      '10': 'raceCp'
    },
    {
      '1': 'race_leave',
      '3': 35,
      '4': 1,
      '5': 11,
      '6': '.coop.RaceLeave',
      '9': 0,
      '10': 'raceLeave'
    },
    {
      '1': 'race_dmg',
      '3': 36,
      '4': 1,
      '5': 11,
      '6': '.coop.RaceDmg',
      '9': 0,
      '10': 'raceDmg'
    },
    {
      '1': 'race_hit',
      '3': 37,
      '4': 1,
      '5': 11,
      '6': '.coop.RaceHit',
      '9': 0,
      '10': 'raceHit'
    },
  ],
  '8': [
    {'1': 'body'},
  ],
};

/// Descriptor for `ClientMsg`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List clientMsgDescriptor = $convert.base64Decode(
    'CglDbGllbnRNc2cSIwoFaGVsbG8YASABKAsyCy5jb29wLkhlbGxvSABSBWhlbGxvEiAKBGpvaW'
    '4YAiABKAsyCi5jb29wLkpvaW5IAFIEam9pbhIgCgRwb3NlGAMgASgLMgouY29vcC5Qb3NlSABS'
    'BHBvc2USIAoEbG9vaxgEIAEoCzIKLmNvb3AuTG9va0gAUgRsb29rEiYKBnNpZ25hbBgFIAEoCz'
    'IMLmNvb3AuU2lnbmFsSABSBnNpZ25hbBIgCgRwaW5nGAYgASgLMgouY29vcC5QaW5nSABSBHBp'
    'bmcSIwoFYmxvY2sYByABKAsyCy5jb29wLkJsb2NrSABSBWJsb2NrEi0KCXBhcnR5X25ldxgIIA'
    'EoCzIOLmNvb3AuUGFydHlOZXdIAFIIcGFydHlOZXcSJgoGcmVuYW1lGAkgASgLMgwuY29vcC5S'
    'ZW5hbWVIAFIGcmVuYW1lEikKB2NvbnRhY3QYCiABKAsyDS5jb29wLkNvbnRhY3RIAFIHY29udG'
    'FjdBI2Cgxjb250YWN0c19nZXQYCyABKAsyES5jb29wLkNvbnRhY3RzR2V0SABSC2NvbnRhY3Rz'
    'R2V0EjMKC3BhcnR5X2xlYXZlGAwgASgLMhAuY29vcC5QYXJ0eUxlYXZlSABSCnBhcnR5TGVhdm'
    'USIwoFd2hlcmUYDSABKAsyCy5jb29wLldoZXJlSABSBXdoZXJlEiYKBnJlc3VsdBgOIAEoCzIM'
    'LmNvb3AuUmVzdWx0SABSBnJlc3VsdBItCglib2FyZF9nZXQYDyABKAsyDi5jb29wLkJvYXJkR2'
    'V0SABSCGJvYXJkR2V0EioKCG5vdGVfcHV0GBAgASgLMg0uY29vcC5Ob3RlUHV0SABSB25vdGVQ'
    'dXQSLQoJbm90ZXNfZ2V0GBEgASgLMg4uY29vcC5Ob3Rlc0dldEgAUghub3Rlc0dldBIwCgpub3'
    'RlX3RoYW5rGBIgASgLMg8uY29vcC5Ob3RlVGhhbmtIAFIJbm90ZVRoYW5rEioKCG5vdGVfZGVs'
    'GBMgASgLMg0uY29vcC5Ob3RlRGVsSABSB25vdGVEZWwSMAoKdHJhY2VfcGFydBgUIAEoCzIPLm'
    'Nvb3AuVHJhY2VQYXJ0SABSCXRyYWNlUGFydBIwCgp0cmFjZXNfZ2V0GBUgASgLMg8uY29vcC5U'
    'cmFjZXNHZXRIAFIJdHJhY2VzR2V0EjMKC3RyYWNlX2NsZWFyGBYgASgLMhAuY29vcC5UcmFjZU'
    'NsZWFySABSCnRyYWNlQ2xlYXISLQoJbWF0Y2hfbmV3GBcgASgLMg4uY29vcC5NYXRjaE5ld0gA'
    'UghtYXRjaE5ldxIzCgttYXRjaF9yZWFkeRgYIAEoCzIQLmNvb3AuTWF0Y2hSZWFkeUgAUgptYX'
    'RjaFJlYWR5EjwKDm1hdGNoX3Byb2dyZXNzGBkgASgLMhMuY29vcC5NYXRjaFByb2dyZXNzSABS'
    'DW1hdGNoUHJvZ3Jlc3MSMAoKbWF0Y2hfZG9uZRgaIAEoCzIPLmNvb3AuTWF0Y2hEb25lSABSCW'
    '1hdGNoRG9uZRIzCgttYXRjaF9sZWF2ZRgbIAEoCzIQLmNvb3AuTWF0Y2hMZWF2ZUgAUgptYXRj'
    'aExlYXZlEiAKBG1vdmUYHCABKAsyCi5jb29wLk1vdmVIAFIEbW92ZRIqCghtb3ZlX2FjaxgdIA'
    'EoCzINLmNvb3AuTW92ZUFja0gAUgdtb3ZlQWNrEi0KCW1lZXRfc2hvdBgeIAEoCzIOLmNvb3Au'
    'TWVldFNob3RIAFIIbWVldFNob3QSKgoIcmFjZV9uZXcYHyABKAsyDS5jb29wLlJhY2VOZXdIAF'
    'IHcmFjZU5ldxItCglyYWNlX2pvaW4YICABKAsyDi5jb29wLlJhY2VKb2luSABSCHJhY2VKb2lu'
    'EjAKCnJhY2VfcmVhZHkYISABKAsyDy5jb29wLlJhY2VSZWFkeUgAUglyYWNlUmVhZHkSJwoHcm'
    'FjZV9jcBgiIAEoCzIMLmNvb3AuUmFjZUNwSABSBnJhY2VDcBIwCgpyYWNlX2xlYXZlGCMgASgL'
    'Mg8uY29vcC5SYWNlTGVhdmVIAFIJcmFjZUxlYXZlEioKCHJhY2VfZG1nGCQgASgLMg0uY29vcC'
    '5SYWNlRG1nSABSB3JhY2VEbWcSKgoIcmFjZV9oaXQYJSABKAsyDS5jb29wLlJhY2VIaXRIAFIH'
    'cmFjZUhpdEIGCgRib2R5');

@$core.Deprecated('Use helloDescriptor instead')
const Hello$json = {
  '1': 'Hello',
  '2': [
    {'1': 'protocol', '3': 1, '4': 1, '5': 13, '10': 'protocol'},
    {'1': 'id', '3': 2, '4': 1, '5': 12, '10': 'id'},
    {'1': 'key', '3': 3, '4': 1, '5': 12, '10': 'key'},
    {'1': 'name', '3': 4, '4': 1, '5': 11, '6': '.coop.Name', '10': 'name'},
    {'1': 'look', '3': 5, '4': 1, '5': 11, '6': '.coop.Look', '10': 'look'},
  ],
};

/// Descriptor for `Hello`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List helloDescriptor = $convert.base64Decode(
    'CgVIZWxsbxIaCghwcm90b2NvbBgBIAEoDVIIcHJvdG9jb2wSDgoCaWQYAiABKAxSAmlkEhAKA2'
    'tleRgDIAEoDFIDa2V5Eh4KBG5hbWUYBCABKAsyCi5jb29wLk5hbWVSBG5hbWUSHgoEbG9vaxgF'
    'IAEoCzIKLmNvb3AuTG9va1IEbG9vaw==');

@$core.Deprecated('Use joinDescriptor instead')
const Join$json = {
  '1': 'Join',
  '2': [
    {'1': 'city', '3': 1, '4': 1, '5': 13, '10': 'city'},
    {'1': 'party', '3': 2, '4': 1, '5': 12, '10': 'party'},
  ],
};

/// Descriptor for `Join`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List joinDescriptor = $convert.base64Decode(
    'CgRKb2luEhIKBGNpdHkYASABKA1SBGNpdHkSFAoFcGFydHkYAiABKAxSBXBhcnR5');

@$core.Deprecated('Use poseDescriptor instead')
const Pose$json = {
  '1': 'Pose',
  '2': [
    {'1': 'seq', '3': 1, '4': 1, '5': 13, '10': 'seq'},
    {'1': 't_ms', '3': 2, '4': 1, '5': 13, '10': 'tMs'},
    {'1': 'x_dm', '3': 3, '4': 1, '5': 17, '10': 'xDm'},
    {'1': 'y_dm', '3': 4, '4': 1, '5': 17, '10': 'yDm'},
    {'1': 'heading', '3': 5, '4': 1, '5': 13, '10': 'heading'},
    {'1': 'speed_cms', '3': 6, '4': 1, '5': 17, '10': 'speedCms'},
    {'1': 'layer', '3': 7, '4': 1, '5': 17, '10': 'layer'},
    {'1': 'flags', '3': 8, '4': 1, '5': 13, '10': 'flags'},
    {
      '1': 'status',
      '3': 9,
      '4': 1,
      '5': 14,
      '6': '.coop.Status',
      '10': 'status'
    },
    {'1': 'minigame', '3': 10, '4': 1, '5': 13, '10': 'minigame'},
  ],
};

/// Descriptor for `Pose`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List poseDescriptor = $convert.base64Decode(
    'CgRQb3NlEhAKA3NlcRgBIAEoDVIDc2VxEhEKBHRfbXMYAiABKA1SA3RNcxIRCgR4X2RtGAMgAS'
    'gRUgN4RG0SEQoEeV9kbRgEIAEoEVIDeURtEhgKB2hlYWRpbmcYBSABKA1SB2hlYWRpbmcSGwoJ'
    'c3BlZWRfY21zGAYgASgRUghzcGVlZENtcxIUCgVsYXllchgHIAEoEVIFbGF5ZXISFAoFZmxhZ3'
    'MYCCABKA1SBWZsYWdzEiQKBnN0YXR1cxgJIAEoDjIMLmNvb3AuU3RhdHVzUgZzdGF0dXMSGgoI'
    'bWluaWdhbWUYCiABKA1SCG1pbmlnYW1l');

@$core.Deprecated('Use lookDescriptor instead')
const Look$json = {
  '1': 'Look',
  '2': [
    {'1': 'car', '3': 1, '4': 1, '5': 13, '10': 'car'},
    {'1': 'paint', '3': 2, '4': 1, '5': 13, '10': 'paint'},
    {'1': 'wheels', '3': 3, '4': 1, '5': 13, '10': 'wheels'},
    {'1': 'decal', '3': 4, '4': 1, '5': 13, '10': 'decal'},
  ],
};

/// Descriptor for `Look`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List lookDescriptor = $convert.base64Decode(
    'CgRMb29rEhAKA2NhchgBIAEoDVIDY2FyEhQKBXBhaW50GAIgASgNUgVwYWludBIWCgZ3aGVlbH'
    'MYAyABKA1SBndoZWVscxIUCgVkZWNhbBgEIAEoDVIFZGVjYWw=');

@$core.Deprecated('Use signalDescriptor instead')
const Signal$json = {
  '1': 'Signal',
  '2': [
    {
      '1': 'kind',
      '3': 1,
      '4': 1,
      '5': 14,
      '6': '.coop.SignalKind',
      '10': 'kind'
    },
    {'1': 'to', '3': 2, '4': 1, '5': 13, '10': 'to'},
    {'1': 'thing', '3': 3, '4': 1, '5': 11, '6': '.coop.Thing', '10': 'thing'},
    {
      '1': 'mode',
      '3': 4,
      '4': 1,
      '5': 14,
      '6': '.coop.MatchMode',
      '10': 'mode'
    },
  ],
};

/// Descriptor for `Signal`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List signalDescriptor = $convert.base64Decode(
    'CgZTaWduYWwSJAoEa2luZBgBIAEoDjIQLmNvb3AuU2lnbmFsS2luZFIEa2luZBIOCgJ0bxgCIA'
    'EoDVICdG8SIQoFdGhpbmcYAyABKAsyCy5jb29wLlRoaW5nUgV0aGluZxIjCgRtb2RlGAQgASgO'
    'Mg8uY29vcC5NYXRjaE1vZGVSBG1vZGU=');

@$core.Deprecated('Use thingDescriptor instead')
const Thing$json = {
  '1': 'Thing',
  '2': [
    {
      '1': 'kind',
      '3': 1,
      '4': 1,
      '5': 14,
      '6': '.coop.ThingKind',
      '10': 'kind'
    },
    {'1': 'index', '3': 2, '4': 1, '5': 13, '10': 'index'},
  ],
};

/// Descriptor for `Thing`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List thingDescriptor = $convert.base64Decode(
    'CgVUaGluZxIjCgRraW5kGAEgASgOMg8uY29vcC5UaGluZ0tpbmRSBGtpbmQSFAoFaW5kZXgYAi'
    'ABKA1SBWluZGV4');

@$core.Deprecated('Use pingDescriptor instead')
const Ping$json = {
  '1': 'Ping',
  '2': [
    {'1': 't_ms', '3': 1, '4': 1, '5': 13, '10': 'tMs'},
  ],
};

/// Descriptor for `Ping`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List pingDescriptor =
    $convert.base64Decode('CgRQaW5nEhEKBHRfbXMYASABKA1SA3RNcw==');

@$core.Deprecated('Use blockDescriptor instead')
const Block$json = {
  '1': 'Block',
  '2': [
    {'1': 'id', '3': 1, '4': 1, '5': 12, '10': 'id'},
    {'1': 'on', '3': 2, '4': 1, '5': 8, '10': 'on'},
  ],
};

/// Descriptor for `Block`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List blockDescriptor = $convert
    .base64Decode('CgVCbG9jaxIOCgJpZBgBIAEoDFICaWQSDgoCb24YAiABKAhSAm9u');

@$core.Deprecated('Use partyNewDescriptor instead')
const PartyNew$json = {
  '1': 'PartyNew',
};

/// Descriptor for `PartyNew`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List partyNewDescriptor =
    $convert.base64Decode('CghQYXJ0eU5ldw==');

@$core.Deprecated('Use renameDescriptor instead')
const Rename$json = {
  '1': 'Rename',
  '2': [
    {'1': 'name', '3': 1, '4': 1, '5': 11, '6': '.coop.Name', '10': 'name'},
  ],
};

/// Descriptor for `Rename`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List renameDescriptor = $convert
    .base64Decode('CgZSZW5hbWUSHgoEbmFtZRgBIAEoCzIKLmNvb3AuTmFtZVIEbmFtZQ==');

@$core.Deprecated('Use nameDescriptor instead')
const Name$json = {
  '1': 'Name',
  '2': [
    {'1': 'adj', '3': 1, '4': 1, '5': 13, '10': 'adj'},
    {'1': 'noun', '3': 2, '4': 1, '5': 13, '10': 'noun'},
    {'1': 'num', '3': 3, '4': 1, '5': 13, '10': 'num'},
  ],
};

/// Descriptor for `Name`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List nameDescriptor = $convert.base64Decode(
    'CgROYW1lEhAKA2FkahgBIAEoDVIDYWRqEhIKBG5vdW4YAiABKA1SBG5vdW4SEAoDbnVtGAMgAS'
    'gNUgNudW0=');

@$core.Deprecated('Use contactDescriptor instead')
const Contact$json = {
  '1': 'Contact',
  '2': [
    {'1': 'id', '3': 1, '4': 1, '5': 12, '10': 'id'},
    {'1': 'on', '3': 2, '4': 1, '5': 8, '10': 'on'},
  ],
};

/// Descriptor for `Contact`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List contactDescriptor = $convert
    .base64Decode('CgdDb250YWN0Eg4KAmlkGAEgASgMUgJpZBIOCgJvbhgCIAEoCFICb24=');

@$core.Deprecated('Use contactsGetDescriptor instead')
const ContactsGet$json = {
  '1': 'ContactsGet',
};

/// Descriptor for `ContactsGet`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List contactsGetDescriptor =
    $convert.base64Decode('CgtDb250YWN0c0dldA==');

@$core.Deprecated('Use partyLeaveDescriptor instead')
const PartyLeave$json = {
  '1': 'PartyLeave',
};

/// Descriptor for `PartyLeave`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List partyLeaveDescriptor =
    $convert.base64Decode('CgpQYXJ0eUxlYXZl');

@$core.Deprecated('Use whereDescriptor instead')
const Where$json = {
  '1': 'Where',
  '2': [
    {'1': 'district', '3': 1, '4': 1, '5': 13, '10': 'district'},
  ],
};

/// Descriptor for `Where`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List whereDescriptor =
    $convert.base64Decode('CgVXaGVyZRIaCghkaXN0cmljdBgBIAEoDVIIZGlzdHJpY3Q=');

@$core.Deprecated('Use resultDescriptor instead')
const Result$json = {
  '1': 'Result',
  '2': [
    {'1': 'spot', '3': 1, '4': 1, '5': 13, '10': 'spot'},
    {'1': 'stars', '3': 2, '4': 1, '5': 13, '10': 'stars'},
    {'1': 'score', '3': 3, '4': 1, '5': 17, '10': 'score'},
    {'1': 'ms', '3': 4, '4': 1, '5': 13, '10': 'ms'},
    {'1': 'seed', '3': 5, '4': 1, '5': 13, '10': 'seed'},
  ],
};

/// Descriptor for `Result`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List resultDescriptor = $convert.base64Decode(
    'CgZSZXN1bHQSEgoEc3BvdBgBIAEoDVIEc3BvdBIUCgVzdGFycxgCIAEoDVIFc3RhcnMSFAoFc2'
    'NvcmUYAyABKBFSBXNjb3JlEg4KAm1zGAQgASgNUgJtcxISCgRzZWVkGAUgASgNUgRzZWVk');

@$core.Deprecated('Use boardGetDescriptor instead')
const BoardGet$json = {
  '1': 'BoardGet',
};

/// Descriptor for `BoardGet`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List boardGetDescriptor =
    $convert.base64Decode('CghCb2FyZEdldA==');

@$core.Deprecated('Use notePutDescriptor instead')
const NotePut$json = {
  '1': 'NotePut',
  '2': [
    {'1': 'kind', '3': 1, '4': 1, '5': 14, '6': '.coop.NoteKind', '10': 'kind'},
    {'1': 'thing', '3': 2, '4': 1, '5': 11, '6': '.coop.Thing', '10': 'thing'},
    {'1': 'x_dm', '3': 3, '4': 1, '5': 17, '10': 'xDm'},
    {'1': 'y_dm', '3': 4, '4': 1, '5': 17, '10': 'yDm'},
  ],
};

/// Descriptor for `NotePut`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List notePutDescriptor = $convert.base64Decode(
    'CgdOb3RlUHV0EiIKBGtpbmQYASABKA4yDi5jb29wLk5vdGVLaW5kUgRraW5kEiEKBXRoaW5nGA'
    'IgASgLMgsuY29vcC5UaGluZ1IFdGhpbmcSEQoEeF9kbRgDIAEoEVIDeERtEhEKBHlfZG0YBCAB'
    'KBFSA3lEbQ==');

@$core.Deprecated('Use notesGetDescriptor instead')
const NotesGet$json = {
  '1': 'NotesGet',
};

/// Descriptor for `NotesGet`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List notesGetDescriptor =
    $convert.base64Decode('CghOb3Rlc0dldA==');

@$core.Deprecated('Use noteThankDescriptor instead')
const NoteThank$json = {
  '1': 'NoteThank',
  '2': [
    {'1': 'note', '3': 1, '4': 1, '5': 13, '10': 'note'},
  ],
};

/// Descriptor for `NoteThank`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List noteThankDescriptor =
    $convert.base64Decode('CglOb3RlVGhhbmsSEgoEbm90ZRgBIAEoDVIEbm90ZQ==');

@$core.Deprecated('Use noteDelDescriptor instead')
const NoteDel$json = {
  '1': 'NoteDel',
  '2': [
    {'1': 'note', '3': 1, '4': 1, '5': 13, '10': 'note'},
  ],
};

/// Descriptor for `NoteDel`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List noteDelDescriptor =
    $convert.base64Decode('CgdOb3RlRGVsEhIKBG5vdGUYASABKA1SBG5vdGU=');

@$core.Deprecated('Use tracePartDescriptor instead')
const TracePart$json = {
  '1': 'TracePart',
  '2': [
    {'1': 'gap_ds', '3': 1, '4': 1, '5': 13, '10': 'gapDs'},
    {'1': 'x_dm', '3': 2, '4': 1, '5': 17, '10': 'xDm'},
    {'1': 'y_dm', '3': 3, '4': 1, '5': 17, '10': 'yDm'},
    {'1': 'heading', '3': 4, '4': 1, '5': 13, '10': 'heading'},
    {'1': 'layer', '3': 5, '4': 1, '5': 17, '10': 'layer'},
    {'1': 'd', '3': 6, '4': 3, '5': 17, '10': 'd'},
  ],
};

/// Descriptor for `TracePart`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List tracePartDescriptor = $convert.base64Decode(
    'CglUcmFjZVBhcnQSFQoGZ2FwX2RzGAEgASgNUgVnYXBEcxIRCgR4X2RtGAIgASgRUgN4RG0SEQ'
    'oEeV9kbRgDIAEoEVIDeURtEhgKB2hlYWRpbmcYBCABKA1SB2hlYWRpbmcSFAoFbGF5ZXIYBSAB'
    'KBFSBWxheWVyEgwKAWQYBiADKBFSAWQ=');

@$core.Deprecated('Use tracesGetDescriptor instead')
const TracesGet$json = {
  '1': 'TracesGet',
};

/// Descriptor for `TracesGet`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List tracesGetDescriptor =
    $convert.base64Decode('CglUcmFjZXNHZXQ=');

@$core.Deprecated('Use traceClearDescriptor instead')
const TraceClear$json = {
  '1': 'TraceClear',
};

/// Descriptor for `TraceClear`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List traceClearDescriptor =
    $convert.base64Decode('CgpUcmFjZUNsZWFy');

@$core.Deprecated('Use matchNewDescriptor instead')
const MatchNew$json = {
  '1': 'MatchNew',
  '2': [
    {'1': 'to', '3': 1, '4': 1, '5': 13, '10': 'to'},
    {
      '1': 'mode',
      '3': 2,
      '4': 1,
      '5': 14,
      '6': '.coop.MatchMode',
      '10': 'mode'
    },
    {'1': 'spot', '3': 3, '4': 1, '5': 13, '10': 'spot'},
    {'1': 'level', '3': 4, '4': 1, '5': 13, '10': 'level'},
  ],
};

/// Descriptor for `MatchNew`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List matchNewDescriptor = $convert.base64Decode(
    'CghNYXRjaE5ldxIOCgJ0bxgBIAEoDVICdG8SIwoEbW9kZRgCIAEoDjIPLmNvb3AuTWF0Y2hNb2'
    'RlUgRtb2RlEhIKBHNwb3QYAyABKA1SBHNwb3QSFAoFbGV2ZWwYBCABKA1SBWxldmVs');

@$core.Deprecated('Use matchReadyDescriptor instead')
const MatchReady$json = {
  '1': 'MatchReady',
  '2': [
    {'1': 'match', '3': 1, '4': 1, '5': 13, '10': 'match'},
    {'1': 'fp', '3': 2, '4': 1, '5': 13, '10': 'fp'},
  ],
};

/// Descriptor for `MatchReady`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List matchReadyDescriptor = $convert.base64Decode(
    'CgpNYXRjaFJlYWR5EhQKBW1hdGNoGAEgASgNUgVtYXRjaBIOCgJmcBgCIAEoDVICZnA=');

@$core.Deprecated('Use matchProgressDescriptor instead')
const MatchProgress$json = {
  '1': 'MatchProgress',
  '2': [
    {'1': 'match', '3': 1, '4': 1, '5': 13, '10': 'match'},
    {'1': 'step', '3': 2, '4': 1, '5': 13, '10': 'step'},
    {'1': 'score', '3': 3, '4': 1, '5': 17, '10': 'score'},
  ],
};

/// Descriptor for `MatchProgress`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List matchProgressDescriptor = $convert.base64Decode(
    'Cg1NYXRjaFByb2dyZXNzEhQKBW1hdGNoGAEgASgNUgVtYXRjaBISCgRzdGVwGAIgASgNUgRzdG'
    'VwEhQKBXNjb3JlGAMgASgRUgVzY29yZQ==');

@$core.Deprecated('Use matchDoneDescriptor instead')
const MatchDone$json = {
  '1': 'MatchDone',
  '2': [
    {'1': 'match', '3': 1, '4': 1, '5': 13, '10': 'match'},
    {'1': 'stars', '3': 2, '4': 1, '5': 13, '10': 'stars'},
    {'1': 'score', '3': 3, '4': 1, '5': 17, '10': 'score'},
    {'1': 'ms', '3': 4, '4': 1, '5': 13, '10': 'ms'},
    {'1': 'aborted', '3': 5, '4': 1, '5': 8, '10': 'aborted'},
  ],
};

/// Descriptor for `MatchDone`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List matchDoneDescriptor = $convert.base64Decode(
    'CglNYXRjaERvbmUSFAoFbWF0Y2gYASABKA1SBW1hdGNoEhQKBXN0YXJzGAIgASgNUgVzdGFycx'
    'IUCgVzY29yZRgDIAEoEVIFc2NvcmUSDgoCbXMYBCABKA1SAm1zEhgKB2Fib3J0ZWQYBSABKAhS'
    'B2Fib3J0ZWQ=');

@$core.Deprecated('Use matchLeaveDescriptor instead')
const MatchLeave$json = {
  '1': 'MatchLeave',
  '2': [
    {'1': 'match', '3': 1, '4': 1, '5': 13, '10': 'match'},
  ],
};

/// Descriptor for `MatchLeave`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List matchLeaveDescriptor =
    $convert.base64Decode('CgpNYXRjaExlYXZlEhQKBW1hdGNoGAEgASgNUgVtYXRjaA==');

@$core.Deprecated('Use moveDescriptor instead')
const Move$json = {
  '1': 'Move',
  '2': [
    {'1': 'match', '3': 1, '4': 1, '5': 13, '10': 'match'},
    {'1': 'ply', '3': 2, '4': 1, '5': 13, '10': 'ply'},
    {'1': 'a', '3': 3, '4': 3, '5': 17, '10': 'a'},
    {'1': 'fp', '3': 4, '4': 1, '5': 13, '10': 'fp'},
    {'1': 'next', '3': 5, '4': 1, '5': 13, '10': 'next'},
  ],
};

/// Descriptor for `Move`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List moveDescriptor = $convert.base64Decode(
    'CgRNb3ZlEhQKBW1hdGNoGAEgASgNUgVtYXRjaBIQCgNwbHkYAiABKA1SA3BseRIMCgFhGAMgAy'
    'gRUgFhEg4KAmZwGAQgASgNUgJmcBISCgRuZXh0GAUgASgNUgRuZXh0');

@$core.Deprecated('Use moveAckDescriptor instead')
const MoveAck$json = {
  '1': 'MoveAck',
  '2': [
    {'1': 'match', '3': 1, '4': 1, '5': 13, '10': 'match'},
    {'1': 'ply', '3': 2, '4': 1, '5': 13, '10': 'ply'},
    {'1': 'fp', '3': 3, '4': 1, '5': 13, '10': 'fp'},
    {'1': 'next', '3': 4, '4': 1, '5': 13, '10': 'next'},
  ],
};

/// Descriptor for `MoveAck`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List moveAckDescriptor = $convert.base64Decode(
    'CgdNb3ZlQWNrEhQKBW1hdGNoGAEgASgNUgVtYXRjaBIQCgNwbHkYAiABKA1SA3BseRIOCgJmcB'
    'gDIAEoDVICZnASEgoEbmV4dBgEIAEoDVIEbmV4dA==');

@$core.Deprecated('Use serverMsgDescriptor instead')
const ServerMsg$json = {
  '1': 'ServerMsg',
  '2': [
    {
      '1': 'welcome',
      '3': 1,
      '4': 1,
      '5': 11,
      '6': '.coop.Welcome',
      '9': 0,
      '10': 'welcome'
    },
    {
      '1': 'room',
      '3': 2,
      '4': 1,
      '5': 11,
      '6': '.coop.Room',
      '9': 0,
      '10': 'room'
    },
    {
      '1': 'peer_join',
      '3': 3,
      '4': 1,
      '5': 11,
      '6': '.coop.PeerJoin',
      '9': 0,
      '10': 'peerJoin'
    },
    {
      '1': 'peer_leave',
      '3': 4,
      '4': 1,
      '5': 11,
      '6': '.coop.PeerLeave',
      '9': 0,
      '10': 'peerLeave'
    },
    {
      '1': 'poses',
      '3': 5,
      '4': 1,
      '5': 11,
      '6': '.coop.Poses',
      '9': 0,
      '10': 'poses'
    },
    {
      '1': 'dots',
      '3': 6,
      '4': 1,
      '5': 11,
      '6': '.coop.Dots',
      '9': 0,
      '10': 'dots'
    },
    {
      '1': 'signal',
      '3': 7,
      '4': 1,
      '5': 11,
      '6': '.coop.SignalIn',
      '9': 0,
      '10': 'signal'
    },
    {
      '1': 'pong',
      '3': 8,
      '4': 1,
      '5': 11,
      '6': '.coop.Pong',
      '9': 0,
      '10': 'pong'
    },
    {
      '1': 'refused',
      '3': 9,
      '4': 1,
      '5': 11,
      '6': '.coop.Refused',
      '9': 0,
      '10': 'refused'
    },
    {
      '1': 'party_code',
      '3': 10,
      '4': 1,
      '5': 11,
      '6': '.coop.PartyCode',
      '9': 0,
      '10': 'partyCode'
    },
    {
      '1': 'name_set',
      '3': 11,
      '4': 1,
      '5': 11,
      '6': '.coop.NameSet',
      '9': 0,
      '10': 'nameSet'
    },
    {
      '1': 'contact_offer',
      '3': 12,
      '4': 1,
      '5': 11,
      '6': '.coop.ContactOffer',
      '9': 0,
      '10': 'contactOffer'
    },
    {
      '1': 'contacts',
      '3': 13,
      '4': 1,
      '5': 11,
      '6': '.coop.Contacts',
      '9': 0,
      '10': 'contacts'
    },
    {
      '1': 'board',
      '3': 14,
      '4': 1,
      '5': 11,
      '6': '.coop.Board',
      '9': 0,
      '10': 'board'
    },
    {
      '1': 'notes',
      '3': 15,
      '4': 1,
      '5': 11,
      '6': '.coop.Notes',
      '9': 0,
      '10': 'notes'
    },
    {
      '1': 'thanks',
      '3': 16,
      '4': 1,
      '5': 11,
      '6': '.coop.Thanks',
      '9': 0,
      '10': 'thanks'
    },
    {
      '1': 'traces',
      '3': 17,
      '4': 1,
      '5': 11,
      '6': '.coop.Traces',
      '9': 0,
      '10': 'traces'
    },
    {
      '1': 'match',
      '3': 18,
      '4': 1,
      '5': 11,
      '6': '.coop.Match',
      '9': 0,
      '10': 'match'
    },
    {
      '1': 'match_peer',
      '3': 19,
      '4': 1,
      '5': 11,
      '6': '.coop.MatchPeer',
      '9': 0,
      '10': 'matchPeer'
    },
    {
      '1': 'match_go',
      '3': 20,
      '4': 1,
      '5': 11,
      '6': '.coop.MatchGo',
      '9': 0,
      '10': 'matchGo'
    },
    {
      '1': 'move_in',
      '3': 21,
      '4': 1,
      '5': 11,
      '6': '.coop.MoveIn',
      '9': 0,
      '10': 'moveIn'
    },
    {
      '1': 'match_end',
      '3': 22,
      '4': 1,
      '5': 11,
      '6': '.coop.MatchEnd',
      '9': 0,
      '10': 'matchEnd'
    },
    {
      '1': 'meet_shot_go',
      '3': 23,
      '4': 1,
      '5': 11,
      '6': '.coop.MeetShotGo',
      '9': 0,
      '10': 'meetShotGo'
    },
    {
      '1': 'party_week',
      '3': 24,
      '4': 1,
      '5': 11,
      '6': '.coop.PartyWeek',
      '9': 0,
      '10': 'partyWeek'
    },
    {
      '1': 'race_open',
      '3': 25,
      '4': 1,
      '5': 11,
      '6': '.coop.RaceOpen',
      '9': 0,
      '10': 'raceOpen'
    },
    {
      '1': 'race_refuse',
      '3': 26,
      '4': 1,
      '5': 11,
      '6': '.coop.RaceRefuse',
      '9': 0,
      '10': 'raceRefuse'
    },
    {
      '1': 'race_field',
      '3': 27,
      '4': 1,
      '5': 11,
      '6': '.coop.RaceField',
      '9': 0,
      '10': 'raceField'
    },
    {
      '1': 'race_state',
      '3': 28,
      '4': 1,
      '5': 11,
      '6': '.coop.RaceState',
      '9': 0,
      '10': 'raceState'
    },
    {
      '1': 'race_hit',
      '3': 29,
      '4': 1,
      '5': 11,
      '6': '.coop.RaceHit',
      '9': 0,
      '10': 'raceHit'
    },
    {
      '1': 'race_end',
      '3': 30,
      '4': 1,
      '5': 11,
      '6': '.coop.RaceEnd',
      '9': 0,
      '10': 'raceEnd'
    },
  ],
  '8': [
    {'1': 'body'},
  ],
};

/// Descriptor for `ServerMsg`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List serverMsgDescriptor = $convert.base64Decode(
    'CglTZXJ2ZXJNc2cSKQoHd2VsY29tZRgBIAEoCzINLmNvb3AuV2VsY29tZUgAUgd3ZWxjb21lEi'
    'AKBHJvb20YAiABKAsyCi5jb29wLlJvb21IAFIEcm9vbRItCglwZWVyX2pvaW4YAyABKAsyDi5j'
    'b29wLlBlZXJKb2luSABSCHBlZXJKb2luEjAKCnBlZXJfbGVhdmUYBCABKAsyDy5jb29wLlBlZX'
    'JMZWF2ZUgAUglwZWVyTGVhdmUSIwoFcG9zZXMYBSABKAsyCy5jb29wLlBvc2VzSABSBXBvc2Vz'
    'EiAKBGRvdHMYBiABKAsyCi5jb29wLkRvdHNIAFIEZG90cxIoCgZzaWduYWwYByABKAsyDi5jb2'
    '9wLlNpZ25hbEluSABSBnNpZ25hbBIgCgRwb25nGAggASgLMgouY29vcC5Qb25nSABSBHBvbmcS'
    'KQoHcmVmdXNlZBgJIAEoCzINLmNvb3AuUmVmdXNlZEgAUgdyZWZ1c2VkEjAKCnBhcnR5X2NvZG'
    'UYCiABKAsyDy5jb29wLlBhcnR5Q29kZUgAUglwYXJ0eUNvZGUSKgoIbmFtZV9zZXQYCyABKAsy'
    'DS5jb29wLk5hbWVTZXRIAFIHbmFtZVNldBI5Cg1jb250YWN0X29mZmVyGAwgASgLMhIuY29vcC'
    '5Db250YWN0T2ZmZXJIAFIMY29udGFjdE9mZmVyEiwKCGNvbnRhY3RzGA0gASgLMg4uY29vcC5D'
    'b250YWN0c0gAUghjb250YWN0cxIjCgVib2FyZBgOIAEoCzILLmNvb3AuQm9hcmRIAFIFYm9hcm'
    'QSIwoFbm90ZXMYDyABKAsyCy5jb29wLk5vdGVzSABSBW5vdGVzEiYKBnRoYW5rcxgQIAEoCzIM'
    'LmNvb3AuVGhhbmtzSABSBnRoYW5rcxImCgZ0cmFjZXMYESABKAsyDC5jb29wLlRyYWNlc0gAUg'
    'Z0cmFjZXMSIwoFbWF0Y2gYEiABKAsyCy5jb29wLk1hdGNoSABSBW1hdGNoEjAKCm1hdGNoX3Bl'
    'ZXIYEyABKAsyDy5jb29wLk1hdGNoUGVlckgAUgltYXRjaFBlZXISKgoIbWF0Y2hfZ28YFCABKA'
    'syDS5jb29wLk1hdGNoR29IAFIHbWF0Y2hHbxInCgdtb3ZlX2luGBUgASgLMgwuY29vcC5Nb3Zl'
    'SW5IAFIGbW92ZUluEi0KCW1hdGNoX2VuZBgWIAEoCzIOLmNvb3AuTWF0Y2hFbmRIAFIIbWF0Y2'
    'hFbmQSNAoMbWVldF9zaG90X2dvGBcgASgLMhAuY29vcC5NZWV0U2hvdEdvSABSCm1lZXRTaG90'
    'R28SMAoKcGFydHlfd2VlaxgYIAEoCzIPLmNvb3AuUGFydHlXZWVrSABSCXBhcnR5V2VlaxItCg'
    'lyYWNlX29wZW4YGSABKAsyDi5jb29wLlJhY2VPcGVuSABSCHJhY2VPcGVuEjMKC3JhY2VfcmVm'
    'dXNlGBogASgLMhAuY29vcC5SYWNlUmVmdXNlSABSCnJhY2VSZWZ1c2USMAoKcmFjZV9maWVsZB'
    'gbIAEoCzIPLmNvb3AuUmFjZUZpZWxkSABSCXJhY2VGaWVsZBIwCgpyYWNlX3N0YXRlGBwgASgL'
    'Mg8uY29vcC5SYWNlU3RhdGVIAFIJcmFjZVN0YXRlEioKCHJhY2VfaGl0GB0gASgLMg0uY29vcC'
    '5SYWNlSGl0SABSB3JhY2VIaXQSKgoIcmFjZV9lbmQYHiABKAsyDS5jb29wLlJhY2VFbmRIAFIH'
    'cmFjZUVuZEIGCgRib2R5');

@$core.Deprecated('Use welcomeDescriptor instead')
const Welcome$json = {
  '1': 'Welcome',
  '2': [
    {'1': 'protocol', '3': 1, '4': 1, '5': 13, '10': 'protocol'},
    {'1': 'server_ms', '3': 2, '4': 1, '5': 4, '10': 'serverMs'},
    {'1': 'name', '3': 3, '4': 1, '5': 11, '6': '.coop.Name', '10': 'name'},
  ],
};

/// Descriptor for `Welcome`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List welcomeDescriptor = $convert.base64Decode(
    'CgdXZWxjb21lEhoKCHByb3RvY29sGAEgASgNUghwcm90b2NvbBIbCglzZXJ2ZXJfbXMYAiABKA'
    'RSCHNlcnZlck1zEh4KBG5hbWUYAyABKAsyCi5jb29wLk5hbWVSBG5hbWU=');

@$core.Deprecated('Use roomDescriptor instead')
const Room$json = {
  '1': 'Room',
  '2': [
    {'1': 'city', '3': 1, '4': 1, '5': 13, '10': 'city'},
    {'1': 'instance', '3': 2, '4': 1, '5': 13, '10': 'instance'},
    {'1': 'slot', '3': 3, '4': 1, '5': 13, '10': 'slot'},
    {
      '1': 'peers',
      '3': 4,
      '4': 3,
      '5': 11,
      '6': '.coop.PeerJoin',
      '10': 'peers'
    },
    {'1': 'party', '3': 5, '4': 1, '5': 12, '10': 'party'},
  ],
};

/// Descriptor for `Room`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List roomDescriptor = $convert.base64Decode(
    'CgRSb29tEhIKBGNpdHkYASABKA1SBGNpdHkSGgoIaW5zdGFuY2UYAiABKA1SCGluc3RhbmNlEh'
    'IKBHNsb3QYAyABKA1SBHNsb3QSJAoFcGVlcnMYBCADKAsyDi5jb29wLlBlZXJKb2luUgVwZWVy'
    'cxIUCgVwYXJ0eRgFIAEoDFIFcGFydHk=');

@$core.Deprecated('Use peerJoinDescriptor instead')
const PeerJoin$json = {
  '1': 'PeerJoin',
  '2': [
    {'1': 'slot', '3': 1, '4': 1, '5': 13, '10': 'slot'},
    {'1': 'id', '3': 2, '4': 1, '5': 12, '10': 'id'},
    {'1': 'name', '3': 3, '4': 1, '5': 11, '6': '.coop.Name', '10': 'name'},
    {'1': 'look', '3': 4, '4': 1, '5': 11, '6': '.coop.Look', '10': 'look'},
    {'1': 'color', '3': 5, '4': 1, '5': 13, '10': 'color'},
    {'1': 'party', '3': 6, '4': 1, '5': 8, '10': 'party'},
  ],
};

/// Descriptor for `PeerJoin`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List peerJoinDescriptor = $convert.base64Decode(
    'CghQZWVySm9pbhISCgRzbG90GAEgASgNUgRzbG90Eg4KAmlkGAIgASgMUgJpZBIeCgRuYW1lGA'
    'MgASgLMgouY29vcC5OYW1lUgRuYW1lEh4KBGxvb2sYBCABKAsyCi5jb29wLkxvb2tSBGxvb2sS'
    'FAoFY29sb3IYBSABKA1SBWNvbG9yEhQKBXBhcnR5GAYgASgIUgVwYXJ0eQ==');

@$core.Deprecated('Use peerLeaveDescriptor instead')
const PeerLeave$json = {
  '1': 'PeerLeave',
  '2': [
    {'1': 'slot', '3': 1, '4': 1, '5': 13, '10': 'slot'},
  ],
};

/// Descriptor for `PeerLeave`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List peerLeaveDescriptor =
    $convert.base64Decode('CglQZWVyTGVhdmUSEgoEc2xvdBgBIAEoDVIEc2xvdA==');

@$core.Deprecated('Use posesDescriptor instead')
const Poses$json = {
  '1': 'Poses',
  '2': [
    {'1': 'server_ms', '3': 1, '4': 1, '5': 4, '10': 'serverMs'},
    {
      '1': 'poses',
      '3': 2,
      '4': 3,
      '5': 11,
      '6': '.coop.PeerPose',
      '10': 'poses'
    },
  ],
};

/// Descriptor for `Poses`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List posesDescriptor = $convert.base64Decode(
    'CgVQb3NlcxIbCglzZXJ2ZXJfbXMYASABKARSCHNlcnZlck1zEiQKBXBvc2VzGAIgAygLMg4uY2'
    '9vcC5QZWVyUG9zZVIFcG9zZXM=');

@$core.Deprecated('Use peerPoseDescriptor instead')
const PeerPose$json = {
  '1': 'PeerPose',
  '2': [
    {'1': 'slot', '3': 1, '4': 1, '5': 13, '10': 'slot'},
    {'1': 'pose', '3': 2, '4': 1, '5': 11, '6': '.coop.Pose', '10': 'pose'},
  ],
};

/// Descriptor for `PeerPose`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List peerPoseDescriptor = $convert.base64Decode(
    'CghQZWVyUG9zZRISCgRzbG90GAEgASgNUgRzbG90Eh4KBHBvc2UYAiABKAsyCi5jb29wLlBvc2'
    'VSBHBvc2U=');

@$core.Deprecated('Use dotsDescriptor instead')
const Dots$json = {
  '1': 'Dots',
  '2': [
    {'1': 'dots', '3': 1, '4': 3, '5': 11, '6': '.coop.Dot', '10': 'dots'},
  ],
};

/// Descriptor for `Dots`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List dotsDescriptor = $convert
    .base64Decode('CgREb3RzEh0KBGRvdHMYASADKAsyCS5jb29wLkRvdFIEZG90cw==');

@$core.Deprecated('Use dotDescriptor instead')
const Dot$json = {
  '1': 'Dot',
  '2': [
    {'1': 'slot', '3': 1, '4': 1, '5': 13, '10': 'slot'},
    {'1': 'x_dm', '3': 2, '4': 1, '5': 17, '10': 'xDm'},
    {'1': 'y_dm', '3': 3, '4': 1, '5': 17, '10': 'yDm'},
  ],
};

/// Descriptor for `Dot`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List dotDescriptor = $convert.base64Decode(
    'CgNEb3QSEgoEc2xvdBgBIAEoDVIEc2xvdBIRCgR4X2RtGAIgASgRUgN4RG0SEQoEeV9kbRgDIA'
    'EoEVIDeURt');

@$core.Deprecated('Use signalInDescriptor instead')
const SignalIn$json = {
  '1': 'SignalIn',
  '2': [
    {'1': 'from', '3': 1, '4': 1, '5': 13, '10': 'from'},
    {
      '1': 'signal',
      '3': 2,
      '4': 1,
      '5': 11,
      '6': '.coop.Signal',
      '10': 'signal'
    },
  ],
};

/// Descriptor for `SignalIn`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List signalInDescriptor = $convert.base64Decode(
    'CghTaWduYWxJbhISCgRmcm9tGAEgASgNUgRmcm9tEiQKBnNpZ25hbBgCIAEoCzIMLmNvb3AuU2'
    'lnbmFsUgZzaWduYWw=');

@$core.Deprecated('Use pongDescriptor instead')
const Pong$json = {
  '1': 'Pong',
  '2': [
    {'1': 't_ms', '3': 1, '4': 1, '5': 13, '10': 'tMs'},
    {'1': 'server_ms', '3': 2, '4': 1, '5': 4, '10': 'serverMs'},
  ],
};

/// Descriptor for `Pong`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List pongDescriptor = $convert.base64Decode(
    'CgRQb25nEhEKBHRfbXMYASABKA1SA3RNcxIbCglzZXJ2ZXJfbXMYAiABKARSCHNlcnZlck1z');

@$core.Deprecated('Use refusedDescriptor instead')
const Refused$json = {
  '1': 'Refused',
  '2': [
    {
      '1': 'reason',
      '3': 1,
      '4': 1,
      '5': 14,
      '6': '.coop.RefuseReason',
      '10': 'reason'
    },
  ],
};

/// Descriptor for `Refused`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List refusedDescriptor = $convert.base64Decode(
    'CgdSZWZ1c2VkEioKBnJlYXNvbhgBIAEoDjISLmNvb3AuUmVmdXNlUmVhc29uUgZyZWFzb24=');

@$core.Deprecated('Use partyCodeDescriptor instead')
const PartyCode$json = {
  '1': 'PartyCode',
  '2': [
    {'1': 'code', '3': 1, '4': 1, '5': 12, '10': 'code'},
  ],
};

/// Descriptor for `PartyCode`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List partyCodeDescriptor =
    $convert.base64Decode('CglQYXJ0eUNvZGUSEgoEY29kZRgBIAEoDFIEY29kZQ==');

@$core.Deprecated('Use nameSetDescriptor instead')
const NameSet$json = {
  '1': 'NameSet',
  '2': [
    {'1': 'name', '3': 1, '4': 1, '5': 11, '6': '.coop.Name', '10': 'name'},
  ],
};

/// Descriptor for `NameSet`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List nameSetDescriptor = $convert
    .base64Decode('CgdOYW1lU2V0Eh4KBG5hbWUYASABKAsyCi5jb29wLk5hbWVSBG5hbWU=');

@$core.Deprecated('Use contactOfferDescriptor instead')
const ContactOffer$json = {
  '1': 'ContactOffer',
  '2': [
    {'1': 'from', '3': 1, '4': 1, '5': 13, '10': 'from'},
    {'1': 'id', '3': 2, '4': 1, '5': 12, '10': 'id'},
  ],
};

/// Descriptor for `ContactOffer`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List contactOfferDescriptor = $convert.base64Decode(
    'CgxDb250YWN0T2ZmZXISEgoEZnJvbRgBIAEoDVIEZnJvbRIOCgJpZBgCIAEoDFICaWQ=');

@$core.Deprecated('Use contactsDescriptor instead')
const Contacts$json = {
  '1': 'Contacts',
  '2': [
    {
      '1': 'list',
      '3': 1,
      '4': 3,
      '5': 11,
      '6': '.coop.ContactInfo',
      '10': 'list'
    },
  ],
};

/// Descriptor for `Contacts`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List contactsDescriptor = $convert.base64Decode(
    'CghDb250YWN0cxIlCgRsaXN0GAEgAygLMhEuY29vcC5Db250YWN0SW5mb1IEbGlzdA==');

@$core.Deprecated('Use contactInfoDescriptor instead')
const ContactInfo$json = {
  '1': 'ContactInfo',
  '2': [
    {'1': 'id', '3': 1, '4': 1, '5': 12, '10': 'id'},
    {'1': 'name', '3': 2, '4': 1, '5': 11, '6': '.coop.Name', '10': 'name'},
    {'1': 'online', '3': 3, '4': 1, '5': 8, '10': 'online'},
    {'1': 'city', '3': 4, '4': 1, '5': 13, '10': 'city'},
    {'1': 'district', '3': 5, '4': 1, '5': 13, '10': 'district'},
    {'1': 'x_dm', '3': 6, '4': 1, '5': 17, '10': 'xDm'},
    {'1': 'y_dm', '3': 7, '4': 1, '5': 17, '10': 'yDm'},
    {'1': 'pending', '3': 8, '4': 1, '5': 8, '10': 'pending'},
  ],
};

/// Descriptor for `ContactInfo`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List contactInfoDescriptor = $convert.base64Decode(
    'CgtDb250YWN0SW5mbxIOCgJpZBgBIAEoDFICaWQSHgoEbmFtZRgCIAEoCzIKLmNvb3AuTmFtZV'
    'IEbmFtZRIWCgZvbmxpbmUYAyABKAhSBm9ubGluZRISCgRjaXR5GAQgASgNUgRjaXR5EhoKCGRp'
    'c3RyaWN0GAUgASgNUghkaXN0cmljdBIRCgR4X2RtGAYgASgRUgN4RG0SEQoEeV9kbRgHIAEoEV'
    'IDeURtEhgKB3BlbmRpbmcYCCABKAhSB3BlbmRpbmc=');

@$core.Deprecated('Use bestDescriptor instead')
const Best$json = {
  '1': 'Best',
  '2': [
    {'1': 'id', '3': 1, '4': 1, '5': 12, '10': 'id'},
    {'1': 'name', '3': 2, '4': 1, '5': 11, '6': '.coop.Name', '10': 'name'},
    {'1': 'stars', '3': 3, '4': 1, '5': 13, '10': 'stars'},
    {'1': 'score', '3': 4, '4': 1, '5': 17, '10': 'score'},
    {'1': 'ms', '3': 5, '4': 1, '5': 13, '10': 'ms'},
  ],
};

/// Descriptor for `Best`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List bestDescriptor = $convert.base64Decode(
    'CgRCZXN0Eg4KAmlkGAEgASgMUgJpZBIeCgRuYW1lGAIgASgLMgouY29vcC5OYW1lUgRuYW1lEh'
    'QKBXN0YXJzGAMgASgNUgVzdGFycxIUCgVzY29yZRgEIAEoEVIFc2NvcmUSDgoCbXMYBSABKA1S'
    'Am1z');

@$core.Deprecated('Use spotRecordDescriptor instead')
const SpotRecord$json = {
  '1': 'SpotRecord',
  '2': [
    {'1': 'spot', '3': 1, '4': 1, '5': 13, '10': 'spot'},
    {'1': 'day', '3': 2, '4': 1, '5': 11, '6': '.coop.Best', '10': 'day'},
    {'1': 'all', '3': 3, '4': 1, '5': 11, '6': '.coop.Best', '10': 'all'},
  ],
};

/// Descriptor for `SpotRecord`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List spotRecordDescriptor = $convert.base64Decode(
    'CgpTcG90UmVjb3JkEhIKBHNwb3QYASABKA1SBHNwb3QSHAoDZGF5GAIgASgLMgouY29vcC5CZX'
    'N0UgNkYXkSHAoDYWxsGAMgASgLMgouY29vcC5CZXN0UgNhbGw=');

@$core.Deprecated('Use challengeDescriptor instead')
const Challenge$json = {
  '1': 'Challenge',
  '2': [
    {'1': 'spot', '3': 1, '4': 1, '5': 13, '10': 'spot'},
    {'1': 'best', '3': 2, '4': 1, '5': 11, '6': '.coop.Best', '10': 'best'},
    {'1': 'seed', '3': 3, '4': 1, '5': 13, '10': 'seed'},
    {'1': 'age_s', '3': 4, '4': 1, '5': 13, '10': 'ageS'},
  ],
};

/// Descriptor for `Challenge`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List challengeDescriptor = $convert.base64Decode(
    'CglDaGFsbGVuZ2USEgoEc3BvdBgBIAEoDVIEc3BvdBIeCgRiZXN0GAIgASgLMgouY29vcC5CZX'
    'N0UgRiZXN0EhIKBHNlZWQYAyABKA1SBHNlZWQSEwoFYWdlX3MYBCABKA1SBGFnZVM=');

@$core.Deprecated('Use boardDescriptor instead')
const Board$json = {
  '1': 'Board',
  '2': [
    {'1': 'city', '3': 1, '4': 1, '5': 13, '10': 'city'},
    {
      '1': 'records',
      '3': 2,
      '4': 3,
      '5': 11,
      '6': '.coop.SpotRecord',
      '10': 'records'
    },
    {
      '1': 'challenges',
      '3': 3,
      '4': 3,
      '5': 11,
      '6': '.coop.Challenge',
      '10': 'challenges'
    },
    {
      '1': 'races',
      '3': 4,
      '4': 3,
      '5': 11,
      '6': '.coop.RaceRecord',
      '10': 'races'
    },
  ],
};

/// Descriptor for `Board`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List boardDescriptor = $convert.base64Decode(
    'CgVCb2FyZBISCgRjaXR5GAEgASgNUgRjaXR5EioKB3JlY29yZHMYAiADKAsyEC5jb29wLlNwb3'
    'RSZWNvcmRSB3JlY29yZHMSLwoKY2hhbGxlbmdlcxgDIAMoCzIPLmNvb3AuQ2hhbGxlbmdlUgpj'
    'aGFsbGVuZ2VzEiYKBXJhY2VzGAQgAygLMhAuY29vcC5SYWNlUmVjb3JkUgVyYWNlcw==');

@$core.Deprecated('Use noteDescriptor instead')
const Note$json = {
  '1': 'Note',
  '2': [
    {'1': 'note', '3': 1, '4': 1, '5': 13, '10': 'note'},
    {'1': 'id', '3': 2, '4': 1, '5': 12, '10': 'id'},
    {'1': 'name', '3': 3, '4': 1, '5': 11, '6': '.coop.Name', '10': 'name'},
    {'1': 'kind', '3': 4, '4': 1, '5': 14, '6': '.coop.NoteKind', '10': 'kind'},
    {'1': 'thing', '3': 5, '4': 1, '5': 11, '6': '.coop.Thing', '10': 'thing'},
    {'1': 'x_dm', '3': 6, '4': 1, '5': 17, '10': 'xDm'},
    {'1': 'y_dm', '3': 7, '4': 1, '5': 17, '10': 'yDm'},
    {'1': 'age_s', '3': 8, '4': 1, '5': 13, '10': 'ageS'},
    {'1': 'thanks', '3': 9, '4': 1, '5': 13, '10': 'thanks'},
    {'1': 'thanked', '3': 10, '4': 1, '5': 8, '10': 'thanked'},
  ],
};

/// Descriptor for `Note`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List noteDescriptor = $convert.base64Decode(
    'CgROb3RlEhIKBG5vdGUYASABKA1SBG5vdGUSDgoCaWQYAiABKAxSAmlkEh4KBG5hbWUYAyABKA'
    'syCi5jb29wLk5hbWVSBG5hbWUSIgoEa2luZBgEIAEoDjIOLmNvb3AuTm90ZUtpbmRSBGtpbmQS'
    'IQoFdGhpbmcYBSABKAsyCy5jb29wLlRoaW5nUgV0aGluZxIRCgR4X2RtGAYgASgRUgN4RG0SEQ'
    'oEeV9kbRgHIAEoEVIDeURtEhMKBWFnZV9zGAggASgNUgRhZ2VTEhYKBnRoYW5rcxgJIAEoDVIG'
    'dGhhbmtzEhgKB3RoYW5rZWQYCiABKAhSB3RoYW5rZWQ=');

@$core.Deprecated('Use notesDescriptor instead')
const Notes$json = {
  '1': 'Notes',
  '2': [
    {'1': 'list', '3': 1, '4': 3, '5': 11, '6': '.coop.Note', '10': 'list'},
  ],
};

/// Descriptor for `Notes`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List notesDescriptor = $convert
    .base64Decode('CgVOb3RlcxIeCgRsaXN0GAEgAygLMgouY29vcC5Ob3RlUgRsaXN0');

@$core.Deprecated('Use thankDescriptor instead')
const Thank$json = {
  '1': 'Thank',
  '2': [
    {'1': 'note', '3': 1, '4': 1, '5': 13, '10': 'note'},
    {'1': 'id', '3': 2, '4': 1, '5': 12, '10': 'id'},
    {'1': 'name', '3': 3, '4': 1, '5': 11, '6': '.coop.Name', '10': 'name'},
    {'1': 'kind', '3': 4, '4': 1, '5': 14, '6': '.coop.NoteKind', '10': 'kind'},
    {'1': 'given', '3': 5, '4': 1, '5': 8, '10': 'given'},
  ],
};

/// Descriptor for `Thank`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List thankDescriptor = $convert.base64Decode(
    'CgVUaGFuaxISCgRub3RlGAEgASgNUgRub3RlEg4KAmlkGAIgASgMUgJpZBIeCgRuYW1lGAMgAS'
    'gLMgouY29vcC5OYW1lUgRuYW1lEiIKBGtpbmQYBCABKA4yDi5jb29wLk5vdGVLaW5kUgRraW5k'
    'EhQKBWdpdmVuGAUgASgIUgVnaXZlbg==');

@$core.Deprecated('Use thanksDescriptor instead')
const Thanks$json = {
  '1': 'Thanks',
  '2': [
    {'1': 'list', '3': 1, '4': 3, '5': 11, '6': '.coop.Thank', '10': 'list'},
  ],
};

/// Descriptor for `Thanks`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List thanksDescriptor = $convert
    .base64Decode('CgZUaGFua3MSHwoEbGlzdBgBIAMoCzILLmNvb3AuVGhhbmtSBGxpc3Q=');

@$core.Deprecated('Use traceDescriptor instead')
const Trace$json = {
  '1': 'Trace',
  '2': [
    {'1': 'id', '3': 1, '4': 1, '5': 12, '10': 'id'},
    {'1': 'name', '3': 2, '4': 1, '5': 11, '6': '.coop.Name', '10': 'name'},
    {'1': 'look', '3': 3, '4': 1, '5': 11, '6': '.coop.Look', '10': 'look'},
    {'1': 'age_s', '3': 4, '4': 1, '5': 13, '10': 'ageS'},
    {'1': 'x_dm', '3': 5, '4': 1, '5': 17, '10': 'xDm'},
    {'1': 'y_dm', '3': 6, '4': 1, '5': 17, '10': 'yDm'},
    {'1': 'heading', '3': 7, '4': 1, '5': 13, '10': 'heading'},
    {'1': 'layer', '3': 8, '4': 1, '5': 17, '10': 'layer'},
    {'1': 'd', '3': 9, '4': 3, '5': 17, '10': 'd'},
  ],
};

/// Descriptor for `Trace`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List traceDescriptor = $convert.base64Decode(
    'CgVUcmFjZRIOCgJpZBgBIAEoDFICaWQSHgoEbmFtZRgCIAEoCzIKLmNvb3AuTmFtZVIEbmFtZR'
    'IeCgRsb29rGAMgASgLMgouY29vcC5Mb29rUgRsb29rEhMKBWFnZV9zGAQgASgNUgRhZ2VTEhEK'
    'BHhfZG0YBSABKBFSA3hEbRIRCgR5X2RtGAYgASgRUgN5RG0SGAoHaGVhZGluZxgHIAEoDVIHaG'
    'VhZGluZxIUCgVsYXllchgIIAEoEVIFbGF5ZXISDAoBZBgJIAMoEVIBZA==');

@$core.Deprecated('Use tracesDescriptor instead')
const Traces$json = {
  '1': 'Traces',
  '2': [
    {'1': 'list', '3': 1, '4': 3, '5': 11, '6': '.coop.Trace', '10': 'list'},
  ],
};

/// Descriptor for `Traces`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List tracesDescriptor = $convert
    .base64Decode('CgZUcmFjZXMSHwoEbGlzdBgBIAMoCzILLmNvb3AuVHJhY2VSBGxpc3Q=');

@$core.Deprecated('Use matchDescriptor instead')
const Match$json = {
  '1': 'Match',
  '2': [
    {'1': 'match', '3': 1, '4': 1, '5': 13, '10': 'match'},
    {
      '1': 'mode',
      '3': 2,
      '4': 1,
      '5': 14,
      '6': '.coop.MatchMode',
      '10': 'mode'
    },
    {'1': 'spot', '3': 3, '4': 1, '5': 13, '10': 'spot'},
    {'1': 'game', '3': 4, '4': 1, '5': 13, '10': 'game'},
    {'1': 'seed', '3': 5, '4': 1, '5': 13, '10': 'seed'},
    {'1': 'level', '3': 6, '4': 1, '5': 13, '10': 'level'},
    {'1': 'seat', '3': 7, '4': 1, '5': 13, '10': 'seat'},
    {'1': 'peer', '3': 8, '4': 1, '5': 12, '10': 'peer'},
    {
      '1': 'peer_name',
      '3': 9,
      '4': 1,
      '5': 11,
      '6': '.coop.Name',
      '10': 'peerName'
    },
    {'1': 'start_ms', '3': 10, '4': 1, '5': 4, '10': 'startMs'},
    {'1': 'moves', '3': 11, '4': 3, '5': 17, '10': 'moves'},
    {'1': 'peer_ready', '3': 12, '4': 1, '5': 8, '10': 'peerReady'},
  ],
};

/// Descriptor for `Match`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List matchDescriptor = $convert.base64Decode(
    'CgVNYXRjaBIUCgVtYXRjaBgBIAEoDVIFbWF0Y2gSIwoEbW9kZRgCIAEoDjIPLmNvb3AuTWF0Y2'
    'hNb2RlUgRtb2RlEhIKBHNwb3QYAyABKA1SBHNwb3QSEgoEZ2FtZRgEIAEoDVIEZ2FtZRISCgRz'
    'ZWVkGAUgASgNUgRzZWVkEhQKBWxldmVsGAYgASgNUgVsZXZlbBISCgRzZWF0GAcgASgNUgRzZW'
    'F0EhIKBHBlZXIYCCABKAxSBHBlZXISJwoJcGVlcl9uYW1lGAkgASgLMgouY29vcC5OYW1lUghw'
    'ZWVyTmFtZRIZCghzdGFydF9tcxgKIAEoBFIHc3RhcnRNcxIUCgVtb3ZlcxgLIAMoEVIFbW92ZX'
    'MSHQoKcGVlcl9yZWFkeRgMIAEoCFIJcGVlclJlYWR5');

@$core.Deprecated('Use matchPeerDescriptor instead')
const MatchPeer$json = {
  '1': 'MatchPeer',
  '2': [
    {'1': 'match', '3': 1, '4': 1, '5': 13, '10': 'match'},
    {
      '1': 'state',
      '3': 2,
      '4': 1,
      '5': 14,
      '6': '.coop.PeerState',
      '10': 'state'
    },
    {'1': 'step', '3': 3, '4': 1, '5': 13, '10': 'step'},
    {'1': 'score', '3': 4, '4': 1, '5': 17, '10': 'score'},
    {'1': 'stars', '3': 5, '4': 1, '5': 13, '10': 'stars'},
    {'1': 'ms', '3': 6, '4': 1, '5': 13, '10': 'ms'},
    {'1': 'aborted', '3': 7, '4': 1, '5': 8, '10': 'aborted'},
  ],
};

/// Descriptor for `MatchPeer`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List matchPeerDescriptor = $convert.base64Decode(
    'CglNYXRjaFBlZXISFAoFbWF0Y2gYASABKA1SBW1hdGNoEiUKBXN0YXRlGAIgASgOMg8uY29vcC'
    '5QZWVyU3RhdGVSBXN0YXRlEhIKBHN0ZXAYAyABKA1SBHN0ZXASFAoFc2NvcmUYBCABKBFSBXNj'
    'b3JlEhQKBXN0YXJzGAUgASgNUgVzdGFycxIOCgJtcxgGIAEoDVICbXMSGAoHYWJvcnRlZBgHIA'
    'EoCFIHYWJvcnRlZA==');

@$core.Deprecated('Use matchGoDescriptor instead')
const MatchGo$json = {
  '1': 'MatchGo',
  '2': [
    {'1': 'match', '3': 1, '4': 1, '5': 13, '10': 'match'},
    {'1': 'start_ms', '3': 2, '4': 1, '5': 4, '10': 'startMs'},
  ],
};

/// Descriptor for `MatchGo`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List matchGoDescriptor = $convert.base64Decode(
    'CgdNYXRjaEdvEhQKBW1hdGNoGAEgASgNUgVtYXRjaBIZCghzdGFydF9tcxgCIAEoBFIHc3Rhcn'
    'RNcw==');

@$core.Deprecated('Use moveInDescriptor instead')
const MoveIn$json = {
  '1': 'MoveIn',
  '2': [
    {'1': 'match', '3': 1, '4': 1, '5': 13, '10': 'match'},
    {'1': 'ply', '3': 2, '4': 1, '5': 13, '10': 'ply'},
    {'1': 'a', '3': 3, '4': 3, '5': 17, '10': 'a'},
  ],
};

/// Descriptor for `MoveIn`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List moveInDescriptor = $convert.base64Decode(
    'CgZNb3ZlSW4SFAoFbWF0Y2gYASABKA1SBW1hdGNoEhAKA3BseRgCIAEoDVIDcGx5EgwKAWEYAy'
    'ADKBFSAWE=');

@$core.Deprecated('Use matchEndDescriptor instead')
const MatchEnd$json = {
  '1': 'MatchEnd',
  '2': [
    {'1': 'match', '3': 1, '4': 1, '5': 13, '10': 'match'},
    {
      '1': 'reason',
      '3': 2,
      '4': 1,
      '5': 14,
      '6': '.coop.EndReason',
      '10': 'reason'
    },
    {'1': 'loser', '3': 3, '4': 1, '5': 13, '10': 'loser'},
  ],
};

/// Descriptor for `MatchEnd`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List matchEndDescriptor = $convert.base64Decode(
    'CghNYXRjaEVuZBIUCgVtYXRjaBgBIAEoDVIFbWF0Y2gSJwoGcmVhc29uGAIgASgOMg8uY29vcC'
    '5FbmRSZWFzb25SBnJlYXNvbhIUCgVsb3NlchgDIAEoDVIFbG9zZXI=');

@$core.Deprecated('Use meetShotDescriptor instead')
const MeetShot$json = {
  '1': 'MeetShot',
  '2': [
    {'1': 'landmark', '3': 1, '4': 1, '5': 13, '10': 'landmark'},
  ],
};

/// Descriptor for `MeetShot`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List meetShotDescriptor = $convert
    .base64Decode('CghNZWV0U2hvdBIaCghsYW5kbWFyaxgBIAEoDVIIbGFuZG1hcms=');

@$core.Deprecated('Use meetShotGoDescriptor instead')
const MeetShotGo$json = {
  '1': 'MeetShotGo',
  '2': [
    {'1': 'from', '3': 1, '4': 1, '5': 13, '10': 'from'},
    {'1': 'landmark', '3': 2, '4': 1, '5': 13, '10': 'landmark'},
    {'1': 'at_ms', '3': 3, '4': 1, '5': 4, '10': 'atMs'},
  ],
};

/// Descriptor for `MeetShotGo`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List meetShotGoDescriptor = $convert.base64Decode(
    'CgpNZWV0U2hvdEdvEhIKBGZyb20YASABKA1SBGZyb20SGgoIbGFuZG1hcmsYAiABKA1SCGxhbm'
    'RtYXJrEhMKBWF0X21zGAMgASgEUgRhdE1z');

@$core.Deprecated('Use partyWeekDescriptor instead')
const PartyWeek$json = {
  '1': 'PartyWeek',
  '2': [
    {'1': 'week', '3': 1, '4': 1, '5': 13, '10': 'week'},
    {'1': 'dm', '3': 2, '4': 1, '5': 4, '10': 'dm'},
    {'1': 'goal_dm', '3': 3, '4': 1, '5': 4, '10': 'goalDm'},
  ],
};

/// Descriptor for `PartyWeek`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List partyWeekDescriptor = $convert.base64Decode(
    'CglQYXJ0eVdlZWsSEgoEd2VlaxgBIAEoDVIEd2VlaxIOCgJkbRgCIAEoBFICZG0SFwoHZ29hbF'
    '9kbRgDIAEoBFIGZ29hbERt');

@$core.Deprecated('Use raceNewDescriptor instead')
const RaceNew$json = {
  '1': 'RaceNew',
  '2': [
    {'1': 'track', '3': 1, '4': 1, '5': 13, '10': 'track'},
    {'1': 'laps', '3': 2, '4': 1, '5': 13, '10': 'laps'},
    {'1': 'collisions', '3': 3, '4': 1, '5': 8, '10': 'collisions'},
    {'1': 'fp', '3': 4, '4': 1, '5': 13, '10': 'fp'},
    {'1': 'tier', '3': 5, '4': 1, '5': 13, '10': 'tier'},
    {'1': 'ncp', '3': 6, '4': 1, '5': 13, '10': 'ncp'},
    {'1': 'len_dm', '3': 7, '4': 1, '5': 13, '10': 'lenDm'},
  ],
};

/// Descriptor for `RaceNew`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List raceNewDescriptor = $convert.base64Decode(
    'CgdSYWNlTmV3EhQKBXRyYWNrGAEgASgNUgV0cmFjaxISCgRsYXBzGAIgASgNUgRsYXBzEh4KCm'
    'NvbGxpc2lvbnMYAyABKAhSCmNvbGxpc2lvbnMSDgoCZnAYBCABKA1SAmZwEhIKBHRpZXIYBSAB'
    'KA1SBHRpZXISEAoDbmNwGAYgASgNUgNuY3ASFQoGbGVuX2RtGAcgASgNUgVsZW5EbQ==');

@$core.Deprecated('Use raceJoinDescriptor instead')
const RaceJoin$json = {
  '1': 'RaceJoin',
  '2': [
    {'1': 'race', '3': 1, '4': 1, '5': 13, '10': 'race'},
    {'1': 'fp', '3': 2, '4': 1, '5': 13, '10': 'fp'},
    {'1': 'tier', '3': 3, '4': 1, '5': 13, '10': 'tier'},
  ],
};

/// Descriptor for `RaceJoin`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List raceJoinDescriptor = $convert.base64Decode(
    'CghSYWNlSm9pbhISCgRyYWNlGAEgASgNUgRyYWNlEg4KAmZwGAIgASgNUgJmcBISCgR0aWVyGA'
    'MgASgNUgR0aWVy');

@$core.Deprecated('Use raceReadyDescriptor instead')
const RaceReady$json = {
  '1': 'RaceReady',
  '2': [
    {'1': 'race', '3': 1, '4': 1, '5': 13, '10': 'race'},
  ],
};

/// Descriptor for `RaceReady`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List raceReadyDescriptor =
    $convert.base64Decode('CglSYWNlUmVhZHkSEgoEcmFjZRgBIAEoDVIEcmFjZQ==');

@$core.Deprecated('Use raceCpDescriptor instead')
const RaceCp$json = {
  '1': 'RaceCp',
  '2': [
    {'1': 'race', '3': 1, '4': 1, '5': 13, '10': 'race'},
    {'1': 'lap', '3': 2, '4': 1, '5': 13, '10': 'lap'},
    {'1': 'cp', '3': 3, '4': 1, '5': 13, '10': 'cp'},
    {'1': 'ms', '3': 4, '4': 1, '5': 13, '10': 'ms'},
  ],
};

/// Descriptor for `RaceCp`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List raceCpDescriptor = $convert.base64Decode(
    'CgZSYWNlQ3ASEgoEcmFjZRgBIAEoDVIEcmFjZRIQCgNsYXAYAiABKA1SA2xhcBIOCgJjcBgDIA'
    'EoDVICY3ASDgoCbXMYBCABKA1SAm1z');

@$core.Deprecated('Use raceLeaveDescriptor instead')
const RaceLeave$json = {
  '1': 'RaceLeave',
  '2': [
    {'1': 'race', '3': 1, '4': 1, '5': 13, '10': 'race'},
  ],
};

/// Descriptor for `RaceLeave`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List raceLeaveDescriptor =
    $convert.base64Decode('CglSYWNlTGVhdmUSEgoEcmFjZRgBIAEoDVIEcmFjZQ==');

@$core.Deprecated('Use raceDmgDescriptor instead')
const RaceDmg$json = {
  '1': 'RaceDmg',
  '2': [
    {'1': 'race', '3': 1, '4': 1, '5': 13, '10': 'race'},
    {'1': 'hp', '3': 2, '4': 1, '5': 13, '10': 'hp'},
  ],
};

/// Descriptor for `RaceDmg`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List raceDmgDescriptor = $convert.base64Decode(
    'CgdSYWNlRG1nEhIKBHJhY2UYASABKA1SBHJhY2USDgoCaHAYAiABKA1SAmhw');

@$core.Deprecated('Use raceHitDescriptor instead')
const RaceHit$json = {
  '1': 'RaceHit',
  '2': [
    {'1': 'race', '3': 1, '4': 1, '5': 13, '10': 'race'},
    {'1': 'k', '3': 2, '4': 1, '5': 13, '10': 'k'},
    {'1': 'ms', '3': 3, '4': 1, '5': 13, '10': 'ms'},
    {'1': 'dv', '3': 4, '4': 1, '5': 13, '10': 'dv'},
    {'1': 'by', '3': 5, '4': 1, '5': 13, '10': 'by'},
  ],
};

/// Descriptor for `RaceHit`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List raceHitDescriptor = $convert.base64Decode(
    'CgdSYWNlSGl0EhIKBHJhY2UYASABKA1SBHJhY2USDAoBaxgCIAEoDVIBaxIOCgJtcxgDIAEoDV'
    'ICbXMSDgoCZHYYBCABKA1SAmR2Eg4KAmJ5GAUgASgNUgJieQ==');

@$core.Deprecated('Use raceOpenDescriptor instead')
const RaceOpen$json = {
  '1': 'RaceOpen',
  '2': [
    {'1': 'race', '3': 1, '4': 1, '5': 13, '10': 'race'},
    {'1': 'track', '3': 2, '4': 1, '5': 13, '10': 'track'},
    {'1': 'start_ms', '3': 3, '4': 1, '5': 4, '10': 'startMs'},
    {'1': 'from', '3': 4, '4': 1, '5': 13, '10': 'from'},
    {'1': 'laps', '3': 5, '4': 1, '5': 13, '10': 'laps'},
    {'1': 'collisions', '3': 6, '4': 1, '5': 8, '10': 'collisions'},
    {'1': 'fp', '3': 7, '4': 1, '5': 13, '10': 'fp'},
    {
      '1': 'phase',
      '3': 8,
      '4': 1,
      '5': 14,
      '6': '.coop.RacePhase',
      '10': 'phase'
    },
    {'1': 'people', '3': 9, '4': 1, '5': 13, '10': 'people'},
  ],
};

/// Descriptor for `RaceOpen`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List raceOpenDescriptor = $convert.base64Decode(
    'CghSYWNlT3BlbhISCgRyYWNlGAEgASgNUgRyYWNlEhQKBXRyYWNrGAIgASgNUgV0cmFjaxIZCg'
    'hzdGFydF9tcxgDIAEoBFIHc3RhcnRNcxISCgRmcm9tGAQgASgNUgRmcm9tEhIKBGxhcHMYBSAB'
    'KA1SBGxhcHMSHgoKY29sbGlzaW9ucxgGIAEoCFIKY29sbGlzaW9ucxIOCgJmcBgHIAEoDVICZn'
    'ASJQoFcGhhc2UYCCABKA4yDy5jb29wLlJhY2VQaGFzZVIFcGhhc2USFgoGcGVvcGxlGAkgASgN'
    'UgZwZW9wbGU=');

@$core.Deprecated('Use raceRefuseDescriptor instead')
const RaceRefuse$json = {
  '1': 'RaceRefuse',
  '2': [
    {'1': 'race', '3': 1, '4': 1, '5': 13, '10': 'race'},
    {
      '1': 'reason',
      '3': 2,
      '4': 1,
      '5': 14,
      '6': '.coop.RaceRefuseReason',
      '10': 'reason'
    },
  ],
};

/// Descriptor for `RaceRefuse`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List raceRefuseDescriptor = $convert.base64Decode(
    'CgpSYWNlUmVmdXNlEhIKBHJhY2UYASABKA1SBHJhY2USLgoGcmVhc29uGAIgASgOMhYuY29vcC'
    '5SYWNlUmVmdXNlUmVhc29uUgZyZWFzb24=');

@$core.Deprecated('Use raceRacerDescriptor instead')
const RaceRacer$json = {
  '1': 'RaceRacer',
  '2': [
    {'1': 'id', '3': 1, '4': 1, '5': 12, '10': 'id'},
    {'1': 'slot', '3': 2, '4': 1, '5': 13, '10': 'slot'},
    {'1': 'tier', '3': 3, '4': 1, '5': 13, '10': 'tier'},
    {'1': 'grid', '3': 4, '4': 1, '5': 17, '10': 'grid'},
    {'1': 'name', '3': 5, '4': 1, '5': 11, '6': '.coop.Name', '10': 'name'},
  ],
};

/// Descriptor for `RaceRacer`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List raceRacerDescriptor = $convert.base64Decode(
    'CglSYWNlUmFjZXISDgoCaWQYASABKAxSAmlkEhIKBHNsb3QYAiABKA1SBHNsb3QSEgoEdGllch'
    'gDIAEoDVIEdGllchISCgRncmlkGAQgASgRUgRncmlkEh4KBG5hbWUYBSABKAsyCi5jb29wLk5h'
    'bWVSBG5hbWU=');

@$core.Deprecated('Use raceFieldDescriptor instead')
const RaceField$json = {
  '1': 'RaceField',
  '2': [
    {'1': 'race', '3': 1, '4': 1, '5': 13, '10': 'race'},
    {
      '1': 'racers',
      '3': 2,
      '4': 3,
      '5': 11,
      '6': '.coop.RaceRacer',
      '10': 'racers'
    },
    {'1': 'ai', '3': 3, '4': 1, '5': 13, '10': 'ai'},
    {'1': 'level', '3': 4, '4': 1, '5': 13, '10': 'level'},
    {'1': 'seed', '3': 5, '4': 1, '5': 13, '10': 'seed'},
    {'1': 'start_ms', '3': 6, '4': 1, '5': 4, '10': 'startMs'},
    {'1': 'laps', '3': 7, '4': 1, '5': 13, '10': 'laps'},
  ],
};

/// Descriptor for `RaceField`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List raceFieldDescriptor = $convert.base64Decode(
    'CglSYWNlRmllbGQSEgoEcmFjZRgBIAEoDVIEcmFjZRInCgZyYWNlcnMYAiADKAsyDy5jb29wLl'
    'JhY2VSYWNlclIGcmFjZXJzEg4KAmFpGAMgASgNUgJhaRIUCgVsZXZlbBgEIAEoDVIFbGV2ZWwS'
    'EgoEc2VlZBgFIAEoDVIEc2VlZBIZCghzdGFydF9tcxgGIAEoBFIHc3RhcnRNcxISCgRsYXBzGA'
    'cgASgNUgRsYXBz');

@$core.Deprecated('Use raceRowDescriptor instead')
const RaceRow$json = {
  '1': 'RaceRow',
  '2': [
    {'1': 'i', '3': 1, '4': 1, '5': 13, '10': 'i'},
    {'1': 'lap', '3': 2, '4': 1, '5': 13, '10': 'lap'},
    {'1': 'cp', '3': 3, '4': 1, '5': 13, '10': 'cp'},
    {'1': 'cp_ms', '3': 4, '4': 1, '5': 13, '10': 'cpMs'},
    {'1': 'ms', '3': 5, '4': 1, '5': 17, '10': 'ms'},
    {'1': 'best', '3': 6, '4': 1, '5': 17, '10': 'best'},
    {'1': 'out', '3': 7, '4': 1, '5': 14, '6': '.coop.RaceOut', '10': 'out'},
    {'1': 'hp', '3': 8, '4': 1, '5': 13, '10': 'hp'},
    {'1': 'td', '3': 9, '4': 1, '5': 13, '10': 'td'},
    {'1': 'w_cps', '3': 10, '4': 1, '5': 13, '10': 'wCps'},
    {'1': 'w_ms', '3': 11, '4': 1, '5': 17, '10': 'wMs'},
  ],
};

/// Descriptor for `RaceRow`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List raceRowDescriptor = $convert.base64Decode(
    'CgdSYWNlUm93EgwKAWkYASABKA1SAWkSEAoDbGFwGAIgASgNUgNsYXASDgoCY3AYAyABKA1SAm'
    'NwEhMKBWNwX21zGAQgASgNUgRjcE1zEg4KAm1zGAUgASgRUgJtcxISCgRiZXN0GAYgASgRUgRi'
    'ZXN0Eh8KA291dBgHIAEoDjINLmNvb3AuUmFjZU91dFIDb3V0Eg4KAmhwGAggASgNUgJocBIOCg'
    'J0ZBgJIAEoDVICdGQSEwoFd19jcHMYCiABKA1SBHdDcHMSEQoEd19tcxgLIAEoEVIDd01z');

@$core.Deprecated('Use raceStateDescriptor instead')
const RaceState$json = {
  '1': 'RaceState',
  '2': [
    {'1': 'race', '3': 1, '4': 1, '5': 13, '10': 'race'},
    {'1': 'rows', '3': 2, '4': 3, '5': 11, '6': '.coop.RaceRow', '10': 'rows'},
  ],
};

/// Descriptor for `RaceState`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List raceStateDescriptor = $convert.base64Decode(
    'CglSYWNlU3RhdGUSEgoEcmFjZRgBIAEoDVIEcmFjZRIhCgRyb3dzGAIgAygLMg0uY29vcC5SYW'
    'NlUm93UgRyb3dz');

@$core.Deprecated('Use raceBestDescriptor instead')
const RaceBest$json = {
  '1': 'RaceBest',
  '2': [
    {'1': 'id', '3': 1, '4': 1, '5': 12, '10': 'id'},
    {'1': 'name', '3': 2, '4': 1, '5': 11, '6': '.coop.Name', '10': 'name'},
    {'1': 'ms', '3': 3, '4': 1, '5': 13, '10': 'ms'},
    {'1': 'lap_ms', '3': 4, '4': 1, '5': 13, '10': 'lapMs'},
  ],
};

/// Descriptor for `RaceBest`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List raceBestDescriptor = $convert.base64Decode(
    'CghSYWNlQmVzdBIOCgJpZBgBIAEoDFICaWQSHgoEbmFtZRgCIAEoCzIKLmNvb3AuTmFtZVIEbm'
    'FtZRIOCgJtcxgDIAEoDVICbXMSFQoGbGFwX21zGAQgASgNUgVsYXBNcw==');

@$core.Deprecated('Use raceRecordDescriptor instead')
const RaceRecord$json = {
  '1': 'RaceRecord',
  '2': [
    {'1': 'track', '3': 1, '4': 1, '5': 13, '10': 'track'},
    {'1': 'day', '3': 2, '4': 1, '5': 11, '6': '.coop.RaceBest', '10': 'day'},
    {'1': 'all', '3': 3, '4': 1, '5': 11, '6': '.coop.RaceBest', '10': 'all'},
  ],
};

/// Descriptor for `RaceRecord`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List raceRecordDescriptor = $convert.base64Decode(
    'CgpSYWNlUmVjb3JkEhQKBXRyYWNrGAEgASgNUgV0cmFjaxIgCgNkYXkYAiABKAsyDi5jb29wLl'
    'JhY2VCZXN0UgNkYXkSIAoDYWxsGAMgASgLMg4uY29vcC5SYWNlQmVzdFIDYWxs');

@$core.Deprecated('Use raceEndDescriptor instead')
const RaceEnd$json = {
  '1': 'RaceEnd',
  '2': [
    {'1': 'race', '3': 1, '4': 1, '5': 13, '10': 'race'},
    {'1': 'order', '3': 2, '4': 3, '5': 13, '10': 'order'},
    {
      '1': 'record',
      '3': 3,
      '4': 1,
      '5': 11,
      '6': '.coop.RaceRecord',
      '10': 'record'
    },
    {'1': 'end_ms', '3': 4, '4': 1, '5': 4, '10': 'endMs'},
  ],
};

/// Descriptor for `RaceEnd`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List raceEndDescriptor = $convert.base64Decode(
    'CgdSYWNlRW5kEhIKBHJhY2UYASABKA1SBHJhY2USFAoFb3JkZXIYAiADKA1SBW9yZGVyEigKBn'
    'JlY29yZBgDIAEoCzIQLmNvb3AuUmFjZVJlY29yZFIGcmVjb3JkEhUKBmVuZF9tcxgEIAEoBFIF'
    'ZW5kTXM=');
