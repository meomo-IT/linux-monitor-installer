#!/bin/bash

# =========================================================
# Linux Monitor Installer
# Version: 1.0
# Supported OS: Ubuntu / Debian
# =========================================================

set -Eeuo pipefail

# =========================================================
# 1. VARIABLES
# =========================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

APP_DIR="/opt/linux-monitor"
CONFIG_DIR="$APP_DIR/config.d"
CONFIG_FILE="$CONFIG_DIR/config"

# Slack Configuration
SLACK_CONFIG_DIR="/etc/linux-monitor"
SLACK_CONFIG_FILE="$SLACK_CONFIG_DIR/slack.env"

LOG_DIR="/var/log/linux-monitor"
INSTALL_LOG="/var/log/linux-monitor-install.log"

BACKUP_DIR="/var/backups/linux-monitor"

PROFILE_SCRIPT="/etc/profile.d/monitor-cd.sh"
BASHRC_FILE="/etc/bash.bashrc"
BASHRC_MARKER="# LINUX-MONITOR-CD-LOADER"

AUDIT_RULE_FILE="/etc/audit/rules.d/linux-monitor.rules"

SERVICE_FILE="/etc/systemd/system/linux-monitor.service"

# =========================================================
# 2. LOGGING
# =========================================================

mkdir -p "$(dirname "$INSTALL_LOG")"

exec > >(tee -a "$INSTALL_LOG") 2>&1

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*"
}

error() {
    log "[ERROR] $*"
    exit 1
}

# =========================================================
# 3. ERROR HANDLER
# =========================================================

trap 'error "Installation failed at line $LINENO. Check $INSTALL_LOG"' ERR

# =========================================================
# 4. ROOT CHECK
# =========================================================

if [[ "$EUID" -ne 0 ]]; then
    error "Please run this installer as root."
fi

log "Starting Linux Monitor installation..."

# =========================================================
# 5. OS CHECK
# =========================================================

if [[ ! -f /etc/os-release ]]; then
    error "Cannot identify operating system."
fi

source /etc/os-release

case "$ID" in
    ubuntu|debian)
        log "Operating system: $PRETTY_NAME"
        ;;
    *)
        error "Unsupported operating system: $ID"
        ;;
esac

# =========================================================
# 6. CHECK PACKAGE FILES
# =========================================================

REQUIRED_FILES=(
    "config.d/config"
    "config/slack.env"
    "scripts/linux-monitor.sh"
    "scripts/monitor_commands.py"
    "scripts/monitor_cd.py"
    "scripts/monitor-cd.sh"
    "audit/linux-monitor.rules"
    "systemd/linux-monitor.service"
)

log "Checking package files..."

for file in "${REQUIRED_FILES[@]}"; do

    if [[ ! -f "$SCRIPT_DIR/$file" ]]; then
        error "Missing package file: $file"
    fi

    log "[OK] $file"

done

# =========================================================
# 7. BACKUP EXISTING INSTALLATION
# =========================================================

mkdir -p "$BACKUP_DIR"

if [[ -d "$APP_DIR" ]]; then

    BACKUP_FILE="$BACKUP_DIR/linux-monitor-$(date '+%Y%m%d-%H%M%S').tar.gz"

    tar -czf "$BACKUP_FILE" -C /opt linux-monitor

    log "Existing installation backed up: $BACKUP_FILE"

fi

# =========================================================
# 8. INSTALL DEPENDENCIES
# =========================================================

log "Installing dependencies..."

export DEBIAN_FRONTEND=noninteractive

apt-get update

apt-get install -y \
    auditd \
    audispd-plugins \
    jq \
    curl \
    python3

# =========================================================
# 9. CREATE DIRECTORIES
# =========================================================

log "Creating directories..."

install -d -o root -g root -m 700 "$APP_DIR"
install -d -o root -g root -m 700 "$CONFIG_DIR"
install -d -o root -g root -m 700 "$SLACK_CONFIG_DIR"
install -d -o root -g root -m 700 "$LOG_DIR"


# =========================================================
# 10. INSTALL MONITORING SCRIPTS
# =========================================================

log "Installing monitoring scripts..."

