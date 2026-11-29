// Package schema holds the limits of coop.proto that the server enforces (specs/coop.md).
package schema

import "google.golang.org/protobuf/reflect/protoreflect"

// BytesLen is the fixed length of a bytes field of coop.proto; 0 for any other field.
func BytesLen(n protoreflect.FullName) int {
	switch n {
	case "coop.Hello.id", "coop.Block.id", "coop.PeerJoin.id":
		return 16
	case "coop.Hello.key":
		return 32
	case "coop.Join.party", "coop.PartyCode.code":
		return 6
	}
	return 0
}
