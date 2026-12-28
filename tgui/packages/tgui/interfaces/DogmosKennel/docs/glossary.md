# Dogmos Glossary

**Active Turfs** counts open tiles in the atmosphere subsystem's work queue.
The native engine can also move gas outside that queue.

**Air cycle** is one run of the atmosphere subsystem. A cycle may span several server ticks.
Slow mode refreshes the Kennel every fourth cycle.

**Callback** is a request from the native engine for Dream Maker to apply a gameplay effect
or run a reaction on the main thread.

**DreamDaemon memory** includes the native engine. Virtual bytes measure address space.
Working-set bytes measure resident memory. Linux reports both, but omits private bytes.

**EWMA** means exponentially weighted moving average. The Kennel uses it to smooth
machine costs so repeated expensive work has more effect than a single slow tick.

**FDM** means finite-difference method. Dogmos uses it for gas diffusion.

**Heat graph** describes where heat can flow. A solid wall can transfer heat while blocking gas.

**Hotspot** is a fire on an open tile. Fire Groups records a group when its last hotspot
disappears, provided its peak size reached the threshold.

**Pipenet** is a network of connected atmospheric pipes and machinery.

**Pressure equalizer** redistributes gas across connected tiles and triggers decompression
effects at hull breaches.

**Stage cost** measures time in Dream Maker and any native calls during that stage.
The Master Controller total also includes scheduling and interface updates.
