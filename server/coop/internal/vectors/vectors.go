// Package vectors builds and replays vectors/coop.json (specs/coop.md "Vektory").
//
// Every case is a list of queries: the action names the operation and its input, the state is
// the answer. In S0 the reference is this Go package (cmd/coopvectors records the file);
// W replays it from S1, F from S6 (parity.yaml).
package vectors

import (
	"bytes"
	"encoding/hex"
	"encoding/json"
	"fmt"
	"os"
	"path/filepath"

	"google.golang.org/protobuf/encoding/protojson"
	"google.golang.org/protobuf/proto"

	"coop/internal/pb"
	"coop/internal/rules"
	"coop/internal/shared"
)

// File is the vector file format (schema/vector.schema.json).
type File struct {
	Module      string `json:"module"`
	SpecVersion int    `json:"specVersion"`
	Comment     string `json:"$comment,omitempty"`
	Cases       []Case `json:"cases"`
}

type Case struct {
	Name   string         `json:"name"`
	Config map[string]any `json:"config"`
	Seed   int            `json:"seed"`
	Steps  []Step         `json:"steps"`
	Result any            `json:"result"`
}

type Step struct {
	Action map[string]any `json:"action"`
	State  any            `json:"state"`
}

// SpecVersion of specs/coop.md.
const SpecVersion = 7

// Answer computes the state of one step.
func Answer(config, action map[string]any) (any, error) {
	op, _ := action["op"].(string)
	switch op {
	case "encode":
		return encode(action)
	case "cityOfDay":
		cities := strs(config["cities"])
		t := num(action["t"])
		i := rules.CityOfDay(t, len(cities))
		return map[string]any{"day": rules.Day(t), "city": cities[i]}, nil
	case "meet":
		city, _ := config["city"].(string)
		lms := strs(config["landmarks"])
		m := rules.MeetAt(city, num(action["t"]), len(lms), int(num(config["meetMin"])), int(num(config["noticeMin"])))
		return map[string]any{"phase": m.Phase, "hour": m.Hour, "landmark": lms[m.Pick], "startS": m.StartS}, nil
	case "week":
		w, a, b := rules.Week(num(action["t"]))
		return map[string]any{"week": w, "startS": a, "endS": b}, nil
	case "versus":
		return map[string]any{"winner": rules.Versus(score(action["a"]), score(action["b"]))}, nil
	case "team":
		s, bonus := rules.Team(score(action["a"]), score(action["b"]), int(num(config["teamGoal"])))
		return map[string]any{"stars": s, "bonus": bonus}, nil
	case "unwrap":
		if action["prev"] == nil {
			return map[string]any{"t": num(action["t"])}, nil
		}
		return map[string]any{"t": rules.Unwrap16(num(action["prev"]), uint32(num(action["t"])))}, nil
	case "partyCode":
		b, err := hex.DecodeString(fmt.Sprint(action["hex"]))
		if err != nil {
			return nil, err
		}
		return map[string]any{"code": rules.PartyCode(b)}, nil
	case "partyBytes":
		b, ok := rules.PartyBytes(fmt.Sprint(action["code"]), int(num(config["bytes"])))
		if !ok {
			return map[string]any{"hex": ""}, nil
		}
		return map[string]any{"hex": hex.EncodeToString(b)}, nil
	case "badges":
		var th []int
		for _, v := range config["badges"].([]any) {
			th = append(th, int(num(v)))
		}
		k, next := rules.Badges(int(num(action["met"])), th)
		return map[string]any{"badges": k, "next": next}, nil
	case "beats":
		return map[string]any{"beats": rules.Beats(score(action["a"]), score(action["b"]))}, nil
	case "trace":
		var d []int32
		if v, ok := action["d"].([]any); ok {
			for _, x := range v {
				d = append(d, int32(num(x)))
			}
		}
		ss, ok := rules.DecodeTrace(int32(num(action["x"])), int32(num(action["y"])), uint32(num(action["heading"])), int32(num(action["layer"])), d)
		if !ok {
			return map[string]any{"samples": nil}, nil
		}
		out := make([]any, len(ss))
		for i, s := range ss {
			out[i] = []any{s.T, int64(s.X), int64(s.Y), int64(s.Heading), int64(s.Layer)}
		}
		return map[string]any{"samples": out}, nil
	case "move":
		a, ok := rules.MoveNumbers(fmt.Sprint(action["game"]), objOf(action["action"]))
		if !ok {
			return map[string]any{"a": nil}, nil
		}
		out := make([]any, len(a))
		for i, x := range a {
			out[i] = x
		}
		return map[string]any{"a": out}, nil
	case "unmove":
		var a []int64
		for _, x := range arrOf(action["a"]) {
			a = append(a, num(x))
		}
		act, ok := rules.MoveAction(fmt.Sprint(action["game"]), a, int(num(action["seat"])))
		if !ok {
			return map[string]any{"action": nil}, nil
		}
		return map[string]any{"action": act}, nil
	case "table":
		w, _ := action["winner"].(string)
		out, stars := rules.TableOutcome(int(num(action["seat"])), fmt.Sprint(action["end"]), w, int(num(action["loser"])))
		return map[string]any{"outcome": out, "stars": stars}, nil
	case "fingerprint":
		c, err := rules.Canonical(action["state"])
		if err != nil {
			return nil, err
		}
		return map[string]any{"canonical": string(c), "fp": rules.Fnv1a32(c)}, nil
	}
	return nil, fmt.Errorf("unknown op %q", op)
}

