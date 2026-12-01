// Package web puts the hub on HTTP: /v1/ws (one binary WebSocket per player, coder/websocket),
// /v1/cities, /healthz, and /metrics on a separate local listener (specs/coop.md "Spojení").
package web

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"log/slog"
	"net"
	"net/http"
	"runtime"
	"strings"
	"sync"
	"time"

	"github.com/coder/websocket"

	"coop/internal/clock"
	"coop/internal/hub"
	"coop/internal/pb"
	"coop/internal/shared"
)

// Server is the public HTTP side.
type Server struct {
	Hub   *hub.Hub
	Clock clock.Clock
	Log   *slog.Logger
	// IPHeader names the header with the client address set by a proxy in front (CF-Connecting-IP
	// behind cloudflared); it is trusted only from a loopback or private-network peer.
	IPHeader string
	// Origins are the allowed Origin host patterns of the web game (websocket.AcceptOptions).
	Origins []string
}

// Handler serves /v1/ws, /v1/cities and /healthz.
func (s *Server) Handler() http.Handler {
	mux := http.NewServeMux()
	mux.HandleFunc("GET /healthz", func(w http.ResponseWriter, _ *http.Request) {
		w.Header().Set("Content-Type", "text/plain")
		fmt.Fprintln(w, "ok")
	})
	mux.HandleFunc("GET /v1/cities", func(w http.ResponseWriter, _ *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.Header().Set("Access-Control-Allow-Origin", "*")
		w.Header().Set("Cache-Control", "max-age=10")
		_ = json.NewEncoder(w).Encode(s.Hub.Cities(s.Clock.Now()))
	})
	mux.HandleFunc("GET /v1/ws", s.ws)
	return mux
}

// ClientIP is the address counted for coop.max_conns_per_ip (never stored).
func ClientIP(r *http.Request, header string) string {
	host, _, err := net.SplitHostPort(r.RemoteAddr)
	if err != nil {
		host = r.RemoteAddr
	}
	if header != "" {
		if ip := net.ParseIP(host); ip != nil && (ip.IsLoopback() || ip.IsPrivate()) {
			if v := strings.TrimSpace(strings.Split(r.Header.Get(header), ",")[0]); v != "" {
				return v
			}
		}
	}
	return host
}

func (s *Server) ws(w http.ResponseWriter, r *http.Request) {
	c, err := websocket.Accept(w, r, &websocket.AcceptOptions{OriginPatterns: s.Origins})
	if err != nil {
		return // Accept has answered
	}
	c.SetReadLimit(4 * shared.MaxMsgBytes) // a little over the limit is dropped by the hub, far over closes
	ctx, cancel := context.WithCancel(r.Context())
	defer cancel()
	sink := newSink(ctx, c, cancel)
	go sink.run()
	sess, err := s.Hub.Open(ClientIP(r, s.IPHeader), sink, s.Clock.Now())
	if errors.Is(err, hub.ErrFull) {
		hub.Refuse(sink, pb.RefuseReason_REFUSE_FULL)
		<-sink.done
		return
	}
	defer func() {
		sess.Close(s.Clock.Now())
		sink.Close()
		<-sink.done
	}()
	timeout := shared.HelloTimeoutS * time.Second
	for {
		rctx, rcancel := context.WithTimeout(ctx, timeout)
		typ, b, err := c.Read(rctx)
		rcancel()
		if err != nil {
			return
		}
		timeout = shared.IdleTimeoutS * time.Second
		if typ != websocket.MessageBinary {
			s.Hub.Stats.Drops[hub.DropParse].Add(1)
			continue
		}
		sess.Handle(b, s.Clock.Now())
	}
}

// sink queues frames for one socket; a full queue means a slow client.
type sink struct {
	ctx    context.Context
	c      *websocket.Conn
	cancel context.CancelFunc
	mu     sync.Mutex
	ch     chan []byte
	closed bool
	done   chan struct{}
}

func newSink(ctx context.Context, c *websocket.Conn, cancel context.CancelFunc) *sink {
	return &sink{ctx: ctx, c: c, cancel: cancel, ch: make(chan []byte, 64), done: make(chan struct{})}
}

func (k *sink) Send(b []byte) bool {
	k.mu.Lock()
	defer k.mu.Unlock()
	if k.closed {
		return false
	}
	select {
	case k.ch <- b:
		return true
	default:
		return false
	}
}

// Close lets the queued frames go out (Refused) and then closes the socket.
func (k *sink) Close() {
	k.mu.Lock()
	defer k.mu.Unlock()
	if !k.closed {
		k.closed = true
		close(k.ch)
	}
}

func (k *sink) run() {
	defer close(k.done)
	defer k.cancel()
	for b := range k.ch {
		wctx, cancel := context.WithTimeout(k.ctx, 5*time.Second)
		err := k.c.Write(wctx, websocket.MessageBinary, b)
		cancel()
		if err != nil {
			k.Close()
			for range k.ch {
			}
			k.c.CloseNow()
			return
		}
	}
	k.c.Close(websocket.StatusNormalClosure, "")
}

// Metrics serves /metrics in the Prometheus text format; mount it on a local address only.
func Metrics(h *hub.Hub) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		var ms runtime.MemStats
		runtime.ReadMemStats(&ms)
		w.Header().Set("Content-Type", "text/plain; version=0.0.4")
		st := &h.Stats
		fmt.Fprintf(w, "coop_connections %d\ncoop_players %d\ncoop_rooms %d\ncoop_matches %d\n", st.Conns.Load(), st.Players.Load(), h.Rooms(), h.Matches())
		fmt.Fprintf(w, "coop_msgs_in_total %d\ncoop_bytes_in_total %d\ncoop_msgs_out_total %d\ncoop_bytes_out_total %d\n",
			st.MsgsIn.Load(), st.BytesIn.Load(), st.MsgsOut.Load(), st.BytesOut.Load())
		for i := range st.Drops {
			fmt.Fprintf(w, "coop_dropped_total{reason=%q} %d\n", hub.DropName(i), st.Drops[i].Load())
		}
		fmt.Fprintf(w, "go_goroutines %d\ngo_heap_alloc_bytes %d\ngo_sys_bytes %d\ngo_gc_total %d\n",
			runtime.NumGoroutine(), ms.HeapAlloc, ms.Sys, ms.NumGC)
	})
}
