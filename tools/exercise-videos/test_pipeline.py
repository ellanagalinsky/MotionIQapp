#!/usr/bin/env python3
"""
Offline tests for generate_videos.py. No network and no paid calls: every provider
is replaced by a scripted fake, and any attempt to reach the network fails the test.

Run:  python3 test_pipeline.py
"""
import argparse
import base64
import contextlib
import importlib.util
import io
import itertools
import json
import os
import re
import sys
import tempfile
import traceback
from pathlib import Path

HERE = Path(__file__).resolve().parent
for key in ("SUPABASE_URL", "SUPABASE_SERVICE_ROLE_KEY", "OPENAI_API_KEY", "KLING_API_KEY"):
    os.environ[key] = "https://test.invalid" if key == "SUPABASE_URL" else "test-key"
os.environ["VIDEO_PROVIDER"] = "kling"

_spec = importlib.util.spec_from_file_location("gv", HERE / "generate_videos.py")
gv = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(gv)


def no_network(*a, **k):
    raise AssertionError("a test tried to reach the network")


REAL_OPENAI_POST = gv.openai_post
gv.time.sleep = lambda s: None

SPEC = {
    "camera": "side",
    "equipment": "A barbell across the upper back.",
    "start_pose": "Standing tall.",
    "mid_pose": "Halfway down.",
    "end_pose": "Bottom of the squat.",
    "motion": "Down and back up.",
    "avoid": "rounded back",
    "checks": {
        "start": ["The athlete is standing upright"],
        "mid": ["The knees are partly bent"],
        "end": ["The thighs are parallel to the ground"],
        "always": ["The barbell rests across the upper back"],
    },
}
START_CHECKS = 6   # 1 start + 1 always + camera + 3 universal
END_CHECKS = 12    # 1 end + 1 always + camera + 3 universal + 6 pair
MP4 = b"\x00\x00\x00\x18ftypmp42" + b"v" * 60_000


class Resp:
    def __init__(self, status, text="", body=None):
        self.status_code, self.text, self._body = status, text, body

    def json(self):
        return self._body if self._body is not None else json.loads(self.text)

    def raise_for_status(self):
        assert self.status_code < 400


