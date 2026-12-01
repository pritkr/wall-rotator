import socket
import os
import subprocess
import time

def update_wall(ws):
    try: ws = int(ws)
    except: ws = 1
    
    wall = os.path.expanduser(f"~/.config/hypr/wall{ws}.jpg")
    default_wall = os.path.expanduser("~/.config/hypr/wallpaper.jpg")
    if not os.path.exists(wall):
        wall = default_wall
    
    # Use swaybg
    subprocess.run(["killall", "swaybg"], stderr=subprocess.DEVNULL)
    subprocess.Popen(["swaybg", "-i", wall, "-m", "fill"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

# Use the exact discovered path
sig = os.environ.get("HYPRLAND_INSTANCE_SIGNATURE")
sock_path = f"/run/user/1000/hypr/{sig}/.socket2.sock"

connected = False
for _ in range(5):
    try:
        client = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        client.connect(sock_path)
        connected = True
        break
    except:
        time.sleep(1)

if not connected:
    update_wall(1)
else:
    try:
        res = subprocess.check_output(["hyprctl", "activeworkspace", "-j"]).decode("utf-8")
        import json
        ws = json.loads(res)["id"]
        update_wall(ws)
    except:
        update_wall(1)

    while True:
        data = client.recv(1024).decode("utf-8")
        if not data:
            break
        for line in data.split("\n"):
            if "workspace>>" in line:
                ws = line.split(">>")[1]
                update_wall(ws)
