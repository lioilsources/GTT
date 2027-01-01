package gen

import (
	"encoding/json"
	"fmt"
	"go/format"
	"math"
	"os"
	"path/filepath"
	"regexp"
	"sort"
	"strconv"
	"strings"

	"gopkg.in/yaml.v3"

	"metro/internal/repo"
)

// earthR is the radius of the local projection (tools/citypack/internal/geo, specs/citypack.md).
const earthR = 6371008.8

// Coop writes the Go package server/coop reads instead of content files and city packs
// (specs/coop.md "Seznamy"): the tuning block `coop`, cities in CityId order with the area box,
// landmarks, meetup candidates, spots and districts, minigames, cars and the name word counts.
func Coop(o *Output, outDir string) error {
	var b strings.Builder
	b.WriteString(Header("//", repo.Tuning+" (coop), "+repo.Cities+", "+repo.Catalog+", "+repo.Cars+", "+repo.I18n+"/"+TemplateLocale+".json"))
	b.WriteString("\n// Package shared is the shared layer as seen by server/coop (specs/coop.md).\npackage shared\n")

	if err := coopTuning(o, &b); err != nil {
		return err
	}
	cities, err := cityOrder(o.Root)
	if err != nil {
		return err
	}
	b.WriteString("\n// Cities in CityId order; Join.city and the vectors index this list.\nvar Cities = []City{\n")
	for _, id := range cities {
		if err := coopCity(o.Root, id, &b); err != nil {
			return fmt.Errorf("coop %s: %w", id, err)
		}
	}
	b.WriteString("}\n")

	mg, err := catalogIDs(o.Root)
	if err != nil {
		return err
	}
	fmt.Fprintf(&b, "\n// Minigames in catalog order (Pose.minigame).\nvar Minigames = %s\n", goStrings(mg))
	tm, err := catalogTargetMin(o.Root)
	if err != nil {
		return err
	}
	fmt.Fprintf(&b, "\n// Catalog target_min per minigame in catalog order (Result.ms bound, specs/coop.md v5).\nvar MinigameTargetMin = %#v\n", tm)
	cars, err := filepath.Glob(filepath.Join(o.Root, repo.Cars, "*.json"))
	if err != nil {
		return err
	}
	carIDs := make([]string, len(cars))
	for i, c := range cars {
		carIDs[i] = strings.TrimSuffix(filepath.Base(c), ".json")
	}
	sort.Strings(carIDs)
	fmt.Fprintf(&b, "\n// Cars in CarId order (Look.car).\nvar Cars = %s\n", goStrings(carIDs))

	adj, noun, err := nameWords(filepath.Join(o.Root, repo.I18n, TemplateLocale+".json"))
	if err != nil {
		return err
	}
	fmt.Fprintf(&b, "\n// Name word counts: i18n coopAdj_0…coopAdj_%d and coopNoun_0…coopNoun_%d.\nconst (\n\tNameAdjectives = %d\n\tNameNouns      = %d\n)\n", adj-1, noun-1, adj, noun)

	b.WriteString(`
// City is one city of the shared layer, in decimetres of its local projection.
type City struct {
	ID                         string
	OriginLat, OriginLon       float64
	MinXDm, MinYDm, MaxXDm, MaxYDm int32 // box around content/cities/<id>/area.geojson
	Landmarks                  []Place // landmarks.yaml order (THING_LANDMARK)
	Meet                       []int   // indices into Landmarks of the hero landmarks (meetup candidates)
	Spots                      []Spot  // spots.yaml order (THING_SPOT)
	Districts                  []string // districts.yaml order (THING_DISTRICT)
	Races                      []string // races.yaml ids in file order (Prompts/10 4.3); nil without races
	RaceKinds                  []string // races.yaml kind per race (short, eight, grand): the RaceLenM band
}

// Place is an id with a position.
type Place struct {
	ID         string
	XDm, YDm   int32
}

// Spot is a spot of spots.yaml; Minigame is -1 when the spot has none.
type Spot struct {
	ID       string
	Kind     string
	Minigame int
	XDm, YDm int32
}
`)
	src, err := formatGo(b.String())
	if err != nil {
		return err
	}
	o.Own(outDir)
	o.Add(filepath.Join(outDir, "shared.go"), src)
	return nil
}

