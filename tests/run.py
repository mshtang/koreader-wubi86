"""Build and exercise the packaged keyboard in an isolated Linux KOReader profile."""
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
from zipfile import ZipFile

root = Path(__file__).resolve().parents[1]
out = root / "local-output"
out.mkdir(exist_ok=True)
subprocess.run([sys.executable, "build.py"], cwd=root, check=True)
with tempfile.TemporaryDirectory(prefix="wubi-koreader.") as tmp:
    profile = Path(tmp)
    (profile / "books").mkdir()
    (profile / "patches").mkdir()
    with ZipFile(root / "Wubi86-KOReader.zip") as package:
        package.extractall(profile / "plugins")
    shutil.copyfile(root / "tests/keyboard.lua", profile / "patches/2-wubi.lua")
    (profile / "settings.reader.lua").write_text(
        'return {language="zh_CN",color_rendering=false,virtual_keyboard_enabled=true,'
        'keyboard_layout="en",show_bottom_menu=false,flash_keyboard=true}'
    )
    env = dict(os.environ, KO_HOME=tmp, OUT=str(out),
               EMULATE_READER_W="1264", EMULATE_READER_H="1680")
    env.pop("WUBI_RESTART", None)
    for marker, log in [("PASS", "test.log"), ("RESTART PASS", "restart.log")]:
        path = out / log
        with path.open("wb") as stream:
            result = subprocess.run(["koreader", str(profile / "books")], env=env,
                                    stdout=stream, stderr=subprocess.STDOUT, timeout=90)
        if result.returncode or marker not in path.read_text(errors="replace").splitlines():
            raise SystemExit(f"Test failed. See {path}")
        print(marker, flush=True)
        env["WUBI_RESTART"] = "1"
