#!/usr/bin/env python3
"""Golden fixtures for the Rails port: the old Python code (branch main, python/) run on fixed births.

Run from the repository root. It needs only Docker:

    old=$(mktemp -d) && git archive main python/ | tar -x -C "$old"
    docker run --rm -u "$(id -u):$(id -g)" -e HOME=/tmp -e MAIN_COMMIT="$(git rev-parse main)" \
      -v "$old/python:/old:ro" -v "$PWD:/astrohaze" -w /astrohaze python:3.12 \
      sh -c 'pip install --quiet --user pyswisseph==2.10.3.2 pytz==2026.6 && python script/generate_golden.py /old'

It writes test/fixtures/golden/<name>.json for each birth in BIRTHS:
- chart: VedicCalculator.calculate_chart, without dasha.current_mahadasha (it depends on today's date)
- yogas: YogaDetector.detect_all_yogas
- divisional: DivisionalCharts.get_all_divisional_charts for every chart type the old code knows
- meta: the inputs and the versions used

The old code treats its input time as UTC, so every birth here is a UTC instant and the Ruby tests pass
it straight to the calculation, skipping the time-zone conversion.

The only change to the old code's behaviour is the data source: it is pointed at vendor/ephe, the
files the Ruby code reads, instead of the built-in Moshier ephemeris it used. That keeps engine
differences near 1e-6 degrees.

A birth is refused when a longitude lies within MARGIN of a boundary where a tiny difference would
change a discrete result (sign, nakshatra, pada, divisional sign, yoga orb). Nudge its minute and
run again. degree_formatted (truncated minutes) is not guarded; compare it by formatting the
fixture's own longitude.

No real people: the births are made-up instants at real places.
"""

import json
import os
import sys
from datetime import datetime
from importlib.metadata import version
from itertools import combinations

MARGIN = 0.001  # degrees
CHART_TYPES = ["D1", "D7", "D9", "D10", "D12", "D16", "D20", "D24", "D30", "D60"]
GRAHAS = ["Sun", "Moon", "Mars", "Mercury", "Jupiter", "Venus", "Saturn", "Rahu", "Ketu"]
OUT_DIR = "test/fixtures/golden"

# name, UTC (year, month, day, hour, minute), latitude, longitude, place.
# The old code raises inside the polar circles (swe.houses fails for Placidus there), so the
# high-latitude birth is Reykjavik, just south of the Arctic Circle.
BIRTHS = [
    ("kolkata_1919", (1919, 5, 28, 14, 52), 22.5726, 88.3639, "Kolkata, India"),
    ("mumbai_1952", (1952, 7, 9, 3, 17), 19.0760, 72.8777, "Mumbai, India"),
    ("buenos_aires_1960", (1960, 1, 17, 2, 26), -34.6037, -58.3816, "Buenos Aires, Argentina"),
    ("london_1968", (1968, 10, 15, 11, 20), 51.5072, -0.1276, "London, United Kingdom"),
    ("reykjavik_1977", (1977, 12, 21, 8, 10), 64.1466, -21.9426, "Reykjavik, Iceland"),
    ("delhi_1985", (1985, 11, 23, 22, 41), 28.6139, 77.2090, "New Delhi, India"),
    ("new_york_1993", (1993, 8, 30, 17, 44), 40.7128, -74.0060, "New York, United States"),
    ("chennai_2001", (2001, 2, 2, 9, 5), 13.0827, 80.2707, "Chennai, India"),
    ("sydney_2010", (2010, 4, 6, 19, 33), -33.8688, 151.2093, "Sydney, Australia"),
    ("tokyo_2027", (2027, 6, 11, 5, 58), 35.6762, 139.6503, "Tokyo, Japan"),
]


def near_multiple(value, step):
    rest = value % step
    return min(rest, step - rest) < MARGIN


def boundary_problems(planets):
    problems = []
    for name, data in planets.items():
        lon = data["longitude"]
        deg = lon % 30
        checks = {
            "sign": near_multiple(lon, 30),
            "nakshatra": near_multiple(lon, 360 / 27),
            "pada": near_multiple(lon, 360 / 108),
            # D30 bands: 5/10/18/25 in odd signs, 5/12/20/25 in even signs
            "D30 band": any(abs(deg - edge) < MARGIN for edge in (5, 10, 12, 18, 20, 25)),
        }
        for n in (7, 9, 10, 12, 16, 20, 24, 60):
            checks[f"D{n} part"] = near_multiple(deg, 30 / n)
        problems += [f"{name} {lon:.6f} is near a {what} boundary" for what, hit in checks.items() if hit]

    # Conjunction orbs (10 and 15 degrees, wrapped) and the 3 degree combustion test (not wrapped).
    for a, b in combinations([g for g in GRAHAS if g in planets], 2):
        raw = abs(planets[a]["longitude"] - planets[b]["longitude"])
        wrapped = 360 - raw if raw > 180 else raw
        for limit in (3, 10, 15):
            for separation in {raw, wrapped}:
                if abs(separation - limit) < MARGIN:
                    problems.append(f"{a}-{b} separation {separation:.6f} is near the {limit} degree limit")
    return problems


def main(old_code_dir):
    sys.path.insert(0, old_code_dir)
    import swisseph as swe
    from divisional_charts import DivisionalCharts
    from vedic_calculator import VedicCalculator
    from yoga_detector import YogaDetector

    swe.set_ephe_path(os.path.abspath("vendor/ephe"))

    results, problems = [], []
    for name, (year, month, day, hour, minute), lat, lon, place in BIRTHS:
        moment = datetime(year, month, day, hour, minute)
        calculator = VedicCalculator()
        jd = calculator.calculate_julian_day(moment)

        _, flags = swe.calc_ut(jd, swe.MOON, swe.FLG_SWIEPH)
        if flags & swe.FLG_MOSEPH:
            sys.exit(f"{name}: the ephemeris files in vendor/ephe were not used")

        chart = calculator.calculate_chart(moment, lat, lon)
        chart["dasha"].pop("current_mahadasha", None)
        problems += [f"{name}: {problem}" for problem in boundary_problems(chart["planets"])]

        results.append((name, {
            "meta": {
                "name": name,
                "place": place,
                "utc": moment.isoformat() + "Z",
                "jd": jd,
                "latitude": lat,
                "longitude": lon,
                "generator": "script/generate_golden.py",
                "old_code_commit": os.environ.get("MAIN_COMMIT", "unknown"),
                "pyswisseph": version("pyswisseph"),
                "swiss_ephemeris": swe.version,
                "ephemeris": "vendor/ephe (.se1 files)",
            },
            "chart": chart,
            "yogas": YogaDetector().detect_all_yogas(chart),
            "divisional": DivisionalCharts().get_all_divisional_charts(chart["planets"], CHART_TYPES),
        }))

    if problems:
        sys.exit("Refused, nothing written. Nudge these births and run again:\n" + "\n".join(problems))

    os.makedirs(OUT_DIR, exist_ok=True)
    for name, fixture in results:
        with open(os.path.join(OUT_DIR, f"{name}.json"), "w", encoding="utf-8") as file:
            json.dump(fixture, file, indent=2, ensure_ascii=False)
            file.write("\n")
    print(f"Wrote {len(results)} fixtures to {OUT_DIR}")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit("usage: generate_golden.py <directory holding the old python/ code>")
    main(sys.argv[1])
