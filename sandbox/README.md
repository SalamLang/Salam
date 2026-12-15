# Cloud sandbox: how a session container is run, and what it does not promise

`main.salam` is the sandbox manager. The AI backend calls it with the
shared `SANDBOX_SECRET` bearer token; for each chat session it starts one
throwaway container from `image/Dockerfile` and runs the user's commands
in it with `docker exec`. `deploy.sh` builds both images, creates the
dedicated `salam-sandbox` network, installs `firewall.sh` as a host
firewall unit, and starts the manager.

## What a session container gets

- Its own container per session, named from the session id, on the
  dedicated `salam-sandbox` network — never `--network host`, never the
  default bridge, no published ports.
- `--user 1000:1000`, `--cap-drop ALL`, `--security-opt
  no-new-privileges`, Docker's built-in seccomp profile pinned
  explicitly (`seccomp=builtin` — the docker CLI rejects the word
  `default` here and tries to open it as a profile file),
  `--read-only` root filesystem.
- Only two writable tmpfs mounts, both `nosuid`: `/work` (sized by the
  plan tier, 1g–5g) and `/tmp` (256m). An attacker who owns the container
  still cannot write over the image, and `/work` disappearing with the
  container is by design.
- `--memory` = `--memory-swap` (a tier of RAM cannot silently grow into
  swap), `--cpus`, `--pids-limit 512`, an open-file ulimit, and bounded
  container logs (`max-size=10m`, `max-file=3`) so neither processes nor
  log spam from inside a box can fill the host.
- The manager only ever puts allow-listed values on the `docker run`
  line: the session id must be 32 lowercase hex characters, paths match
  an allow-list of characters, env-var names match `[A-Za-z0-9_]+` and
  their values travel base64-encoded inside single quotes, and the
  memory/disk tier is one of `1g`…`5g` — never raw request text. The
  command itself is written to a file and read back with `cat`, so its
  text is never re-parsed by the manager's own shell.
- Boxes idle out after `IDLE_SECONDS` (see `reaper`), the manager
  removes every `salam.sandbox=1` box on startup, and at most
  `SANDBOX_MAX` boxes run at once.
- Network egress is still open to the public internet (a coding agent
  has to clone repositories and install packages), but `firewall.sh`
  drops traffic from the sandbox subnet to private, link-local (cloud
  metadata included), CGNAT, special-use and multicast/reserved ranges,
  to every host address, and into the host itself (`INPUT`), and the
  boxes live on their own subnet, so box-to-box traffic is dropped by
  the same rules. Chromium runs with `--no-sandbox` *inside* the box:
  the container, not Chromium's own sandbox, is the isolation boundary
  there, and the box has no capabilities for that sandbox to lose.

## The one trusted component

The manager container holds the host's `docker.sock` (group access
only, `--cap-drop ALL`, `no-new-privileges`, non-root, 256m/256 pids).
Whoever controls that socket can create a privileged container and own
the host, so the manager is exactly as trustworthy as its authentication
and its input allow-lists above. Treat it that way:

- Never publish the manager's port. `deploy.sh` does not; it is
  reachable only from the API network, and every endpoint but `/health`
  requires the bearer secret (constant-time compared, at least
  16 characters; `deploy.sh` generates 48 hex characters).
- Prefer running the manager and the boxes on a dedicated host (or VM)
  that holds nothing else valuable. Container escape bugs are a matter
  of when, and a sandbox host should have nothing to lose.
- Keep the host patched and Docker current; run a scanner (the release
  workflow already runs Trivy over these images) and rebuild the box
  image regularly — it is a large one (Chromium, Python, Node, compilers).
- A future step down is a socket proxy in front of Docker that only
  allows the operations the manager uses (`run`/`exec`/`inspect`/`rm`/
  `cp`/`update`/`start` on containers labelled `salam.sandbox=1`, plus
  network inspect/create) and denies the rest. Until that exists, the
  allow-lists in `main.salam` are the control.

## Supply chain

Both images download the Salam release tarball and verify it against
the pinned `SALAM_SHA256` (the GitHub release asset's digest) before
unpacking, so a substituted or corrupted download fails the build
instead of shipping. When bumping `SALAM_VERSION`, update
`SALAM_SHA256` in `sandbox/image/Dockerfile` and `sandbox/Dockerfile`
in the same commit, from the release page's digest.

## Deploy checklist

```sh
sandbox/deploy.sh <api-container> <api-env-file>   # (re)deploys everything
iptables -L SALAM-SANDBOX -n                       # firewall chain is loaded
docker inspect salam-sandbox-manager \
  --format '{{.HostConfig.CapDrop}} {{.HostConfig.SecurityOpt}}'
docker ps --filter label=salam.sandbox=1           # boxes look like the flags above
```

No container setup is proof against a determined attacker with a kernel
or runtime zero-day; this one is built so that a hostile or merely
runaway box costs the host disk, RAM, CPU and network nothing beyond
its tier, and costs other sessions nothing at all.
