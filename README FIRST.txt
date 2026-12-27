AUTOGRAPH AVIATION    /    1.1
Vice City private terminal    |    Windows x64    |    Story mode

Rent a Shamal or Nimbus, buy your own jet, or manage a flight from
your in-game phone. The desk and phone share the same hangar and bookings.

QUICK INSTALL

1. Return any active rental, store your jet, save and close the game.
2. Install the requirements below. Extract the whole ZIP to a normal
   folder outside the game. Keep the scripts folder and setup files together.
3. Double-click Install.cmd if your runner is in
   %USERPROFILE%\Downloads\vodka-win64
   Otherwise drag the folder containing vise_core.dll onto Install.cmd.
   Read the setup result before closing the window.
4. Start story mode through the same runner. Press F10 to route to the
   counter or open the round navy and gold Autograph icon on the phone.
   Keep the extracted folder for Uninstall.cmd.

REQUIREMENTS

Tested with game build 1.0.2.1 and VISE 1.1 on Windows x64.
Install VISE with its Luau plugin, UI kit, world navigation, prompts
and door helpers. The counter works without Phone Kit.
https://github.com/letilav0/VISE

The Autograph tile needs Phone Kit. Tested with a Phone Kit
0.3.0-based runtime. Keep your current Phone Kit installation if it already works.
https://github.com/dazacode/phone-kit

AT THE COUNTER

Use F10 or LB + D-pad Left (L1 + Left). Stand at the counter on foot
with weapons put away. Left and Right switch services or payment.
Move with Up and Down. A or Enter opens review. Release, then hold
for one second to confirm. F or Y locates a stand. Backspace or B
goes back. The Autograph counter is at -2694.347, -71.113, 4.427.

ON THE PHONE

Left and Right switch between Rent, Buy, Hangar and Log. Use Up and
Down to select a row. Press A or Enter to open it. Left and Right
adjust a setting. Choose Review details, move from Back to the
confirmation button and select it. B or Backspace returns.

Browse and set a route from anywhere. New reservations, purchases
and pickups require the terminal area, within 125 metres of the desk
at ground level, on foot and unarmed. Stay there during dispatch.
The Log keeps the last 24 events for each character, including desk
activity. It starts recording when this edition is installed.

                           RENTAL             PURCHASE
Shamal                    $12,500           $1,250,000
Nimbus                    $25,000           $1,950,000

RENT AND RETURN

A1 and A2 show aircraft currently at the stands. If a stand is empty
or occupied, check the other stand or try again later. Check the jet
has Autograph paint before boarding. Rental aircraft stay in the world.
Choose BuckMe or cash. Reserving is free. Take the assigned pilot seat
within three minutes to pay once. Cancel before boarding for no charge.

Choose 15, 30, 60 or 120 minutes, or Open for no time limit. The phone
defaults to 30 minutes. Desk bookings default to Open. Use Rent >
Edit booking to adjust either. The 0 to 8 guests on the manifest
exclude the pilot. The count appears in your booking and log only.
It does not spawn passengers or change the physical seats.

Your timer starts on boarding and uses active gameplay time. Changing
the duration adjusts the total from boarding. All durations cost the
same. If time runs out in flight, land and park safely. The timed hire
ends when parked and empty. For an early return, park at Autograph,
get everyone out and choose Return rental on the phone or at the desk.

BUY AND STORE

Purchase includes storage. Payment posts only after safe delivery.
Retrieve a purchased jet for free in Hangar. To store it, park at
Autograph, exit, move everybody clear and choose Store aircraft.
One jet can be checked out at a time. Jason and Lucia have separate
titles. A title remembers the model, not its paint, damage or fuel.

AIRSIDE ACCESS

A confirmed reservation grants boarding through the double doors.
A paid rental or ownership also grants vehicle gate access. The gate
opens within 8 metres on foot or 20 metres in a vehicle. Give it
about four seconds to slide. The street entrance stays public.

Clearance temporarily tells police and nearby NPCs, including guards,
to ignore peaceful pilots at authorized entrances, on the private
apron and on restricted ground taxi routes in their assigned aircraft.
It can affect bystanders. Leaving, losing access, weapons, fighting
or police activity suspend clearance. Existing wanted levels stay
intact. Other scripts may still raise alerts.

UPGRADING AND REMOVAL

Run Uninstall.cmd with the game closed. For a custom runner, drag
that same folder onto Uninstall.cmd. It removes matching release files
and keeps other mods, edited files and saves. Unknown versions are
left alone.
For recognized earlier editions, setup saves a copy under
Autograph-Aviation-backup\previous.luau.bak in the runner and restores
it on removal. If you want that earlier edition gone too, move the
restored scripts\autograph.luau outside the runner with the game closed.

Titles and receipts live in scripts\.data\autograph.json. Back it up
with your save. They follow the runner across story saves. Active
rentals end on reload or restart. Uninstalling does not refund charges.
If a receipt is pending, check your balance and the [Autograph] lines
in vise.log before retrying.

MANUAL INSTALL AND TROUBLESHOOTING

If Windows prevents running the installer, use the manual method.
Back up existing files first. Copy scripts\autograph.luau and the
scripts\phone_kit\apps\autograph folder into the corresponding paths
in the runner. Do not replace scripts or the phone_kit folder as a whole.
For a manual install of just these files, remove that script and that
single app folder to uninstall. Restore any backups you made.

If the tile is missing, confirm Phone Kit is working and a custom
home-screen slot is available. Restart the game after installation.
Check vise.log for [Autograph] and [phone-kit]. If a modified copy
blocks installation, keep a backup outside scripts before moving it.

This is an unofficial local story-mode mod. No game, runner, phone
framework, other apps, real accounts or saved data are included.