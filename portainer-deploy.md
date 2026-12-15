# Deploy in Portainer and check the cameras

This guide uses `portainer-stack.yml` and the image
`ghcr.io/dnwong/wyze_bridge_tutk:latest`. GitHub Actions builds the image
with the go2rtc PR #2399 patch (and newer Pion WebRTC/DTLS fixes). The patch fixes the DTLS handshake for
the WYZEDB3 front door camera.

## Before you start

- The Docker host must reach the camera LAN `192.168.10.0/24`.
- The stack uses host networking. TUTK cameras and the doorbell need it.
- The image is public on GHCR. No registry login is needed.

## Deploy in Portainer

1. Open Portainer and pick your Docker host.
2. Go to **Stacks -> Add stack**. Name it, for example `wyze-bridge`.
3. Select **Web editor**. Paste the full content of `portainer-stack.yml`.
4. Add these environment variables:

   | Name | Value |
   | ---- | ----- |
   | `WYZE_EMAIL` | your Wyze account email |
   | `WYZE_PASSWORD` | your Wyze password |
   | `WYZE_API_ID` | your Wyze API ID |
   | `WYZE_API_KEY` | your Wyze API key |
   | `BRIDGE_IP` | LAN IP of the Docker host |
   | `TZ` | optional, for example `America/New_York` |
   | `WYZE_TOTP_KEY` | optional, only if MFA is on |

   If Portainer shows a literal `${...}` value instead of a default, set
   `TZ` yourself.
5. Click **Deploy the stack**. Portainer pulls the image and starts the
   container `wyze-bridge` in host network mode.
6. Open **Containers -> wyze-bridge -> Logs**. Wait until the bridge logs
   in and go2rtc starts. This takes about 10 to 30 seconds.

## Check that the new image runs

1. Open `http://<docker-host>:5080/api/health`.
   You should see `"status":"ok"`, `"config_errors":0`, and
   `"version":"dev-<sha7>"`. The version must match the commit that
   built the image. A newer `dev-...` value is also correct.
2. Open `http://<docker-host>:5080/api/version`.
   It shows `version` and `go2rtc_version: 1.9.15`.
3. In Portainer, open **Containers -> wyze-bridge -> Inspect**.
   The image must be `ghcr.io/dnwong/wyze_bridge_tutk:latest`.

If the version is old, Portainer still uses the old container. Remove the
stack and deploy it again. Or run `docker pull ghcr.io/dnwong/wyze_bridge_tutk:latest`
on the host first.

## Check the cameras

**In the browser:** open `http://<docker-host>:5080`. The web UI shows one
card per camera. `front_door` must show live video. `driveway_2` must
also play.

**By API:**
```bash
curl -s http://<docker-host>:5080/api/cameras
```
For each camera, look at these fields:

- `state`: must be `streaming`
- `stream_ok`: must be `true`
- `error_count`: must be `0`, or must not go up
- `last_error`: must be empty
- `video`: shows the video state of the stream

To check the front door alone:
```bash
curl -s http://<docker-host>:5080/api/cameras/front_door
```
Before the patch, this camera failed the DTLS handshake. With the new
image it must reach `streaming` with `stream_ok: true`. A DTLS or
handshake error means the image does not have the patch.

**In go2rtc:**
```bash
curl -s http://<docker-host>:1984/api/streams
```
Look for one stream per camera, for example `front_door` and `driveway_2`.
Each producer URL starts with `wyze://` and includes `dtls=true`. After
you open a camera in the browser, the receiver byte count goes up.

**In the log:** open **Containers -> wyze-bridge -> Logs** in Portainer.
Check that there is no `HandshakeFailure`, no `DTLS` error for
`front_door`, and no `discovery timeout` for `front_door` or `driveway_2`.

`under_deck` can show `discovery timeout`. That camera has a weak Wi-Fi
link. This is not caused by the image.

## If something fails

- **Image pull fails (401 or 403):** the GHCR package is not public. Make
  it public in GitHub (Packages -> wyze_bridge_tutk -> Package settings
  -> Change visibility). Or add a registry in Portainer with a GitHub
  token that has `read:packages`.
- **Port 5080 does not answer:** check that the container runs and that
  the Docker host is reachable on your LAN. Host mode needs no `ports:`
  section.
- **Front door still fails the handshake:** check that `/api/health`
  shows the new `dev-...` version and that `go2rtc_version` is `1.9.15`.
  Then look for the `DTLS` lines in the log.
- **Cameras work, then drop:** this is usually a Wi-Fi problem, not the
  image.
