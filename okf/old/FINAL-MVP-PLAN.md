> **Historical, frozen document.** This was the design plan used to originally stand up
> this repo's MVP; it is no longer maintained and is not updated as the game changes
> (see `okf/decisions/d-002-bot-only-matches-remove-pvp.md` for the first change to land
> after this file was retired). It describes a two-human-PvP design that this project no
> longer builds - the code has since moved to human-vs-bot as its sole mode. Current
> architecture, status, and decisions live in `okf/` via the `edit-okf` skill; this file
> is kept only as a point-in-time reference for how the original MVP was built.

# Technical Architecture & Implementation Plan: Arm Wrestling Mini-Game (MVP)

## 1. Executive Summary

This document defines the production-ready technical architecture for a timing-based, zero-trust arm wrestling mini-game in Roblox. Built around a constant-velocity circular dial with stateless target generation, the system resolves a two-player momentum-driven tug-of-war completely server-authoritatively, without mid-match spatial replication overhead.

As a strict MVP focused on physical DataModel realities, engine-level loop budgets, and rock-solid lifecycle management, every gameplay module in this document is 100% complete and execution-ready, including full player-facing UI feedback (pre-match countdown, a live momentum bar, and a victory/defeat/draw banner) without extra asset overhead. The plan also specifies a lean set of engineering artifacts (Rojo manifest, essential toolchain pins, lint/format config, `.gitignore`, and a fail-safe Lune unit test for pure timing math) required to actually stand this project up and rigorously verify it.

---

## 2. Key Design Decisions

These are binding constraints on the implementation. Do not deviate from them without a specific reason, and if you do, state the reason explicitly.

