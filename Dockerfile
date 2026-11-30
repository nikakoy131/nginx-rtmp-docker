# Nginx with nginx-rtmp-module, using Alpine's maintained packages
# (nginx, nginx-mod-rtmp, nginx-mod-stream, nginx-mod-http-xslt-filter)
# instead of compiling from source.
# Security fixes come from Alpine; CI rebuilds this image weekly.
FROM alpine:3.24

LABEL org.opencontainers.image.source="https://github.com/nikakoy131/nginx-rtmp-docker" \
      org.opencontainers.image.description="Nginx with nginx-rtmp-module, built from Alpine packages" \
      org.opencontainers.image.licenses="MIT"

RUN apk upgrade --no-cache && \
    apk add --no-cache nginx nginx-mod-rtmp nginx-mod-stream nginx-mod-http-xslt-filter && \
    mkdir -p /tmp/hls /stylesheet && \
    chown nginx:nginx /tmp/hls && \
    ln -sf /dev/stdout /var/log/nginx/access.log && \
    ln -sf /dev/stderr /var/log/nginx/error.log

COPY nginx.conf /etc/nginx/nginx.conf
COPY stat.xsl /stylesheet/stat.xsl

EXPOSE 1935 8080
CMD ["nginx", "-g", "daemon off;"]
