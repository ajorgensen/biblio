package main

import (
	"log"
	"net/http"
	"time"

	"github.com/ajorgensen/biblio/internal/http/api"
	"github.com/ajorgensen/biblio/internal/http/web"
	"github.com/go-chi/chi/v5"
	"github.com/go-chi/chi/v5/middleware"
)

func main() {
	r := chi.NewRouter()
	r.Use(middleware.RequestID)
	r.Use(middleware.RealIP)
	r.Use(middleware.Logger)
	r.Use(middleware.Recoverer)
	r.Use(middleware.Timeout(60 * time.Second))

	r.Mount("/api/v1", api.Router())
	r.Mount("/", web.Router())

	port := ":3000"
	log.Printf("server started on %s", port)
	log.Fatal(http.ListenAndServe(port, r))
}
