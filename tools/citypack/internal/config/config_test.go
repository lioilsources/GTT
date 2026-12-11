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

// Tehran's list (plans/M18_TEHERAN.md X7): political figures and events go, places, poets,
// kings and religious titles stay.
func TestTehranNameBlock(t *testing.T) {
	c, err := Load("../../../../content", "tehran")
	if err != nil {
		t.Fatal(err)
	}
	for _, n := range []string{"Emam Khomeini Street", "Enqelab-e Eslami Street", "Shahid Chamran Expressway",
		"Motahhari Street", "Taleqani", "Navvab-e Safavi Expressway", "Panzdah-e Khordad Street",
		"17th Shahrivar Street", "Hafte Tir Square", "Jomhuriye Eslami Street", "Martyr Rasoul Zareh Street",
		"Shohada Daneshjoo Square", "Hakim Expressway", "Palestine Street"} {
		if !c.City.NameBlocked(n) {
			t.Errorf("%q must be hidden", n)
		}
	}
	for _, n := range []string{"Valiasr Street", "Azadi Street", "Ferdowsi Square", "Lalehzar", "Naser Khosro Street",
		"Karim Khan Zand Boulevard", "Shahidi", "Hemmatian", "Hasht Behesht Street", "Amir Kabir Street",
		"Keshavarz Boulevard", "Khordad Street", "Tir"} {
		if c.City.NameBlocked(n) {
			t.Errorf("%q must stay", n)
		}
	}
}
