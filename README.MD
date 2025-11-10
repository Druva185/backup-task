A. Project Overview
What does your script do?

This Bash script automatically manages file backups.
It keeps only a fixed number of old backups and deletes the rest.
It can also make checksums to make sure files are not damaged.

Why is it useful?

It saves disk space by removing old backups.
It keeps your backup folder clean and organized.
It helps you make sure your backups are safe and correct.

How to Use It
Installation Steps
Copy the script to your system:

git clone https://github.com/yourusername/backup-rotation-bash.git
cd backup-rotation-bash


Make the script executable:

chmod +x backup_rotation.sh
Basic Usage Example

Run the script like this:

./backup_rotation.sh /path/to/source /path/to/backups


Example with options:

./backup_rotation.sh /data /backups --keep-daily 7 --keep-weekly 4 --checksum

Command Options Explained
Option	Description
--keep-daily N	Keep N most recent daily backups
--keep-weekly N	Keep N most recent weekly backups
--keep-monthly N	Keep N most recent monthly backups
--checksum	Create or verify checksum files
--dry-run	Show what will be done without deleting anything
--verbose	Show detailed logs of actions
--help	Show help information
C. How It Works
Rotation Algorithm

The script lists all existing backup folders by date (e.g., 2025-11-01, 2025-11-02, etc.).

It sorts them from newest to oldest.

It keeps only the number of backups you asked for (e.g., 7 dailies).

It deletes the rest.

It repeats the same logic for weekly and monthly backups if enabled.

Checksums

The script uses sha256sum to create or check .sha256 files.

When creating a backup, it runs:

sha256sum * > backup.sha256


When verifying, it runs:

sha256sum -c backup.sha256

Folder Structure Example
/backups/
│
├── daily/
│   ├── 2025-11-01/
│   ├── 2025-11-02/
│   └── ...
│
├── weekly/
│   ├── 2025-W44/
│   └── 2025-W45/
│
└── monthly/
    ├── 2025-09/
    └── 2025-10/

D. Design Decisions
Why this approach?

Bash is available on almost every system.

No extra tools or dependencies are required.

Easy to schedule using cron.

Challenges

Parsing and sorting date-based folder names correctly.

Making sure not to delete the wrong backups.

Handling checksum creation without slowing down backups too much.

Solutions

Used ISO date naming (YYYY-MM-DD) for easy sorting.

Added --dry-run mode for safety before real deletion.

Used simple built-in tools (find, sort, sha256sum) for reliability.

E. Testing
How the script was tested

Created test folders with fake backups:

mkdir -p /tmp/test_backups/{2025-11-01,2025-11-02,2025-11-03}


Ran the script with --dry-run to check which folders would be deleted.

Verified that the right backups stayed and the old ones were removed.

Checked checksum files using sha256sum -c.

Example Output
Keeping 7 daily backups
Deleting: /backups/daily/2025-10-30
Creating checksum: /backups/daily/2025-11-01/backup.tar.gz.sha256
All checksum files verified successfully.

F. Known Limitations

Works only with folders named using dates (e.g., YYYY-MM-DD).

Designed for local storage (not cloud or remote servers).

No incremental backup support yet.

Large backup folders take time to checksum.

Future Improvements

Add remote backup support (SFTP, rsync, or cloud).

Add configuration file (.conf) for easier setup.

Add email or log notifications after rotation.

Add parallel checksum creation for faster performance.
