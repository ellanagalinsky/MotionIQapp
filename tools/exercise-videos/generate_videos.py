#!/usr/bin/env python3
"""
AI exercise-demo pipeline for MotionIQ.

Per exercise (resumable — state lives in exercises.video_status and work/<id>/):
  1. keyframes  — the start still, then the end still rendered as an EDIT of the
                  start still so camera, equipment and planted feet stay identical
  2. audit      — each still is checked against the exercise's pose_spec by a blind
                  describer and two judges; the pair is checked for consistency
  3. video      — first→last frame interpolation (Kling), only if every audit passed
  4. audit      — five frames across the clip are checked the same way
  5. upload     — MP4 + poster → Supabase Storage bucket `exercise-videos`
  6. review     — clips stay `generated` until a human runs --approve / --reject

Money safety: every paid call counts against a per-run ceiling, the run stops on
the first billing or credential error, nothing is rendered for an exercise without
pose_spec checks, and a batch never starts without --ids or --limit.

Usage:
  python3 generate_videos.py --limit 5 --dry-run           # what would run; no calls, no writes
  python3 generate_videos.py --limit 5 --stage keyframes   # stills + audits only (no video spend)
  python3 generate_videos.py --ids EX0001 EX0004           # specific exercises, stills + video
  python3 generate_videos.py --limit 20 --retry-rejected   # include rejected rows, re-render failures
  python3 generate_videos.py --qa-existing --ids EX0001    # audit a clip that already exists
  python3 generate_videos.py --review                      # build and open the local review page
  python3 generate_videos.py --approve EX0001 EX0004
  python3 generate_videos.py --reject EX0040 --reason "bar drifts forward"
  python3 generate_videos.py --load-specs pose_specs/tier1_a.json
  python3 generate_videos.py --status                      # counts by video_status
"""
import argparse
import base64
import builtins
import hashlib
import html
import json
import os
import re
import subprocess
import sys
import threading
import time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import requests

HERE = Path(__file__).resolve().parent
WORK = HERE / "work"
WORK.mkdir(exist_ok=True)


def load_env():
    env_path = HERE / ".env"
    if env_path.exists():
        for line in env_path.read_text().splitlines():
            line = line.strip()
            if line and not line.startswith("#") and "=" in line:
                k, v = line.split("=", 1)
                os.environ.setdefault(k.strip(), v.strip())


load_env()
SUPABASE_URL = os.environ.get("SUPABASE_URL", "").rstrip("/")
SERVICE_KEY = os.environ.get("SUPABASE_SERVICE_ROLE_KEY", "")
OPENAI_KEY = os.environ.get("OPENAI_API_KEY", "")
PROVIDER = os.environ.get("VIDEO_PROVIDER", "kling").lower()
BUCKET = "exercise-videos"

IMAGE_MODELS = [m for m in [os.environ.get("IMAGE_MODEL", "")] if m] + ["gpt-image-2", "gpt-image-1"]
IMAGE_QUALITY = os.environ.get("IMAGE_QUALITY", "high")
# Strongest first. The describer and first judge use the first model, the second
# judge the second, the tie-breaker the third, so their mistakes are less correlated.
QA_MODELS = ([m.strip() for m in os.environ.get("QA_MODELS", "").split(",") if m.strip()]
             or ["gpt-5.5", "gpt-5", "gpt-4.1"])
KLING_MODELS = [m for m in [os.environ.get("KLING_MODEL", "")] if m] + [
    "kling-v3", "kling-v2-6", "kling-v2-5-turbo", "kling-v2-5", "kling-v2-1-master",
]
MAX_KEYFRAME_ATTEMPTS = int(os.environ.get("MAX_KEYFRAME_ATTEMPTS", "3"))
# Non-critical checks that may stay unverified in one audit before the audit fails
MAX_UNVERIFIED = 1
# Bump whenever audit prompts or decision rules change: verdicts recorded under an
# older version are then re-audited instead of trusted.
CHECKER_VERSION = "3"

PNG_MAGIC = b"\x89PNG\r\n\x1a\n"
JPEG_MAGIC = b"\xff\xd8\xff"


class BillingError(Exception):
    """Out of credits or bad credentials. Every further call would fail: stop the run."""


class BudgetExceeded(Exception):
    """A per-run spending ceiling was reached: stop the run."""


class ProviderError(Exception):
    """A provider failed for this exercise; the rest of the batch can continue."""


class AuditError(Exception):
    """The checker could not produce a usable verdict. Never a pass, never a reason to re-render."""


class ModelUnavailable(Exception):
    pass


_tls = threading.local()


def say(*parts, file=None):
    """print() that, inside a worker, collects lines to print as one block."""
    text = " ".join(str(p) for p in parts)
    lines = getattr(_tls, "lines", None)
    if lines is not None and file is None:
        lines.append(text)
    else:
        builtins.print(text, file=file or sys.stdout, flush=True)


def die(msg):
    say(f"error: {msg}", file=sys.stderr)
    sys.exit(1)


class Spend:
    """Counts every paid call against per-run ceilings, so a miscalibrated checker
    or a long batch can only waste a bounded amount."""
    KINDS = ("renders", "checks", "videos")

    def __init__(self):
        self.limit = dict.fromkeys(self.KINDS, 0)
        self.used = dict.fromkeys(self.KINDS, 0)
        self.tokens = {}
        self.lock = threading.Lock()
        self.stopped = None

    def charge(self, kind):
        with self.lock:
            if self.stopped:
                raise BudgetExceeded(f"run stopped: {self.stopped}")
            if self.used[kind] >= self.limit[kind]:
                raise BudgetExceeded(f"{kind} ceiling reached ({self.limit[kind]}); "
                                     f"rerun to continue, or raise --max-{kind}")
            self.used[kind] += 1

    def stop(self, why):
        with self.lock:
            self.stopped = self.stopped or why

    def add_tokens(self, model, usage):
        if usage:
            with self.lock:
                t = self.tokens.setdefault(model, [0, 0])
                t[0] += usage.get("prompt_tokens", 0)
                t[1] += usage.get("completion_tokens", 0)

    def summary(self):
        lines = [f"   {k}: {self.used[k]} of {self.limit[k]} allowed" for k in self.KINDS]
        lines += [f"   {m}: {i:,} tokens in, {o:,} out" for m, (i, o) in self.tokens.items()]
        return "\n".join(lines)


SPEND = Spend()


# ---------------------------------------------------------------- Files

def sha(path: Path):
    return hashlib.sha256(path.read_bytes()).hexdigest()[:16]


def write_atomic(path: Path, data: bytes):
    # A kill mid-write must never leave a truncated file that a later run trusts
    tmp = path.with_name(path.name + ".part")
    tmp.write_bytes(data)
    tmp.replace(path)


def read_json(path: Path):
    try:
        return json.loads(path.read_text())
    except (OSError, ValueError):
        return {}


def write_json(path: Path, obj):
    write_atomic(path, json.dumps(obj, indent=2).encode())


def valid_image(path: Path):
    try:
        with path.open("rb") as f:
            head = f.read(8)
        return path.stat().st_size > 10_000 and (head.startswith(PNG_MAGIC) or head.startswith(JPEG_MAGIC))
    except OSError:
        return False


def valid_mp4(path: Path):
    try:
        with path.open("rb") as f:
            head = f.read(12)
        return path.stat().st_size > 50_000 and head[4:8] == b"ftyp"
    except OSError:
        return False


def archive(path: Path):
    """Move a replaced file aside. Paid output is never deleted."""
    d = path.parent / "archive"
    d.mkdir(exist_ok=True)
    path.replace(d / f"{path.stem}-{sha(path)[:8]}{path.suffix}")


def keyframe_dir(eid):
    d = WORK / eid / "keyframes"
    old = WORK / eid / "v2"  # preview folder from before previews and live runs shared one location
    if old.exists() and not d.exists():
        old.rename(d)
    d.mkdir(parents=True, exist_ok=True)
    return d


# ---------------------------------------------------------------- Supabase

def sb_headers(extra=None):
    h = {"apikey": SERVICE_KEY, "Authorization": f"Bearer {SERVICE_KEY}"}
    if extra:
        h.update(extra)
    return h


