// Package bundles makes the downloadable city bundles of the app (specs/cities.md v5
// "Balíčky měst v aplikaci"): everything of a city that is not free (map pack, NPC portraits,
// postcards, surface maps, radio clips) in one tar.gz, uploaded as a GitHub Release asset and
// pinned in city_bundles.lock. File names are relative to app/assets/shared/.
package bundles

import (
	"archive/tar"
	"bytes"
	"compress/gzip"
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"fmt"
	"io/fs"
	"log/slog"
	"os"
	"os/exec"
	"path"
	"path/filepath"
	"slices"
	"sort"
	"strings"

	"gopkg.in/yaml.v3"

	"metro/internal/repo"
)

// Config is the part of metro.yaml about cities.
type Config struct {
	BundleCities []string `yaml:"bundle_cities"`
	FreeCities   []string `yaml:"free_cities"`
	BundleURL    string   `yaml:"bundle_url"`
	// ProductPrefix + city id is the store product; SellCities turns the purchases on.
	ProductPrefix string `yaml:"city_product_prefix"`
	SellCities    bool   `yaml:"sell_cities"`
}

// Entry is one city in city_bundles.lock and in the app's content/city_bundles.json.
type Entry struct {
	Version string `yaml:"version" json:"version"` // first 12 hex digits of the content hash
	Content string `yaml:"content" json:"-"`       // hash of the file list, see ContentHash
	Tag     string `yaml:"tag" json:"-"`
	Asset   string `yaml:"asset" json:"-"`
	SHA256  string `yaml:"sha256" json:"sha256"` // of the tar.gz
	Bytes   int64  `yaml:"bytes" json:"bytes"`   // of the tar.gz
	URL     string `yaml:"-" json:"url"`
}

type Lock struct {
	Cities map[string]Entry `yaml:"cities"`
}

// Index is what the app reads: the cities inside the app and where the others are.
type Index struct {
	Free []string `json:"free"`
	// Sell: the other cities are bought in the store, as product ProductPrefix + city id.
	Sell          bool             `json:"sell"`
	ProductPrefix string           `json:"productPrefix"`
	Cities        map[string]Entry `json:"cities"`
}

const lockHeader = "# Written by `metro bundles publish`; `metro sync` gives it to the app. Do not edit by hand.\n"

func LoadConfig(root string) (Config, error) {
	var c Config
	b, err := os.ReadFile(filepath.Join(root, repo.GuardConfig))
	if err != nil {
		return c, err
	}
	if err := yaml.Unmarshal(b, &c); err != nil {
		return c, fmt.Errorf("%s: %w", repo.GuardConfig, err)
	}
	for _, f := range c.FreeCities {
		if !slices.Contains(c.BundleCities, f) {
			return c, fmt.Errorf("%s: free city %s is not in bundle_cities", repo.GuardConfig, f)
		}
	}
	return c, nil
}

// Paid lists the cities that are not inside the app, in bundle_cities order.
func (c Config) Paid() []string {
	var out []string
	for _, b := range c.BundleCities {
		if !slices.Contains(c.FreeCities, b) {
			out = append(out, b)
		}
	}
	return out
}

func ReadLock(root string) (*Lock, error) {
	l := &Lock{}
	b, err := os.ReadFile(filepath.Join(root, repo.BundlesLock))
	if err != nil && !os.IsNotExist(err) {
		return nil, err
	}
	if err := yaml.Unmarshal(b, l); err != nil {
		return nil, fmt.Errorf("%s: %w", repo.BundlesLock, err)
	}
	if l.Cities == nil {
		l.Cities = map[string]Entry{}
	}
	return l, nil
}

func (l *Lock) write(root string) error {
	b, err := yaml.Marshal(l)
	if err != nil {
		return err
	}
	return os.WriteFile(filepath.Join(root, repo.BundlesLock), append([]byte(lockHeader), b...), 0o644)
}

