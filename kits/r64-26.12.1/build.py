"""Rebuild the tested personal offline kit from locally supplied AMD packages."""

import argparse
import json
from pathlib import Path
import shutil
import subprocess
import tempfile
import zipfile

from inf_recipe import PAYLOAD, V2_INF, build_inf, digest, read_inf, verify


HERE = Path(__file__).resolve().parent
R64_SHA256 = '81F032540F02BA066873081FFACD8F925D77F70B7E958F27A7BF7E14EA6B8452'
AMD_SHA256 = '876578EE3941104C10415A7691873FF8A597600ADAE3D020D765AE7B68001B29'
R64_ROOT = 'unified_r6.4_21.30.45.22_whql_250611a-418524C'
R64_DISPLAY = f'{R64_ROOT}/Packages/Drivers/Display/WT6A_INF'
DISPLAY2 = 'Packages/Drivers/Display2/WT6A_INF'
RUNTIME = 'Packages/Apps/VC22RTx64/vcredist_x64/VC_redist.x64.exe'
SETTINGS = 'CN/cnext/cnext64/ccc-next64.msi'


def check_hash(path, expected):
    actual = digest(path)
    if actual != expected:
        raise ValueError(f'SHA-256 mismatch for {path}\nExpected {expected}\nActual   {actual}')


def extract_member(archive, member, output):
    output.parent.mkdir(parents=True, exist_ok=True)
    with archive.open(member) as source, output.open('wb') as destination:
        shutil.copyfileobj(source, destination)


def run_7zip(exe, archive, output, *patterns):
    subprocess.run([str(exe), 'x', str(archive), f'-o{output}', '-y', '-bsp0', '-bso0', *patterns],
                   cwd=exe.parent, check=True)


def assemble(r64_zip, amd_exe, build_dir, staging, rollback, presentmon, license_file):
    local_seven_zip = staging / '7zip/7z.exe'
    r64_inf = staging / 'r64/u0418524.inf'
    r64_kernel = staging / 'r64/amdkmdag.sys'
    with zipfile.ZipFile(r64_zip) as source:
        extract_member(source, f'{R64_ROOT}/Bin64/7z.exe', local_seven_zip)
        extract_member(source, f'{R64_ROOT}/Bin64/7z.dll', local_seven_zip.with_suffix('.dll'))
        extract_member(source, f'{R64_DISPLAY}/u0418524.inf', r64_inf)
        extract_member(source, f'{R64_DISPLAY}/B416406/amdkmdag.sys', r64_kernel)

    amd_dir = staging / 'amd'
    run_7zip(local_seven_zip, amd_exe, amd_dir, f'{DISPLAY2}/*', RUNTIME)
    display_source = amd_dir / DISPLAY2
    driver = build_dir / 'Driver'
    driver.mkdir()
    for child in display_source.iterdir():
        if child.is_dir():
            shutil.move(str(child), driver / child.name)

    source_text = read_inf(display_source / 'u0206915.inf')
    hybrid = build_inf(source_text, read_inf(r64_inf))
    (driver / V2_INF).write_text(hybrid, encoding='cp1252', newline='\r\n')
    payload_dir = driver / PAYLOAD
    (payload_dir / 'amdgcf.dat').unlink(missing_ok=True)
    shutil.copy2(r64_kernel, payload_dir / 'amdkmdag.sys')
    report = verify(driver, hybrid)

    app_extract = staging / 'app'
    run_7zip(local_seven_zip, payload_dir / 'ccc2_install.exe', app_extract, SETTINGS)
    for source, relative in (
        (app_extract / SETTINGS, 'AMD-Software/payload/AMD-Settings-26.12.1.msi'),
        (amd_dir / RUNTIME, 'Runtime/VC_redist.x64.exe'),
        (r64_zip, 'Recovery/AMD-Official-R6.4-Full.zip'),
        (rollback, 'Recovery/26.11.2-Offline-Menu.7z'),
        (local_seven_zip, 'Tools/7z.exe'),
        (local_seven_zip.with_suffix('.dll'), 'Tools/7z.dll'),
        (presentmon, 'Tools/PresentMon-2.6.1-x64.exe'),
        (license_file, 'Tools/PresentMon-LICENSE.txt'),
    ):
        destination = build_dir / relative
        destination.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(source, destination)
    report.update(INFSHA256=digest(driver / V2_INF), MPO='driver default', AMDSourceSHA256=AMD_SHA256)
    (build_dir / 'Reports').mkdir()
    (build_dir / 'Reports/Build-Validation.json').write_text(json.dumps(report, indent=2) + '\n', encoding='utf-8')


