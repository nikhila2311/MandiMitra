"""Proves the debug-only "pretend I am at this mandi" switch is not in a release build.

Run after:  flutter build apk --release --dart-define-from-file=env.json
            py -3.13 tool/check_release_no_debug.py
Exit 0 = every libapp.so has the control strings and none of the debug ones.
"""
import sys
import zipfile

APK = 'build/app/outputs/flutter-apk/app-release.apk'
CONTROL = ['Report how it is now', 'mandi-activity-', 'report-now']  # must be present
DEBUG_ONLY = ['pretend I am at this mandi', 'debug-pretend-at-mandi', 'Uses the mandi location instead of GPS']


def has(blob: bytes, s: str) -> bool:
    return s.encode('utf-8') in blob or s.encode('utf-16-le') in blob


def main() -> int:
    ok = True
    with zipfile.ZipFile(sys.argv[1] if len(sys.argv) > 1 else APK) as z:
        libs = [n for n in z.namelist() if n.endswith('libapp.so')]
        if not libs:
            print('no libapp.so in the APK (not a release build?)')
            return 1
        for name in libs:
            blob = z.read(name)
            missing = [s for s in CONTROL if not has(blob, s)]
            leaked = [s for s in DEBUG_ONLY if has(blob, s)]
            print(f'{name}: control missing={missing} debug leaked={leaked}')
            ok = ok and not missing and not leaked
    print('OK: debug location override is not in the release build' if ok else 'FAIL')
    return 0 if ok else 1


if __name__ == '__main__':
    sys.exit(main())