install -o root -g root -m 700 \
    "$SCRIPT_DIR/scripts/linux-monitor.sh" \
    "$APP_DIR/linux-monitor.sh"

install -o root -g root -m 700 \
    "$SCRIPT_DIR/scripts/monitor_commands.py" \
    "$APP_DIR/monitor_commands.py"

install -o root -g root -m 700 \
    "$SCRIPT_DIR/scripts/monitor_cd.py" \
    "$APP_DIR/monitor_cd.py"

install -o root -g root -m 644 \
    "$SCRIPT_DIR/scripts/monitor-cd.sh" \
    "$PROFILE_SCRIPT"

# =========================================================
# 11. INSTALL CONFIGURATION
# =========================================================

log "Installing application configuration..."

if [[ ! -f "$CONFIG_FILE" ]]; then

    install -o root -g root -m 600 \
        "$SCRIPT_DIR/config.d/config" \
        "$CONFIG_FILE"

    log "Application configuration installed."

else

    log "Existing application configuration preserved."

fi

chown root:root "$CONFIG_FILE"
chmod 600 "$CONFIG_FILE"


# =========================================================
# 11.1 INSTALL SLACK CONFIGURATION
# =========================================================

log "Installing Slack configuration..."

if [[ ! -f "$SLACK_CONFIG_FILE" ]]; then

    install -o root -g root -m 600 \
        "$SCRIPT_DIR/config/slack.env" \
        "$SLACK_CONFIG_FILE"

    log "Slack configuration installed."

else

    log "Existing Slack configuration preserved."

fi

chown root:root "$SLACK_CONFIG_FILE"
chmod 600 "$SLACK_CONFIG_FILE"

# =========================================================
# 12. CREATE LOG FILES
# =========================================================

log "Creating monitoring log files..."

touch \
    "$LOG_DIR/cd_commands.log" \
    "$LOG_DIR/linux-monitor.log"

chown root:root "$LOG_DIR"
chown root:root "$LOG_DIR/cd_commands.log"
chown root:root "$LOG_DIR/linux-monitor.log"

chmod 700 "$LOG_DIR"

chmod 600 "$LOG_DIR/cd_commands.log"
chmod 600 "$LOG_DIR/linux-monitor.log"

# =========================================================
# 13. CONFIGURE BASH INTERACTIVE LOADER
# =========================================================

log "Configuring Bash CD monitoring loader..."

if [[ -f "$BASHRC_FILE" ]]; then

    if ! grep -Fq "$BASHRC_MARKER" "$BASHRC_FILE"; then

        cp -a "$BASHRC_FILE" \
            "$BACKUP_DIR/bash.bashrc-$(date '+%Y%m%d-%H%M%S').bak"

        cat >> "$BASHRC_FILE" <<'EOF'

# LINUX-MONITOR-CD-LOADER
if [[ $- == *i* && -r /etc/profile.d/monitor-cd.sh ]]; then
    source /etc/profile.d/monitor-cd.sh
fi

EOF

        log "Bash loader configured."

    else

        log "Bash loader already exists. Skipping."

    fi

else

    log "WARNING: $BASHRC_FILE not found. Skipping loader."

fi

# =========================================================
# 14. INSTALL AUDIT RULES
# =========================================================

log "Installing Linux Monitor audit rules..."

AUDIT_RULE_SOURCE="$SCRIPT_DIR/audit/linux-monitor.rules"
AUDIT_RULE_DEST="/etc/audit/rules.d/linux-monitor.rules"
AUDIT_RUNTIME_RULES="/run/linux-monitor-audit.rules"

# Check source file
if [[ ! -f "$AUDIT_RULE_SOURCE" ]]; then
    error "Audit rules file not found: $AUDIT_RULE_SOURCE"
fi

# Install persistent audit rules
install -o root -g root -m 640 \
    "$AUDIT_RULE_SOURCE" \
    "$AUDIT_RULE_DEST"

log "Linux Monitor audit rules installed."

# Generate merged audit rules
log "Generating audit rules..."

if ! augenrules; then
    error "Failed to generate audit rules."
fi

# Verify generated rules
if ! augenrules --check; then
    error "Audit rules validation failed."
fi

# Check current kernel rules
CURRENT_RULES="$(auditctl -l)"