// encode: action {dir: "client"|"server", msg: <proto3 JSON>} → {hex}.
func encode(action map[string]any) (any, error) {
	var m proto.Message
	switch action["dir"] {
	case "client":
		m = &pb.ClientMsg{}
	case "server":
		m = &pb.ServerMsg{}
	default:
		return nil, fmt.Errorf("encode: dir %v", action["dir"])
	}
	j, err := json.Marshal(action["msg"])
	if err != nil {
		return nil, err
	}
	if err := protojson.Unmarshal(j, m); err != nil {
		return nil, fmt.Errorf("encode: %w", err)
	}
	b, err := proto.MarshalOptions{Deterministic: true}.Marshal(m)
	if err != nil {
		return nil, err
	}
	return map[string]any{"hex": hex.EncodeToString(b)}, nil
}

func objOf(v any) map[string]any {
	m, _ := v.(map[string]any)
	return m
}

func arrOf(v any) []any {
	a, _ := v.([]any)
	return a
}

func strs(v any) []string {
	a, _ := v.([]any)
	out := make([]string, len(a))
	for i, x := range a {
		out[i], _ = x.(string)
	}
	return out
}

func num(v any) int64 {
	switch x := v.(type) {
	case json.Number:
		n, _ := x.Int64()
		return n
	case int:
		return int64(x)
	case int64:
		return x
	case float64:
		return int64(x)
	}
	return 0
}

func score(v any) rules.Score {
	m, _ := v.(map[string]any)
	ab, _ := m["aborted"].(bool)
	return rules.Score{Stars: int(num(m["stars"])), Score: int(num(m["score"])), Ms: int(num(m["ms"])), Aborted: ab}
}

// Load reads a vector file keeping numbers exact.
func Load(path string) (*File, error) {
	b, err := os.ReadFile(path)
	if err != nil {
		return nil, err
	}
	d := json.NewDecoder(bytes.NewReader(b))
	d.UseNumber()
	var f File
	if err := d.Decode(&f); err != nil {
		return nil, fmt.Errorf("%s: %w", path, err)
	}
	return &f, nil
}

// Record fills every state of f and returns the file as written to disk.
func Record(f *File) ([]byte, error) {
	for ci := range f.Cases {
		c := &f.Cases[ci]
		for si := range c.Steps {
			s, err := Answer(c.Config, c.Steps[si].Action)
			if err != nil {
				return nil, fmt.Errorf("%s step %d: %w", c.Name, si, err)
			}
			c.Steps[si].State = s
		}
	}
	var b bytes.Buffer
	enc := json.NewEncoder(&b)
	enc.SetEscapeHTML(false)
	enc.SetIndent("", " ")
	if err := enc.Encode(f); err != nil {
		return nil, err
	}
	return b.Bytes(), nil
}

// RepoFile walks up from dir to the repo root (parity.yaml) and returns vectors/coop.json.
func RepoFile(dir string) (string, error) {
	for {
		if _, err := os.Stat(filepath.Join(dir, "parity.yaml")); err == nil {
			return filepath.Join(dir, "vectors", "coop.json"), nil
		}
		p := filepath.Dir(dir)
		if p == dir {
			return "", fmt.Errorf("parity.yaml not found above %s", dir)
		}
		dir = p
	}
}

// Prague meetup candidates as content has them (the vector fixes its own copy in config).
func meetCandidates(city string) []any {
	for _, c := range shared.Cities {
		if c.ID == city {
			out := make([]any, len(c.Meet))
			for i, m := range c.Meet {
				out[i] = c.Landmarks[m].ID
			}
			return out
		}
	}
	return nil
}