class World:
    """A fake OpenAI, Kling and Supabase. Rendered images carry a marker in their
    bytes, and the fake judges decide from the marker of the image under audit."""

    def __init__(self, keep_dir=None):
        self.dir = keep_dir or Path(tempfile.mkdtemp(prefix="gvtest-"))
        gv.WORK = self.dir
        gv.SPEND = gv.Spend()
        gv.SPEND.limit.update(renders=50, checks=300, videos=10)
        gv.QA_MODELS[:] = ["m1", "m2", "m3"]
        gv.IMAGE_MODELS[:] = ["img1"]
        gv.KLING_MODELS[:] = ["k1"]
        self.script, self.prompts, self.calls = [], [], []
        self.rows, self.updates, self.uploads, self.orders = {}, [], [], []
        self.vision_error = self.image_error = self.wait_error = None
        self.video_marker, self.n = b"GOOD", itertools.count(1)
        gv.requests.post = gv.requests.get = gv.requests.patch = gv.requests.request = no_network
        gv.openai_post = REAL_OPENAI_POST
        gv._image_call = self.image_call
        gv.vision_json = self.vision
        gv.update_exercise = self.update
        gv.fetch_exercises = self.fetch
        gv.upload = self.upload
        gv.ensure_reference = lambda: self.file("reference.png", b"REF")
        gv.kling_units = lambda: 100
        gv.kling_create = self.create
        gv.kling_wait = self.wait
        gv.extract_frames = self.frames

    def image(self, marker, magic=gv.PNG_MAGIC):
        return magic + marker + f"#{next(self.n)}".encode() + b"x" * 12_000

    def file(self, name, marker):
        p = self.dir / name
        p.parent.mkdir(parents=True, exist_ok=True)
        if not p.exists():
            p.write_bytes(self.image(marker))
        return p

    def image_call(self, model, prompt, refs, size):
        if self.image_error:
            raise self.image_error
        self.prompts.append(prompt)
        marker = self.script.pop(0) if self.script else b"GOOD"
        return Resp(200, body={"data": [{"b64_json": base64.b64encode(self.image(marker)).decode()}]})

    def vision(self, model, text, paths):
        gv.SPEND.charge("checks")
        role = ("describe" if text.startswith("You will see") else
                "tiebreak" if "Two reviewers did not agree" in text else
                "judge_a" if "An independent observer" in text else "judge_b")
        self.calls.append((role, model))
        if role == "describe":
            return {"images": [{} for _ in paths], "differences": "none"}
        if self.vision_error:
            raise self.vision_error
        marker = paths[-1].read_bytes()[:40]
        checks = re.findall(r"^(\d+)\. \[.+?\] (.*)$", text, re.M)
        return {"results": [{"n": int(n), "evidence": "as seen", "verdict": self.verdict(role, marker, c, model)}
                            for n, c in checks]}

    @staticmethod
    def verdict(role, marker, check, model="m2"):
        if b"GARBLE" in marker and role == "judge_b":
            return "looks fine"
        if b"FLAKY" in marker and role == "judge_b" and model == "m2":
            return "looks fine"                                      # only this model misbehaves
        if b"BADBAR" in marker and "barbell rests" in check:
            return "fail"
        if b"SPLIT" in marker and "standing upright" in check:
            return {"judge_a": "fail", "judge_b": "pass",
                    "tiebreak": "pass" if b"TIEPASS" in marker else "fail"}[role]
        if b"HIDDEN" in marker and "standing upright" in check:
            return "cannot_tell"
        if b"PAIRBAD" in marker and "camera angle and distance" in check:
            return "fail"
        return "pass"

    def fetch(self, ids=None, statuses=("none",), limit=None):
        rows = [r for r in self.rows.values()
                if (r["exercise_id"] in ids if ids else r["video_status"] in statuses)]
        return [dict(r) for r in (rows[:limit] if limit else rows)]

    def update(self, eid, **fields):
        if eid not in self.rows:
            raise gv.ProviderError(f"no exercise has the id {eid}")
        self.rows[eid].update(fields)
        self.updates.append((eid, fields))

    def upload(self, path, name, content_type):
        self.uploads.append(name)
        return f"https://cdn.invalid/{name}"

    def create(self, start, end, prompt):
        self.orders.append(f"task-{len(self.orders) + 1}")
        return self.orders[-1]

    def wait(self, task):
        if self.wait_error:
            raise self.wait_error
        return MP4 + task.encode()

    def frames(self, clip, d):
        d.mkdir(exist_ok=True)
        out = []
        for i in range(5):
            p = d / f"frame{i}.jpg"
            p.write_bytes(self.image(self.video_marker, gv.JPEG_MAGIC))
            out.append(p)
        return out

    def row(self, eid, name="Back Squat", status="none", spec=SPEC, **extra):
        self.rows[eid] = {"exercise_id": eid, "name": name, "video_status": status, "video_url": None,
                          "poster_url": None, "video_prompt": None, "video_qa": None,
                          "pose_spec": json.loads(json.dumps(spec)) if spec else None, **extra}
        return self.rows[eid]

    def fresh_spend(self):
        gv.SPEND = gv.Spend()
        gv.SPEND.limit.update(renders=50, checks=300, videos=10)
        self.calls.clear()


def args(**kw):
    base = dict(retry_rejected=False, force=False, stage="all", dry_run=False, ids=None, limit=None)
    return argparse.Namespace(**{**base, **kw})


def run_main(*argv):
    out = io.StringIO()
    code = 0
    old = sys.argv
    sys.argv = ["generate_videos.py", *argv]
    try:
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(out):
            gv.main()
    except SystemExit as e:
        code = e.code
    finally:
        sys.argv = old
    return code, out.getvalue()


def quiet(fn, *a, **k):
    with contextlib.redirect_stdout(io.StringIO()):
        return fn(*a, **k)


