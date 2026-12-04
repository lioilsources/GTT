package web

import (
	"encoding/json"
	"io"
	"log/slog"
	"net/http/httptest"
	"path/filepath"
	"strings"
	"testing"
	"time"

	"coop/internal/clock"
	"coop/internal/hub"
	"coop/internal/shared"
	"coop/internal/store"
)

func server(t *testing.T) *Server {
	st, err := store.Open(filepath.Join(t.TempDir(), "coop.db"))
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { st.Close() })
	log := slog.New(slog.NewTextHandler(io.Discard, nil))
	return &Server{Hub: hub.New(st, strings.NewReader(""), log), Clock: clock.NewFake(time.Date(2026, 11, 29, 0, 0, 0, 0, time.UTC)), Log: log}
}

// Handlers run on a recorder: no socket, no network.
func TestCitiesAndHealth(t *testing.T) {
	s := server(t)
	rec := httptest.NewRecorder()
	s.Handler().ServeHTTP(rec, httptest.NewRequest("GET", "/v1/cities", nil))
	var c hub.Cities
	if err := json.Unmarshal(rec.Body.Bytes(), &c); err != nil {
		t.Fatal(err)
	}
	known := false
	for _, x := range shared.Cities {
		known = known || x.ID == c.CityOfDay
	}
	if len(c.Cities) != len(shared.Cities) || !known || c.ServerMs != uint64(time.Date(2026, 11, 29, 0, 0, 0, 0, time.UTC).UnixMilli()) {
		t.Fatalf("%+v", c)
	}
	rec = httptest.NewRecorder()
	s.Handler().ServeHTTP(rec, httptest.NewRequest("GET", "/healthz", nil))
	if rec.Code != 200 || strings.TrimSpace(rec.Body.String()) != "ok" {
		t.Fatalf("healthz %d %q", rec.Code, rec.Body.String())
	}
	rec = httptest.NewRecorder()
	s.Handler().ServeHTTP(rec, httptest.NewRequest("GET", "/metrics", nil))
	if rec.Code != 404 {
		t.Errorf("/metrics must not be on the public handler: %d", rec.Code)
	}
	rec = httptest.NewRecorder()
	Metrics(s.Hub).ServeHTTP(rec, httptest.NewRequest("GET", "/metrics", nil))
	if !strings.Contains(rec.Body.String(), "coop_connections 0") || !strings.Contains(rec.Body.String(), `coop_dropped_total{reason="speed"} 0`) {
		t.Errorf("metrics: %s", rec.Body.String())
	}
}

func TestClientIP(t *testing.T) {
	r := httptest.NewRequest("GET", "/v1/ws", nil)
	r.RemoteAddr = "127.0.0.1:5555"
	r.Header.Set("CF-Connecting-IP", "203.0.113.7")
	if ip := ClientIP(r, "CF-Connecting-IP"); ip != "203.0.113.7" {
		t.Errorf("behind a local proxy: %s", ip)
	}
	if ip := ClientIP(r, ""); ip != "127.0.0.1" {
		t.Errorf("header not configured: %s", ip)
	}
	r.RemoteAddr = "172.18.0.3:5555" // cloudflared in compose
	if ip := ClientIP(r, "CF-Connecting-IP"); ip != "203.0.113.7" {
		t.Errorf("behind a proxy on the compose network: %s", ip)
	}
	r.RemoteAddr = "198.51.100.1:5555"
	if ip := ClientIP(r, "CF-Connecting-IP"); ip != "198.51.100.1" {
		t.Errorf("header from a remote peer must be ignored: %s", ip)
	}
}
