"""Drive real peers from two different project trees through a reconnect in both directions."""
import argparse, os, socket, subprocess, tempfile
from pathlib import Path

def run(host, guest, out, native):
    out.mkdir(parents=True)
    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as sock:
        sock.bind(("127.0.0.1", 0))
        port = str(sock.getsockname()[1])
    with tempfile.TemporaryDirectory() as sync:
        peers = []
        try:
            for role, project, driver in [("host", host, "KARLL"), ("guest", guest, "KEVIN")]:
                graphics = role == "guest" and native
                argv = [native if graphics else "godot"]
                argv += ["--resolution", "540x810"] if graphics else ["--headless"]
                argv += ["--path", str(project), "--audio-driver", "Dummy", "--script",
                         "res://tests/net_snow_peer.gd", "--", role, driver, port, sync, "snow"]
                env = dict(os.environ, XDG_DATA_HOME=str(out.resolve()/driver),
                           SNOW_MIXED_VERSION="0" if native else "1",SNOW_LAN_CAPTURE=str(out.resolve()) if native else "")
                with (out/(role+".log")).open("w") as log:
                    peers.append(subprocess.Popen(argv, env=env, stdout=log, stderr=subprocess.STDOUT))
            for proc in peers:
                if proc.wait(timeout=100):
                    raise RuntimeError(out)
        finally:
            for proc in peers:
                if proc.poll() is None:
                    proc.kill()
                proc.wait()
    for path in [out/"host.log",out/"guest.log"]:
        if "PASS:" not in path.read_text() or "FAIL:" in path.read_text():
            raise RuntimeError(path)

if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("old", type=Path)
    parser.add_argument("new", type=Path)
    parser.add_argument("out",type=Path)
    parser.add_argument("--native-guest",help="Capture the new guest with a native Godot binary.")
    args=parser.parse_args()
    if args.native_guest:
        run(args.new,args.new,args.out/"native",args.native_guest)
    else:
        run(args.old,args.new,args.out/"old-host",None)
        run(args.new,args.old,args.out/"new-host",None)
