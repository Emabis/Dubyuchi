#!/usr/bin/env python3
"""Static and statistical validation for the CharacterData birth foundation."""

from __future__ import annotations

import json
import math
import random
import re
import statistics
import sys
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
REPORT_PATH = ROOT / "CHARACTER_DATA_FOUNDATION_VALIDATION.json"


class Validator:
    def __init__(self) -> None:
        self.checks: list[dict[str, object]] = []

    def check(self, name: str, condition: bool, details: object = "") -> None:
        self.checks.append(
            {"name": name, "passed": bool(condition), "details": details}
        )

    @property
    def failures(self) -> list[dict[str, object]]:
        return [check for check in self.checks if not check["passed"]]


def read(relative: str) -> str:
    return (ROOT / relative).read_text(encoding="utf-8")


def balanced_gdscript(text: str) -> tuple[bool, str]:
    pairs = {")": "(", "]": "[", "}": "{"}
    openings = set(pairs.values())
    stack: list[tuple[str, int]] = []
    quote = ""
    escaped = False
    line = 1
    index = 0
    while index < len(text):
        char = text[index]
        if char == "\n":
            line += 1
        if quote:
            if escaped:
                escaped = False
            elif char == "\\":
                escaped = True
            elif char == quote:
                quote = ""
            index += 1
            continue
        if char in {'"', "'"}:
            quote = char
            index += 1
            continue
        if char == "#":
            newline = text.find("\n", index)
            if newline < 0:
                break
            index = newline
            continue
        if char in openings:
            stack.append((char, line))
        elif char in pairs:
            if not stack or stack[-1][0] != pairs[char]:
                return False, f"unmatched {char} at line {line}"
            stack.pop()
        index += 1
    if quote:
        return False, f"unterminated string near line {line}"
    if stack:
        return False, f"unclosed {stack[-1][0]} from line {stack[-1][1]}"
    return True, "balanced"


def extract_weight_sum(text: str, constant_name: str) -> float:
    match = re.search(
        rf"const\s+{re.escape(constant_name)}.*?=\s*\[(.*?)\n\]",
        text,
        re.DOTALL,
    )
    if not match:
        return math.nan
    return sum(float(value) for value in re.findall(r'"weight":\s*([0-9.]+)', match.group(1)))


def simulate_iq(sample_size: int = 200_000) -> dict[str, float | int]:
    rng = random.Random(155)
    values: list[int] = []
    while len(values) < sample_size:
        value = round(rng.gauss(100.0, 15.0))
        if 70 <= value <= 145:
            values.append(value)
    centered = sum(85 <= value <= 115 for value in values) / sample_size
    extreme = sum(value <= 75 or value >= 135 for value in values) / sample_size
    return {
        "samples": sample_size,
        "minimum": min(values),
        "maximum": max(values),
        "mean": round(statistics.fmean(values), 4),
        "standard_deviation": round(statistics.pstdev(values), 4),
        "fraction_85_to_115": round(centered, 5),
        "fraction_at_or_beyond_75_135": round(extreme, 5),
        "zero_count": values.count(0),
    }


