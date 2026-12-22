"""Render offline family voice lines with Edge Neural (en-US-EmmaMultilingualNeural)."""
from pathlib import Path
import asyncio, csv, hashlib, json, os, sys

VOICE = "en-US-EmmaMultilingualNeural"
CONCURRENCY = 10
os.chdir(Path(__file__).resolve().parents[1])

entries = {}
def add(role: str, text: str) -> None:
    entries[hashlib.md5(text.encode()).hexdigest() + ".mp3"] = (role, text)

# 1. Interactive rescue action prompts
for task in [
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
]:
    add("action_prompt", task.lower())

# 2. System, Pass-the-Phone, Boat Mode & Scenario lines for Ezra, Liam, Captain
scenarios = json.load(open("data/scenarios.json", encoding="utf-8"))["scenarios"]
name_map = {
    "helicopter": "Airlift",
    "fire_helicopter": "Fire Chopper",
    "police_helicopter": "Police Chopper",
    "medevac_helicopter": "Med Chopper",
    "sar_helicopter": "Rescue Chopper",
    "skycrane_helicopter": "Skycrane",
}
for kid in ["Ezra", "Liam", "Captain"]:
    for line in [
        f"Roll out, {kid}! Your rescue team is right behind you!",
        f"Patient on board, {kid}! Follow the cross to the hospital.",
        f"You made it, {kid}! The doctors will take care of them.",
        f"Nice driving, {kid}! You made it to the jail.",
        f"Free drive! {kid}, pick any vehicle and explore the town!",
        f"Roll out, {kid}! Follow the arrow to the yellow circle!",
        f"Have fun, {kid}! Touch the grass or road to drive.",
        f"Great work, {kid}!",
        f"Choose a vehicle to paint, {kid}!",
        f"Nice pickup, {kid}! Follow the bars to the jail.",
        f"Welcome, {kid}!",
        f"Pass the phone to {kid}!",
        f"Ahoy, {kid}! Pick a rescue boat and sail Siren Bay!",
        f"Set sail, {kid}! Touch the water to steer your boat!",
        f"Welcome to Siren Grand Prix, {kid}! Pick your favorite racer!",
        f"Three, two, one, GO, {kid}!",
        f"Final lap, {kid}! Go, go, go!",
        f"Watch out, {kid}! A Boss Car is on the track!",
        f"Awesome race, {kid}! Pick a super upgrade for your racer!",
        f"You won the Siren Grand Prix Cup, {kid}! What a champion!",
    ]:
        add("system", line)
    for s in scenarios:
        t = s["vehicle_type"]
        vname = name_map.get(t, t.replace("_", " ").title())
        add("dispatch", f"Calling {kid}! " + s["dispatch_script"])
        add("wrong_vehicle", s["wrong_vehicle_hint"] + " Try the " + vname + "!")
        add("celebration", f"You did it, {kid}! " + s["celebration_line"])
        prompt = s["action_prompt"].replace("TAP ", "HOLD ")
        add("action_prompt", prompt.lower())

# 3. Mini-game, town job and sticker lines
for world in json.load(open("data/minigames.json", encoding="utf-8")).values():
    for game in world.values():
        add("minigame", game["say"])

with open("tools/family_voice_checklist.csv", "w", encoding="utf-8", newline="") as f:
    w = csv.writer(f, lineterminator="\n")
    w.writerow(["file", "role", "text"])
    for k, (r, t) in entries.items():
        w.writerow([k, r, t])


async def render_one(sem: asyncio.Semaphore, fname: str, text: str, out_dir: Path) -> None:
    import edge_tts
    dst = out_dir / fname
    if os.getenv("MISSING_ONLY") and dst.exists() and dst.stat().st_size > 1000:
        return
    spoken = text.replace("&", " and ")
    tmp = out_dir / (fname + ".tmp")
    async with sem:
        for attempt in range(5):
            try:
                comm = edge_tts.Communicate(spoken, VOICE)
                await comm.save(str(tmp))
                if tmp.exists() and tmp.stat().st_size > 1000:
                    tmp.replace(dst)
                    return
            except Exception as e:
                if attempt == 4:
                    raise RuntimeError(f"Failed {fname} ({spoken}): {e}")
                await asyncio.sleep(1.0 * (attempt + 1))


async def render_all() -> None:
    out_dir = Path("voice")
    out_dir.mkdir(exist_ok=True)
    sem = asyncio.Semaphore(CONCURRENCY)
    items = list(entries.items())
    done = 0
    total = len(items)

    async def worker(fname: str, text: str) -> None:
        nonlocal done
        await render_one(sem, fname, text, out_dir)
        done += 1
        if done % 100 == 0 or done == total:
            print(f"Rendered {done}/{total} clips...", flush=True)

    await asyncio.gather(*(worker(k, t) for k, (_r, t) in items))
    # Remove any orphaned mp3 files not in checklist
    for p in out_dir.glob("*.mp3"):
        if p.name not in entries:
            p.unlink()
    for p in out_dir.glob("*.tmp"):
        p.unlink()
    print(f"DONE: {total} voice lines rendered with {VOICE}!", flush=True)


if __name__ == "__main__":
    asyncio.run(render_all())
