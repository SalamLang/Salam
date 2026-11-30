package main

import (
	"bytes"
	"context"
	"log"
	"net/http"
	"os"
	"os/exec"
	"path/filepath"
	"strconv"
	"strings"
	"sync"
	"time"
)

const errInternalError = "internal_error"

func runSalam(ctx context.Context, req runRequest, timeout time.Duration, reqID string) (runResponse, int) {
	jobDir, err := os.MkdirTemp(workRoot, "job-*")
	if err != nil {
		// #nosec G706 -- strconv.Quote escapes newlines/control chars, preventing log injection.
		log.Printf("run error id=%s stage=mkdir_temp error=%s", reqID, strconv.Quote(err.Error()))
		return runResponse{OK: false, Error: errInternalError, Message: "could not allocate work dir"}, http.StatusInternalServerError
	}
	defer os.RemoveAll(jobDir)

	srcPath := filepath.Join(jobDir, "main.salam")
	if err := os.WriteFile(srcPath, []byte(req.Code), 0o600); err != nil {
		// #nosec G706 -- strconv.Quote escapes newlines/control chars, preventing log injection.
		log.Printf("run error id=%s stage=write_source error=%s", reqID, strconv.Quote(err.Error()))
		return runResponse{OK: false, Error: errInternalError, Message: "could not write source"}, http.StatusInternalServerError
	}

	runCtx, cancel := context.WithTimeout(ctx, timeout)
	defer cancel()

	cmd, stdoutBuf, stderrBuf := buildSalamCmd(runCtx, req, srcPath, jobDir)

	start := time.Now()
	if err := cmd.Start(); err != nil {
		// #nosec G706 -- strconv.Quote escapes newlines/control chars, preventing log injection.
		log.Printf("run error id=%s stage=cmd_start error=%s", reqID, strconv.Quote(err.Error()))
		return runResponse{OK: false, Error: errInternalError, Message: "could not start salam"}, http.StatusInternalServerError
	}

	waitErr := cmd.Wait()
	duration := time.Since(start)

	timedOut := runCtx.Err() == context.DeadlineExceeded
	if timedOut && cmd.Process != nil {
		if err := killProcessTree(cmd.Process.Pid); err != nil {
			// #nosec G706 -- reqID is restricted to a safe charset by requestID(), and
			// strconv.Quote escapes newlines/control chars, preventing log injection.
			log.Printf("run warning id=%s stage=kill_process_group error=%s", reqID, strconv.Quote(err.Error()))
		}
	}

	resp := buildRunResponse(waitErr, stdoutBuf, stderrBuf, duration, timedOut)

	if req.Type == reqTypeLayout {
		resp.Artifacts = collectLayoutArtifacts(jobDir)
	}

	return resp, http.StatusOK
}

func buildSalamCmd(runCtx context.Context, req runRequest, srcPath, jobDir string) (*exec.Cmd, *capBuffer, *capBuffer) {
	// #nosec G204 -- req.Engine/req.Language are validated against fixed allowlists in
	// validateRunRequest before this is reached, and srcPath is server-generated (os.MkdirTemp).
	cmd := exec.CommandContext(runCtx, salamBin, buildArgs(req, srcPath)...)
	cmd.Dir = jobDir
	cmd.Env = childEnv(jobDir)
	setProcessGroup(cmd)

	stdoutBuf := &capBuffer{limit: maxOutputBytes}
	stderrBuf := &capBuffer{limit: maxOutputBytes}
	cmd.Stdout = stdoutBuf
	cmd.Stderr = stderrBuf

	return cmd, stdoutBuf, stderrBuf
}

func buildRunResponse(waitErr error, stdoutBuf, stderrBuf *capBuffer, duration time.Duration, timedOut bool) runResponse {
	exitCode := 0
	if waitErr != nil {
		if exitErr, ok := waitErr.(*exec.ExitError); ok {
			exitCode = exitErr.ExitCode()
		} else {
			exitCode = -1
		}
	}

	resp := runResponse{
		OK:         true,
		Stdout:     stdoutBuf.String(),
		Stderr:     stderrBuf.String(),
		ExitCode:   exitCode,
		DurationMs: duration.Milliseconds(),
		Truncated:  stdoutBuf.truncated || stderrBuf.truncated,
		TimedOut:   timedOut,
	}
	if timedOut {
		resp.Stderr = strings.TrimSpace(resp.Stderr + "\n[salam-runner] execution timed out and was terminated")
	}
	return resp
}

func buildArgs(req runRequest, srcPath string) []string {
	lang := "--lang=" + req.Language
	if req.Type == reqTypeLayout {
		return []string{reqTypeLayout, "build", srcPath, "--inline", lang}
	}
	if req.Engine == engineLLVM {
		return []string{engineLLVM, srcPath, "--jit", lang, "--log-level=warn"}
	}
	return interpretArgs(hasRunBackend(), srcPath, lang)
}

var hasRunBackend = sync.OnceValue(func() bool {
	ctx, cancel := context.WithTimeout(context.Background(), defaultTimeout)
	defer cancel()
	// #nosec G204 -- salamBin comes from the server's own configuration.
	out, err := exec.CommandContext(ctx, salamBin, "help").Output()
	return err != nil || bytes.Contains(out, []byte("--backend=vm"))
})

func interpretArgs(generator bool, srcPath, lang string) []string {
	if generator {
		return []string{"run", srcPath, "--backend=vm", lang, "--log-level=warn"}
	}
	return []string{"exec", srcPath, lang, "--log-level=warn"}
}

func childEnv(jobDir string) []string {
	limit := maxTimeout + 5*time.Second
	env := []string{"HOME=" + jobDir, "SALAM_EXEC_TIMEOUT_MS=" + strconv.FormatInt(limit.Milliseconds(), 10)}
	if salamStdDir != "" {
		env = append(env, "SALAM_STD="+salamStdDir)
	}
	return append(env, platformEnv(jobDir)...)
}

func collectLayoutArtifacts(jobDir string) map[string]string {
	data, err := os.ReadFile(filepath.Join(jobDir, "main.html"))
	if err != nil {
		return nil
	}
	return map[string]string{"html": string(data)}
}