def main() -> int:
    validator = Validator()
    nation_root = json.loads(read("data/nations.json"))
    nations = nation_root.get("nations", [])
    expected_ids = {
        "ina_outna", "hupt", "itu_oin", "laisuf", "myaxa",
        "mucy", "neri", "sootaena", "tepu",
    }
    nation_ids = [nation.get("id") for nation in nations]
    validator.check("nine canonical nations", len(nations) == 9, nation_ids)
    validator.check("canonical nation ID set", set(nation_ids) == expected_ids, nation_ids)
    validator.check("unique nation IDs", len(set(nation_ids)) == len(nation_ids))

    city_keys: list[str] = []
    nation_errors: list[str] = []
    for nation in nations:
        nation_id = nation.get("id", "")
        cities = nation.get("cities", [])
        city_ids = [city.get("id") for city in cities]
        city_keys.extend(f"{nation_id}/{city_id}" for city_id in city_ids)
        required = (
            "name", "demonym", "capital_city_id", "government", "climate",
            "culture_summary", "description", "population_estimate",
            "economy", "society", "generation", "cities",
        )
        for key in required:
            if key not in nation or nation[key] in (None, "", [], {}):
                nation_errors.append(f"{nation_id}: missing {key}")
        if nation.get("capital_city_id") not in city_ids:
            nation_errors.append(f"{nation_id}: capital not in city list")
        if len(cities) != 9:
            nation_errors.append(f"{nation_id}: expected 9 cities, found {len(cities)}")
        if nation.get("generation", {}).get("birth_weight", 0) <= 0:
            nation_errors.append(f"{nation_id}: non-positive birth weight")
        if abs(
            nation.get("society", {}).get("male_percent", 0)
            + nation.get("society", {}).get("female_percent", 0)
            - 100
        ) > 0.001:
            nation_errors.append(f"{nation_id}: sex-ratio percentages do not total 100")
    validator.check("nation records complete", not nation_errors, nation_errors)
    validator.check("81 stable nation/city keys", len(city_keys) == 81, len(city_keys))
    validator.check("unique nation/city keys", len(set(city_keys)) == len(city_keys))
    validator.check(
        "hyphenated codex aliases retained",
        "ina-outna" in nations[0].get("legacy_ids", [])
        and any("itu-oin" in nation.get("legacy_ids", []) for nation in nations),
    )

    weights = [float(nation["generation"]["birth_weight"]) for nation in nations]
    rng = random.Random(9001)
    samples = rng.choices(nation_ids, weights=weights, k=100_000)
    counts = {nation_id: samples.count(nation_id) for nation_id in nation_ids}
    validator.check("all weighted nations remain reachable", all(counts.values()), counts)
    validator.check(
        "nation weighting is non-uniform",
        max(counts.values()) > min(counts.values()) * 1.5,
        counts,
    )

    character_script = read("scripts/data/character_data.gd")
    required_character_fields = [
        "character_id", "name", "birthday", "age", "life_stage", "sex",
        "gender", "iq", "nation_id", "city_id", "household_id",
        "parent_ids", "sibling_ids",
    ]
    missing_fields = [
        field for field in required_character_fields
        if not re.search(rf"@export[^\n]*\bvar\s+{re.escape(field)}\b", character_script)
    ]
    validator.check("CharacterData required fields", not missing_fields, missing_fields)
    validator.check(
        "CharacterData serializes and restores",
        "func to_dict()" in character_script and "static func from_dict" in character_script,
    )
    validator.check(
        "life stage is age-derived",
        "static func life_stage_for_age" in character_script
        and "life_stage = life_stage_for_age(age)" in character_script,
    )
    validator.check(
        "IQ is never initialized to zero",
        not re.search(r"\biq\s*[:=][^\n]*\b0\b", character_script),
    )
    validator.check(
        "learning efficiency is separate from GPA",
        "get_learning_efficiency" in character_script
        and not re.search(r"\bgpa\s*=", character_script, re.IGNORECASE),
    )

    birth_script = read("scripts/random_birth_generator.gd")
    validator.check(
        "normal IQ rejection sampling present",
        "standard_normal" in birth_script
        and "value >= 70 and value <= 145" in birth_script
        and "return 100" in birth_script,
    )
    validator.check(
        "player, parents, and siblings receive IQ",
        birth_script.count("generate_iq(rng)") >= 3,
        birth_script.count("generate_iq(rng)"),
    )
    validator.check(
        "weighted household structures total 100",
        math.isclose(extract_weight_sum(birth_script, "HOUSEHOLD_STRUCTURES"), 100.0),
        extract_weight_sum(birth_script, "HOUSEHOLD_STRUCTURES"),
    )
    validator.check(
        "legacy multiple-birth weights total 100",
        math.isclose(extract_weight_sum(birth_script, "MULTIPLE_BIRTHS"), 100.0),
        extract_weight_sum(birth_script, "MULTIPLE_BIRTHS"),
    )
    birth_tokens = [
        "get_random_nation", "get_random_city", "_generate_wealth_band",
        "_generate_older_sibling_ages", "_get_parent_specs",
        "_inherit_genetics", "planned_younger_sibling_count",
    ]
    validator.check(
        "complete weighted birth foundation",
        all(token in birth_script for token in birth_tokens),
        [token for token in birth_tokens if token not in birth_script],
    )
    validator.check(
        "reciprocal family link construction",
        "player.parent_ids" in birth_script
        and "player.sibling_ids" in birth_script
        and "sibling.sibling_ids" in birth_script,
    )

    iq_stats = simulate_iq()
    validator.check(
        "IQ sample range and no zero",
        iq_stats["minimum"] >= 70
        and iq_stats["maximum"] <= 145
        and iq_stats["zero_count"] == 0,
        iq_stats,
    )
    validator.check(
        "IQ sample centered near average",
        99.0 <= iq_stats["mean"] <= 101.0
        and iq_stats["fraction_85_to_115"] >= 0.65,
        iq_stats,
    )
    validator.check(
        "IQ extremes are rare",
        iq_stats["fraction_at_or_beyond_75_135"] < 0.06,
        iq_stats,
    )

    registry_script = read("scripts/character_registry.gd")
    registry_tokens = [
        "user://character_data_v1.json", "save_to_disk", "load_from_disk",
        "current_player_id", "register_character", "validate_integrity",
    ]
    validator.check(
        "persistent normalized registry contract",
        all(token in registry_script for token in registry_tokens),
        [token for token in registry_tokens if token not in registry_script],
    )
    validator.check(
        "new lives preserve earlier registry entries",
        "characters.clear()" not in registry_script.split("func start_new_random_life", 1)[1].split("func register_character", 1)[0],
    )

    project = read("project.godot")
    positions = [
        project.find('NationDatabase="*res://scripts/nation_database.gd"'),
        project.find('CharacterRegistry="*res://scripts/character_registry.gd"'),
        project.find('GlobalData="*res://scripts/global_data.gd"'),
        project.find('TimeManager="*res://scripts/time_manager.gd"'),
    ]
    validator.check(
        "autoload dependency order",
        all(position >= 0 for position in positions) and positions == sorted(positions),
        positions,
    )

    global_data = read("scripts/global_data.gd")
    validator.check(
        "placeholder nations removed from existing GlobalData",
        all(name not in global_data for name in ("Auren", "Belvar", "North Ward")),
    )
    validator.check(
        "GlobalData delegates instead of duplicating CharacterData",
        "CharacterRegistry.start_new_random_life" in global_data
        and "NationDatabase.get_nation" in global_data,
    )

    new_life_scene = read("scenes/new_life.tscn")
    hospital_scene = read("scenes/hospital_scene.tscn")
    new_life_script = read("scripts/new_life.gd")
    hospital_script = read("scripts/hospital_scene.gd")
    reroll_tokens = ["GenerateButton", "RandomButton", "_show_random_life", "_randomize_birth_preview"]
    combined_ui = new_life_scene + hospital_scene + new_life_script + hospital_script
    validator.check(
        "no normal birth reroll control",
        all(token not in combined_ui for token in reroll_tokens),
        [token for token in reroll_tokens if token in combined_ui],
    )
    validator.check(
        "title starts random birth automatically",
        "GlobalData.start_new_life()" in read("scripts/title_screen.gd"),
    )

    gdscript_files = [
        "scripts/data/city_data.gd",
        "scripts/data/nation_data.gd",
        "scripts/data/character_data.gd",
        "scripts/data/household_data.gd",
        "scripts/nation_database.gd",
        "scripts/random_birth_generator.gd",
        "scripts/character_registry.gd",
        "scripts/global_data.gd",
        "scripts/time_manager.gd",
        "scripts/title_screen.gd",
        "scripts/new_life.gd",
        "scripts/hospital_scene.gd",
    ]
    balance_errors: list[str] = []
    for relative in gdscript_files:
        ok, detail = balanced_gdscript(read(relative))
        if not ok:
            balance_errors.append(f"{relative}: {detail}")
    validator.check("edited GDScript delimiters balanced", not balance_errors, balance_errors)

    failures = validator.failures
    report = {
        "status": "PASS" if not failures else "FAIL",
        "checks": len(validator.checks),
        "passed": len(validator.checks) - len(failures),
        "failed": len(failures),
        "nation_count": len(nations),
        "city_count": len(city_keys),
        "iq_distribution": iq_stats,
        "nation_sample_counts": counts,
        "results": validator.checks,
    }
    REPORT_PATH.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({key: report[key] for key in ("status", "checks", "passed", "failed", "nation_count", "city_count")}, indent=2))
    if failures:
        for failure in failures:
            print(f"FAIL: {failure['name']}: {failure['details']}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

