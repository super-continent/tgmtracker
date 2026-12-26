local tgmj = {}

-- addresses
local STATE_FLAGS = 0x1C1208

local P1 = {
    flags = 0x176968,
    timer = 0x17698C,
    score = 0x176994,
    level = 0x17699A,
    grade = 0x17699C
}

local P2 = {
    flags = 0x176F10,
    timer = 0x176F34,
    score = 0x176F3C,
    level = 0x176F42,
    grade = 0x176F44
}

-- STATE_FLAGS bits
local IN_VERSUS = 0x8
local IS_DEMO = 0x100
local P1_ACTIVE = 0x200
local P2_ACTIVE = 0x400

local GRADES = {
    "9",
    "8",
    "7",
    "6",
    "5",
    "4",
    "3",
    "2",
    "1",
    "S1",
    "S2",
    "S3",
    "S4",
    "S5",
    "S6",
    "S7",
    "S8",
    "S9",
    "GM"
}

local mem
local csv_path
local tracked_player
local timers_ready

local function format_time(frames)
    local minutes = frames // 3600
    local seconds = (frames // 60) % 60
    local hundredths = (frames % 60) * 100 // 60

    return string.format("%02d:%02d:%02d", minutes, seconds, hundredths)
end

local function singleplayer(flags)
    local versus = (flags & IN_VERSUS) ~= 0
    local demo = (flags & IS_DEMO) ~= 0
    local p1 = (flags & P1_ACTIVE) ~= 0
    local p2 = (flags & P2_ACTIVE) ~= 0

    return not demo and not versus and (p1 ~= p2)
end

local function save_run(player, frames)
    local grade = mem:read_u16(player.grade)
    local level = mem:read_u16(player.level)
    local score = mem:read_u32(player.score)
    local run_date = os.date("%Y-%m-%d %H:%M:%S")

    local file, err = io.open(csv_path, "a")
    if not file then
        emu.print_error(err)
        return
    end

    local empty_log = file:seek("end") == 0
    if empty_log then
        file:write("date, grade, level, score, completion_time, frames\n")
    end

    file:write(
      string.format(
        "%s, %s, %d, %d, %s, %d\n",
        run_date, GRADES[grade + 1], level, score, format_time(frames), frames
      )
    )
    file:close()
end

function tgmj.init(folder)
    csv_path = folder .. "/tgm1.csv"
    mem = manager.machine.devices[":maincpu"].spaces.program

    timers_ready = false
    tracked_player = nil
end

function tgmj.update()
    -- prevent resets from adding bad run data due to leftover RAM
    timers_ready = timers_ready or (mem:read_u32(P1.timer) == 0 and mem:read_u32(P2.timer) == 0)
    if not timers_ready then return end

    local flags = mem:read_u32(STATE_FLAGS)
    
    if not singleplayer(flags) then
        tracked_player = nil
        return
    end

    local player
    if (flags & P1_ACTIVE) ~= 0 then
        player = P1
    else
        player = P2
    end

    local active = (mem:read_u32(player.flags) & 1) ~= 0
    local frames = mem:read_u32(player.timer)

    -- >0 timer guarantees gameplay has started
    if active and frames > 0 then
        tracked_player = player
    end

    local run_finished = not active and tracked_player == player
    if run_finished then
        tracked_player = nil
        save_run(player, frames)
    end
end

return tgmj
