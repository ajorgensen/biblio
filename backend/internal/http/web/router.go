package web

import (
	"fmt"
	"net/http"

	"github.com/go-chi/chi/v5"
)

func Router() http.Handler {
	r := chi.NewRouter()
	r.Get("/", handleIndex)
	return r
}

func handleIndex(w http.ResponseWriter, _ *http.Request) {
	fmt.Fprintln(w, "hello world")
}
