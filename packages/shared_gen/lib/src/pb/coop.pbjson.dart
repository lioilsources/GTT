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
  ],
};

/// Descriptor for `ThingKind`. Decode as a `google.protobuf.EnumDescriptorProto`.
final $typed_data.Uint8List thingKindDescriptor = $convert.base64Decode(
    'CglUaGluZ0tpbmQSDgoKVEhJTkdfTk9ORRAAEg4KClRISU5HX1NQT1QQARISCg5USElOR19MQU'
    '5ETUFSSxACEhIKDlRISU5HX0RJU1RSSUNUEAM=');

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
    'USIwoFd2hlcmUYDSABKAsyCy5jb29wLldoZXJlSABSBXdoZXJlQgYKBGJvZHk=');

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
  ],
};

/// Descriptor for `Signal`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List signalDescriptor = $convert.base64Decode(
    'CgZTaWduYWwSJAoEa2luZBgBIAEoDjIQLmNvb3AuU2lnbmFsS2luZFIEa2luZBIOCgJ0bxgCIA'
    'EoDVICdG8SIQoFdGhpbmcYAyABKAsyCy5jb29wLlRoaW5nUgV0aGluZw==');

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
    'b250YWN0c0gAUghjb250YWN0c0IGCgRib2R5');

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
