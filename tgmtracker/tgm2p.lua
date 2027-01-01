local shared = require("tgmtracker/shared")
local tgm2p = {}

local ATTRACT_MODE = 0x606487C

local P1 = {
    name = "P1",
    mode = 0x6064BA4,
    level = 0x6064BBA,
    score = 0x6064BC8,
    timer = 0x6064BE8,
    grade = 0x6064C22,
    state_flags = 0x6064BA0,
    roll_flags = 0x6064BD0,
    result_flags = 0x6064BD1,
    state = {
        tracked_mode = nil,
        reached_credits = false
    }
}

local P2 = {
    name = "P2",
    mode = 0x6064F58,
    level = 0x6064F6E,
    score = 0x6064F7C,
    timer = 0x6064F9C,
    grade = 0x6064FD6,
    state_flags = 0x6064F54,
    roll_flags = 0x6064F84,
    result_flags = 0x6064F85,
    state = {
        tracked_mode = nil,
        reached_credits = false
    }
}

-- player bitfields

-- state_flags
local IS_ACTIVE = 0x4
local IN_CREDITS = 0x20
local GAME_OVER = 0x40

-- roll_flags
local M_ROLL = 0x10

-- result_flags
local ORANGE_LINE = 0x20

-- mode
local NORMAL = 0x1
local MASTER = 0x2
local DOUBLES = 0x4
local IN_VERSUS = 0x8
local TGM_PLUS = 0x80
local DEATH = 0x1000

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
    "M",
    "GM"
}

local mem
local csv_folder
local timers_ready

local function get_mode(flags)
    if (flags & IN_VERSUS) ~= 0 then
        return nil
    elseif (flags & NORMAL) ~= 0 then
        return "normal"
    elseif (flags & MASTER) ~= 0 then
        return "master"
    elseif (flags & DOUBLES) ~= 0 then
        return "doubles"
    elseif (flags & TGM_PLUS) ~= 0 then
        return "tgmplus"
    elseif (flags & DEATH) ~= 0 then
        return "death"
    end
end

local function save_run(player, frames)
    local mode = player.state.tracked_mode
    local grade_num = mem:read_u16(player.grade)
    local level = mem:read_u16(player.level)
    local score = mem:read_u32(player.score)

    local grade = GRADES[grade_num + 1]
    local run_date = os.date("%Y-%m-%d %H:%M:%S")
    local time = shared.format_time(frames)

    local header, row

    if mode == "normal" or mode == "tgmplus" then
        header = "date, player, level, score, completion_time, frames"
        row = { run_date, player.name, level, score, time, frames }
    elseif mode == "master" then
        local clear_line_color = ""
        if player.state.reached_credits then
            -- ensure M is the minimum grade when the player reaches M-Roll,
            -- as the game awards M after we read the run stats
            local roll_flags = mem:read_u8(player.roll_flags)
            if (roll_flags & M_ROLL) ~= 0 and grade ~= "GM" then
                grade = "M"
            end

            local result_flags = mem:read_u8(player.result_flags)
            if (result_flags & ORANGE_LINE) ~= 0 then
                clear_line_color = "orange"
            else
                clear_line_color = "green"
            end
        end

        header = "date, player, grade, level, score, completion_time, frames, clear_line"
        row = { run_date, player.name, grade, level, score, time, frames, clear_line_color }
    elseif mode == "death" then
        -- only M and GM grades in T.A. Death
        if grade ~= "M" and grade ~= "GM" then grade = "" end

        header = "date, player, grade, level, score, completion_time, frames"
        row = { run_date, player.name, grade, level, score, time, frames }
    elseif mode == "doubles" then
        local p1_level = mem:read_u16(P1.level)
        local p2_level = mem:read_u16(P2.level)

        header = "date, p1_level, p2_level, completion_time, frames"
        row = { run_date, p1_level, p2_level, time, frames }
    end

    shared.append_csv(csv_folder .. "/tgm2p_" .. mode .. ".csv", header, row)
end

local function update_player(player)
    local state_flags = mem:read_u32(player.state_flags)
    local frames = mem:read_u32(player.timer)

    local in_credits = (state_flags & IN_CREDITS) ~= 0
    local game_over = (state_flags & GAME_OVER) ~= 0
    -- these arent mutually exclusive
    local is_active = (state_flags & IS_ACTIVE) ~= 0 and not game_over

    if in_credits then
        player.state.reached_credits = true
    elseif game_over and player.state.tracked_mode then
        save_run(player, frames)
        player.state.tracked_mode = nil
    elseif is_active and frames > 0 then
        player.state.tracked_mode = get_mode(mem:read_u16(player.mode))
        player.state.reached_credits = false

        -- only log doubles with P1
        if player == P2 and player.state.tracked_mode == "doubles" then
            player.state.tracked_mode = nil
        end
    else
        player.state.tracked_mode = nil
    end
end

function tgm2p.init(folder)
    csv_folder = folder
    mem = manager.machine.devices[":maincpu"].spaces.program

    timers_ready = false
    P1.state.tracked_mode, P2.state.tracked_mode = nil, nil
end

function tgm2p.update()
    -- prevent resets from adding bad run data due to leftover RAM (again)
    timers_ready = timers_ready or (mem:read_u32(P1.timer) == 0 and mem:read_u32(P2.timer) == 0)
    if not timers_ready then return end

    if (mem:read_u32(ATTRACT_MODE) & 1) ~= 0 then
        P1.state.tracked_mode = nil
        P2.state.tracked_mode = nil
        return
    end

    update_player(P1)
    update_player(P2)
end

return tgm2p
