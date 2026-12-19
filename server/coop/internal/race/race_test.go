package race

import (
	"encoding/json"
	"os"
	"reflect"
	"testing"
)

// Every committed state of vectors/race.json equals the reference answer.
func TestReplay(t *testing.T) {
	wd, _ := os.Getwd()
	p, err := RepoFile(wd)
	if err != nil {
		t.Fatal(err)
	}
	b, err := os.ReadFile(p)
	if err != nil {
		t.Fatal(err)
	}
	var f File
	if err := json.Unmarshal(b, &f); err != nil {
		t.Fatal(err)
	}
	if f.Module != "race" || f.SpecVersion != SpecVersion {
		t.Fatalf("module %q specVersion %d", f.Module, f.SpecVersion)
	}
	for _, c := range f.Cases {
		acts := make([]map[string]any, len(c.Steps))
		for i, s := range c.Steps {
			acts[i] = s.Action
		}
		got, err := Replay(c.Config, acts)
		if err != nil {
			t.Fatalf("%s: %v", c.Name, err)
		}
		for i, s := range c.Steps {
			gb, _ := json.Marshal(got[i])
			var g any
			_ = json.Unmarshal(gb, &g)
			if !reflect.DeepEqual(g, s.State) {
				t.Fatalf("%s step %d: got %s", c.Name, i, gb)
			}
		}
	}
	// The committed file is what Record writes now.
	want, err := Record(Cases())
	if err != nil {
		t.Fatal(err)
	}
	if string(want) != string(b) {
		t.Fatal("vectors/race.json is stale: go run ./cmd/coopvectors")
	}
}

func TestLineAndProfile(t *testing.T) {
	l, err := NewLine(withCps(EightTrack(1), 1200))
	if err != nil {
		t.Fatal(err)
	}
	if l.N() != 48 || l.Len < 7000 {
		t.Fatalf("n %d len %d", l.N(), l.Len)
	}
	var ai AiConfig
	var dc DerbyConfig
	b, _ := json.Marshal(BaseConfig()["ai"])
	_ = json.Unmarshal(b, &ai)
	b, _ = json.Marshal(BaseConfig()["derby"])
	_ = json.Unmarshal(b, &dc)
	slow := NewDriver(l, &ai, &dc, 80, 1, 3, 0, 2, nil)
	fast := NewDriver(l, &ai, &dc, 80, 5, 3, 0, 2, nil)
	if fast.Finish() >= slow.Finish() {
		t.Fatalf("level 5 must be faster: %d vs %d", fast.Finish(), slow.Finish())
	}
	prev := int64(-1)
	for ms := int64(0); ms < slow.Finish()+1000; ms += 250 {
		d := slow.At(ms).D
		if d < prev {
			t.Fatalf("position went back at %d", ms)
		}
		prev = d
	}
}