func coopTuning(o *Output, b *strings.Builder) error {
	root, err := readOrdered(filepath.Join(o.Root, repo.Tuning))
	if err != nil {
		return err
	}
	block := func(name string) *yaml.Node {
		for i := 0; i+1 < len(root.Content); i += 2 {
			if root.Content[i].Value == name && root.Content[i+1].Kind == yaml.MappingNode {
				return root.Content[i+1]
			}
		}
		return nil
	}
	cb := block("coop")
	if cb == nil {
		return fmt.Errorf("%s: no coop block", repo.Tuning)
	}
	b.WriteString("\n// Tuning block coop of content/tuning.yaml.\nconst (\n")
	var lists strings.Builder
	if err := tuningConsts(cb, "coop", "", true, b, &lists); err != nil {
		return err
	}
	b.WriteString(")\n")
	b.WriteString(lists.String())
	// The race block (specs/coop.md v8 "Závody"): scalars as Race<Key>, race.derby as RaceDerby<Key>,
	// race.len_m as RaceLenM; the computer drivers (race.ai) and number lists stay client-side.
	rb := block("race")
	if rb == nil {
		return nil
	}
	b.WriteString("\n// Tuning block race of content/tuning.yaml (the server part, specs/coop.md v8).\nconst (\n")
	lists.Reset()
	if err := tuningConsts(rb, "race", "Race", false, b, &lists); err != nil {
		return err
	}
	for i := 0; i+1 < len(rb.Content); i += 2 {
		if k, v := rb.Content[i], rb.Content[i+1]; k.Value == "derby" && v.Kind == yaml.MappingNode {
			if err := tuningConsts(v, "race.derby", "RaceDerby", false, b, &lists); err != nil {
				return err
			}
		}
	}
	b.WriteString(")\n")
	b.WriteString(lists.String())
	for i := 0; i+1 < len(rb.Content); i += 2 {
		k, v := rb.Content[i], rb.Content[i+1]
		if k.Value != "len_m" || v.Kind != yaml.MappingNode {
			continue
		}
		b.WriteString("\n// RaceLenM: race.len_m, the lap length band of each track kind in metres.\nvar RaceLenM = map[string][2]float64{\n")
		for j := 0; j+1 < len(v.Content); j += 2 {
			band := v.Content[j+1]
			if band.Kind != yaml.SequenceNode || len(band.Content) != 2 {
				return fmt.Errorf("%s: race.len_m.%s: two numbers", repo.Tuning, v.Content[j].Value)
			}
			fmt.Fprintf(b, "\t%q: {%s, %s},\n", v.Content[j].Value, band.Content[0].Value, band.Content[1].Value)
		}
		b.WriteString("}\n")
	}
	return nil
}

