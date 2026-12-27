<!-- This should be copy-pasted into the root of your module folder as readme.md -->

https://github.com/Skyrat-SS13/Skyrat-tg/pull/24162

## Science tools <!--Title of your addition.-->

Module ID: SCIENCE_TOOLS <!-- Uppercase, UNDERSCORE_CONNECTED name of your module, that you use to mark files. This is so people can case-sensitive search for your edits, if any. -->

### Description: Lets sci print watered down engi tools, and robotics, medical tools.

<!-- Here, try to describe what your PR does, what features it provides and any other directly useful information. -->

### TG Proc/File Changes:

- N/A
<!-- If you edited any core procs, you should list them here. You should specify the files and procs you changed.
E.g:
- `code/modules/mob/living.dm`: `proc/overriden_proc`, `var/overriden_var`
  -->

### Modular overrides

- `modular/overrides/code/modules/research/techweb/nodes/atmos_nodes.dm` adds the science cutters and drill
  to `/datum/techweb_node/exp_tools/New()` after the parent call.
- `tool_designs.dm` and `tools.dm` define the science tools. `medical_tool_designs.dm` makes medical tools available to robotics.

### Shared assets

- `modular/features/aesthetics/tools/icons/` contains the tool and in-hand sprites.

### Credits:

- Niko: Author

<!-- Here go the credits to you, dear coder, and in case of collaborative work or ports, credits to the original source of the code. -->
