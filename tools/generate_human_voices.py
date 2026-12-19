#!/usr/bin/env python3
"""
Rescue City 1.7 — Neural Human Voice Batch Generator (Free Edge-TTS)
Replaces robotic CMU Flite offline voices in voice/ with warm neural voices.
Usage:
    pip install edge-tts
    python3 tools/generate_human_voices.py
"""
import argparse, asyncio, hashlib, json, sys
from pathlib import Path

NEW_AND_EXISTING_TASKS = [
    "Drag the ladder along the dotted line.",
    "Sweep the water over every splash target.",
    "Copy the pictures from left to right.",
    "Guide the parade along the winding road.",
    "Drag each supply to its matching picture.",
    "Drag the bandages onto the sore spots.",
    "Pull the hook to the car and tow it back.",
    "Push the rocks into the yellow bin.",
    "Scoop down, then lift the bucket up.",
    "Slide up to tip the load, then slide down.",
    "Drag the spotlight to find the hidden stars.",
    "Lift the hook up, across and down.",
    "Lower the basket and pull it back up.",
    "Tap the floating bubbles to pop them!",
    "Rub back and forth to make it sparkle!",
    "Tap the big glowing button to power up!",
    "Tap the glowing circles in order: 1, 2, 3, 4!",
    "Tap the falling treats to catch them!",
    "Spin the big wheel around and around!",
    "Tap the green light to wave everyone across!",
    "Tap two matching pictures!",
]

VEHICLE_NAMES = {
    "helicopter": "Airlift",
    "fire_helicopter": "Fire Chopper",
    "police_helicopter": "Police Chopper",
    "medevac_helicopter": "Med Chopper",
    "sar_helicopter": "Rescue Chopper",
    "skycrane_helicopter": "Skycrane",
}

VOICES = {
    "dispatch": ("en-US-JennyNeural", "-4%", "+4Hz"),
    "wrong_vehicle": ("en-US-JennyNeural", "-5%", "+3Hz"),
    "action_prompt": ("en-US-AriaNeural", "-3%", "+5Hz"),
    "celebration": ("en-US-AnaNeural", "-2%", "+4Hz"),
    "system": ("en-US-JennyNeural", "-4%", "+4Hz"),
}


def collect_lines(project_root: Path):
    entries = {}
    def add(role, text):
        h = hashlib.md5(text.encode("utf-8")).hexdigest()
        entries[h] = (role, text)
    for task in NEW_AND_EXISTING_TASKS:
        add("action_prompt", task.lower())
    scenarios = json.loads((project_root / "data" / "scenarios.json").read_text(encoding="utf-8"))["scenarios"]
    for kid in ["Ezra", "Liam", "Captain"]:
        for line in [
            f"Free drive! {kid}, pick any vehicle and explore the town!",
            f"Roll out, {kid}! Follow the arrow to the yellow circle!",
            f"Have fun, {kid}! Touch the grass or road to drive.",
            f"Great work, {kid}!",
            f"Choose a vehicle to paint, {kid}!",
            f"Nice pickup, {kid}! Follow the bars to the jail.",
            f"Welcome, {kid}!",
        ]:
            add("system", line)
        for s in scenarios:
            t = s["vehicle_type"]
            name = VEHICLE_NAMES.get(t, t.replace("_", " ").title())
            add("dispatch", f"Calling {kid}! " + s["dispatch_script"])
            add("wrong_vehicle", s["wrong_vehicle_hint"] + " Try the " + name + "!")
            add("celebration", f"You did it, {kid}! " + s["celebration_line"])
            prompt = s["action_prompt"].replace("TAP ", "HOLD ")
            add("action_prompt", prompt.lower())
            add("action_prompt", prompt.replace("HOLD TO ", "Tap the bright circles to ").lower())
    return entries


async def run_edge(entries, out_dir: Path, skip_existing: bool):
    try:
        import edge_tts
    except ImportError:
        print("Install edge-tts first: pip install edge-tts", file=sys.stderr)
        sys.exit(1)
    sem = asyncio.Semaphore(5)
    total = len(entries)
    done = 0

    async def worker(h, role, text):
        nonlocal done
        out = out_dir / f"{h}.mp3"
        if skip_existing and out.exists():
            done += 1
            return
        voice, rate, pitch = VOICES.get(role, ("en-US-JennyNeural", "-4%", "+3Hz"))
        async with sem:
            comm = edge_tts.Communicate(text=text, voice=voice, rate=rate, pitch=pitch)
            await comm.save(str(out))
            done += 1
            if done % 25 == 0 or done == total:
                print(f"[{done}/{total}] Generated {out.name}")

    await asyncio.gather(*(worker(h, r, t) for h, (r, t) in entries.items()))


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--skip-existing", action="store_true")
    args = p.parse_args()
    proj = Path(__file__).resolve().parents[1]
    entries = collect_lines(proj)
    print(f"Total unique spoken lines in Rescue City 1.7: {len(entries)}")
    asyncio.run(run_edge(entries, proj / "voice", args.skip_existing))


if __name__ == "__main__":
    main()