def raises(exc, fn, *a, **k):
    try:
        quiet(fn, *a, **k)
    except exc:
        return True
    raise AssertionError(f"expected {exc.__name__}")


# ------------------------------------------------------------------ the checker

def test_unreadable_verdicts_never_count_as_a_pass():
    votes = gv.parse_votes({"results": [{"n": "1", "verdict": " PASS "}, {"n": 2, "verdict": "looks fine"},
                                        {"n": 9, "verdict": "pass"}, "junk", {"verdict": "pass"}]}, 3)
    assert [v["verdict"] for v in votes] == ["pass", "invalid", "invalid"]
    assert [v["verdict"] for v in gv.parse_votes("nonsense", 2)] == ["invalid", "invalid"]
    assert [v["verdict"] for v in gv.parse_votes({"results": "x"}, 1)] == ["invalid"]
    assert gv.parse_votes({"results": [{"n": 1, "verdict": "Cannot Tell"}]}, 1)[0]["verdict"] == "cannot_tell"


def test_decision_rules():
    crit, soft = {"critical": True}, {"critical": False}
    assert gv.decide(crit, ["pass", "pass"]) == "pass"
    assert gv.decide(crit, ["pass", "fail"]) == "fail"            # one fail vote fails a critical check
    assert gv.decide(crit, ["pass", "cannot_tell"]) == "unverified"
    assert gv.decide(crit, ["pass", "cannot_tell", "pass"]) == "pass"
    assert gv.decide(crit, ["pass", "cannot_tell", "fail"]) == "fail"
    assert gv.decide(soft, ["pass", "fail"]) == "unverified"      # goes to the tie-breaker
    assert gv.decide(soft, ["pass", "fail", "pass"]) == "pass"
    assert gv.decide(soft, ["pass", "fail", "fail"]) == "fail"
    assert gv.decide(soft, ["fail", "fail"]) == "fail"
    assert gv.decide(soft, ["cannot_tell", "cannot_tell", "pass"]) == "unverified"


def test_check_flags():
    assert gv.parse_check("The barbell rests on the back", "x")["critical"]
    assert not gv.parse_check("The thighs are parallel to the ground", "x")["critical"]
    assert gv.parse_check("!The thighs are parallel", "x") == {"text": "The thighs are parallel", "critical": True, "about": "x"}
    assert not gv.parse_check("~Both hands are visible", "x")["critical"]


def test_audit_uses_three_reviewers_and_a_tie_breaker_only_when_needed():
    w = World()
    ex = w.row("EX1")
    good = quiet(gv.audit_start, ex, w.file("a.png", b"GOOD"))
    assert good["passed"] and len(good["results"]) == START_CHECKS
    assert [r for r, _ in w.calls] == ["describe", "judge_a", "judge_b"]
    assert {m for _, m in w.calls} == {"m1", "m2"} and good["models"]["tiebreak"] is None

    w.calls.clear()
    split = quiet(gv.audit_start, ex, w.file("b.png", b"SPLIT TIEPASS"))
    assert split["passed"] and [r for r, _ in w.calls][-1] == "tiebreak" and w.calls[-1][1] == "m3"

    lost = quiet(gv.audit_start, ex, w.file("c.png", b"SPLIT TIEFAIL"))
    assert not lost["passed"] and [r["decision"] for r in gv.blocking(lost)] == ["fail"]

    w.calls.clear()
    bad = quiet(gv.audit_start, ex, w.file("d.png", b"BADBAR"))
    assert not bad["passed"] and gv.rank(bad) == (1, 1)
    assert "tiebreak" not in [r for r, _ in w.calls]              # nothing left to settle


def test_one_unverifiable_posture_check_is_tolerated():
    w = World()
    hidden = quiet(gv.audit_start, w.row("EX1"), w.file("a.png", b"HIDDEN"))
    assert hidden["passed"]
    assert [r["decision"] for r in hidden["results"]].count("unverified") == 1