def fetch_exercises(ids=None, statuses=("none",), limit=None):
    params = {
        "select": "exercise_id,name,video_status,video_url,poster_url,video_prompt,video_qa,strength_tier,pose_spec",
        "stage": "is.null",
        # Tier 1 compounds first (most-seen lifts), then 2, 3, 4; untiered
        # rehab/prehab/mobility rows last. Name order inside a tier.
        "order": "strength_tier.asc.nullslast,name.asc",
    }
    if ids:
        params["exercise_id"] = "in.(" + ",".join(ids) + ")"
    else:
        params["video_status"] = "in.(" + ",".join(statuses) + ")"
    if limit:
        params["limit"] = str(limit)
    r = requests.get(f"{SUPABASE_URL}/rest/v1/exercises", headers=sb_headers(), params=params, timeout=60)
    r.raise_for_status()
    return r.json()


def update_exercise(exercise_id, **fields):
    fields["video_updated_at"] = time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())
    r = requests.patch(
        f"{SUPABASE_URL}/rest/v1/exercises",
        headers=sb_headers({"Content-Type": "application/json", "Prefer": "return=representation"}),
        params={"exercise_id": f"eq.{exercise_id}", "select": "exercise_id"},
        data=json.dumps(fields),
        timeout=60,
    )
    r.raise_for_status()
    if not r.json():
        raise ProviderError(f"no exercise has the id {exercise_id}")


def upload(path: Path, object_name: str, content_type: str) -> str:
    r = requests.post(
        f"{SUPABASE_URL}/storage/v1/object/{BUCKET}/{object_name}",
        headers=sb_headers({"Content-Type": content_type, "x-upsert": "true"}),
        data=path.read_bytes(),
        timeout=300,
    )
    r.raise_for_status()
    return f"{SUPABASE_URL}/storage/v1/object/public/{BUCKET}/{object_name}"


# ---------------------------------------------------------------- Pose specs

SPEC_TEXT_FIELDS = ("equipment", "start_pose", "mid_pose", "end_pose", "motion")


def spec_problems(spec):
    """Why a pose spec cannot drive the pipeline, or [] if it can."""
    if not isinstance(spec, dict):
        return ["not an object"]
    bad = [f"missing {k}" for k in SPEC_TEXT_FIELDS if not str(spec.get(k) or "").strip()]
    if spec.get("camera") not in CAMERAS:
        bad.append("camera must be side, front or three_quarter")
    checks = spec.get("checks") if isinstance(spec.get("checks"), dict) else {}
    for phase in ("start", "mid", "end"):
        items = checks.get(phase)
        if not isinstance(items, list) or not items or not all(isinstance(c, str) and c.strip() for c in items):
            bad.append(f"checks.{phase} needs at least one check")
    return bad


def fingerprint(ex):
    blob = json.dumps(ex["pose_spec"], sort_keys=True) + CHECKER_VERSION
    return hashlib.sha256(blob.encode()).hexdigest()[:16]


# ---------------------------------------------------------------- Prompts

CAMERAS = {
    "side": "exact side profile, athlete facing right, camera at hip height",
    "front": "straight-on front view, camera at chest height",
    "three_quarter": "three-quarter front view, camera at hip height",
}

# The brief every prompt opens with, in the voice of the people who would sign off a
# demonstration. Everything below it follows tools/exercise-videos/PROMPT_TEMPLATE.md.
ROLE = ("ROLE: Clinical exercise demonstration for a physical-therapy and strength-training app, supervised by a "
        "physical therapist and a certified strength coach. Technique is textbook, conservative and anatomically "
        "exact. Nothing stylised, nothing athletic for show.")

STUDIO = " Plain light-grey studio, soft even light, floor visible under the feet, nothing else in the room."

RULES = ("No text, logos, watermarks or other people. Correct anatomy: one head, two arms, two legs, five fingers per "
         "hand. Bars straight, plates round, nothing floating or passing through the body.")

NEGATIVE = ("extra limbs, deformed hands, morphing, equipment changing size, floating equipment, bending bar, "
            "feet sliding, camera movement, zoom, cut, second person, text, watermark, blur")

DEFAULT_PLANTED = ("every point where the athlete touches the floor or fixed equipment at the start (feet, hands, back); "
                   "only equipment the athlete holds moves, and it moves with the athlete")

# Characters each video provider accepts in a prompt
PROMPT_LIMITS = {"kling": 2500, "runway": 1000}


def shot(ex):
    return (f"SHOT, fixed for the whole clip: {CAMERAS[ex['pose_spec']['camera']]}, locked off, no zoom, no cut, no "
            f"camera movement.{STUDIO} One adult athlete in a grey t-shirt, black shorts and black trainers, the person "
            "in the reference photo. Whole body and all equipment inside the frame with margin on every side.")


def equipment(ex):
    return f"EQUIPMENT: {ex['pose_spec']['equipment']}{EQUIPMENT_RULE}"


def planted(ex):
    text = (ex["pose_spec"].get("planted") or "").strip().rstrip(".") or DEFAULT_PLANTED
    return f"PLANTED, never moves: {text}."


def faults(ex):
    spec = ex["pose_spec"]
    own = f"{spec['avoid'].strip().rstrip('.')}; " if spec.get("avoid") else ""
    text = f"MUST NOT SHOW: {own}{GENERIC_FAULTS}"
    if (ex.get("video_prompt") or "").startswith("REJECTED: "):
        text += f" A reviewer rejected an earlier version for this reason, which must be fixed: {ex['video_prompt'][10:]}"
    return text


def build_prompts(ex):
    """The start still, the end still (an edit of the start still) and the video prompt
    for one exercise, all from its pose spec and all in the PROMPT_TEMPLATE.md format, so
    the three describe one scene in one voice."""
    spec = ex["pose_spec"]
    name = ex["name"]
    start = "\n".join([
        ROLE,
        f"STILL: the START of \"{name}\", the first frame of the clip, as a photograph.",
        shot(ex), equipment(ex),
        f"POSE at the START: {spec['start_pose']}",
        faults(ex),
    ])
    end = "\n".join([
        ROLE,
        f"EDIT: turn the first photograph, the START of \"{name}\", into the END of the same repetition. Keep it the "
        "same photograph: identical camera, framing, background, lighting, athlete and clothing (the second photograph "
        "shows the same athlete, for identity only), and every piece of equipment in the same place, at the same size, "
        "with the same plates. Change only the athlete's body and the equipment the athlete holds.",
        shot(ex), equipment(ex), planted(ex),
        f"POSE at the END: {spec['end_pose']}",
        faults(ex),
    ])
    video = "\n".join([
        ROLE, shot(ex), equipment(ex), planted(ex),
        "MOVEMENT, one slow controlled repetition. This clip shows the part from START to END over 5 seconds; the "
        "return is not shown.",
        f"0 s START: {spec['start_pose']}",
        f"2.5 s MIDPOINT: {spec['mid_pose']}",
        f"5 s END: {spec['end_pose']}",
        f"PATH: {spec['motion']}",
        "TEMPO: smooth, even speed, no bounce.",
        faults(ex),
    ])
    return start, end, video


EQUIPMENT_RULE = (" Equipment stays rigid, the same size and in the same place for the entire clip; only what the "
                  "athlete holds moves, and it moves with the athlete.")
GENERIC_FAULTS = ("equipment changing size or position, feet sliding, a second person, extra or deformed limbs or hands, "
                  "bent bars, floating equipment, text, logos, watermarks.")


def fit_prompt(prompt, limit, frames):
    """Shorten a video prompt to a provider's limit by dropping the least visual parts
    first: with the two stills supplied, the written START and END positions go first
    (the frames carry them), then the ROLE line, the studio sentence, the boilerplate,
    and finally the PATH text is trimmed at a sentence end. MUST NOT SHOW is never cut."""
    def path_trimmed(text, room):
        line = re.search(r"^PATH: ([^\n]*)$", text, flags=re.M)
        if not line or room <= 0:
            return text
        sentences = re.split(r"(?<=\.) ", line.group(1))
        kept = ""
        for sentence in sentences:
            if len(kept) + len(sentence) + 1 > room:
                break
            kept = f"{kept} {sentence}".strip()
        return text.replace(line.group(0), f"PATH: {kept or sentences[0][:room]}")

    steps = []
    if frames:
        steps.append(lambda t: re.sub(r"^5 s END: [^\n]*$", "5 s END: the position in the last frame.",
                                      re.sub(r"^0 s START: [^\n]*$", "0 s START: the position in the first frame.", t, flags=re.M),
                                      flags=re.M))
    steps += [
        lambda t: re.sub(r"^ROLE: [^\n]*\n", "", t, flags=re.M),
        lambda t: t.replace(STUDIO, ""),
        lambda t: (t.replace(EQUIPMENT_RULE, " Equipment stays rigid and in place; only what the athlete holds moves.")
                   .replace(f"PLANTED, never moves: {DEFAULT_PLANTED}.", "PLANTED, never moves: every contact point with the floor or fixed equipment at the start.")
                   .replace(GENERIC_FAULTS, "equipment changing size or position, feet sliding, a second person, extra limbs, text.")),
    ]
    p = prompt
    for step in steps:
        if len(p) <= limit:
            return p
        p = step(p)
    if len(p) > limit:
        line = re.search(r"^PATH: ([^\n]*)$", p, flags=re.M)
        p = path_trimmed(p, len(line.group(1)) - (len(p) - limit) if line else 0)
    return p if len(p) <= limit else p[:limit - 1].rsplit(" ", 1)[0] + "…"


