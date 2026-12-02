"""Train FSRS parameters on a Leerlus review history export.

Leerlus has no optimizer of its own. Export the history in the app
(Settings > Backups and review history > Export review history), then run
this on a desktop and paste the printed line into
Settings > SRS Algorithm > FSRS > Model parameters.

Setup (once, in a virtual environment):

    python -m venv .venv
    .venv/Scripts/pip install fsrs-rs-python==0.9.3   (Windows)
    .venv/bin/pip install fsrs-rs-python==0.9.3       (Linux/macOS)

Version 0.9.3 is pinned on purpose: it trains the 21-weight FSRS-6 model the
app's `fsrs` package runs. Later releases may train a different model.

Usage:

    python tool/fsrs_optimize.py leerlus_review_history_2026-12-02.csv

Only questions whose logged history starts from their very first answer are
used (prior_state 0). Questions that already had SM-2 progress when logging
began have no complete history, and the optimizer needs one.
"""

import argparse
import csv
import datetime
import sys
from collections import defaultdict

# Bounds the app accepts (`lowerBoundsParameters` / `upperBoundsParameters`
# in the `fsrs` Dart package); a value outside them is rejected on paste.
LOWER = [0.001, 0.001, 0.001, 0.001, 1.0, 0.001, 0.001, 0.001, 0.0, 0.0,
         0.001, 0.001, 0.001, 0.001, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.1]
UPPER = [100.0, 100.0, 100.0, 100.0, 10.0, 4.0, 4.0, 0.75, 4.5, 0.8,
         3.5, 5.0, 0.25, 0.9, 4.0, 1.0, 6.0, 2.0, 2.0, 0.8, 0.8]
# The app's defaults (`defaultParameters` in the Dart package), the baseline
# the trained weights are compared against.
APP_DEFAULTS = [0.2172, 1.1771, 3.2602, 16.1507, 7.0114, 0.57, 2.0966, 0.0069,
                1.5261, 0.112, 1.0178, 1.849, 0.1133, 0.3127, 2.2934, 0.2191,
                3.0004, 0.7536, 0.3332, 0.1437, 0.2]


def load_histories(path):
    """question_id -> [(local date, rating, prior_state)], oldest first."""
    histories = defaultdict(list)
    with open(path, newline="", encoding="utf-8") as f:
        for row in csv.DictReader(f):
            when = datetime.datetime.fromtimestamp(int(row["reviewed_at_ms"]) / 1000)
            histories[row["question_id"]].append(
                (when, int(row["rating"]), int(row["prior_state"])))
    for reviews in histories.values():
        reviews.sort(key=lambda r: r[0])
    return histories


def to_items(fsrs, histories):
    """One FSRSItem per review that came a day or more after the previous one,
    as fsrs-rs expects: the card's history up to and including that review,
    whose outcome is what the model learns to predict. Same-day repeats
    (learning steps) stay in the history but are not predicted themselves.
    delta_t is in whole days between the local dates of consecutive reviews."""
    items = []
    used = skipped = 0
    for reviews in histories.values():
        if reviews[0][2] != 0:
            skipped += 1
            continue
        used += 1
        history = []
        previous = None
        for when, rating, _ in reviews:
            delta = 0 if previous is None else (when.date() - previous.date()).days
            history.append(fsrs.FSRSReview(rating, delta))
            previous = when
            if delta > 0:
                items.append(fsrs.FSRSItem(list(history)))
    return items, used, skipped


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("csv", help="review history exported from Leerlus")
    args = parser.parse_args()

    try:
        import fsrs_rs_python as fsrs
    except ImportError:
        sys.exit("fsrs-rs-python is not installed; see the setup notes at the "
                 "top of this file.")

    histories = load_histories(args.csv)
    items, used, skipped = to_items(fsrs, histories)
    print(f"{sum(len(r) for r in histories.values())} answers, "
          f"{used} questions with a full history, {skipped} without "
          f"(skipped), {len(items)} training items.")
    if not items:
        sys.exit("Nothing to train on yet. Keep studying and export again later.")

    model = fsrs.FSRS(APP_DEFAULTS)
    weights = model.compute_parameters(items)
    if len(weights) != len(LOWER):
        sys.exit(f"Expected {len(LOWER)} weights, got {len(weights)}. Install "
                 "fsrs-rs-python==0.9.3 (see the top of this file).")
    weights = [min(max(w, lo), hi) for w, lo, hi in zip(weights, LOWER, UPPER)]

    before = model.evaluate(items)
    after = fsrs.FSRS(weights).evaluate(items)
    print(f"Log loss: default {before.log_loss:.4f}, trained {after.log_loss:.4f} "
          "(lower is better)")
    print(f"RMSE (bins): default {before.rmse_bins:.4f}, "
          f"trained {after.rmse_bins:.4f}")
    print()
    print("Paste into Leerlus (Settings > SRS Algorithm > Model parameters):")
    print(", ".join(f"{w:.4f}" for w in weights))


if __name__ == "__main__":
    main()
