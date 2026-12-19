// Command coopvectors records vectors/coop.json from the reference rules in internal/rules and
// internal/pb (specs/coop.md "Vektory") and vectors/race.json from internal/race (specs/race.md).
// Run from anywhere inside the repo: go run ./cmd/coopvectors
package main

import (
	"log/slog"
	"os"

	"coop/internal/race"
	"coop/internal/vectors"
)

func main() {
	wd, err := os.Getwd()
	if err != nil {
		fail(err)
	}
	path, err := vectors.RepoFile(wd)
	if err != nil {
		fail(err)
	}
	b, err := vectors.Record(vectors.Cases())
	if err != nil {
		fail(err)
	}
	if err := os.WriteFile(path, b, 0o644); err != nil {
		fail(err)
	}
	slog.Info("coopvectors", "file", path, "bytes", len(b))
	rpath, err := race.RepoFile(wd)
	if err != nil {
		fail(err)
	}
	rb, err := race.Record(race.Cases())
	if err != nil {
		fail(err)
	}
	if err := os.WriteFile(rpath, rb, 0o644); err != nil {
		fail(err)
	}
	slog.Info("coopvectors", "file", rpath, "bytes", len(rb))
}

func fail(err error) {
	slog.Error("coopvectors failed", "err", err)
	os.Exit(1)
}
