package config

import (
	"os"
	"strings"
	"testing"
)

// The real content must load, and dropping a pipeline key must fail loudly.
func TestLoadRealContentAndStrictTuning(t *testing.T) {
	c, err := Load("../../../../content", "nyc")
	if err != nil {
		t.Fatal(err)
	}
	if c.Tuning.Roads.LanesByClass["primary"] == 0 || len(c.Tuning.Buildings.HeightBandsM) == 0 {
		t.Fatalf("tuning not read: %+v", c.Tuning)
	}
	src, err := os.ReadFile("../../../../content/tuning.yaml")
	if err != nil {
		t.Fatal(err)
	}
	var tu Tuning
	broken := strings.Replace(string(src), "  merge_gap_m: 0.5", "", 1)
	if err := readYAMLBytes([]byte(broken), &tu); err != nil {
		t.Fatal(err)
	}
	if tu.check() == nil {
		t.Fatal("missing buildings.merge_gap_m must be an error")
	}
}

// name_block: bad patterns fail at load; a match anywhere, in any case, drops the name.
func TestNameBlock(t *testing.T) {
	c := &City{NameBlock: []string{`khomeini`, `\bshahid\b`}}
	for name, want := range map[string]bool{
		"Emam Khomeini Street": true,
		"Shahid Beheshti St":   true,
		"Shahidi Lane":         false,
		"Azadi Street":         false,
		"":                     false,
	} {
		if got := c.NameBlocked(name); got != want {
			t.Errorf("NameBlocked(%q) = %v, want %v", name, got, want)
		}
	}
	if _, err := (&City{NameBlock: []string{`(`}}).nameBlockRE(); err == nil {
		t.Error("an invalid pattern must be an error")
	}
	if _, err := (&City{NameBlock: []string{``}}).nameBlockRE(); err == nil {
		t.Error("an empty pattern would block every name")
	}
	if (&City{}).NameBlocked("Emam Khomeini Street") {
		t.Error("no name_block blocks nothing")
	}
}

// name_replace: the whole name must match, it wins over name_block, and bad entries are errors.
func TestNameReplace(t *testing.T) {
	c := &City{NameBlock: []string{`taleqani`, `khomeini`}, NameReplace: []NameReplace{
		{Match: `taleqani( street)?`, Name: "Takht-e Jamshid Street"},
	}}
	for name, want := range map[string]string{
		"Taleqani":             "Takht-e Jamshid Street",
		"TALEQANI STREET":      "Takht-e Jamshid Street",
		"Taleqani Alley":       "",
		"Emam Khomeini Street": "",
		"Azadi Street":         "Azadi Street",
		"":                     "",
	} {
		if got := c.DisplayName(name); got != want {
			t.Errorf("DisplayName(%q) = %q, want %q", name, got, want)
		}
	}
	for _, r := range []NameReplace{
		{Match: `(`, Name: "Villa Street"},
		{Match: `a)|(b`, Name: "Villa Street"},
		{Match: ``, Name: "Villa Street"},
		{Match: `taleqani`, Name: " "},
		{Match: `taleqani`, Name: "Khomeini Street"},
	} {
		bad := &City{NameBlock: c.NameBlock, NameReplace: []NameReplace{r}}
		if bad.compileNameReplace() == nil {
			t.Errorf("name_replace %+v must be an error", r)
		}
	}
}