// tuningConsts writes the scalars of a tuning block as Go constants named prefix+Pascal(key) and
// lists of words as []string variables. strict: anything else is an error, else it is skipped.
func tuningConsts(block *yaml.Node, path, prefix string, strict bool, b, lists *strings.Builder) error {
	for i := 0; i+1 < len(block.Content); i += 2 {
		k, v := block.Content[i], block.Content[i+1]
		name := prefix + Pascal(k.Value)
		if v.Kind == yaml.SequenceNode {
			// Lists of numbers (people_badges) are client-side only; lists of words (table_games,
			// specs/coop.md v6) go to the server as []string.
			words := make([]string, 0, len(v.Content))
			for _, x := range v.Content {
				if x.Kind != yaml.ScalarNode || x.Tag != "!!str" {
					words = nil
					break
				}
				words = append(words, x.Value)
			}
			if words != nil {
				fmt.Fprintf(lists, "\n// %s: %s.%s.\nvar %s = %s\n", name, path, k.Value, name, goStrings(words))
			}
			continue
		}
		if v.Kind != yaml.ScalarNode {
			if strict {
				return fmt.Errorf("%s: %s.%s: server/coop takes scalars and lists only", repo.Tuning, path, k.Value)
			}
			continue
		}
		var lit string
		switch v.Tag {
		case "!!int", "!!bool":
			lit = v.Value
		case "!!float":
			f, err := strconv.ParseFloat(v.Value, 64)
			if err != nil {
				return err
			}
			lit = strconv.FormatFloat(f, 'f', -1, 64)
			if !strings.Contains(lit, ".") {
				lit += ".0"
			}
		case "!!str":
			lit = strconv.Quote(v.Value)
		default:
			return fmt.Errorf("%s: %s.%s: unsupported %s", repo.Tuning, path, k.Value, v.Tag)
		}
		if doc := comment(k, v); doc != "" {
			for _, l := range strings.Split(doc, "\n") {
				b.WriteString("\t// " + l + "\n")
			}
		}
		fmt.Fprintf(b, "\t%s = %s\n", name, lit)
	}
	return nil
}

