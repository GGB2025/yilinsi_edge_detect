from pathlib import Path
import json
import sys

root = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(root / "tools"))
from verify_project import dependencies, sha

manifest_path = root / "doc/FINAL_RELEASE.json"
manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
build_dir = "outflow_blackhat_ccl_fit_seed5"
build = root / build_dir
timing = json.loads((build / "timing_acceptance.json").read_text(encoding="utf-8"))
assert timing["accepted_with_existing_MIPI_exception"]
assert timing["timing_report_sha256"] == sha(build / "ti60f225_oob.timing.rpt")
assert sha(build / "ti60f225_oob.vdb") == sha(root / "outflow_blackhat_ccl_fit_v2/ti60f225_oob.vdb")
baseline = json.loads((root / "doc/REPLAY_INK_BUILD.json").read_text(encoding="utf-8"))
active = {name: sha(root / name) for name in sorted(dependencies())}
for name in ("ti60f225_oob.peri.xml", "constr/j7_menu.sdc", "rtl/ddr3_controller/common/efx_fifo_v2.3/efx_fifo_wrapper.v"):
    assert active[name] == baseline["source_sha256"][name], name
artifacts = {}
for extension in ("bit", "hex"):
    file = f"ti60f225_oob_J7_J34_blackhat_ccl_fit_20261113.{extension}"
    path = root / file
    assert sha(path) == sha(build / f"ti60f225_oob.{extension}")
    artifacts[extension] = {"file": file, "sha256": sha(path), "bytes": path.stat().st_size}
assert "PASS photo-derived digit fixtures" in (root / "analysis/blackhat_ccl_ocr_sim.log").read_text()
assert "PASS axis-aligned and rotated rectangle fitting" in (root / "analysis/least_squares_rectangle_sim.log").read_text()
new_release = {
    "build_directory": build_dir,
    "synthesis_directory": "outflow_blackhat_ccl_fit_v2",
    "seed": 5,
    "placer_effort_level": 2,
    "max_threads": 8,
    "synthesized_netlist_sha256": sha(build / "ti60f225_oob.vdb"),
    "timing": timing,
    "resources": {"XLRs": [60593, 60800], "Memory Blocks": [255, 256], "DSP Blocks": [51, 160]},
    "hardware_verified": False,
    "artifacts": artifacts,
}
release_path = "doc/VISION_BLACKHAT_CCL_FIT_BUILD.json"
(root / release_path).write_text(json.dumps(new_release, indent=2) + "\n", encoding="utf-8")
if manifest["current_release"] != release_path:
    manifest["previous_artifacts"] = manifest["artifacts"]
manifest["current_release"] = release_path
manifest["artifacts"] = artifacts
manifest["implementation_inputs"] = active
manifest["compiled_artifacts_match_current_source"] = True
manifest["source_changes_after_compiled_release"] = []
manifest["resources"] = new_release["resources"]
manifest["timing"] = {"build_directory": build_dir, **timing}
manifest["hardware_verified"] = False
manifest["source_and_bitstream_modified"] = True
retain = {name for name in manifest["retained_files"] if (root / name).is_file()}
retain.update({
    release_path, "doc/VISION_BLACKHAT_CCL_FIT.md", "analysis/run_vision_sim.ps1",
    "analysis/make_vision_fixtures.py", "analysis/vision_ocr_tb.sv", "analysis/vision_shape_tb.sv",
    "analysis/blackhat_ccl_ocr_sim.log", "analysis/least_squares_rectangle_sim.log",
    f"{build_dir}/ti60f225_oob.timing.rpt", f"{build_dir}/ti60f225_oob.route.rpt",
    f"{build_dir}/timing_acceptance.json", f"{build_dir}/pgm_console.log",
})
manifest["retained_files"] = {name: sha(root / name) for name in sorted(retain)}
manifest_path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
print("Published verified source and programming file manifest")
