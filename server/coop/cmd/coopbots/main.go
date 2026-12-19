// Command coopbots drives N test players against a coop server over real WebSockets: each bot
// says Hello, joins a city, drives between spots or circles the meetup landmark, sends poses
// send_hz times a second and a template signal now and then. It prints what the bots sent and
// received (docs/coop.md "Měření"). With -s3 each bot also leaves a result, a sign and its trace
// (specs/coop.md v5); -at x,y makes them circle that point of the city (metres). S5 (v7): -park makes
// them stand around the meetup landmark (or -at), -shot makes bot 0 take the group photo once parked,
// -party <code> puts every bot in that crew and drives them in a line (a convoy for the crew week).
// Races (v8): -race makes bot 0 announce a race on track 0 of -city, the others enter it, stand on
// the grid and drive a circle as long as the lap, sending the checkpoints (8 people, 5 minutes).
// Use it only against a server you run yourself.
//
//	coopbots -url ws://127.0.0.1:8080/v1/ws -n 200 -d 10m -cluster 0.5
//	coopbots -url ws://127.0.0.1:8080/v1/ws -n 2 -d 50s -city 0 -s3 -at 120,-40
//	coopbots -url ws://127.0.0.1:8080/v1/ws -n 3 -d 90s -city 1 -park -shot -at 120,-40
//	coopbots -url ws://127.0.0.1:8080/v1/ws -n 2 -d 60s -city 1 -party ABCDEFGHIJ -at 120,-40
//	coopbots -url ws://127.0.0.1:8080/v1/ws -n 8 -d 5m -ramp 2s -city 0 -race
package main

import (
	"context"
	"encoding/json"
	"flag"
	"fmt"
	"log/slog"
	"net/http"
	"os"
	"strconv"
	"strings"
	"sync"
	"time"

	"github.com/coder/websocket"

	"coop/internal/bots"
	"coop/internal/rules"
	"coop/internal/shared"
)

// ws frame headers: server → client 2 B (payload < 126 B) or 4 B, client → server + 4 B mask.
func wsOverhead(n int, masked bool) int64 {
	h := 2
	if n >= 126 {
		h = 4
	}
	if masked {
		h += 4
	}
	return int64(h)
}

type result struct {
	Bots          int      `json:"bots"`
	Seconds       float64  `json:"seconds"`
	Connected     int      `json:"connected"`
	Refused       int      `json:"refused"`
	Errors        int      `json:"errors"`
	TxMsgs        int64    `json:"txMsgs"`
	RxMsgs        int64    `json:"rxMsgs"`
	TxBytes       int64    `json:"txBytes"`
	RxBytes       int64    `json:"rxBytes"`
	WireBytes     int64    `json:"wireBytes"`
	MBPerHourAvg  float64  `json:"mbPerHourAvg"`
	MBPerHourMax  float64  `json:"mbPerHourMax"`
	MBPerHourClus float64  `json:"mbPerHourClustered"`
	PeersSeenAvg  float64  `json:"peersSeenAvg"`
	PosesInPerS   float64  `json:"posesInPerBotPerS"`
	S3Results     int      `json:"s3Results,omitempty"`
	S3Notes       int      `json:"s3Notes,omitempty"`
	S3TraceParts  int      `json:"s3TraceParts,omitempty"`
	S5Shots       int      `json:"s5ShotsSent,omitempty"`
	S5ShotsIn     int      `json:"s5ShotsIn,omitempty"`
	S5PartyWeekDm uint64   `json:"s5PartyWeekDm,omitempty"`
	RaceField     int      `json:"raceField,omitempty"`
	RaceEnds      int      `json:"raceEnds,omitempty"`
	RaceFinished  int      `json:"raceFinished,omitempty"`
	RaceRefusals  int      `json:"raceRefusals,omitempty"`
	RaceSameOrder bool     `json:"raceSameOrder,omitempty"`
	RaceOrder     []uint32 `json:"raceOrder,omitempty"`
}

