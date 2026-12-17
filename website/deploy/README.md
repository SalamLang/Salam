# Deploying the new site

The new site (`website/app/`) is a server rendered Salam app. It runs as one
container per language behind the nginx that already serves the Salam server.
nginx asks the app first. When the app answers 404 or an error, or is down,
nginx serves the same address from the current static site, so a page that is
not ported yet still works. An address that neither of them has gets the not
found page of the app, or the static one while the app is down.

| Phase | Address                              | Served by                         |
| ----- | ------------------------------------ | --------------------------------- |
| 1     | <https://en.salamlang.ir/>           | `salam-site-en`, then static      |
| 2     | <https://salamlang.github.io/Salam/> | redirect pages to en.salamlang.ir |
| 3     | <https://www.salamlang.ir/>          | `salam-site-fa`, then static      |

A push to `main` that touches the site builds a release and publishes both
languages with the `new-site` jobs.

## Files

| File               | What it does                                              |
| ------------------ | --------------------------------------------------------- |
| `build.sh`         | Builds one release directory from the committed HEAD      |
| `Dockerfile`       | Runtime image of one language, no compiling on the server |
| `compose.yml`      | The two containers, memory limit, restart policy          |
| `server-deploy.sh` | Runs on the server: build, start, check, roll back        |
| `nginx/*.conf`     | The two virtual hosts                                     |
| `redirects.salam`  | Writes the redirect pages for GitHub Pages                |

`build.sh` also builds the static sites with `website/build.sh`, with the
English one at the root of <https://en.salamlang.ir>. The sitemap, robots.txt,
`blog/atom.xml`, `llms.txt`, `llms-full.txt`, `site.webmanifest`, the icons,
the social images and the search index come from that build and are copied into
the app's `public/` folder. The live previews of the lessons are built there by
`website/app/previews.sh`, a few minutes per language. Nothing generated is
committed.

Build a release on your own machine (Linux, with a C compiler):

```sh
sh tools/bash/build-selfhost.sh
sh website/deploy/build.sh /tmp/site-release
```

The app needs a compiler built from this branch. Release 0.7.3 is too old, and a
compiler without the server func memory fixes of #4381 and #4382 uses about
1 GB for one visit to `/blog`.

## Page head, search and adding pages

Every route file sets its own `canonical`, `alternate`, `og` values through
`lib/seo.salam` or `lib/kit.salam`. A new page must set them too, otherwise it
has none. Canonical addresses end with a slash. The app sets
`trailing slash = true`, so it serves `/page/` and answers `/page` with a 302
to it. nginx passes the path on unchanged.

The home page, lessons, packages and articles carry structured data (JSON-LD)
built-in `lib/seo.salam`.

`/search/` is rendered by the server from `search-index.json`. It is linked
from the footer.

`server-deploy.sh` checks every page without a path parameter, taken from
`website/app/pages` when the release is built.

## Contributor avatars

The `/contributors/` page points its pictures at `/avatars/u/<id>` on the same
host (`SITE_AVATARS`, `/avatars` in `compose.yml`; empty means the GitHub
address). Each nginx file has a location for it that fetches a fixed 104 pixel
picture from avatars.githubusercontent.com by numeric id only, keeps it in a
32 MB cache zone for 30 days, serves it with `Cache-Control: public,
max-age=2592000, immutable`, and answers a failed fetch with a redirect to the
GitHub picture. Buffers are small (no temp files), so a picture larger than
about 144 KB is passed through without being cached. The cache folders
`/var/cache/nginx/salam_avatars_en` and `..._fa` are created by nginx; they
live in the nginx container, so a container rebuild empties them. The server
that lists the contributors needs `SITE_GITHUB_TOKEN` in `/opt/salam-site/env`
to stay clear of the anonymous rate limit.

## Moved addresses

