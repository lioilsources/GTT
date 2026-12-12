package bundles

import (
	"archive/tar"
	"bytes"
	"compress/gzip"
	"io"
	"os"
	"path/filepath"
	"slices"
	"testing"

	"metro/internal/repo"
)

func fixture(t *testing.T) string {
	t.Helper()
	root := t.TempDir()
	for p, s := range map[string]string{
		"metro.yaml":                           "bundle_cities: [nyc, tokyo, rio]\nfree_cities: [nyc]\nbundle_url: https://example.test/dl\n",
		"packs.lock":                           "packs:\n  tokyo: {version: abc}\n  rio: {version: def}\n",
		"build/packs/tokyo/.version":           "abc\n",
		"build/packs/tokyo/manifest.pb":        "m",
		"build/packs/tokyo/chunks/0_0.pb":      "c",
		"build/packs/rio/.version":             "old\n",
		"build/packs/rio/manifest.pb":          "m",
		"assets/npc/maya.png":                  "shared",
		"assets/npc/tokyo/maya.png":            "t",
		"assets/npc/tokyo/README.md":           "no",
		"assets/postcards/tokyo/tower.png":     "p",
		"assets/cities/tokyo/surface/road.png": "s",
		"assets/cities/tokyo/palette.png":      "no",
		"assets/radio/ja/i1.mp3":               "i",
		"assets/radio/ja/j01.mp3":              "j",
		"assets/radio/talk.json":               `{"cities":{"tokyo":{"intros":["radio/ja/i1.mp3"],"jokes":["radio/ja/j01.mp3"]}}}`,
	} {
		f := filepath.Join(root, p)
		if err := os.MkdirAll(filepath.Dir(f), 0o755); err != nil {
			t.Fatal(err)
		}
		if err := os.WriteFile(f, []byte(s), 0o644); err != nil {
			t.Fatal(err)
		}
	}
	return root
}

func TestFilesOfCity(t *testing.T) {
	files, err := Files(fixture(t), "tokyo")
	if err != nil {
		t.Fatal(err)
	}
	want := []string{
		"assets/cities/tokyo/surface/road.png", "assets/npc/tokyo/maya.png", "assets/postcards/tokyo/tower.png",
		"assets/radio/ja/i1.mp3", "assets/radio/ja/j01.mp3", "packs/tokyo/chunks/0_0.pb", "packs/tokyo/manifest.pb",
	}
	if got := sorted(files); !slices.Equal(got, want) {
		t.Errorf("files = %v", got)
	}
	tgz, err := Archive(files)
	if err != nil {
		t.Fatal(err)
	}
	zr, err := gzip.NewReader(bytes.NewReader(tgz))
	if err != nil {
		t.Fatal(err)
	}
	tr, names := tar.NewReader(zr), []string{}
	for {
		h, err := tr.Next()
		if err == io.EOF {
			break
		}
		if err != nil {
			t.Fatal(err)
		}
		names = append(names, h.Name)
	}
	if !slices.Equal(names, want) {
		t.Errorf("archive = %v", names)
	}
}

func TestStalePackIsRefused(t *testing.T) {
	if _, err := Files(fixture(t), "rio"); err == nil {
		t.Error("a pack other than the one in packs.lock must not be bundled")
	}
}

func TestContentHashFollowsContent(t *testing.T) {
	root := fixture(t)
	files, err := Files(root, "tokyo")
	if err != nil {
		t.Fatal(err)
	}
	a, _ := ContentHash(files)
	if err := os.WriteFile(filepath.Join(root, "assets/npc/tokyo/maya.png"), []byte("new"), 0o644); err != nil {
		t.Fatal(err)
	}
	b, _ := ContentHash(files)
	if a == b {
		t.Error("the hash must change with a file")
	}
}

func TestAppIndex(t *testing.T) {
	root := fixture(t)
	l := &Lock{Cities: map[string]Entry{"tokyo": {Version: "v1", Tag: "city-tokyo-v1", Asset: "a.tar.gz", SHA256: "s", Bytes: 7}}}
	if err := l.write(root); err != nil {
		t.Fatal(err)
	}
	idx, err := AppIndex(root)
	if err != nil {
		t.Fatal(err)
	}
	if !slices.Equal(idx.Free, []string{"nyc"}) || len(idx.Cities) != 1 {
		t.Errorf("index = %+v", idx)
	}
	if got := idx.Cities["tokyo"].URL; got != "https://example.test/dl/city-tokyo-v1/a.tar.gz" {
		t.Errorf("url = %s", got)
	}
	if idx.Sell {
		t.Error("cities are sold without sell_cities")
	}

	cfg := filepath.Join(root, repo.GuardConfig)
	b, err := os.ReadFile(cfg)
	if err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(cfg, append(b, "\nsell_cities: true\n"...), 0o644); err != nil {
		t.Fatal(err)
	}
	if _, err := AppIndex(root); err == nil {
		t.Error("sell_cities without a product prefix passed")
	}
	if err := os.WriteFile(cfg, append(b, "\nsell_cities: true\ncity_product_prefix: x.city.\n"...), 0o644); err != nil {
		t.Fatal(err)
	}
	if idx, err = AppIndex(root); err != nil || !idx.Sell || idx.ProductPrefix != "x.city." {
		t.Errorf("index = %+v, %v", idx, err)
	}
}
