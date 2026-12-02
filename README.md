
Beforce:
linux-monitor-installer/
│
├── install.sh
├── uninstall.sh
├── config
│
├── scripts/
│   ├── linux-monitor.sh
│   ├── monitor_commands.py
│   ├── monitor_cd.py
│   ├── monitor-cd.sh
│   └── monitor_auth.sh
│
├── audit/
│   └── linux-monitor.rules
│
├── systemd/
│   └── linux-monitor.service
│
└── README.md


After:


/opt/linux-monitor/
│
├── linux-monitor.sh
├── monitor_commands.py
├── monitor_cd.py
│
└── config.d/
    └── config

/etc/linux-monitor/
└── slack.env

/etc/profile.d/
└── monitor-cd.sh

/etc/audit/rules.d/
└── linux-monitor.rules

/etc/systemd/system/
└── linux-monitor.service

/var/log/linux-monitor/
├── cd_commands.log
└── linux-monitor.log

/var/backups/linux-monitor/

###################################################################################
Tai sao can them doan code vao file bash.bashrc, vi;
Tren server linux, Bash dang chay o che do:

BASH_VERSION=5.2.21
SHELL_FLAGS=himBHs
NON-LOGIN SHELL

Them doan sau vao cuoi file: bash.bashrc nam trong duong dan /etc/bash.bashrc
# ==========================================
# LINUX-MONITOR-CD-LOADER
# ==========================================

if [[ $- == *i* && -r /etc/profile.d/monitor-cd.sh ]]; then
    source /etc/profile.d/monitor-cd.sh
fi

Luu lai

2. Kiem tra ngay
- Khong can thoat SSH, chay ngay lenh:
</>Bash:
source /etc/bash.bashrc

- Sau do chay lenh de kiem tra:
</>Bash:
echo "$CD_MONITOR_INITIALIZED"

- Ket qua mong doi
</> Plain text
1
- kiem tra DEBUG trap
</>Bash:
trap -p DEBUG
- Ket qua:
</>Bash:
trap -- '__cd_monitor_debug' DEBUG

3. Sau kho cau hinh xong xui, tat terminal di va SSH lai.
- kiem tra lai
</>Bash:
echo "$CD_MONITOR_INITIALIZED"
trap -p DEBUG

- sau do thu lenh
</>Bash:
cd /tmp
cd /var/log

- Kiem tra tren slack channel xem ket qua co nhu mong doi.