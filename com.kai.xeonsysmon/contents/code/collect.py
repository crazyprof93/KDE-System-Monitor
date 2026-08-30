#!/usr/bin/env python3
import os
import json
import time
import subprocess

STATE_FILE = '/tmp/xeonsysmon_state_' + os.environ.get('USER', 'unknown')


def get_cpu_topology():
    """Liefert pro logischem Prozessor physical_id und core_id."""
    info = []
    try:
        # Methode 1: /proc/cpuinfo (benoetigt keine Root-Rechte)
        with open('/proc/cpuinfo') as f:
            cpu = {}
            for line in f:
                if not line.strip():
                    if cpu:
                        info.append(cpu)
                        cpu = {}
                    continue
                if ':' in line:
                    key, val = line.split(':', 1)
                    key = key.strip()
                    val = val.strip()
                    if key == 'processor':
                        cpu = {'processor': int(val)}
                    elif key in ('physical id', 'core id', 'cpu cores') and cpu:
                        cpu[key] = int(val)
            if cpu:
                info.append(cpu)
    except Exception:
        info = []

    if not info:
        # Fallback: /sys
        for cpu_dir in sorted(os.listdir('/sys/devices/system/cpu/')):
            if not cpu_dir.startswith('cpu') or not cpu_dir[3:].isdigit():
                continue
            n = int(cpu_dir[3:])
            try:
                with open(f'/sys/devices/system/cpu/cpu{n}/topology/physical_package_id') as f:
                    pkg = int(f.read())
                with open(f'/sys/devices/system/cpu/cpu{n}/topology/core_id') as f:
                    core = int(f.read())
                info.append({'processor': n, 'physical id': pkg, 'core id': core})
            except Exception:
                continue
    return info


def get_physical_core_map(topology):
    core_map = {}
    for cpu in topology:
        pkg = cpu.get('physical id', 0)
        core = cpu.get('core id', cpu.get('processor', 0))
        key = (pkg, core)
        core_map.setdefault(key, []).append(cpu['processor'])
    return core_map


def read_stat():
    stats = {}
    with open('/proc/stat') as f:
        for line in f:
            if not line.startswith('cpu') or not line[3].isdigit():
                continue
            parts = line.split()
            n = int(parts[0][3:])
            values = list(map(int, parts[1:]))
            idle = values[3] + values[4]   # idle + iowait als Leerlaufzeit
            total = sum(values)
            stats[n] = (total, idle)
    return stats


def compute_cores(core_map, stats, prev, stale):
    result = []
    for key in sorted(core_map.keys()):
        logics = core_map[key]
        cur_total = 0
        cur_idle = 0
        for l in logics:
            if l in stats:
                t, i = stats[l]
                cur_total += t
                cur_idle += i

        prev_total = 0
        prev_idle = 0
        if prev and 'cores' in prev and str(key) in prev['cores']:
            prev_total = prev['cores'][str(key)]['total']
            prev_idle = prev['cores'][str(key)]['idle']

        delta_total = cur_total - prev_total
        delta_idle = cur_idle - prev_idle
        usage = 0.0
        if not stale and delta_total > 0:
            usage = max(0.0, min(100.0, (delta_total - delta_idle) / delta_total * 100.0))

        result.append({
            'key': key,
            'percent': usage,
            'total': cur_total,
            'idle': cur_idle
        })
    return result


def read_mem():
    mem = {}
    with open('/proc/meminfo') as f:
        for line in f:
            if ':' in line:
                key, val = line.split(':', 1)
                mem[key.strip()] = int(val.strip().split()[0]) * 1024  # bytes
    total = mem.get('MemTotal', 0)
    free = mem.get('MemAvailable', mem.get('MemFree', 0))
    used = total - free
    return {
        'total_gb': round(total / (1024 ** 3), 1),
        'used_gb': round(used / (1024 ** 3), 1),
        'total_mb': int(total / (1024 ** 2)),
        'used_mb': int(used / (1024 ** 2)),
        'percent': round(used / total * 100, 1) if total else 0.0
    }


def read_cpu_temps():
    temps = []
    base = '/sys/class/thermal'
    try:
        for zone in sorted(os.listdir(base)):
            if not zone.startswith('thermal_zone'):
                continue
            zone_dir = os.path.join(base, zone)
            ttype_path = os.path.join(zone_dir, 'type')
            temp_path = os.path.join(zone_dir, 'temp')
            try:
                with open(ttype_path) as f:
                    ttype = f.read().strip()
                with open(temp_path) as f:
                    temp = int(f.read().strip())
                if 'x86_pkg_temp' in ttype or 'coretemp' in ttype or 'cpu' in ttype.lower():
                    temps.append(round(temp / 1000.0, 1))
            except Exception:
                continue
    except Exception:
        pass
    return temps


def read_vram():
    try:
        out = subprocess.check_output(
            ['nvidia-smi',
             '--query-gpu=memory.used,memory.total,memory.free',
             '--format=csv,noheader,nounits'],
            universal_newlines=True,
            stderr=subprocess.DEVNULL
        ).strip()
        used, total, _ = map(float, out.split(','))
        return {
            'used_mb': int(used),
            'total_mb': int(total),
            'percent': round(used / total * 100, 1) if total else 0.0
        }
    except Exception:
        return {'used_mb': 0, 'total_mb': 0, 'percent': 0.0}


def main():
    topology = get_cpu_topology()
    core_map = get_physical_core_map(topology)

    prev = None
    if os.path.exists(STATE_FILE):
        try:
            with open(STATE_FILE) as f:
                prev = json.load(f)
        except Exception:
            pass

    stats = read_stat()
    stale = (prev is None) or (time.time() - prev.get('timestamp', 0) > 10)
    cores = compute_cores(core_map, stats, prev, stale)

    state = {
        'cores': {str(c['key']): {'total': c['total'], 'idle': c['idle']} for c in cores},
        'timestamp': time.time()
    }
    try:
        with open(STATE_FILE, 'w') as f:
            json.dump(state, f)
    except Exception:
        pass

    out = {
        'cores': [round(c['percent'], 1) for c in cores],
        'core_order': [list(c['key']) for c in cores],
        'ram': read_mem(),
        'vram': read_vram(),
        'cpu_temps': read_cpu_temps()
    }
    print(json.dumps(out))


if __name__ == '__main__':
    main()
