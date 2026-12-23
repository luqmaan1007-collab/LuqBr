package main

import (
	"encoding/json"
	"os"
	"path/filepath"
	"strings"
	"testing"
)

func TestBuildHorrorWebCreatesThreeDProject(t *testing.T) {
	root := t.TempDir()
	source := filepath.Join(root, "game.eng")
	program := `use Web
use Game
use Graphics3D
window "Test Horror"
canvas 800 600
game first person horror
fog #10151b
speed 4
spawn 0 1.7 5
model ghost "https://example.com/ghost.glb" 0 0 -8 2
shard 1 1 -4
exit 0 0 -12
objective "Find the light."
`
	if err := os.WriteFile(source, []byte(program), 0644); err != nil { t.Fatal(err) }
	out := filepath.Join(root, "site")
	if err := buildHorrorWeb(source, out); err != nil { t.Fatal(err) }
	for _, name := range []string{"index.html", "package.json", "src/main.js", "src/game.json", "src/horror.js"} {
		if info, err := os.Stat(filepath.Join(out, name)); err != nil || info.Size() == 0 { t.Fatalf("expected generated file %s: %v", name, err) }
	}
	raw, err := os.ReadFile(filepath.Join(out, "src/game.json")); if err != nil { t.Fatal(err) }
	var cfg horrorConfig
	if err := json.Unmarshal(raw, &cfg); err != nil { t.Fatal(err) }
	if cfg.Title != "Test Horror" || len(cfg.Models) != 1 || len(cfg.Shards) != 1 { t.Fatalf("unexpected generated config: %+v", cfg) }
	js, err := os.ReadFile(filepath.Join(out, "src/horror.js")); if err != nil { t.Fatal(err) }
	if !strings.Contains(string(js), "GLTFLoader") || !strings.Contains(string(js), "PointerLock") && !strings.Contains(string(js), "requestPointerLock") { t.Fatal("generated runtime is missing the 3D model loader or first-person controls") }
}

func TestHorrorWebRejectsNonHTTPSModelURL(t *testing.T) {
	root := t.TempDir()
	source := filepath.Join(root, "bad.eng")
	program := `game first person horror
model ghost "javascript:alert(1)" 0 0 -4 1
shard 0 1 -2
`
	if err := os.WriteFile(source, []byte(program), 0644); err != nil { t.Fatal(err) }
	err := buildHorrorWeb(source, filepath.Join(root, "site"))
	if err == nil || !strings.Contains(err.Error(), "model URL") { t.Fatalf("expected model URL validation error, got %v", err) }
}
