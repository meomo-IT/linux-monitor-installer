# Linux CD Command Monitoring
# Bash interactive shells only

if [[ -n "$BASH_VERSION" && $- == *i* ]]; then

    if [[ -z "$CD_MONITOR_INITIALIZED" ]]; then

        export CD_MONITOR_INITIALIZED=1

        # Preserve original login identity
        export CD_MONITOR_USER="${CD_MONITOR_USER:-${SUDO_USER:-$USER}}"

        # Capture original login UID
        if [[ -r /proc/self/loginuid ]]; then
            read -r CD_MONITOR_AUID < /proc/self/loginuid
        else
            CD_MONITOR_AUID="unknown"
        fi

        # Capture command before execution
        __cd_monitor_debug() {

            case "$BASH_COMMAND" in
                cd|cd\ *|builtin\ cd|builtin\ cd\ *)
                    __CD_PENDING_COMMAND="$BASH_COMMAND"
                    __CD_OLDPWD="$PWD"
                    ;;
            esac
        }

        # Log command after execution
        __cd_monitor_prompt() {

            local rc=$?

            # Disable DEBUG trap while processing monitor
            trap - DEBUG

            if [[ -n "$__CD_PENDING_COMMAND" ]]; then

                if [[ $rc -eq 0 ]]; then

                    local timestamp
                    local newpwd

                    timestamp=$(printf '%(%Y-%m-%d %H:%M:%S)T' -1)
                    newpwd="$PWD"

                    printf '%s\037%s\037%s\037%s\037%s\037%s\037%s\037%s\n' \
                        "$timestamp" \
                        "$CD_MONITOR_USER" \
                        "$EUID" \
                        "$CD_MONITOR_AUID" \
                        "$__CD_OLDPWD" \
                        "$newpwd" \
                        "$__CD_PENDING_COMMAND" \
                        >> /var/log/linux-monitor/cd_commands.log
                fi

                unset __CD_PENDING_COMMAND
                unset __CD_OLDPWD
            fi

            # Restore DEBUG trap
            trap '__cd_monitor_debug' DEBUG
        }

        # Register DEBUG trap
        trap '__cd_monitor_debug' DEBUG

        # Register prompt handler
        PROMPT_COMMAND="__cd_monitor_prompt${PROMPT_COMMAND:+; $PROMPT_COMMAND}"

    fi
fi
