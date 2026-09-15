#!/bin/bash
# Generates all Chaos Kitchen SFX + BGM via the ElevenLabs sound-generation API.
# Usage: ELEVENLABS_API_KEY=sk_... bash tools/generate_audio.sh
set -u
cd "$(dirname "$0")/.."

KEY="${ELEVENLABS_API_KEY:-}"
if [ -z "$KEY" ]; then
  echo "ELEVENLABS_API_KEY not set." >&2
  exit 1
fi

mkdir -p assets/audio

# name|duration_seconds|loop|prompt
# Aesthetic: modern minimal game audio — soft, clean, warm, low-intensity.
# Nothing harsh or piercing; every sound should feel good on repeated listens.
ASSETS=(
  "pickup|0.5|false|Soft rounded organic pop, picking up a light kitchen item, modern minimal mobile game UI sound, gentle and warm, very short, no sharp transients"
  "place|0.5|false|Soft muted wooden tap, placing an item on a counter, modern minimal game sound, low and warm, very short and subtle"
  "chop_done|0.6|false|Gentle single knife chop on wood with a soft warm confirmation tick, cozy minimal cooking game, soft and rounded, not harsh"
  "cook_done|1.0|false|Soft light sizzle fading out with a warm subtle chime, food ready, modern minimal cooking game, calm and pleasant"
  "cook_burnt|1.2|false|Gentle low sizzle with a soft descending muted tone, something burnt, modern minimal game feedback, subdued not alarming"
  "wash_done|0.8|false|Soft water splash with a light airy chime, dishwashing finished, clean minimal game sound, gentle and refreshing"
  "serve_perfect|1.0|false|Warm soft success chime with a subtle shimmer, order served well, modern cozy game, pleasant and understated, not a fanfare"
  "serve_wrong|0.7|false|Soft low muted dull thud with a gentle descending note, wrong dish, modern minimal game feedback, kind and subdued"
  "trash|0.5|false|Soft airy whoosh into a bin, minimal game sound, light and subtle, very short"
  "throw|0.4|false|Soft airy whoosh of a light object tossed, minimal modern game sound, gentle, very short"
  "extinguish|0.9|false|Gentle hiss of steam puffing out, fire extinguished, calm minimal game sound, soft and satisfying"
  "fire_ignite|1.0|false|Soft whoosh of a small pan flare-up, cozy kitchen game, warm and controlled, not scary"
  "order_spawn|0.6|false|Soft warm notification tick with a tiny bell, new order arriving, modern minimal restaurant game, gentle and inviting"
  "order_expire|0.9|false|Soft warm descending tone, order missed, muted and sympathetic, minimal game feedback, not punishing"
  "win|2.2|false|Warm gentle uplifting jingle, level complete, modern cozy game, soft bells and light plucks, calm celebration, no brass fanfare"
  "bgm_menu|15|true|Chill minimal lo-fi background music loop, cozy pixel kitchen game menu, warm soft keys and light vinyl texture, relaxed and low-key"
  "bgm_level|20|true|Upbeat but relaxed minimal background music loop, cozy cooking game, soft electronic plucks and gentle warm bass, steady light groove, never frantic"
)

fail=0
for entry in "${ASSETS[@]}"; do
  IFS='|' read -r name duration loop prompt <<< "$entry"
  out="assets/audio/${name}.mp3"
  if [ -s "$out" ]; then
    echo "skip $name (exists)"
    continue
  fi
  echo "generating $name..."
  code=$(curl -sS -o "$out" -w "%{http_code}" \
    -X POST "https://api.elevenlabs.io/v1/sound-generation" \
    -H "xi-api-key: $KEY" \
    -H "Content-Type: application/json" \
    -d "$(python3 -c 'import json,sys; print(json.dumps({"text": sys.argv[1], "duration_seconds": float(sys.argv[2]), "loop": sys.argv[3] == "true", "prompt_influence": 0.3, "output_format": "mp3_44100_128"}))' "$prompt" "$duration" "$loop")")
  if [ "$code" != "200" ]; then
    echo "FAILED $name (HTTP $code)" >&2
    rm -f "$out"
    fail=1
    sleep 2
  else
    echo "  ok ($(du -h "$out" | cut -f1))"
    sleep 1
  fi
done

echo "done. files:"
ls -la assets/audio/
exit $fail
