---
title: Full stack projects: an API and a site together
part: API projects
summary: salam init --type=fullstack writes an api/ and a web/ project in one folder, as a single page app or server rendered, with one command to run, check, test and build both
seo_title: Full stack Salam projects: API backend with a SPA or SSR front end | Lesson
description: Start a full stack project in the Salam programming language with salam init --type=fullstack: an API backend and a single page app or server rendered front end, salam run for both, the dev proxy, server funcs and Docker Compose.
keywords:
lead: Many programs are two programs: an API that keeps the data and a site that shows it. One command writes both, already talking to each other, with a users page you can change.
---

## Starting {#start}

Choose `fullstack` when `salam init` asks for the type, or give the options:

```
salam init --type=fullstack shop
cd shop
salam run
```

`salam run` starts the API on `http://127.0.0.1:8080` and the site on `http://127.0.0.1:8000`. Ctrl+C stops both, and if one of them ends, the other is stopped too.

The options are `--web=spa` (the default) or `--web=ssr`, `--design=shadcn`, `--db=sqlite`, `--rpc` and `--lang=fa`. With `--db=sqlite`, run `DATABASE_URL=sqlite:app.db salam run` to keep the users; without the variable they stay in memory.

## The folders {#folders}

```
shop/
  salam.toml     type = "fullstack"
  compose.yaml   both in containers
  api/           an API project, as in the lesson API projects: start
  web/           a page project with pages/users.salam
```

Each half is an ordinary project. You can work inside `api/` or `web/` with every command you already know, including `salam new`.

## The single page app {#spa}

The browser sees one address. The page asks for `/api/users`, and the request reaches the API as `/users`. In development `web/salam.toml` says so:

```
[serve]
proxy = ["/api=http://127.0.0.1:8080"]
proxy_strip = true
```

In production `web/Caddyfile` does the same. Because there is only one address, the API needs no CORS. `stores/users.salam` holds the state and the calls, made with `browser.Get` and `browser.PostJson`.

## Server rendering {#ssr}

With `--web=ssr` the browser talks only to the web server. A server func in `web/server/users.salam` calls the API at `API_URL`, and the page reads it with `load`, so the first answer is already in the HTML. The API can stay private.

## Check, test, build and deploy {#commands}

```
salam check
salam test
salam build
docker compose up --build
```

At the root, check, test and build run in `api/` and then in `web/`. A single page app is built into `web/dist/`. `docker compose up --build` serves the site on `http://localhost:8000` and keeps the data of a SQLite project in a volume.

Every visitor reaches the API through the web server, so they share one rate limit. The starter raises it in `[api.rate_limit]` of `api/salam.toml`.
