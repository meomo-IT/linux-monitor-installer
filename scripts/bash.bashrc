# ==========================================
# LINUX-MONITOR-CD-LOADER
# ==========================================
#Them doan code duoi vao file bash.bashrc nam trong path /etc/bash.bashrc

if [[ $- == *i* && -r /etc/profile.d/monitor-cd.sh ]]; then
    source /etc/profile.d/monitor-cd.sh
fi