func coopCity(root, id string, b *strings.Builder) error {
	dir := filepath.Join(root, repo.Cities, id)
	var city struct {
		Origin struct{ Lat, Lon float64 } `yaml:"origin"`
		Area   string                     `yaml:"area"`
	}
	if err := readYAML(filepath.Join(dir, "city.yaml"), &city); err != nil {
		return err
	}
	cos0 := math.Cos(city.Origin.Lat * math.Pi / 180)
	dm := func(lon, lat float64) (int32, int32) {
		x := (lon - city.Origin.Lon) * math.Pi / 180 * cos0 * earthR
		y := (lat - city.Origin.Lat) * math.Pi / 180 * earthR
		return int32(math.Round(x * 10)), int32(math.Round(y * 10))
	}
	area := city.Area
	if area == "" {
		area = "area.geojson"
	}
	minX, minY, maxX, maxY := int32(math.MaxInt32), int32(math.MaxInt32), int32(math.MinInt32), int32(math.MinInt32)
	// A city with arteries (specs/citypack.md "Tepny") is driven in its whole frame.
	files := []string{area}
	if _, err := os.Stat(filepath.Join(dir, "frame.geojson")); err == nil {
		files = append(files, "frame.geojson")
	}
	for _, area := range files {
		ab, err := os.ReadFile(filepath.Join(dir, area))
		if err != nil {
			return err
		}
		var gj struct {
			Features []struct {
				Geometry struct {
					Type        string          `json:"type"`
					Coordinates json.RawMessage `json:"coordinates"`
				} `json:"geometry"`
			} `json:"features"`
		}
		if err := json.Unmarshal(ab, &gj); err != nil {
			return fmt.Errorf("%s: %w", area, err)
		}
		for _, f := range gj.Features {
			var pts [][]float64
			switch f.Geometry.Type {
			case "Polygon":
				var rings [][][]float64
				if err := json.Unmarshal(f.Geometry.Coordinates, &rings); err != nil {
					return err
				}
				for _, r := range rings {
					pts = append(pts, r...)
				}
			case "MultiPolygon":
				var polys [][][][]float64
				if err := json.Unmarshal(f.Geometry.Coordinates, &polys); err != nil {
					return err
				}
				for _, p := range polys {
					for _, r := range p {
						pts = append(pts, r...)
					}
				}
			default:
				return fmt.Errorf("%s: geometry %s", area, f.Geometry.Type)
			}
			for _, p := range pts {
				x, y := dm(p[0], p[1])
				minX, minY, maxX, maxY = min(minX, x), min(minY, y), max(maxX, x), max(maxY, y)
			}
		}
	}
	if minX > maxX {
		return fmt.Errorf("%s: no coordinates", area)
	}

	var lm struct {
		Landmarks []struct {
			ID   string  `yaml:"id"`
			Lat  float64 `yaml:"lat"`
			Lon  float64 `yaml:"lon"`
			Hero bool    `yaml:"hero"`
		} `yaml:"landmarks"`
	}
	if err := readYAML(filepath.Join(dir, "landmarks.yaml"), &lm); err != nil {
		return err
	}
	var sp struct {
		Spots []struct {
			ID, Kind, Minigame string
			Lat, Lon           float64
		} `yaml:"spots"`
	}
	if err := readYAML(filepath.Join(dir, "spots.yaml"), &sp); err != nil {
		return err
	}
	var ds struct {
		Districts []struct {
			Name string `yaml:"name"`
		} `yaml:"districts"`
	}
	if err := readYAML(filepath.Join(dir, "districts.yaml"), &ds); err != nil {
		return err
	}
	mg, err := catalogIDs(root)
	if err != nil {
		return err
	}
	mgIndex := map[string]int{}
	for i, m := range mg {
		mgIndex[m] = i
	}

	fmt.Fprintf(b, "\t{\n\t\tID: %q, OriginLat: %s, OriginLon: %s,\n", id, fstr(city.Origin.Lat), fstr(city.Origin.Lon))
	fmt.Fprintf(b, "\t\tMinXDm: %d, MinYDm: %d, MaxXDm: %d, MaxYDm: %d,\n", minX, minY, maxX, maxY)
	b.WriteString("\t\tLandmarks: []Place{\n")
	var meet []string
	for i, l := range lm.Landmarks {
		x, y := dm(l.Lon, l.Lat)
		fmt.Fprintf(b, "\t\t\t{ID: %q, XDm: %d, YDm: %d},\n", l.ID, x, y)
		if l.Hero {
			meet = append(meet, strconv.Itoa(i))
		}
	}
	b.WriteString("\t\t},\n")
	fmt.Fprintf(b, "\t\tMeet: []int{%s},\n", strings.Join(meet, ", "))
	b.WriteString("\t\tSpots: []Spot{\n")
	for _, s := range sp.Spots {
		x, y := dm(s.Lon, s.Lat)
		m := -1
		if s.Minigame != "" {
			i, ok := mgIndex[s.Minigame]
			if !ok {
				return fmt.Errorf("spots.yaml: %s: unknown minigame %s", s.ID, s.Minigame)
			}
			m = i
		}
		fmt.Fprintf(b, "\t\t\t{ID: %q, Kind: %q, Minigame: %d, XDm: %d, YDm: %d},\n", s.ID, s.Kind, m, x, y)
	}
	b.WriteString("\t\t},\n")
	names := make([]string, len(ds.Districts))
	for i, d := range ds.Districts {
		names[i] = d.Name
	}
	fmt.Fprintf(b, "\t\tDistricts: %s,\n", goStrings(names))
	var rf struct {
		Races []struct {
			ID   string `yaml:"id"`
			Kind string `yaml:"kind"`
		} `yaml:"races"`
	}
	if _, err := os.Stat(filepath.Join(dir, "races.yaml")); err == nil {
		if err := readYAML(filepath.Join(dir, "races.yaml"), &rf); err != nil {
			return err
		}
	}
	if len(rf.Races) > 0 {
		ids := make([]string, len(rf.Races))
		kinds := make([]string, len(rf.Races))
		for i, r := range rf.Races {
			ids[i], kinds[i] = r.ID, r.Kind
		}
		fmt.Fprintf(b, "\t\tRaces: %s,\n\t\tRaceKinds: %s,\n", goStrings(ids), goStrings(kinds))
	}
	b.WriteString("\t},\n")
	return nil
}

var nameKeyRe = regexp.MustCompile(`^coop(Adj|Noun)_([0-9]+)$`)

