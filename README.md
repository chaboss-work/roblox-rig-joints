# RigJoints

One small Luau module for both kinds of R15 joints, so your code survives the
[Avatar Joint Upgrade on 18 February 2027](https://devforum.roblox.com/t/5011479).

After the upgrade avatars have `AnimationConstraint` joints instead of `Motor6D`. Code that writes `Neck.C0` stops with an
error, and code that searches for `Motor6D` finds nothing.

```lua
local RigJoints = require(game.ReplicatedStorage.RigJoints)

-- LocalScript: turn the head, on top of the running animation
local stop = RigJoints.offset(character, "Neck", function(dt)
	return CFrame.Angles(0, math.rad(40), 0)
end)
stop() -- back to normal

-- server Script: ragdoll on and off
RigJoints.setRagdoll(character, true)
RigJoints.setRagdoll(character, false)
```

| Function | What it does |
|---|---|
| `get(character, name)` | the joint `"Neck"`, `"Waist"`, `"RightShoulder"`, ... or nil |
| `all(character)` | all body joints by name, without tools and accessories |
| `parts(joint)` | the two parts it connects |
| `offset(character, name, compute)` | adds your CFrame to the joint on every frame, returns a stop function |
| `setRagdoll(character, on)` | lets the body fall, or puts it back |

## Good to know
- `offset` runs on the client and is only visible there. Send the angle to other players yourself, for example with an
  UnreliableRemoteEvent.
- `offset` expects an Animator that plays something, as every normal character has. On a rig without animations nothing
  resets the joint, so return your CFrame once and nil after that.
- For a player's own character, death and network ownership need extra care in a ragdoll. The module does not handle them.
- R6 is not supported.

Install: put [`src/RigJoints.lua`](src/RigJoints.lua) into ReplicatedStorage as a ModuleScript named `RigJoints`.
Tests: the two scripts in `tests/`. They ran in Studio with the upgrade disabled (Motor6D) and enabled (AnimationConstraint).

## Related
Free: [roblox-2027-check](https://github.com/chaboss-work/roblox-2027-check) finds the scripts that need this. Paid:
[Roblox kits](https://3d-room.exz.info/?utm_source=github&utm_medium=readme&utm_campaign=roblox-rig-joints) with full Luau source.

MIT license. Not affiliated with Roblox.