func main() {
	url := flag.String("url", "ws://127.0.0.1:8080/v1/ws", "server WebSocket URL")
	n := flag.Int("n", 200, "number of bots")
	d := flag.Duration("d", time.Minute, "how long to drive")
	cluster := flag.Float64("cluster", 0.5, "share of bots circling the meetup landmark")
	city := flag.Int("city", -1, "city index for every bot (-1 = round robin over all cities)")
	ipHeader := flag.String("ip-header", "CF-Connecting-IP", "header with a made-up client address per bot (the server trusts it from loopback when COOP_IP_HEADER is set)")
	seed := flag.Uint64("seed", 1, "bot seed")
	ramp := flag.Duration("ramp", 10*time.Second, "spread the connects over this time")
	s3 := flag.Bool("s3", false, "S3: each bot also leaves a result, a sign and a trace")
	at := flag.String("at", "", "x,y in metres of the city: bots circle this point")
	park := flag.Bool("park", false, "S5: bots stand around the meetup landmark (or -at) instead of driving")
	shot := flag.Bool("shot", false, "S5: with -park, bot 0 takes the group photo (MeetShot) once parked")
	party := flag.String("party", "", "S5: crew code (base32 from the invite link): every bot joins it and drives in a line")
	speed := flag.Float64("speed", 12, "S5: with -party, the common speed of the crew bots (m/s, below coop.max_speed_mps)")
	raceMode := flag.Bool("race", false, "v8: race mode, bot 0 announces a race and everyone drives it")
	laps := flag.Uint("laps", 2, "v8: with -race, laps of the race")
	flag.Parse()
	var partyBytes []byte
	if *party != "" {
		b, ok := rules.PartyBytes(*party, shared.PartyCodeBytes)
		if !ok {
			fmt.Fprintln(os.Stderr, "-party wants a crew code")
			os.Exit(2)
		}
		partyBytes = b
	}
	var atXY *[2]float64
	if *at != "" {
		p := strings.Split(*at, ",")
		if len(p) != 2 {
			fmt.Fprintln(os.Stderr, "-at wants x,y")
			os.Exit(2)
		}
		x, ex := strconv.ParseFloat(strings.TrimSpace(p[0]), 64)
		y, ey := strconv.ParseFloat(strings.TrimSpace(p[1]), 64)
		if ex != nil || ey != nil {
			fmt.Fprintln(os.Stderr, "-at wants x,y")
			os.Exit(2)
		}
		atXY = &[2]float64{x, y}
	}
	log := slog.New(slog.NewTextHandler(os.Stderr, nil))

	ctx, cancel := context.WithTimeout(context.Background(), *d+*ramp+5*time.Second)
	defer cancel()
	start := time.Now()
	stopAt := start.Add(*ramp + *d)
	all := make([]*bots.Bot, *n)
	wire := make([]int64, *n)
	var mu sync.Mutex
	errs := 0
	var wg sync.WaitGroup
	for i := 0; i < *n; i++ {
		c := *city
		if c < 0 {
			c = i % len(shared.Cities)
		}
		b := bots.New(*seed, i, c, int(float64(i+1)**cluster) > int(float64(i)**cluster)) // spread evenly
		b.S3, b.At = *s3, atXY
		b.Park, b.Shoot, b.Party, b.CrewSpeed = *park, *shot && i == 0, partyBytes, *speed
		if *raceMode {
			b.Race = &bots.RaceBot{Announce: i == 0, Laps: uint32(*laps)}
		}
		all[i] = b
		wg.Add(1)
		go func(i int, b *bots.Bot) {
			defer wg.Done()
			time.Sleep(time.Duration(int64(*ramp) * int64(i) / int64(*n)))
			if err := drive(ctx, *url, *ipHeader, i, b, stopAt, &wire[i]); err != nil {
				mu.Lock()
				errs++
				mu.Unlock()
				log.Warn("bot", "n", i, "err", err)
			}
		}(i, b)
	}
	wg.Wait()
	secs := time.Since(start).Seconds() - ramp.Seconds()/2
	r := result{Bots: *n, Seconds: secs, Errors: errs}
	var clusBytes, clusN float64
	for i, b := range all {
		if b.Joined {
			r.Connected++
		}
		if b.Refused != 0 {
			r.Refused++
		}
		r.TxMsgs += b.TxMsgs
		r.RxMsgs += b.RxMsgs
		r.TxBytes += b.TxBytes
		r.RxBytes += b.RxBytes
		w := b.TxBytes + b.RxBytes + wire[i]
		r.WireBytes += w
		mbh := float64(w) / secs * 3600 / 1e6
		r.MBPerHourMax = max(r.MBPerHourMax, mbh)
		if b.Cluster {
			clusBytes += mbh
			clusN++
		}
		r.PeersSeenAvg += float64(len(b.PeersSeen))
		if b.ResultSent {
			r.S3Results++
		}
		if b.NoteSent {
			r.S3Notes++
		}
		r.S3TraceParts += b.TraceParts
		if b.ShotSent {
			r.S5Shots++
		}
		r.S5ShotsIn += b.ShotsIn
		r.S5PartyWeekDm = max(r.S5PartyWeekDm, b.PartyWeekDm)
		r.PosesInPerS += float64(b.PosesIn)
		if rb := b.Race; rb != nil {
			r.RaceField = max(r.RaceField, rb.FieldSize)
			r.RaceEnds += rb.Ends
			r.RaceRefusals += rb.Refusals
			if rb.FinishMs > 0 {
				r.RaceFinished++
			}
			if i == 0 {
				r.RaceOrder, r.RaceSameOrder = rb.Order, rb.Ends == 1
			} else if fmt.Sprint(rb.Order) != fmt.Sprint(r.RaceOrder) {
				r.RaceSameOrder = false
			}
		}
	}
	r.MBPerHourAvg = float64(r.WireBytes) / float64(*n) / secs * 3600 / 1e6
	if clusN > 0 {
		r.MBPerHourClus = clusBytes / clusN
	}
	r.PeersSeenAvg /= float64(*n)
	r.PosesInPerS /= float64(*n) * secs
	out, _ := json.MarshalIndent(r, "", "  ")
	fmt.Println(string(out))
}