def test_a_garbled_judge_is_an_error_not_a_verdict():
    w = World()
    w.script = [b"GARBLE"]
    raises(gv.AuditError, gv.make_keyframes, w.row("EX1"), gv.ensure_reference())
    assert gv.SPEND.used["renders"] == 1
    judge_b = [m for r, m in w.calls if r == "judge_b"]
    assert judge_b == ["m2", "m2", "m1", "m1", "m3", "m3"]         # twice each, every model, then gave up


def test_a_judge_that_cannot_answer_is_swapped_for_another_model():
    w = World()
    result = quiet(gv.audit_start, w.row("EX1"), w.file("a.png", b"FLAKY"))
    assert result["passed"] and result["models"]["judge_b"] == "m1"
    assert [m for r, m in w.calls if r == "judge_b"] == ["m2", "m2", "m1"]


def test_judges_sharing_a_model_is_reported():
    w = World()
    gv.QA_MODELS[:] = ["only"]
    out = io.StringIO()
    with contextlib.redirect_stdout(out):
        result = gv.audit_start(w.row("EX1"), w.file("a.png", b"GOOD"))
    assert result["passed"] and "not independent" in out.getvalue()


# ------------------------------------------------------------------ keyframes

def test_keyframes_pass_and_are_not_bought_twice():
    w = World()
    ex = w.row("EX1")
    start, end, passed, why = quiet(gv.make_keyframes, ex, gv.ensure_reference())
    assert passed and why == [] and gv.SPEND.used == {"renders": 2, "checks": 6, "videos": 0}
    qa = json.loads((w.dir / "EX1/keyframes/keyframe_qa.json").read_text())
    assert qa["spec"] == gv.fingerprint(ex) and qa["end"]["based_on"] == gv.sha(start)
    assert len(qa["end"]["results"]) == END_CHECKS
    assert "EDIT: turn the first photograph" in w.prompts[1] and w.prompts[1].startswith("ROLE:")

    w.fresh_spend()
    assert quiet(gv.make_keyframes, ex, gv.ensure_reference())[2]
    assert gv.SPEND.used == {"renders": 0, "checks": 0, "videos": 0}


def test_no_end_frame_is_bought_for_a_failed_start_frame():
    w = World()
    ex = w.row("EX1")
    w.script = [b"BADBAR"] * 3
    start, end, passed, why = quiet(gv.make_keyframes, ex, gv.ensure_reference())
    assert not passed and why and gv.SPEND.used["renders"] == 3 and not end.exists()

    w.fresh_spend()                                               # a recorded failure costs nothing to re-read
    assert not quiet(gv.make_keyframes, ex, gv.ensure_reference())[2]
    assert gv.SPEND.used == {"renders": 0, "checks": 0, "videos": 0}

    w.fresh_spend()                                               # and is retried only on request
    assert quiet(gv.make_keyframes, ex, gv.ensure_reference(), retry_failed=True)[2]
    assert gv.SPEND.used["renders"] == 2


def test_corrections_state_requirements_and_keep_what_was_right():
    w = World()
    w.script = [b"BADBAR", b"GOOD"]
    start, _, passed, _ = quiet(gv.make_keyframes, w.row("EX1"), gv.ensure_reference())
    assert passed and b"GOOD" in start.read_bytes()[:40]
    second = w.prompts[1]
    assert "all of these must be true: (1) The barbell rests across the upper back." in second
    assert "Keep these, which were already right:" in second and "as seen" not in second


def test_a_worse_render_never_replaces_a_better_one():
    w = World()
    ex = w.row("EX1")
    kept = w.file("EX1/keyframes/start.png", b"SPLIT TIEFAIL")     # one posture failure
    before = kept.read_bytes()
    w.script = [b"BADBAR"] * 3                                     # every re-render has a critical failure
    assert not quiet(gv.make_keyframes, ex, gv.ensure_reference())[2]
    assert kept.read_bytes() == before
    assert not list(kept.parent.glob("start_try*.png"))


