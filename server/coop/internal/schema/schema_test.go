// Package schema tests the rules of server/coop/proto/coop.proto that specs/coop.md sets.
package schema

import (
	"testing"

	"google.golang.org/protobuf/reflect/protoreflect"

	"coop/internal/pb"
)

// bytesFields are the only bytes fields allowed, each with its fixed length (specs/coop.md).
var bytesFields = map[protoreflect.FullName]int{
	"coop.Hello.id":        16,
	"coop.Hello.key":       32,
	"coop.Join.party":      6,
	"coop.Block.id":        16,
	"coop.PeerJoin.id":     16,
	"coop.PartyCode.code":  6,
	"coop.Room.party":      6,
	"coop.Contact.id":      16,
	"coop.ContactOffer.id": 16,
	"coop.ContactInfo.id":  16,
	"coop.Best.id":         16, // protocol 3 (S3)
	"coop.Note.id":         16,
	"coop.Thank.id":        16,
	"coop.Trace.id":        16,
	"coop.Match.peer":      16, // protocol 4 (S4)
	"coop.RaceRacer.id":    16, // protocol 6 (races)
	"coop.RaceBest.id":     16,
}

// C4: no field of the protocol can carry text from a player. There is no string field at all,
// bytes only as listed ids and keys (the server checks their length), no maps, no Any.
func TestNoPlayerText(t *testing.T) {
	fd := pb.File_coop_proto
	msgs := fd.Messages()
	seen := map[protoreflect.FullName]bool{}
	for i := 0; i < msgs.Len(); i++ {
		m := msgs.Get(i)
		if m.FullName() == "google.protobuf.Any" {
			t.Errorf("Any is not allowed")
		}
		fs := m.Fields()
		for j := 0; j < fs.Len(); j++ {
			f := fs.Get(j)
			switch {
			case f.Kind() == protoreflect.StringKind:
				t.Errorf("%s is a string field: the protocol carries no text (C4)", f.FullName())
			case f.Kind() == protoreflect.BytesKind:
				if _, ok := bytesFields[f.FullName()]; !ok {
					t.Errorf("%s is a bytes field that is not a listed id or key (C4)", f.FullName())
				}
				seen[f.FullName()] = true
			case f.IsMap():
				t.Errorf("%s is a map", f.FullName())
			case f.Kind() == protoreflect.MessageKind && f.Message().ParentFile().Path() != fd.Path():
				t.Errorf("%s uses %s from another file", f.FullName(), f.Message().FullName())
			}
		}
	}
	for n := range bytesFields {
		if !seen[n] {
			t.Errorf("listed bytes field %s does not exist", n)
		}
	}
	if fd.Imports().Len() != 0 {
		t.Errorf("coop.proto imports %d files", fd.Imports().Len())
	}
}

// BytesLen is the fixed length of a listed bytes field (0 = not listed); the server uses it.
func TestBytesLenTable(t *testing.T) {
	for n, l := range bytesFields {
		if BytesLen(n) != l {
			t.Errorf("BytesLen(%s) = %d, want %d", n, BytesLen(n), l)
		}
	}
}