# ---------------------------------------------------------------- OpenAI

def openai_post(path, **kw):
    """POST to the OpenAI API, backing off on rate limits and server errors.
    Billing and credential failures raise BillingError so the whole run stops."""
    headers = {"Authorization": f"Bearer {OPENAI_KEY}", **kw.pop("headers", {})}
    r, last = None, None
    for wait in (0, 5, 20, 60):
        time.sleep(wait)
        try:
            r = requests.post(f"https://api.openai.com/v1/{path}", headers=headers, **kw)
        except requests.RequestException as e:
            last = e
            continue
        text = r.text.lower()
        if r.status_code == 401:
            raise BillingError("OpenAI rejected the API key")
        if r.status_code == 429 and any(k in text for k in ("insufficient_quota", "no credits", "billing")):
            raise BillingError("the OpenAI account has no credits remaining")
        if r.status_code != 429 and r.status_code < 500:
            return r
    if r is None:
        raise ProviderError(f"OpenAI unreachable: {last}")
    return r


def model_unavailable(r):
    return r.status_code in (400, 403, 404) and bool(re.search(
        r"model_not_found|model.{0,60}(does not exist|not found|not available|no access|do not have access|discontinued)",
        r.text, re.I | re.S))


_input_fidelity = {"supported": True}


def _image_call(model, prompt, reference_paths, size):
    if not reference_paths:
        return openai_post("images/generations", headers={"Content-Type": "application/json"},
                           json={"model": model, "prompt": prompt, "size": size, "quality": IMAGE_QUALITY, "n": 1},
                           timeout=600)
    files = [("image[]", (p.name, p.read_bytes(), "image/png")) for p in reference_paths]
    data = {"model": model, "prompt": prompt, "size": size, "quality": IMAGE_QUALITY, "n": 1}
    if _input_fidelity["supported"]:
        # Keeps the provided photograph's details instead of re-imagining the scene
        r = openai_post("images/edits", data={**data, "input_fidelity": "high"}, files=files, timeout=600)
        if not (r.status_code == 400 and "input_fidelity" in r.text):
            return r
        _input_fidelity["supported"] = False
    return openai_post("images/edits", data=data, files=files, timeout=600)


def openai_image(prompt, reference_paths=(), size="1024x1024", out_path=None):
    if not OPENAI_KEY:
        die("OPENAI_API_KEY missing")
    SPEND.charge("renders")
    last = "no image model is available to this account"
    for model in list(IMAGE_MODELS):
        r = _image_call(model, prompt, reference_paths, size)
        if r.status_code < 400:
            data = base64.b64decode(r.json()["data"][0]["b64_json"])
            if not data.startswith((PNG_MAGIC, JPEG_MAGIC)):
                raise ProviderError(f"{model} returned something that is not an image")
            write_atomic(out_path, data)
            return out_path
        last = f"{model}: {r.status_code} {r.text[:300]}"
        if not model_unavailable(r):
            break
        say(f"   image model {model} unavailable, trying next")
        if model in IMAGE_MODELS:
            IMAGE_MODELS.remove(model)
    raise ProviderError(f"OpenAI image error → {last}")


def ensure_reference() -> Path:
    ref = WORK / "reference.png"
    if valid_image(ref):
        return ref
    say("Generating demonstrator reference image…")
    prompt = (
        "Full-body portrait of a fit adult athlete standing relaxed, arms at sides, facing three-quarters toward the "
        "camera, grey t-shirt, black shorts, black trainers, plain light-grey studio, soft even light, whole body in "
        "frame. This person will be reused as the model for every exercise demonstration; make features distinctive "
        f"but neutral. {RULES}"
    )
    return openai_image(prompt, size="1024x1536", out_path=ref)


def vision_json(model, text, image_paths):
    """One vision request → parsed JSON."""
    SPEND.charge("checks")
    content = [{"type": "text", "text": text}]
    for p in image_paths:
        mime = "image/png" if p.suffix == ".png" else "image/jpeg"
        uri = f"data:{mime};base64," + base64.b64encode(p.read_bytes()).decode()
        content.append({"type": "image_url", "image_url": {"url": uri, "detail": "high"}})
    r = openai_post("chat/completions", headers={"Content-Type": "application/json"}, timeout=300,
                    json={"model": model, "response_format": {"type": "json_object"},
                          "messages": [{"role": "user", "content": content}]})
    if r.status_code >= 400:
        if model_unavailable(r):
            raise ModelUnavailable(model)
        raise AuditError(f"{model}: {r.status_code} {r.text[:200]}")
    try:
        body = r.json()
        SPEND.add_tokens(model, body.get("usage"))
        return json.loads(body["choices"][0]["message"]["content"])
    except (KeyError, IndexError, TypeError, ValueError) as e:
        raise AuditError(f"{model} returned an unreadable reply: {e}")


ROLE_ORDER = {"describe": 0, "judge_a": 0, "judge_b": 1, "tiebreak": 2}


def role_model(role):
    if not QA_MODELS:
        raise AuditError("no vision model is available to this account")
    i = ROLE_ORDER[role]
    # With too few models the tie-breaker falls back to the strongest one, not the second judge's
    return QA_MODELS[i] if i < len(QA_MODELS) else QA_MODELS[0]


def ask(role, text, image_paths, model=None):
    """Send one request to `model`, or to the model that plays `role`. Returns (model, reply)."""
    while QA_MODELS:
        m = model if model in QA_MODELS else role_model(role)
        try:
            return m, vision_json(m, text, image_paths)
        except ModelUnavailable:
            say(f"   vision model {m} unavailable, dropping it")
            if m in QA_MODELS:
                QA_MODELS.remove(m)
            model = None
    raise AuditError("no vision model is available to this account")


# ---------------------------------------------------------------- Form QA

# Checks about WHERE equipment is, what it touches and what the hands hold define
# the exercise, so a single "fail" vote fails them. A check can override this guess
# by starting with "!" (zero tolerance) or "~" (normal tolerance).
CRITICAL = re.compile(
    r"\b(barbell|bar|dumbbells?|kettlebell|plates?|box|bench|rack|safety|handles?|grip|grips|hands?|palms?|cable|rope|"
    r"band|rings?|straps?|pad|pads|platform|wedge|sled|machine|landmine|blocks?|pins?|seated|buttocks|"
    r"contact|touching|resting|rests)\b", re.I)

CAMERA_CHECKS = {
    "side": "!The camera sees the athlete in side profile: from the side, not from the front, the back or a diagonal",
    "front": "!The camera faces the athlete straight on from the front, not from the side or a diagonal",
    "three_quarter": "!The camera sees the athlete from the front or a front diagonal, not from behind",
}

UNIVERSAL_CHECKS = [
    "!Exactly one person is visible, with no extra, missing-looking or deformed limbs or hands (a limb hidden behind the body or equipment is fine)",
    "!All equipment is solid and correctly shaped: bars are straight, nothing is floating, melting or passing through the body",
    "~The body from head to feet is inside the frame (equipment may extend past the edge; a body part hidden behind equipment is fine)",
]

# {all} becomes "both images" for a keyframe pair and "every image" for frames of a clip
SEQUENCE_CHECKS = [
    "!The same person in the same clothing appears in {all}",
    "!Every piece of equipment is the same in {all}: same type, same size relative to the athlete, same number and size of plates",
    "!Any fixed equipment (rack, bench, box, blocks, mounted bar, machine) sits in the same place in the frame at the same size in {all}; pass if there is none",
    "!The camera angle and distance are the same in {all}",
    "~Feet, hands or other body parts that stay planted during this exercise are in the same place in the frame in {all}, within about 5 percent of the image width (a shift of a shoe length or more fails)",
    "~The background and floor are the same in {all}",
]

VERDICTS = ("pass", "fail", "cannot_tell")


def parse_check(text, about):
    if text[:1] in "!~":
        return {"text": text[1:].strip(), "critical": text[0] == "!", "about": about}
    return {"text": text, "critical": bool(CRITICAL.search(text)), "about": about}


