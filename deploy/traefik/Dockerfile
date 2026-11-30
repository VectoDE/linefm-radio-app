# Web container for app.linefm.de. Build context: repository root, after
#   flutter build web ... && dart run tool/web_postbuild.dart build/web
# docker build -f deploy/traefik/Dockerfile -t linefm-app-web .
# Base image pinned by digest (nginx 1.31, alpine). Updating: docs/hosting-traefik.md
FROM nginxinc/nginx-unprivileged:1.31-alpine@sha256:b5047b9b76845eac124358373c6852377c52e4b05834a47647e955dd91cb8f1e

# Apply Alpine package security updates at build time. Upstream does not
# rebuild the base image for every package fix (Trivy finding: musl,
# zlib, expat, libxml2, libxslt, curl with a fix available in the 1.31-alpine digest).
USER root
RUN apk upgrade --no-cache
USER 101

COPY build/hosting/nginx/snippets/ /etc/nginx/snippets/
COPY build/hosting/traefik/nginx.conf /etc/nginx/nginx.conf
COPY build/web/ /usr/share/nginx/html/

# Hosting files of the other targets do not belong in the image.
USER root
RUN rm -f /usr/share/nginx/html/_headers /usr/share/nginx/html/_redirects /usr/share/nginx/html/.htaccess
USER 101

EXPOSE 8080
HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
  CMD wget -qO- http://127.0.0.1:8080/healthz >/dev/null || exit 1
