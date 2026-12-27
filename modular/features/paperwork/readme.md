## Title: Paperwork

MODULE ID: PAPERWORK

### Description

The photocopier reads Nova forms from `config/nova/blanks.json` during initialization.
`init_paper_blanks_nova()` reads this file first. If it is missing or decodes to an empty list, the proc returns null.
Otherwise it loads the upstream forms with `init_paper_blanks()` and merges valid Nova forms by code.
A Nova form with the same code replaces the upstream form.

### Files added / edited

- **Edited (Core Upstream):** `code/modules/paperwork/photocopier.dm` - Altered the `GLOBAL_LIST_INIT` to point to our custom Nova initialization proc.
- **Added (Module Code):** `modular/features/paperwork/photocopier.dm` - Contains the `init_paper_blanks_nova()` global proc definition and its JSON merging logic.
- `config/nova/blanks.json` holds the Nova photocopier templates.
