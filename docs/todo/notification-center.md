# Notification center integration

**Status:** Deferred — waiting for the future notification center.

## Scope

Integrate notifications from the Rustic backup workflow with the system's future notification center.

## Tasks

- [ ] Route Filen capacity notices from the Rustic backup workflow to the notification center.
- [ ] Route critical low-capacity conditions and actual backup failures as higher-severity notifications.
- [ ] Include account-wide free/total capacity and the separate Rustic repository size in the notification payload.
- [ ] Preserve the distinction between an informational quota-query failure and a failed backup operation.
- [ ] Ensure notification delivery failures never change the result of a backup or hide its systemd journal record.
- [ ] Decide on deduplication and recovery/clear notifications when capacity returns above a threshold.

## Current behavior

Until this work is implemented, capacity reports and warnings are available through `backup now` and the system journal only. No email, desktop, or other external notification is currently sent.

See [backup and recovery](../backup-recovery.md) for the current checks and thresholds.