def phase_checks(ex, phase, about):
    """What must be true in the one frame that shows this phase of the repetition."""
    return [parse_check(c, about) for c in ex["pose_spec"]["checks"][phase]]


def constant_checks(ex, about):
    """What must be true in every frame of this exercise."""
    spec = ex["pose_spec"]
    texts = list(spec["checks"].get("always", [])) + [CAMERA_CHECKS[spec["camera"]]] + UNIVERSAL_CHECKS
    return [parse_check(c, about) for c in texts]


def sequence_checks(about, wording):
    return [parse_check(c.replace("{all}", wording), about) for c in SEQUENCE_CHECKS]


BLIND_DESCRIBE = (
    "You will see one or more photographs of a person exercising, in order. You are NOT told what exercise it is meant "
    "to be: report only what is physically in each image, as measurements. Reply with JSON only:\n"
    '{"images": [one object per image, in order, each with: '
    '"camera_view": "side|front|three-quarter|back", '
    '"body_position": "standing|squatting|seated|lying on back|lying face down|hanging|kneeling|hinged forward|other, plus one sentence", '
    '"joint_angles": "hips, knees, elbows: straight / slightly bent / about 90 degrees / deeply bent, each side if visible", '
    '"spine": "straight, rounded or arched; angle of the torso from vertical in degrees", '
    '"equipment": [{"item": "...", "height_relative_to_body": "the body landmark it is level with: ankle|shin|knee|thigh|hip|waist|chest|shoulder|neck|head|overhead", '
    '"touching_body_parts": "exact body parts in physical contact with it, or none", "resting_on": "floor|rack|bench|box|hands only|body|..."}], '
    '"hands": "where each visible hand is, what exactly it grips, which way the palms face", '
    '"feet": "where the feet are in the frame, flat or on toes", '
    '"body_contact_with_supports": "which body parts touch a bench, box, floor or pad", '
    '"defects": "anatomical or physical impossibilities, cropped body parts, or none"], '
    '"differences": "with more than one image: every difference between them other than the athlete\'s body pose (person or '
    'clothing, equipment type, size, number or position, camera angle or distance, background, where planted feet or hands '
    'are); with one image: none"}'
)

JUDGE_RULES = (
    "You are a strength coach auditing still frames for a published, patient-facing exercise library. A wrong frame that "
    "passes will be shown to patients as correct technique; a correct frame that fails wastes money on a re-render. Judge "
    "what the images show, not what they are meant to show.\n"
    "Give each numbered check one verdict:\n"
    '- "pass": the image shows it.\n'
    '- "fail": the image shows something different.\n'
    '- "cannot_tell": the camera angle or an occlusion genuinely hides it.\n'
    "Rules: (a) For a check about where equipment is or what it touches, first name the body landmark the equipment is "
    "actually level with and the body part it actually touches; if that differs from the check it is \"fail\". A bar at "
    "waist or hip height is NOT on the upper back. Hands resting on a rack are NOT gripping a bar. Equipment that should "
    "touch the body or a support but shows a visible gap is \"fail\". (b) Posture wording has normal coaching tolerance: "
    "\"straight\" knees or elbows include a soft, unlocked joint; \"about\" or \"parallel\" allow roughly 10 degrees either "
    "way; \"upright\" allows a few degrees of lean. Do not fail a posture check over a difference a coach standing in the "
    "room would not correct. (c) A check about more than one image passes only if it holds for all of them; name the "
    "image that breaks it.\n"
)

REPLY_FORMAT = ('\nReply with JSON only: {"results": [{"n": 1, "evidence": "what the image actually shows, at most 25 words", '
                '"verdict": "pass"}]} with exactly one entry per numbered check.')


def parse_votes(reply, n):
    """One vote per check. Anything missing, misnumbered or outside the three
    verdicts is 'invalid': an unreadable answer must never count as a pass."""
    by_n = {}
    items = reply.get("results") if isinstance(reply, dict) else None
    for item in items if isinstance(items, list) else []:
        if not isinstance(item, dict):
            continue
        try:
            k = int(str(item.get("n")).strip())
        except ValueError:
            continue
        verdict = str(item.get("verdict", "")).strip().lower().replace(" ", "_").replace("-", "_")
        by_n[k] = {"verdict": verdict if verdict in VERDICTS else "invalid",
                   "evidence": str(item.get("evidence") or "")[:200]}
    return [by_n.get(i + 1, {"verdict": "invalid", "evidence": "no answer"}) for i in range(n)]


def get_votes(role, text, image_paths, n):
    """One vote per check from the model that plays `role`. A model that twice fails to
    answer every check is swapped for the next available model, never guessed around."""
    first = role_model(role)
    for model in [first] + [m for m in QA_MODELS if m != first]:
        for _ in range(2):
            used, reply = ask(role, text, image_paths, model=model)
            votes = parse_votes(reply, n)
            if all(v["verdict"] != "invalid" for v in votes):
                return used, votes
            shape = len(reply.get("results", [])) if isinstance(reply, dict) and isinstance(reply.get("results"), list) else "no results list"
            say(f"   {used} gave an unusable reply ({shape} for {n} checks); asking again")
    raise AuditError(f"no vision model gave a usable verdict for every check ({n} checks)")


def decide(check, verdicts):
    """From two or three votes. A critical check fails on any "fail" vote; every
    check needs two "pass" votes to pass."""
    passes, fails = verdicts.count("pass"), verdicts.count("fail")
    if fails and (check["critical"] or fails >= 2):
        return "fail"
    if passes >= 2:
        return "pass"
    return "unverified"


def numbered(checks):
    return "\n".join(f"{i + 1}. [{c['about']}] {c['text']}" for i, c in enumerate(checks))


def audit(ex, images, checks, intended):
    """Audit frames against checks. images: [(label, path)].

    Reviewers are arranged so one agreeable model cannot wave a wrong frame through:
      - a describer who is NOT told the exercise, so it cannot see what it expects to;
      - judge A, who gets the images and that description;
      - judge B, a different model, who gets the images only;
      - a third model that settles only the checks the two judges left undecided.
    """
    paths = [p for _, p in images]
    legend = "\n".join(f"Image {i + 1}: {label}" for i, (label, _) in enumerate(images))
    m_desc, seen = ask("describe", BLIND_DESCRIBE, paths)
    brief = (f"{JUDGE_RULES}\nExercise: {ex['name']}.\n{legend}\nIntended: {intended}\n"
             f"Equipment: {ex['pose_spec']['equipment']}\n")
    observer = ("\nAn independent observer who was not told the exercise described the images as:\n"
                f"{json.dumps(seen)}\nUse that as evidence; the images decide.\n")
    m_a, a = get_votes("judge_a", brief + observer + "\nChecks:\n" + numbered(checks) + REPLY_FORMAT, paths, len(checks))
    m_b, b = get_votes("judge_b", brief + "\nChecks:\n" + numbered(checks) + REPLY_FORMAT, paths, len(checks))
    votes = [[a[i], b[i]] for i in range(len(checks))]

    open_idx = [i for i, c in enumerate(checks)
                if decide(c, [v["verdict"] for v in votes[i]]) == "unverified"]
    m_c = None
    if open_idx:
        dispute = "\n".join(
            f"{k + 1}. [{checks[i]['about']}] {checks[i]['text']}\n"
            f"   Reviewer 1 said {votes[i][0]['verdict']}: {votes[i][0]['evidence']}\n"
            f"   Reviewer 2 said {votes[i][1]['verdict']}: {votes[i][1]['evidence']}"
            for k, i in enumerate(open_idx))
        m_c, c = get_votes("tiebreak", brief + "\nTwo reviewers did not agree on these checks. Look at the images "
                           "yourself and settle each one:\n" + dispute + REPLY_FORMAT, paths, len(open_idx))
        for k, i in enumerate(open_idx):
            votes[i].append(c[k])

    results = []
    for check, vs in zip(checks, votes):
        verdicts = [v["verdict"] for v in vs]
        shown = next((v["evidence"] for v in vs if v["verdict"] != "pass"), vs[0]["evidence"])
        results.append({"check": check["text"], "about": check["about"], "critical": check["critical"],
                        "votes": verdicts, "decision": decide(check, verdicts), "observed": shown})
    unverified = [r for r in results if r["decision"] == "unverified"]
    passed = (all(r["decision"] != "fail" for r in results)
              and not any(r["critical"] for r in unverified)
              and len(unverified) <= MAX_UNVERIFIED)
    if m_a == m_b:
        say(f"   note: both judges were {m_a}; their votes are not independent")
    return {"passed": passed, "results": results, "differences": seen.get("differences") if isinstance(seen, dict) else None,
            "models": {"describer": m_desc, "judge_a": m_a, "judge_b": m_b, "tiebreak": m_c},
            "checked_at": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())}


