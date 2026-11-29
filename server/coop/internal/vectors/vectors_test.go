package vectors

import (
	"bytes"
	"encoding/hex"
	"os"
	"testing"

	"google.golang.org/protobuf/proto"

	"coop/internal/pb"
	"coop/internal/rules"
)

func repoVectors(t *testing.T) string {
	wd, err := os.Getwd()
	if err != nil {
		t.Fatal(err)
	}
	p, err := RepoFile(wd)
	if err != nil {
		t.Fatal(err)
	}
	return p
}

// Every committed state equals the reference answer.
func TestReplay(t *testing.T) {
	f, err := Load(repoVectors(t))
	if err != nil {
		t.Fatal(err)
	}
	if f.Module != "coop" || f.SpecVersion != SpecVersion {
		t.Fatalf("module %q specVersion %d", f.Module, f.SpecVersion)
	}
	n := 0
	for _, c := range f.Cases {
		for i, s := range c.Steps {
			got, err := Answer(c.Config, s.Action)
			if err != nil {
				t.Fatalf("%s step %d: %v", c.Name, i, err)
			}
			g, err := rules.Canonical(normalize(got))
			if err != nil {
				t.Fatal(err)
			}
			w, err := rules.Canonical(s.State)
			if err != nil {
				t.Fatal(err)
			}
			if !bytes.Equal(g, w) {
				t.Errorf("%s step %d:\n got %s\nwant %s", c.Name, i, g, w)
			}
			n++
		}
	}
	if n < 50 {
		t.Errorf("only %d steps", n)
	}
}

// The file is what cmd/coopvectors would write now (cases and rules did not drift).
func TestRecordedFileIsCurrent(t *testing.T) {
	want, err := Record(Cases())
	if err != nil {
		t.Fatal(err)
	}
	got, err := os.ReadFile(repoVectors(t))
	if err != nil {
		t.Fatal(err)
	}
	if !bytes.Equal(got, want) {
		t.Fatal("vectors/coop.json is stale: go run ./cmd/coopvectors")
	}
}

// Decoding the hex and encoding it again gives the same bytes (what a client checks both ways).
func TestEncodeRoundTrip(t *testing.T) {
	f, err := Load(repoVectors(t))
	if err != nil {
		t.Fatal(err)
	}
	for _, c := range f.Cases {
		for i, s := range c.Steps {
			if s.Action["op"] != "encode" {
				continue
			}
			b, err := hex.DecodeString(s.State.(map[string]any)["hex"].(string))
			if err != nil {
				t.Fatal(err)
			}
			var m proto.Message = &pb.ClientMsg{}
			if s.Action["dir"] == "server" {
				m = &pb.ServerMsg{}
			}
			if err := proto.Unmarshal(b, m); err != nil {
				t.Fatalf("%s step %d: %v", c.Name, i, err)
			}
			again, _ := proto.MarshalOptions{Deterministic: true}.Marshal(m)
			if !bytes.Equal(again, b) {
				t.Errorf("%s step %d: round trip %x != %x", c.Name, i, again, b)
			}
		}
	}
}

// normalize turns uint32 and int64 answers into int64 for Canonical.
func normalize(v any) any {
	switch x := v.(type) {
	case map[string]any:
		out := map[string]any{}
		for k, e := range x {
			out[k] = normalize(e)
		}
		return out
	case uint32:
		return int64(x)
	}
	return v
}
