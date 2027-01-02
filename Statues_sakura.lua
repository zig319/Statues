getgenv().sakuraSource=[===[
-- SAKURA VARIANT: same script as statues.lua with a different loadout, from the 2027-01-01 dump (Data.Blessing=ConquerorsHaki, Data.RightWeapon=SakuraBlossom).
-- Blessing: Backpack.ConquerorsArmament.ServerScript.EnableA:FireServer() with no arguments (its Client script, 49 mana, 30 s cooldown). It is recast whenever Character.ArmamentConquerors is false. The effect of the move is server side and not in the dump.
-- Weapon: Backpack.SakuraBlossom.SwordScript.Activate:FireServer() is M1 in katana mode (M1Type=1), .M2Charge:FireServer() is M2 (250 mana, 5 s cooldown). Melee range and whether Activate works while another tool is held are NOT in the dump, so the script stands SwordStand studs from the target and keeps the sword equipped for SwordBurst seconds at a time, with Greed between bursts (GreedGap).
-- Soltrak is still used exactly as in the first script (Charge once, then Blast every tick, mouse redirect on), the sword M1 swings alongside it.
-- Soltrak stays on once charged, so Charge is fired once per character and Blast every tick after that. HoldSword=true keeps the sword in hand the whole fight, M1 every tick, and the position circles the target every tick so you are always moving.
-- Separate files: statues_sakura.lua and statues_sakura_config.json, so it does not overwrite the first script.
local players=game:GetService("Players")
local runService=game:GetService("RunService")
while not players.LocalPlayer do task.wait() end
local lp=players.LocalPlayer
local backOff=BackOff
if getgenv().statueRun then getgenv().statueRun.stop() end
local CONFIG={
HealBelow=0.65,
AbortBelow=3000,
RecoverTo=0.9,
RecoverTimeout=120,
BehindDoor=8,
DespawnWalkSpeed=10,
DespawnWalkMax=400,
HoldBlast=1,
NearDoor=40,
LureTries=5,
NearWait=8,
PotionRetry={Ambrosia=5,IchorChalice=5,HealthPotion=1.5},
RecoverPotionRetry=0.3,
Spec={Path="Players.LocalPlayer.Character.SS.ServerScript.EnableSS",Args={},Retry=10},
GreedCheck=3,
FastWalkSpeed=100,
AheadTimeout=20,
WalkInTimeout=3,
ManaBelow=9500,
ManaRetry=1,
GuardDrift=10,
DungeonPlace=139887515865806,
OpenWorldPlace=11650685514,
Difficulty="Medium",
ReloadFile="statues_sakura.lua",
TeleportRetry=5,
QueueWait=30,
OpenSeasons={Spring=true,Fall=true},
Queue={Zone="Workspace.KingsRuinsTeleport.TeleportToHalloween",Position={3724.62,-409.43,6894.06}},
StatueFarm=true,
ClearDungeon=false,
CollectChests=false,
GuiTransparency=0.2,
ChestTries=2,
ChestTimeout=8,
ChestSkipRadius=5,
MimicTries=2,
MimicDash=40,
MimicIframeWait=6,
MimicTimeout=12,
HeightRetry=9.5,
HeightHold=1,
HeightSpam=true,
HeightSpamRate=0.5,
SwordName="SakuraBlossom",
SwordStand=4,
SwordSpin=0.35,
SwordSwing=0.1,
HoldSword=true,
SwordBurst=3,
GreedGap=0.5,
UseM2=true,
M2Every=5.5,
M2Mana=400,
HakiName="ConquerorsArmament",
HakiRetry=6,
DoorFailLimit=3,
ChestFailLimit=3,
InventoryToggle=true,
InventoryEvery=300,
InventoryOpenFor=2,
Persist=false,
SuperAggro=false,
Wallless=false,
OrbitRadius=14,
OrbitLead=0.9,
BossPhaseWait=30,
BossDoorWait=10,
BossDoorTries=5,
BossDoorResetAfter=10,
BossSpec=true,
SpecEvery=20.5,
SpecMana=1000,
BossDoorWalkTime=6,
BossDoorRecheck=8,
BossRoomWait=10,
Arrow={Flip=false},
ArrowFollowTimeout=180,
ArrowSight=300,
ArrowStep=60,
ArrowMisses=5,
LeaveIfOthers=true,
PlayerCheckDelay=3,
RateLimitWait=60,
StayClock=20,
UpdateUrl="",
AntiIdle=true,
BossName="Elven Sorceress",
BossFindTimeout=90,
BossPhaseWait=30,
CollapseMin=9,
CollapseMax=14,
CollapseSide=0.8,
Arena={Center={3516,64,3546},Radius=190},
}
-- HealBelow=0.65, RecoverTo=0.9, RecoverTimeout=120, NearDoor=40, NearWait=8: my picks, uncalibrated.
-- LureTries=5: your request (5 aggros).
-- AbortBelow=3000: your request, absolute health. Real health is Character.Health / Character.MaxHealth (dump 01_tree: 7438 / 7438). Humanoid.Health is a fake 100 / 100 in this game, which is why the old 0.5 ratio never fired. It despawns, recovers and resumes.
-- HealBelow and RecoverTo are now ratios of Character.MaxHealth, so the potions can fire.
-- Open Door prompt: MaxActivationDistance=12, RequiresLineOfSight=false (dump 01_tree), so BehindDoor=8 is inside range and the door is now opened from behind it instead of teleporting onto it.
-- BehindDoor=8: studs outside the door the fight teleports you to after each aggro, from the 8 in your original script, your request to stay right behind the door.
-- DespawnWalkSpeed=10, DespawnWalkMax=400: your request, the original despawn. After walking at the statues once (not after a kill) you are placed at the door and walk straight out along the direction the script works out as outside the room, at WalkSpeed 10 because the game needs time to despawn them and sends you back if you go fast. It stops as soon as every statue is gone, after DespawnWalkMax studs from the door, or if you are pulled back more than 25 studs (it says so). A trap in the way is teleported past. 400 is my pick, the original was 150 and your teleports needed 300 to 400, and the walk takes about distance divided by 10 seconds. If it fails you go back to where you stood and the main loop tries again. The teleport version (DespawnPlan, DespawnOffset) is gone.
-- HoldBlast=1: seconds Soltrak stays equipped and blasting right after Charge before swapping to Greed. 03_calls shows 9 Blasts from Character.Soltrak in about 1 second after the Charge, then the rest from the Backpack.
-- The despawn itself is the original one: walk at the statues once (not after a kill), teleport, wait DespawnTimeout seconds for the statues to despawn, then go back to where you were.
-- Target statue: your request. At the start of the blasting one statue (the nearest to the door) is renamed StatueTarget on your client and only that one is aimed at, so the other cannot be hit as a second target. The statue finder counts both names, so the renamed one still counts as a statue and nothing is despawned early. The names are put back when the fight ends. In clear dungeon the next statue is marked when the target dies.
-- PotionRetry.HealthPotion=1.5: mean spacing of the 29 HealthPotion fires in the dump (03_calls, 15:16:14 to 15:16:58).
-- PotionRetry.Ambrosia and PotionRetry.IchorChalice=5: uncalibrated, the dump shows no cooldown for them.
-- Potion remotes: PlayerGui.Parkour.Script.{Ambrosia,HealthPotion,IchorChalice}, argument shapes from your paste and 03_calls.
-- Equipped potions are read from Data.QTool1..3 (dump 01_tree: Ambrosia, AethericExtract, HealthPotion2 at scan time).
-- Spec.Path and Spec.Args: the EnableSS call you pasted. The dump (02_events) lists the same remote under Backpack.SS.ServerScript, so SS is a Tool.
-- Spec.Retry=10: uncalibrated, the dump has no cooldown or active flag for SS, so it simply re-fires on this timer.
-- GreedCheck=3: your request, seconds between Greed checks. Greed is equipped only while a statue is spawned in and unequipped when none is. SSJ also fires only while a statue is spawned in.
-- FastWalkSpeed=100: your request, used while walking at the statues on the first lure of each fight or despawn.
-- WalkInTimeout=3: your request, seconds of walking at the statues before going straight ahead.
-- ManaBelow=9500: your request. ManaRetry=1: my pick, uncalibrated, seconds between AethericExtract fires (no call or cooldown for it in the dump).
-- Mana is read from Data.Mana (IntValue, dump 01_tree: Mana=435, MaxMana=9948 at scan time).
-- AethericExtract remote: PlayerGui.Parkour.Script.AethericExtract, the call you pasted.
-- AheadTimeout=20: my pick, uncalibrated, seconds to keep walking straight ahead when the statues did not move.
-- DungeonPlace=139887515865806: PlaceId of the first dump (report.txt, game Gates). OpenWorldPlace=11650685514: the PlaceId of your second dump, taken where you said the open world is. 6198225400 was wrong: it is the Return to Main Menu teleport (script 215_LocalScript), your report says it lands on the menu.
-- Difficulty="Medium": your request. The vote is pressed through the buttons PlayerGui.SetDifficulty.DifficultyFrame.{Easy,Medium,Hard,Nightmare,Vote} (dump 01_tree and 02_events). The dump has no captured vote remote, so it clicks the GUI.
-- ReloadFile="statues.lua": my pick. Save this script under that name in the executor workspace, the Persist button needs it to start the script again after a teleport.
-- Persist=false: your request, the GUI button replaces the automatic restart. When on it calls queue_on_teleport with loadstring(readfile(ReloadFile))(), like keepIY, and the setting is saved in the config file so each new instance queues itself again.
-- TeleportRetry=5, QueueWait=30: my picks, uncalibrated. QueueWait is how long to wait in the queue zone before treating the ruins as not open and hopping servers (you said the countdown is 15 seconds, then it teleports).
-- OpenSeasons={Spring,Fall}: your request, the ruins queue is only open in those seasons. The season is read from Workspace.Effects.Season (StringValue, dump 01_tree of the dungeon place: "Summer" at scan time; the values Spring, Summer, Fall, Winter match the folder names under ReplicatedStorage.Create.Skyboxes.Day). I have not seen that value in the open world place, so if it is missing there the check is skipped with a notice.
-- Queue.Zone=Workspace.KingsRuinsTeleport.TeleportToHalloween: from your console output while standing in the queue: part at (3725.56, -412.93, 6895.33), size 37 x 1 x 32, CanCollide=true, CanTouch=true, your root was at (3724.62, -409.43, 6894.06). The script stands on top of it (half its height plus 3 studs above its center, which gives -409.43, the same height you stood at). Queue.Position={x,y,z} is your root position from the same console output (3724.62, -409.43, 6894.06), used when the part has not streamed in yet, so the first teleport does not wait for it. The open world step now teleports first, before the season wait, and puts you back on the pad whenever you are more than 12 studs off it (the game may move you after loading). The QueueWait timer starts at the first teleport.
-- Path is a dotted path from game, LocalPlayer and Character are resolved for you. Spec stays off if Path or Retry is nil.
-- GuardDrift=10: my pick, uncalibrated, studs you may move from your standing spot behind the door before the guard teleports you back. The dump has no statue grab data (no Statue model, remote or script), so the guard only sees that you moved, not what moved you.
-- iFrame: fired every 0.5 seconds from PlayerGui.Parkour.Script.iFrame (your paste, remote confirmed in dump 02_events). Your paste had the same loop twice, the second could never run, so it is one loop here.
-- Mouse redirect: Soltrak.Client (your paste) fires Blast every 0.125 s with Mouse.hit.p while the button is held, and Shoot with hit.p on release. Neither stops when the tool is unequipped, so the game keeps blasting at your mouse. While the fight is aiming, reads of Mouse.Hit, hit, Target, UnitRay, X and Y by that script return the target statue, and the UpdateMouse callback it registers returns the statue too.
-- Still unverified: that the mouse object it reads is the same one as LocalPlayer:GetMouse(), which is what the hook compares against.
-- StatueFarm=true: your request, default on. ClearDungeon=false: your request, turning it on turns StatueFarm off. CollectChests=false: your request.
-- GuiTransparency=0.2, ChestTries=2, MimicTries=2, MimicDash=40, MimicIframeWait=8: my picks, uncalibrated.
-- MimicTimeout=12: your request. A mimic that is still alive after that long is renamed IgnoredMimic on your client and marked used up, so a bugged mimic the script cannot read can never pull you back to it.
-- Mana Release: it is a Backpack tool named "Mana Release" and Data.Blessing must be "Mana Release" (boss dump 04_scripts, Mana Release.Client). Its own client script fires Backpack["Mana Release"].ServerScript.EnableA with no arguments when you click while holding it, after checks (not Knocked, Blocking, Stunned or Gripping, enough mana, a 5 second cooldown). The Release remote and writing Character.ManaRelease on your client did nothing for you, so the script now fires EnableA itself, straight from the Backpack like Height of Magic, whenever Character.ManaRelease (a BoolValue, the server sets it while the release is on, damage x1.5) is false. ReleaseRetry=6: my pick, seconds between casts, the game cooldown is 5. If two casts in a row leave it off, the next cast equips the tool first, fires, then goes back to Greed. UNVERIFIED: the server script is not in the dump, so I do not know if it accepts the call from the Backpack or what the release duration is.
-- SuperAggro=false: your request. Instead of luring from behind the door, you walk at the statues once, then run in a circle around the nearest one at FastWalkSpeed (OrbitRadius=14 studs, OrbitLead=0.9 radians ahead of where you are each tick, both my picks) while blasting. The door guard is off in this mode.
-- Wallless=false: your request. Client side only. Every part named Wall or WallBlock under GeneratedMap (not inside TrapStorage, dump 01_tree names: FloorN.<piece>.Wall, EventRoom.Wall, EventRoom.Doors.WallBlock, EventRoom.DoorsExtra.WallBlock) gets CanCollide, CanQuery and CanTouch off and Transparency 1, and is restored when the option is turned off. During a fight the room's Door1 and Door2 (EventRoom.Doors and DoorsExtra, UnionOperations) are hidden the same way and restored afterwards. I used properties and not a move because those doors are driven by an AnimationController, which would put a moved part back. UNVERIFIED and doubtful: if the server computes the Soltrak hits, nothing done on your client changes them.
-- Anchor: while Wallless is on, the fight returns to the spot you stood on when it began instead of teleporting behind the door, and the same spot is where you return after a low health recovery. The spot is also saved every time the door is opened or you are backed out behind it.
-- Low health: your request. Under AbortBelow you are teleported to Floor1.DungeonStart.SpawnPoint (dump 01_tree, falls back to DungeonStart.Base), wait on a client side platform until RecoverTo, then go back to the anchor. Not used in the boss fight, there it keeps attacking. The spawn point is cached the first time it is loaded, so it still works when it streams out.
-- Statue farm ends when every statue is dead: if a fight leaves no statue alive because you killed them (a despawn does not count), the script goes back to the open world and the queue starts again. Clear dungeon does not do this.
-- LeaveIfOthers=true, PlayerCheckDelay=3: your request. After loading into the dungeon and waiting 3 seconds, if there is any other player in the server the script goes back to the open world before starting the farms.
-- StayClock=20: your request, the game clock hour. It is read from game.Lighting.ClockTime, a number of hours from 0 to 24 (dump 01_tree: 16.7 at scan time, and the game's own scripts compare it the same way, for example 17 <= ClockTime in 088_ClientEffects). When TeleportService reports TeleportResult.Flooded (too many teleports) and the clock is at StayClock or later, server hops and the return to the open world pause for RateLimitWait=60 seconds (my pick) and you stay where you are. Before that hour a rate limit does not pause anything, the normal retries continue. After midnight the clock restarts at 0, so the rule is off until it reaches 20 again.
-- UpdateUrl: your request, a link to the raw text of the newest script. When it is set, every start downloads it and saves it as ReloadFile in the workspace, so Persist and Refresh always reload the newest version. Empty means off.
-- Chests: Workspace.Chests.<chest>.Center.ProximityPrompt (ObjectText "Open Chest", HoldDuration 1.5, MaxActivationDistance 6) and a Claimed BoolValue (boss dump 01_tree).
-- Mimics: Workspace.Mobs.DungeonMimicChest with a Humanoid (WalkSpeed 55, its HumanoidRootPart is Anchored in the dump), a Safe BoolValue (true at scan time) and IdleCollision.ProximityPrompt (ObjectText "Open Chest", HoldDuration 1.5, MaxActivationDistance 6), same dump.
-- Mimic fight order, from your description: open it like a chest through that prompt, dash away the second it opens, then keep blasting it with Soltrak the whole time (Soltrak is charged once, then the aim redirect stays on the mimic until it dies, it is never switched off in between, and the script also fires Blast at it every 0.125 seconds). Height of Magic is the only thing that waits for the mimic to move, because of the mimic's iframes: it is cast only after the mimic root has moved 3 studs, or after MimicIframeWait seconds. "Opened" is detected by Safe turning false, the prompt turning off or the root unanchoring, any one of them. Which of those the game really does is not in the dump, so if none happens the prompt is held as a fallback after 2 seconds and the fight starts anyway.
-- Mimic position: one teleport to open it, on the ground. A raycast straight down finds the floor under the prompt (your character and the Mobs folder are ignored) and you are placed at that height plus HipHeight plus half the root height. After that there are no teleports during the fight.
-- Dash: the game's own dash runs from PlayerGui.Parkour.Parkour, a LocalScript that is not in the dump, and fires Dash, PlayAnimation("Teleport"), LightDash2, iFrame, ZDashEnd and DashEnd (03_calls 15:17:01 to 15:17:03). Its movement cannot be triggered from here, so the dash is a run at FastWalkSpeed to a ground point MimicDash=40 studs behind the mimic (opposite its LookVector, or straight away from it if that is unknown), once, with MoveTo and no teleport, giving up after 2 seconds. iFrame is already fired every 0.5 seconds by the loop above.
-- MimicIframeWait=8: the mimic has iframes when it first opens (your report). The script waits until the mimic root has moved more than 3 studs from where it was when you opened it, or this many seconds, whichever comes first, before the first cast.
-- Height of Magic: Players.LocalPlayer.Backpack.HeightofMagic.ServerScript.Charge:FireServer() with no arguments, your paste. It is equipped first now. The client script (04_scripts) needs Sorcery in a magic slot, 250 mana, the spell in Data.Tool1..3, and uses PvPCD(9) as its cooldown.
-- Greed during chests and mimics: your request, because of traps and grabs. Greed is equipped before each chest and before each mimic and stays in your hand, the toolBusy flag stops the Greed check from unequipping it while there are no statues. A mimic fight swaps to Height of Magic only for the cast, since you can hold one tool at a time: it equips Height, fires Charge, keeps Height out for HeightHold=1 second, then swaps back to Greed. HeightHold is my pick, uncalibrated, the dump does not say how long the cast needs the tool in hand.
-- HeightRetry=9.5: a guess, the PvPCD function is not in the dump.
-- Clear dungeon fights differently from the statue farm: it never lures two statues or despawns the last one. It keeps blasting the statue nearest the door, one at a time, until none are left, then marks the room done and moves to the next door. If no statue comes to the door it kills them where they stand instead of despawning them. Dump 01_tree shows rooms with TotalMobs 1 or 2 and DefeatedMobs 0, so I assume a room needs every statue dead, which is not confirmed. A room is skipped once its Complete value is true, its door prompt is off, or the script marked it done.
-- Clear dungeon: rooms are GeneratedMap.FloorN.EventRoom, each with a Complete BoolValue and TotalMobs and DefeatedMobs IntValues. Each floor has ExitRoom.Gate.DoorMain.ProximityPrompt. The boss room is GeneratedMap.Floor3.KingsRuinsArena (boss dump 01_tree).
-- How floors connect (what the gate does, how you get to Floor3) is NOT in the dump, so the last step simply teleports onto KingsRuinsArena.Base. UNVERIFIED.
-- Refresh button: saves the current settings to the config file, stops this run, then starts the script again with loadstring(readfile(ReloadFile))(), so it needs the same statues.lua file in the executor workspace as Persist. The new run reads the saved settings, so the toggles you changed carry over.
-- Config file: statues_config.json in the executor workspace, written with the defaults on the first run and updated whenever you press a GUI toggle. Edit it and re-run to change any value above.
-- AntiIdle=true: your request. Roblox fires LocalPlayer.Idled after about 20 minutes without input. The script turns off the connections other scripts already have on it (getconnections, when your executor has it) and connects its own that taps VirtualUser (CaptureController, ClickButton2), the usual anti idle. It runs in the open world too. UNVERIFIED in this game, the game may have its own AFK check.
-- Boss fight (clear dungeon): after every room is done, the script goes to KingsRuinsArena.Base and fights the boss, then goes back to the open world and the queue starts again. The boss is Workspace.Mobs["Elven Sorceress"] (boss dump 01_tree: a Boss BoolValue true, a real Health and MaxHealth IntValue pair 1446648 / 2000000, a Phase2 BoolValue false at scan time, Humanoid health a fake 100). BossName: that name, and any other mob that has Boss=true is also taken.
-- Boss fight style: your request, super aggro is forced on for the whole boss fight (OrbitRadius studs circle at FastWalkSpeed around the boss, blasting Soltrak at it, Greed in hand, no door, no lure, no Height of Magic). The switch in the GUI shows ON during the boss and goes back to what it was after.
-- Boss end: your request. The boss model stays in the world after its first death, so the fight ends the moment the boss has been seen alive and then reads Health <= 0 (or the model is gone), and the script returns to the open world at once. BossFindTimeout=90: seconds to wait for a living boss (my pick).
-- Boss door: your request, the boss is opened like the statue rooms. KingsRuinsArena.Doors has the same animation set as EventRoom.Doors (dump 01_tree), where the prompt is Doors.DoorMain.ProximityPrompt (ObjectText "Open Door", MaxActivationDistance 10.75, RequiresLineOfSight false). The arena door parts are not in the dump (streamed out), so the prompt path is UNVERIFIED. BossDoorWait=10 seconds to wait for it to load, BossDoorTries=5 attempts, both my picks.
-- Infernal Collapse: your request, the black hole. The server tells the clients through ReplicatedStorage.Remotes.InfernalCollapse.OnClientEvent (boss dump 04_scripts): three CFrames, the start at the boss, the end 20 studs on and 40 up, and the ground point under it, and no caster name when the boss casts it (03_calls shows it about once a minute). When it fires the script teleports you to the far side of the arena, CollapseSide=0.8 of the arena radius from the arena center on the line from the black hole through the center (my pick), and holds you there, still blasting, until the black hole objects named InfernalCollapse* in workspace.Projectiles are gone, after at least CollapseMin=9 seconds and at most CollapseMax=14 (the client effect lives up to 12 seconds, my picks). Arena center and radius come from the biggest floor part under KingsRuinsArena.Arena at run time, Arena={Center,Radius} is the dump values (3516, 64, 3546 and 199) used when it is not loaded. The pull range and damage are server side and not in the dump, so I do not know if the far side is far enough. Height of Magic is ignored on purpose, your request.
local CONFIG_FILE="statues_sakura_config.json"
local httpService=game:GetService("HttpService")
local function mergeConfig(dst,src)
for k,v in src do
if type(v)=="table" and type(dst[k])=="table" then
mergeConfig(dst[k],v)
elseif dst[k]==nil or type(dst[k])==type(v) then
dst[k]=v
end
end
end
local function saveConfig()
if not writefile then return false end
local ok=pcall(function()
writefile(CONFIG_FILE,httpService:JSONEncode(CONFIG))
end)
return ok
end
if isfile and readfile then
if isfile(CONFIG_FILE) then
local ok,decoded=pcall(function()
return httpService:JSONDecode(readfile(CONFIG_FILE))
end)
if ok and type(decoded)=="table" then
mergeConfig(CONFIG,decoded)
else
warn("statues: "..CONFIG_FILE.." could not be read, using the defaults")
end
else
saveConfig()
end
end
if CONFIG.ClearDungeon then CONFIG.StatueFarm=false end
local running=true
local alive=true
local traps={}
local addConn,removeConn
local lastDoorPos=nil
local lastDoorOut=nil
local lastState=nil
local guard=nil
local anchor=nil
local allKilled=false
local rateLimitedAt=-1000
local wallOriginals=setmetatable({},{__mode="k"})
local doorOriginals=setmetatable({},{__mode="k"})
local wallConn=nil
local wallMap=nil
local restoreWalls=function() end
local lastPull=0
local noclipOn=false
local noclipConn=nil
local noclipOriginal={}
local lastPotion={}
local lastSpec=nil
local lastGreed=0
local toolBusy=false
local bossActive=false
local bossReached=false
local bossDoorHandled=false
local bossSpot=nil
local bossSpotExact=false
local arrowSet={}
local arrowAdd=nil
local arrowRemove=nil
local arrowNoted=false
local collapseConn=nil
local collapse=nil
local idleConn=nil
local specNoted=false
local leaving=false
local seasonNoted=false
local healthNoted=false
local skipIn=false
local persistQueued=false
local statusLabel=nil
local guiRoot=nil
local guiConn=nil
local refreshGui=function() end
local function setStatus(text)
if statusLabel then pcall(function() statusLabel.Text=text end) end
end
local function note(text)
warn("statues: "..text)
setStatus(text)
pcall(function()
game:GetService("StarterGui"):SetCore("SendNotification",{Title="Statues",Text=text,Duration=6})
end)
end
local function setNoclip(on)
if on==noclipOn then return end
noclipOn=on
if on then
noclipConn=runService.Stepped:Connect(function()
local c=lp.Character
if not c then return end
for _,p in c:GetDescendants() do
if p:IsA("BasePart") then
if noclipOriginal[p]==nil then noclipOriginal[p]=p.CanCollide end
p.CanCollide=false
end
end
end)
else
if noclipConn then noclipConn:Disconnect() noclipConn=nil end
for p,was in noclipOriginal do
if p.Parent then p.CanCollide=was end
end
noclipOriginal={}
end
end
local function cleanup()
if addConn then addConn:Disconnect() addConn=nil end
if removeConn then removeConn:Disconnect() removeConn=nil end
if arrowAdd then arrowAdd:Disconnect() arrowAdd=nil end
if arrowRemove then arrowRemove:Disconnect() arrowRemove=nil end
table.clear(arrowSet)
setNoclip(false)
end
local aimShared=getgenv().statueAimShared
if not aimShared then
aimShared={point=nil,part=nil}
getgenv().statueAimShared=aimShared
end
getgenv().statueRun={stop=function()
running=false alive=false leaving=false aimShared.point=nil aimShared.part=nil
restoreWalls()
if collapseConn then collapseConn:Disconnect() collapseConn=nil end
if idleConn then idleConn:Disconnect() idleConn=nil end
bossActive=false
if guiConn then guiConn:Disconnect() guiConn=nil end
if guiRoot then guiRoot:Destroy() guiRoot=nil statusLabel=nil end
cleanup()
end}
local function flat(v)
return Vector3.new(v.X,0,v.Z)
end
local function isTrap(d)
return d:IsA("Model") and d.Parent~=nil and d.Parent.Name=="TrapStorage"
end
local function watchTraps()
local map=workspace:FindFirstChild("GeneratedMap")
if addConn or not map then return end
for _,d in map:GetDescendants() do
if isTrap(d) then traps[d]=true end
end
addConn=map.DescendantAdded:Connect(function(d)
if isTrap(d) then traps[d]=true end
end)
removeConn=map.DescendantRemoving:Connect(function(d)
traps[d]=nil
end)
end
local function inTrap(point)
for m in traps do
if m.Parent and (m:GetPivot().Position-point).Magnitude<250 then
local cf,size=m:GetBoundingBox()
local rel=cf:PointToObjectSpace(point)
if math.abs(rel.X)<=size.X/2+15 and math.abs(rel.Y)<=size.Y/2+15 and math.abs(rel.Z)<=size.Z/2+15 then return true end
end
end
return false
end
local function safeSpot(base,nudge)
for k=0,3 do
local p=base+nudge*k*20
if not inTrap(p) then return p end
end
return nil
end
local function statues()
local list={}
local mobs=workspace:FindFirstChild("Mobs")
if mobs then
for _,m in mobs:GetChildren() do
if (m.Name=="Statue" or m.Name=="StatueTarget") and m:FindFirstChild("HumanoidRootPart") then
local h=m:FindFirstChildOfClass("Humanoid")
if not h or h.Health>0 then list[#list+1]=m end
end
end
end
return list
end
local function root()
local c=lp.Character
return c and c:FindFirstChild("HumanoidRootPart")
end
local function humanoid()
local c=lp.Character
return c and c:FindFirstChildOfClass("Humanoid")
end
local function health()
local c=lp.Character
local cur=c and c:FindFirstChild("Health")
local max=c and c:FindFirstChild("MaxHealth")
if cur and max then return cur.Value,max.Value end
return nil,nil
end
local function potionRemote(name)
local gui=lp:FindFirstChild("PlayerGui")
local parkour=gui and gui:FindFirstChild("Parkour")
local holder=parkour and parkour:FindFirstChild("Script")
return holder and holder:FindFirstChild(name)
end
local function equippedPotions()
local list={}
local data=lp:FindFirstChild("Data")
if not data then return list end
for i=1,3 do
local slot=data:FindFirstChild("QTool"..i)
if slot and slot.Value~="" then list[#list+1]=slot.Value end
end
return list
end
local function usePotion(item,force)
local data=lp:FindFirstChild("Data")
local key,remote,arg
if item=="Ambrosia" or item=="IchorChalice" then
key=item
remote=potionRemote(item)
elseif string.sub(item,1,12)=="HealthPotion" then
key="HealthPotion"
remote=potionRemote("HealthPotion")
arg=item
local count=data and data:FindFirstChild(item)
if count and count.Value<=0 then return false end
else
return false
end
if not remote then return false end
local now=os.clock()
local gap=force and CONFIG.RecoverPotionRetry or CONFIG.PotionRetry[key]
if lastPotion[item] and now-lastPotion[item]<gap then return false end
lastPotion[item]=now
if arg then remote:FireServer(arg) else remote:FireServer() end
return true
end
local function heal()
for _,item in equippedPotions() do
usePotion(item)
end
end
local function resolvePath(path)
local node=game
for part in string.gmatch(path,"[^%.]+") do
if part=="LocalPlayer" then
node=lp
elseif part=="Character" then
node=lp.Character
else
node=node and node:FindFirstChild(part)
end
end
return node
end
local function findTool(name)
local c=lp.Character
return (c and c:FindFirstChild(name)) or lp.Backpack:FindFirstChild(name)
end
local function keepGreed()
if toolBusy then return end
local c=lp.Character
local hum=humanoid()
if not c or not hum or hum.Health<=0 then return end
local held=c:FindFirstChild("Greed")
if #statues()>0 or bossActive then
if held then return end
local greed=lp.Backpack:FindFirstChild("Greed")
if greed then hum:EquipTool(greed) end
elseif held then
hum:UnequipTools()
end
end
local function useSpec()
local s=CONFIG.Spec
if not s.Path or not s.Retry then
if not specNoted then
specNoted=true
note("SSJ spec is not set up in CONFIG.Spec, skipping it")
end
return
end
local now=os.clock()
if (#statues()==0 and not bossActive) or toolBusy or (lastSpec and now-lastSpec<s.Retry) then return end
local c=lp.Character
local hum=humanoid()
local tool=findTool("SS")
if not c or not hum or not tool then return end
toolBusy=true
local ok,err=pcall(function()
if tool.Parent~=c then
hum:EquipTool(tool)
task.wait(0.3)
end
local remote=resolvePath(s.Path)
if remote then
lastSpec=os.clock()
remote:FireServer(unpack(s.Args))
end
task.wait(0.2)
end)
toolBusy=false
keepGreed()
if not ok then note("spec failed: "..tostring(err)) end
end
local function healthy()
local cur=health()
return cur==nil or cur>CONFIG.AbortBelow
end
local function recover()
note("health is low, waiting for the potions and regen")
local began=os.clock()
while running and os.clock()-began<CONFIG.RecoverTimeout do
local cur,max=health()
if cur==nil or cur>=max*CONFIG.RecoverTo then return true end
task.wait(0.5)
end
if running then note("health did not recover within "..CONFIG.RecoverTimeout.." seconds, stopped") end
return false
end
local recoverState={on=false}
local function needRecovery()
local cur,max=health()
if cur==nil then return false end
if recoverState.on then
if cur>=max*CONFIG.RecoverTo then
recoverState.on=false
note("health is back over "..math.floor(CONFIG.RecoverTo*100).."%, using the sword again")
end
elseif cur<=CONFIG.AbortBelow then
recoverState.on=true
note("health is under "..CONFIG.AbortBelow..", holding Greed, Soltrak only and spamming potions until "..math.floor(CONFIG.RecoverTo*100).."%")
end
return recoverState.on
end
local function spamPotions()
for _,item in equippedPotions() do
usePotion(item,true)
end
end
local function recoverInPlace()
local began=os.clock()
while running and os.clock()-began<CONFIG.RecoverTimeout do
if not needRecovery() then return true end
local hum=humanoid()
local greed=findTool("Greed")
if hum and greed and greed.Parent~=lp.Character then hum:EquipTool(greed) end
spamPotions()
task.wait(0.15)
end
if running then note("health did not recover within "..CONFIG.RecoverTimeout.." seconds, stopped") end
return false
end
local startCache=nil
local function startSpot()
local map=workspace:FindFirstChild("GeneratedMap")
local floor1=map and map:FindFirstChild("Floor1")
local start=floor1 and floor1:FindFirstChild("DungeonStart")
local part=start and (start:FindFirstChild("SpawnPoint") or start:FindFirstChild("Base"))
if part and part:IsA("BasePart") then
startCache=part.Position+Vector3.new(0,3,0)
end
return startCache
end
local function recoverAtStart()
local r=root()
if not r then return false end
local home=anchor or r.CFrame
guard=nil
local spot=startSpot()
local platform=nil
if spot then
platform=Instance.new("Part")
platform.Anchored=true
platform.CanCollide=true
platform.Transparency=1
platform.Size=Vector3.new(30,1,30)
platform.CFrame=CFrame.new(spot-Vector3.new(0,3.5,0))
platform.Parent=workspace
r.CFrame=CFrame.new(spot)
r.AssemblyLinearVelocity=Vector3.zero
else
note("the dungeon start is not loaded yet, recovering where you stand")
end
local ok,res=pcall(recover)
r=root()
if r then
r.CFrame=home
r.AssemblyLinearVelocity=Vector3.zero
end
if platform then platform:Destroy() end
bossReached=false
if not ok then error(res) end
return res
end
local function nearestDoor(maxDist,needEnabled)
local r=root()
local map=workspace:FindFirstChild("GeneratedMap")
if not r or not map then return nil end
local best,bestDist=nil,maxDist
for _,p in map:GetDescendants() do
if p:IsA("ProximityPrompt") and p.ObjectText=="Open Door" and p:FindFirstAncestor("EventRoom") and p.Parent:IsA("BasePart") and (p.Enabled or not needEnabled) then
local d=(p.Parent.Position-r.Position).Magnitude
if d<bestDist then best,bestDist=p,d end
end
end
return best
end
local roomSpawn=setmetatable({},{__mode="k"})
local dirNoted=setmetatable({},{__mode="k"})
local function layout(prompt)
local door=prompt.Parent.Position
local room=prompt:FindFirstAncestor("EventRoom")
if not room then return door,Vector3.new(0,0,1),"none" end
local look=room:GetPivot().LookVector
look=Vector3.new(look.X,0,look.Z)
if look.Magnitude<0.1 then look=Vector3.new(0,0,-1) end
look=look.Unit
local right=Vector3.new(-look.Z,0,look.X)
local interior,source=nil,nil
local ground=room:FindFirstChild("Ground")
if ground and ground:IsA("BasePart") and flat(ground.Position-door).Magnitude>20 then
interior,source=ground.Position,"floor"
elseif roomSpawn[room] and flat(roomSpawn[room]-door).Magnitude>20 then
interior,source=roomSpawn[room],"statue spawn"
end
if interior then
local d=flat(door-interior)
d=d.Unit
if math.abs(d:Dot(look))>=0.95 then
d=look*(d:Dot(look)>0 and 1 or -1)
elseif math.abs(d:Dot(right))>=0.95 then
d=right*(d:Dot(right)>0 and 1 or -1)
end
return door,d,source
end
local sign
if prompt:FindFirstAncestor("DoorsExtra") then sign=1 elseif prompt:FindFirstAncestor("Doors") then sign=-1 end
if not sign then
local toDoor=door-room:GetBoundingBox().Position
sign=flat(toDoor):Dot(look)>=0 and 1 or -1
end
return door,look*sign,"room pivot"
end
local function openDoor(prompt)
local r=root()
if not r or not fireproximityprompt then return false end
local door,out=layout(prompt)
local base=door+out*CONFIG.BehindDoor+Vector3.new(0,3,0)
local spot=safeSpot(base,-out) or base
anchor=CFrame.new(spot)
r.CFrame=CFrame.new(spot)
task.wait(0.5)
fireproximityprompt(prompt)
for _=1,12 do
local list=statues()
if #list>0 then
local sum=Vector3.zero
for _,m in list do sum=sum+m.HumanoidRootPart.Position end
local room=prompt:FindFirstAncestor("EventRoom")
if room then roomSpawn[room]=sum/#list end
return true
end
task.wait(0.5)
end
return false
end
local function walkTo(point,timeout)
local hum=humanoid()
if not hum then return false end
local began=os.clock()
while running and os.clock()-began<timeout do
local r=root()
if not r then return false end
if (flat(r.Position)-flat(point)).Magnitude<=3 then return true end
hum:MoveTo(point)
task.wait(0.1)
end
return false
end
local function walkIn(door,out,fast)
local hum=humanoid()
local r=root()
if not hum or not r then return false end
local saved=hum.WalkSpeed
if fast then hum.WalkSpeed=CONFIG.FastWalkSpeed end
local start={}
local began=os.clock()
local function anyMoved()
for _,m in statues() do
local p=m.HumanoidRootPart.Position
if start[m]==nil then start[m]=p end
if os.clock()-began>0.5 and (p-start[m]).Magnitude>3 then return true end
end
return false
end
local function body()
while running and os.clock()-began<CONFIG.WalkInTimeout do
r=root()
if not r then return false end
if anyMoved() then return true end
local nearest,best=nil,math.huge
for _,m in statues() do
local d=(m.HumanoidRootPart.Position-r.Position).Magnitude
if d<best then nearest,best=m,d end
end
if not nearest then return false end
if not healthy() then return false end
if best<10 then return true end
hum:MoveTo(nearest.HumanoidRootPart.Position)
task.wait(0.1)
end
note("the statues did not move after "..CONFIG.WalkInTimeout.." seconds of walking at them, going straight ahead until they do")
local ahead=Vector3.new(-out.X,0,-out.Z)
local aheadBegan=os.clock()
while running and os.clock()-aheadBegan<CONFIG.AheadTimeout do
r=root()
if not r then return false end
if anyMoved() then return true end
if #statues()==0 then return false end
if not healthy() then return false end
hum:MoveTo(r.Position+ahead*20)
task.wait(0.1)
end
note("the statues still did not move after going straight ahead")
return true
end
local ok,res=pcall(body)
hum.WalkSpeed=saved
if not ok then error(res) end
return res
end
local function statuesNearDoor(door)
for _,m in statues() do
if (m.HumanoidRootPart.Position-door).Magnitude<=CONFIG.NearDoor then return true end
end
return false
end
local function despawnInner(prompt,urgent,skipWalk)
local r=root()
if not r then return false end
local door,out=layout(prompt)
if not urgent and not skipWalk then
walkIn(door,out,true)
r=root()
if not r then return false end
end
if #statues()==0 then return true end
r.CFrame=CFrame.new(door+Vector3.new(0,3,0))
task.wait(0.2)
local began=os.clock()
local limit=CONFIG.DespawnWalkMax/CONFIG.DespawnWalkSpeed+15
local lastSeen=0
local prevAlong=nil
while running and os.clock()-began<limit do
r=root()
if not r then return false end
if #statues()==0 then return true end
local along=(r.Position-door):Dot(out)
if prevAlong and prevAlong-along>25 then
note("sent back from "..math.floor(prevAlong).." to "..math.floor(along).." studs from the door, the statues did not despawn before that")
return false
end
prevAlong=along
lastSeen=math.max(0,math.floor(along))
if along>=CONFIG.DespawnWalkMax then break end
local waypoint=Vector3.new(door.X,r.Position.Y,door.Z)+out*(math.max(along,0)+20)
local jumped=false
if inTrap(waypoint) then
local clear=nil
for k=1,30 do
local p=waypoint+out*k*10
if not inTrap(p) then clear=p break end
end
if not clear then
note("a trap is in the way at "..lastSeen.." studs from the door and no clear spot past it, stopped walking")
return false
end
r.CFrame=CFrame.new(clear)
prevAlong=(clear-door):Dot(out)
note("teleported past a trap at "..lastSeen.." studs from the door")
task.wait(0.2)
jumped=true
end
if not jumped then
local hum=humanoid()
if not hum then return false end
hum:MoveTo(waypoint)
task.wait(0.1)
end
end
local settle=os.clock()
while running and os.clock()-settle<3 do
if #statues()==0 then return true end
task.wait(0.2)
end
local rr=root()
local list=statues()
local nearest=math.huge
for _,m in list do
if rr then
local d=(m.HumanoidRootPart.Position-rr.Position).Magnitude
if d<nearest then nearest=d end
end
end
note(string.format("walked %d studs from the door at (%.0f, %.0f), outside is (%.2f, %.2f), %d statue(s) left, nearest %s studs from you",lastSeen,door.X,door.Z,out.X,out.Z,#list,nearest==math.huge and "?" or tostring(math.floor(nearest))))
return false
end
local function despawn(prompt,urgent,skipWalk)
guard=nil
local r=root()
local hum=humanoid()
if not r or not hum then return false end
local home=r.CFrame
local savedSpeed=hum.WalkSpeed
setNoclip(true)
hum.WalkSpeed=CONFIG.DespawnWalkSpeed
local ok,res=pcall(despawnInner,prompt,urgent,skipWalk)
hum=humanoid()
if hum then hum.WalkSpeed=savedSpeed end
setNoclip(false)
r=root()
if r and not urgent then
r.CFrame=home
end
task.wait(1)
if not ok then error(res) end
return res
end
local wrappedMouse=setmetatable({},{__mode="k"})
local function wrapUpdateMouse(remotes)
local um=remotes and remotes:FindFirstChild("UpdateMouse")
if not um or wrappedMouse[um] or not getcallbackvalue then return end
wrappedMouse[um]=true
local original=getcallbackvalue(um,"OnClientInvoke")
um.OnClientInvoke=function(...)
if aimShared.point then return aimShared.point end
if original then return original(...) end
end
end
local function findSword()
local c=lp.Character
return (c and c:FindFirstChild(CONFIG.SwordName)) or lp.Backpack:FindFirstChild(CONFIG.SwordName)
end
local function newMelee(sword,greed,spin,manage)
local handler=sword:FindFirstChild("SwordScript")
local activate=handler and handler:FindFirstChild("Activate")
local m2=handler and handler:FindFirstChild("M2Charge")
local store=handler and handler:FindFirstChild("TantoStore")
local st={onSword=false,phaseEnd=0,lastSwing=0,lastM2=0,angle=nil}
local function katana()
local t=sword:FindFirstChild("M1Type")
if t and t.Value~=1 and store then
store:FireServer()
task.wait(0.3)
end
end
function st.greed()
if manage then toolBusy=false end
st.onSword=false
st.phaseEnd=os.clock()+0.2
local hum=humanoid()
if hum and greed.Parent~=lp.Character then hum:EquipTool(greed) end
end
function st.tick(hrp)
local now=os.clock()
local hum=humanoid()
local rr=root()
if not hum or not rr or not hrp then return end
if needRecovery() then
st.greed()
spamPotions()
return
end
aimShared.point=hrp.Position
aimShared.part=hrp
if CONFIG.HoldSword and not st.onSword then
if manage and toolBusy then return end
if manage then toolBusy=true end
st.onSword=true
st.phaseEnd=math.huge
hum:EquipTool(sword)
task.wait(0.35)
katana()
end
if st.onSword and now>=st.phaseEnd then
st.onSword=false
st.phaseEnd=now+CONFIG.GreedGap
if manage then toolBusy=false end
end
if not st.onSword then
if now>=st.phaseEnd then
if manage and toolBusy then return end
if manage then toolBusy=true end
st.onSword=true
st.phaseEnd=now+CONFIG.SwordBurst
hum:EquipTool(sword)
task.wait(0.35)
katana()
else
st.greed()
return
end
end
if sword.Parent~=lp.Character then hum:EquipTool(sword) end
local p=hrp.Position
if spin or not st.angle then
local base=st.angle or math.atan2(rr.Position.Z-p.Z,rr.Position.X-p.X)
st.angle=base+(spin and CONFIG.SwordSpin or 0)
end
local pos=Vector3.new(p.X+math.cos(st.angle)*CONFIG.SwordStand,p.Y,p.Z+math.sin(st.angle)*CONFIG.SwordStand)
rr.CFrame=CFrame.lookAt(pos,Vector3.new(p.X,pos.Y,p.Z))
rr.AssemblyLinearVelocity=Vector3.zero
if activate and now-st.lastSwing>=CONFIG.SwordSwing then
st.lastSwing=now
activate:FireServer()
end
if CONFIG.UseM2 and m2 and now-st.lastM2>=CONFIG.M2Every then
local data=lp:FindFirstChild("Data")
local mana=data and data:FindFirstChild("Mana")
if mana and mana.Value>=CONFIG.M2Mana then
st.lastM2=now
m2:FireServer()
end
end
end
return st
end
local solCharged=setmetatable({},{__mode="k"})
local function newSoltrak()
local tool=findTool("Soltrak")
local remotes=tool and tool:FindFirstChild("ServerScript")
local charge=remotes and remotes:FindFirstChild("Charge")
local blast=remotes and remotes:FindFirstChild("Blast")
local shoot=remotes and remotes:FindFirstChild("Shoot")
if not charge or not blast then
note("Soltrak was not found in the Backpack, fighting with the sword only")
return nil
end
wrapUpdateMouse(remotes)
local st={}
function st.blast(hrp)
if not hrp then return end
aimShared.point=hrp.Position
aimShared.part=hrp
blast:FireServer(hrp.Position)
end
function st.charge(hrp,greed)
local hum=humanoid()
if not hum or not hrp then return end
local char=lp.Character
if solCharged[char] then return end
solCharged[char]=true
aimShared.point=hrp.Position
aimShared.part=hrp
hum:EquipTool(tool)
task.wait(0.5)
charge:FireServer()
local holdUntil=os.clock()+CONFIG.HoldBlast
while running and os.clock()<holdUntil do
st.blast(hrp)
task.wait(0.125)
end
hum:EquipTool(greed)
end
function st.release(hrp,greed)
local hum=humanoid()
if not hum or not hrp or not shoot then return end
hum:EquipTool(tool)
task.wait(0.5)
st.blast(hrp)
shoot:FireServer(hrp.Position)
task.wait(3.2)
hum:EquipTool(greed)
end
return st
end
local function fightInner(prompt,clear)
local needed=clear and 1 or 2
local superAggro=CONFIG.SuperAggro
local r=root()
local c=lp.Character
local hum=humanoid()
local data=lp:FindFirstChild("Data")
if not r or not hum or not data then note("no character or Data folder") return false end
local sword=findSword()
local greed=c:FindFirstChild("Greed") or lp.Backpack:FindFirstChild("Greed")
if not sword or not greed then note(CONFIG.SwordName.." and Greed must both be in the Backpack") return false end
if data.Authority.Value~="Greed" then note("Data.Authority is "..tostring(data.Authority.Value)..", Greed immunity may not apply") end
local swordHandler=sword:FindFirstChild("SwordScript")
if not swordHandler or not swordHandler:FindFirstChild("Activate") then note(CONFIG.SwordName..".SwordScript.Activate not found") return false end
if CONFIG.Wallless and not anchor then anchor=r.CFrame end
local door,out=layout(prompt)
local y=r.Position.Y
local backDist=CONFIG.BehindDoor
local near=false
if superAggro then
guard=nil
walkIn(door,out,true)
near=true
end
for attempt=1,superAggro and 0 or CONFIG.LureTries do
if not running then return false end
if not healthy() then return true end
guard=nil
walkIn(door,out,attempt==1)
local back
if CONFIG.Wallless and anchor then
back=anchor.Position
else
back=safeSpot(Vector3.new(door.X,y,door.Z)+out*backDist,-out)
end
if not back then note("no trap free spot to back out to") return false end
r=root()
if not r then return false end
r.CFrame=CFrame.new(back)
anchor=CFrame.new(back)
guard={spot=back,door=door,out=out}
local waited=os.clock()
while running and os.clock()-waited<CONFIG.NearWait do
if not healthy() then return true end
if #statues()<needed or statuesNearDoor(door) then near=true break end
task.wait(0.2)
end
if near then break end
note("statues are not near the door yet, luring them again")
end
if not near and clear then
note("no statue came to the door, killing them where they stand")
elseif not near then
note("no statue reached the door after "..CONFIG.LureTries.." aggros, despawning them to try again")
despawn(prompt)
return true
end
if #statues()<needed then return true end
local function pickTarget()
local list=statues()
for _,m in list do
if m.Name=="StatueTarget" then return m end
end
local best,bestDist=nil,math.huge
for _,m in list do
local d=(m.HumanoidRootPart.Position-door).Magnitude
if d<bestDist then best,bestDist=m,d end
end
if best then best.Name="StatueTarget" end
return best
end
local target=pickTarget()
if not target then return true end
guard=nil
local melee=newMelee(sword,greed,true,true)
local sol=newSoltrak()
local began=os.clock()
local ok,err=pcall(function()
if sol then
while toolBusy and running do task.wait(0.1) end
toolBusy=true
local tgt=pickTarget()
local th=tgt and tgt:FindFirstChild("HumanoidRootPart")
local okc,errc=pcall(sol.charge,th,greed)
toolBusy=false
if not okc then note("Soltrak charge failed: "..tostring(errc)) end
end
while running and #statues()>=needed and os.clock()-began<60 do
local t=pickTarget()
local hrp=t and t.Parent and t:FindFirstChild("HumanoidRootPart")
if not hrp then break end
melee.tick(hrp)
if sol then sol.blast(hrp) end
task.wait(0.125)
end
end)
melee.greed()
toolBusy=false
if not ok then error(err) end
if not clear and #statues()==0 then allKilled=true end
return true
end
local function setDoors(room,hidden)
if not room then return end
for _,d in room:GetDescendants() do
if d:IsA("BasePart") and (d.Name=="Door1" or d.Name=="Door2") and d.Parent and (d.Parent.Name=="Doors" or d.Parent.Name=="DoorsExtra") then
if hidden then
if not doorOriginals[d] then doorOriginals[d]={d.CanCollide,d.CanQuery,d.CanTouch,d.Transparency} end
d.CanCollide=false
d.CanQuery=false
d.CanTouch=false
d.Transparency=1
else
local o=doorOriginals[d]
if o then
d.CanCollide,d.CanQuery,d.CanTouch,d.Transparency=o[1],o[2],o[3],o[4]
doorOriginals[d]=nil
end
end
end
end
end
local function fight(prompt)
skipIn=false
allKilled=false
local room=CONFIG.Wallless and prompt:FindFirstAncestor("EventRoom") or nil
if room then setDoors(room,true) end
local mine=humanoid()
local savedSpeed=mine and mine.WalkSpeed
if mine and CONFIG.SuperAggro then mine.WalkSpeed=CONFIG.FastWalkSpeed end
setNoclip(true)
local ok,res=pcall(fightInner,prompt,CONFIG.ClearDungeon)
local mobsFolder=workspace:FindFirstChild("Mobs")
if mobsFolder then
for _,m in mobsFolder:GetChildren() do
if m.Name=="StatueTarget" then m.Name="Statue" end
end
end
if room then setDoors(room,false) end
mine=humanoid()
if mine and savedSpeed then mine.WalkSpeed=savedSpeed end
toolBusy=false
guard=nil
aimShared.point=nil
aimShared.part=nil
setNoclip(false)
if not ok then error(res) end
if res and #statues()==1 and not CONFIG.ClearDungeon then skipIn=true end
return res
end
local function fileExists(name)
if isfile then
local ok,res=pcall(isfile,name)
if ok and res then return true end
end
if readfile then
local ok,res=pcall(readfile,name)
return ok and type(res)=="string" and #res>0
end
return false
end
local function ownSource()
if not debug or not debug.getinfo then return nil end
local ok,info=pcall(debug.getinfo,1,"S")
local src=ok and type(info)=="table" and info.source
if type(src)=="string" and #src>5000 and string.find(src,"statueRun",1,true) then return src end
return nil
end
local function saveSelf()
local src=getgenv().sakuraSource
if type(src)=="string" and writefile then
return pcall(writefile,CONFIG.ReloadFile,src)
end
return false
end
local function findReloadFile()
local name=CONFIG.ReloadFile
local dirs={"","kings-ruin-farm/","workspace/"}
for _,dir in dirs do
for _,n in {name,name..".txt"} do
if fileExists(dir..n) then return dir..n end
end
end
local seen={}
local function scan(dir,depth)
if not listfiles then return nil end
local ok,list=pcall(listfiles,dir)
if not ok or type(list)~="table" then return nil end
for _,f in list do
local base=string.match(f,"([^/\\]+)$") or f
local low=string.lower(base)
seen[#seen+1]=f
if string.sub(low,1,7)=="statues" and (string.sub(low,-4)==".lua" or string.sub(low,-4)==".txt") and fileExists(f) then
return f
end
end
if depth>0 then
for _,f in list do
local isDir=false
if isfolder then
local ok2,res=pcall(isfolder,f)
isDir=ok2 and res
end
if isDir then
local found=scan(f,depth-1)
if found then return found end
end
end
end
return nil
end
for _,dir in {"","."} do
local found=scan(dir,2)
if found then return found end
if #seen>0 then break end
end
local src=writefile and ownSource()
if src and pcall(writefile,name,src) and fileExists(name) then
warn("statues: "..name.." was not in the workspace, so I saved a copy of this script there")
return name
end
if #seen>0 then
warn("statues: I could not find "..name.." in the executor workspace, the files I can see: "..table.concat(seen,", ",1,math.min(#seen,25)))
else
warn("statues: I could not find "..name.." in the executor workspace and could not list the folder")
end
return nil
end
local function applyPersist()
if not CONFIG.Persist or persistQueued then return end
if saveSelf() then note("copied this script to "..CONFIG.ReloadFile.." in the workspace") end
local function refuse(text)
CONFIG.Persist=false
refreshGui()
saveConfig()
note(text)
end
local queueFn=queue_on_teleport or (syn and syn.queue_on_teleport) or (fluxus and fluxus.queue_on_teleport) or queueonteleport
if not queueFn then
refuse("persist needs queue_on_teleport, your executor does not have it, persist is off")
return
end
local file=findReloadFile()
if not file then
refuse("persist could not find "..CONFIG.ReloadFile.." in the executor workspace, the console lists the files I can see")
return
end
local ok,err=pcall(queueFn,'if getgenv().sakuraPersistRan then return end getgenv().sakuraPersistRan=true local p=game:GetService("Players") while not p.LocalPlayer do task.wait() end loadstring(readfile('..string.format("%q",file)..'))()')
if not ok then
refuse("queue_on_teleport failed: "..tostring(err))
return
end
persistQueued=true
note("persist is on, the script will start again after the next teleport, using "..file)
end
local function setPersist()
if CONFIG.Persist then
applyPersist()
else
persistQueued=false
if clear_teleport_queue then
pcall(clear_teleport_queue)
note("persist is off")
else
note("persist is off, if your executor cannot clear its teleport queue the script may still start once after the next teleport")
end
end
end
local function refreshRun()
saveSelf()
local file=readfile and loadstring and findReloadFile()
if not file then
note("refresh could not find "..CONFIG.ReloadFile.." in the executor workspace, the console lists the files I can see")
return
end
saveConfig()
note("refreshing with the current settings")
task.spawn(function()
getgenv().statueRun.stop()
task.wait(0.3)
loadstring(readfile(file))()
end)
end
local function mustStay()
return os.clock()-rateLimitedAt<CONFIG.RateLimitWait and game:GetService("Lighting").ClockTime>=CONFIG.StayClock
end
game:GetService("TeleportService").TeleportInitFailed:Connect(function(_,result)
if result==Enum.TeleportResult.Flooded then
rateLimitedAt=os.clock()
if mustStay() then
note("teleports are rate limited and the game clock is "..string.format("%.1f",game:GetService("Lighting").ClockTime)..", staying here for "..CONFIG.RateLimitWait.." seconds")
else
note("teleports are rate limited, retrying as usual")
end
end
end)
local function serverHop(placeId)
if mustStay() then
note("teleports are rate limited and it is late in the game clock, staying here")
return false
end
local ok,body=pcall(function()
return game:HttpGet("https://games.roblox.com/v1/games/"..placeId.."/servers/Public?sortOrder=Asc&limit=100")
end)
if not ok then note("server list failed: "..tostring(body)) return false end
local decoded,data=pcall(function()
return game:GetService("HttpService"):JSONDecode(body)
end)
if not decoded or type(data)~="table" or type(data.data)~="table" then note("server list was not readable") return false end
local options={}
for _,server in data.data do
if server.id~=game.JobId and server.playing and server.maxPlayers and server.playing<server.maxPlayers then
options[#options+1]=server.id
end
end
if #options==0 then note("no other server found") return false end
local sent,err=pcall(function()
game:GetService("TeleportService"):TeleportToPlaceInstance(placeId,options[math.random(#options)],lp)
end)
if not sent then note("server hop failed: "..tostring(err)) return false end
return true
end
local function returnToOpenWorld()
leaving=true
while leaving do
if mustStay() then
note("teleports are rate limited and it is late in the game clock, staying here")
task.wait(CONFIG.RateLimitWait)
else
local ok,err=pcall(function()
game:GetService("TeleportService"):Teleport(CONFIG.OpenWorldPlace)
end)
if not ok then note("teleport to the open world failed: "..tostring(err)) end
task.wait(CONFIG.TeleportRetry)
end
end
end
local function seasonOpen()
local effects=workspace:FindFirstChild("Effects")
local season=effects and effects:FindFirstChild("Season")
if not season then
if not seasonNoted then
seasonNoted=true
note("Workspace.Effects.Season not found, skipping the season check")
end
return true,"unknown"
end
return CONFIG.OpenSeasons[season.Value]==true,season.Value
end
local function queuePoint()
local q=CONFIG.Queue
if q.Zone then
local part=resolvePath(q.Zone)
if part and part:IsA("BasePart") then
return part.Position+Vector3.new(0,part.CanCollide and part.Size.Y/2+3 or 0,0)
end
end
if q.Position then return Vector3.new(q.Position[1],q.Position[2],q.Position[3]) end
return nil
end
local function stayOnPad(point)
local r=root()
if not r or not point then return false end
if (flat(r.Position)-flat(point)).Magnitude>12 or math.abs(r.Position.Y-point.Y)>15 then
r.CFrame=CFrame.new(point)
end
return true
end
local function openWorldMode()
local q=CONFIG.Queue
local waited=os.clock()
while running and not root() and os.clock()-waited<30 do task.wait(0.25) end
if q.Zone or q.Position then
note("open world, going to the ruins queue")
stayOnPad(queuePoint())
end
local effects=workspace:WaitForChild("Effects",10)
if effects then effects:WaitForChild("Season",10) end
local stood=nil
while running do
local open,seasonName=seasonOpen()
if not open then
note("it is "..tostring(seasonName)..", the ruins queue is closed, hopping to another server")
serverHop(CONFIG.OpenWorldPlace)
stood=nil
task.wait(15)
else
if not q.Zone and not q.Position then
note("the season is open but the ruins queue zone is not set up in CONFIG.Queue, send its location")
return
end
if stayOnPad(queuePoint()) then
stood=stood or os.clock()
if os.clock()-stood>=CONFIG.QueueWait then
note("the ruins did not open within "..CONFIG.QueueWait.." seconds, hopping to another server")
serverHop(CONFIG.OpenWorldPlace)
stood=nil
task.wait(15)
end
end
task.wait(0.5)
end
end
end
local function pressButton(button)
if not button then return false end
local fired=false
for _,name in {"MouseButton1Down","MouseButton1Click","Activated"} do
if getconnections then
for _,c in getconnections(button[name]) do
if pcall(function() c:Fire() end) then fired=true end
end
end
end
if not fired and firesignal then
for _,name in {"MouseButton1Down","MouseButton1Click","Activated"} do
if pcall(firesignal,button[name]) then fired=true end
end
end
return fired
end
local function buildGui()
local parent=nil
pcall(function()
parent=(gethui and gethui()) or game:GetService("CoreGui")
end)
local sg=Instance.new("ScreenGui")
sg.Name="StatuesGui"
sg.ResetOnSpawn=false
sg.DisplayOrder=50
local placed=pcall(function()
if parent then
local old=parent:FindFirstChild("StatuesGui")
if old then old:Destroy() end
sg.Parent=parent
end
end)
if not placed or not sg.Parent then sg.Parent=lp:WaitForChild("PlayerGui") end
guiRoot=sg
local frame=Instance.new("Frame")
frame.Name="Main"
frame.Size=UDim2.fromOffset(240,370)
frame.Position=UDim2.new(0,20,0.5,-185)
frame.BackgroundColor3=Color3.fromRGB(22,22,30)
frame.BackgroundTransparency=CONFIG.GuiTransparency
frame.BorderSizePixel=0
frame.Parent=sg
local corner=Instance.new("UICorner")
corner.CornerRadius=UDim.new(0,10)
corner.Parent=frame
local title=Instance.new("TextLabel")
title.Size=UDim2.new(1,0,0,30)
title.BackgroundTransparency=1
title.Font=Enum.Font.GothamBold
title.TextSize=15
title.TextColor3=Color3.fromRGB(240,240,250)
title.Text="Statues"
title.Parent=frame
local rows={
{key="StatueFarm",text="Statue farm",other="ClearDungeon"},
{key="ClearDungeon",text="Clear dungeon",other="StatueFarm"},
{key="CollectChests",text="Chests and mimics"},
{key="SuperAggro",text="Super aggro"},
{key="Wallless",text="Wall less"},
{key="Persist",text="Persist"},
}
local buttons={}
refreshGui=function()
for _,row in rows do
local b=buttons[row.key]
if b then
local on=CONFIG[row.key]==true
b.Text=row.text..": "..(on and "ON" or "OFF")
b.BackgroundColor3=on and Color3.fromRGB(60,150,90) or Color3.fromRGB(70,70,84)
end
end
end
for i,row in rows do
local b=Instance.new("TextButton")
b.Size=UDim2.new(1,-20,0,32)
b.Position=UDim2.new(0,10,0,34+(i-1)*38)
b.BackgroundTransparency=0.15
b.BorderSizePixel=0
b.Font=Enum.Font.GothamMedium
b.TextSize=14
b.TextColor3=Color3.fromRGB(245,245,250)
b.AutoButtonColor=true
b.Parent=frame
local bc=Instance.new("UICorner")
bc.CornerRadius=UDim.new(0,8)
bc.Parent=b
buttons[row.key]=b
b.MouseButton1Click:Connect(function()
CONFIG[row.key]=not CONFIG[row.key]
if CONFIG[row.key] and row.other then CONFIG[row.other]=false end
refreshGui()
saveConfig()
if row.key=="Persist" then setPersist() end
end)
end
local rb=Instance.new("TextButton")
rb.Size=UDim2.new(1,-20,0,32)
rb.Position=UDim2.new(0,10,0,34+#rows*38)
rb.BackgroundColor3=Color3.fromRGB(60,110,170)
rb.BackgroundTransparency=0.15
rb.BorderSizePixel=0
rb.Font=Enum.Font.GothamMedium
rb.TextSize=14
rb.TextColor3=Color3.fromRGB(245,245,250)
rb.AutoButtonColor=true
rb.Text="Refresh"
rb.Parent=frame
local rc=Instance.new("UICorner")
rc.CornerRadius=UDim.new(0,8)
rc.Parent=rb
rb.MouseButton1Click:Connect(refreshRun)
local status=Instance.new("TextLabel")
status.Size=UDim2.new(1,-20,0,56)
status.Position=UDim2.new(0,10,0,34+#rows*38+38)
status.BackgroundTransparency=1
status.Font=Enum.Font.Gotham
status.TextSize=12
status.TextWrapped=true
status.TextXAlignment=Enum.TextXAlignment.Left
status.TextYAlignment=Enum.TextYAlignment.Top
status.TextColor3=Color3.fromRGB(190,190,205)
status.Text="ready"
status.Parent=frame
statusLabel=status
refreshGui()
local dragging=false
local dragStart,startPos
title.Active=true
title.InputBegan:Connect(function(input)
if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then
dragging=true
dragStart=input.Position
startPos=frame.Position
end
end)
title.InputEnded:Connect(function(input)
if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then dragging=false end
end)
guiConn=game:GetService("UserInputService").InputChanged:Connect(function(input)
if dragging and (input.UserInputType==Enum.UserInputType.MouseMovement or input.UserInputType==Enum.UserInputType.Touch) then
local d=input.Position-dragStart
frame.Position=UDim2.new(startPos.X.Scale,startPos.X.Offset+d.X,startPos.Y.Scale,startPos.Y.Offset+d.Y)
end
end)
end
local function reportWorkspace()
local where="the executor workspace"
if listfiles then
for _,dir in {"",".","workspace"} do
local ok,list=pcall(listfiles,dir)
if ok and type(list)=="table" then
for _,f in list do
local base=string.match(f,"([^/\\]+)$") or f
if base==CONFIG_FILE then where=f break end
end
end
if where~="the executor workspace" then break end
end
end
local ex=identifyexecutor and select(1,pcall(identifyexecutor)) and tostring(select(2,pcall(identifyexecutor))) or "unknown executor"
warn("statues: ("..ex..") the config is read and written at: "..where.." , put statues.lua in the same folder")
end
local function syncFromUrl()
local url=CONFIG.UpdateUrl
if type(url)~="string" or url=="" then return end
if not writefile then note("update url is set but your executor has no writefile") return end
local ok,body=pcall(function() return game:HttpGet(url) end)
if not ok or type(body)~="string" or #body<5000 or not string.find(body,"statueRun",1,true) then
note("update url did not return the script, keeping the saved copy")
return
end
local cur=nil
if isfile and readfile and isfile(CONFIG.ReloadFile) then cur=readfile(CONFIG.ReloadFile) end
if cur~=body then
if pcall(writefile,CONFIG.ReloadFile,body) then
note("saved the newest script as "..CONFIG.ReloadFile)
else
note("could not write "..CONFIG.ReloadFile)
end
end
end
pcall(syncFromUrl)
pcall(reportWorkspace)
buildGui()
applyPersist()
local function startAntiIdle()
if not CONFIG.AntiIdle then return end
pcall(function()
if getconnections then
for _,c in getconnections(lp.Idled) do
pcall(function() c:Disable() end)
end
end
end)
local vu=game:GetService("VirtualUser")
idleConn=lp.Idled:Connect(function()
pcall(function()
vu:CaptureController()
vu:ClickButton2(Vector2.new(0,0))
end)
end)
end
startAntiIdle()
if game.PlaceId==CONFIG.OpenWorldPlace then
openWorldMode()
return
end
task.spawn(function()
local sent=0
local startedAt=os.clock()
local missingNoted=false
while alive do
local gui=lp:FindFirstChild("PlayerGui")
local panel=gui and gui:FindFirstChild("SetDifficulty")
local frame=panel and panel:FindFirstChild("DifficultyFrame")
local open=frame and panel.Enabled and frame.Visible
if open then
if sent<12 then
sent=sent+1
local rs=game:GetService("ReplicatedStorage"):FindFirstChild("Remotes")
local remote=rs and rs:FindFirstChild("VoteDifficulty")
if remote then
remote:FireServer(CONFIG.Difficulty)
if sent==1 then note("voted "..CONFIG.Difficulty.." through ReplicatedStorage.Remotes.VoteDifficulty") end
else
if sent==1 then note("VoteDifficulty remote not found, clicking the buttons instead") end
if pressButton(frame:FindFirstChild(CONFIG.Difficulty)) then
task.wait(0.6)
pressButton(frame:FindFirstChild("Vote"))
end
end
end
task.wait(2)
else
sent=0
if not frame and not missingNoted and os.clock()-startedAt>30 then
missingNoted=true
note("the SetDifficulty panel has not shown up after 30 seconds")
end
task.wait(0.5)
end
end
end)
task.spawn(function()
local dead=0
while running do
local hum=humanoid()
local cur=health()
if (hum and hum.Health<=0) or (cur~=nil and cur<=0) then dead+=1 else dead=0 end
if dead>=3 then
note("you died, going back to the open world to queue the ruins again")
running=false
alive=false
cleanup()
returnToOpenWorld()
return
end
task.wait(0.2)
end
end)
task.spawn(function()
while running do
local hum=humanoid()
if hum and hum.Health>0 then
local cur,max=health()
if cur and cur<max*CONFIG.HealBelow then heal() end
if os.clock()-lastGreed>=CONFIG.GreedCheck then
lastGreed=os.clock()
keepGreed()
end
useSpec()
end
task.wait(0.2)
end
end)
task.spawn(function()
while running do
local g=guard
local r=root()
if g and r then
local along=(r.Position-g.door):Dot(g.out)
local drift=(flat(r.Position)-flat(g.spot)).Magnitude
if along<0 or drift>CONFIG.GuardDrift then
r.CFrame=CFrame.new(g.spot)
r.AssemblyLinearVelocity=Vector3.zero
if os.clock()-lastPull>2 then
lastPull=os.clock()
note("pulled "..math.floor(drift).." studs off the spot, teleporting back outside the room")
end
end
end
task.wait(0.1)
end
end)
if not getgenv().statueMouseHooked then
if hookmetamethod and getcallingscript and checkcaller and newcclosure then
getgenv().statueMouseHooked=true
local mouse=lp:GetMouse()
local old
old=hookmetamethod(game,"__index",newcclosure(function(self,key)
if aimShared.point and self==mouse and not checkcaller() then
local cs=getcallingscript()
local tool=cs and cs.Parent
if cs and cs.Name=="Client" and tool and tool.Name=="Soltrak" then
if key=="Hit" or key=="hit" then return CFrame.new(aimShared.point) end
if key=="Target" then return aimShared.part end
if key=="UnitRay" then
local origin=workspace.CurrentCamera.CFrame.Position
return Ray.new(origin,(aimShared.point-origin).Unit)
end
if key=="X" or key=="Y" then
local v=workspace.CurrentCamera:WorldToScreenPoint(aimShared.point)
return math.floor(key=="X" and v.X or v.Y)
end
end
end
return old(self,key)
end))
else
note("hookmetamethod, getcallingscript, checkcaller or newcclosure is missing, the game's own Soltrak bullets will not be redirected to the statues")
end
end
task.spawn(function()
while alive do
local remote=potionRemote("iFrame")
if remote then remote:FireServer() end
task.wait(0.5)
end
end)
task.spawn(function()
while alive do
if CONFIG.HeightSpam then
local tool=findTool("HeightofMagic")
local holder=tool and tool:FindFirstChild("ServerScript")
local remote=holder and holder:FindFirstChild("Charge")
if remote then remote:FireServer() end
end
task.wait(CONFIG.HeightSpamRate)
end
end)
task.spawn(function()
local function clickInventory()
local gui=lp:FindFirstChild("PlayerGui")
local moves=gui and gui:FindFirstChild("Moves")
local menu=moves and moves:FindFirstChild("Menu")
local stuff=menu and menu:FindFirstChild("Stuff")
local button=stuff and stuff:FindFirstChild("Inventory")
if not button then return false end
local fired=false
if firesignal then
for _,name in {"MouseButton1Click","Activated"} do
if pcall(firesignal,button[name]) then fired=true end
end
end
if not fired and getconnections then
for _,c in getconnections(button.Activated) do
if pcall(function() c:Fire() end) then fired=true end
end
end
return fired
end
aimShared.clickInventory=clickInventory
local noted=false
while alive do
local waited=0
while alive and waited<CONFIG.InventoryEvery do
task.wait(1)
waited=waited+1
end
if not alive then break end
if CONFIG.InventoryToggle then
local opened=clickInventory()
task.wait(CONFIG.InventoryOpenFor)
local closed=clickInventory()
if not noted then
noted=true
note(opened and closed and "toggled the inventory (open, then close), repeating every "..CONFIG.InventoryEvery.." seconds" or "PlayerGui.Moves.Menu.Stuff.Inventory not found or could not be clicked")
end
end
end
end)
task.spawn(function()
local lastFire=-1000
local blessingNoted=false
local firedNoted=false
while alive do
local c=lp.Character
local flag=c and c:FindFirstChild("ArmamentConquerors")
local data=lp:FindFirstChild("Data")
local blessing=data and data:FindFirstChild("Blessing")
local tool=findTool(CONFIG.HakiName)
local holder=tool and tool:FindFirstChild("ServerScript")
local remote=holder and holder:FindFirstChild("EnableA")
if c and remote and os.clock()-lastFire>=CONFIG.HakiRetry then
if blessing and blessing.Value~="ConquerorsHaki" and blessing.Value~="Haki" then
if not blessingNoted then
blessingNoted=true
note("Data.Blessing is "..tostring(blessing.Value)..", the game only lets "..CONFIG.HakiName.." cast with the Haki or ConquerorsHaki blessing")
end
elseif not flag or (flag:IsA("BoolValue") and flag.Value==false) then
local blocked=false
for _,n in {"Knocked","Blocking","Stunned","Gripping"} do
local v=c:FindFirstChild(n)
if v and v:IsA("BoolValue") and v.Value then blocked=true end
end
local mana=data and data:FindFirstChild("Mana")
if not blocked and mana and mana.Value>=60 then
lastFire=os.clock()
remote:FireServer()
if not firedNoted then
firedNoted=true
note("casting "..CONFIG.HakiName.." through its own EnableA remote, again whenever Character.ArmamentConquerors is false")
end
end
end
end
task.wait(0.5)
end
end)
task.spawn(function()
local lastExtract=nil
while alive do
local data=lp:FindFirstChild("Data")
local mana=data and data:FindFirstChild("Mana")
if mana and mana.Value<CONFIG.ManaBelow then
local now=os.clock()
if not lastExtract or now-lastExtract>=CONFIG.ManaRetry then
local remote=potionRemote("AethericExtract")
if remote then
lastExtract=now
remote:FireServer()
end
end
end
task.wait(0.2)
end
end)
local function hideWall(d)
if d:IsA("BasePart") and (d.Name=="Wall" or d.Name=="WallBlock") and not d:FindFirstAncestor("TrapStorage") then
if not wallOriginals[d] then wallOriginals[d]={d.CanCollide,d.CanQuery,d.CanTouch,d.Transparency} end
d.CanCollide=false
d.CanQuery=false
d.CanTouch=false
d.Transparency=1
end
end
restoreWalls=function()
if wallConn then wallConn:Disconnect() wallConn=nil end
wallMap=nil
for d,o in wallOriginals do
if d.Parent then d.CanCollide,d.CanQuery,d.CanTouch,d.Transparency=o[1],o[2],o[3],o[4] end
end
table.clear(wallOriginals)
end
task.spawn(function()
while alive do
if CONFIG.Wallless then
local map=workspace:FindFirstChild("GeneratedMap")
if map and wallMap~=map then
if wallConn then wallConn:Disconnect() wallConn=nil end
wallMap=map
for _,d in map:GetDescendants() do hideWall(d) end
wallConn=map.DescendantAdded:Connect(hideWall)
end
elseif wallConn or next(wallOriginals) then
restoreWalls()
end
task.wait(1)
end
end)
local clearedRooms=setmetatable({},{__mode="k"})
local chestTries=setmetatable({},{__mode="k"})
local mimicTries=setmetatable({},{__mode="k"})
local lastHeight=0
local function nextClearTarget()
local map=workspace:FindFirstChild("GeneratedMap")
if not map then return nil end
local r=root()
local best,bestKey=nil,nil
for _,floor in map:GetChildren() do
local n=tonumber(string.match(floor.Name,"^Floor(%d+)$"))
if n then
for _,room in floor:GetChildren() do
if room.Name=="EventRoom" and not clearedRooms[room] then
local complete=room:FindFirstChild("Complete")
if not (complete and complete.Value) then
for _,p in room:GetDescendants() do
if p:IsA("ProximityPrompt") and p.ObjectText=="Open Door" and p.Enabled and p.Parent:IsA("BasePart") then
local d=r and (p.Parent.Position-r.Position).Magnitude or 0
local key=n*10000000+d
if not bestKey or key<bestKey then best,bestKey=p,key end
end
end
end
end
end
end
end
return best
end
local gateTried=setmetatable({},{__mode="k"})
local roomVisits=setmetatable({},{__mode="k"})
local function pendingRoom()
local map=workspace:FindFirstChild("GeneratedMap")
if not map then return nil end
local r=root()
local best,bd=nil,nil
for _,floor in map:GetChildren() do
if string.match(floor.Name,"^Floor%d+$") then
for _,room in floor:GetChildren() do
if room.Name=="EventRoom" and not clearedRooms[room] and (roomVisits[room] or 0)<3 then
local complete=room:FindFirstChild("Complete")
if not (complete and complete.Value) then
local d=r and (room:GetPivot().Position-r.Position).Magnitude or 0
if not bd or d<bd then best,bd=room,d end
end
end
end
end
end
return best
end
local function rememberBossRoom()
local map=workspace:FindFirstChild("GeneratedMap")
local floor3=map and map:FindFirstChild("Floor3")
local arena=floor3 and floor3:FindFirstChild("KingsRuinsArena")
if not arena then return end
local base=arena:FindFirstChild("Base")
if base and base:IsA("BasePart") then
if not bossSpotExact then
bossSpot=base.Position+Vector3.new(0,base.Size.Y/2+5,0)
bossSpotExact=true
note(string.format("recorded the boss room at (%.0f, %.0f, %.0f)",bossSpot.X,bossSpot.Y,bossSpot.Z))
end
elseif not bossSpotExact and arena:IsA("Model") then
local first=bossSpot==nil
bossSpot=arena:GetPivot().Position+Vector3.new(0,5,0)
if first then note("recorded the boss room from its model position, it is not loaded yet") end
end
end
local function bossStep()
local map=workspace:FindFirstChild("GeneratedMap")
local r=root()
if not map or not r then return false end
if not bossReached then
for _,floor in map:GetChildren() do
local exit=floor:FindFirstChild("ExitRoom")
local gate=exit and exit:FindFirstChild("Gate")
local door=gate and gate:FindFirstChild("DoorMain")
local prompt=door and door:FindFirstChildOfClass("ProximityPrompt")
if prompt and prompt.Enabled and (gateTried[prompt] or 0)<3 and fireproximityprompt then
gateTried[prompt]=(gateTried[prompt] or 0)+1
note("opening the exit gate of "..floor.Name)
r=root()
if not r then return false end
r.CFrame=CFrame.new(door.Position+Vector3.new(0,3,0))
task.wait(0.5)
fireproximityprompt(prompt)
task.wait(1)
end
end
end
local floor3=map:FindFirstChild("Floor3")
local arena=floor3 and floor3:FindFirstChild("KingsRuinsArena")
local base=arena and arena:FindFirstChild("Base")
if not base and bossSpot then
note("the boss arena is not loaded, going to the spot recorded for it")
local home=r.CFrame
local platform=Instance.new("Part")
platform.Anchored=true
platform.CanCollide=true
platform.Transparency=1
platform.Size=Vector3.new(30,1,30)
platform.CFrame=CFrame.new(bossSpot-Vector3.new(0,3.5,0))
platform.Parent=workspace
r.CFrame=CFrame.new(bossSpot)
r.AssemblyLinearVelocity=Vector3.zero
local began=os.clock()
while running and not base and os.clock()-began<CONFIG.BossRoomWait do
task.wait(0.25)
local f3=map:FindFirstChild("Floor3")
local ar=f3 and f3:FindFirstChild("KingsRuinsArena")
base=ar and ar:FindFirstChild("Base")
end
platform:Destroy()
rememberBossRoom()
if not base then
r=root()
if r then r.CFrame=anchor or home end
end
end
if not base then
note("the boss arena is not loaded, cannot go to the boss room")
return false
end
if not bossReached then
r=root()
if r then r.CFrame=CFrame.new(base.Position+Vector3.new(0,base.Size.Y/2+5,0)) end
bossReached=true
note("every statue room is done, you are in the boss room")
end
return true
end
local function castHeight(tool)
local holder=tool:FindFirstChild("ServerScript")
local charge=holder and holder:FindFirstChild("Charge")
if not charge then return false end
charge:FireServer()
lastHeight=os.clock()
return true
end
local function holdGreed()
local c=lp.Character
local hum=humanoid()
if not c or not hum or c:FindFirstChild("Greed") then return end
local greed=lp.Backpack:FindFirstChild("Greed")
if greed then
hum:EquipTool(greed)
task.wait(0.2)
end
end
local function groundPoint(point)
local r=root()
local hum=humanoid()
local params=RaycastParams.new()
params.FilterType=Enum.RaycastFilterType.Exclude
local ignore={}
if lp.Character then ignore[#ignore+1]=lp.Character end
local mobs=workspace:FindFirstChild("Mobs")
if mobs then ignore[#ignore+1]=mobs end
params.FilterDescendantsInstances=ignore
local hit=workspace:Raycast(point+Vector3.new(0,3,0),Vector3.new(0,-120,0),params)
if not hit then return nil end
local lift=(hum and hum.HipHeight or 2)+(r and r.Size.Y/2 or 1)
return Vector3.new(point.X,hit.Position.Y+lift,point.Z)
end
local function behindOf(hrp)
local look=Vector3.new(hrp.CFrame.LookVector.X,0,hrp.CFrame.LookVector.Z)
if look.Magnitude<0.1 then return nil end
return -look.Unit
end
local function dashTo(point,timeout)
local mine=humanoid()
if not mine then return end
local saved=mine.WalkSpeed
mine.WalkSpeed=CONFIG.FastWalkSpeed
pcall(function()
local began=os.clock()
while running and os.clock()-began<timeout do
local r=root()
if not r then break end
if (flat(r.Position)-flat(point)).Magnitude<=3 then break end
mine:MoveTo(point)
task.wait(0.05)
end
end)
mine.WalkSpeed=saved
end
local function killMimic(mimic)
mimicTries[mimic]=(mimicTries[mimic] or 0)+1
local tool=lp.Backpack:FindFirstChild("HeightofMagic") or (lp.Character and lp.Character:FindFirstChild("HeightofMagic"))
if not tool then
note("Height of Magic is not in your Backpack, put it in a Sorcery tool slot, skipping the mimics")
mimicTries[mimic]=999
return
end
while toolBusy and running do task.wait(0.1) end
toolBusy=true
local ok,err=pcall(function()
holdGreed()
local ic=mimic:FindFirstChild("IdleCollision")
local prompt=ic and ic:FindFirstChildOfClass("ProximityPrompt")
local safe=mimic:FindFirstChild("Safe")
local mrp=mimic:FindFirstChild("HumanoidRootPart")
local function opened()
return not prompt or not prompt.Parent or not prompt.Enabled or (safe and safe.Value==false) or (mrp and not mrp.Anchored)
end
local openedAt=mrp and mrp.Position
if prompt and not opened() then
note("opening a mimic")
local r=root()
if not r then return end
local spot=groundPoint(prompt.Parent.Position)
if not spot then
note("no ground found under a mimic, skipping it")
mimicTries[mimic]=999
return
end
r.CFrame=CFrame.new(spot)
r.AssemblyLinearVelocity=Vector3.zero
task.wait(0.4)
openedAt=mrp and mrp.Position
if fireproximityprompt then fireproximityprompt(prompt) end
local began=os.clock()
while os.clock()-began<2 and not opened() do task.wait(0.2) end
if not opened() then
pcall(function()
prompt:InputHoldBegin()
task.wait(prompt.HoldDuration+0.1)
prompt:InputHoldEnd()
end)
task.wait(0.5)
end
end
local hrp=mimic:FindFirstChild("HumanoidRootPart")
local r=root()
if hrp and r then
local dir=behindOf(hrp)
if not dir then
local away=flat(r.Position-hrp.Position)
dir=away.Magnitude>0.1 and away.Unit or Vector3.new(0,0,1)
end
local far=groundPoint(hrp.Position+dir*CONFIG.MimicDash)
if far then
note("the mimic is open, dashing away from it")
dashTo(far,2)
else
note("no ground found behind the mimic, not dashing")
end
end
local sword=findSword()
local greedTool=lp.Backpack:FindFirstChild("Greed") or (lp.Character and lp.Character:FindFirstChild("Greed"))
local melee=nil
local swordUntil=0
local solMimic=nil
if sword and greedTool and sword:FindFirstChild("SwordScript") then
melee=newMelee(sword,greedTool,true)
solMimic=newSoltrak()
local h0=mimic:FindFirstChild("HumanoidRootPart")
if solMimic and h0 then pcall(solMimic.charge,h0,greedTool) end
else
note(CONFIG.SwordName.." or Greed was not found, the mimic fight uses Height of Magic only")
end
note("blasting the mimic with Soltrak and swinging "..CONFIG.SwordName..", Height of Magic once it has moved")
local startedAt=os.clock()
local heightUntil=0
local heightReady=false
local began=os.clock()
while running and os.clock()-began<CONFIG.MimicTimeout do
local mh=mimic:FindFirstChildOfClass("Humanoid")
local h=mimic:FindFirstChild("HumanoidRootPart")
if not mimic.Parent or not h or (mh and mh.Health<=0) then
note("the mimic is dead")
return
end
local me=root()
local mine=humanoid()
if not me or not mine then return end
local now=os.clock()
if solMimic then solMimic.blast(h) end
if melee and not (CONFIG.HeightSpam==false and heightReady and now-lastHeight<CONFIG.HeightHold) then melee.tick(h) end
if not heightReady then
if openedAt and (h.Position-openedAt).Magnitude>3 then
heightReady=true
elseif now-startedAt>=CONFIG.MimicIframeWait then
heightReady=true
note("the mimic did not move within "..CONFIG.MimicIframeWait.." seconds, casting Height anyway")
end
end
if not CONFIG.HeightSpam and heightReady and now-lastHeight>=CONFIG.HeightRetry then
if tool.Parent~=lp.Character then
mine:EquipTool(tool)
task.wait(0.2)
end
me.CFrame=CFrame.lookAt(me.Position,Vector3.new(h.Position.X,me.Position.Y,h.Position.Z))
castHeight(tool)
heightUntil=os.clock()+CONFIG.HeightHold
elseif not melee and now>=heightUntil then
holdGreed()
end
task.wait(0.125)
end
note("the mimic did not die within "..CONFIG.MimicTimeout.." seconds, ignoring this one from now on")
mimicTries[mimic]=999
mimic.Name="IgnoredMimic"
end)
aimShared.point=nil
aimShared.part=nil
pcall(holdGreed)
toolBusy=false
if not ok then note("mimic failed: "..tostring(err)) end
end
local chestSkips={}
local chestSkipNoted=setmetatable({},{__mode="k"})
local chestFailed={}
local function nearSkippedChest(pos)
for _,p in chestSkips do
if (p-pos).Magnitude<=CONFIG.ChestSkipRadius then return true end
end
return false
end
local function takeChestInner(chest)
chestTries[chest.model]=(chestTries[chest.model] or 0)+1
local r=root()
if not r then return end
local cp=chest.part.Position
local spot=cp+Vector3.new(0,3,0)
if inTrap(spot) then
note("a trap is on top of a chest, skipping it")
chestTries[chest.model]=999
return
end
local origName=chest.model.Name
note(string.format("collecting chest %s at (%.0f, %.0f, %.0f), try %d",chest.model.Name,cp.X,cp.Y,cp.Z,chestTries[chest.model]))
r.CFrame=CFrame.new(spot)
task.wait(0.4)
local claimed=chest.model:FindFirstChild("Claimed")
local function taken()
return not chest.model.Parent or not chest.prompt.Enabled or (claimed and claimed.Value)
end
local began=os.clock()
local held=false
while running and not taken() and os.clock()-began<CONFIG.ChestTimeout do
if fireproximityprompt then fireproximityprompt(chest.prompt) end
local waited=os.clock()
while os.clock()-waited<2 and not taken() do task.wait(0.2) end
if not taken() and not held and os.clock()-began<CONFIG.ChestTimeout then
held=true
pcall(function()
chest.prompt:InputHoldBegin()
task.wait(chest.prompt.HoldDuration+0.1)
chest.prompt:InputHoldEnd()
end)
task.wait(0.5)
end
end
if not taken() then
local rr=root()
local dist=rr and (rr.Position-cp).Magnitude or -1
note(string.format("chest %s at (%.0f, %.0f, %.0f) did not open within %s seconds (prompt enabled %s, claimed %s, you are %.0f studs away), ignoring it from now on",chest.model.Name,cp.X,cp.Y,cp.Z,tostring(CONFIG.ChestTimeout),tostring(chest.prompt.Enabled),tostring(claimed and claimed.Value),dist))
chestTries[chest.model]=999
chest.model.Name="IgnoredChest"
chestSkips[#chestSkips+1]=cp
note(string.format("logged the position of the chest that would not open, %d logged",#chestSkips))
chestFailed[#chestFailed+1]={model=chest.model,name=origName,pos=cp}
if #chestFailed>=CONFIG.ChestFailLimit then
note(#chestFailed.." different chests would not open in a row, toggling the inventory, casting Height of Magic and trying them again")
if aimShared.clickInventory then
aimShared.clickInventory()
task.wait(CONFIG.InventoryOpenFor)
aimShared.clickInventory()
end
local tool=findTool("HeightofMagic")
local mine=humanoid()
if tool and mine then
if tool.Parent~=lp.Character then
mine:EquipTool(tool)
task.wait(0.2)
end
castHeight(tool)
task.wait(1)
holdGreed()
else
note("Height of Magic not found in the Backpack")
end
for _,f in chestFailed do
if f.model.Parent then
f.model.Name=f.name
chestTries[f.model]=nil
chestSkipNoted[f.model]=nil
end
for i=#chestSkips,1,-1 do
if chestSkips[i]==f.pos then table.remove(chestSkips,i) end
end
end
chestFailed={}
end
else
note(string.format("chest %s at (%.0f, %.0f, %.0f) is taken after %.1f seconds",chest.model.Name,cp.X,cp.Y,cp.Z,os.clock()-began))
end
end
local function takeChest(chest)
while toolBusy and running do task.wait(0.1) end
toolBusy=true
local ok,err=pcall(function()
holdGreed()
takeChestInner(chest)
end)
toolBusy=false
if not ok then note("chest failed: "..tostring(err)) end
end
local function collectStep()
if not healthy() then return false end
local r=root()
if not r then return false end
local options={}
local mobs=workspace:FindFirstChild("Mobs")
if mobs then
for _,m in mobs:GetChildren() do
if m.Name=="DungeonMimicChest" and (mimicTries[m] or 0)<CONFIG.MimicTries then
local hum=m:FindFirstChildOfClass("Humanoid")
local hrp=m:FindFirstChild("HumanoidRootPart")
if hrp and (not hum or hum.Health>0) then options[#options+1]={mimic=m,pos=hrp.Position} end
end
end
end
local folder=workspace:FindFirstChild("Chests")
if folder then
for _,m in folder:GetChildren() do
local center=m:FindFirstChild("Center")
local prompt=center and center:FindFirstChildOfClass("ProximityPrompt")
local claimed=m:FindFirstChild("Claimed")
if prompt and prompt.Enabled and not (claimed and claimed.Value) and (chestTries[m] or 0)<CONFIG.ChestTries then
if nearSkippedChest(center.Position) then
if not chestSkipNoted[m] then
chestSkipNoted[m]=true
local sp=center.Position
note(string.format("skipping chest %s at (%.0f, %.0f, %.0f), it is within %s studs of a chest that would not open",m.Name,sp.X,sp.Y,sp.Z,tostring(CONFIG.ChestSkipRadius)))
end
else
options[#options+1]={model=m,part=center,prompt=prompt,pos=center.Position}
end
end
end
end
local best,bestDist=nil,math.huge
for _,o in options do
local d=(o.pos-r.Position).Magnitude
if d<bestDist then best,bestDist=o,d end
end
if not best then return false end
if best.mimic then killMimic(best.mimic) else takeChest(best) end
return true
end
local function arenaInfo()
local map=workspace:FindFirstChild("GeneratedMap")
local f3=map and map:FindFirstChild("Floor3")
local ar=f3 and f3:FindFirstChild("KingsRuinsArena")
local inner=ar and ar:FindFirstChild("Arena")
if inner then
local best=nil
for _,p in inner:GetDescendants() do
if p:IsA("BasePart") and p.Size.X>=300 and p.Size.Z>=300 then
if not best or p.Position.Y<best.Position.Y then best=p end
end
end
if best then return best.Position,math.min(best.Size.X/2,best.Size.Z/2,CONFIG.Arena.Radius) end
end
local c=CONFIG.Arena.Center
return Vector3.new(c[1],c[2],c[3]),CONFIG.Arena.Radius
end
local function findBoss()
local mobs=workspace:FindFirstChild("Mobs")
if not mobs then return nil end
local pick=nil
for _,m in mobs:GetChildren() do
if m:IsA("Model") and m:FindFirstChild("HumanoidRootPart") then
if m.Name==CONFIG.BossName then return m end
local b=m:FindFirstChild("Boss")
if not pick and b and b:IsA("BoolValue") and b.Value and m.Name~="Statue" and m.Name~="StatueTarget" and m.Name~="DungeonMimicChest" and m.Name~="IgnoredMimic" then pick=m end
end
end
return pick
end
local function bossDead(m)
if not m or not m.Parent then return true end
local hv=m:FindFirstChild("Health")
if hv and hv:IsA("IntValue") and hv.Value<=0 then return true end
local h=m:FindFirstChildOfClass("Humanoid")
if h and h.Health<=0 then return true end
return false
end
local function watchCollapse()
if collapseConn then return end
local rs=game:GetService("ReplicatedStorage")
local remotes=rs:FindFirstChild("Remotes")
local ev=remotes and remotes:FindFirstChild("InfernalCollapse")
if not ev then
note("ReplicatedStorage.Remotes.InfernalCollapse not found, the black hole will not be dodged")
return
end
collapseConn=ev.OnClientEvent:Connect(function(a0,a1,a2,a3)
if a3~=nil and a3~="Mob" then return end
local hole=nil
if typeof(a2)=="CFrame" then hole=a2.Position
elseif typeof(a1)=="CFrame" then hole=a1.Position
elseif typeof(a0)=="CFrame" then hole=a0.Position end
if hole then collapse={t=os.clock(),hole=hole} end
end)
end
local function collapseClones()
local pr=workspace:FindFirstChild("Projectiles")
if not pr then return false end
for _,c in pr:GetChildren() do
if string.find(c.Name,"InfernalCollapse",1,true)==1 then return true end
end
return false
end
local function dodgeSpot(hole,center,radius)
local c=flat(center)
local dir=c-flat(hole)
if dir.Magnitude<5 then dir=Vector3.new(1,0,0) end
dir=dir.Unit
local p=c+dir*radius*CONFIG.CollapseSide
local g=groundPoint(Vector3.new(p.X,center.Y+8,p.Z))
return g or Vector3.new(p.X,center.Y+5,p.Z)
end
local function arrowMatch(d)
local a=CONFIG.Arrow
if not a.Name and not a.Class then return false end
if a.Name and d.Name~=a.Name then return false end
if a.Class and not d:IsA(a.Class) then return false end
if d:FindFirstAncestor("TrapStorage") then return false end
return d:IsA("BasePart") or d:IsA("Model")
end
local function watchArrows()
local map=workspace:FindFirstChild("GeneratedMap")
if arrowAdd or not map then return end
for _,d in map:GetDescendants() do
if arrowMatch(d) then arrowSet[d]=true end
end
arrowAdd=map.DescendantAdded:Connect(function(d)
if arrowMatch(d) then arrowSet[d]=true end
end)
arrowRemove=map.DescendantRemoving:Connect(function(d)
arrowSet[d]=nil
end)
end
local function arrowPose(d)
local cf=nil
if d:IsA("BasePart") then cf=d.CFrame elseif d:IsA("Model") then cf=d:GetPivot() end
if not cf then return nil end
local dir=cf.LookVector
if CONFIG.Arrow.Flip then dir=-dir end
return cf.Position,Vector3.new(dir.X,0,dir.Z)
end
local function scanArrowCandidates()
local count=0
local mine=lp.Character
local function check(parent)
if not parent then return end
for _,d in parent:GetDescendants() do
if count>=40 then return end
if not (mine and d:IsDescendantOf(mine)) and not d:IsDescendantOf(lp.Backpack) and not d:FindFirstAncestor("TrapStorage") then
local low=string.lower(d.Name)
if string.find(low,"arrow",1,true) or string.find(low,"direction",1,true) or string.find(low,"guide",1,true) or string.find(low,"pointer",1,true) then
count+=1
warn("statues: arrow candidate ["..d.ClassName.."] "..d:GetFullName())
end
end
end
end
check(workspace)
check(lp:FindFirstChild("PlayerGui"))
if count==0 then warn("statues: no arrow candidate found in workspace or PlayerGui, send me what the arrows are called or look like") end
end
local function routeGoal()
local map=workspace:FindFirstChild("GeneratedMap")
if not map then return false end
local f3=map:FindFirstChild("Floor3")
local ar=f3 and f3:FindFirstChild("KingsRuinsArena")
if ar and ar:FindFirstChild("Base") then return true end
for _,floor in map:GetChildren() do
local exit=floor:FindFirstChild("ExitRoom")
local gate=exit and exit:FindFirstChild("Gate")
local door=gate and gate:FindFirstChild("DoorMain")
local prompt=door and door:FindFirstChildOfClass("ProximityPrompt")
if prompt and prompt.Enabled and (gateTried[prompt] or 0)<3 then return true end
end
return false
end
local function stopFollow(text)
note(text)
task.wait(3)
return false
end
local function followArrows()
local a=CONFIG.Arrow
if not a.Name and not a.Class then
if not arrowNoted then
arrowNoted=true
note("the boss room is not loaded and CONFIG.Arrow is not set, listing arrow candidates in the console")
scanArrowCandidates()
end
task.wait(2)
return false
end
watchArrows()
local began=os.clock()
local visited={}
local heading=nil
local misses=0
while running and os.clock()-began<CONFIG.ArrowFollowTimeout do
if routeGoal() then return true end
local r=root()
if not r then return false end
local best,bestDist,bestPos,bestDir=nil,math.huge,nil,nil
for d in arrowSet do
if d.Parent and not visited[d] then
local pos,dir=arrowPose(d)
if pos then
local dist=(pos-r.Position).Magnitude
if dist<bestDist and dist<=CONFIG.ArrowSight then best,bestDist,bestPos,bestDir=d,dist,pos,dir end
end
end
end
local target=nil
if best then
visited[best]=true
misses=0
if bestDir.Magnitude>0.1 then heading=bestDir.Unit end
target=bestPos
elseif heading then
misses+=1
if misses>CONFIG.ArrowMisses then
return stopFollow("no arrow in sight after "..CONFIG.ArrowMisses.." steps ahead, stopped following")
end
target=r.Position+heading*CONFIG.ArrowStep
else
return stopFollow("no arrow in sight, stopped following")
end
local spot=groundPoint(target) or (target+Vector3.new(0,3,0))
if inTrap(spot) then spot=safeSpot(spot,heading or Vector3.new(0,0,1)) end
if spot then
r.CFrame=CFrame.new(spot)
r.AssemblyLinearVelocity=Vector3.zero
end
task.wait(0.4)
end
return stopFollow("followed arrows for "..CONFIG.ArrowFollowTimeout.." seconds without reaching the boss room")
end
local function bossDoorPrompt(arena)
local doors=arena:FindFirstChild("Doors")
local main=doors and doors:FindFirstChild("DoorMain")
local prompt=main and main:FindFirstChildOfClass("ProximityPrompt")
if prompt then return prompt end
for _,d in arena:GetDescendants() do
if d:IsA("ProximityPrompt") and d.Parent:IsA("BasePart") and (d.ObjectText=="Open Door" or d:FindFirstAncestor("Doors")) then return d end
end
return nil
end
local function openBossDoor()
if bossDoorHandled then return end
local map=workspace:FindFirstChild("GeneratedMap")
local floor3=map and map:FindFirstChild("Floor3")
local arena=floor3 and floor3:FindFirstChild("KingsRuinsArena")
local r=root()
if not arena or not r then return end
local back=r.CFrame
local platform=Instance.new("Part")
platform.Anchored=true
platform.CanCollide=true
platform.Transparency=1
platform.Size=Vector3.new(30,1,30)
platform.Parent=workspace
local function stand(point)
platform.CFrame=CFrame.new(point-Vector3.new(0,3.5,0))
local rr=root()
if rr then
rr.CFrame=CFrame.new(point)
rr.AssemblyLinearVelocity=Vector3.zero
end
end
local ok,err=pcall(function()
local prompt=bossDoorPrompt(arena)
if not prompt then
local doors=arena:FindFirstChild("Doors")
if doors then
note("the boss door is not loaded, going to it")
stand(doors:GetPivot().Position+Vector3.new(0,3,0))
local began=os.clock()
while running and not prompt and os.clock()-began<CONFIG.BossDoorWait do
task.wait(0.25)
prompt=bossDoorPrompt(arena)
end
end
end
if not prompt then
note("no boss door prompt found, fighting without opening one")
elseif not fireproximityprompt then
note("fireproximityprompt is missing, cannot open the boss door")
else
while running and prompt.Parent and prompt.Enabled and (aimShared.bossDoorAttempts or 0)<CONFIG.BossDoorResetAfter do
aimShared.bossDoorAttempts=(aimShared.bossDoorAttempts or 0)+1
local n=aimShared.bossDoorAttempts
if n<=CONFIG.BossDoorTries then
stand(prompt.Parent.Position+Vector3.new(0,3,0))
task.wait(0.5)
fireproximityprompt(prompt)
else
note("boss door attempt "..n.." of "..CONFIG.BossDoorResetAfter..", walking to the door and interacting")
stand(prompt.Parent.Position+prompt.Parent.CFrame.LookVector*12+Vector3.new(0,3,0))
task.wait(0.4)
local mine=humanoid()
local walkStart=os.clock()
while running and mine and os.clock()-walkStart<CONFIG.BossDoorWalkTime do
local rr=root()
if not rr or (Vector3.new(rr.Position.X,0,rr.Position.Z)-Vector3.new(prompt.Parent.Position.X,0,prompt.Parent.Position.Z)).Magnitude<=5 then break end
mine:MoveTo(prompt.Parent.Position)
task.wait(0.2)
end
fireproximityprompt(prompt)
task.wait(0.3)
pcall(function()
prompt:InputHoldBegin()
task.wait(prompt.HoldDuration+0.1)
prompt:InputHoldEnd()
end)
end
local began=os.clock()
while running and prompt.Parent and prompt.Enabled and os.clock()-began<2 do task.wait(0.2) end
end
if prompt.Parent and prompt.Enabled then
if (aimShared.bossDoorAttempts or 0)>=CONFIG.BossDoorResetAfter then
note("the boss door would not open after "..CONFIG.BossDoorResetAfter.." tries, resetting")
aimShared.bossDoorReset=true
end
else
note("the boss door is open")
end
end
end)
platform:Destroy()
local rr=root()
if rr then
rr.CFrame=back
rr.AssemblyLinearVelocity=Vector3.zero
end
bossDoorHandled=true
if not ok then note("boss door failed: "..tostring(err)) end
end
local function bossFight()
local r=root()
local c=lp.Character
local hum=humanoid()
local data=lp:FindFirstChild("Data")
if not r or not hum or not data then note("no character or Data folder") return false end
local sword=findSword()
local greed=c:FindFirstChild("Greed") or lp.Backpack:FindFirstChild("Greed")
if not sword or not greed then note(CONFIG.SwordName.." and Greed must both be in the Backpack") return false end
if not sword:FindFirstChild("SwordScript") then note(CONFIG.SwordName..".SwordScript not found") return false end
local melee=newMelee(sword,greed,true,true)
local sol=newSoltrak()
watchCollapse()
collapse=nil
local center,radius=arenaInfo()
local savedSuper=CONFIG.SuperAggro
local savedSpeed=hum.WalkSpeed
CONFIG.SuperAggro=true
refreshGui()
hum.WalkSpeed=CONFIG.FastWalkSpeed
bossActive=true
setNoclip(true)
guard=nil
local result=false
local ok,err=pcall(function()
local home=groundPoint(Vector3.new(center.X,center.Y+8,center.Z))
anchor=CFrame.new(home or (center+Vector3.new(0,5,0)))
aimShared.bossDoorAttempts=0
aimShared.bossDoorReset=false
openBossDoor()
if aimShared.bossDoorReset then result=true return end
local lastDoorCheck=os.clock()
local lastSpec=0
local specNoted=false
local started=os.clock()
local boss=nil
local seenAlive=false
local dodging=false
local dodgeAt=nil
note("waiting for the boss")
while running do
local b=findBoss()
local now=os.clock()
local rr=root()
if rr and collapse then
if not dodging then
if now-collapse.t<CONFIG.CollapseMax then
dodgeAt=dodgeSpot(collapse.hole,center,radius)
dodging=true
note("Infernal Collapse, going to the other side of the room until it is gone")
rr.CFrame=CFrame.new(dodgeAt)
rr.AssemblyLinearVelocity=Vector3.zero
else
collapse=nil
end
else
if (flat(rr.Position)-flat(dodgeAt)).Magnitude>12 then
rr.CFrame=CFrame.new(dodgeAt)
rr.AssemblyLinearVelocity=Vector3.zero
end
local elapsed=now-collapse.t
if elapsed>=CONFIG.CollapseMax or (elapsed>=CONFIG.CollapseMin and not collapseClones()) then
dodging=false
collapse=nil
note("Infernal Collapse is gone, back to the boss")
end
end
elseif dodging then
dodging=false
end
if b then
if boss~=b then
boss=b
seenAlive=false
note("boss found: "..b.Name)
end
if not bossDead(b) then
local hrp=b:FindFirstChild("HumanoidRootPart")
if not seenAlive then
seenAlive=true
if sol and hrp then
while toolBusy and running do task.wait(0.1) end
toolBusy=true
pcall(sol.charge,hrp,greed)
toolBusy=false
end
end
if hrp then
if sol then sol.blast(hrp) end
if dodging then
melee.greed()
else
melee.tick(hrp)
if CONFIG.BossSpec and not recoverState.on and now-lastSpec>=CONFIG.SpecEvery then
local park=lp.PlayerGui:FindFirstChild("Parkour")
local holder=park and park:FindFirstChild("Script")
local specRemote=holder and holder:FindFirstChild("SakuraBlossom")
local specs=park and park:FindFirstChild("Specs")
local reload=specs and specs:FindFirstChild("SpecReload")
local mana=data:FindFirstChild("Mana")
local held=lp.Character and lp.Character:FindFirstChild(CONFIG.SwordName)
if specRemote and held and mana and mana.Value>=CONFIG.SpecMana and (not reload or reload.Value==0) then
lastSpec=now
specRemote:FireServer(hrp.Position)
if not specNoted then
specNoted=true
note("using the "..CONFIG.SwordName.." spec (V) on the boss through PlayerGui.Parkour.Script.SakuraBlossom, about every "..CONFIG.SpecEvery.." seconds")
end
end
end
end
end
elseif seenAlive then
note("the boss went down, going back to the open world")
result=true
return
end
else
aimShared.point=nil
aimShared.part=nil
if boss and seenAlive then
note("the boss is gone, going back to the open world")
result=true
return
end
boss=nil
if not seenAlive and os.clock()-lastDoorCheck>=CONFIG.BossDoorRecheck then
lastDoorCheck=os.clock()
bossDoorHandled=false
note("no boss yet, checking the boss door again")
openBossDoor()
if aimShared.bossDoorReset then result=true return end
end
end
if not seenAlive and now-started>=CONFIG.BossFindTimeout then
note("no living boss showed up within "..CONFIG.BossFindTimeout.." seconds")
return
end
task.wait(0.125)
end
end)
bossActive=false
setNoclip(false)
aimShared.point=nil
aimShared.part=nil
toolBusy=false
local mine=humanoid()
if mine then mine.WalkSpeed=savedSpeed end
CONFIG.SuperAggro=savedSuper
refreshGui()
if not ok then note("boss fight failed: "..tostring(err)) end
return result
end
task.spawn(function()
if CONFIG.LeaveIfOthers then
if not game:IsLoaded() then game.Loaded:Wait() end
task.wait(CONFIG.PlayerCheckDelay)
if running and #players:GetPlayers()>1 then
note("another player is in this server, going back to the open world")
running=false
alive=false
cleanup()
returnToOpenWorld()
return
end
end
local misses=0
while running do
local ok,err=pcall(function()
local list=statues()
watchTraps()
startSpot()
rememberBossRoom()
if #list~=1 then skipIn=false end
if #list==0 and CONFIG.CollectChests and collectStep() then return end
if not CONFIG.StatueFarm and not CONFIG.ClearDungeon then
setStatus("idle, both modes are off")
task.wait(0.5)
return
end
local prompt=nearestDoor(300,false)
if #list==0 then
local usable=nearestDoor(300,true) or nearestDoor(math.huge,true)
if usable then
if prompt and usable~=prompt then note("that door is used up, moving to another room's door") end
prompt=usable
end
end
if not prompt and lastDoorPos and lastDoorOut and not CONFIG.ClearDungeon then
local r=root()
if r then
note("door not loaded, going back to where it was")
r.CFrame=CFrame.new(lastDoorPos+lastDoorOut*CONFIG.BehindDoor+Vector3.new(0,3,0))
task.wait(3)
prompt=nearestDoor(300,false)
end
end
if prompt then
lastDoorPos=prompt.Parent.Position
local _,o=layout(prompt)
lastDoorOut=o
end
local hum=humanoid()
local cur=health()
if cur==nil and not healthNoted then
healthNoted=true
note("Character.Health not found, the health guard is off")
end
if hum and hum.Health>0 and not healthy() and #list<(CONFIG.ClearDungeon and 1 or 2) then
skipIn=false
if not recoverInPlace() then running=false end
return
end
local need=CONFIG.ClearDungeon and 1 or 2
local state=#list>=need and (CONFIG.ClearDungeon and "statues, killing them one at a time" or "two statues, fighting") or #list==1 and "one statue, despawning it" or "no statues, opening the door"
if state~=lastState then
lastState=state
note(state)
end
if #list>=need then
if not prompt then note("no event room door known, stand near one first") running=false return end
if not fight(prompt) then running=false end
if allKilled and not CONFIG.ClearDungeon then
allKilled=false
note("every statue is dead, going back to the open world to queue again")
running=false
alive=false
task.spawn(returnToOpenWorld)
return
end
if CONFIG.ClearDungeon and #statues()==0 then
local room=prompt:FindFirstAncestor("EventRoom")
if room then
clearedRooms[room]=true
note("room cleared, moving on")
end
end
return
end
if #list==1 then
if not prompt then note("no event room door within 300 studs") running=false return end
local skip=skipIn
skipIn=false
if skip then note("one statue left after the kill, teleporting back without going in") end
despawn(prompt,false,skip)
return
end
if CONFIG.ClearDungeon then
local target=nextClearTarget()
if not target and not bossReached then
local pend=pendingRoom()
if pend then
roomVisits[pend]=(roomVisits[pend] or 0)+1
note("no door loaded but an event room is not done yet, going to it before the boss ("..roomVisits[pend].."/3)")
local rr=root()
if rr then
local at=pend:GetPivot().Position+Vector3.new(0,6,0)
local plat=Instance.new("Part")
plat.Anchored=true
plat.Transparency=1
plat.Size=Vector3.new(30,1,30)
plat.CFrame=CFrame.new(at-Vector3.new(0,3.5,0))
plat.Parent=workspace
rr.CFrame=CFrame.new(at)
rr.AssemblyLinearVelocity=Vector3.zero
task.wait(4)
plat:Destroy()
end
return
end
end
if not target then
if not bossStep() then
followArrows()
return
end
if bossFight() then
note(aimShared.bossDoorReset and "the boss door would not open, going back to the open world to queue again" or "the boss is dead, going back to the open world to queue again")
running=false
alive=false
task.spawn(returnToOpenWorld)
return
end
return
end
prompt=target
end
if not prompt or not prompt.Enabled then
misses+=1
if misses>=5 then note("no enabled Open Door prompt loaded anywhere after 5 tries, stopped") running=false end
task.wait(2)
return
end
misses=0
if openDoor(prompt) then
aimShared.doorFails=0
else
aimShared.doorFails=(aimShared.doorFails or 0)+1
note("door fired but no statue appeared ("..aimShared.doorFails.." in a row)")
if aimShared.doorFails>CONFIG.DoorFailLimit then
aimShared.doorFails=0
note("the door failed more than "..CONFIG.DoorFailLimit.." times, toggling the inventory and casting Height of Magic")
if aimShared.clickInventory then
aimShared.clickInventory()
task.wait(CONFIG.InventoryOpenFor)
aimShared.clickInventory()
end
local tool=findTool("HeightofMagic")
local mine=humanoid()
if tool and mine then
if tool.Parent~=lp.Character then
mine:EquipTool(tool)
task.wait(0.2)
end
castHeight(tool)
task.wait(1)
holdGreed()
else
note("Height of Magic not found in the Backpack")
end
end
task.wait(2)
end
end)
if not ok then note(""..tostring(err)) task.wait(2) end
task.wait(1)
end
cleanup()
local r=root()
if r then r.Anchored=false end
end)

]===]
local fn,err=loadstring(getgenv().sakuraSource)
if not fn then error("statues_sakura: "..tostring(err)) end
fn()
