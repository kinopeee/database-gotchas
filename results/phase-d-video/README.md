# Phase D video capture and restore verification

The video was recorded from the live desktop at 1920x1080 while database states were replayed with `scripts/apply_snapshot.mjs` output. Snapshot replay does not include indexes, so `customers_user_id_idx` was explicitly dropped for states that did not have it and created for B2/C-r2.

Sequence: initial, B1-r2, B2, B3, C-r2, final comparison frame. The raw capture was trimmed by removing 3 seconds from the start and keeping exactly 60 seconds. Output metadata:

```json
{
    "programs": [

    ],
    "streams": [
        {
            "codec_name": "h264",
            "width": 1920,
            "height": 1080,
            "r_frame_rate": "30/1"
        }
    ],
    "format": {
        "duration": "60.000000",
        "size": "1254888"
    }
}

```

SHA-256:

```text
9c57b0719243d097565cf486da50fa881dc607836308b6c36e58bcd53f3d2d67  docs/lesson2/media/lesson2-60s.mp4
```

After recording, the initial snapshot was replayed again. The post-restore matrix in this directory matched `results/00-initial` exactly for reads, writes, rowChecks, anonymous gates, and app behavior. The matrix exit code is expected to be 1 because the initial state intentionally contains leaks and broken access.
