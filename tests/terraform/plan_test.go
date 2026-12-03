package terraform_test

import (
	"bytes"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"testing"
)

func repoRoot(t *testing.T) string {
	t.Helper()
	wd, err := os.Getwd()
	if err != nil {
		t.Fatalf("failed to get working directory: %v", err)
	}
	return filepath.Clean(filepath.Join(wd, "..", ".."))
}

func runTerraform(t *testing.T, dir string, args ...string) string {
	t.Helper()
	cmd := exec.Command("terraform", args...)
	cmd.Dir = dir
	var out bytes.Buffer
	cmd.Stdout = &out
	cmd.Stderr = &out
	if err := cmd.Run(); err != nil {
		t.Fatalf("terraform %s in %s failed: %v\nOutput:\n%s",
			strings.Join(args, " "), dir, err, out.String())
	}
	return out.String()
}

func TestTerraformFormatAndValidateEnvironments(t *testing.T) {
	if _, err := exec.LookPath("terraform"); err != nil {
		t.Skip("terraform binary not installed in PATH")
	}

	root := repoRoot(t)

	// Verify repository-wide formatting
	runTerraform(t, root, "fmt", "-check", "-recursive", ".")

	envs := []string{"dev", "staging", "prod"}
	for _, env := range envs {
		env := env
		t.Run(env, func(t *testing.T) {
			envDir := filepath.Join(root, "environments", env)
			runTerraform(t, envDir, "init", "-backend=false", "-input=false")
			out := runTerraform(t, envDir, "validate")
			if !strings.Contains(out, "Success!") {
				t.Fatalf("unexpected validate output for %s: %s", env, out)
			}
		})
	}
}

func TestTerraformPlanWhenCredentialsPresent(t *testing.T) {
	if os.Getenv("RUN_TF_PLAN") != "1" {
		t.Skip("set RUN_TF_PLAN=1 with Azure/Cloudflare credentials to run live plan tests")
	}
	if _, err := exec.LookPath("terraform"); err != nil {
		t.Skip("terraform binary not installed in PATH")
	}

	root := repoRoot(t)
	envDir := filepath.Join(root, "environments", "dev")
	runTerraform(t, envDir, "init", "-backend=false", "-input=false")
	runTerraform(t, envDir, "plan", "-input=false", "-var-file=terraform.tfvars")
}
