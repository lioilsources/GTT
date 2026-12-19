package race

import (
	"bytes"
	"encoding/json"
	"fmt"
	"math"
	"os"
	"path/filepath"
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

type obj = map[string]any

func act(op string, kv ...any) obj {
	m := obj{"op": op}
	for i := 0; i+1 < len(kv); i += 2 {
		m[kv[i].(string)] = kv[i+1]
	}
	return m
}

// OvalTrack is a 400 × 200 m rectangle with rounded corners (radius 30 m), counter-clockwise from
// the middle of the bottom straight; the top straight is a bridge (layer 1).
func OvalTrack(laps int64) *Track {
	const w, h, rad = 2000, 2000, 300
	var pts, layers []int64
	add := func(x, y float64, layer int64) {
		pts = append(pts, int64(math.Round(x)), int64(math.Round(y)))
		layers = append(layers, layer)
	}
	corner := func(cx, cy, a0 float64, layer int64) {
		for i := 0; i <= 4; i++ {
			a := a0 + float64(i)*math.Pi/8
			add(cx+rad*math.Cos(a), cy+rad*math.Sin(a), layer)
		}
	}
	add(0, 0, 0)
	add(1000, 0, 0)
	corner(w-rad, rad, -math.Pi/2, 0)
	add(w, 1000, 0)
	corner(w-rad, h-rad, 0, 1)
	add(0, h, 1)
	corner(-w+rad, h-rad, math.Pi/2, 1)
	add(-w, 1000, 0)
	corner(-w+rad, rad, math.Pi, 0)
	add(-1000, 0, 0)
	return &Track{Pts: pts, Layers: layers, Laps: laps}
}

// EightTrack is a Lissajous figure eight (x = 160 m · sin t, y = 80 m · sin 2t) of 48 points with
// the closing duplicate point; the second pass over the crossing is a bridge.
func EightTrack(laps int64) *Track {
	var pts, layers []int64
	for i := 0; i <= 48; i++ {
		t := 2 * math.Pi * float64(i%48) / 48
		pts = append(pts, int64(math.Round(1600*math.Sin(t))), int64(math.Round(800*math.Sin(2*t))))
		var layer int64
		if i%48 >= 22 && i%48 <= 26 {
			layer = 1
		}
		layers = append(layers, layer)
	}
	return &Track{Pts: pts, Layers: layers, Laps: laps}
}

// withCps sets checkpoints every `every` dm from the measured line.
func withCps(t *Track, every int64) *Track {
	t.Cps = []int64{0}
	l, err := NewLine(&Track{Pts: t.Pts, Layers: t.Layers, Cps: []int64{0}, Laps: 1})
	if err != nil {
		panic(err)
	}
	for s := every; s < l.Len-every/2; s += every {
		t.Cps = append(t.Cps, s)
	}
	return t
}

// BaseConfig is the default tuning of Prompts/10 chapter 12 as module config.
func BaseConfig() obj {
	return obj{
		"field": 8, "offerS": 60, "gatherS": 30, "lightsS": 5, "finishWindowS": 45, "finishWindowPm": 250, "timeCapS": 600,
		"clockTolMs": 2000, "maxDms": 800, "graceS": 3, "gridRowDm": 80,
		"points":  []int64{10, 8, 6, 5, 4, 3, 2, 1},
		"license": []int64{0, 40, 120, 300, 700},
		"ai": obj{"sampleDm": 50, "laneDm": 25, "topDms": []int64{260, 300, 340, 380, 420},
			"latDms2": []int64{50, 60, 70, 85, 100}, "accDms2": []int64{30, 35, 40, 50, 60},
			"brakeDms2": []int64{60, 70, 80, 95, 110}, "paceSpreadPm": 60, "reactMs": []int64{150, 600},
			"slips": 2, "slipMs": []int64{300, 900}, "slipDm": 300},
		"derby": obj{"hp": 1000, "dvMin": 30, "dmgPerDms": 4, "sidePm": 1300, "wallPm": 700, "dmgRateS": 1,
			"aiHitsMax": 40, "aiHitMsPerDms": 20, "aiHitMaxMs": 3000},
	}
}

func cfg(t *Track, over obj) obj {
	c := BaseConfig()
	if t != nil {
		c["track"] = t
	}
	for k, v := range over {
		c[k] = v
	}
	return c
}

// lapCps are the cp actions of one person driving `laps` laps at a steady lapMs.
func lapCps(id string, ncp, laps, lapMs, t0 int64) []obj {
	var out []obj
	for lap := int64(0); lap < laps; lap++ {
		for c := int64(1); c <= ncp; c++ {
			cp := c % ncp
			ms := lap*lapMs + c*lapMs/ncp
			out = append(out, act("cp", "id", id, "lap", lap, "cp", cp, "ms", ms, "now", t0+ms+120))
		}
	}
	return out
}

func steps(as ...[]obj) []Step {
	var out []Step
	for _, g := range as {
		for _, a := range g {
			out = append(out, Step{Action: a})
		}
	}
	return out
}

func one(as ...obj) []obj { return as }

// Cases is the input of vectors/race.json; Record fills the states.
func Cases() *File {
	oval := withCps(OvalTrack(2), 1500)
	eight := withCps(EightTrack(3), 1200)
	ncpOval := int64(len(oval.Cps))
	const now0 = 1_000_000
	t0Solo := int64(now0 + 30_000)
	var aiQueries []obj
	for k := int64(0); k < 7; k++ {
		for _, ms := range []int64{-2000, 0, 400, 5000, 30000, 90000, 150000} {
			aiQueries = append(aiQueries, act("aiPos", "k", k, "ms", ms))
		}
	}
	f := &File{
		Module:      "race",
		SpecVersion: SpecVersion,
		Comment:     "specs/race.md v1, recorded by server/coop/cmd/coopvectors from internal/race (Go reference). Synthetic tracks: oval (rounded rectangle) and figure eight.",
		Cases: []Case{
			{
				Name: "track geometry: oval and checkpoints", Config: cfg(oval, nil), Seed: 1,
				Steps: steps(one(act("track"))),
			},
			{
				Name: "track geometry: figure eight with the closing duplicate point", Config: cfg(eight, nil), Seed: 1,
				Steps: steps(one(act("track"))),
			},
			{
				Name: "solo race against the computer on the oval, 2 laps", Config: cfg(oval, nil), Seed: 1,
				Steps: steps(
					one(
						act("announce", "id", "me", "track", 0, "laps", 2, "collisions", false, "fp", 77, "tier", 0, "seed", 12345, "now", now0, "alone", true),
						act("announce", "id", "me", "track", 1, "laps", 1, "collisions", false, "fp", 77, "tier", 0, "seed", 1, "now", now0+1000, "alone", true),
						act("ready", "id", "me", "now", now0+12_000),
						act("tick", "now", t0Solo-5000),
						act("tick", "now", t0Solo),
						act("cp", "id", "me", "lap", 0, "cp", 2, "ms", 1000, "now", t0Solo+1000),
					),
					one(aiQueries...),
					one(
						act("aiName", "k", 0, "adj", 32, "noun", 32),
						act("aiName", "k", 6, "adj", 32, "noun", 32),
					),
				),
			},
			{
				Name: "solo race: laps, standings and the result", Config: cfg(oval, nil), Seed: 1,
				Steps: steps(
					one(
						act("announce", "id", "me", "track", 0, "laps", 2, "collisions", false, "fp", 77, "tier", 1, "seed", 99, "now", now0, "alone", true),
						act("ready", "id", "me", "now", now0+20_000),
						act("tick", "now", t0Solo),
						act("standings", "now", t0Solo+1),
					),
					lapCps("me", ncpOval, 1, 80_000, t0Solo),
					one(
						act("standings", "now", t0Solo+80_500),
						act("standings", "now", t0Solo+80_500, "s", obj{"me": 300}),
					),
					lapCps("me", ncpOval, 2, 80_000, t0Solo)[ncpOval:],
					one(
						act("standings", "now", t0Solo+160_500),
						act("tick", "now", t0Solo+400_000),
						act("standings", "now", t0Solo+400_000),
						act("award", "place", 1, "finished", true, "pts", 35),
						act("award", "place", 4, "finished", true, "pts", 0),
						act("award", "place", 2, "finished", false, "pts", 700),
						act("tick", "now", t0Solo+645_000),
					),
				),
			},
			{
				Name: "room race on the server (no track): entries, grid, bounds, give up", Config: cfg(nil, obj{"ncp": 5, "lenDm": 20000}), Seed: 1,
				Steps: steps(one(
					act("announce", "id", "a1", "track", 2, "laps", 1, "collisions", false, "fp", 5, "tier", 3, "seed", 7, "now", 0, "alone", false),
					act("announce", "id", "b2", "track", 0, "laps", 1, "collisions", false, "fp", 5, "tier", 0, "seed", 8, "now", 1000, "alone", false),
					act("join", "id", "b2", "fp", 5, "tier", 0, "now", 2000),
					act("join", "id", "c3", "fp", 6, "tier", 1, "now", 2500),
					act("join", "id", "c3", "fp", 5, "tier", 1, "now", 3000),
					act("join", "id", "b2", "fp", 5, "tier", 0, "now", 3500),
					act("ready", "id", "c3", "now", 4000),
					act("ready", "id", "zz", "now", 4100),
					act("join", "id", "d4", "fp", 5, "tier", 4, "now", 5000),
					act("leave", "id", "d4", "why", "gaveup", "now", 6000),
					act("join", "id", "e5", "fp", 5, "tier", 2, "now", 7000),
					act("tick", "now", 60_000),
					act("join", "id", "f6", "fp", 5, "tier", 2, "now", 61_000),
					act("ready", "id", "a1", "now", 70_000),
					act("tick", "now", 85_000),
					act("tick", "now", 90_000),
					act("cp", "id", "a1", "lap", 0, "cp", 1, "ms", 9000, "now", 99_100),
					act("cp", "id", "a1", "lap", 0, "cp", 1, "ms", 9000, "now", 99_200),
					act("cp", "id", "b2", "lap", 0, "cp", 2, "ms", 9000, "now", 99_000),
					act("cp", "id", "c3", "lap", 0, "cp", 1, "ms", 9500, "now", 103_000),
					act("cp", "id", "e5", "lap", 0, "cp", 1, "ms", 9500, "now", 99_400),
					act("cp", "id", "a1", "lap", 0, "cp", 2, "ms", 12_000, "now", 102_000),
					act("cp", "id", "a1", "lap", 0, "cp", 3, "ms", 15_000, "now", 105_000),
					act("cp", "id", "a1", "lap", 0, "cp", 4, "ms", 18_000, "now", 108_000),
					act("cp", "id", "a1", "lap", 0, "cp", 0, "ms", 30_000, "now", 120_000),
					act("standings", "now", 120_000),
					act("leave", "id", "e5", "why", "away", "now", 121_000),
					act("tick", "now", 120_000+45_000),
					act("standings", "now", 165_000),
					act("announce", "id", "e5", "track", 0, "laps", 1, "collisions", false, "fp", 5, "tier", 0, "seed", 8, "now", 170_000, "alone", false),
					act("close"),
					act("announce", "id", "e5", "track", 1, "laps", 3, "collisions", true, "fp", 5, "tier", 0, "seed", 8, "now", 171_000, "alone", false),
					act("leave", "id", "e5", "why", "gaveup", "now", 172_000),
				)),
			},
			{
				Name: "too short lap and a full field", Config: cfg(nil, obj{"ncp": 2, "lenDm": 30000, "field": 3}), Seed: 1,
				Steps: steps(one(
					act("announce", "id", "a", "track", 0, "laps", 2, "collisions", false, "fp", 1, "tier", 0, "seed", 3, "now", 0, "alone", false),
					act("join", "id", "b", "fp", 1, "tier", 0, "now", 1),
					act("join", "id", "c", "fp", 1, "tier", 0, "now", 2),
					act("join", "id", "d", "fp", 1, "tier", 0, "now", 3),
					act("tick", "now", 90_000),
					act("cp", "id", "a", "lap", 0, "cp", 1, "ms", 5000, "now", 95_000),
					act("cp", "id", "a", "lap", 0, "cp", 0, "ms", 20_000, "now", 110_000),
					act("cp", "id", "b", "lap", 0, "cp", 1, "ms", 5000, "now", 95_000),
					act("cp", "id", "b", "lap", 0, "cp", 0, "ms", 50_000, "now", 140_000),
					act("cp", "id", "b", "lap", 1, "cp", 1, "ms", 60_000, "now", 150_000),
					act("cp", "id", "b", "lap", 1, "cp", 0, "ms", 90_000, "now", 180_000),
					act("standings", "now", 180_000),
					act("leave", "id", "c", "why", "gaveup", "now", 181_000),
					act("standings", "now", 181_000),
				)),
			},
			{
				Name: "derby on the figure eight: damage, wreck, takedowns, hits on the computer", Config: cfg(eight, nil), Seed: 1,
				Steps: steps(one(
					act("announce", "id", "p1", "track", 1, "laps", 3, "collisions", true, "fp", 9, "tier", 2, "seed", 4242, "now", 0, "alone", false),
					act("join", "id", "p2", "fp", 9, "tier", 4, "now", 1000),
					act("tick", "now", 90_000),
					act("damage", "id", "p1", "dv", 200, "kind", "car", "by", "p2", "now", 91_000),
					act("damage", "id", "p1", "dv", 100, "kind", "car", "by", "p2", "now", 95_000),
					act("damage", "id", "p1", "dv", 100, "kind", "side", "by", "p2", "now", 96_000),
					act("damage", "id", "p1", "dv", 100, "kind", "wall", "by", "", "now", 97_000),
					act("damage", "id", "p1", "dv", 20, "kind", "car", "by", "p2", "now", 97_500),
					act("damage", "id", "p1", "dv", 150, "kind", "side", "by", "p2", "now", 98_000),
					act("damage", "id", "p1", "dv", 150, "kind", "side", "by", "p2", "now", 98_500),
					act("hp", "id", "p2", "hp", 300, "now", 99_000),
					act("hp", "id", "p2", "hp", 400, "now", 99_500),
					act("hp", "id", "p2", "hp", 200, "now", 101_000),
					act("hp", "id", "p2", "hp", 450, "now", 101_000),
					act("hit", "k", 0, "ms", 2000, "dv", 300, "by", "p2", "now", 92_000),
					act("hit", "k", 0, "ms", 10_000, "dv", 80, "by", "p2", "now", 100_100),
					act("hit", "k", 0, "ms", 11_000, "dv", 60, "by", "p1", "now", 101_100),
					act("hit", "k", 1, "ms", 12_000, "dv", 150, "by", "p2", "now", 102_000),
					act("hit", "k", 1, "ms", 12_500, "dv", 200, "by", "p2", "now", 102_500),
					act("hit", "k", 9, "ms", 13_000, "dv", 150, "by", "p2", "now", 103_000),
					act("aiPos", "k", 0, "ms", 9000),
					act("aiPos", "k", 0, "ms", 12_000),
					act("aiPos", "k", 0, "ms", 20_000),
					act("aiPos", "k", 1, "ms", 11_000),
					act("aiPos", "k", 1, "ms", 30_000),
					act("aiPos", "k", 2, "ms", 30_000),
					act("standings", "now", 120_000),
				)),
			},
			{
				Name: "hit limit per computer driver", Config: cfg(eight, obj{"derby": obj{"hp": 1000, "dvMin": 30, "dmgPerDms": 4, "sidePm": 1300, "wallPm": 700, "dmgRateS": 1, "aiHitsMax": 2, "aiHitMsPerDms": 20, "aiHitMaxMs": 3000}}), Seed: 1,
				Steps: steps(one(
					act("announce", "id", "p1", "track", 1, "laps", 1, "collisions", true, "fp", 9, "tier", 0, "seed", 5, "now", 0, "alone", true),
					act("tick", "now", 30_000),
					act("hit", "k", 3, "ms", 5000, "dv", 50, "by", "p1", "now", 35_000),
					act("hit", "k", 3, "ms", 4000, "dv", 50, "by", "p1", "now", 35_500),
					act("hit", "k", 3, "ms", 6000, "dv", 50, "by", "p1", "now", 36_000),
					act("aiPos", "k", 3, "ms", 4000),
					act("aiPos", "k", 3, "ms", 7000),
					act("aiPos", "k", 3, "ms", 20_000),
					act("aiPos", "k", 4, "ms", 20_000),
				)),
			},
			{
				Name: "finish window (v2): alone there is none, the race waits for the person", Config: cfg(oval, nil), Seed: 1,
				Steps: steps(one(
					act("announce", "id", "me", "track", 0, "laps", 1, "collisions", false, "fp", 77, "tier", 0, "seed", 5, "now", now0, "alone", true),
					act("ready", "id", "me", "now", now0+10_000),
					act("tick", "now", t0Solo),
					act("aiPos", "k", 0, "ms", 500_000),
					act("tick", "now", t0Solo+500_000),
				), lapCps("me", ncpOval, 1, 510_000, t0Solo), one(
					act("standings", "now", t0Solo+510_200),
				)),
			},
			{
				Name: "finish window (v2): two people, the window grows with the winner's time", Config: cfg(nil, obj{"ncp": 2, "lenDm": 30000}), Seed: 1,
				Steps: steps(one(
					act("announce", "id", "a", "track", 0, "laps", 1, "collisions", false, "fp", 5, "tier", 0, "seed", 3, "now", 0, "alone", false),
					act("join", "id", "b", "fp", 5, "tier", 0, "now", 1000),
					act("tick", "now", 60_000),
					act("ready", "id", "a", "now", 70_000),
					act("ready", "id", "b", "now", 71_000),
					act("tick", "now", 90_000),
					act("cp", "id", "a", "lap", 0, "cp", 1, "ms", 150_000, "now", 240_100),
					act("cp", "id", "b", "lap", 0, "cp", 1, "ms", 200_000, "now", 290_100),
					act("cp", "id", "a", "lap", 0, "cp", 0, "ms", 300_000, "now", 390_100),
					act("tick", "now", 450_000),
					act("tick", "now", 464_999),
					act("tick", "now", 465_000),
					act("standings", "now", 465_000),
				)),
			},
			{
				Name: "levels 1 and 5 on the figure eight", Config: cfg(eight, nil), Seed: 1,
				Steps: steps(one(
					act("announce", "id", "x", "track", 1, "laps", 1, "collisions", false, "fp", 1, "tier", 0, "seed", 77, "now", 0, "alone", true),
					act("aiPos", "k", 0, "ms", 20_000),
					act("aiPos", "k", 0, "ms", 200_000),
					act("close"),
					act("announce", "id", "x", "track", 1, "laps", 1, "collisions", false, "fp", 1, "tier", 4, "seed", 77, "now", 0, "alone", true),
					act("aiPos", "k", 0, "ms", 20_000),
					act("aiPos", "k", 0, "ms", 200_000),
				)),
			},
		},
	}
	return f
}

// Record fills the states of every case from this package.
func Record(f *File) ([]byte, error) {
	for ci := range f.Cases {
		c := &f.Cases[ci]
		b, err := json.Marshal(c.Config)
		if err != nil {
			return nil, err
		}
		var cfgMap map[string]any
		if err := json.Unmarshal(b, &cfgMap); err != nil {
			return nil, err
		}
		c.Config = cfgMap
		acts := make([]map[string]any, len(c.Steps))
		for i := range c.Steps {
			b, _ := json.Marshal(c.Steps[i].Action)
			var a map[string]any
			if err := json.Unmarshal(b, &a); err != nil {
				return nil, err
			}
			c.Steps[i].Action = a
			acts[i] = a
		}
		states, err := Replay(c.Config, acts)
		if err != nil {
			return nil, fmt.Errorf("%s: %w", c.Name, err)
		}
		for i := range c.Steps {
			c.Steps[i].State = states[i]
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

// RepoFile walks up from dir to the repo root (parity.yaml) and returns vectors/race.json.
func RepoFile(dir string) (string, error) {
	for {
		if _, err := os.Stat(filepath.Join(dir, "parity.yaml")); err == nil {
			return filepath.Join(dir, "vectors", "race.json"), nil
		}
		p := filepath.Dir(dir)
		if p == dir {
			return "", fmt.Errorf("parity.yaml not found above %s", dir)
		}
		dir = p
	}
}
