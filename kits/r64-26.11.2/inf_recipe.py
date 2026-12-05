"""Build the tested 5600M Display INF from the two pinned AMD inputs."""

import hashlib
import re

V2_INF = 'amdr64full.inf'
PAYLOAD = 'B026794'
HARDWARE = r'PCI\VEN_1002&DEV_7360&SUBSYS_021E106B&REV_41'
KERNEL_HASH = 'AC79119D7A64FC2619391ED972FEBF6C740D0199FD6EBB2FABB4728775A2FC05'
MODEL_HEADER = 'ATI.Mfg.NTamd64.10.0.1..19044'
BOOT_KEYS = {
    'DalDPSkipPowerOff', 'DalFeatureBacklightControl', 'DalPSRFeatureEnable',
    'KMD_BootCampPlatform', 'KMD_EnableDisplayableSupport', 'PP_Apple_Bootcamp_Enable',
    'PP_EnableLoadFalconSmcFirmware', 'PP_Falcon_QuickTransition_Enable',
    'PP_VariBrightFeatureEnable',
}


def digest(path):
    with path.open('rb') as file:
        return hashlib.file_digest(file, 'sha256').hexdigest().upper()


def read_inf(path):
    return path.read_text(encoding='cp1252')


def section(doc, label):
    return re.search(rf'(?im)^\[{re.escape(label)}\][ \t]*\n(?P<body>[\s\S]*?)(?=^\[|\Z)', doc)


def edit_section(doc, label, update):
    found = section(doc, label)
    if not found:
        raise ValueError(f'Missing [{label}]')
    start, end = found.span('body')
    return doc[:start] + update(found['body']) + doc[end:]


def replace_once(doc, old, new):
    if doc.count(old) != 1:
        raise ValueError(f'Unexpected occurrence count for {old!r}')
    return doc.replace(old, new, 1)


def boot_settings(r64):
    values = {}
    for group in ('ati2mtag_SoftwareDeviceSettings', 'ati2mtag_NAVI_SoftwareDeviceSettings',
                  'ati2mtag_Navi10_SoftwareDeviceSettings'):
        for line in section(r64, group)['body'].splitlines():
            fields = line.split(',', 3)
            if len(fields) == 4 and fields[0] == 'HKR' and not fields[1] and fields[2] in BOOT_KEYS:
                values[fields[2]] = line
    if set(values) != BOOT_KEYS:
        raise ValueError(f'R6.4 is missing boot settings: {BOOT_KEYS - set(values)}')
    # These brightness and compositor settings are also present in this machine's
    # reboot-tested 26.9.1 hybrid with the Apple Navi10 hardware profile.
    values['KMD_EnableBrightnessInterface2'] = 'HKR,,KMD_EnableBrightnessInterface2,%REG_DWORD%,0'
    values['KMD_MPOSupport'] = 'HKR,,KMD_MPOSupport,%REG_DWORD%,0'
    return list(values.values())


def build_inf(original, r64):
    hybrid = replace_once(original, 'DriverVer=11/17/2026, 32.0.21045.29003',
                          'DriverVer=06/11/2025, 30.0.13045.22003')
    hybrid = replace_once(hybrid, 'CatalogFile=u0206089.cat',
                          '; Experimental mixed package. No signed catalog applies to this INF.')
    hybrid = re.sub(r'(?im)^\s*ExcludeFromSelect\s*=\s*\*[ \t]*$',
                    '\n; Exact model is visible for Have Disk.', hybrid, count=1)
    for label in re.findall(r'(?m)^\[(ATI\.Mfg\.[^\]\n]+)\]', hybrid):
        value = f'"AMD Radeon Pro 5600M" = ati2mtag_Navi10, {HARDWARE}\n\n' if label == MODEL_HEADER else '\n'
        hybrid = edit_section(hybrid, label, lambda _body, replacement=value: replacement)
    hybrid = re.sub(r'(?im)^([ \t]*CopyINF[ \t]*=[ \t]*amduw23e\.inf[ \t]*)$',
                    r'; \1 omitted: absent from the source package and this Windows installation.', hybrid)
    for line in ('amdgcf.dat', 'amdgcf.dat=1'):
        hybrid = replace_once(hybrid, f'\n{line}\n', f'\n; {line} omitted for the R6.4 kernel.\n')
    # Preserve the real kernel version, R6.4 service settings and boot parameters.
    hybrid = hybrid.replace('amduw23g-206089-9b4af6e9', 'amdwddmg')
    settings = section(r64, 'ati2mtag_ServiceSettings')['body']
    hybrid = edit_section(hybrid, 'ati2mtag_ServiceSettings', lambda _: settings)
    hybrid = edit_section(hybrid, 'ati2mtag_Navi10', lambda body: replace_once(
        body, 'AddReg = ati2mtag_DSUMD_GFX10_1\n', 'AddReg = ati2mtag_DSUMD_GFX10_1\nAddReg = R64_Apple_5600M\n'))
    extra = '[R64_Apple_5600M]\n' + '\n'.join(boot_settings(r64)) + '\n\n'
    hybrid = replace_once(hybrid, '[ati2mtag_RemoveDeviceSettings]\n', extra + '[ati2mtag_RemoveDeviceSettings]\n')
    return hybrid


