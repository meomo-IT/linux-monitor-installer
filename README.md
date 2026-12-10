# ================================================================================
# Linux Monitor

# Linux Monitor is a Linux server monitoring tool designed to track user activities, including SSH login/logout events, failed login attempts, sudo activities, command execution, and directory navigation (cd).

# The system integrates with Slack to send real-time notifications, helping administrators monitor and audit user activities across Linux servers.

# Installation Guide

# Follow the steps below to install Linux Monitor.
# ================================================================================
# Step 1: Clone the Repository

# Clone the source code from GitHub:

git clone https://github.com/meomo-IT/linux-monitor-installer.git

# Navigate to the project directory:

cd linux-monitor-installer

# ===============================================================================
# Step 2: Configure Slack Webhook

# Open the Slack environment configuration file:

nano /etc/linux-monitor/slack.env

# Update your Slack Webhook URL:

SLACK_WEBHOOK_URL="https://hooks.slack.com/services/YOUR/SLACK/WEBHOOK"

# Save the file after updating the configuration.
# =================================================================================
# Step 3: Grant Execution Permission

# Grant execution permission to the installation script:

chmod +x install-linux-monitor.sh

# =================================================================================
# Step 4: Run the Installation Script

# Execute the installation script with root privileges:

sudo ./install-linux-monitor.sh
# =================================================================================
# Step 5: Wait for Installation to Complete

# The installation script will automatically:

# Install required dependencies.

# Create the Linux Monitor directory structure.

# Deploy monitoring scripts and configuration files.

# Configure Linux Audit (auditd) rules.

# Install and configure the Linux Monitor systemd service.

# Enable and start the monitoring service.

# Wait until the installation process finishes and check the output for any errors.

# Verify Installation
# ======================================================================================
# Step 6: Check the service status:

systemctl status linux-monitor

# Check whether the audit rules have been loaded:

auditctl -l

# Check Linux Monitor logs:

ls -lh /var/log/linux-monitor/
# ======================================================================================
# Requirements

# Ubuntu / Debian Linux.

# Root or sudo privileges.

# Internet connectivity for downloading dependencies.

# A valid Slack Incoming Webhook URL.
# ======================================================================================
