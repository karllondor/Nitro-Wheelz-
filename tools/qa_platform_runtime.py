"""Shared pixel and input checks for the exported Linux and Web games."""
import csv
import io
import json
import os
import re
import subprocess
import time
from statistics import median

from PIL import Image, ImageChops, ImageOps, ImageStat


# Tesseract is trained on dark text over a light page. The shipped UI is white
# Exo 2 italic on near-black glass, and the legacy white-on-black preprocessing
# read the compact responsive "YOUR RACE" heading as "YGUR RACE". Every variant
# therefore inverts the polarity. Matching stays exact: a label is accepted only
# when its words appear consecutively on one OCR line, character for character.
# (scale, binarise threshold or None, tesseract page-segmentation mode)
# The 190 thresholds keep only near-white glyphs, which isolates the light text
# of the accent-filled selected option from its glow and border.
OCR_VARIANTS = (
    (1, None, 11),
    (2, 128, 11),
    (3, 190, 11),
    (3, 190, 6),
    (2, None, 6),
    (3, None, 11),
    (2, 96, 12),
)


def _prepare(crop, scale, threshold):
    gray = crop.convert("L")
    if scale > 1:
        gray = gray.resize((gray.width * scale, gray.height * scale), Image.LANCZOS)
    if threshold is not None:
        gray = gray.point(lambda value: 255 if value > threshold else 0)
    # Dark glyphs on a light page, with a margin so edge glyphs are not clipped.
    return ImageOps.expand(ImageOps.invert(gray), 16 * scale, 255)


def _ocr_words(crop, scale, threshold, psm):
    stream = io.BytesIO()
    _prepare(crop, scale, threshold).save(stream, "PNG")
    data = subprocess.run(
        ["tesseract", "stdin", "stdout", "--psm", str(psm), "tsv"],
        input=stream.getvalue(), capture_output=True, check=True, timeout=120,
        # One OpenMP thread: the game, or a software-rendered browser, already saturates every core.
        env={**os.environ, "OMP_THREAD_LIMIT": "1"},
    ).stdout.decode()
    pad = 16 * scale
    lines = {}
    for word in csv.DictReader(io.StringIO(data), delimiter="\t"):
        clean = re.sub("[^A-Z0-9.]", "", (word.get("text") or "").upper())
        if clean:
            key = tuple(word[k] for k in ("block_num", "par_num", "line_num"))
            left, top = int(word["left"]) - pad, int(word["top"]) - pad
            lines.setdefault(key, []).append((clean, left / scale, top / scale,
                                              int(word["width"]) / scale, int(word["height"]) / scale))
    return list(lines.values())


def _overlap(a, b):
    """Intersection over union of two (left, top, right, bottom) boxes: a rival reading must fill the same space."""
    width = min(a[2], b[2]) - max(a[0], b[0])
    height = min(a[3], b[3]) - max(a[1], b[1])
    if width <= 0 or height <= 0:
        return 0.0
    inter = width * height
    return inter / ((a[2] - a[0]) * (a[3] - a[1]) + (b[2] - b[0]) * (b[3] - b[1]) - inter)


def _verdict(hits, readings, wanted, final):
    clusters = []
    for index, box in hits:
        for cluster in clusters:
            if _overlap(cluster["box"], box) > .4:
                cluster["votes"][index] = box
                break
        else:
            clusters.append({"box": box, "votes": {index: box}})
    accepted = []
    for cluster in clusters:
        votes = len(cluster["votes"])
        against = sum(1 for index, windows in enumerate(readings) if index not in cluster["votes"]
                      and any(words != wanted and _overlap(cluster["box"], box) > .4 for words, box in windows))
        if (votes >= 3 and against == 0) or (final and votes >= 2 and votes > against):
            boxes = list(cluster["votes"].values())
            accepted.append(tuple(sum(b[k] for b in boxes) / len(boxes) for k in range(4)))
    return accepted