def blocking(result):
    """The results that stop this audit from passing."""
    if result["passed"]:
        return []
    unverified = [r for r in result["results"] if r["decision"] == "unverified"]
    loose = unverified if len(unverified) > MAX_UNVERIFIED else [r for r in unverified if r["critical"]]
    return [r for r in result["results"] if r["decision"] == "fail"] + loose


def rank(result):
    bad = blocking(result)
    return (sum(1 for r in bad if r["critical"]), len(bad))


def report(label, result):
    bad = blocking(result)
    n = len(result["results"])
    say(f"   {label}: {'PASSED' if result['passed'] else 'failed'} ({n - len(bad)}/{n} checks)")
    for r in bad:
        say(f"      ✗ [{r['about']}] {r['check']}  — {r['decision']}; saw: {r['observed']}")


def reasons(label, result):
    return [f"{label} [{r['about']}] {r['check']} ({r['decision']}; saw: {r['observed']})" for r in blocking(result)]


def audit_start(ex, path):
    spec = ex["pose_spec"]
    checks = phase_checks(ex, "start", "image 1") + constant_checks(ex, "image 1")
    return audit(ex, [("the START of the repetition", path)], checks,
                 f"Image 1 should show: {spec['start_pose']}")


def audit_end(ex, start, path):
    spec = ex["pose_spec"]
    checks = (phase_checks(ex, "end", "image 2") + constant_checks(ex, "image 2")
              + sequence_checks("images 1 and 2", "both images"))
    return audit(ex, [("the START of the repetition, already accepted", start),
                      ("the END of the range of motion", path)], checks,
                 f"Image 2 should show: {spec['end_pose']} Movement from image 1 to image 2: {spec['motion']} {planted(ex)}")


def corrections(failed, kept):
    """Correction text for the next render. It states what must be true rather than
    describing the rejected image (which would reinforce it), and it carries every
    failure so far plus the exercise-defining points already right, so fixing one
    requirement is not paid for with another."""
    text = (" IMPORTANT: an earlier version of this image was rejected. In the new image all of these must be true: "
            + " ".join(f"({i + 1}) {c}." for i, c in enumerate(failed)))
    if kept:
        text += " Keep these, which were already right: " + " ".join(f"{c}." for c in kept)
    return text


def render_checked(ex, label, prompt, refs, out: Path, run_audit, save, best=None):
    """Render → audit → re-render with corrections until it passes or attempts run
    out, keeping the best attempt. `best` is an already-audited image at `out`,
    which a worse re-render must not replace. `save` records the best verdict, and
    is called even when the run is stopped part-way, so nothing audited is lost."""
    spent = []  # audited and beaten: safe to clear away

    def consider(path, tag):
        nonlocal best
        result = run_audit(path)
        report(f"{label} keyframe, {tag}", result)
        if best is None or rank(result) < rank(best[1]):
            if best is not None and best[0] != out:
                spent.append(best[0])
            best = (path, result)
        else:
            spent.append(path)
        return result["passed"]

    tries = sorted(out.parent.glob(f"{out.stem}_try*.png"))
    index = max([int(re.search(r"_try(\d+)", t.name).group(1)) for t in tries], default=0)
    done, failed = False, []
    try:
        # Renders that an interrupted run paid for but never audited come first
        for left in tries:
            if not done and valid_image(left):
                done = consider(left, "render left by an earlier run")
        for attempt in range(1, MAX_KEYFRAME_ATTEMPTS + 1):
            if done:
                break
            feedback = ""
            if best:
                failed += [r["check"] for r in blocking(best[1]) if r["check"] not in failed]
                kept = [r["check"] for r in best[1]["results"] if r["critical"] and r["decision"] == "pass"]
                feedback = corrections(failed, kept)
            tmp = out.with_name(f"{out.stem}_try{index + attempt}.png")
            openai_image(prompt + feedback, refs, out_path=tmp)
            try:
                done = consider(tmp, f"attempt {attempt}")
            except Exception:
                # The render is paid for. Leave it where the next run will audit it instead of buying another.
                if best is None and not out.exists():
                    tmp.replace(out)
                raise
    finally:
        if best is not None:
            if best[0] != out:
                best[0].replace(out)
            save(best[1])
        for t in spent:
            t.unlink(missing_ok=True)
    if best is None:
        raise ProviderError("no keyframe could be rendered")
    return best[1]


def make_keyframes(ex, reference: Path, retry_failed=False):
    """Returns (start, end, passed, why). Verdicts are trusted only for the exact
    image and the exact spec and checker version they were given for."""
    d = keyframe_dir(ex["exercise_id"])
    start_p, end_p, video_p = build_prompts(ex)
    write_json(d / "prompts.json", {"start": start_p, "end": end_p, "video": video_p})
    start, end = d / "start.png", d / "end.png"
    qa_path = d / "keyframe_qa.json"
    qa = read_json(qa_path)
    if qa.get("spec") != fingerprint(ex):
        qa = {"spec": fingerprint(ex)}

    def settle(phase, out, prompt, refs, run_audit, **tie):
        def save(result):
            qa[phase] = {**result, "image": sha(out), **tie}
            write_json(qa_path, qa)

        rec = qa.get(phase) or {}
        usable = valid_image(out)
        # An end frame rendered from a different start frame belongs to a different photograph
        stale = usable and any(k in rec and rec[k] != v for k, v in tie.items())
        best = None
        if usable and not stale:
            judged = rec.get("image") == sha(out) and "passed" in rec
            if judged and (rec["passed"] or not retry_failed):
                return rec
            result = rec if judged else run_audit(out)
            if not judged:
                report(f"existing {phase} keyframe", result)
            if result["passed"]:
                save(result)
                return qa[phase]
            best = (out, result)
        render_checked(ex, phase, prompt, refs, out, run_audit, save, best)
        return qa[phase]

    s = settle("start", start, start_p, [reference], lambda p: audit_start(ex, p))
    if not s["passed"]:
        # No end frame is bought for a start frame that is already wrong
        return start, end, False, reasons("start keyframe:", s)
    e = settle("end", end, end_p, [start, reference], lambda p: audit_end(ex, start, p), based_on=sha(start))
    return start, end, e["passed"], reasons("end keyframe:", e)


FRAME_POINTS = ("0.03", "0.27", "0.5", "0.73", "0.97")


def extract_frames(clip: Path, d: Path):
    extractor = WORK / ".bin" / "extract_frames"
    if not extractor.exists():
        extractor.parent.mkdir(exist_ok=True)
        subprocess.run(["swiftc", "-O", str(HERE / "extract_frames.swift"), "-o", str(extractor)],
                       check=True, capture_output=True)
    d.mkdir(exist_ok=True)
    subprocess.run([str(extractor), str(clip), str(d)] + list(FRAME_POINTS), check=True, capture_output=True)
    return [d / f"frame{i}.jpg" for i in range(len(FRAME_POINTS))]


def check_video(ex, clip: Path):
    """Audit the clip at its beginning, middle and end, and at two points in
    between, where a video model's mistakes appear: the first and last frames are
    close to the keyframes that were already audited."""
    spec = ex["pose_spec"]
    frames = extract_frames(clip, clip.parent / "qa")
    labels = ["the clip at its START", "a quarter of the way through", "the MIDDLE of the movement",
              "three quarters of the way through", "the clip at its END"]
    checks = (phase_checks(ex, "start", "image 1") + phase_checks(ex, "mid", "image 3")
              + phase_checks(ex, "end", "image 5") + constant_checks(ex, "every image")
              + sequence_checks("across the images", "every image"))
    result = audit(ex, list(zip(labels, frames)), checks,
                   f"Image 1 should show: {spec['start_pose']} Image 3 should show: {spec['mid_pose']} "
                   f"Image 5 should show: {spec['end_pose']} Movement: {spec['motion']} {planted(ex)}")
    report("video", result)
    result["failures"] = reasons("video:", result)
    write_json(clip.parent / "qa" / "video_qa.json", result)
    return result


# ---------------------------------------------------------------- Video providers

