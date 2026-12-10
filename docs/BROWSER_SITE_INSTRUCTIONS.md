# Browser launch + page load instructions (2026-12-10)

![CPU instructions per browser and site](browser-site-instructions-20261210.png)

Retired CPU instructions from a fresh browser launch until the page load
settles, for Vox, Brave, Ungoogled Chromium and Firefox on four live sites.
This is a live-network comparison of observed counts, not an acceptance cohort:
pages, scripts and responses are not pinned between browsers or trials, and
there is no pixel or content audit beyond the page title.

## Protocol

- `tools/site_engines_instructions.py`; chart from `tools/site_engines_chart.py`.
- Each trial runs `open -n -g -a APP` (LaunchServices), which gives the browser
  its own resource coalition. Its cumulative counter covers all browser
  processes, including exited helpers, from launch. It also includes owned
  system services seen there (`SetStoreUpdateService`). GPU execution and
  out-of-coalition services are excluded.
- Endpoint: the start of the first 3 s window (no earlier than 3 s) whose
  coalition rate stays below 100M instructions/s; capped at 45 s. The two
  Firefox ChatGPT runs that hit the cap are reported at 45 s.
- Profiles: each browser first launches once on `about:blank` for 15 s, so
  first-run downloads and startup caches complete. Each trial then uses a
  private copy of that profile with no page history, cookies or HTTP cache
  for the site. Vox ran with `VOX_PROFILE_DIR`, a fresh `LADYBIRD_CACHE_DIR`
  and `VOX_TEST_WINDOW=1`. Chromium-family browsers ran with
  `--no-first-run --no-default-browser-check`. Firefox ran with a `user.js` that
  suppresses first-run pages. Window: 1280×900.
- chatgpt.com used `socks5://127.0.0.1:1337` (remote DNS) in every browser.
  The other sites connected directly.
- Five rounds; browser order rotated per round and site. Run under
  `run_memory_bounded` with adopted PIDs (guard peak 2.5 GiB, exit 0, 80/80
  trials completed).
- Identity: page titles from each browser's history after exit. Chromium-family
  history is not committed before the early endpoint, so Brave and Ungoogled
  Chromium were checked in a separate 32 s launch per site. Every browser loaded
  `ChatGPT: Chat, Work, Create & Code with AI`, `Hacker News` and the
  `GitHub - vlang/v` repository title.
- old.reddit.com: logged out, Reddit redirects every browser here to its login
  wall (`/login/?reason=lor2`, "Welcome to Reddit"). Through the SOCKS proxy it
  serves "Blocked" instead. The first Vox runs read the account's imported
  Reddit session jar and loaded the logged-in front page. Those runs were
  discarded and Vox was rerun with `VOX_COOKIE_FILE=` (now the tool default),
  matching the other browsers' logged-out login-wall page. The jar holds only
  reddit.com cookies, so the other Vox sites were unaffected.
- Builds: Vox `Build/v/Vox.app` executable sha256 `1fd995c0f8aff4b7…`
  (head 9f6f81e39 plus uncommitted changes, `-prod -parallel-cc`, JavaScriptCore).
  The bundle was unchanged throughout. Brave 1.100.62 (Chromium 158),
  Ungoogled Chromium 157.0.8103.78, Firefox 162.0.
- Host: 18 CPUs, heavily shared. The 1-minute load average was 42–137 during
  trials. Instruction counts are less sensitive than time, but timer and
  polling work still varies.

## Results (billions of instructions)

| Site | Browser | Median | Range | Trials |
|---|---|---:|---|---|
| chatgpt.com | Vox | 17.37 | 17.17–18.24 | 17.37, 17.42, 17.17, 17.31, 18.24 |
| chatgpt.com | Brave | 10.64 | 9.24–18.71 | 9.24, 15.22, 9.80, 10.64, 18.71 |
| chatgpt.com | Ungoogled Chromium | 13.06 | 10.32–15.55 | 10.32, 13.05, 13.06, 13.16, 15.55 |
| chatgpt.com | Firefox | 85.55 | 46.56–92.62 | 46.56, 92.62 (cap), 50.51, 85.55, 89.89 (cap) |
| news.ycombinator.com | Vox | 5.09 | 4.91–5.11 | 5.11, 5.09, 4.91, 5.06, 5.10 |
| news.ycombinator.com | Brave | 8.06 | 7.50–8.18 | 8.12, 7.94, 7.50, 8.18, 8.06 |
| news.ycombinator.com | Ungoogled Chromium | 6.68 | 6.52–8.76 | 8.76, 6.52, 6.73, 6.65, 6.68 |
| news.ycombinator.com | Firefox | 31.83 | 30.57–44.37 | 30.57, 30.99, 31.83, 44.37, 36.27 |
| old.reddit.com (login wall) | Vox | 5.15 | 5.05–5.17 | 5.15, 5.15, 5.17, 5.09, 5.05 |
| old.reddit.com (login wall) | Brave | 16.15 | 15.39–17.91 | 16.15, 17.17, 16.00, 15.39, 17.91 |
| old.reddit.com (login wall) | Ungoogled Chromium | 17.56 | 15.53–26.97 | 26.97, 17.56, 15.53, 17.57, 17.55 |
| old.reddit.com (login wall) | Firefox | 44.79 | 41.76–52.56 | 44.79, 46.07, 41.76, 52.56, 44.61 |
| github.com/vlang/v | Vox | 27.79 | 26.33–28.41 | 26.33, 27.36, 27.79, 27.88, 28.41 |
| github.com/vlang/v | Brave | 15.30 | 14.93–16.52 | 15.15, 15.30, 14.93, 16.52, 16.14 |
| github.com/vlang/v | Ungoogled Chromium | 14.92 | 14.33–20.65 | 20.65, 15.79, 14.33, 14.92, 14.44 |
| github.com/vlang/v | Firefox | 45.96 | 40.99–54.20 | 45.96, 40.99, 54.20, 41.20, 54.08 |

## Rerun

```sh
O=$PWD/Build/site-engines-UNIQUE
env -u ALL_PROXY -u HTTP_PROXY -u HTTPS_PROXY -u all_proxy -u http_proxy -u https_proxy \
  sh tools/run_v_tool.sh run_memory_bounded --lock Build/site-engines-UNIQUE.lock \
    --report Build/site-engines-UNIQUE-guard.json --adopt-pids-from $O-pids.json -- \
  python3 tools/site_engines_instructions.py --output $O --memory-guard-registry $O-pids.json \
    --repeat 5 --proxy-sites chatgpt --proxy 127.0.0.1:1337
python3 tools/site_engines_chart.py $O OUTPUT.png "SUBTITLE" "FOOTNOTE"
```
