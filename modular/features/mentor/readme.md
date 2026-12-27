## Title: Mentor

MODULE ID: MENTOR

### Description:

Adds a mentor system, allowing for players to send a-help like messages to mentors, asking them about game mechanics and help.

### TG Proc Changes:

- code/modules/client/client_procs.dm > client/Topic()
- /code/modules/admin/secrets.dm > /datum/admins/proc/Secrets_topic(), /datum/admins/proc/Secrets()

### Defines:

- N/A

### Modular overrides

- `modular/overrides/code/modules/client/client_procs.dm` removes the disconnecting client from `GLOB.mentors` in `/client/Destroy()` before unloading the graffiti library.

### Included files that are not contained in this module:

- N/A

### Credits:

Azarak - Porting, tweaks
Poojawa - Implementation
