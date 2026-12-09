### Coaching inns (generator v4)

- `IslandGen.INN` (grade 2, radius 22, inland band 0.12 to 0.8, 2 on 3 km). `_place_inns` runs after the battlefield with its own rng (`seed * 3881 + 101`).
  - It picks a point on a road line (not an end) and checks `_site_ok`.
  - The road must run straight through: `road_d` stays within the half width at every 4 m from -20 to +20 along the line's direction.
  - No other road may come within half width + 4 m of the four buildings (`INN_CLEAR`).
  - `rot = -d.angle()`, so local +x runs along the road.
- `RuinLayout.coaching_inn`, with the road along x:
  - At -z: the inn (a townhouse, door to the road) and its stable (a barn).
  - At +z: the smithy (a hut, with a trestle out front for the bench) and a cottage.
  - A well at one end and a cart on the verge.
  - Loot (7): the inn chest, a body at the inn door, a stable sack, a smithy crate, a cottage crate, a cart sack and a body in the road.
- New `RuinLayout.INN_YARD` (20). Built from existing pieces only.
- Shot: `/mnt/project-files/world/coaching-inn/`.
