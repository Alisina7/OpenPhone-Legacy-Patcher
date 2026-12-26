#!/usr/bin/env python3
import os, plistlib, select, socket, struct, sys

def send_msg(s, payload, tag=1):
    body = plistlib.dumps(payload)
    hdr = struct.pack('<IIII', 16 + len(body), 1, 8, tag)
    s.sendall(hdr + body)

def recv_msg(s):
    hdr = b''
    while len(hdr) < 16:
        chunk = s.recv(16 - len(hdr))
        if not chunk:
            raise EOFError("usbmuxd closed")
        hdr += chunk
    length, version, mtype, tag = struct.unpack('<IIII', hdr)
    body = b''
    while len(body) < length - 16:
        chunk = s.recv(length - 16 - len(body))
        if not chunk:
            raise EOFError("usbmuxd body truncated")
        body += chunk
    return plistlib.loads(body)

port = int(sys.argv[1]) if len(sys.argv) > 1 else 2222
s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
s.connect('/var/run/usbmuxd')
send_msg(s, {'MessageType': 'ListDevices', 'ClientVersionString': 'usbmux-proxy', 'ProgName': 'usbmux-proxy'}, 1)
resp = recv_msg(s)
devs = [d for d in resp.get('DeviceList', []) if d.get('Properties', {}).get('ConnectionType') == 'USB']
if not devs:
    sys.stderr.write(f"No USB devices: {resp}\n")
    sys.exit(1)
dev_id = devs[0]['DeviceID']
s.close()

s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
s.connect('/var/run/usbmuxd')
send_msg(s, {
    'MessageType': 'Connect',
    'DeviceID': dev_id,
    'PortNumber': socket.htons(port),
    'ClientVersionString': 'usbmux-proxy',
    'ProgName': 'usbmux-proxy',
}, 2)
resp = recv_msg(s)
if resp.get('Number', -1) != 0:
    sys.stderr.write(f"Connect failed: {resp}\n")
    sys.exit(1)

stdin_fd = sys.stdin.fileno()
stdout_fd = sys.stdout.fileno()
sock_fd = s.fileno()
while True:
    r, _, _ = select.select([stdin_fd, sock_fd], [], [])
    if stdin_fd in r:
        data = os.read(stdin_fd, 65536)
        if not data:
            try: s.shutdown(socket.SHUT_WR)
            except OSError: pass
            break
        s.sendall(data)
    if sock_fd in r:
        data = s.recv(65536)
        if not data:
            break
        os.write(stdout_fd, data)
