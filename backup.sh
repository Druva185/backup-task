
#!/bin/bash

# ==============================================================
# Backup Script
# Creates compressed backups, manages retention, and verifies integrity
# ==============================================================

CONFIG_FILE="./backup.config"
LOG_FILE="./backup.log"
LOCK_FILE="/tmp/backup.lock"

# --------------------------------------------------------------
# Functions
# --------------------------------------------------------------

log() {
    local level="$1"; shift
    local message="$*"
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $level: $message" | tee -a "$LOG_FILE"
}

die() {
    log "ERROR" "$*"
    [ -f "$LOCK_FILE" ] && rm -f "$LOCK_FILE"
    exit 1
}

# --------------------------------------------------------------
# Load Config
# --------------------------------------------------------------

if [ ! -f "$CONFIG_FILE" ]; then
    echo "Missing config file: $CONFIG_FILE"
    exit 1
fi

source "$CONFIG_FILE"

# Default values if not in config
DAILY_KEEP=${DAILY_KEEP:-7}
WEEKLY_KEEP=${WEEKLY_KEEP:-4}
MONTHLY_KEEP=${MONTHLY_KEEP:-3}
EXCLUDE_PATTERNS=${EXCLUDE_PATTERNS:-".git,node_modules,.cache"}

# --------------------------------------------------------------
# Prevent Multiple Runs
# --------------------------------------------------------------

if [ -f "$LOCK_FILE" ]; then
    die "Another backup process is already running."
fi

touch "$LOCK_FILE"

# --------------------------------------------------------------
# Parse Arguments
# --------------------------------------------------------------

DRY_RUN=false
if [ "$1" == "--dry-run" ]; then
    DRY_RUN=true
    shift
fi

SOURCE_DIR="$1"

if [ -z "$SOURCE_DIR" ]; then
    die "Usage: $0 [--dry-run] <folder_to_backup>"
fi

if [ ! -d "$SOURCE_DIR" ]; then
    die "Source directory not found: $SOURCE_DIR"
fi

# --------------------------------------------------------------
# Prepare Backup
# --------------------------------------------------------------

TIMESTAMP=$(date '+%Y-%m-%d-%H%M')
BACKUP_NAME="backup-$TIMESTAMP.tar.gz"
BACKUP_PATH="$BACKUP_DESTINATION/$BACKUP_NAME"
CHECKSUM_PATH="$BACKUP_PATH.sha256"

EXCLUDE_ARGS=()
IFS=',' read -ra EXCLUDES <<< "$EXCLUDE_PATTERNS"
for pattern in "${EXCLUDES[@]}"; do
    EXCLUDE_ARGS+=(--exclude="$pattern")
done

log "INFO" "Starting backup of $SOURCE_DIR"

if $DRY_RUN; then
    log "INFO" "Dry run mode enabled."
    log "INFO" "Would create backup: $BACKUP_PATH"
else
    mkdir -p "$BACKUP_DESTINATION" || die "Failed to create backup destination."

    # Create backup
    tar -czf "$BACKUP_PATH" "${EXCLUDE_ARGS[@]}" -C "$(dirname "$SOURCE_DIR")" "$(basename "$SOURCE_DIR")" \
        || die "Failed to create tar archive."

    log "SUCCESS" "Backup created: $BACKUP_PATH"

    # Create checksum
    sha256sum "$BACKUP_PATH" > "$CHECKSUM_PATH" || die "Failed to create checksum file."
    log "INFO" "Checksum created: $CHECKSUM_PATH"
fi

# --------------------------------------------------------------
# Verification
# --------------------------------------------------------------

if ! $DRY_RUN; then
    log "INFO" "Verifying backup integrity..."

    # Check checksum
    sha256sum -c "$CHECKSUM_PATH" || die "Checksum verification failed."

    # Test extract one file
    tar -tzf "$BACKUP_PATH" > /dev/null || die "Backup file is corrupted."

    log "SUCCESS" "Backup verified successfully."
fi

# --------------------------------------------------------------
# Cleanup Old Backups
# --------------------------------------------------------------

cleanup_old_backups() {
    log "INFO" "Cleaning up old backups..."

    local backups=($(ls -1t "$BACKUP_DESTINATION"/backup-*.tar.gz 2>/dev/null))
    [ ${#backups[@]} -eq 0 ] && return

    # Keep latest N daily, weekly, monthly
    local keep_list=()

    # Daily: last N backups
    keep_list+=($(ls -1t "$BACKUP_DESTINATION"/backup-*.tar.gz | head -n "$DAILY_KEEP"))

    # Weekly: backups from last N Sundays
    keep_list+=($(find "$BACKUP_DESTINATION" -type f -name "backup-*.tar.gz" -printf '%T@ %p\n' \
        | sort -nr | awk -v n="$WEEKLY_KEEP" '
        BEGIN { count=0 }
        {
            cmd = "date -d @"$1" +%u"
            cmd | getline day
            close(cmd)
            if (day == 7 && count < n) {
                print $2
                count++
            }
        }'))

    # Monthly: backups from 1st of each month
    keep_list+=($(find "$BACKUP_DESTINATION" -type f -name "backup-*.tar.gz" -printf '%T@ %p\n' \
        | sort -nr | awk -v n="$MONTHLY_KEEP" '
        BEGIN { count=0 }
        {
            cmd = "date -d @"$1" +%d"
            cmd | getline day
            close(cmd)
            if (day == 1 && count < n) {
                print $2
                count++
            }
        }'))

    # Delete others
    for f in "${backups[@]}"; do
        if [[ ! " ${keep_list[@]} " =~ " $f " ]]; then
            if $DRY_RUN; then
                log "INFO" "Would delete old backup: $f"
            else
                rm -f "$f" "$f.sha256"
                log "INFO" "Deleted old backup: $f"
            fi
        fi
    done
}

cleanup_old_backups

# --------------------------------------------------------------
# Done
# --------------------------------------------------------------

log "SUCCESS" "Backup job completed."

rm -f "$LOCK_FILE"
exit 0
