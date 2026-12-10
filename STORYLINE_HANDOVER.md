# Storyline, Puzzle & Quest Reference — All of Us Are Dead: School Escape

Implemented flow: **3 Acts, 9 Dedicated Chapters (`Ch.1`–`Ch.9`), 12 Main Quests, 9 Side Quests, Safe-Room Checkpoints, Multi-Wave Lockdowns, Crafting Workbenches, and 7 Chapter Skill Unlocks**.

---

## 1. Chapter-to-Stage Map, Skills & Questline

| Chapter | Title | Stage (`scene_id`) | Rooms & Holdouts | Chapter Skill Unlock | Main Quests (`QuestManager`) |
|---|---|---|---|---|---|
| 1 | Lunch Break | `act_1` (`Act1.tscn` + `act_1_ext`) | 6 rooms + Canteen Shutter Holdout + Workbench | `skill_silent_step` (Silent Step) | `quest_ch1_weapon`, `quest_ch1_way_out` |
| 2 | Locked In | `ch_2` (`Ch2LockedIn.tscn`) | 6 rooms + 2F Corridor Lockdown (3 waves) + Workbench | `skill_parry` (Iron Parry) | `quest_ch2_supply_run`, `quest_ch2_hold_room` |
| 3 | The Bully | `ch_3` (`Ch3TheBully.tscn`) | 6 rooms + Bully Ambush Lockdown + Gwi-nam Boss + Workbench | `skill_med_kit_plus` (Field Triage) | `quest_ch3_bully` (`seen_gwinam_shakedown`, `found_stairwell_key`, `cleared_act_2_hallways`) |
| 4 | First Aid | `ch_4` (`Ch4FirstAid.tscn`) | 6 rooms + Blood-Scent Siege (3 waves) + Workbench | `skill_noise_lure` (Sonic Overdrive) | `quest_ch4_first_aid` (`visited_infirmary`, `treated_injured_student`) |
| 5 | The Recordings | `ch_5` (`Ch5Recordings.tscn`) | 7 rooms + Lab Security Lockdown (3 waves) + Workbench | `skill_iron_lungs` (Iron Lungs) | `quest_ch5_recordings` (`restored_lab_power`, `found_recording_1`, `found_recording_2`, `seen_virus_recording`, `used_sound_lure`) |
| 6 | Turn Up the Volume | `ch_6` (`Ch6Volume.tscn`) | 7 rooms + Broadcast Holdout (3 waves) + Workbench | `skill_adrenaline` (Desperate Grit) | `quest_ch6_broadcast` (`found_speaker`, `found_cable`, `found_battery`, `broadcast_music_active`, `cleared_act_2_labs`) |
| 7 | Hambie | `ch_7` (`Ch7Hambie.tscn`) | 6 rooms + Hambie Ambush + Chase Gwi-nam + Workbench | `skill_heavy_swing` (Heavy Break `[U]`) | `quest_ch7_hambie` (`met_park_sunhwa`) |
| 8 | The Combination | `ch_8` (`Ch8Combination.tscn`) | 7 rooms + 3F Stairwell Siege (3 waves) + Keypad (`4-2-9`) | — | `quest_ch8_combination` (`seen_clue_1`, `seen_byeongchan_tape`, `seen_clue_3`, `cleared_act_2`) |
| 9 | Last Signal | `act_3` (`Act3.tscn` + `act_3_ext`) | 2 rooftop sheds + 90s Escalating Siege + Boss Gwi-nam + Emergency Siren | — | `quest_ch9_prep`, `quest_ch9_last_signal` (`cleared_act_3`) |

---

## 2. Long-Form Survival Systems

- **Safe-Room Checkpoints (`CheckpointStation.tscn`)**: Restores HP/Stamina, saves the active slot, and respawns dead players at the chapter checkpoint instead of resetting the entire stage.
- **Crafting Workbench (`CraftingBench.tscn`)**: Spend Scrap dropped by crates (+2/+3) and infected (+1/+3) to craft **First-Aid Kits (`[1]`)**, **Pocket Noise Lures (`[2]`)**, repair weapons (`+10` durability), or craft a Reinforced Mop Bat.
- **Multi-Wave Lockdowns (`WaveLockdown.tscn`)**: Seals off arenas until 2–3 waves of infected (`enemy_patrol`, `enemy_zombie`, `enemy_hambie`) are cleared, awarding +40 XP and +4 Scrap.

---

## 3. Story Files (`StoryManager`)

- `res://data/story/01_act1_outbreak.txt` — `ch1_lunch_break` (`act_1`), `ch2_locked_in` (`ch_2`), `ch3_shakedown` (`StoryInteractable` choice)
- `res://data/story/02_act2_mastery.txt` — `ch4_first_aid` (`ch_4`), `ch5_recordings`, `ch6_volume`
- `res://data/story/03_act3_escape.txt` — `ch7_hambie` (`ch_7`), `ch8_combination` (`ch_8`), `ch9_last_signal` (`act_3`), `ch9_ending`

*(Legacy `act_2_hallways`, `act_2_labs`, `act_2` scenes remain intact on disk for backward compatibility.)*
