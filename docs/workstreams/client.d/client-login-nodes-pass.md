Done: Basics 3, the login's `set_dark` pass (follow-up from #713) (ws/builder/login-nodes-pass)
`set_depleted` is a no-op for a node already in that state and packed-layout lookups are by row, so the login pass over 4,093 live nodes went from about 250 ms to 3.6 ms headless, with no `client.gd` change.

Follow-ups:
- [ ] Basics 3, a batch login pass (follow-up from login-nodes-pass): `NodeProps.set_all_depleted(root, dead)` walking only the empty nodes and the old record, called from `_on_nodes_depleted` once the owner's open `client.gd` PRs have landed; the per-node pass still costs about 3.6 ms in call overhead. *Fun: the same, a quicker landing.*