# Create temporary runtime rules
: > "$AUDIT_RUNTIME_RULES"

# Load b64 rule only if missing
if ! grep -qE 'arch=b64.*key=command_exec' <<< "$CURRENT_RULES"; then

    echo "-a always,exit -F arch=b64 -S execve -S execveat -k command_exec" \
        >> "$AUDIT_RUNTIME_RULES"

fi

# Load b32 rule only if missing
if ! grep -qE 'arch=b32.*key=command_exec' <<< "$CURRENT_RULES"; then

    echo "-a always,exit -F arch=b32 -S execve -S execveat -k command_exec" \
        >> "$AUDIT_RUNTIME_RULES"

fi

# Load missing rules without flushing existing rules
if [[ -s "$AUDIT_RUNTIME_RULES" ]]; then

    log "Loading Linux Monitor audit rules..."

    if ! auditctl -R "$AUDIT_RUNTIME_RULES"; then
        error "Failed to load Linux Monitor audit rules."
    fi

else

    log "Linux Monitor audit rules already loaded."

fi

# Verify b64 rule
CURRENT_RULES="$(auditctl -l)"

if ! grep -qE 'arch=b64.*key=command_exec' <<< "$CURRENT_RULES"; then
    error "Linux Monitor b64 audit rule is missing."
fi

# Verify b32 rule
if ! grep -qE 'arch=b32.*key=command_exec' <<< "$CURRENT_RULES"; then
    error "Linux Monitor b32 audit rule is missing."
fi

rm -f "$AUDIT_RUNTIME_RULES"

log "Linux Monitor audit rules installed successfully."

# =========================================================
# 15. INSTALL SYSTEMD SERVICE
# =========================================================

log "Installing systemd service..."

SERVICE_SOURCE="$SCRIPT_DIR/systemd/linux-monitor.service"
SERVICE_FILE="/etc/systemd/system/linux-monitor.service"

if [[ ! -f "$SERVICE_SOURCE" ]]; then
    log_error "Systemd service file not found: $SERVICE_SOURCE"
    exit 1
fi

install -o root -g root -m 644 \
    "$SERVICE_SOURCE" \
    "$SERVICE_FILE"

systemctl daemon-reload

systemctl enable linux-monitor.service

systemctl restart linux-monitor.service

if systemctl is-active --quiet linux-monitor.service; then
    log "Linux Monitor service started successfully."
else
    log_error "Linux Monitor service failed to start."
    systemctl status linux-monitor.service --no-pager || true
    exit 1
fi

# =========================================================
# 16. VERIFY INSTALLATION
# =========================================================

log "Verifying Linux Monitor service..."

if systemctl is-active --quiet linux-monitor.service; then

    log "[OK] Linux Monitor service is running."

else

    systemctl status linux-monitor.service --no-pager || true

    error "Linux Monitor service failed to start."

fi

# Verify installed scripts

# Verify installed files

for file in \
    "$APP_DIR/linux-monitor.sh" \
    "$APP_DIR/monitor_commands.py" \
    "$APP_DIR/monitor_cd.py" \
    "$PROFILE_SCRIPT" \
    "$CONFIG_FILE" \
    "$SLACK_CONFIG_FILE"; do

    if [[ -f "$file" ]]; then
        log "[OK] $file"
    else
        error "Installed file missing: $file"
    fi

done

# =========================================================
# 17. INSTALLATION SUMMARY
# =========================================================

log "================================================="
log "LINUX MONITOR INSTALLATION COMPLETED"
log "================================================="

log "Application : $APP_DIR"
log "Config      : $CONFIG_FILE"
log "Slack Config: $SLACK_CONFIG_FILE"
log "Log folder  : $LOG_DIR"
log "CD profile  : $PROFILE_SCRIPT"
log "Audit rules : $AUDIT_RULE_FILE"
log "Service     : linux-monitor.service"
log "Install log : $INSTALL_LOG"

echo
echo "Check service:"
echo "systemctl status linux-monitor.service"

echo
echo "Monitor logs:"
echo "journalctl -u linux-monitor.service -f"

echo
echo "Check Audit rules:"
echo "auditctl -l"

echo
echo "CD Monitoring will activate in new interactive Bash sessions."

log "Installation finished successfully."