def test_changed_spec_is_reaudited_without_rendering():
    w = World()
    ex = w.row("EX1")
    quiet(gv.make_keyframes, ex, gv.ensure_reference())
    ex["pose_spec"]["avoid"] = "rounded back, heels lifting"
    w.fresh_spend()
    assert quiet(gv.make_keyframes, ex, gv.ensure_reference())[2]
    assert gv.SPEND.used == {"renders": 0, "checks": 6, "videos": 0}


def test_a_new_start_frame_forces_a_new_end_frame():
    w = World()
    ex = w.row("EX1")
    start, end, _, _ = quiet(gv.make_keyframes, ex, gv.ensure_reference())
    old_end = end.read_bytes()
    start.write_bytes(w.image(b"GOOD"))
    w.fresh_spend()
    assert quiet(gv.make_keyframes, ex, gv.ensure_reference())[2]
    assert gv.SPEND.used["renders"] == 1 and end.read_bytes() != old_end
    qa = json.loads((start.parent / "keyframe_qa.json").read_text())
    assert qa["end"]["based_on"] == gv.sha(start)


def test_mismatched_pair_is_rejected():
    w = World()
    w.script = [b"GOOD"] + [b"PAIRBAD"] * 3
    _, _, passed, why = quiet(gv.make_keyframes, w.row("EX1"), gv.ensure_reference())
    assert not passed and "camera angle and distance" in why[0] and "[images 1 and 2]" in why[0]


def test_a_paid_render_survives_a_checker_failure():
    w = World()
    ex = w.row("EX1")
    w.vision_error = gv.AuditError("vision service down")
    raises(gv.AuditError, gv.make_keyframes, ex, gv.ensure_reference())
    assert gv.SPEND.used["renders"] == 1 and (w.dir / "EX1/keyframes/start.png").exists()

    w.vision_error = None
    w.fresh_spend()
    assert quiet(gv.make_keyframes, ex, gv.ensure_reference())[2]
    assert gv.SPEND.used["renders"] == 1                           # the end frame only


def test_spending_ceiling_stops_the_run_and_keeps_the_best_attempt():
    w = World()
    gv.SPEND.limit["renders"] = 1
    w.script = [b"BADBAR"]
    raises(gv.BudgetExceeded, gv.make_keyframes, w.row("EX1"), gv.ensure_reference())
    qa = json.loads((w.dir / "EX1/keyframes/keyframe_qa.json").read_text())
    assert qa["start"]["passed"] is False and (w.dir / "EX1/keyframes/start.png").exists()


def test_old_preview_folder_is_adopted():
    w = World()
    (w.dir / "EX1/v2").mkdir(parents=True)
    (w.dir / "EX1/v2/start.png").write_bytes(w.image(b"GOOD"))
    quiet(gv.make_keyframes, w.row("EX1"), gv.ensure_reference())
    assert gv.SPEND.used["renders"] == 1 and not (w.dir / "EX1/v2").exists()


# ------------------------------------------------------------------ video

def test_full_run_uploads_only_after_the_video_passes():
    w = World()
    ex = w.row("EX1")
    assert quiet(gv.process, ex, args()) == "generated, awaiting your review"
    assert w.rows["EX1"]["video_status"] == "generated" and w.rows["EX1"]["video_qa"]["passed"]
    assert w.uploads == ["EX1/clip.mp4", "EX1/poster.png"]
    assert gv.SPEND.used == {"renders": 2, "checks": 9, "videos": 1}
    checks = json.loads((w.dir / "EX1/qa/video_qa.json").read_text())["results"]
    assert {c["about"] for c in checks} == {"image 1", "image 3", "image 5", "every image", "across the images"}


def test_failed_video_is_rejected_kept_and_never_reused():
    w = World()
    ex = w.row("EX1")
    w.video_marker = b"BADBAR"
    assert quiet(gv.process, ex, args()) == "video failed"
    assert w.rows["EX1"]["video_status"] == "rejected" and w.uploads == []
    assert w.rows["EX1"]["video_prompt"].startswith("REJECTED (video QA)")
    assert (w.dir / "EX1/clip.mp4").exists()

    w.video_marker = b"GOOD"
    w.fresh_spend()
    assert quiet(gv.process, ex, args(retry_rejected=True)).startswith("generated")
    assert w.orders == ["task-1", "task-2"] and gv.SPEND.used["renders"] == 0
    assert len(list((w.dir / "EX1/archive").glob("clip-*.mp4"))) == 1


