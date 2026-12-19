"""Build personal release from a clean checkout on Windows. See README."""
from pathlib import Path
import hashlib, os, shutil, subprocess
root=Path(__file__).resolve().parent
os.chdir(root)
def run(*cmd):
    subprocess.run(cmd,check=True)
for name in ('JG_STORE','JG_PASS','ANDROID_HOME','JAVA_HOME'):
    if not os.getenv(name):
        raise SystemExit(f'Missing {name}')
flutter=shutil.which('flutter.bat')
gradle=shutil.which('gradle.bat')
if not flutter or not gradle:
    raise SystemExit('Flutter 3.27.3 and Gradle 8.13 required')
run(flutter,'pub','get')
run(flutter,'test','--no-pub')
run(flutter,'assemble','--output=build/offline','-dTargetPlatform=android-arm64','-dBuildMode=release','-dTargetFile=lib/main.dart','-dAndroidArchs=android-arm64','-dTreeShakeIcons=false','android_aot_bundle_release_android-arm64')
main=root/'android/app/src/main'
jni=main/'jniLibs/arm64-v8a'
jni.mkdir(parents=True,exist_ok=True)
sqlite=jni/'libsqlite3.so'
run('curl.exe','-fsSL','https://github.com/simolus3/sqlite3.dart/releases/download/sqlite3-3.0.0/libsqlite3.arm64.android.so','-o',sqlite)
if hashlib.sha256(sqlite.read_bytes()).hexdigest()!='475a5f3e6243e37fab25adac07e0a11405c8fb8873ca98be86179dbdca3ad4de':
    raise SystemExit('SQLite checksum mismatch')
shutil.copyfile(root/'build/offline/arm64-v8a/app.so',jni/'libapp.so')
shutil.copytree(root/'build/offline/flutter_assets',main/'assets/flutter_assets',dirs_exist_ok=True)
run(gradle,'-p','android','--no-daemon','assembleRelease')