Lessons that changed their address are listed in `website/content/moved.tsv`.
The `map` block at the top of each file in `nginx/` answers every old address,
with or without a trailing slash, with a 301 to the new one and keeps the query
string. The deploy does not copy these files to the server. After the new pages
are live, copy the changed file to `/opt/nginx/conf.d/`, keep the previous one
outside that folder, run `docker exec nginx nginx -t` and only then reload.

## One time setup on the server

Run these as an administrator. Nothing here is done by the workflow.

1. DNS: point `en.salamlang.ir` at the server. If the record goes through a
   proxy such as Cloudflare, use full (strict) TLS, or the HTTP to HTTPS
   redirect loops.
2. Check that the certificate covers the name:

   ```sh
   openssl x509 -noout -ext subjectAltName -in /etc/letsencrypt/live/salamlang-wildcard/fullchain.pem
   ```

3. Check the nginx container: it must be on the network `nginx_default` and
   see `/hosts`, `/etc/letsencrypt` and the configuration folder.

   ```sh
   docker inspect nginx --format '{{json .Mounts}} {{json .NetworkSettings.Networks}}'
   docker exec nginx nginx -T 2>/dev/null | grep -n 'include'
   ```

   If `/hosts` or the certificate folder is mounted under another path, change
   `root` and `ssl_certificate` in the nginx files. If the include pattern
   needs another filename than `en.salamlang.ir.conf`, rename the copy.

4. The user in the `SSH_USERNAME` secret must be able to run `docker` and
   `docker compose`, have `rsync`, and write these folders:

   ```sh
   mkdir -p /opt/salam-site /hosts/en.salamlang.ir
   chown "$SITE_USER" /opt/salam-site /hosts/en.salamlang.ir
   ```

5. Optional: `/opt/salam-site/env`, read by `server-deploy.sh`.

   ```sh
   SITE_MEMORY=2g
   SALAM_SERVER_SECRET=at-least-16-random-characters
   ```

   Without a secret each restart makes a new one, and a page that was open
   before the restart must be reloaded before it can call the server again.
   Other keys are listed at the top of `server-deploy.sh`.

6. Repository secrets used by the new jobs: `SSH_HOST`, `SSH_PORT`,
   `SSH_USERNAME`, `SSH_PRIVATEKEY` or `SSH_PASSWORD`, and preferably
   `SSH_KNOWN_HOSTS` (it is not set today, so the host key is trusted on first
   contact).

## Phase 1: en.salamlang.ir

1. Build only, to see that the release builds:

   ```sh
   gh workflow run website-deploy.yml --ref main -f target=new-site-build
   ```

2. Publish. This uploads to `/opt/salam-site/incoming` and runs
   `server-deploy.sh` there:

   ```sh
   gh workflow run website-deploy.yml --ref main -f target=new-site -f sites=en
   ```

   By hand on the server it is `SITES=en bash /opt/salam-site/incoming/server-deploy.sh`.

3. First time only, enable the virtual host after the containers run:

   ```sh
   cp /opt/salam-site/incoming/nginx/en.salamlang.ir.conf /opt/nginx/conf.d/
   docker exec nginx nginx -t
   docker exec nginx nginx -s reload
   ```

   If `nginx -t` fails, delete the copied file. Do not reload.

4. Check:

   ```sh
   for p in / /community/ /blog/ /install/ '/search/?q=loop' /learn/ /std/ /sitemap.xml /robots.txt /llms.txt /site.webmanifest /blog/atom.xml /no-such-page/; do
       curl -s -o /dev/null -w "%{http_code} $p\n" "https://en.salamlang.ir$p"
   done
   curl -s https://en.salamlang.ir/community/ | grep -c 'id="__salam"'
   ```

   Everything answers 200 except `/no-such-page/` (404). The last command
   prints 1: the page came from the app. A ported page that silently falls back
   to the static site answers 200 too, so watch for this marker.

