"""Configure the existing Android app on a machine signed into Firebase CLI."""
import json
import re
import shutil
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PACKAGE = "in.cherupuzha.angelbilling"
NAME = "Mikhael Events"


def run(*args, capture=False):
    return subprocess.run(args, cwd=ROOT, text=True, check=True,
                          stdout=subprocess.PIPE if capture else None).stdout


def project_id(projects):
    matches = [p["projectId"] for p in projects if p.get("displayName") == NAME]
    if len(matches) != 1:
        raise SystemExit(f"Expected one accessible project named {NAME}. Found {len(matches)}.")
    return matches[0]


def main():
    for command in ("firebase", "flutterfire", "flutter"):
        if not shutil.which(command):
            raise SystemExit(f"Install {command} and add it to PATH.")
    if f'applicationId = "{PACKAGE}"' not in (ROOT/"android/app/build.gradle.kts").read_text():
        raise SystemExit("Android package changed. Check applicationId before continuing.")
    listing = json.loads(run("firebase", "projects:list", "--json", "--non-interactive", capture=True))
    project = project_id(listing["result"])
    print(f"Verified {NAME} ({project}) for {PACKAGE}", flush=True)
    run("flutter", "pub", "get")
    # Gradle already applies both Google plugins when the Android file exists.
    run("flutterfire", "configure", "--project="+project, "--platforms=android",
        "--android-package-name="+PACKAGE, "--out=lib/firebase_options.dart",
        "--no-apply-gradle-plugins", "--overwrite-firebase-options", "--yes")
    source = (ROOT/"lib/firebase_options.dart").read_text()
    match = re.search(r"""appId:\s*['"](1:[0-9]+:android:[a-zA-Z0-9]+)['"]""", source)
    if not match or project not in source:
        raise SystemExit("Check the generated Android Firebase options.")
    with tempfile.TemporaryDirectory() as temp:
        config = Path(temp)/"google-services.json"
        run("firebase", "apps:sdkconfig", "ANDROID", match[1], "--project", project,
            "--out", str(config), "--non-interactive")
        data = json.loads(config.read_text())
        clients = [client["client_info"] for client in data["client"]]
        if data["project_info"]["project_id"] != project or not any(
            c.get("mobilesdk_app_id") == match[1] and
            c.get("android_client_info", {}).get("package_name") == PACKAGE for c in clients
        ):
            raise SystemExit("The downloaded app does not match this project and package.")
        shutil.copyfile(config, ROOT/"android/app/google-services.json")
    run("flutter", "analyze")
    run("flutter", "build", "apk", "--debug")
    print("To deploy the reviewed rules and indexes on this project, run")
    print(f"firebase deploy --only firestore:rules,firestore:indexes --project {project}")


if __name__ == "__main__":
    try:
        main()
    except subprocess.CalledProcessError as exc:
        raise SystemExit(f"{exc.cmd[0]} {exc.cmd[1]} failed. Check CLI sign-in and project access.")