def test_an_interrupted_order_is_collected_not_bought_again():
    w = World()
    ex = w.row("EX1")
    w.wait_error = TimeoutError("still rendering")
    raises(TimeoutError, gv.process, ex, args())
    assert gv.SPEND.used["videos"] == 1 and w.rows["EX1"]["video_status"] == "none"

    w.wait_error = None
    w.fresh_spend()
    assert quiet(gv.process, ex, args()).startswith("generated")
    assert w.orders == ["task-1"] and gv.SPEND.used["videos"] == 0


def test_a_dead_order_can_be_replaced():
    w = World()
    ex = w.row("EX1")
    w.wait_error = gv.ProviderError("Kling task failed")
    raises(gv.ProviderError, gv.process, ex, args())
    w.wait_error = None
    assert quiet(gv.process, ex, args()).startswith("generated")
    assert w.orders == ["task-1", "task-2"]


def test_clip_from_the_first_batch_is_set_aside():
    w = World()
    (w.dir / "EX1").mkdir()
    (w.dir / "EX1/clip.mp4").write_bytes(MP4 + b"legacy")
    quiet(gv.process, w.row("EX1"), args())
    archived = list((w.dir / "EX1/archive").glob("clip-*.mp4"))
    assert len(archived) == 1 and archived[0].read_bytes().endswith(b"legacy") and w.orders == ["task-1"]


def test_keyframes_stage_orders_no_video():
    w = World()
    assert quiet(gv.process, w.row("EX1"), args(stage="keyframes")) == "keyframes ready"
    assert w.rows["EX1"]["video_status"] == "keyframes" and w.orders == []


# ------------------------------------------------------------------ batch and command line

def test_batch_stops_on_a_billing_error():
    w = World()
    for eid in ("EX1", "EX2", "EX3"):
        w.row(eid, name=eid)
    w.image_error = gv.BillingError("the OpenAI account has no credits remaining")
    code, out = run_main("--limit", "3")
    assert code == 2 and "STOPPED EARLY" in out and "→ EX2" not in out and w.updates == []


def test_one_failing_exercise_does_not_end_the_batch():
    w = World()
    w.row("EX1", name="One")
    w.row("EX2", name="Two")
    w.wait_error = gv.ProviderError("Kling task failed")
    code, out = run_main("--limit", "2")
    assert code == 0 and "→ EX2" in out and "2 × error" in out


def test_workers_share_the_ceilings_and_finish_everything():
    w = World()
    for i in range(6):
        w.row(f"EX{i}", name=f"Lift {i}")
    code, out = run_main("--limit", "6", "--workers", "3")
    assert code == 0 and "6 × generated" in out
    assert all(w.rows[f"EX{i}"]["video_status"] == "generated" for i in range(6))
    assert gv.SPEND.used == {"renders": 12, "checks": 54, "videos": 6}      # nothing lost between threads
    assert out.count("→ EX") == 6 and out.count("… started") == 6


def test_workers_stop_together_on_a_billing_error():
    w = World()
    for i in range(6):
        w.row(f"EX{i}", name=f"Lift {i}")
    w.image_error = gv.BillingError("the OpenAI account has no credits remaining")
    code, out = run_main("--limit", "6", "--workers", "3")
    assert code == 2 and "STOPPED EARLY" in out and "not started" in out and w.updates == []


