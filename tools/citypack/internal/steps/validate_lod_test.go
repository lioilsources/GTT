package steps

import (
	"os"
	"path/filepath"
	"strings"
	"testing"

	"citypack/internal/pb"
)

func writeLodTiles(t *testing.T, names ...string) string {
	t.Helper()
	dir := t.TempDir()
	if err := os.MkdirAll(filepath.Join(dir, "lod"), 0o755); err != nil {
		t.Fatal(err)
	}
	for _, n := range names {
		if err := os.WriteFile(filepath.Join(dir, "lod", n), []byte{1}, 0o644); err != nil {
			t.Fatal(err)
		}
	}
	return dir
}

func TestCheckLodFiles(t *testing.T) {
	listed := &pb.Manifest{Lods: []*pb.ChunkRef{{X: 0, Y: 0}, {X: -1, Y: 2}}}
	if err := checkLodFiles(writeLodTiles(t, "0_0.pb", "-1_2.pb"), listed); err != nil {
		t.Fatalf("matching tiles: %v", err)
	}
	if err := checkLodFiles(t.TempDir(), &pb.Manifest{}); err != nil {
		t.Fatalf("no terrain, no tiles: %v", err)
	}
	// Moscow 2447e29ddc84: `pack` rewrote the manifest without lods, the tiles stayed.
	err := checkLodFiles(writeLodTiles(t, "0_0.pb", "-1_2.pb"), &pb.Manifest{})
	if err == nil || !strings.Contains(err.Error(), "2 lod tiles not in manifest.lods") {
		t.Fatalf("stale manifest: %v", err)
	}
	err = checkLodFiles(writeLodTiles(t, "0_0.pb"), listed)
	if err == nil || !strings.Contains(err.Error(), "lod/-1_2.pb") {
		t.Fatalf("missing tile: %v", err)
	}
}