// nameWords counts coopAdj_<i> and coopNoun_<i>; the indices must run 0..n-1 without gaps.
func nameWords(path string) (int, int, error) {
	msgs, err := readLocale(path)
	if err != nil {
		return 0, 0, err
	}
	seen := map[string]map[int]bool{"Adj": {}, "Noun": {}}
	for _, m := range msgs {
		if g := nameKeyRe.FindStringSubmatch(m.key); g != nil {
			i, _ := strconv.Atoi(g[2])
			seen[g[1]][i] = true
		}
	}
	for kind, s := range seen {
		if len(s) == 0 {
			return 0, 0, fmt.Errorf("i18n: no coop%s_<i> keys", kind)
		}
		for i := 0; i < len(s); i++ {
			if !s[i] {
				return 0, 0, fmt.Errorf("i18n: coop%s_%d missing (indices must run 0..%d)", kind, i, len(s)-1)
			}
		}
	}
	return len(seen["Adj"]), len(seen["Noun"]), nil
}

func catalogIDs(root string) ([]string, error) {
	var cat struct {
		Minigames []struct {
			ID string `yaml:"id"`
		} `yaml:"minigames"`
	}
	if err := readYAML(filepath.Join(root, repo.Catalog), &cat); err != nil {
		return nil, err
	}
	ids := make([]string, len(cat.Minigames))
	for i, m := range cat.Minigames {
		ids[i] = m.ID
	}
	return ids, nil
}

// catalogTargetMin lists target_min of the catalog in catalog order.
func catalogTargetMin(root string) ([]int, error) {
	var cat struct {
		Minigames []struct {
			TargetMin int `yaml:"target_min"`
		} `yaml:"minigames"`
	}
	if err := readYAML(filepath.Join(root, repo.Catalog), &cat); err != nil {
		return nil, err
	}
	out := make([]int, len(cat.Minigames))
	for i, m := range cat.Minigames {
		out[i] = m.TargetMin
	}
	return out, nil
}

func readYAML(path string, v any) error {
	b, err := os.ReadFile(path)
	if err != nil {
		return err
	}
	if err := yaml.Unmarshal(b, v); err != nil {
		return fmt.Errorf("%s: %w", path, err)
	}
	return nil
}

func goStrings(ss []string) string {
	q := make([]string, len(ss))
	for i, s := range ss {
		q[i] = strconv.Quote(s)
	}
	return "[]string{" + strings.Join(q, ", ") + "}"
}

func fstr(f float64) string { return strconv.FormatFloat(f, 'f', -1, 64) }

func formatGo(src string) ([]byte, error) {
	b, err := format.Source([]byte(src))
	if err != nil {
		return nil, fmt.Errorf("coop: generated Go does not parse: %w", err)
	}
	return b, nil
}

// cityOrder is the CityId order of Ids: metro.yaml bundle_cities first, the rest by id.
func cityOrder(root string) ([]string, error) {
	dirs, err := os.ReadDir(filepath.Join(root, repo.Cities))
	if err != nil {
		return nil, err
	}
	var ids []string
	for _, d := range dirs {
		if _, err := os.Stat(filepath.Join(root, repo.Cities, d.Name(), "city.yaml")); err == nil {
			ids = append(ids, d.Name())
		}
	}
	var guard struct {
		BundleCities []string `yaml:"bundle_cities"`
	}
	if b, err := os.ReadFile(filepath.Join(root, repo.GuardConfig)); err == nil {
		if err := yaml.Unmarshal(b, &guard); err != nil {
			return nil, fmt.Errorf("metro.yaml: %w", err)
		}
	}
	rank := map[string]int{}
	for i, c := range guard.BundleCities {
		rank[c] = i + 1
	}
	sort.SliceStable(ids, func(i, j int) bool {
		ri, rj := rank[ids[i]], rank[ids[j]]
		if ri == 0 || rj == 0 {
			if ri != rj {
				return ri != 0
			}
			return ids[i] < ids[j]
		}
		return ri < rj
	})
	return ids, nil
}