def kling_token():
    # Newer Kling consoles issue a single API key used directly as a Bearer token;
    # older ones issue an access/secret pair that must be signed into a JWT.
    single = os.environ.get("KLING_API_KEY", "").strip()
    if single and single != "PASTE_HERE":
        return single
    import hmac
    ak = os.environ.get("KLING_ACCESS_KEY", "")
    sk = os.environ.get("KLING_SECRET_KEY", "")
    if not ak or not sk or "PASTE_HERE" in (ak, sk):
        raise BillingError("set KLING_API_KEY (single key) or KLING_ACCESS_KEY + KLING_SECRET_KEY in .env")

    def b64url(b):
        return base64.urlsafe_b64encode(b).rstrip(b"=").decode()

    now = int(time.time())
    header = b64url(json.dumps({"alg": "HS256", "typ": "JWT"}).encode())
    payload = b64url(json.dumps({"iss": ak, "exp": now + 1800, "nbf": now - 5}).encode())
    sig = b64url(hmac.new(sk.encode(), f"{header}.{payload}".encode(), hashlib.sha256).digest())
    return f"{header}.{payload}.{sig}"


# Kling business codes: 1000-1004 credentials, 1100-1102 account or balance,
# 1103 no access to the model, 1203 model gone, 1302-1303 sending too fast.
KLING_BILLING = {1000, 1001, 1002, 1003, 1004, 1100, 1101, 1102}
KLING_BUSY = {1302, 1303}


def kling_call(method, path, **kw):
    r = requests.request(method, f"https://api.klingai.com{path}", timeout=120,
                         headers={"Authorization": f"Bearer {kling_token()}", "Content-Type": "application/json"}, **kw)
    try:
        body = r.json()
    except ValueError:
        body = {}
    code = body.get("code", 0 if r.status_code < 400 else -1)
    if code in KLING_BILLING or r.status_code == 401:
        raise BillingError(f"Kling: {body.get('message') or r.text[:200]} (code {code})")
    return r.status_code, code, body


def kling_units():
    """Units left across active resource packs, or None if the account cannot be read."""
    now = int(time.time() * 1000)
    try:
        _, code, body = kling_call("GET", "/account/costs",
                                   params={"start_time": now - 90 * 86400000, "end_time": now})
        packs = body["data"]["resource_pack_subscribe_infos"]
    except (BillingError, requests.RequestException, KeyError, TypeError):
        return None
    if code != 0:
        return None
    return sum(p.get("remaining_quantity", 0) for p in packs if p.get("status") == "online")


def kling_create(start: Path, end: Path, prompt: str):
    body = {
        "image": base64.b64encode(start.read_bytes()).decode(),
        "image_tail": base64.b64encode(end.read_bytes()).decode(),
        "prompt": prompt,
        "negative_prompt": NEGATIVE,
        "duration": "5",
        "mode": "pro",
        "cfg_scale": 0.7,
    }
    first = None
    # Model names rotate as Kling retires versions. A refused request creates no
    # task and costs nothing, so every candidate can be tried. The end frame is
    # never dropped to make a model accept: a model without it is skipped.
    for model in list(KLING_MODELS):
        for wait in (0, 15, 45):
            time.sleep(wait)
            status, code, out = kling_call("POST", "/v1/videos/image2video", json={"model_name": model, **body})
            if code not in KLING_BUSY:
                break
        if status < 400 and code == 0:
            KLING_MODELS.remove(model)
            KLING_MODELS.insert(0, model)
            say(f"   kling model: {model}")
            return out["data"]["task_id"]
        err = f"{model}: {status} code {code} {str(out.get('message') or '')[:160]}"
        say(f"   kling refused → {err}")
        first = first or err
    raise ProviderError(f"Kling accepted no model for a first-and-last-frame request → {first}")


def kling_wait(task_id):
    for _ in range(120):
        status, code, out = kling_call("GET", f"/v1/videos/image2video/{task_id}")
        data = out.get("data") or {}
        if data.get("task_status") == "succeed":
            r = requests.get(data["task_result"]["videos"][0]["url"], timeout=300)
            r.raise_for_status()
            return r.content
        if data.get("task_status") == "failed" or status == 404:
            raise ProviderError(f"Kling task failed: {data.get('task_status_msg') or out.get('message')}")
        time.sleep(10)
    raise TimeoutError("Kling is still working on this clip; rerun to collect it (it will not be bought again)")


def runway_headers():
    key = os.environ.get("RUNWAY_API_KEY", "")
    if not key:
        raise BillingError("RUNWAY_API_KEY missing")
    return {"Authorization": f"Bearer {key}", "X-Runway-Version": "2024-11-06", "Content-Type": "application/json"}


def runway_create(start: Path, end: Path, prompt: str):
    data_uri = "data:image/png;base64," + base64.b64encode(start.read_bytes()).decode()
    body = {"model": "gen4_turbo", "promptImage": data_uri, "promptText": prompt, "duration": 5, "ratio": "1280:720"}
    r = requests.post("https://api.dev.runwayml.com/v1/image_to_video", headers=runway_headers(), json=body, timeout=120)
    if r.status_code in (401, 402):
        raise BillingError(f"Runway: {r.text[:200]}")
    if r.status_code >= 400:
        raise ProviderError(f"Runway error {r.status_code}: {r.text[:400]}")
    return r.json()["id"]


def runway_wait(task_id):
    for _ in range(120):
        s = requests.get(f"https://api.dev.runwayml.com/v1/tasks/{task_id}", headers=runway_headers(), timeout=60).json()
        if s.get("status") == "SUCCEEDED":
            r = requests.get(s["output"][0], timeout=300)
            r.raise_for_status()
            return r.content
        if s.get("status") in ("FAILED", "CANCELLED"):
            raise ProviderError(f"Runway task {s['status']}: {s.get('failure', '')}")
        time.sleep(10)
    raise TimeoutError("Runway is still working on this clip; rerun to collect it (it will not be bought again)")


def make_video(ex, start: Path, end: Path) -> Path:
    """One clip per pair of keyframes. The provider's task id is saved the moment
    the task exists, so a killed or timed-out run collects the clip it already
    paid for instead of ordering another."""
    d = WORK / ex["exercise_id"]
    out, meta_path = d / "clip.mp4", d / "clip.json"
    prompt = read_json(keyframe_dir(ex["exercise_id"]) / "prompts.json")["video"]
    inputs = {"start": sha(start), "end": sha(end), "provider": PROVIDER,
              "prompt": hashlib.sha256(prompt.encode()).hexdigest()[:16]}
    meta = read_json(meta_path)
    if meta.get("inputs") != inputs:
        meta = {"inputs": inputs}
    if out.exists():
        if meta.get("downloaded") and meta.get("qa") != "failed" and valid_mp4(out):
            return out
        archive(out)  # from other keyframes, truncated, or failed its audit: never reused
        if meta.get("downloaded"):
            meta = {"inputs": inputs}
    create, wait = (runway_create, runway_wait) if PROVIDER == "runway" else (kling_create, kling_wait)
    if not meta.get("task"):
        sent = fit_prompt(prompt, PROMPT_LIMITS.get(PROVIDER, 1000), frames=PROVIDER == "kling")
        prompts_path = keyframe_dir(ex["exercise_id"]) / "prompts.json"
        write_json(prompts_path, {**read_json(prompts_path), "video_sent": sent})
        SPEND.charge("videos")
        meta["task"] = create(start, end, sent)
        write_json(meta_path, meta)
    else:
        say("   collecting the clip ordered by an earlier run")
    try:
        data = wait(meta["task"])
    except ProviderError:
        write_json(meta_path, {"inputs": inputs})  # the task is dead: the next run may order a new one
        raise
    if data[4:8] != b"ftyp" or len(data) < 50_000:
        raise ProviderError("the downloaded clip is not a valid MP4")
    write_atomic(out, data)
    meta["downloaded"] = True
    write_json(meta_path, meta)
    return out


# ---------------------------------------------------------------- Pipeline

def slim(result):
    """The audit as stored on the exercise row."""
    return {"passed": result["passed"], "failures": result.get("failures", []), "models": result["models"],
            "checked_at": result["checked_at"], "checker": CHECKER_VERSION,
            "results": [{k: r[k] for k in ("check", "about", "decision", "observed")} for r in result["results"]]}


