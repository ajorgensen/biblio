package web

import (
	"net/http"
	"net/http/httptest"
	"testing"
)

func TestRouterIndex(t *testing.T) {
	req := httptest.NewRequest(http.MethodGet, "/", nil)
	rec := httptest.NewRecorder()

	Router().ServeHTTP(rec, req)

	if rec.Code != http.StatusOK {
		t.Fatalf("expected status %d, got %d", http.StatusOK, rec.Code)
	}

	if got := rec.Body.String(); got != "hello world\n" {
		t.Fatalf("expected body %q, got %q", "hello world\n", got)
	}
}