def test_prompts_follow_the_template_and_fit_the_provider():
    w = World()
    ex = w.row("EX1")
    start, end, video = gv.build_prompts(ex)
    for section in ("ROLE:", "SHOT, fixed", "EQUIPMENT:", "MUST NOT SHOW:"):
        assert section in start and section in end and section in video
    assert "POSE at the START:" in start and "POSE at the END:" in end and "PLANTED, never moves:" in end
    for line in ("0 s START:", "2.5 s MIDPOINT:", "5 s END:", "PATH:", "TEMPO:"):
        assert line in video
    assert "rounded back" in video                                  # the spec's own faults are kept
    long = video.replace("Standing tall.", "Standing tall. " + "Elbows pointing down. " * 90)
    fitted = gv.fit_prompt(long, 2500, frames=True)
    assert len(fitted) <= 2500 and "the position in the first frame" in fitted and "PATH:" in fitted
    assert len(gv.fit_prompt(long, 1000, frames=False)) <= 1000
    assert gv.fit_prompt(video, 2500, frames=True) == video          # short enough: sent as written


def test_every_real_spec_fits_kling_without_losing_the_fault_list():
    import glob
    for f in sorted(glob.glob(str(HERE / "pose_specs" / "tier*.json"))):
        for eid, spec in json.loads(Path(f).read_text()).items():
            video = gv.build_prompts({"name": eid, "pose_spec": spec})[2]
            sent = gv.fit_prompt(video, gv.PROMPT_LIMITS["kling"], frames=True)
            assert len(sent) <= 2500 and not sent.endswith("…"), eid
            assert "MUST NOT SHOW:" in sent and "2.5 s MIDPOINT:" in sent and "PATH:" in sent, eid


def test_a_batch_never_starts_unbounded():
    w = World()
    w.row("EX1")
    gv.fetch_exercises = no_network
    assert run_main()[0] == 1
    assert run_main("--limit", "0")[0] == 1
    assert run_main("--approve")[0] == 2
    assert run_main("--reject")[0] == 2
    assert run_main("--ids")[0] == 2
    assert run_main("--reject", "EX1")[0] == 1                     # a rejection must say why
    assert w.updates == [] and gv.SPEND.used["renders"] == 0


def test_dry_run_buys_and_writes_nothing():
    w = World()
    w.row("EX1")
    code, out = run_main("--limit", "5", "--dry-run")
    assert code == 0 and "would run" in out and w.updates == []
    assert gv.SPEND.used == {"renders": 0, "checks": 0, "videos": 0}
    assert not (w.dir / "EX1").exists()


def test_rows_are_protected():
    w = World()
    a = args()
    assert gv.handle(w.row("A", status="approved"), a, {})[0] == "skipped"
    assert gv.handle(w.row("G", status="generated"), a, {})[0] == "skipped"
    assert gv.handle(w.row("R", status="rejected"), a, {})[0] == "skipped"
    assert gv.handle(w.row("N", spec=None), a, {})[0] == "skipped, no pose spec"
    assert gv.handle(w.row("P", spec={**SPEC, "camera": "above"}), a, {})[0] == "skipped, no pose spec"
    assert w.updates == []


def test_clips_are_shared_only_when_trustworthy():
    w = World()
    w.row("A", name="Plank", status="approved", video_url="u", spec=None)
    w.row("B", name="plank ", spec=None)
    w.row("C", name="Row", status="generated", video_url="u", video_qa={"passed": False})
    w.row("D", name="Row", spec=None)
    code, out = run_main("--ids", "A", "B", "C", "D", "--force")
    assert w.rows["B"]["video_status"] == "generated" and "shared clip of A" in w.rows["B"]["video_prompt"]
    assert w.rows["D"]["video_status"] == "none"                   # C failed its audit: not shared
    assert w.rows["A"]["video_status"] == "approved"               # never matched against itself


def test_approval_needs_a_clip_and_respects_the_audit():
    w = World()
    w.row("A", status="generated", video_url="u", video_qa={"passed": True})
    w.row("B", status="rejected", video_url="u", video_qa={"passed": False, "failures": ["bar at waist"]})
    w.row("C", status="none")
    code, out = run_main("--approve", "A", "B", "C", "ZZ")
    assert w.rows["A"]["video_status"] == "approved"
    assert w.rows["B"]["video_status"] == "rejected" and "bar at waist" in out
    assert w.rows["C"]["video_status"] == "none" and "ZZ: no such exercise" in out
    run_main("--approve", "B", "--force")
    assert w.rows["B"]["video_status"] == "approved"


