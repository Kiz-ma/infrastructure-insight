#!/bin/bash

if [ "$#" -ne 2 ]; then
    echo "Usage: $0 <backup_file_path> <target_server_ip>"
    exit 1
fi

BACKUP_FILE="$1"
TARGET_SERVER="$2"

if [ ! -f "$BACKUP_FILE" ]; then
    echo "Error: Backup file $BACKUP_FILE does not exist."
    exit 1
fi

SSH_OPTIONS="-i /home/devops/.ssh/id_ed25519 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null"

echo "Restoring $BACKUP_FILE to $TARGET_SERVER..."

# Copy the backup file to the target server's temporary location
scp $SSH_OPTIONS "$BACKUP_FILE" devops@"$TARGET_SERVER":/tmp/restore_temp.tar.gz

if [ $? -ne 0 ]; then
    echo "Error: Failed to copy backup file to $TARGET_SERVER"
    exit 1
fi

# Extract the backup file on the target server
ssh $SSH_OPTIONS devops@"$TARGET_SERVER" \
  "sudo tar -xzf /tmp/restore_temp.tar.gz -C / && rm -f /tmp/restore_temp.tar.gz"

if [ $? -eq 0 ]; then
    echo "✓ Successfully restored backup to $TARGET_SERVER"
else
    echo "✗ Failed to restore backup to $TARGET_SERVER"
    exit 1
fi
