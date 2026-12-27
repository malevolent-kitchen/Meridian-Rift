<!-- Copy this example to modular/features/<feature>/readme.md and replace the example details. -->

## Photo poses

Module ID `PHOTO_POSES`

[Original pull request](https://github.com/malevolent-kitchen/Meridian-Rift/pull/NUMBER)

### Description

Adds a caption to photos of resting subjects.
The helper lives in `modular/features/photo_poses/code/pose.dm`.

### Upstream files and procs changed directly

- N/A

### Modular overrides

- `modular/overrides/code/modules/mob/living/living.dm`
  extends `/mob/living/get_photo_description` by calling
  `get_pose_caption()` after the parent returns.

### Defines

- N/A

### Other files outside this feature

- N/A

### Credits

List contributors and credit the original authors of any ports or assets.