// AppIndex is the content of the app's content/city_bundles.json.
func AppIndex(root string) (Index, error) {
	c, err := LoadConfig(root)
	if err != nil {
		return Index{}, err
	}
	l, err := ReadLock(root)
	if err != nil {
		return Index{}, err
	}
	if c.SellCities && c.ProductPrefix == "" {
		return Index{}, fmt.Errorf("metro.yaml: sell_cities needs city_product_prefix")
	}
	idx := Index{Free: c.FreeCities, Sell: c.SellCities, ProductPrefix: c.ProductPrefix, Cities: map[string]Entry{}}
	for _, city := range c.Paid() {
		if e, ok := l.Cities[city]; ok {
			e.URL = strings.TrimSuffix(c.BundleURL, "/") + "/" + e.Tag + "/" + e.Asset
			idx.Cities[city] = e
		}
	}
	return idx, nil
}

// Files maps names inside the bundle to files on disk. The pack must be the one of packs.lock
// (`citypack pull`), otherwise the bundle would not match what the web plays.
func Files(root, city string) (map[string]string, error) {
	out := map[string]string{}
	add := func(dir, prefix string, required bool) error {
		base := filepath.Join(root, dir)
		if _, err := os.Stat(base); os.IsNotExist(err) && !required {
			return nil
		}
		return filepath.WalkDir(base, func(p string, e fs.DirEntry, err error) error {
			if err != nil || e.IsDir() || strings.HasPrefix(e.Name(), ".") || strings.EqualFold(e.Name(), "README.md") {
				return err
			}
			rel, _ := filepath.Rel(base, p)
			out[path.Join(prefix, filepath.ToSlash(rel))] = p
			return nil
		})
	}
	if err := checkPack(root, city); err != nil {
		return nil, err
	}
	if err := add(filepath.Join(repo.Packs, city), "packs/"+city, true); err != nil {
		return nil, err
	}
	for _, d := range []string{"npc/" + city, "postcards/" + city, "cities/" + city + "/surface", "cities/" + city + "/facade"} {
		if err := add(filepath.Join(repo.Assets, d), "assets/"+d, false); err != nil {
			return nil, err
		}
	}
	clips, err := radioClips(root, city)
	if err != nil {
		return nil, err
	}
	for _, c := range clips {
		out["assets/"+c] = filepath.Join(root, repo.Assets, filepath.FromSlash(c))
	}
	return out, nil
}

func checkPack(root, city string) error {
	var lock struct {
		Packs map[string]struct {
			Version string `yaml:"version"`
		} `yaml:"packs"`
	}
	b, err := os.ReadFile(filepath.Join(root, repo.PacksLock))
	if err != nil {
		return err
	}
	if err := yaml.Unmarshal(b, &lock); err != nil {
		return fmt.Errorf("%s: %w", repo.PacksLock, err)
	}
	want := lock.Packs[city].Version
	got, _ := os.ReadFile(filepath.Join(root, repo.Packs, city, ".version"))
	if g := strings.TrimSpace(string(got)); want == "" || g != want {
		return fmt.Errorf("pack %s is %q, packs.lock says %q: run `citypack pull %s`", city, g, want, city)
	}
	return nil
}

// radioClips are the host breaks of a city (assets/radio/talk.json); the first cities keep them
// in language folders. A city without its own station has none.
func radioClips(root, city string) ([]string, error) {
	b, err := os.ReadFile(filepath.Join(root, repo.Assets, "radio", "talk.json"))
	if os.IsNotExist(err) {
		return nil, nil
	}
	if err != nil {
		return nil, err
	}
	var t struct {
		Cities map[string]struct {
			Intros []string `json:"intros"`
			Jokes  []string `json:"jokes"`
		} `json:"cities"`
	}
	if err := json.Unmarshal(b, &t); err != nil {
		return nil, fmt.Errorf("talk.json: %w", err)
	}
	c := t.Cities[city]
	return append(slices.Clone(c.Intros), c.Jokes...), nil
}

// ContentHash identifies a bundle by its file names and contents, so it does not depend on the
// compressor of the Go version that made the archive.
func ContentHash(files map[string]string) (string, error) {
	h := sha256.New()
	for _, n := range sorted(files) {
		b, err := os.ReadFile(files[n])
		if err != nil {
			return "", err
		}
		s := sha256.Sum256(b)
		fmt.Fprintf(h, "%s %s\n", hex.EncodeToString(s[:]), n)
	}
	return hex.EncodeToString(h.Sum(nil)), nil
}