5. The AI service must accept the new origin. The defaults in
   `ai/backend/main.salam` include it, but values set on the server win:

   ```sh
   grep -n 'AI_REGISTER_ORIGINS\|AI_GUEST_ORIGINS' /opt/salam-ai/api.env
   ```

   If either is set, append `,https://en.salamlang.ir`. Then deploy the AI
   service from a branch that has the change.

6. Watch memory for the first days: `docker stats salam-site-en` and
   `docker inspect -f '{{.RestartCount}}' salam-site-en`. The app keeps every
   page it has parsed. In a local run, one visit to each of the 338 old English
   addresses used 690 MB, and two more rounds raised it to 762 MB. A 768 MB
   limit restarted the live container during such a crawl, so the default limit
   is now 2 GB. `docs/design/SERVER.md` lists what the app does not free.

## Phase 2: move the English address

Only when phase 1 is checked.

1. On `main`, change `website/content/en/site.txt` to
   `site.url = https://en.salamlang.ir` and `site.base =` (empty). The Persian
   static site then points its language links at the new address. Remove the
   matching `sed` lines from `website/deploy.sh`, which expects the old values.
2. Publish the redirect pages. The job first checks that
   <https://en.salamlang.ir/> answers:

   ```sh
   gh workflow run website-deploy.yml --ref main -f target=redirects
   ```

   Every old address under `/Salam/` (and under `/Salam/en/`) becomes a page
   with a script redirect, a meta refresh for browsers without scripts, and a
   canonical link to the same path on the new host. The script keeps the query
   and the fragment. GitHub Pages cannot send a 301. An unknown old address
   goes to the same path on the new host, or to the home page without
   scripts.

3. `https://salamlang.github.io/` itself has no repository today. To redirect
   it, create the public repository `SalamLang/salamlang.github.io`, write the
   pages and push them to its default branch:

   ```sh
   SALAM_STD=std ./salam run website/deploy/redirects.salam /tmp/site-release/static/en /tmp/root-redirects
   ```

4. If `www.salamlang.ir/en/` was published with `website/deploy.sh`, phase 3
   redirects it too.
5. Add the new property in the search consoles and submit
   `https://en.salamlang.ir/sitemap.xml`.

## Phase 3: `www.salamlang.ir`

1. Create the static folder and publish both containers:

   ```sh
   mkdir -p /hosts/www.salamlang.ir-site
   chown "$SITE_USER" /hosts/www.salamlang.ir-site
   gh workflow run website-deploy.yml --ref main -f target=new-site -f "sites=en fa"
   ```

2. Add `SITES="en fa"` to `/opt/salam-site/env` for manual runs.
3. Compare the current virtual host with `nginx/www.salamlang.ir.conf` and copy
   over anything it still needs (extra locations, verification files). Then
   swap them:

   ```sh
   cp /opt/nginx/conf.d/salamlang.ir /root/salamlang.ir.before-cutover
   rm /opt/nginx/conf.d/salamlang.ir
   cp /opt/salam-site/incoming/nginx/www.salamlang.ir.conf /opt/nginx/conf.d/
   docker exec nginx nginx -t && docker exec nginx nginx -s reload
   ```

   Keep the backup outside the configuration folder.

4. Check the Persian pages as in phase 1.
5. The static generator stays: `build.sh` uses it for the fallback files,
   sitemap, feeds and search index. Do not run `website/deploy.sh` against
   `www.salamlang.ir` any more.

## Rolling back

- A release that does not pass the check is replaced by the previous image
  automatically.
- By hand: `docker images salam-site-en`, then
  `SITE_RELEASE=<tag> docker compose --env-file /opt/salam-site/env -f /opt/salam-site/compose.yml up -d --no-deps site-en`
  (leave out `--env-file` when there is no such file).
  The static files of the newer release stay.
- To leave the app out: `docker stop salam-site-en`. nginx then serves the
  static files for every address.
- To undo phase 3: restore the saved virtual host and reload nginx.
- To undo phase 2: revert the commit that moved the English address and the one
  that removed the `deploy-en` job, then run the workflow on `main`.
