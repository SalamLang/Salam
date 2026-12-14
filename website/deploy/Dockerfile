FROM ubuntu:24.04
ARG SITE_LANG=en
RUN useradd --system --uid 10001 --no-create-home salam
WORKDIR /srv/site
COPY ${SITE_LANG}/server ./server
COPY ${SITE_LANG}/public ./public
COPY website ./website
COPY extensions ./extensions
COPY AUTHORS VERSION site.env ./
COPY ca-certificates.crt /etc/ssl/certs/ca-certificates.crt
RUN chmod 755 server
USER salam
ENV HOST=0.0.0.0 PORT=8080 MALLOC_ARENA_MAX=2 SALAM_PUBLIC=/srv/site/public SITE_CONTENT=/srv/site/website/content
EXPOSE 8080
HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 CMD ["bash", "-c", "exec 3<>/dev/tcp/127.0.0.1/8080 && printf 'GET /robots.txt HTTP/1.0\\r\\n\\r\\n' >&3 && head -n 1 <&3 | grep -q ' 200 '"]
CMD ["bash", "-c", "set -a && . /srv/site/site.env && exec /srv/site/server"]