def data_rows(body):
    return [row.split(';', 1)[0].strip() for row in body.splitlines()
            if row.split(';', 1)[0].strip()]


def verify(driver, hybrid):
    payload = driver / PAYLOAD
    source_names = {row.split('=')[0].strip().lower() for row in data_rows(section(hybrid, 'SourceDisksFiles')['body'])}
    payload_names = {path.name.lower() for path in payload.iterdir() if path.is_file()}
    if missing := source_names - payload_names:
        raise ValueError(f'Missing declared payload: {missing}')
    copied = set()
    target = data_rows(section(hybrid, 'ati2mtag_Navi10')['body'])
    for row in target:
        if '=' not in row:
            continue
        directive, argument = [part.strip() for part in row.split('=', 1)]
        if directive.lower() == 'copyinf' and not (driver / argument.replace('\\', '/')).is_file():
            raise ValueError(f'Missing child INF {argument}')
        if directive.lower() == 'copyfiles':
            for item in data_rows(section(hybrid, argument)['body']):
                fields = [part.strip() for part in item.split(',')]
                copied.add((fields[1] if len(fields) > 1 and fields[1] else fields[0]).lower())
        if directive.lower() in {'addreg', 'delreg'} and not section(hybrid, argument):
            raise ValueError(f'Missing registry section {argument}')
    if missing := copied - source_names:
        raise ValueError(f'CopyFiles rows not declared in SourceDisksFiles: {missing}')
    required = {'amdkmdag.sys', 'amdxc64.dll', 'amdxx64.dll', 'amdvlk64.dll', 'atiadlxx.dll',
                'amdadlx64.dll', 'amdadlxserv.exe', 'amdadlxservps32.dll'}
    if missing := required - copied:
        raise ValueError(f'Required kernel, graphics or App support files are not installed: {missing}')
    assert (payload / 'ccc2_install.exe').is_file()  # Optional AMD App bundle, not copied by the driver INF.
    assert hybrid.count(HARDWARE) == 1
    assert 'DriverVer=06/11/2025, 30.0.13045.22003' in hybrid
    assert '\nCatalogFile=' not in hybrid
    assert 'RadeonSoftwareVersion,,"26.11.2"' in hybrid and 'CoADLXRootClass' in hybrid
    assert 'ServiceBinary = %13%\\B026794\\amdkmdag.sys' in hybrid
    assert digest(payload / 'amdkmdag.sys') == KERNEL_HASH
    assert 'AddService = amdwddmg, 0x00000002' in section(hybrid, 'ati2mtag_Navi10.Services')['body']
    return {'INFSourceFiles': len(source_names), 'Navi10CopySourceFiles':len(copied), 'HardwareID':HARDWARE,
            'KernelVersion':'30.0.13045.22003','KernelSHA256':KERNEL_HASH,
            'UserModeBundle':'AMD Display2 26.11.2 / B026794, payload byte-for-byte except the R6.4 SYS',
            'RuntimeTested':False,'Installed':False}