// Archive writes the files as tar.gz (sorted names, no times or owners).
func Archive(files map[string]string) ([]byte, error) {
	var buf bytes.Buffer
	zw, _ := gzip.NewWriterLevel(&buf, gzip.BestCompression)
	tw := tar.NewWriter(zw)
	for _, n := range sorted(files) {
		b, err := os.ReadFile(files[n])
		if err != nil {
			return nil, err
		}
		if err := tw.WriteHeader(&tar.Header{Name: n, Mode: 0o644, Size: int64(len(b)), Format: tar.FormatUSTAR}); err != nil {
			return nil, err
		}
		if _, err := tw.Write(b); err != nil {
			return nil, err
		}
	}
	if err := tw.Close(); err != nil {
		return nil, err
	}
	if err := zw.Close(); err != nil {
		return nil, err
	}
	return buf.Bytes(), nil
}

func sorted(files map[string]string) []string {
	names := make([]string, 0, len(files))
	for n := range files {
		names = append(names, n)
	}
	sort.Strings(names)
	return names
}

// Publish uploads the bundles whose content changed and pins them. No cities = all.
func Publish(root string, cities []string) error {
	cfg, err := LoadConfig(root)
	if err != nil {
		return err
	}
	lock, err := ReadLock(root)
	if err != nil {
		return err
	}
	if len(cities) == 0 {
		cities = cfg.Paid()
	}
	for _, city := range cities {
		if !slices.Contains(cfg.Paid(), city) {
			return fmt.Errorf("%s is not a downloadable city", city)
		}
		files, err := Files(root, city)
		if err != nil {
			return err
		}
		sum, err := ContentHash(files)
		if err != nil {
			return err
		}
		if lock.Cities[city].Content == sum {
			slog.Info("bundle unchanged", "city", city, "version", sum[:12])
			continue
		}
		tgz, err := Archive(files)
		if err != nil {
			return err
		}
		s := sha256.Sum256(tgz)
		ver := sum[:12]
		e := Entry{
			Version: ver, Content: sum, Tag: "city-" + city + "-" + ver, Asset: "city-" + city + "-" + ver + ".tar.gz",
			SHA256: hex.EncodeToString(s[:]), Bytes: int64(len(tgz)),
		}
		if err := upload(city, e, tgz); err != nil {
			return err
		}
		lock.Cities[city] = e
		// After every city: an interrupted run keeps what is already uploaded.
		if err := lock.write(root); err != nil {
			return err
		}
		slog.Info("bundle published", "city", city, "version", ver, "files", len(files), "MB", fmt.Sprintf("%.1f", float64(e.Bytes)/1e6))
	}
	return nil
}

func upload(city string, e Entry, tgz []byte) error {
	tmp, err := os.MkdirTemp("", "city-bundle-*")
	if err != nil {
		return err
	}
	defer os.RemoveAll(tmp)
	file := filepath.Join(tmp, e.Asset)
	if err := os.WriteFile(file, tgz, 0o644); err != nil {
		return err
	}
	notes := "City bundle of the app: " + city + ". Map © OpenStreetMap contributors (ODbL), Overture Maps Foundation."
	cmd := exec.Command("gh", "release", "create", e.Tag, file, "--title", "City "+city+" "+e.Version, "--notes", notes, "--latest=false")
	cmd.Stdout, cmd.Stderr = os.Stderr, os.Stderr
	if err := cmd.Run(); err != nil {
		return fmt.Errorf("gh release create %s: %w", e.Tag, err)
	}
	return nil
}

// Check lists the downloadable cities whose lock entry is missing or stale.
func Check(root string) ([]string, error) {
	cfg, err := LoadConfig(root)
	if err != nil {
		return nil, err
	}
	lock, err := ReadLock(root)
	if err != nil {
		return nil, err
	}
	var bad []string
	for _, city := range cfg.Paid() {
		files, err := Files(root, city)
		if err != nil {
			return nil, err
		}
		sum, err := ContentHash(files)
		if err != nil {
			return nil, err
		}
		if lock.Cities[city].Content != sum {
			bad = append(bad, city)
		}
	}
	return bad, nil
}
