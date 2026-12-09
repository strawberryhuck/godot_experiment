# Nede

Native 3D world; player and autonomous controllers submit the same movement command to Actor3D. Each actor owns its physics, animation, attributes and skills. Main coordinates simulation and preserves terrain generation. F1 opens actor inspection. Wander AI is deliberately random, not pathfinding. Attributes are informational for now; skills accumulate with movement. Future abilities, needs and persistence should extend the shared actor rather than special-case the player.
