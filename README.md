# nginx-rtmp (Alpine fork)

Fork of [tiangolo/nginx-rtmp-docker](https://github.com/tiangolo/nginx-rtmp-docker), rebuilt on Alpine Linux.

**Why this fork:** the upstream image compiles a fixed Nginx 1.23.2 on `buildpack-deps:bullseye` (Debian 11, no longer receiving security updates), so its weekly rebuilds don't pick up new fixes. This fork installs Nginx and the RTMP module from Alpine's maintained packages (`nginx`, `nginx-mod-rtmp`, `nginx-mod-stream`), so every rebuild picks up Alpine's security fixes.

**Image**: `ghcr.io/nikakoy131/nginx-rtmp`

**Tags**: `latest`, plus one tag per build date, e.g. `latest-2026-11-30`. Rebuilt every Monday.

**Differences from upstream:**

* Nginx and the RTMP/stream modules are Alpine packages, loaded as dynamic modules. **A custom `nginx.conf` must start with `include /etc/nginx/modules/*.conf;`**
* The default config uses `worker_processes 1` instead of `auto` + `rtmp_auto_push`, which does not work with this Nginx build.
* The default config also writes HLS to `/tmp/hls` and serves `/stat` (XML), `/stat.html` (the same stats rendered to HTML by Nginx) and `/hls` over HTTP on port `8080`.
* `/stat.html` exists because browsers are removing XSLT support, so `/stat` + `stat.xsl` will stop rendering in them. It needs the `nginx-mod-http-xslt-filter` module, which is included.

## Upstream documentation

[**Docker**](https://www.docker.com/) image with [**Nginx**](http://nginx.org/en/) using the [**nginx-rtmp-module**](https://github.com/arut/nginx-rtmp-module) module for live multimedia (video) streaming.

## Description

This [**Docker**](https://www.docker.com/) image can be used to create an RTMP server for multimedia / video streaming using [**Nginx**](http://nginx.org/en/) and [**nginx-rtmp-module**](https://github.com/arut/nginx-rtmp-module).

This was inspired by other similar previous images from [dvdgiessen](https://hub.docker.com/r/dvdgiessen/nginx-rtmp-docker/), [jasonrivers](https://hub.docker.com/r/jasonrivers/nginx-rtmp/), [aevumdecessus](https://hub.docker.com/r/aevumdecessus/docker-nginx-rtmp/) and by an [OBS Studio post](https://obsproject.com/forum/resources/how-to-set-up-your-own-private-rtmp-server-using-nginx.50/).

The main purpose (and test case) to build it was to allow streaming from [**OBS Studio**](https://obsproject.com/) to different clients at the same time.

**Upstream GitHub repo**: <https://github.com/tiangolo/nginx-rtmp-docker>

**Upstream Docker Hub image**: <https://hub.docker.com/r/tiangolo/nginx-rtmp/>

## Details

## How to use

* For the simplest case, just run a container with this image:

```bash
docker run -d -p 1935:1935 --name nginx-rtmp ghcr.io/nikakoy131/nginx-rtmp
```

## How to test with OBS Studio and VLC

* Run a container with the command above


* Open [OBS Studio](https://obsproject.com/)
* Click the "Settings" button
* Go to the "Stream" section
* In "Stream Type" select "Custom Streaming Server"
* In the "URL" enter the `rtmp://<ip_of_host>/live` replacing `<ip_of_host>` with the IP of the host in which the container is running. For example: `rtmp://192.168.0.30/live`
* In the "Stream key" use a "key" that will be used later in the client URL to display that specific stream. For example: `test`
* Click the "OK" button
* In the section "Sources" click the "Add" button (`+`) and select a source (for example "Screen Capture") and configure it as you need
* Click the "Start Streaming" button


* Open a [VLC](http://www.videolan.org/vlc/index.html) player (it also works in Raspberry Pi using `omxplayer`)
* Click in the "Media" menu
* Click in "Open Network Stream"
* Enter the URL from above as `rtmp://<ip_of_host>/live/<key>` replacing `<ip_of_host>` with the IP of the host in which the container is running and `<key>` with the key you created in OBS Studio. For example: `rtmp://192.168.0.30/live/test`
* Click "Play"
* Now VLC should start playing whatever you are transmitting from OBS Studio

## Manual RTMP playback test

You can also verify retransmission by watching the stream yourself. First build and run the image:

```bash
docker build -t nginx-rtmp-test .
docker run --rm --name nginx-rtmp-test -p 1935:1935 nginx-rtmp-test
```

In a second terminal, publish a generated test stream:

```bash
./scripts/publish-test-stream.sh
```

This publisher is intentionally long-running and will not exit on its own. Leave it running while you watch the stream, then stop it with `Ctrl+C`.

In a third terminal, watch the retransmitted stream:

```bash
ffplay rtmp://127.0.0.1:1935/live/test
```

You should see the moving FFmpeg test pattern and hear a generated tone. VLC can also open `rtmp://127.0.0.1:1935/live/test` as a network stream.

## Debugging

If something is not working you can check the logs of the container with:

```bash
docker logs nginx-rtmp
```

## Extending

If you need to modify the configurations you can create a file `nginx.conf` and replace the one in this image using a `Dockerfile` that is based on the image, for example:

```Dockerfile
FROM ghcr.io/nikakoy131/nginx-rtmp

COPY nginx.conf /etc/nginx/nginx.conf
```

The current `nginx.conf` is in [`nginx.conf`](nginx.conf) in this repo. Keep its first line (`include /etc/nginx/modules/*.conf;`), it loads the RTMP module.

You can start from it and modify it as you need. Here's the [documentation related to `nginx-rtmp-module`](https://github.com/arut/nginx-rtmp-module/wiki/Directives).

## RTMPS (RTMP with TLS)

This image includes Nginx stream SSL support, so you can terminate TLS in Nginx and proxy the decrypted RTMP connection to the RTMP application. With this setup, clients publish and play through `rtmps://<domain>/live/<key>` on port `1935`, while the internal RTMP server listens on `127.0.0.1:1936`.

Create an `nginx.conf` like this, replacing the certificate paths with paths available inside your container:

```Nginx
worker_processes auto;
rtmp_auto_push on;
events {}

stream {
    upstream backend {
        server 127.0.0.1:1936;
    }

    server {
        listen 1935 ssl;
        proxy_pass backend;
        ssl_certificate /etc/nginx/certs/fullchain.pem;
        ssl_certificate_key /etc/nginx/certs/privkey.pem;
    }
}

rtmp {
    server {
        listen 1936;
        chunk_size 4096;

        application live {
            live on;
            record off;
        }
    }
}
```

Then build a small image with your custom configuration:

```Dockerfile
FROM ghcr.io/nikakoy131/nginx-rtmp

COPY nginx.conf /etc/nginx/nginx.conf
```

Run it with your TLS certificates mounted into the container:

```bash
docker run -d \
  -p 1935:1935 \
  -v /path/to/certs:/etc/nginx/certs:ro \
  --name nginx-rtmps \
  your-nginx-rtmps-image
```

For example, if your certificate files are mounted as
`/etc/nginx/certs/fullchain.pem` and `/etc/nginx/certs/privkey.pem`, configure an
RTMPS client to use:

```text
rtmps://<domain>/live/<key>
```

## Technical details

* This image is based on the official [alpine](https://hub.docker.com/_/alpine/) image and installs **Nginx** and **nginx-rtmp-module** from Alpine packages, so security fixes come from Alpine.

* It has a simple default configuration that should allow you to send one or more streams to it and have several clients receiving multiple copies of those streams simultaneously. (It includes `rtmp_auto_push` and an automatic number of worker processes).

## License

This project is licensed under the terms of the MIT License.
