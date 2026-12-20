# Spec Gear Keeper

World of Warcraft (Retail) addon that remembers which Equipment Manager set is assigned to which specialization and restores those assignments on every login.

## Why
The game sometimes forgets "Assign to Specialization" for equipment sets after logging out, so they have to be set again by hand.

## How it works
- Every time you assign or unassign a spec in the Equipment Manager menu, the addon stores `set name -> spec` per character (`SpecGearKeeperDB`).
- After login it checks every stored set and re-assigns the spec if the game lost it (waits until sets are loaded, retries after combat).

## Commands
- `/sgk` – show stored assignments
- `/sgk save` – store the current in-game assignments
- `/sgk restore` – re-apply stored assignments now
- `/sgk reset` – clear stored assignments

## Install
Copy the `SpecGearKeeper` folder to `World of Warcraft\_retail_\Interface\AddOns\`.
