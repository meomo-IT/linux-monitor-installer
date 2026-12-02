import os
import time
import json
import socket
import urllib.request

LOG_FILE = "/var/log/linux-monitor/cd_commands.log"
SLACK_CONFIG = "/etc/linux-monitor/slack.env"

HOSTNAME = socket.gethostname()


def load_webhook():
    with open(SLACK_CONFIG) as f:
        for line in f:
            if line.startswith("SLACK_WEBHOOK_URL="):
                return line.split("=", 1)[1].strip().strip('"').strip("'")

    raise RuntimeError("Slack Webhook not found")


SLACK_WEBHOOK = load_webhook()


def send_slack(message):

    payload = json.dumps({"text": message}).encode("utf-8")

    request = urllib.request.Request(
        SLACK_WEBHOOK,
        data=payload,
        headers={"Content-Type": "application/json"},
        method="POST"
    )

    try:
        with urllib.request.urlopen(request, timeout=10) as response:
            response.read()

    except Exception as e:
        print(f"Slack error: {e}", flush=True)


def process_line(line):

    parts = line.rstrip("\n").split("\x1f", 7)

    if len(parts) != 8:
        return

    timestamp, username, uid, auid, tty, oldpwd, newpwd, command = parts

    message = (
        f":file_folder: *LINUX CD COMMAND DETECTED*\n"
        f"*Server:* {HOSTNAME}\n"
        f"*User:* {username}\n"
        f"*UID:* {uid}\n"
        f"*AUID:* {auid}\n"
        f"*TTY:* {tty}\n"
        f"*Command:* {command}\n"
        f"*Previous Directory:* {oldpwd}\n"
        f"*Current Directory:* {newpwd}\n"
        f"*Time:* {timestamp}"
    )

    send_slack(message)


def monitor():

    print("CD monitoring started", flush=True)

    with open(LOG_FILE, "r") as f:

        f.seek(0, os.SEEK_END)

        while True:

            line = f.readline()

            if line:
                process_line(line)
            else:
                time.sleep(0.1)


if __name__ == "__main__":
    monitor()