func drive(ctx context.Context, url, ipHeader string, i int, b *bots.Bot, stopAt time.Time, wire *int64) error {
	h := http.Header{}
	if ipHeader != "" {
		h.Set(ipHeader, fmt.Sprintf("10.%d.%d.%d", i>>16&255, i>>8&255, i&255))
	}
	c, _, err := websocket.Dial(ctx, url, &websocket.DialOptions{HTTPHeader: h})
	if err != nil {
		return fmt.Errorf("dial: %w", err)
	}
	defer c.CloseNow()
	var mu sync.Mutex
	send := func(f []byte) error {
		mu.Lock()
		*wire += wsOverhead(len(f), true)
		mu.Unlock()
		wctx, cancel := context.WithTimeout(ctx, 5*time.Second)
		defer cancel()
		return c.Write(wctx, websocket.MessageBinary, f)
	}
	go func() {
		for {
			_, f, err := c.Read(ctx)
			if err != nil {
				return
			}
			mu.Lock()
			*wire += wsOverhead(len(f), false)
			b.Receive(f)
			mu.Unlock()
		}
	}()
	for _, f := range b.Start() {
		if err := send(f); err != nil {
			return err
		}
	}
	dt := time.Second / shared.SendHz
	t := time.NewTicker(dt)
	defer t.Stop()
	lastPing := time.Now()
	for now := range t.C {
		if now.After(stopAt) {
			break
		}
		mu.Lock()
		frames := b.Step(now.UnixMilli(), dt.Seconds())
		if now.Sub(lastPing) >= shared.PingS*time.Second {
			frames = append(frames, b.Ping(now.UnixMilli()))
			lastPing = now
		}
		mu.Unlock()
		for _, f := range frames {
			if err := send(f); err != nil {
				return err
			}
		}
	}
	c.Close(websocket.StatusNormalClosure, "")
	return nil
}
