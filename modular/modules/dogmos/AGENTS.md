# Dogmos module agent instructions

If the repository has a root `AGENTS.md`, read it first. Read these guides before you change the engine.

- [Integration and ownership](../../../docs/agent/dogmos-integration.md)
- [Gameplay callbacks](../../../docs/agent/dogmos-gameplay-events.md)
- [Performance and memory](../../../docs/agent/dogmos-performance-and-memory.md)
- [Verification](../../../docs/agent/dogmos-verification.md)
- [In-process build](../../../docs/agent/dogmos-in-process.md)
- [Native artifacts](../../../docs/agent/native-artifacts.md)

Parse the DME with Meridian-MCP before source analysis. Use PowerShell for the compiler and the game tests.

The native engine owns numerical state inside DreamDaemon. DM owns scheduling and gameplay. Preserve main-thread callback order, live-target checks, public behavior and the narrow atmosphere ownership exception. Generated artifacts must be regenerated and verified together. Report compile, tests, boot, performance and manual acceptance separately.