def process(ex, a):
    eid = ex["exercise_id"]
    start, end, passed, why = make_keyframes(ex, ensure_reference(), retry_failed=a.retry_rejected or a.force)
    if not passed:
        # Never pay for video built on a keyframe that is already wrong
        update_exercise(eid, video_status="rejected",
                        video_prompt=("REJECTED (keyframe QA): " + "; ".join(why))[:950],
                        video_qa={"passed": False, "stage": "keyframes", "failures": why, "checker": CHECKER_VERSION})
        say("   keyframes failed their audit — flagged, no video ordered")
        return "keyframes failed"
    video_prompt = read_json(keyframe_dir(eid) / "prompts.json")["video"]
    if a.stage == "keyframes":
        update_exercise(eid, video_status="keyframes", video_prompt=video_prompt)
        return "keyframes ready"
    clip = make_video(ex, start, end)
    result = check_video(ex, clip)
    meta_path = WORK / eid / "clip.json"
    write_json(meta_path, {**read_json(meta_path), "qa": "passed" if result["passed"] else "failed"})
    if not result["passed"]:
        # Kept on disk for review, but not published to storage
        update_exercise(eid, video_status="rejected", video_qa=slim(result),
                        video_prompt=("REJECTED (video QA): " + "; ".join(result["failures"]))[:950])
        say("   video failed its audit — flagged, not uploaded")
        return "video failed"
    video_url = upload(clip, f"{eid}/clip.mp4", "video/mp4")
    poster_url = upload(start, f"{eid}/poster.png", "image/png")
    update_exercise(eid, video_url=video_url, poster_url=poster_url, video_status="generated",
                    video_provider=PROVIDER, video_prompt=video_prompt, video_qa=slim(result))
    say(f"   uploaded → {video_url}")
    return "generated, awaiting your review"


def handle(ex, a, shareable):
    """Decide what happens to one exercise. Returns (outcome, detail)."""
    eid, status = ex["exercise_id"], ex["video_status"]
    if status in ("approved", "generated") and not a.force:
        return "skipped", f"already {status}; reject it first, or use --force"
    if status == "rejected" and not (a.retry_rejected or a.force):
        return "skipped", "rejected earlier; add --retry-rejected to make it again"
    src = shareable.get(ex["name"].strip().lower())
    if src and src["exercise_id"] != eid and (not ex.get("pose_spec") or src.get("pose_spec") == ex.get("pose_spec")):
        if not a.dry_run:
            update_exercise(eid, video_url=src["video_url"], poster_url=src["poster_url"],
                            video_status="generated", video_provider=PROVIDER,
                            video_prompt=f"shared clip of {src['exercise_id']} (same name)")
        return "shares a clip", f"the clip of {src['exercise_id']}, same exercise name"
    bad = spec_problems(ex.get("pose_spec"))
    if bad:
        return "skipped, no pose spec", "; ".join(bad[:2])
    if a.dry_run:
        return "would run", plan(ex)
    return process(ex, a), ""


def plan(ex):
    """For --dry-run: what a real run would have to buy for this exercise."""
    d = WORK / ex["exercise_id"] / "keyframes"
    if not d.exists():
        d = WORK / ex["exercise_id"] / "v2"
    qa = read_json(d / "keyframe_qa.json")
    current = qa.get("spec") == fingerprint(ex)
    have = [p for p in ("start", "end") if current and (qa.get(p) or {}).get("passed")
            and valid_image(d / f"{p}.png") and qa[p].get("image") == sha(d / f"{p}.png")]
    need = [p for p in ("start", "end") if p not in have]
    return (f"keyframes to settle: {', '.join(need) or 'none'} "
            f"(1 to {MAX_KEYFRAME_ATTEMPTS} renders and 3 to 4 checks per attempt each); then 1 video and 3 to 4 checks")


def run_batch(a):
    if a.ids is None and a.limit is None:
        die("say which exercises: --ids EX0001 EX0004, or --limit N for the next N in tier order")
    if a.limit is not None and a.limit < 1:
        die("--limit must be 1 or more")
    statuses = ("none", "keyframes") + (("rejected",) if a.retry_rejected else ())
    rows = fetch_exercises(ids=a.ids, statuses=statuses, limit=a.limit)
    if a.ids:
        missing = sorted(set(a.ids) - {r["exercise_id"] for r in rows})
        if missing:
            say(f"no such exercise id: {', '.join(missing)}")
    say(f"{len(rows)} exercise(s) selected, video via {PROVIDER}" + (" — DRY RUN, nothing is bought or written" if a.dry_run else ""))

    if not a.dry_run and a.stage == "all" and PROVIDER == "kling":
        units = kling_units()
        if units is not None:
            say(f"Kling units available: {units:g}")
            if units <= 0:
                die("the Kling account has no units left. Top it up, or run with --stage keyframes "
                    "to prepare and audit the stills only.")

    # Identical names (duplicate catalog rows) share one clip instead of paying twice,
    # but only a clip that a human approved or that passed its audit.
    shareable = {}
    for r in fetch_exercises(statuses=("generated", "approved")):
        ok = r["video_status"] == "approved" or (r.get("video_qa") or {}).get("passed") is True
        if r.get("video_url") and ok:
            shareable.setdefault(r["name"].strip().lower(), r)

    workers = 1 if a.dry_run else max(1, a.workers)
    if workers > 1:
        ensure_reference()  # once, before two workers could each buy one

    def work(ex):
        if SPEND.stopped:
            return "not started (run stopped)"
        head = f"→ {ex['exercise_id']}  {ex['name']}  [{ex['video_status']}]"
        if workers > 1:
            _tls.lines = []
            builtins.print(f"   … started {ex['exercise_id']}  {ex['name']}", flush=True)
        else:
            say(head)
        try:
            kind, detail = handle(ex, a, shareable)
        except (BillingError, BudgetExceeded) as e:
            SPEND.stop(str(e))
            kind, detail = "stopped", str(e)
        except Exception as e:  # one exercise failing must not end the batch; a rerun resumes it
            kind, detail = "error", f"{type(e).__name__}: {e} (nothing marked; a rerun resumes here)"
        lines, _tls.lines = getattr(_tls, "lines", None), None
        tail = f"   {kind}{': ' + detail if detail else ''}"
        if lines is not None:
            builtins.print("\n".join([head] + lines + [tail]), flush=True)
        else:
            say(tail)
        return kind

    outcomes = {}
    with ThreadPoolExecutor(max_workers=workers) as pool:
        for kind in pool.map(work, rows):
            outcomes[kind] = outcomes.get(kind, 0) + 1
    stopped = SPEND.stopped

    say("\nSummary")
    for k, v in sorted(outcomes.items()):
        say(f"   {v} × {k}")
    if not a.dry_run:
        say("Paid calls this run\n" + SPEND.summary())
    if stopped:
        say(f"\nSTOPPED EARLY: {stopped}")
        sys.exit(2)


def qa_existing(a):
    rows = fetch_exercises(ids=a.ids) if a.ids else fetch_exercises(statuses=("generated", "approved"), limit=a.limit)
    for ex in rows:
        eid = ex["exercise_id"]
        clip = WORK / eid / "clip.mp4"
        if spec_problems(ex.get("pose_spec")):
            say(f"→ {eid}  {ex['name']}  skipped: no usable pose spec")
            continue
        if not valid_mp4(clip):
            say(f"→ {eid}  {ex['name']}  skipped: no clip on this computer")
            continue
        say(f"→ {eid}  {ex['name']}  [{ex['video_status']}]")
        if a.dry_run:
            say("   would audit this clip (3 to 4 checks)")
            continue
        try:
            result = check_video(ex, clip)
        except (BillingError, BudgetExceeded) as e:
            say(f"\nSTOPPED EARLY: {e}")
            sys.exit(2)
        except Exception as e:
            say(f"   FAILED: {type(e).__name__}: {e}")
            continue
        fields = {"video_qa": slim(result)}
        if not result["passed"] and ex["video_status"] == "approved":
            say("   WARNING: this clip is APPROVED and live in the app but failed its audit. Left approved: your call.")
        elif not result["passed"]:
            fields.update(video_status="rejected",
                          video_prompt=("REJECTED (video QA): " + "; ".join(result["failures"]))[:950])
        update_exercise(eid, **fields)
    say("Paid calls this run\n" + SPEND.summary())


def load_specs(a):
    specs = json.loads(Path(a.load_specs).read_text())
    known = {r["exercise_id"] for r in fetch_exercises(ids=list(specs))}
    loaded = 0
    for eid, spec in specs.items():
        bad = spec_problems(spec)
        if eid not in known:
            say(f"   {eid}: no such exercise — not loaded")
        elif bad:
            say(f"   {eid}: {'; '.join(bad)} — not loaded")
        else:
            if not a.dry_run:
                update_exercise(eid, pose_spec=spec)
            loaded += 1
    say(f"{'would load' if a.dry_run else 'loaded'} {loaded} of {len(specs)} pose spec(s)")


