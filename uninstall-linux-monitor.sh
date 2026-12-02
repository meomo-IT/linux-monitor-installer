#!/bin/bash

# =========================================================
# Linux Monitor Uninstaller
# Version: 1.0
# Supported OS: Ubuntu / Debian
# =========================================================

set -Eeuo pipefail

# =========================================================
# VARIABLES
# =========================================================

APP_DIR="/opt/linux-monitor"
CONFIG_DIR="$APP_DIR/config.d"
LOG_DIR="/var/log/linux-monitor"

BACKUP_DIR="/var/backups/linux-monitor"

PROFILE_SCRIPT="/etc/profile.d/monitor-cd.sh"
BASHRC_FILE="/etc/bash.bashrc"
BASHRC_MARKER="# LINUX-MONITOR-CD-LOADER"

AUDIT_RULE_FILE="/etc/audit/rules.d/linux-monitor.rules"

SERVICE_NAME="linux-monitor.service"
SERVICE_FILE="/etc/systemd/system/$SERVICE_NAME"

INSTALL_LOG="/var/log/linux-monitor-uninstall.log"

# =========================================================
# LOGGING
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

trap 'error "Uninstallation failed at line $LINENO"' ERR

# =========================================================
# ROOT CHECK
# =========================================================

if [[ "$EUID" -ne 0 ]]; then
    error "Please run this script as root."
fi

log "Starting Linux Monitor removal..."

# =========================================================
# UNINSTALL OPTIONS
# =========================================================

REMOVE_ALL=false

if [[ "${1:-}" == "--purge" ]]; then
    REMOVE_ALL=true
fi

# =========================================================
# BACKUP CONFIGURATION
# =========================================================

mkdir -p "$BACKUP_DIR"

if [[ -d "$APP_DIR" ]]; then

    BACKUP_FILE="$BACKUP_DIR/linux-monitor-before-uninstall-$(date '+%Y%m%d-%H%M%S').tar.gz"

    tar -czf "$BACKUP_FILE" -C /opt linux-monitor

    log "Application backup created: $BACKUP_FILE"

fi

# =========================================================
# STOP SYSTEMD SERVICE
# =========================================================

log "Stopping Linux Monitor service..."

if systemctl list-unit-files "$SERVICE_NAME" --no-legend | grep -q "$SERVICE_NAME"; then

    systemctl stop "$SERVICE_NAME" || true

    systemctl disable "$SERVICE_NAME" || true

fi

# =========================================================
# REMOVE SYSTEMD SERVICE
# =========================================================

log "Removing systemd service..."

rm -f "$SERVICE_FILE"

systemctl daemon-reload
systemctl reset-failed "$SERVICE_NAME" || true

# =========================================================
# REMOVE AUDIT RULES
# =========================================================

log "Removing Linux Monitor audit rules..."

if [[ -f "$AUDIT_RULE_FILE" ]]; then

    rm -f "$AUDIT_RULE_FILE"

    log "Audit rules file removed."

else

    log "Linux Monitor audit rules file not found."

fi

if command -v augenrules >/dev/null 2>&1; then

    log "Reloading audit rules..."

    if augenrules --load; then

        log "Audit rules reloaded successfully."

    else

        log "[WARNING] Failed to reload audit rules."

    fi

else

    log "[WARNING] augenrules command not found."

fi

# Verify Linux Monitor audit rules

if command -v auditctl >/dev/null 2>&1; then

    if auditctl -l | grep -q 'key=command_exec'; then

        log "[WARNING] command_exec audit rules still exist in kernel."

    else

        log "Linux Monitor audit rules successfully removed."

    fi

fi

# =========================================================
# REMOVE BASHRC LOADER
# =========================================================


log "Removing Bash loader..."

if [[ -f "$BASHRC_FILE" ]]; then

    if grep -Fq "$BASHRC_MARKER" "$BASHRC_FILE"; then

        sed -i \
            '/# LINUX-MONITOR-CD-LOADER/,+3d' \
            "$BASHRC_FILE"

        log "Bash loader removed successfully."

    else

        log "Bash loader marker not found. Skipping removal."

    fi

else

    log "Bash configuration file not found: $BASHRC_FILE"

fi

# =========================================================
# REMOVE CD PROFILE
# =========================================================

log "Removing CD monitoring profile..."

rm -f "$PROFILE_SCRIPT"

# =========================================================
# REMOVE APPLICATION
# =========================================================

log "Removing Linux Monitor application..."

rm -rf "$APP_DIR"

# =========================================================
# REMOVE CONFIGURATION AND LOGS
# =========================================================

if [[ "$REMOVE_ALL" == true ]]; then

    log "Purge mode enabled."

    rm -rf "$LOG_DIR"

    log "Configuration and monitoring logs removed."

else

    log "Keeping monitoring logs and configuration backup."

fi

# =========================================================
# FINISH
# =========================================================

log "================================================="
log "LINUX MONITOR UNINSTALLATION COMPLETED"
log "================================================="

log "Removed application : $APP_DIR"
log "Removed service     : $SERVICE_NAME"
log "Removed CD profile  : $PROFILE_SCRIPT"
log "Removed Audit rules : $AUDIT_RULE_FILE"

if [[ "$REMOVE_ALL" == true ]]; then
    log "Logs removed        : $LOG_DIR"
else
    log "Logs preserved      : $LOG_DIR"
fi

log "Backup directory    : $BACKUP_DIR"

echo
echo "Linux Monitor has been uninstalled."

echo
echo "Backup location:"
echo "$BACKUP_DIR"

log "Uninstallation finished successfully."
