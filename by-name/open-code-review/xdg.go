package ocrhome

import (
	"fmt"
	"os"
	"path/filepath"
)

// xdgDir keeps OCR_HOME as a single-directory override, else $env/opencodereview.
func xdgDir(env, fallback string) (string, error) {
	if os.Getenv("OCR_HOME") != "" {
		return Dir()
	}
	base := os.Getenv(env)
	if base == "" {
		home, err := os.UserHomeDir()
		if err != nil {
			return "", fmt.Errorf("resolve user home: %w", err)
		}
		base = filepath.Join(home, fallback)
	}
	return filepath.Join(base, "opencodereview"), nil
}

func ConfigDir() (string, error) { return xdgDir("XDG_CONFIG_HOME", ".config") }
func DataDir() (string, error)   { return xdgDir("XDG_DATA_HOME", ".local/share") }
func StateDir() (string, error)  { return xdgDir("XDG_STATE_HOME", ".local/state") }