def approve(a):
    rows = {r["exercise_id"]: r for r in fetch_exercises(ids=a.approve)}
    for eid in a.approve:
        ex = rows.get(eid)
        qa = (ex or {}).get("video_qa") or {}
        if ex is None:
            say(f"   {eid}: no such exercise")
        elif not ex.get("video_url"):
            say(f"   {eid}: has no uploaded clip to approve")
        elif qa.get("passed") is False and not a.force:
            say(f"   {eid}: failed its automated check ({'; '.join(qa.get('failures', []))[:300]}). "
                  "Not approved; add --force if you have watched it and it is right.")
        else:
            if not qa:
                say(f"   {eid}: note — no automated check on record for this clip")
            if not a.dry_run:
                update_exercise(eid, video_status="approved")
            say(f"   {eid}: {'would be approved' if a.dry_run else 'approved — now visible in the app'}")


def reject(a):
    rows = {r["exercise_id"]: r for r in fetch_exercises(ids=a.reject)}
    for eid in a.reject:
        if eid not in rows:
            say(f"   {eid}: no such exercise")
            continue
        if a.dry_run:
            say(f"   {eid}: would be rejected")
            continue
        update_exercise(eid, video_status="rejected", video_prompt=f"REJECTED: {a.reason}"[:950])
        # Set aside, not deleted. The stills go too: a human rejection usually means the pose is wrong.
        for p in (WORK / eid / "clip.mp4", keyframe_dir(eid) / "start.png", keyframe_dir(eid) / "end.png"):
            if p.exists():
                archive(p)
        say(f"   {eid}: rejected — rerun with --retry-rejected to make it again with your reason applied")


REVIEW_GROUPS = [
    ("approved", "Approved — live in the app"),
    ("generated", "Waiting for your review"),
    ("keyframes", "Stills ready, no video yet"),
    ("rejected", "Rejected"),
]


def review(a):
    """Local page of every clip and still, approved first, for a human to look through."""
    rows = fetch_exercises(statuses=[k for k, _ in REVIEW_GROUPS])
    groups = {k: [] for k, _ in REVIEW_GROUPS}
    for r in rows:
        eid = r["exercise_id"]
        d = WORK / eid
        # A clip made by this pipeline has clip.json beside it; anything else local is from the first batch
        if (d / "clip.json").exists() and (d / "clip.mp4").exists():
            clip = f"{eid}/clip.mp4"
        else:
            clip = r.get("video_url") or (f"{eid}/clip.mp4" if (d / "clip.mp4").exists() else None)
        media = ""
        if clip:
            media += (f'<figure><video src="{html.escape(clip)}" controls loop muted playsinline preload="metadata">'
                      '</video><figcaption>video</figcaption></figure>')
        stills = next((k for k in (d / "keyframes", d / "v2", d) if (k / "start.png").exists()), None)
        for n in ("start", "end"):
            if stills and (stills / f"{n}.png").exists():
                src = f"{eid}/{n}.png" if stills == d else f"{eid}/{stills.name}/{n}.png"
                media += f'<figure><img src="{src}" loading="lazy"><figcaption>{n} still</figcaption></figure>'
        if not media:
            continue
        why = (r.get("video_qa") or {}).get("failures") or []
        if (r.get("video_prompt") or "").startswith("REJECTED: "):
            why = [r["video_prompt"][10:]] + why
        notes = "".join(f"<li>{html.escape(f)}</li>" for f in why[:8])
        groups[r["video_status"]].append(
            f'<section><h3>{html.escape(r["name"])} <code>{eid}</code></h3><div class="m">{media}</div><ul>{notes}</ul></section>')
    body = "".join(f'<h2 class="{k}">{title} ({len(groups[k])})</h2>' + ("".join(groups[k]) or "<p>None.</p>")
                   for k, title in REVIEW_GROUPS)
    page = ('<!doctype html><meta charset="utf-8"><title>Exercise clip review</title><style>'
            'body{background:#111;color:#eee;font:15px -apple-system,sans-serif;margin:24px;max-width:1200px}'
            '.m{display:grid;grid-template-columns:repeat(3,1fr);gap:10px}img,video{width:100%;border-radius:8px;background:#000}'
            'figure{margin:0}figcaption{color:#888;font-size:13px;padding:4px 0}h2{margin:36px 0 12px;padding-top:16px;border-top:1px solid #333}'
            'section{margin-bottom:28px}code{color:#888;font-size:13px;font-weight:400}p{color:#888}'
            '.approved{color:#00d6a3}.generated,.keyframes{color:#ffb300}.rejected{color:#ff6b6b}li{color:#bbb;margin:3px 0}'
            '@media(max-width:900px){.m{grid-template-columns:repeat(2,1fr)}.m figure:has(video){grid-column:1/-1}}'
            '</style><h1>Exercise clips</h1>' + body)
    out = WORK / "review.html"
    out.write_text(page)
    say(f"{sum(len(v) for v in groups.values())} exercise(s) on the page: {out}")
    if not a.no_open:
        subprocess.run(["open", str(out)], check=False)


def show_prompts(a):
    rows = {r["exercise_id"]: r for r in fetch_exercises(ids=a.show_prompt)}
    for eid in a.show_prompt:
        ex = rows.get(eid)
        if ex is None:
            say(f"{eid}: no such exercise")
            continue
        if spec_problems(ex.get("pose_spec")):
            say(f"{eid}: no usable pose spec yet")
            continue
        start, end, video = build_prompts(ex)
        sent = fit_prompt(video, PROMPT_LIMITS["kling"], frames=True)
        say(f"\n========== {ex['name']} ({eid})")
        say(f"\n----- START STILL ({len(start)} characters)\n{start}")
        say(f"\n----- END STILL, an edit of the start still ({len(end)} characters)\n{end}")
        say(f"\n----- VIDEO ({len(video)} characters)\n{video}")
        if sent != video:
            say(f"\n----- VIDEO as sent to Kling with the two stills ({len(sent)} of {PROMPT_LIMITS['kling']} allowed)\n{sent}")


def main():
    ap = argparse.ArgumentParser(description="MotionIQ exercise video pipeline")
    ap.add_argument("--limit", type=int, help="process the next N exercises in tier order")
    ap.add_argument("--ids", nargs="+", help="process these exercise ids")
    ap.add_argument("--stage", choices=["keyframes", "all"], default="all")
    ap.add_argument("--dry-run", action="store_true", help="show what would happen; no paid calls, no writes")
    ap.add_argument("--retry-rejected", action="store_true", help="include rejected rows and re-render failed keyframes")
    ap.add_argument("--force", action="store_true", help="also redo generated/approved rows; approve despite a failed check")
    ap.add_argument("--max-renders", type=int, default=40, help="ceiling on image renders this run (default 40)")
    ap.add_argument("--max-checks", type=int, default=200, help="ceiling on vision checks this run (default 200)")
    ap.add_argument("--max-videos", type=int, default=10, help="ceiling on videos ordered this run (default 10)")
    ap.add_argument("--workers", type=int, default=1, help="exercises worked on at the same time (default 1)")
    ap.add_argument("--approve", nargs="+", metavar="ID")
    ap.add_argument("--reject", nargs="+", metavar="ID")
    ap.add_argument("--reason", default="")
    ap.add_argument("--status", action="store_true")
    ap.add_argument("--show-prompt", nargs="+", metavar="ID", help="print the finished prompts for these exercises")
    ap.add_argument("--review", action="store_true", help="build and open the local review page")
    ap.add_argument("--no-open", action="store_true", help="with --review: build the page without opening a browser")
    ap.add_argument("--load-specs", metavar="FILE", help="JSON file {exercise_id: pose_spec} to write into exercises.pose_spec")
    ap.add_argument("--qa-existing", action="store_true",
                    help="audit clips that already exist against their pose spec; no generation")
    a = ap.parse_args()

    if not SUPABASE_URL or not SERVICE_KEY:
        die("SUPABASE_URL / SUPABASE_SERVICE_ROLE_KEY missing (see .env.example)")
    SPEND.limit.update(renders=a.max_renders, checks=a.max_checks, videos=a.max_videos)

    if a.status:
        r = requests.get(f"{SUPABASE_URL}/rest/v1/exercises", headers=sb_headers(),
                         params={"select": "video_status", "stage": "is.null"}, timeout=60)
        counts = {}
        for row in r.json():
            counts[row["video_status"]] = counts.get(row["video_status"], 0) + 1
        say(json.dumps(counts, indent=2))
    elif a.show_prompt:
        show_prompts(a)
    elif a.review:
        review(a)
    elif a.load_specs:
        load_specs(a)
    elif a.approve:
        approve(a)
    elif a.reject:
        if not a.reason.strip():
            die("--reject needs --reason \"what is wrong\": the reason is used to fix the next attempt")
        reject(a)
    elif a.qa_existing:
        qa_existing(a)
    else:
        run_batch(a)


if __name__ == "__main__":
    main()
