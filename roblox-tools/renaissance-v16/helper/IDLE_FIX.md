# FERAL input helper idle-write fix

The earlier 16.4.0-rc1 implementation could retain its last nonempty hub token after the hub heartbeat expired. Its 20 ms timer then called `WriteIntent(false)` every 75 ms even though the hub was absent. The hook and timer remained active until the helper exited.

The corrected helper writes an idle `false` once when the hub becomes unavailable, then stops writing until an armed heartbeat returns. Failed file writes back off for one second. The compiled self-test checks the idle, transition, active and retry gates.

## Installation and scope

The installer accepts the 16.5 client release and can require an exact client version and source fingerprint. It compiles and self-tests the helper before replacing the existing scoped installation, retains a verified rollback backup, and starts the on-demand task in the interactive game user's session.

The task runs with limited privileges and has no logon or other scheduled trigger. The helper's protocol version remains 16.4.0-rc1; the source revision identifies the corrected implementation. A passing build does not by itself establish installation or gameplay behavior on a particular PC.

**Ctrl+Alt+F12** toggles the emergency pause. The tray menu can exit the helper. After a Windows restart, its existing on-demand scheduled task can be started again.