* **Verified Rojo-to-DataModel mapping.** Every script's `WaitForChild`/`require` path is audited against `default.project.json` to prevent runtime `Infinite yield possible` warnings or missing-instance errors. RemoteEvents are declared under `ReplicatedStorage.Remotes` in the manifest and consumed identically by server and client modules.
* **Unconditional input sinking for the jump/click key.** Seating a Humanoid automatically maps Spacebar/Gamepad ButtonA to the default un-seating action. `DialController.client.lua`'s `ContextActionService:BindActionAtPriority` handler returns `Enum.ContextActionResult.Sink` for every input state (`Begin`, `End`, `Cancel`), not just `Begin` — sinking only the press and letting the release leak through would still let the engine's default un-seat binding fire on key-up.
* **Responsive dial UI (aspect ratio guarantee) and full match-state UI.** `default.project.json` injects a `UIAspectRatioConstraint` (1:1, Fit mode) into `DialFrame` so the dial renders identically across viewports. A pre-match countdown label, a live 2D momentum progress bar, and a victory/defeat/draw end-match banner are declared as plain engine-native frames and text labels — no extra assets needed.
* **Rotate a container frame, not the needle directly.** In Roblox's UI engine, setting `.Rotation` on a `GuiObject` pivots it around its own bounding-box center — not around whatever point looks like the visual pivot. The needle (and each zone marker) is wrapped in a full-size container frame anchored at `(0.5, 0.5)` at the dial's center, and the *container* rotates, not the child.
* **Seat and character lifecycle hardening.** Players can un-sit via unexpected physics clips, resetting, or network disconnects, not just intentional jumping. In addition to locking `WalkSpeed`/`JumpPower`/`Jumping` state, `SeatManager` attaches property-changed listeners directly to `Seat.Occupant`. If an occupant clears mid-match for any reason, the server catches the fault instantly and aborts the match rather than leaving the opponent stuck in a locked state.
* **Zero-trust ping compensation, continuous timeline math -- always unclamped.** Client timestamps are never sent — only the integer `rotationId`. The server derives click timing solely from `recvTime = Workspace:GetServerTimeNow()` at arrival, with round-trip ping compensation clamped to 250ms. Critically, the resulting `estimatedClickTime` is fed into `GetNeedleAngle` **directly, never clamped into a rotation's `[rotStartTime, rotEndTime]` window first.** This was tried twice in this project's history, in two different forms, and rejected both times: clamping *relative* elapsed time into `[0, ROTATION_DURATION]` and clamping the *absolute* click time into `[rotStartTime, rotEndTime]` are mathematically identical at the boundary — both force the reconstructed angle to exactly 0° for any click near a rotation edge (since `rotEndTime` and the next rotation's `rotStartTime` are the same point mod 360°), regardless of how far the needle had actually moved into the next rotation by the time the click truly arrived. That corrupts hit/miss scoring for exactly the marginal-timing clicks this system is supposed to judge fairly. The continuous, unclamped modulo formula has no such boundary case and must not be reintroduced.
* **Static MVP core loop, mathematical determinism.** No multi-phase sudden death, no dynamic zone decay, no comeback multipliers. Action weights are locked at +30 (Perfect) / +12 (Good) / -20 (Miss) / -20 (Skip), zones stay static at 60°/20°. Since `ΔM = P1Score - P2Score`, a Perfect vs. a Miss yields `ΔM = +50`, sweeping a match in exactly 2 rotations (`50 × 2 = 100`) — deterministic and legible.
* **`.client.lua`/`.server.lua` suffixes are load-bearing, not cosmetic — confirmed by actually building with Rojo, not by reading the docs.** An earlier draft of this plan named the client entry point `DialController.local.lua`. Rojo recognizes exactly `.server.lua` → `Script`, `.client.lua` → `LocalScript`, and any other `.lua` → `ModuleScript` — `.local.lua` is not a recognized suffix, so that file would have synced as a ModuleScript and never executed at all. Verified with a real `rojo build` under the exact Rojo version this plan pins, not inferred.
* **`UDim2`/`UDim` properties in `default.project.json` require the explicit `{"UDim2": [[scaleX,offsetX],[scaleY,offsetY]]}` wrapper — a flat 4-number array silently fails the build.** Every `Size`/`Position` on every `Frame`/`TextLabel` in this plan was originally written as a flat array (e.g. `[0, 240, 0, 240]`), which reads as plausible JSON and was never flagged by any review pass across this project's history — it only surfaced by actually running `rojo build` against it. `Vector3` (`Part.Position`/`Size`), `Color3`, and `Vector2` (`AnchorPoint`) all correctly accept a flat array; `UDim2` and `UDim` (`UICorner.CornerRadius`) do not and never did. If you add any new GUI element to this manifest, use the explicit wrapper form for its `Size`/`Position`/`CornerRadius`, not a bare array.
* **`BOT_USER_ID` must never be compared against a real player's `UserId` — Roblox Studio's own local-server test tool makes that collision real, not hypothetical.** An earlier draft's debug bot mode reported the bot's win/loss and role via a hardcoded negative sentinel (`BOT_USER_ID = -1`) checked by equality against `LocalPlayer.UserId` in `SyncMatchStart`/`SyncMatchEnd`. Roblox Studio's local-server multiplayer test tool — the exact tool Section 16's manual protocol tells you to use — assigns real test clients sequential negative UserIds (`-1`, `-2`, `-3`, ...). A bystander player who happens to be "Player1" in that tool (real UserId `-1`) would have the bot match's UI, camera, and input-lock hijack their screen the moment *any other* player started a solo bot match nearby, and if the human testing bot mode was themselves "Player1," a bot win would misreport as their own victory. Fixed by removing the sentinel from every comparison: `SyncMatchStart` now sends an explicit `isBotMatch: boolean`, and `SyncMatchEnd` sends an explicit `isBotWinner: boolean`; `BOT_USER_ID` still exists as inert placeholder data (never compared) so the network signature keeps a plain `number` field. This is a general lesson, not just a bot-mode one: **any sentinel value shared with real player-controlled data must be carried as its own explicit flag, never encoded as a "reserved" value in the same field as real data**, because Studio's own tooling — not just malicious input — can produce values you assumed were reserved.
* **`Seat.CanTouch = false` does not stop Roblox's built-in auto-sit-on-touch — only `Seat.Disabled = true` does, and this one required a human to actually confirm it in Studio.** Roblox's own `Seat` docs describe the auto-weld behavior as triggering "when a character touches an **enabled** Seat," pointing at the `Seat`/`VehicleSeat`-specific `Disabled` property, not the generic `BasePart.CanTouch` (which only gates whether the *scripted* `Touched` event fires — a separate code path from the engine's internal seat-welding). A [Roblox devforum report](https://devforum.roblox.com/t/how-to-prevent-players-automatically-sitting-in-seats/948686) confirmed `Disabled = true` suppresses auto-sit while `Seat:Sit()` — the manual seating call this project's `ProximityPrompt` flow already uses — keeps working normally. `SeatManager.lua` now sets `Disabled = true` on both seats once, permanently, alongside `CanTouch = false`. **Confirmed live in Studio, not just from documentation:** walking a character into `Seat_Player2` no longer force-seats it; the ProximityPrompt (bound to `E`) is required, exactly as intended.

### Required Engineering Artifacts (Not Optional Scope)

Testing these artifacts against "does the core game loop run without this?" will always answer yes — that test is correct for gameplay features and wrong for tooling, because by definition runtime code doesn't need a lint config to execute. The right test is: **does this specification become unimplementable, unsyncable, or unverifiable without it?** Evaluate each only for correctness and minimality, not for whether it should exist — their presence here is a decision this document has already made.

**Required — the plan cannot be executed without these:**
* **`default.project.json`** (Section 5): the Rojo manifest mapping every module to its DataModel path. Without it, Rojo has nothing to sync.
* **The declarative hierarchy tree** (folded into `default.project.json`, no separate command-bar script): some mechanism has to construct `WrestleTable`/seats/GUI/Remotes. Maintaining two parallel mechanisms that build the same objects would be the real redundancy; keeping exactly one is correct.
* **`rokit.toml`, pinning `rojo`, `selene`, `stylua`, and `lune`** (Section 11): not a generic best practice. Rojo's own toolchain manager, Rokit, refuses to resolve the `rojo` binary at all without a project-local tool manifest present. This file is a precondition for running the one tool this entire plan already depends on.

**Required by this plan's own correctness standard, automating checks this project's review process has already had to do by hand:**
* **`selene.toml`** (Section 12): an earlier design pass in this project's history proposed a feature whose implementation defined `local goodArcPx` (lowercase) and then referenced `GoodArcPx` (capital) three lines later — a `nil`-reference that throws at runtime, caught only because a reviewer read the diff character-by-character. A linter catches this exact class of bug automatically, every time.
* **A Lune unit test for `SharedMath.lua`'s pure timing functions** (Section 14): this project's history contains two separate proposals (in different implementation forms) to clamp click timing into a rotation's boundary — both silently froze the reconstructed needle angle at exactly 0° for clicks near that boundary, and both were initially missed or even approved by a review pass focused on gameplay/scope concerns rather than the underlying math, and only caught by working through the arithmetic by hand or independently re-deriving the test's own claimed values in Python. A concrete test (assert the angle just past a boundary is not frozen at 0°) makes that check automatic and repeatable.

**Cheap enough that their cost, not their necessity, is the whole argument:**
* **`stylua.toml`** (Section 13): a near-zero-cost formatting companion to `selene.toml`; no correctness value on its own.
* **`.gitignore`** (Section 15): a handful of lines preventing an accidental multi-hundred-MB `.rbxl` commit; not a "system," not a scope debate.

**Deliberately minimal:** a headless boot smoke-test script is included (Section 16) since it's cheap and catches `require()`/nil-reference failures without opening Studio — kept to a few lines, not a full test harness.

---

## 3. Implementation Order

```
ArmWrestlingMiniGame/
├── default.project.json
├── rokit.toml
├── selene.toml
├── stylua.toml
├── .gitignore
├── tests/
│   └── SharedMath.test.lua
└── src/
    ├── ReplicatedStorage/
    │   ├── SharedMath.lua
    │   └── WrestleVisuals.lua
    ├── ServerScriptService/
    │   ├── ServerInit.server.lua
    │   ├── MatchManager.lua
    │   └── SeatManager.lua
    └── StarterGui/
        └── ArmWrestleGui/
            └── DialController.client.lua
```

Build in this exact sequence — each task is a small, self-contained unit. Sections 4-10 are the runtime game; Sections 11-15 are the engineering artifacts justified above.

1. **`SharedMath.lua`** — math constants, timing formulas, seeded PRNG. No dependencies.
2. **`default.project.json`** — Rojo manifest; also constructs the physical table, seats, GUI (dial, countdown label, momentum bar, end-match banner), and Remotes declaratively. No dependencies.
3. **`ServerInit.server.lua`** — boots the seating system. Depends on `SeatManager` existing.
4. **`WrestleVisuals.lua`** — tweens the arm joint based on momentum. No dependencies.
5. **`MatchManager.lua`** — the authoritative server match loop. Depends on `SharedMath`.
6. **`SeatManager.lua`** — seat-trigger handling, control locking, lifecycle guards. Depends on `MatchManager`.
7. **`DialController.client.lua`** — client dial renderer, countdown, momentum bar, end banner, input, network dispatch. Depends on `SharedMath` and `WrestleVisuals`.
8. **`rokit.toml`, `selene.toml`, `stylua.toml`, `tests/SharedMath.test.lua`, `.gitignore`** — the required engineering artifacts (Section 2).

---

## 4. Implementation Task 1: Shared Mathematical Module (`SharedMath.lua`)

```lua
-- Path: src/ReplicatedStorage/SharedMath.lua
-- ClassName: ModuleScript

local SharedMath = {}

-- Global Pacing & Timeline Constants
SharedMath.ROTATION_DURATION = 1.2     -- Seconds per full 360-degree sweep (300 deg/sec)
SharedMath.NEEDLE_SPEED = 360.0 / SharedMath.ROTATION_DURATION
SharedMath.MAX_MOMENTUM = 100
SharedMath.MIN_MOMENTUM = -100
SharedMath.MAX_PING_COMPENSATION = 0.25 -- Maximum one-way latency offset allowed (seconds)
SharedMath.PING_BUFFER = 0.30          -- Server batch processing delay post-rotation (seconds)
SharedMath.JITTER_TOLERANCE = 0.15     -- Permissible timing variance window (seconds)
SharedMath.MAX_MATCH_ROTATIONS = 25    -- Hard cap on match length

-- Action Weight Matrix
SharedMath.SCORE_PERFECT = 30
SharedMath.SCORE_GOOD = 12
SharedMath.SCORE_MISS = -20
SharedMath.SCORE_SKIP = -20            -- Hesitation penalty for zero input (equal to miss)

-- Fixed Target Zone Arc Widths (Degrees)
SharedMath.ZONE_WIDTH_GOOD = 60.0      -- 200ms time window at base speed
SharedMath.ZONE_WIDTH_PERFECT = 20.0   -- 66.7ms time window at base speed

-- Deterministically derives target angle (0-359) for any rotation ID via stateless PRNG
function SharedMath.GetTargetAngle(masterSeed: number, rotationId: number): number
    local rng = Random.new(masterSeed + rotationId)
    return rng:NextInteger(0, 359)
end

-- Calculates shortest angular distance between two 0-360 degree headings (returns 0-180)
function SharedMath.GetShortestAngularDistance(angle1: number, angle2: number): number
    local diff = math.abs(angle1 - angle2) % 360
    return math.min(diff, 360 - diff)
end

-- Reconstructs continuous needle angle from absolute timeline (modulo handles negative bounds)
function SharedMath.GetNeedleAngle(currentTime: number, startTime: number): number
    local elapsed = math.max(0, currentTime - startTime)
    return (elapsed * SharedMath.NEEDLE_SPEED) % 360
end

return SharedMath
```

---

## 5. Implementation Task 2: Rojo Manifest (`default.project.json`)

Declaratively constructs the entire DataModel — physical table, seats, dial GUI (container-frame rotation fix, mobile aspect-ratio constraint, countdown label), momentum bar, end-match banner, sound, and RemoteEvents. No command-bar script or boot-time instance creation is needed.

```json
{
  "name": "ArmWrestlingMiniGame",
  "tree": {
    "$className": "DataModel",
    "ReplicatedStorage": {
      "SharedMath": {
        "$path": "src/ReplicatedStorage/SharedMath.lua"
      },
      "WrestleVisuals": {
        "$path": "src/ReplicatedStorage/WrestleVisuals.lua"
      },
      "Remotes": {
        "$className": "Folder",
        "SubmitClick": {
          "$className": "RemoteEvent"
        },
        "SyncMatchStart": {
          "$className": "RemoteEvent"
        },
        "SyncMomentum": {
          "$className": "RemoteEvent"
        },
        "SyncMatchEnd": {
          "$className": "RemoteEvent"
        }
      }
    },
    "ServerScriptService": {
      "ServerInit": {
        "$path": "src/ServerScriptService/ServerInit.server.lua"
      },
      "MatchManager": {
        "$path": "src/ServerScriptService/MatchManager.lua"
      },
      "SeatManager": {
        "$path": "src/ServerScriptService/SeatManager.lua"
      }
    },
    "Workspace": {
      "$properties": {
        "FilteringEnabled": true
      },
      "Baseplate": {
        "$className": "Part",
        "$properties": {
          "Anchored": true,
          "Locked": true,
          "Color": [
            0.38823,
            0.37254,
            0.38823
          ],
          "Position": [
            0,
            -10,
            0
          ],
          "Size": [
            512,
            20,
            512
          ]
        }
      },
      "WrestleTable": {
        "$className": "Model",
        "TableTop": {
          "$className": "Part",
          "$properties": {
            "Anchored": true,
            "Size": [
              6,
              3,
              4
            ],
            "Position": [
              0,
              1.5,
              0
            ]
          }
        },
        "ArmJoint": {
          "$className": "Part",
          "$properties": {
            "Anchored": true,
            "Size": [
              1,
              2,
              1
            ],
            "Position": [
              0,
              4,
              0
            ],
            "Color": [
              0.784,
              0.588,
              0.392
            ]
          }
        },
        "Seat_Player1": {
          "$className": "Seat",
          "$properties": {
            "Anchored": true,
            "CanTouch": false,
            "Position": [
              -2.5,
              2,
              0
            ]
          },
          "ProximityPrompt": {
            "$className": "ProximityPrompt",
            "$properties": {
              "ObjectText": "Arm Wrestling Table",
              "ActionText": "Sit Player 1",
              "RequiresLineOfSight": false,
              "HoldDuration": 0
            }
          }
        },
        "Seat_Player2": {
          "$className": "Seat",
          "$properties": {
            "Anchored": true,
            "CanTouch": false,
            "Position": [
              2.5,
              2,
              0
            ]
          },
          "ProximityPrompt": {
            "$className": "ProximityPrompt",
            "$properties": {
              "ObjectText": "Arm Wrestling Table",
              "ActionText": "Sit Player 2",
              "RequiresLineOfSight": false,
              "HoldDuration": 0
            }
          }
        }
      }
    },
    "Lighting": {
      "$properties": {
        "Ambient": [
          0,
          0,
          0
        ],
        "Brightness": 2,
        "GlobalShadows": true,
        "Outlines": false,
        "Technology": "Voxel"
      }
    },
    "SoundService": {
      "$properties": {
        "RespectFilteringEnabled": true
      },
      "ClickSound": {
        "$className": "Sound",
        "$properties": {
          "SoundId": "rbxassetid://9114223177",
          "Volume": 0.5
        }
      }
    },
    "StarterGui": {
      "ArmWrestleGui": {
        "$className": "ScreenGui",
        "$properties": {
          "ResetOnSpawn": false,
          "ZIndexBehavior": "Sibling"
        },
        "DialController": {
          "$path": "src/StarterGui/ArmWrestleGui/DialController.client.lua"
        },
        "MomentumBarContainer": {
          "$className": "Frame",
          "$properties": {
            "Size": {
              "UDim2": [
                [
                  0,
                  400
                ],
                [
                  0,
                  24
                ]
              ]
            },
            "AnchorPoint": [
              0.5,
              0
            ],
            "Position": {
              "UDim2": [
                [
                  0.5,
                  0
                ],
                [
                  0.85,
                  0
                ]
              ]
            },
            "BackgroundColor3": [
              0.117,
              0.117,
              0.137
            ],
            "Visible": false
          },
          "UICorner": {
            "$className": "UICorner",
            "$properties": {
              "CornerRadius": {
                "UDim": [
                  0.5,
                  0
                ]
              }
            }
          },
          "MomentumBarFill": {
            "$className": "Frame",
            "$properties": {
              "Size": {
                "UDim2": [
                  [
                    0.5,
                    0
                  ],
                  [
                    1,
                    0
                  ]
                ]
              },
              "BackgroundColor3": [
                1,
                1,
                1
              ],
              "BorderSizePixel": 0
            },
            "UICorner": {
              "$className": "UICorner",
              "$properties": {
                "CornerRadius": {
                  "UDim": [
                    0.5,
                    0
                  ]
                }
              }
            }
          }
        },
        "EndMatchBanner": {
          "$className": "TextLabel",
          "$properties": {
            "Size": {
              "UDim2": [
                [
                  1,
                  0
                ],
                [
                  0,
                  100
                ]
              ]
            },
            "AnchorPoint": [
              0.5,
              0.5
            ],
            "Position": {
              "UDim2": [
                [
                  0.5,
                  0
                ],
                [
                  0.3,
                  0
                ]
              ]
            },
            "BackgroundTransparency": 1,
            "TextScaled": true,
            "TextColor3": [
              1,
              1,
              1
            ],
            "Text": "",
            "Visible": false,
            "ZIndex": 20
          }
        },
        "DialFrame": {
          "$className": "Frame",
          "$properties": {
            "Size": {
              "UDim2": [
                [
                  0,
                  240
                ],
                [
                  0,
                  240
                ]
              ]
            },
            "AnchorPoint": [
              0.5,
              0.5
            ],
            "Position": {
              "UDim2": [
                [
                  0.5,
                  0
                ],
                [
                  0.5,
                  0
                ]
              ]
            },
            "BackgroundColor3": [
              0.117,
              0.117,
              0.137
            ],
            "Visible": false
          },
          "UIAspectRatioConstraint": {
            "$className": "UIAspectRatioConstraint",
            "$properties": {
              "AspectRatio": 1,
              "AspectType": "FitWithinMaxSize",
              "DominantAxis": "Width"
            }
          },
          "UICorner": {
            "$className": "UICorner",
            "$properties": {
              "CornerRadius": {
                "UDim": [
                  0.5,
                  0
                ]
              }
            }
          },
          "CountdownLabel": {
            "$className": "TextLabel",
            "$properties": {
              "Size": {
                "UDim2": [
                  [
                    1,
                    0
                  ],
                  [
                    1,
                    0
                  ]
                ]
              },
              "BackgroundTransparency": 1,
              "TextScaled": true,
              "TextColor3": [
                1,
                1,
                1
              ],
              "Text": "",
              "ZIndex": 10
            }
          },
          "ZoneGood": {
            "$className": "Frame",
            "$properties": {
              "Size": {
                "UDim2": [
                  [
                    1,
                    0
                  ],
                  [
                    1,
                    0
                  ]
                ]
              },
              "AnchorPoint": [
                0.5,
                0.5
              ],
              "Position": {
                "UDim2": [
                  [
                    0.5,
                    0
                  ],
                  [
                    0.5,
                    0
                  ]
                ]
              },
              "BackgroundTransparency": 1
            },
            "ZoneGoodArc": {
              "$className": "Frame",
              "$properties": {
                "Size": {
                  "UDim2": [
                    [
                      0,
                      48
                    ],
                    [
                      0.45,
                      0
                    ]
                  ]
                },
                "AnchorPoint": [
                  0.5,
                  0
                ],
                "Position": {
                  "UDim2": [
                    [
                      0.5,
                      0
                    ],
                    [
                      0.05,
                      0
                    ]
                  ]
                },
                "BackgroundColor3": [
                  0.313,
                  0.784,
                  0.47
                ],
                "BorderSizePixel": 0
              }
            }
          },
          "ZonePerfect": {
            "$className": "Frame",
            "$properties": {
              "Size": {
                "UDim2": [
                  [
                    1,
                    0
                  ],
                  [
                    1,
                    0
                  ]
                ]
              },
              "AnchorPoint": [
                0.5,
                0.5
              ],
              "Position": {
                "UDim2": [
                  [
                    0.5,
                    0
                  ],
                  [
                    0.5,
                    0
                  ]
                ]
              },
              "BackgroundTransparency": 1
            },
            "ZonePerfectArc": {
              "$className": "Frame",
              "$properties": {
                "Size": {
                  "UDim2": [
                    [
                      0,
                      16
                    ],
                    [
                      0.45,
                      0
                    ]
                  ]
                },
                "AnchorPoint": [
                  0.5,
                  0
                ],
                "Position": {
                  "UDim2": [
                    [
                      0.5,
                      0
                    ],
                    [
                      0.05,
                      0
                    ]
                  ]
                },
                "BackgroundColor3": [
                  1,
                  0.843,
                  0
                ],
                "BorderSizePixel": 0
              }
            }
          },
          "NeedleHolder": {
            "$className": "Frame",
            "$properties": {
              "Size": {
                "UDim2": [
                  [
                    1,
                    0
                  ],
                  [
                    1,
                    0
                  ]
                ]
              },
              "AnchorPoint": [
                0.5,
                0.5
              ],
              "Position": {
                "UDim2": [
                  [
                    0.5,
                    0
                  ],
                  [
                    0.5,
                    0
                  ]
                ]
              },
              "BackgroundTransparency": 1
            },
            "Needle": {
              "$className": "Frame",
              "$properties": {
                "Size": {
                  "UDim2": [
                    [
                      0,
                      4
                    ],
                    [
                      0.45,
                      0
                    ]
                  ]
                },
                "AnchorPoint": [
                  0.5,
                  0
                ],
                "Position": {
                  "UDim2": [
                    [
                      0.5,
                      0
                    ],
                    [
                      0.05,
                      0
                    ]
                  ]
                },
                "BackgroundColor3": [
                  1,
                  1,
                  1
                ],
                "BorderSizePixel": 0,
                "ZIndex": 5
              }
            }
          }
        }
      }
    }
  }
}
```

---

## 6. Implementation Task 3: Server Initialization Script (`ServerInit.server.lua`)

```lua
-- Path: src/ServerScriptService/ServerInit.server.lua
-- ClassName: Script
-- RunContext: Legacy

local ServerScriptService = game:GetService("ServerScriptService")
local SeatManager = require(ServerScriptService:WaitForChild("SeatManager"))

SeatManager.Init()
```

---

## 7. Implementation Task 4: Visuals Module (`WrestleVisuals.lua`)

```lua
-- Path: src/ReplicatedStorage/WrestleVisuals.lua
-- ClassName: ModuleScript

local TweenService = game:GetService("TweenService")
local WrestleVisuals = {}

local TWEEN_INFO = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local baseCFrames: {[BasePart]: CFrame} = {}

function WrestleVisuals.ApplyMomentumTilt(armJointPart: BasePart?, momentum: number)
    if not armJointPart then return end

    if not baseCFrames[armJointPart] then
        baseCFrames[armJointPart] = armJointPart.CFrame
    end

    local baseCFrame = baseCFrames[armJointPart]
    local targetDegrees = math.clamp((momentum / 100) * 45, -45, 45)
    local targetCFrame = baseCFrame * CFrame.Angles(0, 0, math.rad(targetDegrees))

    TweenService:Create(armJointPart, TWEEN_INFO, {CFrame = targetCFrame}):Play()
end

function WrestleVisuals.ResetTilt(armJointPart: BasePart?)
    if not armJointPart then return end

    if not baseCFrames[armJointPart] then
        baseCFrames[armJointPart] = armJointPart.CFrame
    end

    TweenService:Create(armJointPart, TWEEN_INFO, {CFrame = baseCFrames[armJointPart]}):Play()
end

return WrestleVisuals
```

---

## 8. Implementation Task 5: Server Netcode Module (`MatchManager.lua`)

The authoritative match loop. The server never trusts client-reported angles or hit results — it only accepts a `rotationId` from the client and independently reconstructs everything else: the target angle (from the shared seed), the needle angle (from absolute server time, latency-adjusted), and therefore the score. See Section 2 for why `estimatedClickTime` is fed into `GetNeedleAngle` unclamped — this is the single most load-bearing correctness detail in this module.

```lua
-- Path: src/ServerScriptService/MatchManager.lua
-- ClassName: ModuleScript

local MatchManager = {}

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local SharedMath = require(ReplicatedStorage:WaitForChild("SharedMath"))

-- Debug-only: lets `p2` be omitted so one real player can solo-test against a
-- scripted opponent instead of needing a second Studio client every iteration.
-- The bot never touches EvaluateClickScore/GetNeedleAngle/GetTargetAngle at all --
-- it rolls a weighted outcome directly, so none of the real scoring math is
-- exercised by bot mode and there is zero risk of the bot silently masking a real
-- timing bug.
--
-- BOT_USER_ID is sent as p2Id in SyncMatchStart purely as inert placeholder data --
-- clients are told isBotMatch/isBotWinner explicitly (see SyncMatchStart/SyncMatchEnd
-- below) and never compare a UserId against this constant to decide anything. That is
-- deliberate: Roblox Studio's local-server multiplayer test tool assigns real test
-- clients negative UserIds (-1, -2, -3, ...), so a negative sentinel checked by
-- equality WOULD eventually collide with a real (test) player's actual UserId. Do not
-- reintroduce an `== BOT_USER_ID` check anywhere -- that is exactly the bug this
-- constant's value used to cause.
local BOT_USER_ID = -1
local BOT_SCORE_WEIGHTS = {
    { score = SharedMath.SCORE_PERFECT, weight = 30 },
    { score = SharedMath.SCORE_GOOD, weight = 40 },
    { score = SharedMath.SCORE_MISS, weight = 20 },
    { score = SharedMath.SCORE_SKIP, weight = 10 },
}

local function BotDecideScore(): number
    local totalWeight = 0
    for _, entry in ipairs(BOT_SCORE_WEIGHTS) do
        totalWeight += entry.weight
    end
    local roll = math.random(1, totalWeight)
    local cumulative = 0
    for _, entry in ipairs(BOT_SCORE_WEIGHTS) do
        cumulative += entry.weight
        if roll <= cumulative then
            return entry.score
        end
    end
    return SharedMath.SCORE_SKIP
end

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local SubmitClick = Remotes:WaitForChild("SubmitClick") :: RemoteEvent
local SyncMatchStart = Remotes:WaitForChild("SyncMatchStart") :: RemoteEvent
local SyncMomentum = Remotes:WaitForChild("SyncMomentum") :: RemoteEvent
local SyncMatchEnd = Remotes:WaitForChild("SyncMatchEnd") :: RemoteEvent

local MatchStartTime = 0
local MasterSeed = 0
local CurrentRotationId = 0
local MatchMomentum = 0
local TurnQueue: { [number]: { [number]: number } } = {}
local ActivePlayer1: Player? = nil
local ActivePlayer2: Player? = nil
local IsMatchRunning = false
-- Guards the module-level state above from a dying RunMatch coroutine (still in its
-- post-loop tail: computing the winner, firing SyncMatchEnd, then a 2s wait) writing
-- over a NEWER match's state. SeatManager can re-enable the seat and start a new
-- RunMatch as little as 0.5s after a fault-abort, well before that tail finishes.
-- Every point after the loop where this coroutine is about to touch shared state or
-- fire a network event re-checks its own token against the current one first.
local CurrentMatchToken = 0

local function EvaluateClickScore(player: Player, rotationId: number, recvTime: number): number
    local rawPing = player:GetNetworkPing()
    local oneWayLatency = math.clamp(rawPing / 2, 0, SharedMath.MAX_PING_COMPENSATION)
    local estimatedClickTime = recvTime - oneWayLatency

    local targetAngle = SharedMath.GetTargetAngle(MasterSeed, rotationId)
    local needleAngle = SharedMath.GetNeedleAngle(estimatedClickTime, MatchStartTime)
    local angularDistance = SharedMath.GetShortestAngularDistance(needleAngle, targetAngle)

    if angularDistance <= (SharedMath.ZONE_WIDTH_PERFECT / 2) then
        return SharedMath.SCORE_PERFECT
    elseif angularDistance <= (SharedMath.ZONE_WIDTH_GOOD / 2) then
        return SharedMath.SCORE_GOOD
    else
        return SharedMath.SCORE_MISS
    end
end

SubmitClick.OnServerEvent:Connect(function(player: Player, rotationId: any)
    if not IsMatchRunning then
        return
    end
    if player ~= ActivePlayer1 and player ~= ActivePlayer2 then
        return
    end

    if typeof(rotationId) ~= "number" or rotationId ~= math.floor(rotationId) or rotationId < 1 then
        return
    end

    if rotationId < CurrentRotationId or rotationId > CurrentRotationId + 1 then
        return
    end

    local rotStartTime = MatchStartTime + ((rotationId - 1) * SharedMath.ROTATION_DURATION)
    local rotEndTime = rotStartTime + SharedMath.ROTATION_DURATION
    local recvTime = Workspace:GetServerTimeNow()

    if recvTime < (rotStartTime - SharedMath.JITTER_TOLERANCE) or recvTime > (rotEndTime + SharedMath.PING_BUFFER) then
        return
    end

    TurnQueue[rotationId] = TurnQueue[rotationId] or {}
    if TurnQueue[rotationId][player.UserId] ~= nil then
        return
    end

    TurnQueue[rotationId][player.UserId] = EvaluateClickScore(player, rotationId, recvTime)
end)

function MatchManager.AbortMatch()
    IsMatchRunning = false
end

function MatchManager.RunMatch(p1: Player, p2: Player?, tablePos: Vector3)
    assert(p2 ~= nil or RunService:IsStudio(), "MatchManager: bot mode (p2 = nil) is Studio-only")
    local isBotMatch = p2 == nil

    CurrentMatchToken += 1
    local myToken = CurrentMatchToken

    ActivePlayer1 = p1
    ActivePlayer2 = p2
    MatchMomentum = 0
    CurrentRotationId = 1
    MasterSeed = Random.new():NextInteger(1, 1000000)
    TurnQueue = {}
    IsMatchRunning = true

    MatchStartTime = Workspace:GetServerTimeNow() + 3.0
    local p2UserId = if isBotMatch then BOT_USER_ID else (p2 :: Player).UserId
    SyncMatchStart:FireAllClients(MatchStartTime, MasterSeed, p1.UserId, p2UserId, isBotMatch, tablePos)
    task.wait(3.0)

    while IsMatchRunning and myToken == CurrentMatchToken do
        local rotEndTime = MatchStartTime + (CurrentRotationId * SharedMath.ROTATION_DURATION)
        local timeUntilBatch = (rotEndTime + SharedMath.PING_BUFFER) - Workspace:GetServerTimeNow()

        if timeUntilBatch > 0 then
            task.wait(timeUntilBatch)
        end

        if not IsMatchRunning or myToken ~= CurrentMatchToken then
            break
        end

        local queue = TurnQueue[CurrentRotationId] or {}
        local p1Score = queue[p1.UserId] or SharedMath.SCORE_SKIP
        local p2Score = if isBotMatch then BotDecideScore() else (queue[(p2 :: Player).UserId] or SharedMath.SCORE_SKIP)

        local deltaM = p1Score - p2Score
        MatchMomentum = math.clamp(MatchMomentum + deltaM, SharedMath.MIN_MOMENTUM, SharedMath.MAX_MOMENTUM)

        SyncMomentum:FireAllClients(MatchMomentum)
        TurnQueue[CurrentRotationId] = nil

        if
            math.abs(MatchMomentum) >= SharedMath.MAX_MOMENTUM
            or CurrentRotationId >= SharedMath.MAX_MATCH_ROTATIONS
        then
            break
        end
        CurrentRotationId += 1
    end

    -- A newer RunMatch call has already taken over the shared state -- abandon this
    -- coroutine's tail silently rather than firing a stale SyncMatchEnd or clobbering
    -- the new match's data.
    if myToken ~= CurrentMatchToken then
        return
    end

    -- winnerId is either a real UserId or 0 (draw / bot win) -- never BOT_USER_ID.
    -- isBotWinner is the sole signal for "the bot won"; clients must check it before
    -- ever comparing winnerId to their own UserId (see the module-level comment above
    -- on why an equality check against BOT_USER_ID is unsafe).
    local winnerId = 0
    local isBotWinner = false
    if MatchMomentum > 0 then
        winnerId = p1.UserId
    elseif MatchMomentum < 0 then
        if isBotMatch then
            isBotWinner = true
        else
            winnerId = (p2 :: Player).UserId
        end
    end

    SyncMatchEnd:FireAllClients(winnerId, isBotWinner)
    task.wait(2.0) -- Allow time for the end-match banner to render before unseating

    if myToken ~= CurrentMatchToken then
        return
    end -- re-check: a new match could have started during the 2s wait

    IsMatchRunning = false
    ActivePlayer1 = nil
    ActivePlayer2 = nil
    TurnQueue = {}
end

return MatchManager
```

---

## 9. Implementation Task 6: Seat Manager (`SeatManager.lua`)

Handles the ProximityPrompt seating flow, locks player controls for the duration of a match, and guarantees cleanup even if a player disconnects, dies, un-sits unexpectedly, or their character is removed mid-match.

```lua
-- Path: src/ServerScriptService/SeatManager.lua
-- ClassName: ModuleScript

local SeatManager = {}

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local MatchManager = require(ServerScriptService:WaitForChild("MatchManager"))

-- Debug-only: if only one real player is seated and the second seat stays empty for
-- this long, auto-start a bot match (Studio only -- see MatchManager's own Studio
-- guard on RunMatch's p2 = nil path, which this relies on as the real safety net).
local BOT_FILL_DELAY = 3.0
local BotFillScheduled = false

local WrestleTable = Workspace:WaitForChild("WrestleTable")
local SeatP1 = WrestleTable:WaitForChild("Seat_Player1") :: Seat
local SeatP2 = WrestleTable:WaitForChild("Seat_Player2") :: Seat
local PromptP1 = SeatP1:WaitForChild("ProximityPrompt") :: ProximityPrompt
local PromptP2 = SeatP2:WaitForChild("ProximityPrompt") :: ProximityPrompt

-- CanTouch=false alone does not suppress Roblox's built-in auto-sit-on-touch --
-- confirmed against Roblox's own Seat docs ("when a character touches an ENABLED
-- Seat...") and a devforum report that Seat:Sit() (used below, via the ProximityPrompt
-- flow) still works normally even while Disabled. Set once, permanently: this project
-- never wants touch-to-sit, only the scripted ProximityPrompt -> Seat:Sit() path.
SeatP1.CanTouch = false
SeatP2.CanTouch = false
SeatP1.Disabled = true
SeatP2.Disabled = true

local MatchActive = false
local matchConnections: { RBXScriptConnection } = {}

local function SetPlayerControlsLocked(player: Player?, lock: boolean)
    if not player or not player.Character then
        return
    end
    local char = player.Character
    local humanoid = char:FindFirstChildOfClass("Humanoid")

    if humanoid then
        humanoid.WalkSpeed = lock and 0 or 16
        humanoid.JumpPower = lock and 0 or 50
        humanoid.JumpHeight = lock and 0 or 7.2
        humanoid.AutoRotate = not lock
        humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, not lock)
    end
end

local function DisconnectMatchListeners()
    for _, conn in ipairs(matchConnections) do
        conn:Disconnect()
    end
    table.clear(matchConnections)
end

local function CleanupMatch(p1: Player?, p2: Player?)
    MatchActive = false
    DisconnectMatchListeners()

    SetPlayerControlsLocked(p1, false)
    SetPlayerControlsLocked(p2, false)

    if p1 and p1.Character then
        local h1 = p1.Character:FindFirstChildOfClass("Humanoid")
        if h1 then
            h1.Sit = false
        end
    end
    if p2 and p2.Character then
        local h2 = p2.Character:FindFirstChildOfClass("Humanoid")
        if h2 then
            h2.Sit = false
        end
    end

    task.wait(0.5)
    PromptP1.Enabled = true
    PromptP2.Enabled = true
end

local function AttachLifecycleGuards(p1: Player, p2: Player?)
    local function onFault()
        if MatchActive then
            MatchManager.AbortMatch()
            CleanupMatch(p1, p2)
        end
    end

    table.insert(
        matchConnections,
        Players.PlayerRemoving:Connect(function(player)
            if player == p1 or player == p2 then
                onFault()
            end
        end)
    )

    -- Catch un-sitting faults mid-match
    table.insert(
        matchConnections,
        SeatP1:GetPropertyChangedSignal("Occupant"):Connect(function()
            if MatchActive and SeatP1.Occupant == nil then
                onFault()
            end
        end)
    )
    table.insert(
        matchConnections,
        SeatP2:GetPropertyChangedSignal("Occupant"):Connect(function()
            if MatchActive and SeatP2.Occupant == nil then
                onFault()
            end
        end)
    )

    for _, player in ipairs({ p1, p2 }) do
        if player.Character then
            local hum = player.Character:FindFirstChildOfClass("Humanoid")
            if hum then
                table.insert(matchConnections, hum.Died:Connect(onFault))
            end
            table.insert(
                matchConnections,
                player.Character.AncestryChanged:Connect(function(_, parent)
                    if not parent then
                        onFault()
                    end
                end)
            )
        end
        table.insert(matchConnections, player.CharacterRemoving:Connect(onFault))
    end
end

local function HandlePromptTrigger(seat: Seat, player: Player)
    if MatchActive or seat.Occupant ~= nil then
        return
    end
    local char = player.Character
    if not char then
        return
    end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if hum and hum.Health > 0 and not hum.Sit then
        seat:Sit(hum)
    end
end

-- Debug-only: starts a match with p1 alone against MatchManager's scripted bot.
-- Re-validates every condition fresh (nothing assumed from when the delay was
-- scheduled) since 3 seconds is enough time for a real second player to have sat
-- down, or for the match to have started/ended through some other path already.
local function TryStartBotMatch(p1: Player)
    if not RunService:IsStudio() then
        return
    end
    if MatchActive then
        return
    end
    if SeatP2.Occupant ~= nil then
        return
    end
    local hum1 = SeatP1.Occupant
    if not hum1 or Players:GetPlayerFromCharacter(hum1.Parent) ~= p1 then
        return
    end

    MatchActive = true

    PromptP1.Enabled = false
    PromptP2.Enabled = false

    SetPlayerControlsLocked(p1, true)
    AttachLifecycleGuards(p1, nil)

    local tableTop = WrestleTable:FindFirstChild("TableTop") :: BasePart?
    local tablePos = tableTop and tableTop.Position or Vector3.new(0, 3.5, 0)

    task.spawn(function()
        MatchManager.RunMatch(p1, nil, tablePos)
        if MatchActive then
            CleanupMatch(p1, nil)
        end
    end)
end

local function CheckSeatOccupancy()
    if MatchActive then
        return
    end
    local hum1 = SeatP1.Occupant
    local hum2 = SeatP2.Occupant
    if hum1 and hum2 then
        local p1 = Players:GetPlayerFromCharacter(hum1.Parent)
        local p2 = Players:GetPlayerFromCharacter(hum2.Parent)
        if p1 and p2 and p1 ~= p2 and p1.Parent == Players and p2.Parent == Players then
            MatchActive = true

            PromptP1.Enabled = false
            PromptP2.Enabled = false

            SetPlayerControlsLocked(p1, true)
            SetPlayerControlsLocked(p2, true)
            AttachLifecycleGuards(p1, p2)

            local tableTop = WrestleTable:FindFirstChild("TableTop") :: BasePart?
            local tablePos = tableTop and tableTop.Position or Vector3.new(0, 3.5, 0)

            task.spawn(function()
                MatchManager.RunMatch(p1, p2, tablePos)
                if MatchActive then
                    CleanupMatch(p1, p2)
                end
            end)
        end
        return
    end

    if RunService:IsStudio() and hum1 and not hum2 and not BotFillScheduled then
        local p1 = Players:GetPlayerFromCharacter(hum1.Parent)
        if p1 then
            BotFillScheduled = true
            task.delay(BOT_FILL_DELAY, function()
                BotFillScheduled = false
                TryStartBotMatch(p1)
            end)
        end
    elseif not hum1 then
        BotFillScheduled = false
    end
end

function SeatManager.Init()
    PromptP1.Triggered:Connect(function(player)
        HandlePromptTrigger(SeatP1, player)
    end)
    PromptP2.Triggered:Connect(function(player)
        HandlePromptTrigger(SeatP2, player)
    end)
    SeatP1:GetPropertyChangedSignal("Occupant"):Connect(CheckSeatOccupancy)
    SeatP2:GetPropertyChangedSignal("Occupant"):Connect(CheckSeatOccupancy)
end

return SeatManager
```

---

## 10. Implementation Task 7: Client UI Controller (`DialController.client.lua`)

Renders the dial, the pre-match countdown, the live momentum bar, and the end-match banner, and captures input. The client is intentionally "dumb": it never decides who won a hit — it renders a best-effort local guess for instant color feedback, but the score that actually counts is computed independently by the server in `MatchManager.lua`.

```lua
-- Path: src/StarterGui/ArmWrestleGui/DialController.client.lua
-- ClassName: LocalScript

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local SharedMath = require(ReplicatedStorage:WaitForChild("SharedMath"))
local WrestleVisuals = require(ReplicatedStorage:WaitForChild("WrestleVisuals"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local SubmitClick = Remotes:WaitForChild("SubmitClick") :: RemoteEvent
local SyncMatchStart = Remotes:WaitForChild("SyncMatchStart") :: RemoteEvent
local SyncMomentum = Remotes:WaitForChild("SyncMomentum") :: RemoteEvent
local SyncMatchEnd = Remotes:WaitForChild("SyncMatchEnd") :: RemoteEvent

local LocalPlayer = Players.LocalPlayer
local Camera = Workspace.CurrentCamera
local Gui = script.Parent :: ScreenGui
local DialFrame = Gui:WaitForChild("DialFrame") :: Frame
local ZoneGood = DialFrame:WaitForChild("ZoneGood") :: Frame
local ZonePerfect = DialFrame:WaitForChild("ZonePerfect") :: Frame
local NeedleHolder = DialFrame:WaitForChild("NeedleHolder") :: Frame
local Needle = NeedleHolder:WaitForChild("Needle") :: Frame
local CountdownLabel = DialFrame:WaitForChild("CountdownLabel") :: TextLabel
local MomentumBarContainer = Gui:WaitForChild("MomentumBarContainer") :: Frame
local MomentumBarFill = MomentumBarContainer:WaitForChild("MomentumBarFill") :: Frame
local EndMatchBanner = Gui:WaitForChild("EndMatchBanner") :: TextLabel

local MatchActive = false
local StartTime = 0
local MasterSeed = 0
local ActiveRenderRotationId = 0
local HasClickedThisRotation = false
local LocalPlayerRole = 0

local ACTION_BLOCK_JUMP = "ArmWrestleBlockJump"

local function UpdateZoneVisuals(rotationId: number)
    local targetAngle = SharedMath.GetTargetAngle(MasterSeed, rotationId)
    ZoneGood.Rotation = targetAngle
    ZonePerfect.Rotation = targetAngle
end

RunService.RenderStepped:Connect(function()
    if not MatchActive or StartTime == 0 then
        return
    end
    local now = Workspace:GetServerTimeNow()

    if now < StartTime then
        NeedleHolder.Rotation = 0
        CountdownLabel.Text = tostring(math.max(1, math.ceil(StartTime - now)))
        return
    else
        if CountdownLabel.Text ~= "" and CountdownLabel.Text ~= "GO!" then
            CountdownLabel.Text = "GO!"
            task.delay(0.5, function()
                if MatchActive then
                    CountdownLabel.Text = ""
                end
            end)
        end
    end

    local currentRotationId = math.max(1, math.floor((now - StartTime) / SharedMath.ROTATION_DURATION) + 1)

    if currentRotationId ~= ActiveRenderRotationId then
        ActiveRenderRotationId = currentRotationId
        HasClickedThisRotation = false
        Needle.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
        UpdateZoneVisuals(currentRotationId)
    end

    NeedleHolder.Rotation = SharedMath.GetNeedleAngle(now, StartTime)
end)

local function ProcessClickInput()
    if not MatchActive or HasClickedThisRotation or not DialFrame.Visible then
        return
    end

    local now = Workspace:GetServerTimeNow()
    if now < StartTime then
        return
    end

    HasClickedThisRotation = true

    local clickRotId = math.floor((now - StartTime) / SharedMath.ROTATION_DURATION) + 1
    local currentNeedle = SharedMath.GetNeedleAngle(now, StartTime)
    local targetAngle = SharedMath.GetTargetAngle(MasterSeed, clickRotId)
    local angularDist = SharedMath.GetShortestAngularDistance(currentNeedle, targetAngle)

    local clickSound = SoundService:FindFirstChild("ClickSound") :: Sound?

    if angularDist <= (SharedMath.ZONE_WIDTH_PERFECT / 2) then
        Needle.BackgroundColor3 = Color3.fromRGB(255, 215, 0)
        if clickSound then
            pcall(function()
                clickSound:Play()
            end)
        end
    elseif angularDist <= (SharedMath.ZONE_WIDTH_GOOD / 2) then
        Needle.BackgroundColor3 = Color3.fromRGB(80, 200, 120)
        if clickSound then
            pcall(function()
                clickSound:Play()
            end)
        end
    else
        Needle.BackgroundColor3 = Color3.fromRGB(231, 76, 60)
        if clickSound then
            pcall(function()
                clickSound:Play()
            end)
        end
    end

    SubmitClick:FireServer(clickRotId)
end

local function HandleJumpInput(_actionName: string, inputState: Enum.UserInputState, _inputObject: InputObject)
    if inputState == Enum.UserInputState.Begin then
        ProcessClickInput()
    end
    -- Unconditionally sink all input states (Begin/End/Cancel) so Spacebar release does not trigger engine jump/unseat
    return Enum.ContextActionResult.Sink
end

local function OnInputBegan(input: InputObject, processed: boolean)
    if processed or not MatchActive then
        return
    end
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        ProcessClickInput()
    end
end

UserInputService.InputBegan:Connect(OnInputBegan)

SyncMatchStart.OnClientEvent:Connect(
    function(startTime: number, seed: number, p1Id: number, p2Id: number, isBotMatch: boolean, tablePosition: Vector3)
        StartTime = startTime
        MasterSeed = seed
        ActiveRenderRotationId = 0
        HasClickedThisRotation = false
        MatchActive = true

        -- p2Id is inert placeholder data when isBotMatch is true (see MatchManager's
        -- BOT_USER_ID comment) -- never compare against it in that case. A bystander
        -- player's real UserId (e.g. a Studio local-server test client) could
        -- otherwise coincidentally match the bot's placeholder ID and hijack their
        -- screen with this match's UI.
        if LocalPlayer.UserId == p1Id then
            LocalPlayerRole = 1
        elseif not isBotMatch and LocalPlayer.UserId == p2Id then
            LocalPlayerRole = 2
        else
            LocalPlayerRole = 0
        end

        local wrestleTable = Workspace:FindFirstChild("WrestleTable")
        if wrestleTable then
            local armJoint = wrestleTable:FindFirstChild("ArmJoint") :: BasePart?
            WrestleVisuals.ResetTilt(armJoint)
        end

        if LocalPlayerRole > 0 then
            DialFrame.Visible = true
            MomentumBarContainer.Visible = true
            MomentumBarFill.Size = UDim2.fromScale(0.5, 1)
            MomentumBarFill.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
            EndMatchBanner.Visible = false
            CountdownLabel.Text = ""

            Camera.CameraType = Enum.CameraType.Scriptable
            Camera.CFrame = CFrame.lookAt(tablePosition + Vector3.new(0, 4, 6), tablePosition)

            ContextActionService:BindActionAtPriority(
                ACTION_BLOCK_JUMP,
                HandleJumpInput,
                false,
                Enum.ContextActionPriority.High.Value,
                Enum.KeyCode.Space,
                Enum.KeyCode.ButtonA
            )
        end
    end
)

SyncMomentum.OnClientEvent:Connect(function(newMomentum: number)
    local wrestleTable = Workspace:FindFirstChild("WrestleTable")
    if wrestleTable then
        local armJoint = wrestleTable:FindFirstChild("ArmJoint") :: BasePart?
        WrestleVisuals.ApplyMomentumTilt(armJoint, newMomentum)
    end

    if MomentumBarFill then
        local fillRatio = 0.5 + (newMomentum / (SharedMath.MAX_MOMENTUM * 2))
        MomentumBarFill.Size = UDim2.fromScale(math.clamp(fillRatio, 0, 1), 1)

        local myAdvantage = 0
        if LocalPlayerRole == 1 then
            myAdvantage = newMomentum
        elseif LocalPlayerRole == 2 then
            myAdvantage = -newMomentum
        end

        if myAdvantage > 0 then
            MomentumBarFill.BackgroundColor3 = Color3.fromRGB(80, 200, 120)
        elseif myAdvantage < 0 then
            MomentumBarFill.BackgroundColor3 = Color3.fromRGB(231, 76, 60)
        else
            MomentumBarFill.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
        end
    end
end)

SyncMatchEnd.OnClientEvent:Connect(function(winnerId: number, isBotWinner: boolean)
    MatchActive = false
    DialFrame.Visible = false
    MomentumBarContainer.Visible = false

    -- SyncMatchEnd:FireAllClients fires for every connected player, not just the two
    -- who sat at this table -- gate the banner the same way SyncMatchStart gates the
    -- dial, or every player on the server sees every match's result banner.
    if LocalPlayerRole > 0 then
        -- isBotWinner is checked BEFORE any winnerId comparison, and independently of
        -- it -- winnerId is never a bot sentinel (see MatchManager's SyncMatchEnd
        -- comment), so this can never misfire against a real player's UserId no matter
        -- what value it happens to hold (e.g. a Studio local-server test client's
        -- negative UserId).
        if isBotWinner then
            EndMatchBanner.Text = "DEFEAT!"
            EndMatchBanner.TextColor3 = Color3.fromRGB(231, 76, 60)
        elseif winnerId ~= 0 then
            if winnerId == LocalPlayer.UserId then
                EndMatchBanner.Text = "VICTORY!"
                EndMatchBanner.TextColor3 = Color3.fromRGB(80, 200, 120)
            else
                EndMatchBanner.Text = "DEFEAT!"
                EndMatchBanner.TextColor3 = Color3.fromRGB(231, 76, 60)
            end
        else
            EndMatchBanner.Text = "DRAW!"
            EndMatchBanner.TextColor3 = Color3.fromRGB(255, 255, 255)
        end
        EndMatchBanner.Visible = true
        LocalPlayerRole = 0
    end

    ContextActionService:UnbindAction(ACTION_BLOCK_JUMP)

    local wrestleTable = Workspace:FindFirstChild("WrestleTable")
    if wrestleTable then
        local armJoint = wrestleTable:FindFirstChild("ArmJoint") :: BasePart?
        WrestleVisuals.ResetTilt(armJoint)
    end

    Camera.CameraType = Enum.CameraType.Custom
    if LocalPlayer.Character then
        local humanoid = LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
        if humanoid then
            Camera.CameraSubject = humanoid
        end
    end

    task.delay(2.0, function()
        EndMatchBanner.Visible = false
    end)
end)
```

---

## 11. Implementation Task 8: Toolchain Pins (`rokit.toml`)

Pins the toolchain so `rojo` (and the linked tools below) resolve on any machine that clones this project, including one where Rojo is Rokit-managed and otherwise refuses to run without a manifest.

```toml
# rokit.toml -- pins exact toolchain versions for reproducible builds.

[tools]
rojo = "rojo-rbx/rojo@7.7.0"
selene = "Kampfkarren/selene@0.31.0"
stylua = "JohnnyMorganz/StyLua@2.5.2"
lune = "lune-org/lune@0.10.5"
```

---

## 12. Implementation Task 9: Lint Config (`selene.toml`)

Minimal Luau lint config targeting the Roblox standard library. Exists specifically to catch the class of `nil`-reference/typo bug (mismatched variable casing) already documented in Section 2.

```toml
# selene.toml -- minimal Luau static analysis configuration.
std = "roblox"
```

---

## 13. Implementation Task 10: Format Config (`stylua.toml`)

```toml
# stylua.toml -- formatting rules matching project code style.
column_width = 120
line_endings = "Unix"
indent_type = "Spaces"
indent_width = 4
quote_style = "AutoPreferDouble"
call_parentheses = "Always"
```

---

## 14. Implementation Task 11: Unit Tests (`tests/SharedMath.test.lua`)

Exercises the pure math functions (`GetShortestAngularDistance`, `GetNeedleAngle`) under Lune, using a tolerance-based comparison for angle math (`checkAngleClose`) rather than exact equality — IEEE 754 double-precision subtraction (e.g. `100.6 - 100`) is not exactly `0.6`, and `NEEDLE_SPEED` amplifies that rounding error, so exact equality on these specific checks would fail on a correct implementation. `GetTargetAngle` uses Roblox's native `Random` datatype; its determinism/range checks run conditionally, guarded so the test suite doesn't crash in an environment where `Random` isn't available.

Run with: `lune run tests/SharedMath.test.lua`

```lua
-- tests/SharedMath.test.lua
local SharedMath = require("../src/ReplicatedStorage/SharedMath")

local EPSILON = 1e-6
local failures = 0

local function check(name: string, actual: any, expected: any)
    if actual ~= expected then
        failures += 1
        print(string.format("FAIL %s: expected %s, got %s", name, tostring(expected), tostring(actual)))
    else
        print(string.format("PASS %s", name))
    end
end

local function checkAngleClose(name: string, actual: number, expected: number)
    local delta = SharedMath.GetShortestAngularDistance(actual, expected)
    if delta > EPSILON then
        failures += 1
        print(string.format("FAIL %s: expected ~%s, got %s (delta %s)", name, tostring(expected), tostring(actual), tostring(delta)))
    else
        print(string.format("PASS %s", name))
    end
end

-- 1. GetShortestAngularDistance boundary & wrapping tests
check("distance same angle", SharedMath.GetShortestAngularDistance(10, 10), 0)
check("distance simple 10 to 30", SharedMath.GetShortestAngularDistance(10, 30), 20)
check("distance wraps forward 350 to 10", SharedMath.GetShortestAngularDistance(350, 10), 20)
check("distance wraps backward 10 to 350", SharedMath.GetShortestAngularDistance(10, 350), 20)
check("distance max opposite 0 to 180", SharedMath.GetShortestAngularDistance(0, 180), 180)
check("distance exact boundary 0 to 360", SharedMath.GetShortestAngularDistance(0, 360), 0)
check(
    "distance symmetry check",
    SharedMath.GetShortestAngularDistance(45, 225),
    SharedMath.GetShortestAngularDistance(225, 45)
)

-- 2. GetNeedleAngle continuous timeline tests -- this is the boundary case
-- that broke two separate rejected candidates: a click arriving just AFTER a
-- rotation "ends" must resolve to a small angle just past 0, never get
-- clamped/frozen at exactly 0.
check("needle at t=0", SharedMath.GetNeedleAngle(100, 100), 0)
checkAngleClose("needle at quarter rotation (0.3s)", SharedMath.GetNeedleAngle(100.3, 100), 90)
checkAngleClose("needle at half rotation (0.6s)", SharedMath.GetNeedleAngle(100.6, 100), 180)
checkAngleClose("needle at full rotation wrap (1.2s)", SharedMath.GetNeedleAngle(101.2, 100), 0)
check("needle past rotation boundary is continuous", SharedMath.GetNeedleAngle(101.25, 100) > 0, true)
check("needle before start time returns 0", SharedMath.GetNeedleAngle(99.0, 100), 0)

-- 3. Target Angle Determinism (only if the Random datatype is present in the
-- running environment -- Lune does not provide it as a global by default)
-- Luau's typeof() always returns lowercase built-in type names ("userdata", never
-- "UserData"), and the Random *namespace* itself (as opposed to a Random.new()
-- instance) is a plain table in real Roblox -- so the "table" check below is the one
-- that actually matches; pcall is the environment-agnostic fallback either way.
if typeof(Random) == "table" or pcall(function() return Random.new(1) end) then
    local angle1 = SharedMath.GetTargetAngle(12345, 1)
    local angle2 = SharedMath.GetTargetAngle(12345, 1)
    check("target angle seed determinism", angle1 == angle2, true)
    check("target angle within 0-359 range", angle1 >= 0 and angle1 <= 359, true)
else
    print("SKIP TargetAngle PRNG test (Roblox C++ Random engine tested natively in Studio)")
end

if failures > 0 then
    print(string.format("\n%d check(s) failed", failures))
    os.exit(1)
else
    print("\nAll checks passed successfully")
end
```

---

## 15. Implementation Task 12: Repo Hygiene (`.gitignore`)

```
# Rojo build & sync artifacts
*.rbxl
*.rbxlx
sourcemap.json

# OS / IDE cache files
.DS_Store
.vscode/
.idea/
```

---

## 16. Verification & Testing Protocol

### Headless Boot & Math Smoke-Test (Lune)
Run the unit test suite and a headless module-require check before ever opening Studio:

```bash
# 1. Execute timing math unit tests
lune run tests/SharedMath.test.lua

# 2. Execute headless module boot check
lune run - << 'EOF'
print("Beginning headless boot check...")
local SharedMath = require("./src/ReplicatedStorage/SharedMath")
assert(SharedMath ~= nil, "SharedMath failed to load")
print("✓ SharedMath loaded successfully")

local WrestleVisuals = require("./src/ReplicatedStorage/WrestleVisuals")
assert(WrestleVisuals ~= nil, "WrestleVisuals failed to load")
print("✓ WrestleVisuals loaded successfully")

print("Headless boot check complete: Zero syntax or require faults detected.")
EOF
```

### Studio Manual Netcode Testing Protocol
1. **Network emulation (300ms incoming ping / packet loss):** In Studio, enable Network Emulation (Incoming Latency 300ms, Lag Variance 50ms). Start a 2-Player Local Server session, sit both players, and play a full match. Confirm clicks made right at rotation boundaries are scored against the *actual* needle position at the estimated real click time, not silently pinned to 0°.
2. **Packet spam resistance:** During an active match, fire `SubmitClick:FireServer(1)` 50 times in 1 second from a client-side command. Confirm the server records only the first click and drops the rest without frame lag or script warnings.
3. **Fault cleanup verification:** Disconnect or reset Player 1 mid-game. Confirm `SeatManager` catches the fault within 0.5s, unseats Player 2, restores Player 2's camera, and re-enables both `ProximityPrompt`s.
4. **UI feedback pass:** Confirm the pre-match countdown counts down and flashes "GO!", the momentum bar tracks live and colors green/red/white based on whether the local player is winning, and the end-match banner correctly reads "VICTORY!"/"DEFEAT!"/"DRAW!" and clears itself after 2 seconds.
5. **Client/server target-angle agreement (the single most load-bearing assumption in this design, and the one thing no automated test in Section 14 can cover):** the zero-trust model depends entirely on `SharedMath.GetTargetAngle(MasterSeed, rotationId)` returning bit-identical results on the client and the server given the same seed and rotation ID — this is not testable under Lune, since Lune does not expose Roblox's `Random` datatype. In a real match, `print(SharedMath.GetTargetAngle(MasterSeed, rotationId))` from both `MatchManager.lua` (server) and `DialController.client.lua`'s `UpdateZoneVisuals` (client) for the same rotation and confirm the two printed values match exactly. If they ever diverge, every hit/miss judgement in the game is wrong and it will not look like an obvious bug — it will look like unfair scoring.
6. **Seat auto-sit suppression — CONFIRMED LIVE (2026-08-11).** Walk a character directly into `Seat_Player2` (physical collision, not the `ProximityPrompt`) with no match active. Expected: the character is **not** auto-seated; sitting only happens via pressing the ProximityPrompt's bound key (`E` by default). Gary confirmed this behavior directly in Studio after the `Seat.Disabled = true` fix (see Section 2's design-decision bullet) — walking nearby no longer force-seats, `E` is required. This was the one property change in this plan that couldn't be verified by `rojo build`/lint/tests alone, since it's runtime engine behavior, not data-model structure.

---

## 17. Open Questions

* **Camera shake on big momentum swings:** worth investigating a lightweight camera shake triggered on `SyncMomentum` when the delta represents a significant penalty (e.g. a `SCORE_MISS`), to add impact feedback to a bad hit. Not implemented yet.
* **Distinct sound effects per hit tier:** Miss/Good/Perfect currently share one click sound. Explicitly out of scope for this MVP — the match resolves and communicates state correctly without it.
* **Multi-phase sudden death / dynamic zone decay:** explicitly out of scope. The static 60°/20° zones plus the 25-rotation hard cap already guarantee every match resolves.