def write_manifest(build_dir):
    reference = json.loads((HERE / 'tested-payload-sha256.json').read_text(encoding='utf-8'))
    expected = {record['Path']: record for record in reference}
    records = []
    for path in sorted(build_dir.rglob('*')):
        if not path.is_file():
            continue
        rel = path.relative_to(build_dir).as_posix()
        record = {'Path': rel, 'Bytes': path.stat().st_size, 'SHA256': digest(path)}
        if rel in expected or rel.startswith(('Driver/', 'AMD-Software/', 'Runtime/', 'Recovery/')):
            if expected.pop(rel, None) != record:
                raise ValueError(f'Not byte-identical to the tested release: {rel}')
        records.append(record)
    if expected:
        raise ValueError(f'Tested payload is incomplete: {", ".join(sorted(expected))}')
    (build_dir / 'SHA256SUMS.json').write_text(json.dumps(records, indent=2), encoding='utf-8-sig')
    return len(reference)


def write_zip(output):
    archive = output.with_name(f'{output.name}.zip')
    with zipfile.ZipFile(archive, 'x', zipfile.ZIP_DEFLATED, compresslevel=1, allowZip64=True) as result:
        for path in sorted(output.rglob('*')):
            if path.is_file():
                result.write(path, path.relative_to(output).as_posix())
    checksum = archive.with_name(f'{archive.name}.sha256.txt')
    with checksum.open('x', encoding='ascii') as file:
        file.write(f'{digest(archive)}  {archive.name}\n')
    print(f'Personal offline ZIP: {archive}', flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--r64-zip', type=Path, required=True, help='Original AMD Boot Camp R6.4 ZIP')
    parser.add_argument('--amd-26121', type=Path, required=True, help='Original full AMD Windows 26.12.1 EXE')
    parser.add_argument('--rollback', type=Path, required=True, help='26.11.2 Toolkit 1 Offline Menu 7z')
    parser.add_argument('--presentmon', type=Path, required=True, help='PresentMon 2.6.1 x64 EXE')
    parser.add_argument('--license-file', type=Path, required=True, help='Matching PresentMon license')
    parser.add_argument('--output', type=Path, required=True, help='New directory for the private offline kit')
    parser.add_argument('--accept-amd-eula', action='store_true', help='Confirm you have read and accept the applicable AMD terms')
    parser.add_argument('--zip', action='store_true', help='Also create a private ZIP and its SHA-256 file')
    args = parser.parse_args()
    if not args.accept_amd_eula:
        parser.error('Review the applicable AMD terms before passing --accept-amd-eula.')
    r64_zip = args.r64_zip.resolve(strict=True)
    amd_exe = args.amd_26121.resolve(strict=True)
    output = args.output.resolve()
    archive = output.with_name(f'{output.name}.zip')
    if output.exists() or (args.zip and (archive.exists() or archive.with_name(f'{archive.name}.sha256.txt').exists())):
        parser.error('Choose a new output directory and ZIP name.')
    check_hash(r64_zip, R64_SHA256)
    check_hash(amd_exe, AMD_SHA256)
    pins = {r['Path']: r['SHA256'] for r in json.loads((HERE / 'tested-payload-sha256.json').read_bytes())}
    check_hash(args.rollback, pins['Recovery/26.11.2-Offline-Menu.7z'])
    check_hash(args.presentmon, pins['Tools/PresentMon-2.6.1-x64.exe'])
    check_hash(args.license_file, pins['Tools/PresentMon-LICENSE.txt'])
    print('Official source archives match. Extracting AMD files without running their installers.', flush=True)
    output.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix='amd5600m-build-', dir=output.parent) as temporary:
        staging = Path(temporary)
        candidate = staging / 'kit'
        shutil.copytree(HERE / 'template', candidate)
        for command in candidate.glob('*.cmd'):
            command.write_text(command.read_text(encoding='ascii'), encoding='ascii', newline='\r\n')
        assemble(r64_zip, amd_exe, candidate, staging, args.rollback, args.presentmon, args.license_file)
        count = write_manifest(candidate)
        candidate.rename(output)
    print(f'Personal offline kit: {output} ({count} pinned payload files verified)', flush=True)
    if args.zip:
        write_zip(output)


if __name__ == '__main__':
    main()
