# Model card for lessac (medium)

* Language: en_US (English, United States)
* Speakers: 1
* Quality: medium
* Samplerate: 22,050Hz

## Dataset

* URL: https://www.cstr.ed.ac.uk/projects/blizzard/2013/lessac_blizzard2013/
* License: https://www.cstr.ed.ac.uk/projects/blizzard/2013/lessac_blizzard2013/license.html

## Training

Trained from scratch.

Voice model source: https://huggingface.co/rhasspy/piper-voices/tree/main/en/en_US/lessac/medium
Only rendered speech is bundled. To regenerate, install piper-tts==1.9.2 and lameenc==1.9.0 on Linux and run python3 tools/voices.py /path/to/en_US-lessac-medium.onnx with the matching .onnx.json alongside it.