// Tehran's list (plans/M18_TEHERAN.md X7): political figures and events go, places, poets,
// kings and religious titles stay.
func TestTehranNameBlock(t *testing.T) {
	c, err := Load("../../../../content", "tehran")
	if err != nil {
		t.Fatal(err)
	}
	for _, n := range []string{"Emam Khomeini Street", "Enqelab-e Eslami Street", "Shahid Chamran Expressway",
		"Motahhari Street", "Taleqani", "Navvab-e Safavi Expressway", "Panzdah-e Khordad Street",
		"17th Shahrivar Street", "Jomhuriye Eslami Street", "Martyr Rasoul Zareh Street",
		"Shohada Daneshjoo Square", "Hakim Expressway", "Palestine Street",
		"Amir Abdullahian Street", "Fathi Shaghaghi Street", "Soleiman Khater Street", "Jahanara Street", "Jahan Ara",
		"Moayeri", "Dialameh Street", "Fakouri Street", "Yadollah Kalhor St.", "Sa'idi Highway"} {
		if !c.City.NameBlocked(n) {
			t.Errorf("%q must be hidden", n)
		}
	}
	for _, n := range []string{"Valiasr Street", "Azadi Street", "Ferdowsi Square", "Lalehzar", "Naser Khosro Street",
		"Karim Khan Zand Boulevard", "Shahidi", "Hemmatian", "Hasht Behesht Street", "Amir Kabir Street",
		"Keshavarz Boulevard", "Khordad Street", "Tir", "Saeedi", "Kalantari", "Pasteur St.", "Bisotoon Street",
		// back since 2026-12-12
		"Hafte Tir Square", "Sattar Khan Street", "Dr Fatemi St.", "Shariati Street", "Nelson Mandela Boulevard",
		"Gandhi Street", "North Gandi Street", "Patrice Lumumba Street", "Jenah Highway"} {
		if got := c.City.DisplayName(n); got != n {
			t.Errorf("%q must stay, shown as %q", n, got)
		}
	}
	for n, want := range map[string]string{
		"Taleqani":                      "Takht-e Jamshid Street",
		"Shahid Nasrullah Avenue":       "Vozara Street",
		"Shahid Ismail Haniyeh":         "Kakh Street",
		"Imam Khomeini Square":          "Toopkhaneh Square",
		"Bobby Sands St.":               "Churchill Street",
		"Shahid Chamran Expressway":     "Parkway Expressway",
		"Martyr Fayyazbakhsh St.":       "Varzesh Street",
		"Ahmad Gasir Avenue":            "Bokharest Street",
		"Shahid Ayatollah Raeisi St.":   "Pasteur St.",
		"Yahya Sinwar Street":           "Bisotoon Street",
		"soleiman khater (amir atabak)": "Amir Atabak Street",
		"Jahanara Street":               "Nadid Street",
		"Abbaspour Square":              "Tavanir Square",
		"Azodi":                         "Aban Street",
		"Qods":                          "Anatole France Street",
		"Jahan Ara":                     "", // another street
		"Fathi Shaghaghi Street":        "", // Fifth and Eighth, each for a part
		"Taleqani Alley":                "", // another street
		"Martyr Fayyazbakhsh Alley":     "",
		"Imam Khomeini":                 "",
		"Enqelab Street":                "", // Shah Reza
		"Shahid Modarres Expressway":    "", // Shahanshahi
		"Neauphle-Le-Château Street":    "", // Churchill and France, each for a part
		"Shahid Fatemi Street":          "", // martyr titles stay hidden
	} {
		if got := c.City.DisplayName(n); got != want {
			t.Errorf("DisplayName(%q) = %q, want %q", n, got, want)
		}
	}
}

// height_sources: Overture first, GHSL only as the fallback after it.
func TestHeightSources(t *testing.T) {
	for _, tc := range []struct {
		src      []string
		ok, ghsl bool
	}{
		{nil, true, false},
		{[]string{"overture"}, true, false},
		{[]string{"overture", "ghsl"}, true, true},
		{[]string{"ghsl"}, false, true},
		{[]string{"ghsl", "overture"}, false, true},
		{[]string{"overture", "nyc_footprints"}, false, false},
	} {
		c := &City{HeightSources: tc.src}
		if err := c.checkHeightSources(); (err == nil) != tc.ok {
			t.Errorf("%v: err %v, want ok %v", tc.src, err, tc.ok)
		}
		if c.UsesGHSL() != tc.ghsl {
			t.Errorf("%v: UsesGHSL %v", tc.src, c.UsesGHSL())
		}
	}
	c, err := Load("../../../../content", "mumbai")
	if err != nil {
		t.Fatal(err)
	}
	if !c.City.UsesGHSL() || c.Tuning.Buildings.GHSLMinM <= 0 || c.Tuning.Buildings.GHSLMaxM <= c.Tuning.Buildings.GHSLMinM {
		t.Fatalf("mumbai: GHSL off or bad clamp %+v", c.Tuning.Buildings)
	}
}
