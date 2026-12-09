# The bolt on the client (2026-12-09)

- **What:** `ZombaiView.feed` emits "bolt" (and counts `bolts`) when a hound's wire state goes from hunt, grab, recover or stagger straight to "drawn", which is what `Gloam._bolt` does. `ZombaiFigures.play_events` plays it as the keen pitched to `HOUND_WHINE_PITCH` (1.55) at -5 dB and pushes its next groan 30 s out, so it whines once and goes quiet.
- **Known overlap:** a hunting hound that loses prey that outran it also goes hunt to drawn and whines. That is rare (hounds are fast) and the whine fits a hound giving up, so it stays.
- **Bot:** gameplay_bolt feeds its own ZombaiView and fails if the bolter was seen on two or more wires after the bolt and the view never emitted "bolt".