def find_text(image, target, area=None, variants=OCR_VARIANTS):
    """Return the centres of `target`, accepted only on a consensus of independent OCR readings.

    Matching is exact: the words must be read as that text, consecutively on one
    OCR line. A single preprocessing variant is not trusted on its own, because a
    threshold can turn a G into an O. A location is accepted when at least two
    variants read the target there and they outnumber the variants that read other
    words in the same place (a genuinely different label such as "YGUR RACE" is
    read as such by most variants and is rejected). `area` is (x0, y0, x1, y1).
    """
    x, y = area[:2] if area else (0, 0)
    crop = image.crop(area) if area else image
    wanted = target.upper().split()
    count = len(wanted)
    readings = []   # per variant: the windows of `count` words as (words, box)
    hits = []       # (variant index, box)
    for index, (scale, threshold, psm) in enumerate(variants):
        windows = []
        for words in _ocr_words(crop, scale, threshold, psm):
            for i in range(len(words) - count + 1):
                span = words[i:i + count]
                box = (min(w[1] for w in span), min(w[2] for w in span),
                       max(w[1] + w[3] for w in span), max(w[2] + w[4] for w in span))
                windows.append(([w[0] for w in span], box))
                if [w[0] for w in span] == wanted:
                    hits.append((index, box))
        readings.append(windows)
        # Three agreeing readings and no dissent: no need to run the remaining variants.
        if len({i for i, _ in hits}) >= 3 and _verdict(hits, readings, wanted, False):
            break
    accepted = _verdict(hits, readings, wanted, True)
    return [(x + round((box[0] + box[2]) / 2), y + round((box[1] + box[3]) / 2)) for box in accepted]


def text_points(image, target, area=None):
    if target == "PAUSED" and area is None:
        # On desktop/Web the title sits over a moving track on the left.
        # A full-screen OCR pass can merge its letters with the orange slashes.
        w, h = image.size
        title = find_text(image, target, (0, int(h * .20), int(w * .50), int(h * .46)))
        if title:
            yield from title
            return
    yield from find_text(image, target, area)


def desktop_buttons(width, height, profile):
    """Real-pixel CAMERA and PAUSE rectangles on Web. Native PC has no buttons.

    Port of NitroHudStyle.desktop_metrics: the project stretches a 1280x720 base
    with canvas_items/expand, and every desktop control is laid out in design
    pixels of k = clamp(window_height / 1080, 0.88, 1.6) real pixels each.
    """
    if profile != "web":
        return {}
    k = min(1.6, max(0.88, height / 1080))
    w, h = width / k, height / k
    edge = min(26.0, max(12.0, min(w, h) * .020))
    edge = max(edge, 16.0)
    row_y = edge + 76.0 + 3.0  # bank height and gap, in design pixels
    pause = (w - edge - 104.0, row_y, 104.0, 44.0)
    camera = (pause[0] - 10.0 - 118.0, row_y, 118.0, 44.0)
    return {name: tuple(round(v * k, 1) for v in rect) for name, rect in (("camera", camera), ("pause", pause))}


def image_delta(a, b, box):
    return ImageStat.Stat(ImageChops.difference(a.crop(box), b.crop(box)).convert("L")).mean[0]


def foreground(image):
    w, h = image.size
    return w // 4, h // 5, 3 * w // 4, 4 * h // 5


def lamp_gain(enabled, disabled):
    w, h = enabled.size
    # Central forward asphalt, away from HUD and car/dashboard.
    box = (int(w * .38), int(h * .27), int(w * .62), int(h * .54))
    gain = ImageChops.subtract(enabled.crop(box).convert("L"), disabled.crop(box).convert("L"))
    return sum(gain.histogram()[5:])


def red_pixels(image):
    w, h = image.size
    car_region = image.crop((int(w * .43), int(h * .46), int(w * .57), int(h * .79)))
    return sum(1 for r, g, b in car_region.getdata() if r > 225 and r > 1.7 * max(g, b, 1))