def test_rejection_sets_files_aside_and_feeds_the_next_attempt():
    w = World()
    ex = w.row("EX1")
    quiet(gv.process, ex, args())
    run_main("--reject", "EX1", "--reason", "bar drifts forward of the feet")
    assert w.rows["EX1"]["video_status"] == "rejected"
    assert not (w.dir / "EX1/clip.mp4").exists() and len(list((w.dir / "EX1/archive").iterdir())) == 1
    assert len(list((w.dir / "EX1/keyframes/archive").iterdir())) == 2
    w.prompts.clear()
    quiet(gv.process, dict(w.rows["EX1"]), args(retry_rejected=True))
    assert "bar drifts forward of the feet" in w.prompts[0]


def test_auditing_existing_clips_updates_status_safely():
    w = World()
    for eid, status in (("G", "generated"), ("A", "approved")):
        w.row(eid, name=eid, status=status, video_url="u")
        (w.dir / eid).mkdir()
        (w.dir / eid / "clip.mp4").write_bytes(MP4)
    w.video_marker = b"BADBAR"
    code, out = run_main("--qa-existing", "--ids", "G", "A")
    assert w.rows["G"]["video_status"] == "rejected"
    assert w.rows["A"]["video_status"] == "approved" and "WARNING" in out
    assert w.rows["A"]["video_qa"]["passed"] is False


def test_specs_are_validated_before_loading():
    w = World()
    w.row("EX1", spec=None)
    w.row("EX2", spec=None)
    f = w.dir / "specs.json"
    f.write_text(json.dumps({"EX1": SPEC, "EX2": {**SPEC, "mid_pose": ""}, "NOPE": SPEC}))
    code, out = run_main("--load-specs", str(f))
    assert "loaded 1 of 3" in out and w.rows["EX1"]["pose_spec"] == SPEC and w.rows["EX2"]["pose_spec"] is None


# ------------------------------------------------------------------ provider errors

def test_openai_errors_are_classified():
    World()
    sent = []

    def post(url, **kw):
        sent.append(url)
        return reply

    gv.requests.post = post
    reply = Resp(429, '{"error": {"type": "insufficient_quota", "message": "You have no credits remaining."}}')
    raises(gv.BillingError, gv.openai_post, "chat/completions", json={})
    reply = Resp(401, '{"error": {"message": "Incorrect API key"}}')
    raises(gv.BillingError, gv.openai_post, "chat/completions", json={})
    sent.clear()
    reply = Resp(429, '{"error": {"type": "rate_limit_exceeded", "message": "Slow down"}}')
    assert gv.openai_post("chat/completions", json={}).status_code == 429 and len(sent) == 4
    assert gv.model_unavailable(Resp(404, "The model `gpt-x` does not exist or you do not have access to it."))
    assert not gv.model_unavailable(Resp(400, "Your request was rejected by the model safety system."))


def test_files_are_validated():
    w = World()
    short = w.dir / "short.mp4"
    short.write_bytes(MP4[:2000])
    good = w.dir / "good.mp4"
    good.write_bytes(MP4)
    text = w.dir / "error.png"
    text.write_bytes(b"<html>gateway timeout</html>" * 1000)
    assert gv.valid_mp4(good) and not gv.valid_mp4(short) and not gv.valid_image(text)
    assert not gv.valid_image(w.dir / "missing.png")


if __name__ == "__main__":
    tests = [(n, f) for n, f in sorted(globals().items()) if n.startswith("test_") and callable(f)]
    failed = 0
    for name, fn in tests:
        try:
            fn()
            print(f"  ok    {name[5:].replace('_', ' ')}")
        except Exception:
            failed += 1
            print(f"  FAIL  {name[5:].replace('_', ' ')}")
            traceback.print_exc()
    print(f"\n{len(tests) - failed} of {len(tests)} passed")
    sys.exit(1 if failed else 0)
