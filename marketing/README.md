# LapPulse YouTube Publishing Pipeline

Each campaign keeps its metadata, localized copy, captions, and SHA-256 verification under `marketing/campaigns/<campaign_id>/` on `main`. Large master MP4s and editable film projects live in private Google Drive (`LapPulse/Films/`). Public upload receipts and public analytics milestones live on the isolated `growth-data` branch.

## Supported Formats

- `youtube_short`: Vertical or square (`width <= height`, up to 180s), publishes to `https://www.youtube.com/shorts/<video_id>`.
- `youtube_video`: Landscape (`width > height`), publishes to `https://www.youtube.com/watch?v=<video_id>`.

## One-Time Setup Before First Live Publish

1. Fill in `marketing/accounts.yaml` with LapPulse's target YouTube `@handle`, `channel_id`, and verified `LapPulse/Films` Google Drive `folder_id`, then set `"enabled": true`.
2. In GitHub (`Irvingwangjr/LapPulse`), create a `growth` environment restricted to `main` and add environment secrets:
   - `YOUTUBE_OAUTH_JSON` (`client_id`, `client_secret`, `refresh_token` with `youtube.readonly` + `youtube.upload`)
   - `DRIVE_OAUTH_JSON` (`client_id`, `client_secret`, `refresh_token` with Drive read access to the `LapPulse/Films` folder and parent metadata)
3. Change the chosen campaign manifest's `publication.status` from `"draft"` to `"ready"` and set `publication.channel` to the exact handle in `accounts.yaml`.
4. Merge to `main`, run `Publish YouTube Video or Short` with `execute=false` first to validate offline metadata, then run with `execute=true` and `confirm_channel=<@handle>`.
5. Leave repository variable `GROWTH_ENABLED` unset/`false` unless you explicitly enable scheduled hourly checks.

## Offline Verification

```sh
bash -n marketing/state.sh
python3 -B -m unittest discover -s marketing/tests
python3 -B marketing/publish.py --campaign <campaign_id>
```
