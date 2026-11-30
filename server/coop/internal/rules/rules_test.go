package rules

import (
	"slices"
	"testing"
)

// Reference values of specs/prng.md (same as packages/rules_core and web/src/rules/prng.ts).
func TestPrngReference(t *testing.T) {
	r := NewPrng(1)
	var got []uint32
	for i := 0; i < 5; i++ {
		got = append(got, r.NextU32())
	}
	if !slices.Equal(got, []uint32{270369, 67634689, 2647435461, 307599695, 2398689233}) {
		t.Errorf("nextU32: %v", got)
	}
	a := []int{0, 1, 2, 3, 4, 5, 6, 7, 8, 9}
	if s := NewPrng(1).Shuffle(a); !slices.Equal(s, []int{3, 1, 0, 2, 6, 7, 8, 5, 4, 9}) {
		t.Errorf("shuffle: %v", s)
	}
	d := NewPrng(42)
	var dice []int
	for i := 0; i < 8; i++ {
		dice = append(dice, d.NextInt(6)+1)
	}
	if !slices.Equal(dice, []int{1, 5, 4, 3, 1, 1, 1, 5}) {
		t.Errorf("dice: %v", dice)
	}
}

func TestFnv1a32(t *testing.T) {
	for in, want := range map[string]uint32{"": 2166136261, "a": 0xe40c292c, "foobar": 0xbf9cf968} {
		if got := Fnv1a32([]byte(in)); got != want {
			t.Errorf("fnv1a32(%q) = %#x, want %#x", in, got, want)
		}
	}
}

// Every candidate comes once per block and no landmark repeats from one hour to the next.
func TestMeetNoRepeat(t *testing.T) {
	for _, n := range []int{3, 4, 20, 34} {
		prev := -1
		for h := int64(490000); h < 490000+int64(n)*50; h++ {
			p := MeetPick("prague", h, n)
			if p == prev {
				t.Fatalf("n=%d hour %d repeats %d", n, h, p)
			}
			prev = p
		}
		for b := int64(24000); b < 24050; b++ {
			o := slices.Clone(MeetOrder("nyc", b, n))
			slices.Sort(o)
			for i, v := range o {
				if v != i {
					t.Fatalf("n=%d block %d is not a permutation", n, b)
				}
			}
		}
	}
}

func TestCityOfDayRotates(t *testing.T) {
	for d := int64(0); d < 12; d++ {
		if got := CityOfDay(d*86400+3600, 4); got != int(d%4) {
			t.Errorf("day %d: %d", d, got)
		}
	}
}

func TestCanonicalRejectsFractions(t *testing.T) {
	if _, err := Canonical(map[string]any{"x": 1.5}); err == nil {
		t.Error("1.5 must be rejected (P0 states hold integers only)")
	}
}

func TestTraceRoundTrip(t *testing.T) {
	in := []TraceSample{{0, 10, -20, 1020, 0}, {5, 40, -19, 4, 0}, {10, 71, -21, 0, 1}, {60, 71, -21, 512, -1}, {61, -300, 400, 1023, -1}}
	x, y, h, l, d := EncodeTrace(in)
	out, ok := DecodeTrace(x, y, h, l, d)
	if !ok || len(out) != len(in) {
		t.Fatalf("decode: %v %v", ok, out)
	}
	for i := range in {
		if in[i] != out[i] {
			t.Errorf("sample %d: %v, want %v", i, out[i], in[i])
		}
	}
	for i := 3; i < len(d); i += TraceStride {
		if d[i] < -512 || d[i] > 511 {
			t.Errorf("dheading %d out of -512..511", d[i])
		}
	}
	if _, ok := DecodeTrace(0, 0, 0, 0, []int32{1, 2}); ok {
		t.Errorf("a short tail decodes")
	}
	if !Beats(Score{Stars: 1, Score: 5, Ms: 9}, Score{Stars: 1, Score: 5, Ms: 10}) || Beats(Score{Stars: 1}, Score{Stars: 1}) {
		t.Errorf("beats")
	}
}
