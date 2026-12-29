#!/usr/bin/env python3
"""Check the packager's output before an upload (forever_tools.package): every file the TOC and XML load ships,
nothing from development does, a licence file and THIRD_PARTY.md do (with README's `## Credits` and THIRD_PARTY's
`## Players`, WFA-10 and WFA-31), and every spec that runs the addon passes on the packaged files.

    printf 'Package check\\n' > .release-notes.md
    <BigWigs packager release.sh> -d -z    # CI: the package job, with the release workflow's pinned packager
    python3 tools/check_package.py
"""

import sys
from pathlib import Path

try:
    from tools.forever_tools import package
except ModuleNotFoundError:
    from forever_tools import package

ROOT = Path(__file__).resolve().parent.parent
POLICY = package.Policy(
    addons=("TweaksForever",),
    specs=tuple(sorted(p.relative_to(ROOT).as_posix() for p in ROOT.glob("tests/*_spec.lua")))
    + (
        "tests/sim/exercise_scenario.lua",
        "tests/embedded_scenario.lua",
        "tests/sim/retail_merchant_scenario.lua",
        "tests/sim/retail_automation_scenario.lua",
        "tests/sim/retail_reward_scenario.lua",
        "tests/sim/gear_groups_scenario.lua",
        "tests/sim/gamepad_settings_scenario.lua",
        "tests/sim/ground_aoe_scenario.lua",
        "tests/sim/at_the_dungeon_scenario.lua",
    ),
    support=("tests", "tools/forever_sim"),
)

if __name__ == "__main__":
    sys.exit(package.main(ROOT, POLICY))