def rear_lens_signal(image):
    """Measure both rear lamp clusters on the default red QA car, not its paint.

    Locate the car in the reference chase camera using the broad red silhouette;
    the narrow lower left/right bands follow it when the brake enters reverse.
    Use mean red-channel excess over green/blue, not saturated body pixel count.
    """
    w, h = image.size
    x0, y0 = int(w * .43), int(h * .42)
    crop = image.crop((x0, y0, int(w * .57), int(h * .80))).convert("RGB")
    points = [(i % crop.width, i // crop.width) for i, (r, g, b) in enumerate(crop.getdata())
              if r > 100 and r > 1.35 * max(g, b, 1)]
    assert len(points) > 150, "Default red QA car not visible in chase camera"
    left, right = min(p[0] for p in points), max(p[0] for p in points) + 1
    top, bottom = min(p[1] for p in points), max(p[1] for p in points) + 1
    width, height = right-left, bottom-top
    assert width >= 35 and height >= 35, "QA car silhouette too small"
    values = []
    for a, b in ((.08, .29), (.71, .94)):
        box = (round(left+a*width), round(top+.88*height),
               round(left+b*width), round(top+.98*height))
        pixels = list(crop.crop(box).getdata())
        values.append(sum(max(0, r-max(g,b)) for r,g,b in pixels) / len(pixels))
    return values


def warm_selection_fraction(image, box):
    """Share of accent-filled pixels in `box`: the selected pause option is the only one drawn in the accent fill."""
    pixels = list(image.crop(box).convert("RGB").getdata())
    return sum(1 for r, g, b in pixels if r > 40 and r > g + 11 and g > b + 5) / max(len(pixels), 1)


CAMERA_VIEWS = ("TOP-DOWN", "CHASE", "CHASE CLOSE")
BRAKE_LENS_DELTA = 8.0


class RuntimeChecks:
    def __init__(self, driver, output, profile):
        self.driver = driver
        self.output = output
        self.profile = profile
        self.verdict = {}
        output.mkdir(parents=True, exist_ok=True)

    def capture(self, label=None):
        image = self.driver.image().convert("RGB")
        if label:
            image.save(self.output / (label + ".png"))
        return image

    def expect(self, label, area=None, timeout=40):
        stop = time.monotonic() + timeout
        while time.monotonic() < stop:
            image = self.capture()
            hits = list(text_points(image, label, area))
            if hits:
                return hits[0]
            time.sleep(.25)
        self.capture("failure")
        raise AssertionError(f"Could not find {label!r} in the running {self.profile} game")

    def select(self, label, area=None):
        self.driver.click(*self.expect(label, area))
        time.sleep(.5)

    def go(self, label, arrives, area=None, timeout=60, patience=1.6, arrives_area=None):
        """Click `label` until the `arrives` text is on screen.

        Real pointer clicks are occasionally dropped while a software-rendered
        frame is still being drawn. A navigating button disappears once it
        worked, so clicking it again after `patience` seconds is harmless and the
        destination is always asserted from the actual pixels.
        """
        stop = time.monotonic() + timeout
        last_click = 0.0
        last_hit = None
        while time.monotonic() < stop:
            image = self.capture()
            if list(text_points(image, arrives, arrives_area)):
                return
            if time.monotonic() - last_click >= patience:
                hits = list(text_points(image, label, area))
                if hits:
                    last_hit = hits[0]
                elif last_hit is not None and time.monotonic() - last_click >= 2 * patience:
                    # v0.1.65: a release-build window can drop the first release after a keyboard page change and
                    # leave the button drawn pressed (darker), which OCR may not read; the destination has not
                    # appeared, so the same control is still there: press it again at the point that was found.
                    hits = [last_hit]
                if hits:
                    self.driver.click(*hits[0])
                    last_click = time.monotonic()
            time.sleep(.2)
        self.capture("failure")
        raise AssertionError(f"Clicking {label!r} never reached {arrives!r} in the running {self.profile} game")

    def confirm(self, button, prompt, arrives, timeout=60, arrives_area=None):
        """Perform a pause action using its visible state and require navigation.

        A None prompt represents a single-press action in v0.1.64.

        A successful input injection does not prove Godot accepted the click.
        The two-press prompt expires after 2.5 seconds, so reacquire the current
        label after a dropped click or an expiry. Dispatch an unarmed action's
        two clicks without a screenshot/OCR cycle between them: observation on
        software rendering can take longer than the entire confirmation window.
        The race HUD remains visible behind pause: an arrival label alone is
        not evidence that a restart or menu transition actually happened.
        """
        started = time.monotonic()
        stop = started + timeout
        x, y = self.expect(button, timeout=timeout)
        image = self.capture()
        headings = list(text_points(image, "PAUSED"))
        assert headings, f"{button!r} confirmation must start in the pause menu"
        assert not list(text_points(image, arrives, arrives_area)), (
            f"Arrival label {arrives!r} is already visible behind pause; choose a distinct destination")
        hx, hy = headings[0]
        half_w, half_h = max(180, image.width // 4), max(22, image.height // 25)
        area = (max(0, x-half_w), max(0, y-half_h),
                min(image.width, x+half_w), min(image.height, y+half_h))
        header = (max(0, hx-160), max(0, hy-28),
                  min(image.width, hx+160), min(image.height, hy+28))
        slug = re.sub(r"[^a-z0-9]+", "-", button.lower()).strip("-")
        record = {"button": button, "prompt": prompt, "arrives": arrives,
                  "status": "RUNNING", "events": []}
        self.verdict.setdefault("confirmations", []).append(record)
        armed_saved = False
        confirmed = False
        retry_single_at = started
        while time.monotonic() < stop:
            image = self.capture()
            paused = bool(list(text_points(image, "PAUSED", header)))
            if not paused:
                if confirmed and list(text_points(image, arrives, arrives_area)) and not (
                        list(text_points(image, button, area)) or (prompt and list(text_points(image, prompt, area)))):
                    record.update(status="PASS", elapsed_s=round(time.monotonic()-started, 3))
                    image.save(self.output / f"confirm-{slug}-arrived.png")
                    return
            elif prompt or time.monotonic() >= retry_single_at:
                # Re-read the changed caption; its centre can differ from the
                # initial label. Never click when neither action is visible.
                hits = list(text_points(image, prompt, area)) if prompt else []
                state = ("armed" if hits else "unarmed") if prompt else "single"
                if not hits:
                    hits = list(text_points(image, button, area))
                # OCR can finish after the previous click has left pause. Recheck the stable
                # title region in a fresh frame so a retry cannot click the destination page.
                if hits and image_delta(image, self.capture(), header) <= 8 and time.monotonic() < stop:
                    input_started = time.monotonic()
                    if state == "unarmed":
                        pair = getattr(self.driver, "confirm_pair", None)
                        if pair is not None:
                            pair(*hits[0])
                        else:
                            # Native driver: same two real presses, no image
                            # readback or OCR inserted between them.
                            self.driver.click(*hits[0])
                            self.driver.click(*hits[0])
                    else:
                        self.driver.click(*hits[0])
                    # Scene loading can leave the previous pause frame visible.
                    # A queued second press would activate the underlying menu.
                    if state == "single":
                        retry_single_at = time.monotonic() + 3
                    confirmed = True
                    record["events"].append({"state": state, "point": list(hits[0]),
                                             "presses": 2 if state == "unarmed" else 1,
                                             "input_s": round(time.monotonic()-input_started, 3),
                                             "elapsed_s": round(time.monotonic()-started, 3)})
                    if state == "armed" and not armed_saved:
                        image.save(self.output / f"confirm-{slug}-armed.png")
                        armed_saved = True
            time.sleep(.1)
        record.update(status="FAIL", elapsed_s=round(time.monotonic()-started, 3))
        self.capture("failure")
        self.save()
        raise AssertionError(f"Confirming {button!r} never reached {arrives!r} with pause closed "
                             f"in the running {self.profile} game")

    def key(self, name, hold=.13):
        self.driver.key(name, True)
        time.sleep(hold)
        self.driver.key(name, False)
        time.sleep(.4)

    # ---- race HUD buttons -------------------------------------------------
    def hud_button(self, name):
        """Click the CAMERA or PAUSE button at the centre of its current-layout rectangle.

        The rectangle is derived from the live window size (see desktop_buttons).
        When the label is legible, it must lie inside that rectangle, so a layout
        drift between the game and this harness is reported rather than hidden.
        """
        image = self.capture()
        x, y, w, h = desktop_buttons(*image.size, self.profile)[name]
        label = name.upper()
        found = find_text(image, label, (int(x) - 8, int(y) - 6, int(x + w) + 8, int(y + h) + 6))
        read = bool(found)
        if found:
            assert x <= found[0][0] <= x + w and y <= found[0][1] <= y + h, (
                f"{label} label at {found[0]} is outside the layout rectangle {(x, y, w, h)}")
        self.driver.click(round(x + w / 2), round(y + h / 2))
        time.sleep(.72)
        return read

    def action(self, camera):
        if self.profile == "web":
            return self.hud_button("camera" if camera else "pause")
        self.key("c" if camera else "Escape")

    def camera_mode(self):
        """Saved camera mode (the game persists every user camera change), if the driver can read it."""
        reader = getattr(self.driver, "camera_mode", None)
        return reader() if reader else None

    def pause(self):
        # Escape toggles. Re-sending it while OCR observes a slow frame can
        # close the very modal that the previous press just opened.
        self.action(camera=False)
        self.expect("PAUSED", timeout=45)

    @staticmethod
    def _resume_points(image):
        # The Park has more actions, so the first row follows the heading at a
        # different height. Isolate its gold glyphs from the focus ring and HUD.
        width, height = image.size
        headings = find_text(image, "PAUSED", (0, 0, width // 2, height // 2))
        if not headings:
            return []
        y = headings[0][1]
        return find_text(image, "RESUME", (0, y + 12, width // 3, min(height, y + round(height * .17))))

    def resume(self):
        stop = time.monotonic() + 45
        while time.monotonic() < stop:
            image = self.capture()
            hits = self._resume_points(image)
            if not hits and not list(text_points(image, "PAUSED")):
                if self.profile == "web":
                    self.expect("CAMERA", self._camera_area(image))
                else:
                    self.expect("KMH", self._dial_area(image))
                return
            if hits:
                self.driver.click(*hits[0])
                time.sleep(1.2)
        self.capture("failure")
        raise AssertionError("RESUME did not close the pause menu")

    @staticmethod
    def _dial_area(image):
        # Locate the KM/H print inside the native PC dial. Reading the entire
        # corner also includes tach marks, large digits, scenery and drift text.
        w, h = image.size
        k = min(1.6, max(.88, h / 1080))
        edge = min(26, max(12, min(w, h) * .020 / k)) * k
        r = min(138, max(86, h * .125 / k)) * k * 1.2
        cx, cy = w - edge - r, h - edge - 34 * k - r
        return round(cx - .53*r), round(cy + .28*r), round(cx + .53*r), round(cy + .50*r)

    def _camera_area(self, image):
        x, y, w, h = desktop_buttons(*image.size, self.profile)["camera"]
        return int(x) - 8, int(y) - 6, int(x + w) + 8, int(y + h) + 6

    # ---- pause options ----------------------------------------------------
    def pause_option(self, title, label, options):
        """Click `label` in the pause-menu row headed `title`, then require it to show as selected.

        The row is found from its heading and every option from its own label
        pixels, so the check follows the current compact menu on any window size
        and never relies on fixed coordinates. The accent fill of the chosen
        cell must replace the previous selection.
        """
        self.pause()
        for attempt in range(4):
            image = self.capture()
            tx, hy = self.expect(title, (image.width // 2, 0, image.width, image.height))
            time.sleep(.3)
            image = self.capture()
            # v0.1.65: the option row sits under its own left-aligned card title (pause side column), not under the
            # centred PAUSED heading of the v0.1.64 modal; search a band anchored on the title.
            row = (max(tx - 200, 0), hy + 4, min(tx + 360, image.width), hy + 96)
            cells = {name: find_text(image, name, row) for name in options}
            missing = [name for name, hit in cells.items() if not hit]
            if missing:
                self.capture("failure")
                raise AssertionError(f"Pause row {title!r} is missing options {missing}")
            self.driver.click(*cells[label][0])
            time.sleep(.7)
            now = self.capture()
            if not self._resume_points(now):
                self.pause()  # a queued click resumed the game under slow software frames
                continue
            shares = {name: warm_selection_fraction(now, (hit[0][0] - 24, hit[0][1] - 6, hit[0][0] + 24, hit[0][1] + 6))
                      for name, hit in cells.items()}
            if shares[label] > .35 and all(share < .15 for name, share in shares.items() if name != label):
                self.resume()
                return shares[label]
        self.capture("failure")
        raise AssertionError(f"{label!r} did not become the selected {title!r} option: {shares}")

    def switch_time(self, label):
        return self.pause_option("TIME OF DAY", label, ("DAWN", "DAY", "GOLDEN HOUR", "NIGHT"))

    def switch_lamps(self, label):
        return self.pause_option("VEHICLE LIGHTS", label, ("AUTO", "ON", "OFF"))

    def _observe_brake_lenses(self, reference, lit, label, timeout):
        start = time.monotonic()
        polls = 0
        while True:
            frame = self.capture()
            signals = rear_lens_signal(frame)
            polls += 1
            brighter = [v > baseline + BRAKE_LENS_DELTA for v, baseline in zip(signals, reference)]
            matched = all(brighter) if lit else not any(brighter)
            elapsed = time.monotonic() - start
            if matched or elapsed >= timeout:
                frame.save(self.output / (label + ".png"))
                self.verdict.setdefault("rear_lens_observations", {})[label] = {
                    "polls": polls, "elapsed_ms": round(elapsed * 1000), "matched": matched,
                    "red_excess": [round(v, 2) for v in signals],
                }
                return frame, matched
            time.sleep(.1)

    def check_brake_lenses(self, timeout=12):
        released = self.capture("12-day-released-off")
        reference = rear_lens_signal(released)
        samples = [released]
        cases = (("13-day-handbrake-off", ("Space",)),
                 ("14-day-combined-brakes-off", ("Space", "s")),
                 ("15-day-brake-off", ("s",)))
        for label, keys in cases:
            # Keep the actual X11/browser keys down while observing. A fixed
            # sleep can sample the earlier frame on a slow software renderer.
            try:
                for key in keys:
                    self.driver.key(key, True)
                time.sleep(.32)
                frame, _ = self._observe_brake_lenses(reference, True, label, timeout)
                samples.append(frame)
            finally:
                for key in reversed(keys):
                    self.driver.key(key, False)
            # Establish a fresh dark baseline before every independent input
            # case so a previous held input cannot satisfy the next case.
            released_frame, cleared = self._observe_brake_lenses(reference, False, label + "-released", timeout)
            if not cleared:
                self.save()
                raise AssertionError(f"Both brake lamp clusters must clear after releasing {keys}")
            reference = rear_lens_signal(released_frame)

        counts = [red_pixels(frame) for frame in samples]
        signals = [rear_lens_signal(frame) for frame in samples]
        self.verdict.update(red_pixels_released_handbrake_combined_brake=counts,
                            rear_lens_red_excess=[[round(v, 2) for v in pair] for pair in signals])
        self.save()  # preserve measurement even on failure
        assert all(pair[i] > signals[0][i] + BRAKE_LENS_DELTA for pair in signals[1:] for i in range(2)), (
            f"Both brake lamp clusters must stand out in every input state: {signals}; whole-car red counts {counts}")

    # ---- scripted sessions --------------------------------------------------
    def official(self):
        self.expect("WELCOME")
        self.capture("01-welcome")
        self.driver.type("PLATFORM QA")
        self.key("Enter")
        self.expect("NITRO WHEELZ PARK")
        self.capture("01b-main-menu")
        # Freestyle is distinct from the tutorial Park.
        self.go("DRIFT NOW", "FREESTYLE")
        setup = self.capture("02-race-setup")
        width, height = setup.size
        # Anchor the preset to the Time of Day panel above the car in Freestyle.
        right_top = (width // 2, int(height * .18), width, int(height * .36))
        _, heading_y = self.expect("TIME OF DAY", right_top)
        preset_row = (width // 2, heading_y + int(height * .035), width, heading_y + int(height * .115))
        self.expect("GOLDEN HOUR", preset_row)
        # The car name also contains DRIFT. Only the footer launches a session.
        race_card = (0, 0, width//3, height//5)
        self.go("DRIFT", "LAP", area=(width // 2, int(height * .82), width, height), arrives_area=race_card)
        start = self.capture("03-circuit-top-down")
        # The track can be visible before it begins accepting drive input.
        # Prove the lap timer left zero before testing that restart resets it.
        clock_area = None
        if self.profile != "web":
            cx, cy = self.expect("0000.00", race_card)
            clock_area = (cx - 58, cy - 19, cx + 58, cy + 19)
        for _ in range(5):
            self.key("w", 1.65)
            moved = self.capture("04-keyboard-throttle")
            delta = image_delta(start, moved, foreground(start))
            if delta > 3 and (clock_area is None or not find_text(moved, "0000.00", clock_area)):
                break
        else:
            raise AssertionError(f"Throttle did not start the clock and move the circuit view: {delta}")
        self.pause()
        self.capture("04b-race-pause")
        self.resume()
        self.pause()
        # The native race clock is running when we open the modal. A successful
        # restart returns it to 00:00.00 (OCR strips the colon).
        if self.profile == "web":
            self.confirm("RESTART", None, "CAMERA")
        else:
            self.confirm("RESTART", None, "0000.00", arrives_area=clock_area)
        self.key("r")
        self.expect("LAP", race_card)
        self.pause()
        self.confirm("GARAGE MENU", None, "NITRO WHEELZ PARK")
        self.expect("NITRO WHEELZ PARK")
        self.verdict["official_throttle_delta"] = round(delta, 2)

    def cycle_cameras(self):
        """Cycle all three views with each platform's primary input and keyboard C."""
        first = self.capture()
        deadline = time.monotonic() + 6
        while True:
            time.sleep(.25)
            frame = self.capture()
            if image_delta(first, frame, foreground(frame)) <= 2:
                break
            if time.monotonic() >= deadline:
                frame.save(self.output / "05-park-top-down-failure.png")
                raise AssertionError("Park Top-down view did not settle before the camera test")
            first = frame
        frame.save(self.output / "05-park-top-down.png")
        views = {"TOP-DOWN": frame}
        deltas = {}
        order = []
        returns = []

        def step(trigger, expected, label):
            if trigger == "mouse":
                self.action(camera=True)
            else:
                self.key("c")
            previous = order[-1] if order else "TOP-DOWN"
            # A low-FPS compositor may still show the frame from before C.
            # Observe the single input until both the new frame and mode arrive.
            # The first native Forward+ camera can also compile a new pipeline on software Vulkan.
            deadline = time.monotonic() + (45 if self.profile == "linux" else 6)
            while True:
                frame = self.capture()
                change = image_delta(views[previous], frame, foreground(frame))
                saved = self.camera_mode()
                returned = image_delta(views["TOP-DOWN"], frame, foreground(frame)) if expected == "TOP-DOWN" else None
                # The setting can be saved ahead of a fully drawn return frame.
                # Keep the original framing assertion within the observation window.
                matches_reference = returned is None or returned < min(*deltas.values(), round(change, 2))
                if change > 8 and saved in (None, CAMERA_VIEWS.index(expected)) and matches_reference:
                    if returned is not None:
                        returns.append(round(returned, 2))
                    break
                if time.monotonic() >= deadline:
                    frame.save(self.output / (label + "-failure.png"))
                    raise AssertionError(
                        f"{trigger} {previous} to {expected}: frame delta {change}, saved mode {saved}, "
                        f"Top-down reference delta {returned}, transitions {deltas}"
                    )
                time.sleep(.1)
            frame.save(self.output / (label + ".png"))
            deltas[f"{previous}>{expected}"] = round(change, 2)
            views.setdefault(expected, frame)
            order.append(expected)

        primary = "mouse" if self.profile == "web" else "key"
        step(primary, "CHASE", "06-park-chase")
        step(primary, "CHASE CLOSE", "06b-park-chase-close")
        step("key", "TOP-DOWN", "06c-park-top-down-again")
        step("key", "CHASE", "06d-key-chase")
        step("key", "CHASE CLOSE", "06e-key-chase-close")
        step("key", "TOP-DOWN", "06f-key-top-down")
        close_vs_chase = image_delta(views["CHASE"], views["CHASE CLOSE"], foreground(views["CHASE"]))
        assert close_vs_chase > 8, f"CHASE and CHASE CLOSE look the same: {close_vs_chase}"
        self.verdict["camera_cycle_deltas"] = deltas
        self.verdict["camera_top_down_return_deltas"] = returns
        return deltas

    def park(self):
        self.go("DRIFT PARK", "FREE DRIVE")
        if self.profile == "web":
            self.go("FREE DRIVE", "CAMERA")
        else:
            self.go("FREE DRIVE", "KMH", arrives_area=self._dial_area(self.capture()))
        deltas = self.cycle_cameras()
        delta = deltas["TOP-DOWN>CHASE"]
        self.key("Escape")
        self.expect("PAUSED")
        self.resume()
        presets = []
        for label in ("DAWN", "DAY", "GOLDEN HOUR", "NIGHT"):
            self.switch_time(label)
            presets.append(self.capture(f"07-{label.lower().replace(' ', '-')}"))
        preset_change = [image_delta(a, b, foreground(a)) for a, b in zip(presets, presets[1:])]
        assert all(delta > 2 for delta in preset_change), f"Some Park presets did not visibly change the view: {preset_change}"
        self.verdict["preset_transition_deltas"] = [round(delta, 2) for delta in preset_change]
        on = self.capture("08-night-headlights-auto")
        self.switch_lamps("OFF")
        off = self.capture("09-night-headlights-off")
        gain = lamp_gain(on, off)
        assert gain > 80, f"No measurable headlight gain on rendered asphalt: {gain} pixels"
        self.switch_lamps("ON")
        manual = self.capture("10-night-headlights-on")
        assert lamp_gain(manual, off) > 80, "Manual ON did not relight asphalt"
        self.switch_lamps("AUTO")
        self.action(camera=True)
        assert self.camera_mode() in (None, 1), "Camera input from TOP-DOWN must select CHASE"
        self.capture("11-night-chase-position")
        self.switch_time("DAY")
        self.switch_lamps("OFF")
        self.verdict.update(park_camera_delta=round(delta, 2), night_beam_pixels_gain=gain)
        self.check_brake_lenses()

    def run(self):
        self.official()
        self.park()

    def save(self):
        (self.output / "qa_summary.json").write_text(json.dumps(self.verdict, indent=2) + "\n")


def frame_metrics(samples_ms):
    ordered = sorted(samples_ms)
    middle = median(ordered)
    return {"median_ms": round(middle, 2), "p95_ms": round(ordered[int((len(ordered)-1) * .95)], 2),
            "fps_from_median": round(1000 / middle, 1), "samples": len(ordered)}
