// Command coop is the Spolu server (specs/coop.md, docs/coop.md). Configuration comes from the
// environment only (deploy/.env.example); no address, tunnel or token lives in the repo.
//
//	COOP_ADDR          public listener, default :8080 (/v1/ws, /v1/cities, /healthz)
//	COOP_METRICS_ADDR  local listener for /metrics, default 127.0.0.1:9090 ("" = off)
//	COOP_DB            SQLite file, default coop.db
//	COOP_IP_HEADER     client address header of a proxy on this machine (CF-Connecting-IP)
//	COOP_ORIGINS       comma-separated Origin host patterns of the web game
//	COOP_LOG           debug | info (default) | warn
//
// `coop -healthz` checks a running server on COOP_ADDR and exits 0 or 1 (container health check).
package main

import (
	"context"
	"crypto/rand"
	"errors"
	"log/slog"
	"net/http"
	"os"
	"os/signal"
	"strings"
	"syscall"
	"time"

	"coop/internal/clock"
	"coop/internal/hub"
	"coop/internal/shared"
	"coop/internal/store"
	"coop/internal/web"
)

func env(k, def string) string {
	if v, ok := os.LookupEnv(k); ok {
		return v
	}
	return def
}

func main() {
	if len(os.Args) == 2 && os.Args[1] == "-healthz" {
		os.Exit(healthz())
	}
	level := slog.LevelInfo
	_ = level.UnmarshalText([]byte(env("COOP_LOG", "info")))
	log := slog.New(slog.NewJSONHandler(os.Stdout, &slog.HandlerOptions{Level: level}))
	if err := run(log); err != nil {
		log.Error("coop failed", "err", err)
		os.Exit(1)
	}
}

// healthz is the container health check (distroless has no curl).
func healthz() int {
	addr := env("COOP_ADDR", ":8080")
	if strings.HasPrefix(addr, ":") {
		addr = "127.0.0.1" + addr
	}
	c := http.Client{Timeout: 2 * time.Second}
	r, err := c.Get("http://" + addr + "/healthz")
	if err != nil {
		return 1
	}
	r.Body.Close()
	if r.StatusCode != http.StatusOK {
		return 1
	}
	return 0
}

func run(log *slog.Logger) error {
	st, err := store.Open(env("COOP_DB", "coop.db"))
	if err != nil {
		return err
	}
	defer st.Close()
	clk := clock.Real{}
	h := hub.New(st, rand.Reader, log)
	var origins []string
	for _, o := range strings.Split(env("COOP_ORIGINS", ""), ",") {
		if o = strings.TrimSpace(o); o != "" {
			origins = append(origins, o)
		}
	}
	srv := &web.Server{Hub: h, Clock: clk, Log: log, IPHeader: env("COOP_IP_HEADER", ""), Origins: origins}

	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()

	go func() {
		t := time.NewTicker(time.Second / shared.SendHz)
		defer t.Stop()
		for {
			select {
			case <-ctx.Done():
				return
			case <-t.C:
				h.Tick(clk.Now())
			}
		}
	}()
	go func() {
		t := time.NewTicker(time.Hour)
		defer t.Stop()
		for {
			if n, err := st.Purge(clk.Now()); err != nil {
				log.Error("purge", "err", err)
			} else if n > 0 {
				log.Info("purge", "rows", n)
			}
			select {
			case <-ctx.Done():
				return
			case <-t.C:
			}
		}
	}()

	pub := &http.Server{Addr: env("COOP_ADDR", ":8080"), Handler: srv.Handler(), ReadHeaderTimeout: 10 * time.Second}
	errc := make(chan error, 2)
	go func() { errc <- pub.ListenAndServe() }()
	var met *http.Server
	if a := env("COOP_METRICS_ADDR", "127.0.0.1:9090"); a != "" {
		mux := http.NewServeMux()
		mux.Handle("GET /metrics", web.Metrics(h))
		met = &http.Server{Addr: a, Handler: mux, ReadHeaderTimeout: 10 * time.Second}
		go func() { errc <- met.ListenAndServe() }()
	}
	log.Info("coop up", "addr", pub.Addr, "protocol", shared.Protocol, "cities", len(shared.Cities))

	select {
	case <-ctx.Done():
	case err := <-errc:
		if !errors.Is(err, http.ErrServerClosed) {
			return err
		}
	}
	sctx, cancel := context.WithTimeout(context.Background(), 5*time.Second)
	defer cancel()
	if met != nil {
		_ = met.Shutdown(sctx)
	}
	err = pub.Shutdown(sctx)
	h.Flush() // S5: crew weeks not yet written
	log.Info("coop down")
	return err
}
