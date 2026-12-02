#!/bin/bash

# ==========================================
# Linux User Activity Monitoring
# Login / Logout / Command Execution
# Slack Integration
# ==========================================

CONFIG="/etc/linux-monitor/slack.env"

source "$CONFIG"

HOSTNAME=$(hostname -f 2>/dev/null || hostname)

# Send message to Slack
send_slack() {

    local MESSAGE="$1"

    local PAYLOAD

    PAYLOAD=$(jq -n \
        --arg text "$MESSAGE" \
        '{text: $text,username: "Linux Monitor"}')

    curl -sS -X POST \
        -H "Content-Type: application/json" \
        --data "$PAYLOAD" \
        "$SLACK_WEBHOOK_URL" \
        >/dev/null
}

# Monitor authentication logs
monitor_auth() {

    tail -Fn0 /var/log/auth.log | while read -r LOG
    do

        EVENT=""
        USER=""
        IP="Unknown"

        if [[ "$LOG" =~ Accepted\ (password|publickey) ]]; then

            EVENT="SSH LOGIN SUCCESS"

            USER=$(echo "$LOG" | grep -oP 'for \K\S+')

            IP=$(echo "$LOG" | grep -oP 'from \K[0-9a-fA-F:.]+' | head -1)

        elif [[ "$LOG" =~ Failed\ password ]]; then

            EVENT="SSH LOGIN FAILED"

            USER=$(echo "$LOG" | grep -oP 'for (invalid user )?\K\S+' | head -1)

            IP=$(echo "$LOG" | grep -oP 'from \K[0-9a-fA-F:.]+' | head -1)

        elif [[ "$LOG" =~ sshd.*session\ closed\ for\ user ]]; then

            EVENT="USER LOGOUT"

            USER=$(echo "$LOG" | grep -oP 'user \K\S+')

        else

            continue

        fi

        send_slack ":ghost: [$EVENT] Server: $HOSTNAME | User: $USER | Source IP: $IP | Time: $(date '+%Y                                                                                                      -%m-%d %H:%M:%S') | Message Log: $LOG"
    done
}

monitor_auth &

python3 /opt/linux-monitor/monitor_commands.py &

python3 /opt/linux-monitor/monitor_cd.py &

wait