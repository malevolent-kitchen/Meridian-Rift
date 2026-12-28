# About Dogmos

Dogmos runs inside DreamDaemon. Rust calculates gas flow, heat transfer and chemical reactions.
Dream Maker schedules work, runs machinery and applies gameplay effects.

## Investigating a slow cycle

1. Check the Overview over several air cycles. Compare stage costs and queue sizes.
   The native turf pass includes post-processing. Active Turfs includes both.
   The native equalizer and DM pressure movement have separate timings.
2. If machinery is slow, enable **Profile Machines**. The Kennel pins machines whose
   smoothed cost reaches the threshold. Timing stops when the last viewer closes the panel.
3. For expensive reactions, turn on **Profile Reactions** and check **High-Cost Zones**.
   Turn profiling off after investigating to avoid timing every reaction.
4. Use **Structures/Machines** to inspect a machine. Each page searches up to 250 candidates.
   Manual pins persist until removed or evicted. Automatic pins expire after ten minutes.

## Reading the history

Each history keeps the newest 200 entries. Reaction Events samples the first qualifying reaction
of each type in each area per air cycle. The round log records up to 10,000 events.
The reaction inspector checks current requirements without running a reaction.

Debug overlays mark recent breaches in red, high-cost reactions in orange, notable reaction
samples in purple and pinned structures in cyan. Ordinary gas overlays show the local gas state.
