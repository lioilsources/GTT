package vectors

import (
	"encoding/base64"
	"time"

	"coop/internal/shared"
)

func act(op string, kv ...any) map[string]any {
	m := map[string]any{"by": "player", "op": op}
	for i := 0; i+1 < len(kv); i += 2 {
		m[kv[i].(string)] = kv[i+1]
	}
	return m
}

func steps(actions ...map[string]any) []Step {
	out := make([]Step, len(actions))
	for i, a := range actions {
		out[i] = Step{Action: a}
	}
	return out
}

func b64(n, start int) string {
	b := make([]byte, n)
	for i := range b {
		b[i] = byte(start + i*7)
	}
	return base64.StdEncoding.EncodeToString(b)
}

func unix(y int, mo time.Month, d, h, mi, s int) int64 {
	return time.Date(y, mo, d, h, mi, s, 0, time.UTC).Unix()
}

func client(msg map[string]any) map[string]any { return act("encode", "dir", "client", "msg", msg) }
func server(msg map[string]any) map[string]any { return act("encode", "dir", "server", "msg", msg) }

type obj = map[string]any
type arr = []any

// Cases is the input of vectors/coop.json; Record fills the states.
func Cases() *File {
	cities := make(arr, len(shared.Cities))
	for i, c := range shared.Cities {
		cities[i] = c.ID
	}
	sc := func(stars, score, ms int, aborted bool) obj {
		return obj{"stars": stars, "score": score, "ms": ms, "aborted": aborted}
	}
	meet := func(city string) obj {
		return obj{"city": city, "landmarks": meetCandidates(city), "meetMin": shared.MeetMin, "noticeMin": shared.MeetNoticeMin}
	}
	// Prague has 20 candidates: hours 20·k−1 and 20·k sit on a block edge.
	edge := int64(495000) * 3600 // a multiple of 20 hours (2026-06-20 00:00 UTC + 0)
	f := &File{
		Module:      "coop",
		SpecVersion: SpecVersion,
		Comment:     "specs/coop.md v8. Each step is a query: action = operation and input, state = answer. Recorded by server/coop (go run ./cmd/coopvectors).",
		Cases: []Case{
			{Name: "encode client hello, join, look", Config: obj{}, Steps: steps(
				client(obj{"hello": obj{"protocol": 1, "id": b64(16, 1), "key": b64(32, 3), "name": obj{"adj": 3, "noun": 7, "num": 42}, "look": obj{"car": 2, "paint": 1, "wheels": 0, "decal": 5}}}),
				client(obj{"join": obj{"city": 1}}),
				client(obj{"join": obj{"city": 3, "party": b64(6, 9)}}),
				client(obj{"look": obj{"car": 17, "paint": 3, "wheels": 2, "decal": 0}}),
			)},
			{Name: "encode client poses", Config: obj{}, Steps: steps(
				client(obj{"pose": obj{}}),
				client(obj{"pose": obj{"seq": 1, "tMs": 1000, "xDm": 120, "yDm": 340, "heading": 256, "speedCms": 1400}}),
				client(obj{"pose": obj{"seq": 4294967295, "tMs": 65535, "xDm": -123456, "yDm": -7, "heading": 1023, "speedCms": -250, "layer": -1, "flags": 6, "status": "STATUS_MINIGAME", "minigame": 12}}),
				client(obj{"pose": obj{"seq": 77, "xDm": 2147483647, "yDm": -2147483648, "layer": 1, "flags": 15, "status": "STATUS_PHONE"}}),
			)},
			{Name: "encode client signals and the rest", Config: obj{}, Steps: steps(
				client(obj{"signal": obj{"kind": "SIGNAL_HELLO"}}),
				client(obj{"signal": obj{"kind": "SIGNAL_INVITE_GAME", "to": 3, "thing": obj{"kind": "THING_SPOT", "index": 9}}}),
				client(obj{"signal": obj{"kind": "SIGNAL_INVITE_CONVOY", "thing": obj{"kind": "THING_DISTRICT", "index": 0}}}),
				client(obj{"signal": obj{"kind": "SIGNAL_ACCEPT", "to": 12}}),
				client(obj{"ping": obj{"tMs": 99}}),
				client(obj{"block": obj{"id": b64(16, 40), "on": true}}),
				client(obj{"partyNew": obj{}}),
				client(obj{"rename": obj{"name": obj{"adj": 31, "noun": 0, "num": 99}}}),
			)},
			{Name: "encode server messages", Config: obj{}, Steps: steps(
				server(obj{"welcome": obj{"protocol": 1, "serverMs": "1795996800123", "name": obj{"adj": 0, "noun": 1, "num": 7}}}),
				server(obj{"room": obj{"city": 1, "instance": 0, "slot": 2, "peers": arr{
					obj{"slot": 1, "id": b64(16, 5), "name": obj{"adj": 4, "noun": 9, "num": 13}, "look": obj{"car": 1}, "color": 3, "party": true},
				}}}),
				server(obj{"peerLeave": obj{"slot": 5}}),
				server(obj{"poses": obj{"serverMs": "1795996800250", "poses": arr{
					obj{"slot": 1, "pose": obj{"seq": 10, "tMs": 5000, "xDm": -500, "yDm": 800, "heading": 100, "speedCms": 900}},
					obj{"slot": 7, "pose": obj{"seq": 3, "xDm": 0, "yDm": 0, "status": "STATUS_STOPPED"}},
				}}}),
				server(obj{"dots": obj{"dots": arr{obj{"slot": 1, "xDm": 10, "yDm": -10}, obj{"slot": 2, "xDm": -30000, "yDm": 45000}}}}),
				server(obj{"signal": obj{"from": 4, "signal": obj{"kind": "SIGNAL_INVITE_MEET", "thing": obj{"kind": "THING_LANDMARK", "index": 2}}}}),
				server(obj{"pong": obj{"tMs": 99, "serverMs": "1795996800999"}}),
				server(obj{"refused": obj{"reason": "REFUSE_UPDATE"}}),
				server(obj{"partyCode": obj{"code": b64(6, 9)}}),
				server(obj{"nameSet": obj{"name": obj{"adj": 2, "noun": 3, "num": 1}}}),
			)},
			{Name: "encode protocol 2: contacts, party, district", Config: obj{}, Steps: steps(
				client(obj{"hello": obj{"protocol": 2, "id": b64(16, 1), "key": b64(32, 3), "name": obj{"adj": 3, "noun": 7, "num": 42}}}),
				client(obj{"contact": obj{"id": b64(16, 40), "on": true}}),
				client(obj{"contact": obj{"id": b64(16, 40)}}),
				client(obj{"contactsGet": obj{}}),
				client(obj{"partyLeave": obj{}}),
				client(obj{"where": obj{"district": 4}}),
				client(obj{"where": obj{}}),
				server(obj{"room": obj{"city": 2, "instance": 1, "slot": 3, "party": b64(6, 9)}}),
				server(obj{"contactOffer": obj{"from": 7, "id": b64(16, 5)}}),
				server(obj{"contacts": obj{"list": arr{
					obj{"id": b64(16, 5), "name": obj{"adj": 4, "noun": 9, "num": 13}, "online": true, "city": 1, "district": 6, "xDm": -1234, "yDm": 5678},
					obj{"id": b64(16, 60), "name": obj{"adj": 0, "noun": 0, "num": 1}, "pending": true},
				}}}),
				server(obj{"contacts": obj{}}),
			)},
			{Name: "encode protocol 3: records, signs, traces", Config: obj{}, Steps: steps(
				client(obj{"hello": obj{"protocol": 3, "id": b64(16, 1), "key": b64(32, 3), "name": obj{"adj": 3, "noun": 7, "num": 42}}}),
				client(obj{"result": obj{"spot": 4, "stars": 3, "score": 187, "ms": 95000, "seed": 4000000000}}),
				client(obj{"result": obj{"spot": 0, "score": -20, "ms": 1}}),
				client(obj{"boardGet": obj{}}),
				client(obj{"notePut": obj{"kind": "NOTE_TRAM", "xDm": -1200, "yDm": 3400}}),
				client(obj{"notePut": obj{"kind": "NOTE_GAME", "thing": obj{"kind": "THING_SPOT", "index": 7}, "xDm": 10, "yDm": -10}}),
				client(obj{"notesGet": obj{}}),
				client(obj{"noteThank": obj{"note": 12}}),
				client(obj{"noteDel": obj{"note": 300}}),
				client(obj{"tracePart": obj{"xDm": 1000, "yDm": -2000, "heading": 1020, "d": arr{5, 30, 1, 8, 0, 5, 31, -2, -4, 1}}}),
				client(obj{"tracePart": obj{"gapDs": 5, "xDm": 1061, "yDm": -2001, "heading": 4, "layer": 1}}),
				client(obj{"tracesGet": obj{}}),
				client(obj{"traceClear": obj{}}),
				server(obj{"board": obj{"city": 1, "records": arr{
					obj{"spot": 4, "day": obj{"id": b64(16, 5), "name": obj{"adj": 4, "noun": 9, "num": 13}, "stars": 3, "score": 187, "ms": 95000},
						"all": obj{"id": b64(16, 60), "name": obj{"num": 1}, "stars": 3, "score": 230, "ms": 80000}},
				}, "challenges": arr{
					obj{"spot": 4, "best": obj{"id": b64(16, 5), "name": obj{"adj": 4, "noun": 9, "num": 13}, "stars": 3, "score": 187, "ms": 95000}, "seed": 4000000000, "ageS": 3600},
				}}}),
				server(obj{"board": obj{}}),
				server(obj{"notes": obj{"list": arr{
					obj{"note": 12, "id": b64(16, 5), "name": obj{"adj": 1, "noun": 2, "num": 3}, "kind": "NOTE_VIEW", "xDm": -1200, "yDm": 3400, "ageS": 86399, "thanks": 2, "thanked": true},
					obj{"note": 13, "id": b64(16, 60), "name": obj{"num": 9}, "kind": "NOTE_LANDMARK", "thing": obj{"kind": "THING_LANDMARK", "index": 1}},
				}}}),
				server(obj{"thanks": obj{"list": arr{
					obj{"note": 12, "id": b64(16, 40), "name": obj{"adj": 5, "noun": 6, "num": 7}, "kind": "NOTE_VIEW"},
					obj{"note": 13, "id": b64(16, 60), "name": obj{"num": 9}, "kind": "NOTE_LANDMARK", "given": true},
				}}}),
				server(obj{"traces": obj{"list": arr{
					obj{"id": b64(16, 5), "name": obj{"adj": 4, "noun": 9, "num": 13}, "look": obj{"car": 3, "paint": 2}, "ageS": 10800, "xDm": 1000, "yDm": -2000, "heading": 1020, "d": arr{5, 30, 1, 8, 0}},
				}}}),
			)},
			{Name: "encode protocol 4: games together", Config: obj{}, Steps: steps(
				client(obj{"hello": obj{"protocol": 4, "id": b64(16, 1), "key": b64(32, 3), "name": obj{"adj": 3, "noun": 7, "num": 42}}}),
				client(obj{"signal": obj{"kind": "SIGNAL_INVITE_GAME", "to": 3, "thing": obj{"kind": "THING_SPOT", "index": 9}, "mode": "MATCH_TABLE"}}),
				client(obj{"signal": obj{"kind": "SIGNAL_INVITE_GAME", "thing": obj{"kind": "THING_SPOT", "index": 9}, "mode": "MATCH_TEAM"}}),
				client(obj{"matchNew": obj{"to": 3, "mode": "MATCH_TABLE", "spot": 9, "level": 3}}),
				client(obj{"matchNew": obj{"to": 1, "spot": 0, "level": 1}}),
				client(obj{"matchReady": obj{"match": 7, "fp": 4000000000}}),
				client(obj{"matchReady": obj{"match": 7}}),
				client(obj{"matchProgress": obj{"match": 7, "step": 3, "score": -40}}),
				client(obj{"matchDone": obj{"match": 7, "stars": 2, "score": 187, "ms": 95000}}),
				client(obj{"matchDone": obj{"match": 7, "aborted": true}}),
				client(obj{"matchLeave": obj{"match": 7}}),
				client(obj{"move": obj{"match": 7, "ply": 1, "a": arr{112}, "fp": 2166136261, "next": 2}}),
				client(obj{"move": obj{"match": 7, "ply": 12, "a": arr{9, 18, 27}, "fp": 1, "next": 0}}),
				client(obj{"move": obj{"match": 7, "ply": 30, "a": arr{-1}, "fp": 77, "next": 1}}),
				client(obj{"moveAck": obj{"match": 7, "ply": 1, "fp": 2166136261, "next": 2}}),
				server(obj{"match": obj{"match": 7, "mode": "MATCH_TABLE", "spot": 9, "game": 2, "seed": 4000000000, "level": 3, "seat": 2,
					"peer": b64(16, 5), "peerName": obj{"adj": 4, "noun": 9, "num": 13}}}),
				server(obj{"match": obj{"match": 7, "spot": 1, "game": 30, "seed": 1, "level": 5, "seat": 1, "peer": b64(16, 60),
					"peerName": obj{"num": 1}, "startMs": "1795996803000", "moves": arr{1, 112, 3, 9, 18, 27}, "peerReady": true}}),
				server(obj{"matchPeer": obj{"match": 7, "state": "PEER_READY"}}),
				server(obj{"matchPeer": obj{"match": 7, "state": "PEER_PROGRESS", "step": 4, "score": 120}}),
				server(obj{"matchPeer": obj{"match": 7, "state": "PEER_DONE", "stars": 3, "score": 187, "ms": 95000, "aborted": true}}),
				server(obj{"matchPeer": obj{"match": 7, "state": "PEER_AWAY"}}),
				server(obj{"matchGo": obj{"match": 7, "startMs": "1795996803000"}}),
				server(obj{"moveIn": obj{"match": 7, "ply": 2, "a": arr{9, 18}}}),
				server(obj{"matchEnd": obj{"match": 7, "reason": "END_DONE"}}),
				server(obj{"matchEnd": obj{"match": 7, "reason": "END_FORFEIT", "loser": 2}}),
				server(obj{"matchEnd": obj{"match": 7, "reason": "END_MISMATCH"}}),
			)},
			{Name: "encode protocol 5: meetups", Config: obj{}, Steps: steps(
				client(obj{"hello": obj{"protocol": 5, "id": b64(16, 1), "key": b64(32, 3), "name": obj{"adj": 3, "noun": 7, "num": 42}}}),
				client(obj{"meetShot": obj{"landmark": 7}}),
				client(obj{"meetShot": obj{}}),
				server(obj{"meetShotGo": obj{"from": 3, "landmark": 7, "atMs": "1795996803000"}}),
				server(obj{"meetShotGo": obj{"from": 1, "atMs": "1"}}),
				server(obj{"partyWeek": obj{"week": 2970, "dm": "123456", "goalDm": "300000"}}),
				server(obj{"partyWeek": obj{"week": 2970, "goalDm": "300000"}}),
			)},
			{Name: "encode protocol 6: races", Config: obj{}, Steps: steps(
				client(obj{"hello": obj{"protocol": 6, "id": b64(16, 1), "name": obj{"adj": 3, "noun": 7, "num": 42}}}),
				client(obj{"raceNew": obj{"track": 2, "laps": 3, "collisions": true, "fp": 4000000000, "tier": 4, "ncp": 31, "lenDm": 84210}}),
				client(obj{"raceNew": obj{"laps": 1, "fp": 1, "ncp": 1, "lenDm": 20000}}),
				client(obj{"raceJoin": obj{"race": 9, "fp": 4000000000, "tier": 2}}),
				client(obj{"raceReady": obj{"race": 9}}),
				client(obj{"raceCp": obj{"race": 9, "lap": 1, "cp": 0, "ms": 61234}}),
				client(obj{"raceCp": obj{"race": 9, "cp": 5, "ms": 9000}}),
				client(obj{"raceLeave": obj{"race": 9}}),
				client(obj{"raceDmg": obj{"race": 9, "hp": 1000}}),
				client(obj{"raceHit": obj{"race": 9, "k": 3, "ms": 45000, "dv": 120}}),
				server(obj{"raceOpen": obj{"race": 9, "track": 2, "startMs": "1795996803000", "from": 4, "laps": 3, "collisions": true,
					"fp": 4000000000, "phase": "RACE_OPEN", "people": 1}}),
				server(obj{"raceOpen": obj{"race": 1, "startMs": "1", "laps": 1, "phase": "RACE_DONE"}}),
				server(obj{"raceRefuse": obj{"race": 9, "reason": "RACE_REFUSE_BUSY"}}),
				server(obj{"raceRefuse": obj{"race": 9, "reason": "RACE_REFUSE_PACK"}}),
				server(obj{"raceField": obj{"race": 9, "racers": arr{
					obj{"id": b64(16, 5), "slot": 2, "tier": 1, "grid": 0, "name": obj{"adj": 4, "noun": 9, "num": 13}},
					obj{"id": b64(16, 60), "tier": 3, "grid": -1, "name": obj{"num": 1}},
				}, "ai": 6, "level": 2, "seed": 4000000000, "startMs": "1795996803000", "laps": 3}}),
				server(obj{"raceState": obj{"race": 9, "rows": arr{
					obj{"lap": 1, "cp": 4, "cpMs": 70100, "ms": -1, "best": 61234, "hp": 250, "td": 1},
					obj{"i": 1, "lap": 3, "cpMs": 190000, "ms": 190000, "best": 60000},
					obj{"i": 2, "ms": -1, "best": -1, "out": "RACE_OUT_WRECKED", "hp": 1000, "wCps": 7, "wMs": 41000},
				}}}),
				server(obj{"raceHit": obj{"race": 9, "k": 3, "ms": 45000, "dv": 120, "by": 2}}),
				server(obj{"raceEnd": obj{"race": 9, "order": arr{1, 0, 2}, "endMs": "1795997003000", "record": obj{"track": 2,
					"day": obj{"id": b64(16, 60), "name": obj{"num": 1}, "ms": 190000, "lapMs": 60000},
					"all": obj{"id": b64(16, 5), "name": obj{"adj": 4, "noun": 9, "num": 13}, "ms": 185000, "lapMs": 59000}}}}),
				server(obj{"raceEnd": obj{"race": 9, "order": arr{0}}}),
				server(obj{"board": obj{"city": 1, "races": arr{obj{"track": 0, "all": obj{"id": b64(16, 5), "name": obj{"num": 2}, "ms": 300000, "lapMs": 99000}}}}}),
			)},
			{Name: "encode v9: race invitation with the track", Config: obj{}, Steps: steps(
				client(obj{"signal": obj{"kind": "SIGNAL_INVITE_RACE", "thing": obj{"kind": "THING_RACE", "index": 2}}}),
				client(obj{"signal": obj{"kind": "SIGNAL_INVITE_RACE", "to": 5, "thing": obj{"kind": "THING_RACE"}}}),
				server(obj{"signal": obj{"from": 4, "signal": obj{"kind": "SIGNAL_INVITE_RACE", "thing": obj{"kind": "THING_RACE", "index": 1}}}}),
			)},
			{Name: "table move as numbers", Config: obj{}, Steps: steps(
				act("move", "game", "piskvorky", "action", obj{"by": "player", "cell": 112}),
				act("move", "game", "ctyri", "action", obj{"by": "ai", "col": 6}),
				act("move", "game", "reversi", "action", obj{"by": "ai", "cell": -1}),
				act("move", "game", "dama", "action", obj{"by": "player", "path": arr{21, 17}}),
				act("move", "game", "dama", "action", obj{"by": "ai", "path": arr{9, 18, 27, 20}}),
				act("move", "game", "mlyn", "action", obj{"by": "player", "from": -1, "to": 4, "remove": -1}),
				act("move", "game", "mlyn", "action", obj{"by": "ai", "from": 3, "to": 4, "remove": 17}),
				act("move", "game", "sachy", "action", obj{"by": "player", "from": 52, "to": 36}),
				act("move", "game", "sachy", "action", obj{"by": "timeout"}),
				act("move", "game", "dama", "action", obj{"by": "player", "path": arr{21}}),
				act("move", "game", "bowling", "action", obj{"by": "player", "cell": 1}),
			)},
			{Name: "table numbers as a move", Config: obj{}, Steps: steps(
				act("unmove", "game", "piskvorky", "a", arr{112}, "seat", 1),
				act("unmove", "game", "ctyri", "a", arr{6}, "seat", 2),
				act("unmove", "game", "reversi", "a", arr{-1}, "seat", 2),
				act("unmove", "game", "dama", "a", arr{9, 18, 27, 20}, "seat", 2),
				act("unmove", "game", "mlyn", "a", arr{3, 4, 17}, "seat", 1),
				act("unmove", "game", "sachy", "a", arr{12, 28}, "seat", 2),
				act("unmove", "game", "sachy", "a", arr{12, 28, 1}, "seat", 2),
				act("unmove", "game", "dama", "a", arr{9}, "seat", 1),
				act("unmove", "game", "ctyri", "a", arr{6}, "seat", 3),
			)},
			{Name: "table outcome", Config: obj{}, Steps: steps(
				act("table", "seat", 1, "end", "done", "winner", "player", "loser", 0),
				act("table", "seat", 2, "end", "done", "winner", "player", "loser", 0),
				act("table", "seat", 2, "end", "done", "winner", "ai", "loser", 0),
				act("table", "seat", 1, "end", "done", "winner", "draw", "loser", 0),
				act("table", "seat", 1, "end", "timeout", "winner", "", "loser", 1),
				act("table", "seat", 2, "end", "timeout", "winner", "", "loser", 1),
				act("table", "seat", 2, "end", "forfeit", "winner", "", "loser", 2),
				act("table", "seat", 1, "end", "left", "winner", "", "loser", 2),
				act("table", "seat", 1, "end", "left", "winner", "", "loser", 0),
				act("table", "seat", 1, "end", "mismatch", "winner", "", "loser", 0),
				act("table", "seat", 2, "end", "expired", "winner", "", "loser", 0),
				act("table", "seat", 2, "end", "replaced", "winner", "", "loser", 0),
			)},
			{Name: "record beats", Config: obj{}, Steps: steps(
				act("beats", "a", sc(3, 100, 60000, false), "b", sc(2, 900, 30000, false)),
				act("beats", "a", sc(2, 100, 60000, false), "b", sc(2, 120, 90000, false)),
				act("beats", "a", sc(2, 120, 50000, false), "b", sc(2, 120, 51000, false)),
				act("beats", "a", sc(2, 120, 51000, false), "b", sc(2, 120, 51000, false)),
				act("beats", "a", sc(0, -5, 1000, false), "b", sc(0, -6, 1000, false)),
			)},
			{Name: "trace samples", Config: obj{}, Steps: steps(
				act("trace", "x", 1000, "y", -2000, "heading", 1020, "layer", 0, "d", arr{}),
				act("trace", "x", 1000, "y", -2000, "heading", 1020, "layer", 0, "d", arr{5, 30, 1, 8, 0, 5, 31, -2, -4, 1}),
				act("trace", "x", 0, "y", 0, "heading", 0, "layer", -1, "d", arr{50, -400, 0, -512, -1, 1, 0, 0, 511, 0}),
				act("trace", "x", 5, "y", 5, "heading", 3, "layer", 0, "d", arr{5, 30, 1}),
			)},
			{Name: "party link code", Config: obj{"bytes": shared.PartyCodeBytes}, Steps: steps(
				act("partyCode", "hex", "000000000000"),
				act("partyCode", "hex", "ffffffffffff"),
				act("partyCode", "hex", "0102030405fe"),
				act("partyBytes", "code", "AEBAGBAF7Y"),
				act("partyBytes", "code", "aebagbaf7y"),
				act("partyBytes", "code", "AEBAGBAF7Y======"),
				act("partyBytes", "code", "AEBAGBAF7"),
				act("partyBytes", "code", "AEBAGBAF71"),
				act("partyBytes", "code", "AEBAGBAF7Z"),
				act("partyBytes", "code", ""),
			)},
			{Name: "people badges", Config: obj{"badges": arr{1, 5, 25}}, Steps: steps(
				act("badges", "met", 0), act("badges", "met", 1), act("badges", "met", 4),
				act("badges", "met", 5), act("badges", "met", 24), act("badges", "met", 25), act("badges", "met", 300),
			)},
			{Name: "city of the day", Config: obj{"cities": cities}, Steps: steps(
				act("cityOfDay", "t", 0),
				act("cityOfDay", "t", unix(2026, 11, 29, 0, 0, 0)),
				act("cityOfDay", "t", unix(2026, 11, 29, 23, 59, 59)),
				act("cityOfDay", "t", unix(2026, 11, 30, 0, 0, 0)),
				act("cityOfDay", "t", unix(2026, 12, 1, 12, 0, 0)),
				act("cityOfDay", "t", unix(2026, 12, 2, 6, 30, 0)),
				act("cityOfDay", "t", unix(2027, 1, 1, 0, 0, 0)),
			)},
			{Name: "meetup phases in Prague", Config: meet("prague"), Steps: steps(
				act("meet", "t", unix(2026, 11, 29, 20, 0, 0)),
				act("meet", "t", unix(2026, 11, 29, 20, 9, 59)),
				act("meet", "t", unix(2026, 11, 29, 20, 10, 0)),
				act("meet", "t", unix(2026, 11, 29, 20, 54, 59)),
				act("meet", "t", unix(2026, 11, 29, 20, 55, 0)),
				act("meet", "t", unix(2026, 11, 29, 20, 59, 59)),
				act("meet", "t", unix(2026, 11, 29, 21, 0, 0)),
			)},
			{Name: "meetup over a block edge in Prague", Config: meet("prague"), Steps: steps(
				act("meet", "t", edge-3*3600), act("meet", "t", edge-2*3600), act("meet", "t", edge-3600),
				act("meet", "t", edge), act("meet", "t", edge+3600), act("meet", "t", edge+2*3600),
				act("meet", "t", edge+19*3600), act("meet", "t", edge+20*3600),
			)},
			{Name: "meetup day in New York", Config: meet("nyc"), Steps: func() []Step {
				var a []map[string]any
				for h := 0; h < 24; h++ {
					a = append(a, act("meet", "t", unix(2026, 12, 24, h, 2, 0)))
				}
				return steps(a...)
			}()},
			{Name: "crew week (Monday 00:00 UTC)", Config: obj{}, Steps: steps(
				act("week", "t", 0),
				act("week", "t", unix(1970, 1, 5, 0, 0, 0)-1),
				act("week", "t", unix(1970, 1, 5, 0, 0, 0)),
				act("week", "t", unix(2026, 11, 30, 0, 0, 0)-1),
				act("week", "t", unix(2026, 11, 30, 0, 0, 0)),
				act("week", "t", unix(2026, 12, 1, 9, 30, 0)),
				act("week", "t", unix(2026, 12, 6, 23, 59, 59)),
				act("week", "t", unix(2026, 12, 7, 0, 0, 0)),
				act("week", "t", -1),
			)},
			{Name: "duo versus", Config: obj{}, Steps: steps(
				act("versus", "a", sc(3, 100, 60000, false), "b", sc(2, 900, 30000, false)),
				act("versus", "a", sc(2, 100, 60000, false), "b", sc(2, 120, 90000, false)),
				act("versus", "a", sc(2, 120, 50000, false), "b", sc(2, 120, 51000, false)),
				act("versus", "a", sc(1, -5, 1000, false), "b", sc(1, -5, 1000, false)),
				act("versus", "a", sc(3, 999, 1, true), "b", sc(0, 0, 600000, false)),
				act("versus", "a", sc(0, 0, 0, true), "b", sc(0, 0, 0, true)),
				act("versus", "a", sc(0, 0, 0, false), "b", sc(3, 999, 1, true)),
				act("versus", "a", sc(2, 300, 61000, false), "b", sc(3, 10, 200000, false)),
				act("versus", "a", sc(2, 300, 61000, false), "b", sc(2, 300, 60999, false)),
				act("versus", "a", sc(0, -10, 5000, false), "b", sc(0, -11, 4000, false)),
			)},
			{Name: "duo team", Config: obj{"teamGoal": shared.DuoTeamGoalStars}, Steps: steps(
				act("team", "a", sc(2, 10, 1, false), "b", sc(2, 10, 1, false)),
				act("team", "a", sc(3, 10, 1, false), "b", sc(0, 0, 1, false)),
				act("team", "a", sc(3, 10, 1, false), "b", sc(3, 0, 1, true)),
				act("team", "a", sc(3, 10, 1, false), "b", sc(2, 0, 1, false)),
				act("team", "a", sc(3, 10, 1, true), "b", sc(3, 0, 1, true)),
				act("team", "a", sc(1, 10, 1, false), "b", sc(2, 0, 1, false)),
				act("team", "a", sc(3, 10, 1, false), "b", sc(3, 0, 1, false)),
			)},
			{Name: "unwrap the 16-bit sender clock", Config: obj{}, Steps: steps(
				act("unwrap", "prev", nil, "t", 1000),
				act("unwrap", "prev", 1000, "t", 1125),
				act("unwrap", "prev", 1125, "t", 1000),
				act("unwrap", "prev", 65500, "t", 100),
				act("unwrap", "prev", 65636, "t", 65500),
				act("unwrap", "prev", 200000, "t", 3000),
				act("unwrap", "prev", 200000, "t", 2000),
				act("unwrap", "prev", 0, "t", 32768),
				act("unwrap", "prev", 0, "t", 32767),
				act("unwrap", "prev", 100, "t", 65535),
				act("unwrap", "prev", -100, "t", 65535),
				act("unwrap", "prev", 4294967296, "t", 7),
			)},
			{Name: "state fingerprint", Config: obj{}, Steps: steps(
				act("fingerprint", "state", obj{}),
				act("fingerprint", "state", obj{"turn": "player", "board": arr{0, 1, 2, -1}, "moves": 3}),
				act("fingerprint", "state", obj{"moves": 3, "board": arr{0, 1, 2, -1}, "turn": "player"}),
				act("fingerprint", "state", obj{"b": arr{}, "a": nil, "c": true, "d": false, "e": obj{"z": 1, "y": obj{}}}),
				act("fingerprint", "state", obj{"name": "Žižkov 東京 Москва", "esc": "a\"b\\c\n\t\u0001/<>&"}),
				act("fingerprint", "state", obj{"big": 4294967295, "neg": -2147483648, "rng": 270369}),
			)},
		},
	}
	// v7 (S5): the meetups of 2026-12-01 09:00–12:59 UTC in every city with its real candidates, so two
	// clients (Go, W, F) compute the same landmark for the same hour.
	for _, c := range shared.Cities {
		if len(c.Meet) == 0 {
			continue
		}
		var a []map[string]any
		for h := 9; h < 13; h++ {
			a = append(a, act("meet", "t", unix(2026, 12, 1, h, 0, 30)), act("meet", "t", unix(2026, 12, 1, h, 57, 0)))
		}
		f.Cases = append(f.Cases, Case{Name: "meetups of 2026-12-01 in " + c.ID + " (v7)", Config: meet(c.ID), Steps: steps(a...)})
	}
	return f
}
