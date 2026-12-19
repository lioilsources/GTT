package race

import (
	"encoding/json"
	"fmt"

	"coop/internal/rules"
)

// Replay runs one vector case of vectors/race.json: actions change the state and answer with it,
// queries answer without changing it (specs/race.md "Vektory").
func Replay(config map[string]any, actions []map[string]any) ([]any, error) {
	b, err := json.Marshal(config)
	if err != nil {
		return nil, err
	}
	var c Config
	if err := json.Unmarshal(b, &c); err != nil {
		return nil, err
	}
	r, err := New(c)
	if err != nil {
		return nil, err
	}
	var out []any
	for i, a := range actions {
		v, err := r.Step(a)
		if err != nil {
			return nil, fmt.Errorf("step %d: %w", i, err)
		}
		out = append(out, v)
	}
	return out, nil
}

// Step is one action or query; the answer is a fresh JSON-ready value.
func (r *Race) Step(a map[string]any) (any, error) {
	switch str(a, "op") {
	case "standings":
		var s map[string]int64
		if m, ok := a["s"].(map[string]any); ok {
			s = map[string]int64{}
			for k := range m {
				s[k] = i64(m, k)
			}
		}
		rows := r.Standings(i64(a, "now"), s)
		if rows == nil {
			rows = []Row{}
		}
		return map[string]any{"rows": rows}, nil
	case "aiPos":
		d := r.driver(i64(a, "k"))
		if d == nil {
			return nil, fmt.Errorf("race: aiPos without a track or driver %d", i64(a, "k"))
		}
		return d.At(i64(a, "ms")), nil
	case "aiName":
		k := i64(a, "k")
		p := rules.NewPrng(uint64(uint32(r.S.Seed + 7919*(k+1))))
		adj := p.NextInt(int(i64(a, "adj")))
		noun := p.NextInt(int(i64(a, "noun")))
		return map[string]any{"adj": adj, "noun": noun}, nil
	case "award":
		f, _ := a["finished"].(bool)
		return AwardOf(&r.C, i64(a, "place"), f, i64(a, "pts")), nil
	case "track":
		if r.Line == nil {
			return nil, fmt.Errorf("race: track query without a track")
		}
		return map[string]any{"len": r.Line.Len, "cps": r.Line.Cps, "n": r.Line.N()}, nil
	}
	if err := r.Apply(a); err != nil {
		return nil, err
	}
	b, err := json.Marshal(r.S)
	if err != nil {
		return nil, err
	}
	var v any
	return v, json.Unmarshal(b, &v)
}
