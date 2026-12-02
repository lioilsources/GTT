import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

/// Device identity of Spolu (specs/coop.md "Totožnost", C3): a 16-byte id and a 32-byte secret key
/// drawn once, and the name as three indices. F keeps it in a file in the app documents (the app
/// gives a [KeyStore]); without storage the identity lives in memory. Port of web/src/coop/identity.ts.

/// Key-value storage of the device (F: a JSON file in the app documents, mirrors W localStorage).
/// Implementations may throw; every caller catches.
abstract interface class KeyStore {
  String? getItem(String key);
  void setItem(String key, String value);
}

/// A [KeyStore] in memory (tests, no storage).
class MemoryKeyStore implements KeyStore {
  final Map<String, String> map = {};
  @override
  String? getItem(String key) => map[key];
  @override
  void setItem(String key, String value) => map[key] = value;
}

const identityKey = 'metropole:coop';

class Name {
  const Name(this.adj, this.noun, this.num);
  final int adj, noun, num;
  List<int> toList() => [adj, noun, num];
  @override
  bool operator ==(Object other) => other is Name && other.adj == adj && other.noun == noun && other.num == num;
  @override
  int get hashCode => Object.hash(adj, noun, num);
}

class Identity {
  Identity(this.id, this.key, this.name);
  final Uint8List id, key;
  Name name;
}

class NameWords {
  const NameWords(this.adjectives, this.nouns, this.numMax);
  final int adjectives, nouns, numMax;
}

typedef RandomBytes = Uint8List Function(int n);

final math.Random _secure = math.Random.secure();

/// Bytes from the platform's cryptographic source.
Uint8List secureBytes(int n) => Uint8List.fromList(List<int>.generate(n, (_) => _secure.nextInt(256)));

/// Uniform integer in [0, n) from random bytes (rejection on 32 bits).
int uniform(RandomBytes rnd, int n) {
  final limit = (4294967296 ~/ n) * n;
  while (true) {
    final b = rnd(4);
    final v = (b[0] << 24) | (b[1] << 16) | (b[2] << 8) | b[3];
    if (v < limit) return v % n;
  }
}

Name drawName(RandomBytes rnd, NameWords w) =>
    Name(uniform(rnd, w.adjectives), uniform(rnd, w.nouns), 1 + uniform(rnd, w.numMax));

bool _validName(Object? n, NameWords w) =>
    n is List &&
    n.length == 3 &&
    n.every((x) => x is int) &&
    (n[0] as int) >= 0 &&
    (n[0] as int) < w.adjectives &&
    (n[1] as int) >= 0 &&
    (n[1] as int) < w.nouns &&
    (n[2] as int) >= 1 &&
    (n[2] as int) <= w.numMax;

class IdentityStore {
  IdentityStore(this._store, this._rnd, this.words);

  final KeyStore? _store;
  final RandomBytes _rnd;
  final NameWords words;
  Identity? _cur;

  /// The stored identity, or a new one (stored when storage works).
  Identity get() {
    final c = _cur;
    if (c != null) return c;
    try {
      final raw = _store?.getItem(identityKey);
      if (raw != null && raw.isNotEmpty) {
        final o = jsonDecode(raw) as Map<String, Object?>;
        final id = base64.decode(o['id'] as String? ?? ''), key = base64.decode(o['key'] as String? ?? '');
        final n = o['name'];
        if (id.length == 16 && key.length == 32 && _validName(n, words)) {
          final l = (n as List).cast<int>();
          return _cur = Identity(id, key, Name(l[0], l[1], l[2]));
        }
      }
    } catch (_) {
      // unreadable or blocked storage: a fresh identity below
    }
    return fresh();
  }

  /// A new identity (REFUSE_BAD_KEY or a broken record).
  Identity fresh() {
    final c = _cur = Identity(_rnd(16), _rnd(32), drawName(_rnd, words));
    _save();
    return c;
  }

  void setName(Name n) {
    final c = get();
    if (!_validName(n.toList(), words)) return;
    c.name = n;
    _save();
  }

  /// A name to ask the server for (Rename).
  Name drawNew() => drawName(_rnd, words);

  /// Forgets the identity on the device ("Smazat moje údaje"); the next get() draws a new one.
  void forget() {
    _cur = null;
    try {
      _store?.setItem(identityKey, '');
    } catch (_) {}
  }

  void _save() {
    final c = _cur;
    if (c == null) return;
    try {
      _store?.setItem(
        identityKey,
        jsonEncode({'id': base64.encode(c.id), 'key': base64.encode(c.key), 'name': c.name.toList()}),
      );
    } catch (_) {
      // blocked storage: the identity holds for this run
    }
  }
}
