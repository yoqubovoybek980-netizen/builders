#!/bin/bash
# MongoDB zaxira nusxasi (cron: 0 3 * * * /yo'l/backup.sh)
DATE=$(date +%Y-%m-%d_%H-%M-%S)
BACKUP_DIR=~/backups
mkdir -p $BACKUP_DIR

mongodump --db=taxi_app --out=$BACKUP_DIR/backup_$DATE

# 7 kundan eski backuplarni o'chirish
find $BACKUP_DIR -maxdepth 1 -type d -mtime +7 -exec rm -rf {} \;

echo "Backup yakunlandi: $DATE" >> ~/backups/backup.log
