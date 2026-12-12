// Package repo locates the monorepo root and its well-known paths.
package repo

import (
	"fmt"
	"os"
	"path/filepath"
)

// Root walks up from the working directory to the directory holding parity.yaml.
func Root() (string, error) {
	dir, err := os.Getwd()
	if err != nil {
		return "", err
	}
	for {
		if _, err := os.Stat(filepath.Join(dir, "parity.yaml")); err == nil {
			return dir, nil
		}
		parent := filepath.Dir(dir)
		if parent == dir {
			return "", fmt.Errorf("parity.yaml not found above the working directory; run metro inside the repo")
		}
		dir = parent
	}
}

// Well-known paths relative to the root.
const (
	Tuning        = "content/tuning.yaml"
	Cars          = "content/cars"
	CarShapes     = "content/car_shapes.yaml"
	Bench         = "content/bench"
	Quiz          = "content/quiz"
	Cities        = "content/cities"
	Catalog       = "content/minigames/catalog.yaml"
	NpcCharacters = "content/npc/characters.yaml"
	NpcSkits      = "content/npc/skits"
	I18n          = "i18n"
	Tokens        = "design/tokens.json"
	Schema        = "schema"
	Vectors       = "vectors"
	Scenarios     = "scenarios"
	Parity        = "parity.yaml"
	Assets        = "assets"
	Proto         = "tools/citypack/proto"
	ProtoGo       = "tools/citypack/internal/pb"
	CoopProto     = "server/coop/proto"
	CoopProtoGo   = "server/coop/internal/pb"
	CoopShared    = "server/coop/internal/shared"
	DartGen       = "packages/shared_gen"
	TSGen         = "web/src/gen"
	AppShared     = "app/assets/shared"
	WebShared     = "web/public/shared"
	Packs         = "build/packs"
	PacksLock     = "packs.lock"
	BundlesLock   = "city_bundles.lock"
	GuardConfig   = "metro.yaml"
)
